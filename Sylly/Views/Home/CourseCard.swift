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
                    Text(nextAssignment.dueText)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)    // "in 14 weeks" is too wide with large text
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
        .background(AppColors.tileColor(from: course.color, isDark: colorScheme == .dark))
        .cornerRadius(18)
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
