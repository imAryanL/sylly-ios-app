//
//  WidgetSnapshot.swift
//  Sylly
//
//  The short list of upcoming assignments the Up Next widget reads.
//

import Foundation
import WidgetKit

// One row the widget can show. Plain values only, no SwiftData.
struct WidgetItem: Codable {
    let title: String
    let courseName: String
    let colorName: String   // e.g. "pink", turned into a color by AppColors
    let dueDate: Date
}

class WidgetSnapshot {
    static let shared = WidgetSnapshot()

    // Next 15, not just this week, so the widget can roll over at midnight on its own
    let maxItems = 15

    func saveWidgetSnapshot(from assignments: [Assignment]) {
        // Start of today, so things due earlier today still show
        let startOfToday = Calendar.current.startOfDay(for: Date())

        // Keep the ones that aren't done and aren't past due
        var upcoming: [Assignment] = []
        for assignment in assignments {
            if assignment.isCompleted {
                continue
            }
            if assignment.dueDate < startOfToday {
                continue
            }
            upcoming.append(assignment)
        }

        // Soonest first
        upcoming.sort { $0.dueDate < $1.dueDate }

        // Turn the first 15 into widget rows
        var items: [WidgetItem] = []
        for assignment in upcoming.prefix(maxItems) {
            let item = WidgetItem(
                title: assignment.title,
                courseName: NotificationService.shared.shortCourseName(assignment.course?.name ?? ""),   // "Sociology", not "Introduction to Sociology"
                colorName: assignment.course?.color ?? "BrandPrimary",
                dueDate: assignment.dueDate
            )
            items.append(item)
        }

        // Turn the rows into JSON
        guard let data = try? JSONEncoder().encode(items) else {
            print("Couldn't encode the widget snapshot")
            return
        }

        // The shared storage both the app and the widget can read
        let shared = UserDefaults(suiteName: "group.com.aryan.Sylly")
        shared?.set(data, forKey: "upNextItems")

        // Widgets are Pro. The widget can't see ProStore, so it reads this copy.
        shared?.set(UserDefaults.standard.bool(forKey: "isPro"), forKey: "isPro")

        // Tell the widget to redraw with the new list. Free while the app is open.
        WidgetCenter.shared.reloadAllTimelines()
    }
}
