//
//  ContentView.swift
//  Sylly
//

import SwiftUI
import SwiftData

// MARK: - Navigation State Enum
// One value drives the whole scan flow.
enum NavigationState {
    case home                              // Home screen (default)
    case scanning                          // Jump to the Scan tab
    case loading([ScannedPage])            // LoadingView, with the pages to read
    case reviewing(ParsedSyllabus)         // ReviewView, with the parsed syllabus
    case success(Int, Course)              // SuccessView, with the count + course for calendar export

    // ContentView: another screen asked to scan
    var isScanning: Bool {
        if case .scanning = self { return true }
        return false
    }

    // ScannerView: navigation went back home
    var isHome: Bool {
        if case .home = self { return true }
        return false
    }
}

struct ContentView: View {
    // MARK: - Database
    @Environment(\.modelContext) private var modelContext
    @Query private var courses: [Course]

    // Canvas and Sunday Review need Pro
    @Environment(ProStore.self) private var proStore

    // Tells us when the app comes back to the foreground
    @Environment(\.scenePhase) private var scenePhase

    // Empty until the student connects Canvas
    @AppStorage("canvasFeedLink") private var canvasFeedLink = ""

    // Same list the match screen saves skips into
    @AppStorage("canvasSkippedCourses") private var canvasSkippedCourses = ""

    // True = Settings shows the red "Link stopped working" line
    @AppStorage("canvasLinkBroken") private var canvasLinkBroken = false

    // Canvas courses not matched or skipped yet. Not empty = the Home card shows.
    @State private var newCanvasGroups: [CanvasCourseGroup] = []

    // MARK: - Navigation State
    @State private var navigationState: NavigationState = .home

    // MARK: - Tab Selection
    // 0 = Home, 1 = Scan, 2 = Calendar
    @State private var selectedTab = 0

    // MARK: - What's New
    // SyllyApp says when, so it never opens on top of the launch screen
    var canShowPass: Bool = false

    @AppStorage("sawWhatsNew") private var sawWhatsNew = false
    @State private var showPass = false

