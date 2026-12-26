//
//  CourseCard.swift
//  Sylly
//
//

import SwiftUI

// One class on Home, a tile in the class's own color
struct CourseCard: View {

    let course: Course

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Body
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {

            // Icon on the left, when it's due on the right
            HStack(alignment: .top) {
                Image(systemName: course.icon)
                    .font(.title)
                    .frame(height: 34)

                Spacer(minLength: 4)

                if let nextAssignment = getNextAssignment() {
                    Text(dueText(for: nextAssignment))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.25))
                        .clipShape(Capsule())
                }
            }

            Spacer(minLength: 0)

            Text(course.name)
                .font(.callout)
                .fontWeight(.bold)
                .lineLimit(2)

            // Long names stop at two lines, the course page shows the rest
            Text(getNextAssignment()?.title ?? "No upcoming assignments")
                .font(.footnote)
                .lineLimit(2)
        }
        .multilineTextAlignment(.leading)
        .foregroundColor(.white)
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .leading)
        .background(tileColor)
        .cornerRadius(18)
    }

    // MARK: - Helper: Tile Color
    private var tileColor: Color {
        // A black tile would disappear on the black background in dark mode
        if course.color.lowercased() == "black" && colorScheme == .dark {
            return Color(.systemGray5)
        }
        return AppColors.color(from: course.color)
    }

    // MARK: - Helper: Next Assignment
    private func getNextAssignment() -> Assignment? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())  // Get today's date at midnight

        let upcoming = course.assignments
            // Filter: Only show incomplete assignments that are due in the future (not overdue)
            .filter { !$0.isCompleted && calendar.startOfDay(for: $0.dueDate) >= today }
            // Sort: Put the assignments in order by date (soonest first)
            .sorted { $0.dueDate < $1.dueDate }
        // Picking the very first upcoming assignment from the sorted list
        return upcoming.first
    }

    // MARK: - Helper: Due Text
    private func dueText(for assignment: Assignment) -> String {
        let calendar = Calendar.current

        // IMPORTANT: Always use startOfDay() when comparing dates!
        // Without it, time components affect the day count.
        // Example: If today is Feb 11 at 5:00 PM and due date is Feb 13 at midnight,
        // the difference might be 1.7 days, which rounds down to 1 instead of 2.
        // startOfDay() sets both to 00:00:00, giving a pure day count (2 days).
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: assignment.dueDate)).day ?? 0

        // For close assignments, show relative time
        if days == 0 {
            return "Due today"
        } else if days == 1 {
            return "in 1 day"
        } else if days > 1 && days < 7 {
            return "in \(days) days"
        } else if days >= 7 && days < 14 {
            return "in 1 week"
        } else if days >= 14 && days < 105 { // ~15 weeks: show relative time
            return "in \(days / 7) weeks"
        } else {
            // For far away assignments or past due, just show the date
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: assignment.dueDate)
        }
    }
}

// MARK: - Preview
#Preview {

    // Mock data to view the preview window screen
    let course = Course(
        name: "Intro to AI",
        code: "CAP 4630",
        icon: "brain.head.profile",
        color: "BrandPrimary"
    )
    
    // show the CourseCard using that fake data
    return CourseCard(course: course)
        .frame(width: 180) // About the size it gets on Home
}
