//
//  SettingsView.swift
//  Sylly
//
//



import SwiftUI
import SwiftData
import EventKit
import UserNotifications

struct SettingsView: View {

    // MARK: - Database Access
    // Access the database so I can delete data
    // Enviornment - property wrapper that acccess shared values from app's enviornment
    // modelContext is SwiftData's database manager for saving, deleting, fetching/querying data from database
    @Environment(\.modelContext) private var modelContext
    @Query private var courses: [Course]

    // Knows if this student has Pro
    @Environment(ProStore.self) private var proStore

    // Tells us when the user comes back from iOS Settings
    @Environment(\.scenePhase) private var scenePhase

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - State Properties
    // Allowed, blocked or never asked. Starts as allowed so the line doesn't flash.
    @State private var notificationStatus: UNAuthorizationStatus = .authorized

    // State for alerts
    @State private var showDeleteAlert = false
    @State private var showAboutSheet = false
    @State private var showCanvasSheet = false
    @State private var showDisconnectAlert = false
    @State private var showPaywall = false
    @State private var cameFromCanvas = false   // They tapped Canvas to get to the paywall
    @State private var showScanPaywall = false
    @State private var showHallPass = false
    @State private var showVisitorPass = false  // Only for the TESTING section
    @State private var showSundayReview = false // This one too
    @State private var scansUsed = 0        // These three are only for the TESTING section
    @State private var plansMade = 0
    @State private var reviewsUsed = 0

    // When the two cards come back on Home. 0 = showing. HomeView uses them too.
    @AppStorage("sundayHiddenUntil") private var sundayHiddenUntil = 0.0
    @AppStorage("studyHiddenUntil") private var studyHiddenUntil = 0.0

    // Same saved link ContentView refreshes from
    @AppStorage("canvasFeedLink") private var canvasFeedLink = ""

    // Set by ContentView's refresh when Canvas rejects the link
    @AppStorage("canvasLinkBroken") private var canvasLinkBroken = false

    // One switch for each kind of notification, read by NotificationService.refreshAll
    @AppStorage("dueDatesOn") private var dueDatesOn = true
    @AppStorage("studyRemindersOn") private var studyRemindersOn = true
    @AppStorage("sundayReviewOn") private var sundayReviewOn = true

    // Canvas items the user deleted or re-dated, cleared by Delete all data
    @AppStorage("canvasDeletedItems") private var canvasDeletedItems = ""
    @AppStorage("canvasEditedDates") private var canvasEditedDates = ""

    // For the two Sunday Review buttons in TESTING
    private var allAssignments: [Assignment] {
        var assignments: [Assignment] = []
        for course in courses {
            assignments.append(contentsOf: course.assignments)
        }
        return assignments
    }