    var body: some View {
        ZStack {
            // MARK: - Tab View (Main Navigation)
            TabView(selection: $selectedTab) {
                // Tab 1: Home
                HomeView(navigationState: $navigationState, newCanvasGroups: newCanvasGroups, onCanvasMatchClosed: recheckNewCanvasGroups)
                    .tabItem {
                        Image(systemName: AppIcons.homeTab)
                        Text("Home")
                    }
                    .tag(0)

                // Tab 2: Scanner
                ScannerView(navigationState: $navigationState)
                    .tabItem {
                        Image(systemName: AppIcons.scanTab)
                        Text("Scan")
                    }
                    .tag(1)

                // Tab 3: Calendar
                ScheduleView(navigationState: $navigationState)
                    .tabItem {
                        Image(systemName: AppIcons.calendarTab)
                        Text("Calendar")
                    }
                    .tag(2)
            }
            .tint(AppColors.primary)
            // e.g. "Add another syllabus" jumps to the Scan tab
            .onChange(of: navigationState.isScanning) { _, isScanning in
                if isScanning {
                    selectedTab = 1
                    navigationState = .home
                }
            }

            // MARK: - Navigation Overlays
            // Scan flow screens that slide up over the tabs
            if case .loading(let pages) = navigationState {
                LoadingView(pages: pages, navigationState: $navigationState)
                    .transition(.move(edge: .bottom))
            }

            if case .reviewing(let syllabus) = navigationState {
                ReviewView(parsedSyllabus: syllabus, navigationState: $navigationState)
                    .transition(.move(edge: .bottom))
            }

            if case .success(let count, let course) = navigationState {
                SuccessView(assignmentCount: count, course: course, navigationState: $navigationState, selectedTab: $selectedTab)
                    .transition(.move(edge: .bottom))
            }
        }

        // Cold launch — scenePhase is already .active here, so onChange never fires
        .task {
            countSavedClasses()
            refreshOnOpen()
            await refreshCanvasIfLinked()
        }

        // Coming back to the app, e.g. from iOS Settings
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    refreshOnOpen()
                    await refreshCanvasIfLinked()
                }
            }
        }

        // The launch is done, or we just found out who they are. Whichever comes last opens the pass.
        .onChange(of: canShowPass) { openPassIfReady() }
        .onChange(of: proStore.isEarlyUser) { openPassIfReady() }
        .onChange(of: proStore.isNewUser) { openPassIfReady() }
        .sheet(isPresented: $showPass) {
            WhatsNewView(isNewUser: !proStore.isEarlyUser, onScan: { selectedTab = 1 })
                .interactiveDismissDisabled()       // a quick swipe can't close it
                .onAppear { sawWhatsNew = true }
        }

        // A new class could be one they skipped on Canvas, so ask about the skipped ones again
        .onChange(of: courses.count) { oldCount, newCount in
            let addedClass = newCount > oldCount
            let deletedEverything = newCount == 0
            if addedClass || deletedEverything {
                canvasSkippedCourses = ""
                Task {
                    await refreshCanvasIfLinked()
                }
            }
        }

        // They just got Pro, or it ended. Sunday Review and Canvas start or stop right away.
        .onChange(of: proStore.isPro) {
            Task {
                NotificationService.shared.refreshAll(context: modelContext)
                await refreshCanvasIfLinked()
            }
        }
    }

    // Opens the hall pass or the visitor pass, only once
    private func openPassIfReady() {
        if !canShowPass || sawWhatsNew {
            return
        }

        // Apple hasn't answered, so we don't know which one
        if !proStore.isEarlyUser && !proStore.isNewUser {
            return
        }

        // The answer came late and they're already doing something, so wait for the next time
        if selectedTab != 0 || !navigationState.isHome || somethingIsOpen() {
            return
        }

        showPass = true
    }

    // Goes first, before anything new can be added
    private func countSavedClasses() {
        do {
            let count = try modelContext.fetchCount(FetchDescriptor<Course>())
            proStore.checkSavedClasses(count: count)
        } catch {
            // Not marked as checked, so it tries again next time
            print("Couldn't count the classes: \(error)")
        }
    }

    // Missed study days, reminders + widget on every open. Without notification permission the reminders just don't book.
    private func refreshOnOpen() {
        StudyPlanner().moveMissedDays(context: modelContext)
        NotificationService.shared.refreshAll(context: modelContext)
    }

    // Runs on every open. A dead link flags Settings, anything else fails quietly.
    private func refreshCanvasIfLinked() async {
        // Pro ended: the link and the assignments stay, but nothing new comes in
        if !proStore.isPro {
            newCanvasGroups = []
            return
        }

        if canvasFeedLink.isEmpty {
            newCanvasGroups = []        // disconnected, so no card
            return
        }

        let canvas = CanvasService()
        do {
            let items = try await canvas.fetchAssignments(from: canvasFeedLink)
            canvas.saveItems(items, context: modelContext)
            updateNewCanvasGroups(from: items)
            canvasLinkBroken = false

            print("Canvas refresh: \(items.count) items, \(newCanvasGroups.count) new courses")
        } catch CanvasError.linkDead {
            canvasLinkBroken = true
            print("Canvas refresh failed: link is dead")
        } catch {
            // Offline or Canvas hiccup: no red line, next open tries again
            print("Canvas refresh failed: \(error)")
        }
    }

    // Unlinked Canvas courses, minus the ones already skipped
    private func updateNewCanvasGroups(from items: [CanvasItem]) {
        // Turn the saved skips back into a list, e.g. ["course_111", "course_222"]
        var skipped: [String] = []
        for key in canvasSkippedCourses.split(separator: ",") {
            skipped.append(String(key))
        }

        let groups = CanvasService().groupByCourse(items, context: modelContext)
        var newGroups: [CanvasCourseGroup] = []
        for group in groups {
            if !skipped.contains(group.courseKey) {
                newGroups.append(group)
            }
        }
        newCanvasGroups = newGroups
    }

    // Home's match sheet closed. Rechecks the items we already have, no download, so the card clears offline too.
    private func recheckNewCanvasGroups() {
        var items: [CanvasItem] = []
        for group in newCanvasGroups {
            items.append(contentsOf: group.items)
        }
        updateNewCanvasGroups(from: items)
    }
}


#Preview {
    ContentView()
        .modelContainer(for: [Course.self, Assignment.self], inMemory: true)
        .environment(ProStore())
}
