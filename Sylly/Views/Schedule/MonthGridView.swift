//
//  MonthGridView.swift
//  Sylly
//
//  One full month of squares, in the color of the class that has work due.
//  Tapping a day sets selectedDate.
//

import SwiftUI

struct MonthGridView: View {
    // Which month the grid is showing. Separate from selectedDate so the user
    // can browse ahead without changing the day they picked.
    @Binding var displayedMonth: Date

    // The day the user has picked
    @Binding var selectedDate: Date

    // Everything due, so the grid can work out which days get a color
    let assignments: [Assignment]

    // Seven equal-width columns, one per weekday
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    private let weekdayNames = ["S", "M", "T", "W", "T", "F", "S"]

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Body
    var body: some View {
        VStack(spacing: 6) {
            // Month name, with arrows to step back and forward
            HStack(spacing: 0) {
                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                    .font(.headline)

                Spacer()

                arrow(AppIcons.chevronLeft, label: "Previous month", months: -1)
                arrow(AppIcons.chevronRight, label: "Next month", months: 1)
            }
            .padding(.leading, 3)

            // Weekday header
            HStack(spacing: 0) {
                ForEach(weekdayNames.indices, id: \.self) { index in
                    Text(weekdayNames[index])
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // The days themselves
            LazyVGrid(columns: columns, spacing: 5) {
                // Index-based because the blanks are nil and would collide as IDs
                ForEach(monthCells.indices, id: \.self) { index in
                    if let day = monthCells[index] {
                        Button {
                            selectedDate = day
                        } label: {
                            daySquare(for: day)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear   // blank before the 1st
                    }
                }
            }
        }
    }

    // Worked out once instead of on every row
    private var monthCells: [Date?] {
        monthGridCells(for: displayedMonth)
    }

    // MARK: - Arrow
    private func arrow(_ icon: String, label: String, months: Int) -> some View {
        Button {
            if let newMonth = Calendar.current.date(byAdding: .month, value: months, to: displayedMonth) {
                displayedMonth = newMonth
            }
        } label: {
            Image(systemName: icon)
                .fontWeight(.semibold)
                .foregroundColor(AppColors.primary)
                .frame(width: 44, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Day Square
    // The day's number, then "Exam" on an exam day or the class icon on a homework day.
    // More due that day shows as "Exam +", or "+1" next to the icon.
    private func daySquare(for day: Date) -> some View {
        let due = itemsDue(on: day)

        return VStack(spacing: 1) {
            Text(day.formatted(.dateTime.day()))
                .font(.subheadline)
                .fontWeight(.semibold)

            if let first = due.first {
                HStack(spacing: 2) {
                    if first.isExam {
                        Text(due.count > 1 ? "Exam +" : "Exam")
                            .font(.system(size: 10, weight: .bold))
                    } else {
                        Image(systemName: first.course?.icon ?? "doc.text.fill")
                            .font(.system(size: 12))
                        if due.count > 1 {
                            Text("+\(due.count - 1)")
                                .font(.system(size: 11, weight: .bold))
                        }
                    }
                }
                .frame(height: 14)
            }
        }
        .foregroundColor(Calendar.current.isDateInToday(day) ? ClassInfoColors.pill : .primary)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(squareColor(for: due.first))
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .opacity(isPast(day) ? 0.45 : 1)
        .overlay {
            if isSelected(day) {
                // The thin gap keeps it visible on a class with the same blue
                RoundedRectangle(cornerRadius: 15)
                    .stroke(AppColors.primary, lineWidth: 2.5)
                    .padding(-3)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide).month(.wide).day())), \(due.count) due")
        .accessibilityAddTraits(isSelected(day) ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Square Color
    // A soft version of the class color, nothing on a free day
    private func squareColor(for first: Assignment?) -> Color {
        guard let first = first else {
            return .clear
        }
        let color = AppColors.tileColor(from: first.course?.color ?? "brandprimary", isDark: colorScheme == .dark)
        return color.opacity(0.25)
    }

    // MARK: - Helpers
    // Compares by day only, ignoring the time of day
    private func isSelected(_ day: Date) -> Bool {
        Calendar.current.isDate(day, inSameDayAs: selectedDate)
    }

    private func isPast(_ day: Date) -> Bool {
        day < Calendar.current.startOfDay(for: Date())
    }

    // Unfinished work due that day, exams first since the first one gets the square
    private func itemsDue(on day: Date) -> [Assignment] {
        var due: [Assignment] = []
        for assignment in assignments {
            if !assignment.isCompleted && Calendar.current.isDate(assignment.dueDate, inSameDayAs: day) {
                due.append(assignment)
            }
        }
        return examsFirst(due)
    }
}

// MARK: - Preview
// @Previewable gives the preview real state, so taps actually move the selection.
// Fixed to September 2026 so the sample dates always land inside the month shown.
#Preview {
    @Previewable @State var selected = Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 1)) ?? Date()
    @Previewable @State var shownMonth = Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 1)) ?? Date()

    MonthGridView(
        displayedMonth: $shownMonth,
        selectedDate: $selected,
        assignments: [
            Assignment(title: "Midterm Exam",
                       dueDate: Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 10)) ?? Date(),
                       type: "exam"),
            Assignment(title: "Essay Draft",
                       dueDate: Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 17)) ?? Date(),
                       type: "homework"),
            Assignment(title: "Quiz 2",
                       dueDate: Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 17)) ?? Date(),
                       type: "quiz")
        ]
    )
}