    // MARK: - Body
    var body: some View {
        // List displays items in a scrollable list format
        List {

            // MARK: - Get Pro Row
            // Goes away once they have Pro
            if !proStore.isPro {
                Section {
                    getProRow
                }
                .listRowBackground(AppColors.proGold)
            }

            // MARK: - PREFERENCES Section
            Section(header: Text("PREFERENCES")) {

                // Calendar export — shows current permission status
                NavigationLink(destination: CalendarPickerView()) {
                    HStack {
                        SettingsIcon(icon: "calendar", color: AppColors.primary)
                        Text("Calendar")
                        Spacer()
                        Text(CalendarService.shared.isAuthorized ? "Enabled" : "Off")
                            .foregroundColor(.secondary)
                    }
                }

                canvasRow
            }

            // MARK: - SHOW ON HOME Section
            // Free for everyone
            Section {
                Toggle(isOn: showOnHome($sundayHiddenUntil)) {
                    HStack {
                        SettingsIcon(icon: "calendar.badge.clock", color: AppColors.primary)
                        Text("Sunday Review")
                    }
                }
                .tint(AppColors.primary)

                Toggle(isOn: showOnHome($studyHiddenUntil)) {
                    HStack {
                        SettingsIcon(icon: AppIcons.study, color: AppColors.primary)
                        Text("Study today")
                    }
                }
                .tint(AppColors.primary)
            } header: {
                Text("SHOW ON HOME")
            } footer: {
                Text("Hidden cards come back here.")
            }

            // MARK: - NOTIFICATIONS Section
            // Flipping one rebooks everything right away
            Section(header: Text("NOTIFICATIONS")) {

                // Only shows when notifications are off
                if notificationStatus == .denied {
                    notificationLine("Notifications are off in iOS Settings.") {
                        openIOSSettings()
                    }
                }
                if notificationStatus == .notDetermined {
                    notificationLine("Turn on notifications.") {
                        Task {
                            await turnOnNotifications()
                        }
                    }
                }

                Toggle(isOn: $dueDatesOn) {
                    HStack {
                        SettingsIcon(icon: "bell.fill", color: AppColors.primary)
                        Text("Due dates")
                    }
                }
                .tint(AppColors.primary)
                .disabled(notificationsAreOff)
                .onChange(of: dueDatesOn) {
                    NotificationService.shared.refreshAll(context: modelContext)
                }

                Toggle(isOn: $studyRemindersOn) {
                    HStack {
                        SettingsIcon(icon: AppIcons.study, color: AppColors.primary)
                        Text("Study reminders")
                    }
                }
                .tint(AppColors.primary)
                .disabled(notificationsAreOff)
                .onChange(of: studyRemindersOn) {
                    NotificationService.shared.refreshAll(context: modelContext)
                }

                sundayReviewRow
            }

            // MARK: - SUPPORT Section
            Section(header: Text("SUPPORT")) {

                // Rate Sylly button - only visible once the app is on the App Store
                if AppConfig.isOnAppStore {
                    Button(action: openAppStore) {
                        HStack {
                            SettingsIcon(icon: "star.fill", color: AppColors.primary)
                            Text("Rate Sylly")
                                .foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                                .font(.caption)
                        }
                    }
                }

                // Help & Feedback button - opens email
                Button(action: openEmail) {
                    HStack {
                        SettingsIcon(icon: "questionmark", color: AppColors.primary)
                        Text("Help & Feedback")
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(.gray)
                            .font(.caption)
                    }
                }

                // Privacy Policy button - opens webpage
                Button(action: openPrivacyPolicy) {
                    HStack {
                        SettingsIcon(icon: "lock.fill", color: AppColors.primary)
                        Text("Privacy Policy")
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(.gray)
                            .font(.caption)
                    }
                }
            }

            // MARK: - ABOUT Section
            Section(header: Text("ABOUT")) {
                // The full list, the same for everyone
                NavigationLink(destination: EverythingNewView()) {
                    HStack {
                        SettingsIcon(icon: "gift.fill", color: AppColors.primary)
                        Text("What's new")
                    }
                }

                // Only early users have one, in case they closed it too fast
                if proStore.isEarlyUser {
                    Button(action: {
                        showHallPass = true
                    }) {
                        HStack {
                            SettingsIcon(icon: "ticket.fill", color: AppColors.primary)
                            Text("Your hall pass")
                                .foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                                .font(.caption)
                        }
                    }
                }

                Button(action: {
                    showAboutSheet = true
                }) {
                    HStack {
                        SettingsIcon(icon: "info.circle.fill", color: AppColors.primary)
                        Text("About Sylly")
                            .foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(.gray)
                            .font(.caption)
                    }
                }
            }

            // MARK: - TESTING Section
            // Temporary, until the locks open the paywall. DEBUG = never in the App Store version.
            #if DEBUG
            Section(header: Text("TESTING")) {
                Button("Open the paywall") {
                    showPaywall = true
                }
                Button("Open it like the 4th scan") {
                    showScanPaywall = true
                }
                Button("Open the hall pass") {
                    showHallPass = true
                }
                Button("Open the visitor pass") {
                    showVisitorPass = true
                }
                Button("Reset free scans (\(scansUsed) used)") {
                    ScanCounter().reset()
                    scansUsed = ScanCounter().scansUsed()
                }
                .onAppear {
                    scansUsed = ScanCounter().scansUsed()
                }
                Button("Reset the free study plan (\(plansMade) made)") {
                    StudyPlanCounter().reset()
                    plansMade = StudyPlanCounter().plansMade()
                }
                .onAppear {
                    plansMade = StudyPlanCounter().plansMade()
                }
                Button("Reset the Sunday Review (\(reviewsUsed) used)") {
                    SundayReviewCounter().reset()
                    SundayReviewStore().reset()
                    reviewsUsed = SundayReviewCounter().reviewsUsed()
                }
                .onAppear {
                    reviewsUsed = SundayReviewCounter().reviewsUsed()
                }
                Button(proStore.isEarlyUser ? "Act like a new user" : "Act like an early user") {
                    proStore.isEarlyUser.toggle()
                    UserDefaults.standard.set(proStore.isEarlyUser, forKey: "isEarlyUser")
                }
                Button("Open the Sunday Review") {
                    showSundayReview = true
                }
                Button("Print Sunday facts") {
                    SundayReviewFacts().printFacts(from: allAssignments)
                }
            }
            #endif

            // MARK: - DELETE Section
            // Destructive actions (delete all data)
            Section {
                Button(action: {
                    showDeleteAlert = true
                }) {
                    HStack {
                        SettingsIcon(icon: "trash.fill", color: .gray)
                        Text("Delete all data")
                            .foregroundColor(.red)
                    }
                }
            } header: {
                Text("DELETE")
            } footer: {
                // App version, at the very end of the list so it scrolls away
                Text("Sylly v\(AppConfig.version)")
                    .font(.caption)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await checkNotifications()
        }
        // Back from iOS Settings, so check again
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                Task {
                    await checkNotifications()
                }
            }
        }
        // About sheet
        .sheet(isPresented: $showAboutSheet) {
            AboutView()
        }
        .sheet(isPresented: $showHallPass) {
            WhatsNewView(isNewUser: false)
        }
        .sheet(isPresented: $showVisitorPass) {
            WhatsNewView(isNewUser: true)
        }
        #if DEBUG
        .fullScreenCover(isPresented: $showSundayReview) {
            let due = SundayReviewFacts().dueAssignments(from: SundayReview.sampleDate, in: allAssignments)
            SundayReviewView(
                review: .sample,
                date: SundayReview.sampleDate,
                assignmentIDs: due.map { $0.id },
                due: due
            )
        }
        #endif
        .sheet(isPresented: $showCanvasSheet) {
            CanvasConnectView()
        }
        .fullScreenCover(isPresented: $showPaywall, onDismiss: paywallClosed) {
            PaywallView()
        }
        .fullScreenCover(isPresented: $showScanPaywall) {
            PaywallView(onAddByHand: {})
        }
        // Imported assignments stay, so a reconnect later links them instead of copying
        .alert("Disconnect Canvas?", isPresented: $showDisconnectAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Disconnect", role: .destructive) {
                canvasFeedLink = ""
                canvasLinkBroken = false
            }
        } message: {
            Text("Sylly will stop checking Canvas. Assignments already in Sylly will stay.")
        }
        // Delete confirmation alert - prevents accidental data loss
        .alert("Delete All Data?", isPresented: $showDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deleteAllData()
            }
        } message: {
            Text("This will permanently delete all your courses and assignments. This cannot be undone.")
        }
    }

    // MARK: - Get Pro Row
    private var getProRow: some View {
        Button {
            openPaywall()
        } label: {
            HStack(spacing: 12) {
                Image(decorative: "SyllyPro")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 88)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Get Sylly Pro")
                        .font(.headline)
                    Text(getProDetail)
                        .font(.footnote)
                }

                Spacer(minLength: 0)

                Image(systemName: AppIcons.chevronRight)
                    .font(.footnote.weight(.semibold))
            }
            .foregroundColor(AppColors.proWords)
        }
    }

    // Early users already have no scan limit, so it isn't a reason to get Pro
    private var getProDetail: String {
        if proStore.isEarlyUser {
            return "Canvas, widgets, study plans"
        }
        return "No scan limit, Canvas, widgets"
    }

    // MARK: - Show on Home
    // Turns the saved time into an on/off switch. Off when a card is hidden for good, and also for now.
    private func showOnHome(_ hiddenUntil: Binding<Double>) -> Binding<Bool> {
        return Binding(
            get: {
                return Date().timeIntervalSince1970 >= hiddenUntil.wrappedValue
            },
            set: { isOn in
                if isOn {
                    hiddenUntil.wrappedValue = 0
                } else {
                    hiddenUntil.wrappedValue = Date.distantFuture.timeIntervalSince1970
                }
            }
        )
    }

    // MARK: - Canvas Row
    // Free: opens the paywall. Pro: connect, fix a dead link, or change the one they have.
    @ViewBuilder
    private var canvasRow: some View {
        if !proStore.isPro {
            Button {
                cameFromCanvas = true
                openPaywall()
            } label: {
                proRowLabel(icon: "graduationcap.fill", name: "Canvas")
            }
        } else if canvasFeedLink.isEmpty {
            Button {
                showCanvasSheet = true
            } label: {
                canvasLabel(status: "Connect", color: linkColor)
            }
        } else {
            // Same menu for a dead link, so they can always disconnect
            Menu {
                Button("Paste a new link", systemImage: "square.and.pencil") {
                    showCanvasSheet = true
                }
                Button("Disconnect", systemImage: "xmark", role: .destructive) {
                    showDisconnectAlert = true
                }
                .tint(.red)
            } label: {
                if canvasLinkBroken {
                    canvasLabel(status: "Reconnect", color: linkColor)
                } else {
                    canvasLabel(status: "Connected", color: .secondary)
                }
            }
        }
    }

    private func canvasLabel(status: String, color: Color) -> some View {
        HStack {
            SettingsIcon(icon: "graduationcap.fill", color: AppColors.primary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Canvas")
                    .foregroundColor(.primary)
                if status == "Reconnect" {
                    Text("Link stopped working")
                        .font(.footnote)
                        .foregroundColor(.red)
                }
            }
            Spacer()
            Text(status)
                .foregroundColor(color)
            rowArrow
        }
        .contentShape(Rectangle())      // so the empty middle is tappable too
    }

    // The name alone doesn't say what it does
    private let sundayReviewDetail = "Every Sunday at 6PM, see what's due"

    // MARK: - Sunday Review Row
    // Free: opens the paywall. Pro: a normal switch.
    @ViewBuilder
    private var sundayReviewRow: some View {
        if proStore.isPro {
            Toggle(isOn: $sundayReviewOn) {
                HStack {
                    SettingsIcon(icon: "calendar.badge.clock", color: AppColors.primary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sunday Review")
                        Text(sundayReviewDetail)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .tint(AppColors.primary)
            .disabled(notificationsAreOff)
            .onChange(of: sundayReviewOn) {
                NotificationService.shared.refreshAll(context: modelContext)
            }
        } else {
            Button {
                openPaywall()
            } label: {
                proRowLabel(icon: "calendar.badge.clock", name: "Sunday Review", detail: sundayReviewDetail)
            }
        }
    }

    // MARK: - Locked Row Look
    // Icon, name, gold PRO tag and an arrow. The gray line under the name is optional.
    private func proRowLabel(icon: String, name: String, detail: String? = nil) -> some View {
        HStack {
            SettingsIcon(icon: icon, color: AppColors.primary)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(name)
                        .foregroundColor(.primary)
                    ProBadge()
                }
                if let detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer()
            rowArrow
        }
        .contentShape(Rectangle())
    }

    // Same arrow iOS draws on the Calendar row
    private var rowArrow: some View {
        Image(systemName: AppIcons.chevronRight)
            .font(.footnote.weight(.semibold))
            .foregroundColor(Color(.tertiaryLabel))
    }

    // Darker blue in light mode, so it's easy to read on white
    private var linkColor: Color {
        if colorScheme == .dark {
            return AppColors.primary
        }
        return AppColors.deepBlue
    }

    // MARK: - Helper: Paywall
    private func openPaywall() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        showPaywall = true
    }

    // They tapped Canvas and bought Pro, so take them straight to the setup
    private func paywallClosed() {
        if cameFromCanvas && proStore.isPro && canvasFeedLink.isEmpty {
            showCanvasSheet = true
        }
        cameFromCanvas = false
    }

    // MARK: - Helper: Delete All Data
    // Delete all courses (assignments delete automatically because of .cascade relationship)
    private func deleteAllData() {
        for course in courses {
            modelContext.delete(course)
        }

        // delete() only marks them in memory — nothing leaves the database until
        // save(), and the reminders shouldn't go until the data actually has
        do {
            try modelContext.save()

            // Fresh start, so nothing stays hidden or locked if Canvas is used again
            canvasDeletedItems = ""
            canvasEditedDates = ""

            // Database is empty now, so this clears every reminder and empties the widget
            NotificationService.shared.refreshAll(context: modelContext)
        } catch {
            modelContext.rollback()
            print("Error deleting all data: \(error)")
        }
    }

    // MARK: - Helper: Open App Store
    // Opens Sylly's App Store page so users can leave a rating
    private func openAppStore() {
        if let url = URL(string: "https://apps.apple.com/app/id6759631749") {
            // UIApplication is main IOS app object and controls everything in this app
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Helper: Notifications
    // The switches can't do anything while these are off
    private var notificationsAreOff: Bool {
        return notificationStatus == .denied || notificationStatus == .notDetermined
    }

    // The tappable line above the switches
    private func notificationLine(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(text)
                    .foregroundColor(AppColors.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(.gray)
                    .font(.caption)
            }
        }
    }

    private func checkNotifications() async {
        notificationStatus = await NotificationService.shared.currentStatus()
    }

    // Never asked yet, so this shows the iOS popup
    private func turnOnNotifications() async {
        let granted = await NotificationService.shared.requestPermission()

        // Nothing has reminders yet, so book them all now
        if granted {
            NotificationService.shared.refreshAll(context: modelContext)
        }
        await checkNotifications()
    }

    // Opens Sylly's page in iOS Settings. Apple's direct notification link opened the wrong page when I tested it.
    private func openIOSSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // Open email for feedback
    private func openEmail() {
        if let url = URL(string: "mailto:sylly.feedback@gmail.com?subject=Sylly%20Feedback") {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Helper: Open Privacy Policy
    // Open Privacy Policy webpage
    private func openPrivacyPolicy() {
        if let url = URL(string: "https://imaryanl.github.io/sylly-privacy") {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Settings Icon Component
// Reusable icon component: colored background with white icon
struct SettingsIcon: View {
    let icon: String
    let color: Color

    // MARK: - Body
    var body: some View {
        Image(systemName: icon)
            .font(.body.weight(.medium))
            .foregroundColor(.white)
            .frame(width: 32, height: 32)
            .background(color)
            .cornerRadius(7)
    }
}

// MARK: - Pro Badge Component
// The small PRO label next to paid features
struct ProBadge: View {

    // MARK: - Body
    var body: some View {
        Text("PRO")
            .font(.caption2.weight(.bold))
            .foregroundColor(AppColors.proWords)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(AppColors.proGold)
            .cornerRadius(8)
    }
}

// MARK: - Preview
#Preview {
    // NavigationStack is required because SettingsView uses .navigationTitle() and .navigationBarTitleDisplayMode()
    NavigationStack {
        SettingsView()
            // Set up a temporary in-memory database for preview (doesn't affect real data)
            // Includes Course and Assignment data models needed by @Query and @Environment
            .modelContainer(for: [Course.self, Assignment.self], inMemory: true)
            .environment(ProStore())
    }
}
