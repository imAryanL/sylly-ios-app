//
//  SemesterView.swift
//  Sylly
//
//  The rest of the semester, one row per week. Tapping a week opens it in Month.
//

import SwiftUI

// One row: the Sunday it starts on, and what's due that week
struct SemesterWeek: Identifiable {
    let start: Date
    let items: [Assignment]

    var id: Date { start }

    var examCount: Int {
        items.filter { $0.isExam }.count
    }
}

struct SemesterView: View {
    let assignments: [Assignment]
    let onWeekTap: (Date) -> Void   // hands back the day Month should open on

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Body
    var body: some View {
        if weeks.isEmpty {
            EmptyScheduleView()
        } else {
            VStack(spacing: 10) {
                busyMessage

                VStack(spacing: 0) {
                    ForEach(weeks) { week in
                        Button {
                            onWeekTap(firstDay(of: week))
                        } label: {
                            weekRow(for: week)
                        }
                        .buttonStyle(.plain)

                        if week.id != weeks.last?.id {
                            Divider()
                        }
                    }
                }
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(18)
            }
        }
    }

    // MARK: - Week Row
    private func weekRow(for week: SemesterWeek) -> some View {
        HStack(spacing: 8) {
            Text(weekName(week))
                .font(.subheadline)
                .fontWeight(.semibold)
                .frame(width: 74, alignment: .leading)

            if week.items.isEmpty {
                Text("Nothing due")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Spacer(minLength: 0)
            } else {
                HStack(spacing: 3) {
                    ForEach(week.items) { item in
                        block(for: item)
                    }
                    Spacer(minLength: 0)
                }
                Text("\(week.items.count)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(isBusiest(week) ? ClassInfoColors.card : Color.clear)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel(for: week))
        .accessibilityAddTraits(.isButton)
    }

    // One thing due. The squares get thinner on a packed week, so all of them fit
    @ViewBuilder
    private func block(for item: Assignment) -> some View {
        let color = AppColors.tileColor(from: item.course?.color ?? "brandprimary", isDark: colorScheme == .dark)

        if item.isExam {
            Text("Exam")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 41, height: 21)
                .background(color)
                .cornerRadius(7)
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(color)
                .frame(minWidth: 6, maxWidth: 21)
                .frame(height: 21)
        }
    }

    // MARK: - Weeks
    // From this week to the last one with work, without the finished and overdue
    private var weeks: [SemesterWeek] {
        let calendar = Calendar.current

        // Step 1: What's still ahead, soonest first
        let work = unfinishedWork(in: assignments, from: Date())
        guard let last = work.last else {
            return []
        }

        // Step 2: Find this week's Sunday, same as the Month grid
        let today = calendar.startOfDay(for: Date())
        let daysSinceSunday = calendar.component(.weekday, from: today) - 1
        var start = calendar.date(byAdding: .day, value: -daysSinceSunday, to: today) ?? today

        // Step 3: One week at a time. The limit is for a date with the wrong year
        var list: [SemesterWeek] = []
        while start <= last.dueDate && list.count < 30 {
            guard let nextStart = calendar.date(byAdding: .day, value: 7, to: start) else {
                break
            }
            let items = work.filter { $0.dueDate >= start && $0.dueDate < nextStart }
            list.append(SemesterWeek(start: start, items: examsFirst(items)))
            start = nextStart
        }
        return list
    }

    // The first day with work, or the Sunday on a free week
    private func firstDay(of week: SemesterWeek) -> Date {
        guard var firstDay = week.items.first?.dueDate else {
            return week.start
        }
        for item in week.items {
            if item.dueDate < firstDay {
                firstDay = item.dueDate
            }
        }
        return firstDay
    }

    // MARK: - Busiest Weeks
    // The weeks with the most due. Under 4 things isn't really busy
    private var busiestWeeks: [SemesterWeek] {
        var most = 0
        for week in weeks {
            if week.items.count > most {
                most = week.items.count
            }
        }

        if most < 4 {
            return []
        }
        return weeks.filter { $0.items.count == most }
    }

    private func isBusiest(_ week: SemesterWeek) -> Bool {
        busiestWeeks.contains { $0.id == week.id }
    }

    // MARK: - Sylly's Message
    private var busyMessage: SyllyMessage {
        let busiest = busiestWeeks
        guard let first = busiest.first else {
            return SyllyMessage(title: "No big weeks ahead", detail: "Just a few things at a time. I like it.")
        }
        let count = first.items.count

        if busiest.count == 1 {
            return SyllyMessage(title: "Your busiest week: \(weekName(first))", detail: "\(dueText(for: first)) \(tip(for: first))")
        } else if busiest.count == 2 {
            return SyllyMessage(title: "2 big weeks: \(weekName(first)) and \(weekName(busiest[1]))", detail: "\(count) things due in each. \(tip(for: first))")
        } else {
            return SyllyMessage(title: "\(busiest.count) big weeks ahead", detail: "\(weekName(first)) is first, with \(count) things due. One at a time.")
        }
    }

    // Too late to start early when it's already this week
    private func tip(for week: SemesterWeek) -> String {
        if week.start <= Date() {
            return "One at a time."
        }
        return "I'd start early."
    }

    // "7 things due, and 2 are exams."
    private func dueText(for week: SemesterWeek) -> String {
        if week.examCount == 0 {
            return "\(week.items.count) things due."
        } else if week.examCount == 1 {
            return "\(week.items.count) things due, and 1 is an exam."
        }
        return "\(week.items.count) things due, and \(week.examCount) are exams."
    }

    // MARK: - Labels
    // "This week", or the Sunday it starts on
    private func weekName(_ week: SemesterWeek) -> String {
        if week.start <= Date() {
            return "This week"
        }
        return week.start.formatted(.dateTime.month(.abbreviated).day())
    }

    // VoiceOver reads this instead of the colors
    private func spokenLabel(for week: SemesterWeek) -> String {
        var label = "\(weekName(week)), \(week.items.count) due"
        if week.examCount == 1 {
            label += ", 1 exam"
        } else if week.examCount > 1 {
            label += ", \(week.examCount) exams"
        }
        return label
    }
}

// MARK: - Preview
#Preview {
    SemesterView(
        assignments: [
            Assignment(title: "Midterm", dueDate: Date().addingTimeInterval(86400 * 8), type: "exam"),
            Assignment(title: "Essay", dueDate: Date().addingTimeInterval(86400 * 9))
        ],
        onWeekTap: { _ in }
    )
    .padding()
    .background(AppColors.background)
}
