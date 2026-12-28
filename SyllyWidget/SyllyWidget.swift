//
//  SyllyWidget.swift
//  SyllyWidget
//
//  Created by aryan on 12/11/26.
//

import WidgetKit
import SwiftUI

// Copy of WidgetItem in the app's WidgetSnapshot.swift. Keep the two the same.
struct WidgetItem: Codable {
    let title: String
    let courseName: String
    let colorName: String
    let dueDate: Date
}

// Reads the list the app saved in the shared App Group storage
func loadItems() -> [WidgetItem] {
    let shared = UserDefaults(suiteName: "group.com.aryan.Sylly")

    guard let data = shared?.data(forKey: "upNextItems") else {
        return []   // the app hasn't saved anything yet
    }

    guard let items = try? JSONDecoder().decode([WidgetItem].self, from: data) else {
        return []
    }

    return items
}

// Saved by the app next to the list. Nothing saved yet counts as no.
func hasPro() -> Bool {
    let shared = UserDefaults(suiteName: "group.com.aryan.Sylly")
    return shared?.bool(forKey: "isPro") ?? false
}

// Drops anything due before that day
func itemsStillDue(_ items: [WidgetItem], on day: Date) -> [WidgetItem] {
    var stillDue: [WidgetItem] = []
    for item in items {
        if item.dueDate >= day {
            stillDue.append(item)
        }
    }
    return stillDue
}

// Fake items for the widget gallery, so new users see what the widget does
func sampleItems() -> [WidgetItem] {
    let now = Date()
    let day: TimeInterval = 86400
    return [
        WidgetItem(title: "Exam 2", courseName: "Biology", colorName: "pink", dueDate: now),
        WidgetItem(title: "Quiz 6", courseName: "Calculus", colorName: "blue", dueDate: now.addingTimeInterval(2 * day)),
        WidgetItem(title: "Lab Report", courseName: "Chemistry", colorName: "purple", dueDate: now.addingTimeInterval(3 * day))
    ]
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), items: sampleItems())
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        // isPreview = the widget gallery, where the user is picking a widget
        if context.isPreview {
            completion(SimpleEntry(date: Date(), items: sampleItems()))
            return
        }

        let today = Calendar.current.startOfDay(for: Date())
        let entry = SimpleEntry(date: Date(), items: itemsStillDue(loadItems(), on: today), isLocked: !hasPro())
        completion(entry)
    }

    // Now, then one entry at each of the next 7 midnights, so "Tomorrow" turns into "Today" on its own
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        // Free: one locked entry. The app redraws the widget when they get Pro.
        if !hasPro() {
            let lockedEntry = SimpleEntry(date: Date(), items: [], isLocked: true)
            completion(Timeline(entries: [lockedEntry], policy: .never))
            return
        }

        let allItems = loadItems()
        let today = Calendar.current.startOfDay(for: Date())
        var entries: [SimpleEntry] = []

        // Right now
        let nowEntry = SimpleEntry(date: Date(), items: itemsStillDue(allItems, on: today))
        entries.append(nowEntry)

        // Each of the next 7 midnights
        for dayOffset in 1...7 {
            guard let midnight = Calendar.current.date(byAdding: .day, value: dayOffset, to: today) else {
                continue
            }
            let entry = SimpleEntry(date: midnight, items: itemsStillDue(allItems, on: midnight))
            entries.append(entry)
        }

        // After the last midnight, iOS asks for a new timeline
        let timeline = Timeline(entries: entries, policy: .atEnd)
        completion(timeline)
    }

//    func relevances() async -> WidgetRelevances<Void> {
//        // Generate a list containing the contexts this widget is relevant in.
//    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let items: [WidgetItem]
    var isLocked: Bool = false      // true for free users
}

