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
        }
        // This creates the real database for Courses and Assignments
        // It saves data permanently so it doesn't disappear
        .modelContainer(container)
    }
}
