//
//  SyllyApp.swift
//  Sylly
//
//  Where the app starts: shows the splash, then ContentView, and sets up the database.
//

import SwiftUI
import SwiftData


@main // The "Starting Point" of the app
struct SyllyApp: App {

    // Tracks whether the splash screen animation is done
    @State private var splashFinished = false

    // One ProStore for the whole app, so every screen agrees on who has Pro
    @State private var proStore = ProStore()

    // They tapped the locked widget, and the paywall hasn't opened yet
    @State private var cameFromWidget = false
    @State private var showPaywall = false

    // Opened from the locked widget, so the What's new pass waits for the next time
    @State private var openedFromWidget = false

    // The database. .none keeps it in the app's own folder, where it's always been.
    // Without it, the App Group makes SwiftData move it to the shared folder.
    let container: ModelContainer

    init() {
        let config = ModelConfiguration(groupContainer: .none)
        container = try! ModelContainer(for: Course.self, Assignment.self, StudySession.self, configurations: config)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Main app (always loaded behind the splash so it's ready)
                ContentView(canShowPass: splashFinished && !openedFromWidget)

                // Splash screen — sits on top until its animation finishes
                if !splashFinished {
                    SplashView(isFinished: $splashFinished)
                        .transition(.opacity)    // Fades out smoothly
                        .zIndex(1)               // Keeps it on top during transition, determines the layering order of views—higher values sit on top of lower values
                }
            }
            // The locked widget sends sylly://pro. Ask Apple first, so someone with Pro never sees the paywall.
            .onOpenURL { link in
                if link.absoluteString == "sylly://pro" {
                    openedFromWidget = true
                    Task {
                        await proStore.checkPro()
                        cameFromWidget = true
                        openPaywallIfReady()
                    }
                }
            }
            .onChange(of: splashFinished) {
                openPaywallIfReady()
            }
            .fullScreenCover(isPresented: $showPaywall) {
                PaywallView()
            }

            // Lets any screen ask for it with @Environment(ProStore.self)
            .environment(proStore)

            // Pro first, since that's on the phone. The prices need internet.
            .task {
                await proStore.checkPro()
                await proStore.loadPlans()
            }

            // Its own task, so slow internet doesn't hold up the prices
            .task {
                await proStore.checkEarlyUser()
            }

            // Its own task, because this one never ends
            .task {
                await proStore.listenForUpdates()
            }
        }
        // This creates the real database for Courses and Assignments
        // It saves data permanently so it doesn't disappear
        .modelContainer(container)
    }

    // MARK: - Widget Tap
    // Needs the tap and the end of the splash. Whichever comes last opens it.
    private func openPaywallIfReady() {
        if !splashFinished || !cameFromWidget {
            return
        }
        cameFromWidget = false

        if proStore.isPro || somethingIsOpen() {
            return
        }
        showPaywall = true
    }
}

// MARK: - Is Something Open?
// A sheet that was left open stays, so nothing they typed gets lost. ContentView uses it too.
@MainActor
func somethingIsOpen() -> Bool {
    for scene in UIApplication.shared.connectedScenes {
        if let windowScene = scene as? UIWindowScene {
            if windowScene.keyWindow?.rootViewController?.presentedViewController != nil {
                return true
            }
        }
    }
    return false
}
