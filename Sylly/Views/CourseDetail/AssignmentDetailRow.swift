//
//  AssignmentDetailRow.swift
//  Sylly
//
//

import SwiftUI

struct AssignmentDetailRow: View {
    let assignment: Assignment
    let isCompleted: Bool
    let onTap: () -> Void

    // "Make a study plan" or "View study plan". nil = no button, which is most rows
    var planButtonTitle: String? = nil
    var showsProTag: Bool = false
    var onPlanTap: () -> Void = { }

    var body: some View {
        // Top aligned so the icon stays with the title when it wraps
        HStack(alignment: .top, spacing: 12) {
            if isCompleted {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.green)
                    .frame(width: 36, height: 36)
                    .background(Color.green.opacity(0.15))
                    .cornerRadius(10)
            } else {
                Image(systemName: typeIcon())
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AppColors.primary)
                    .frame(width: 36, height: 36)
                    .background(AppColors.primary.opacity(0.15))
                    .cornerRadius(10)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(assignment.title)
                    .font(.body)
                    .foregroundColor(isCompleted ? .secondary : .primary)

                // e.g. "Feb 12 • Exam • Chapters 1–4, cell membrane"
                Text(detailLine())
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)

                if let planButtonTitle = planButtonTitle {
                    planButton(planButtonTitle)
                }
            }

            Spacer()

            Image(systemName: AppIcons.chevronRight)
                .foregroundColor(.gray)
                .font(.caption)
                .frame(height: 36)   // level with the first line of the title
        }
        .padding()
        .contentShape(Rectangle())      // without this, the empty part of the row ignores taps
        .onTapGesture {
            onTap()
        }
    }

    // MARK: - Study Plan Button
    private func planButton(_ title: String) -> some View {
        Button(action: onPlanTap) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(ClassInfoColors.navy)
                if showsProTag {
                    ProBadge()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(ClassInfoColors.card)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
    }

    private func typeIcon() -> String {
        switch assignment.type.lowercased() {
        case "exam": return "doc.text.fill"
        case "quiz": return "checklist"
        case "homework": return "books.vertical.fill"
        case "project": return "square.stack.3d.up.fill"
        default: return "doc.fill"
        }
    }

    private func detailLine() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        var date = formatter.string(from: assignment.dueDate)

        // The syllabus only gave a week, so the date is that week's Monday, not the real day
        if let detail = assignment.detail, detail.hasPrefix("Week of") {
            date = "Week of " + date
        }

        var line = "\(date) • \(assignment.type.capitalized)"

        // Topics only come from the scan, for exams and quizzes
        if let topics = assignment.topics, !topics.isEmpty {
            line += " • " + topics.joined(separator: ", ")
        }
        return line
    }
}

#Preview {
    // Show two example rows for testing: one completed, one upcoming
    VStack {
        // Example 1: Upcoming assignment
        AssignmentDetailRow(
            assignment: Assignment(title: "Midterm Exam", dueDate: Date(), type: "exam"),
            isCompleted: false,
            onTap: { }
        )

        // Visual divider between rows
        Divider()

        // Example 2: Completed assignment
        AssignmentDetailRow(
            assignment: Assignment(title: "Quiz 1", dueDate: Date(), type: "quiz"),
            isCompleted: true,
            onTap: { }
        )
    }
    .background(Color(UIColor.secondarySystemBackground))
}
