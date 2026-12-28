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
                ContentView()

                // Splash screen — sits on top until its animation finishes
                if !splashFinished {
                    SplashView(isFinished: $splashFinished)
                        .transition(.opacity)    // Fades out smoothly
                        .zIndex(1)               // Keeps it on top during transition, determines the layering order of views—higher values sit on top of lower values
                }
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
}