// The widget can't see the app's asset colors, so the course colors live here too
func courseColor(_ name: String) -> Color {
    switch name.lowercased() {
    case "red": return .red
    case "green": return .green
    case "orange": return .orange
    case "blue": return Color(red: 0x05 / 255, green: 0x42 / 255, blue: 0x93 / 255)
    case "pink": return Color(red: 0xFF / 255, green: 0xA3 / 255, blue: 0xDE / 255)
    case "purple": return Color(red: 0x66 / 255, green: 0x33 / 255, blue: 0x99 / 255)
    case "yellow": return Color(red: 0xD0 / 255, green: 0x9A / 255, blue: 0x00 / 255)   // gold, same as the app
    case "black": return .black
    case "gray": return .gray
    default: return Color(red: 0x6C / 255, green: 0xB3 / 255, blue: 0xD6 / 255)   // BrandPrimary
    }
}

// Whole days from the entry's day to the due day. 0 = today, 1 = tomorrow.
func daysUntil(_ dueDate: Date, from day: Date) -> Int {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: day)
    let end = calendar.startOfDay(for: dueDate)
    return calendar.dateComponents([.day], from: start, to: end).day ?? 0
}

// "Today", "Tomorrow", "Wed", or "Dec 18"
func dayLabel(_ dueDate: Date, from day: Date) -> String {
    let days = daysUntil(dueDate, from: day)
    let formatter = DateFormatter()

    if days == 0 {
        return "Today"
    } else if days == 1 {
        return "Tomorrow"
    } else if days < 7 {
        formatter.dateFormat = "EEE"
    } else {
        formatter.dateFormat = "MMM d"
    }
    return formatter.string(from: dueDate)
}

// Same rule as the app's cards: red within 2 days, orange within a week
func urgencyColor(_ dueDate: Date, from day: Date) -> Color {
    let days = daysUntil(dueDate, from: day)

    if days <= 2 {
        return .red
    } else if days <= 7 {
        return .orange
    } else {
        return .gray
    }
}

// Every Sylly picture in the widget. A tinted Home Screen would paint it solid white, so ask for gray there.
struct SyllyPicture: View {
    let name: String

    var body: some View {
        if #available(iOS 18.0, *) {
            Image(name)
                .resizable()
                .widgetAccentedRenderingMode(.desaturated)
                .scaledToFit()
                .accessibilityHidden(true)
        } else {
            Image(name)
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
        }
    }
}

struct SmallWidgetView: View {
    var entry: SimpleEntry

    // Everything after the first item that's due in the next 7 days
    var moreThisWeek: Int {
        var count = 0
        for item in entry.items.dropFirst() {
            if daysUntil(item.dueDate, from: entry.date) < 7 {
                count += 1
            }
        }
        return count
    }

    // Quiet = nothing at all, or the next item is a week or more away
    var isQuiet: Bool {
        guard let first = entry.items.first else { return true }
        return daysUntil(first.dueDate, from: entry.date) >= 7
    }

