//
//  ScheduleCard.swift
//  Sylly
//
//  One thing due on Calendar, a slim row in the class's color. Tapping it opens the class.
//

import SwiftUI

struct ScheduleCard: View {
    let assignment: Assignment
    @Binding var navigationState: NavigationState

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Body
    var body: some View {
        if let course = assignment.course {
            NavigationLink(destination: CourseDetailView(course: course, navigationState: $navigationState)) {
                cardContent
            }
            .buttonStyle(PressableButtonStyle())
        } else {
            cardContent
        }
    }

    // MARK: - Card Content
    private var cardContent: some View {
        HStack(spacing: 12) {
            Image(systemName: assignment.course?.icon ?? "doc.text.fill")
                .font(.title3)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 1) {
                Text(assignment.title)
                    .font(.callout)
                    .fontWeight(.bold)
                    .lineLimit(2)

                Text(classAndTime)
                    .font(.footnote)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            if assignment.isExam {
                Text("Exam")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.25))
                    .clipShape(Capsule())
                    .fixedSize()
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.tileColor(from: assignment.course?.color ?? "brandprimary", isDark: colorScheme == .dark))
        .cornerRadius(18)
    }

    // MARK: - Helper: Class and Time
    // "Biology", or "Biology, 9:30 AM" if it has a time
    private var classAndTime: String {
        var parts: [String] = []

        if let course = assignment.course {
            parts.append(course.name)
        }
        if assignment.hasTime {
            parts.append(assignment.dueDate.formatted(date: .omitted, time: .shortened))
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Preview
#Preview {
    // Create fake course
    let course = Course(
        name: "Intro to Artificial Intelligence",
        code: "CAP 4630",
        icon: "brain.head.profile",
        color: "brandprimary"
    )

    // Create fake assignment
    let assignment = Assignment(
        title: "Midterm Exam",
        dueDate: Date(),
        type: "exam"
    )
    assignment.course = course

    return ScheduleCard(assignment: assignment, navigationState: .constant(.home))
        .padding()
}
