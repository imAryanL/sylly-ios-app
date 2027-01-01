//
//  SundayWeekList.swift
//  Sylly
//
//  Everything that's due, split into "This week" and "Coming up".
//  "My take" and the no internet page both use it.
//

import SwiftUI

struct SundayWeekList: View {

    // MARK: - Properties
    let date: Date              // the day of the review
    let due: [Assignment]       // the next 2 weeks, soonest first

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - This Week and Coming Up
    // This week goes through the next Sunday, the rest is "Coming up"
    private var nextWeekStart: Date {
        let calendar = Calendar.current
        let sunday = calendar.nextDate(after: date, matching: DateComponents(weekday: 1), matchingPolicy: .nextTime) ?? date
        return calendar.date(byAdding: .day, value: 1, to: sunday) ?? date
    }

    private var dueThisWeek: [Assignment] {
        due.filter { $0.dueDate < nextWeekStart }
    }

    private var dueLater: [Assignment] {
        due.filter { $0.dueDate >= nextWeekStart }
    }

    // MARK: - Body
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            list("This week", dueThisWeek)
            list("Coming up", dueLater)
        }
    }

    // MARK: - One Part of the List
    @ViewBuilder
    private func list(_ name: String, _ assignments: [Assignment]) -> some View {
        if !assignments.isEmpty {
            Text(name)
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.leading, 16)
                .padding(.top, 22)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(assignments) { assignment in
                    row(assignment)
                    // A line between rows, not after the last one
                    if assignment.id != assignments.last?.id {
                        Divider()
                            .padding(.leading, 62)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 24))
        }
    }

    private func row(_ assignment: Assignment) -> some View {
        let colorName = assignment.course?.color ?? "brandprimary"

        return HStack(spacing: 12) {
            Image(systemName: assignment.course?.icon ?? "book.closed.fill")
                .font(.system(size: 16))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(AppColors.tileColor(from: colorName, isDark: colorScheme == .dark))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 1) {
                Text(assignment.title)
                    .fontWeight(.semibold)
                if let course = assignment.course {
                    Text(course.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(assignment.dueDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))    // "Wed, Jan 20"
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}