    var body: some View {
        if isQuiet {
            VStack(spacing: 4) {
                // Same face size as confused Sylly. Max, so it shrinks on small iPhones and the text still fits.
                SyllyPicture(name: "SyllyCalm")
                    .frame(maxWidth: 85, maxHeight: 80)

                if entry.items.isEmpty {
                    Text("Nothing coming up")
                        .font(.system(size: 14, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Nothing due this week")
                        .font(.system(size: 14, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            normalView
        }
    }

    // The usual look: next item, day, and how many more this week
    var normalView: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("UP NEXT")
                .font(.system(size: 11, weight: .bold))
                .kerning(0.6)
                .foregroundStyle(Color(red: 0x2A / 255, green: 0x72 / 255, blue: 0x99 / 255))

            if let first = entry.items.first {
                HStack(spacing: 6) {
                    Circle()
                        .fill(courseColor(first.colorName))
                        .frame(width: 8, height: 8)
                    Text(first.courseName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.top, 12)

                Text(first.title)
                    .font(.system(size: 20, weight: .bold))
                    .lineLimit(2)
                    .padding(.top, 4)

                Text(dayLabel(first.dueDate, from: entry.date))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(urgencyColor(first.dueDate, from: entry.date))
                    .padding(.top, 3)

                Spacer(minLength: 0)

                if moreThisWeek > 0 {
                    Text("+\(moreThisWeek) more this week")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// One line in the medium widget: dot, title, course, day
struct WidgetRow: View {
    var item: WidgetItem
    var day: Date

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(courseColor(item.colorName))
                .frame(width: 8, height: 8)

            // One text, so a long row gets a single "…" at the end instead of a sliver of the course
            (Text(item.title).fontWeight(.semibold) + Text("  " + item.courseName).foregroundStyle(.secondary))
                .font(.system(size: 15))
                .lineLimit(1)

            Spacer(minLength: 0)

            Text(dayLabel(item.dueDate, from: day))
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(urgencyColor(item.dueDate, from: day))
                .fixedSize()   // the day always shows in full, never gets cut
        }
    }
}

struct MediumWidgetView: View {
    var entry: SimpleEntry

    // How many are due in the next 7 days, for the header
    var dueThisWeek: Int {
        var count = 0
        for item in entry.items {
            if daysUntil(item.dueDate, from: entry.date) < 7 {
                count += 1
            }
        }
        return count
    }

    // Only room for 3 rows
    var firstThree: [WidgetItem] {
        return Array(entry.items.prefix(3))
    }

    // Same rule as the small widget: nothing at all, or the next item is a week or more away
    var isQuiet: Bool {
        guard let first = entry.items.first else { return true }
        return daysUntil(first.dueDate, from: entry.date) >= 7
    }

    var body: some View {
        if isQuiet {
            HStack(spacing: 14) {
                SyllyPicture(name: "SyllyCalm")
                    .frame(width: 97)      // same face size as confused Sylly

                VStack(alignment: .leading, spacing: 6) {
                    Text("UP NEXT")
                        .font(.system(size: 11, weight: .bold))
                        .kerning(0.6)
                        .foregroundStyle(Color(red: 0x2A / 255, green: 0x72 / 255, blue: 0x99 / 255))

                    if let next = entry.items.first {
                        Text("Nothing due this week")
                            .font(.system(size: 18, weight: .bold))

                        // What's coming after the quiet stretch
                        Text("Next: " + next.title + " · " + dayLabel(next.dueDate, from: entry.date))   // "Next: Final Exam · Dec 18"
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } else {
                        Text("Nothing coming up")
                            .font(.system(size: 18, weight: .bold))
                    }
                }
                // Not a Spacer, that took half the room and the words wrapped
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            normalView
        }
    }

    // The usual look: header plus the next 3 rows
    var normalView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("UP NEXT")
                    .font(.system(size: 11, weight: .bold))
                    .kerning(0.6)
                    .foregroundStyle(Color(red: 0x2A / 255, green: 0x72 / 255, blue: 0x99 / 255))

                Spacer()

                if dueThisWeek > 0 {
                    Text("\(dueThisWeek) due this week")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 12) {
                // ForEach is SwiftUI's for loop for views
                ForEach(firstThree.indices, id: \.self) { index in
                    WidgetRow(item: firstThree[index], day: entry.date)
                }
            }

            Spacer(minLength: 0)
        }
    }
}

// Lock Screen: just the next item. iOS tints the Lock Screen, so no colors.
struct LockWidgetView: View {
    var entry: SimpleEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let first = entry.items.first {
                // Day sits in the label, so the title gets two lines
                let day = dayLabel(first.dueDate, from: entry.date).uppercased()   // "TODAY", "TUE"
                Text("UP NEXT · " + day)
                    .font(.system(size: 12, weight: .bold))
                    .kerning(0.5)
                    .opacity(0.75)

                Text(first.title)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
            } else {
                Text("UP NEXT")
                    .font(.system(size: 12, weight: .bold))
                    .kerning(0.5)
                    .opacity(0.75)

                Text("Nothing due")
                    .font(.system(size: 15, weight: .semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// What free users see. One view for all three sizes, a tap opens the paywall.
struct LockedWidgetView: View {

    @Environment(\.widgetFamily) var family

    // fullColor = the normal look. A tinted or clear Home Screen paints everything one color.
    @Environment(\.widgetRenderingMode) var renderingMode

    var body: some View {
        if family == .systemMedium {
            mediumView
        } else if family == .accessoryRectangular {
            lockScreenView
        } else {
            smallView
        }
    }

    var smallView: some View {
        VStack(spacing: 6) {
            SyllyPicture(name: "SyllyConfused")       // takes the space that's left, so it shrinks on small iPhones

            Text("Hmm, I'm not sure")
                .font(.system(size: 14, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)     // two lines on small iPhones, never cut

            unlockButton("Unlock with Pro")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(-6)
    }

    var mediumView: some View {
        HStack(spacing: 14) {
            SyllyPicture(name: "SyllyConfused")
                .frame(width: 104)

            VStack(alignment: .leading, spacing: 5) {
                Text("Hmm, I'm not sure")
                    .font(.system(size: 17, weight: .bold))
                Text("Widgets are part of Sylly Pro.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                unlockButton("Tap to unlock")
                    .padding(.top, 5)
            }
            // Not a Spacer, that took half the room and the words wrapped
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity)
    }

    // Same look as LockWidgetView
    var lockScreenView: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("SYLLY PRO")
                .font(.system(size: 12, weight: .bold))
                .kerning(0.5)
                .opacity(0.75)

            Text("Tap to see what's due next")
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Looks like a button, but the whole widget is the tap
    @ViewBuilder
    func unlockButton(_ text: String) -> some View {
        if renderingMode == .fullColor {
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(red: 0x12 / 255, green: 0x29 / 255, blue: 0x3A / 255))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color(red: 0xDD / 255, green: 0xB2 / 255, blue: 0x43 / 255), in: Capsule())     // proGold, same as the app
                .fixedSize()
        } else {
            // The gold would turn white and hide the words, so just an outline
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .overlay(Capsule().stroke(lineWidth: 1))
                .fixedSize()
        }
    }
}

struct SyllyWidgetEntryView : View {
    var entry: Provider.Entry

    // Which size the user picked: small, medium, ...
    @Environment(\.widgetFamily) var family

    var body: some View {
        if entry.isLocked {
            LockedWidgetView()
                .widgetURL(URL(string: "sylly://pro"))      // SyllyApp opens the paywall for this one
        } else if family == .systemMedium {
            MediumWidgetView(entry: entry)
        } else if family == .accessoryRectangular {
            LockWidgetView(entry: entry)
        } else {
            SmallWidgetView(entry: entry)
        }
    }
}

struct SyllyWidget: Widget {
    let kind: String = "SyllyWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            // The widget only runs on iOS 17+, so no older-iOS fallback needed
            SyllyWidgetEntryView(entry: entry)
                .containerBackground(Color(.systemBackground), for: .widget)
        }
        .configurationDisplayName("Up Next")
        .description("What's due next across your courses.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])   // accessoryRectangular = the Lock Screen
    }
}

// Small preview: quiet week, then nothing at all
#Preview(as: .systemSmall) {
    SyllyWidget()
} timeline: {
    SimpleEntry(date: .now, items: [
        WidgetItem(title: "Final Exam", courseName: "Sociology", colorName: "pink", dueDate: .now.addingTimeInterval(10 * 86400))
    ])
    SimpleEntry(date: .now, items: [])
}

// Lock Screen preview: a short title, then a long one (Xcode canvas only)
#Preview(as: .accessoryRectangular) {
    SyllyWidget()
} timeline: {
    SimpleEntry(date: .now, items: [
        WidgetItem(title: "Exam 2", courseName: "Sociology", colorName: "pink", dueDate: .now)
    ])
    SimpleEntry(date: .now, items: [
        WidgetItem(title: "Post Lab Assignment Crossed Aldol Condensation", courseName: "Orgo Lab", colorName: "blue", dueDate: .now.addingTimeInterval(2 * 86400))
    ])
}

// Medium preview: quiet week, then nothing at all
#Preview(as: .systemMedium) {
    SyllyWidget()
} timeline: {
    SimpleEntry(date: .now, items: [
        WidgetItem(title: "Final Exam", courseName: "Sociology", colorName: "pink", dueDate: .now.addingTimeInterval(10 * 86400))
    ])
    SimpleEntry(date: .now, items: [])
}
