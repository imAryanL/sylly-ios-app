//
//  AssignmentListView.swift
//  Sylly
//
//  The Upcoming / Overdue / Completed lists on a course page. CourseDetailView does the scrolling.
//

import SwiftUI

struct AssignmentListView: View {
    let course: Course
    let onAssignmentTap: (Assignment) -> Void
    let onPlanTap: (Assignment) -> Void

    @Environment(ProStore.self) private var proStore

    private var upcomingAssignments: [Assignment] {
        let today = Calendar.current.startOfDay(for: Date())
        let list = course.assignments.filter { !$0.isCompleted && Calendar.current.startOfDay(for: $0.dueDate) >= today }
        return list.sorted(by: comesFirst)
    }

    private var overdueAssignments: [Assignment] {
        let today = Calendar.current.startOfDay(for: Date())
        let list = course.assignments.filter { !$0.isCompleted && Calendar.current.startOfDay(for: $0.dueDate) < today }
        return list.sorted(by: comesFirst)
    }

    private var completedAssignments: [Assignment] {
        let list = course.assignments.filter { $0.isCompleted }
        return list.sorted(by: comesFirst)
    }

    // Soonest first. Same day → by title, so "Discussion 1" comes before "Discussion 2" every time
    private func comesFirst(_ a: Assignment, _ b: Assignment) -> Bool {
        if a.dueDate != b.dueDate {
            return a.dueDate < b.dueDate
        }
        return a.title.localizedStandardCompare(b.title) == .orderedAscending
    }

    // MARK: - Study Plan Button
    // The soonest exam after today. On exam day there are no days left to plan.
    private var nextExam: Assignment? {
        for assignment in upcomingAssignments {
            let isToday = Calendar.current.isDateInToday(assignment.dueDate)
            if assignment.isExam && !isToday {
                return assignment
            }
        }
        return nil
    }

    // nil means this row gets no button
    private func planButtonTitle(for assignment: Assignment) -> String? {
        // Overdue and completed exams are over, so there's nothing left to study for
        if !upcomingAssignments.contains(assignment) {
            return nil
        }
        // Any exam with a plan can open it, not just the next one
        let sessions = assignment.studySessions ?? []
        if !sessions.isEmpty {
            return "View study plan"
        }
        if assignment.id == nextExam?.id {
            return "Make a study plan"
        }
        return nil
    }

    // Only on "Make a study plan", never on a plan they already have
    private func showsProTag(for assignment: Assignment) -> Bool {
        if planButtonTitle(for: assignment) != "Make a study plan" {
            return false
        }
        return proStore.needsProForStudyPlan()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !upcomingAssignments.isEmpty {
                sectionLabel("UPCOMING", color: .secondary)
                rows(upcomingAssignments, isCompleted: false)
            }

            if !overdueAssignments.isEmpty {
                sectionLabel("OVERDUE", color: .red)
                    .padding(.top, 8)
                rows(overdueAssignments, isCompleted: false)
            }

            if !completedAssignments.isEmpty {
                sectionLabel("COMPLETED", color: .secondary)
                    .padding(.top, 8)
                rows(completedAssignments, isCompleted: true)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 100)   // room to scroll the last row above the tab bar
    }

    private func sectionLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption)
            .fontWeight(.bold)
            .foregroundColor(color)
            .padding(.horizontal)
    }

    // One white card of rows, with a line between rows (not after the last)
    private func rows(_ assignments: [Assignment], isCompleted: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(assignments) { assignment in
                AssignmentDetailRow(
                    assignment: assignment,
                    isCompleted: isCompleted,
                    onTap: { onAssignmentTap(assignment) },
                    planButtonTitle: planButtonTitle(for: assignment),
                    showsProTag: showsProTag(for: assignment),
                    onPlanTap: { onPlanTap(assignment) }
                )
                if assignment.id != assignments.last?.id {
                    Divider()
                }
            }
        }
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .padding(.horizontal)
    }
}

#Preview {
    let course = Course(
        name: "Intro to AI",
        code: "CAP 4630",
        icon: "brain.head.profile",
        color: "brandprimary"
    )

    let overdueAssignment = Assignment(title: "Quiz 1", dueDate: Date(timeIntervalSinceNow: -86400 * 3), type: "quiz")
    let upcomingAssignment = Assignment(title: "Midterm Exam", dueDate: Date(timeIntervalSinceNow: 86400 * 5), type: "exam")
    let completedAssignment = Assignment(title: "Problem Set", dueDate: Date(timeIntervalSinceNow: -86400 * 10), type: "homework", isCompleted: true)

    course.assignments = [overdueAssignment, upcomingAssignment, completedAssignment]

    return ScrollView {
        AssignmentListView(course: course, onAssignmentTap: { _ in }, onPlanTap: { _ in })
    }
    .environment(ProStore())
}
