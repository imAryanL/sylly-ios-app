//
//  SundayTakeView.swift
//  Sylly
//
//  The last page of the Sunday Review: Sylly's opinion, then everything that's due.
//

import SwiftUI

struct SundayTakeView: View {

    // MARK: - Properties
    let review: SundayReview
    let date: Date              // the day it was written
    let due: [Assignment]       // the next 2 weeks, soonest first
    let onDone: () -> Void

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
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                title
                opinion
                list("This week", dueThisWeek)
                list("Coming up", dueLater)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            doneButton
        }
    }

    // MARK: - Sylly's Opinion
    private var title: some View {
        HStack(spacing: 14) {
            Image(decorative: "SyllyWaving")
                .resizable()
                .scaledToFit()
                .frame(height: 96)
            Text("My take")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
        }
    }

    // A speech bubble, so it looks like Sylly is saying it
    private var opinion: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(review.myTake, id: \.self) { paragraph in
                Text(withBold(paragraph))
            }
        }
        .font(.body)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .background(alignment: .topLeading) {
            bubbleTail
        }
    }

    // A turned square behind the bubble. Only its top corner shows, pointing at Sylly.
    private var bubbleTail: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(.secondarySystemGroupedBackground))
            .frame(width: 24, height: 24)
            .rotationEffect(.degrees(45))
            .offset(x: 34, y: -9)
    }

    // Turns **tonight** into bold
    private func withBold(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        do {
            return try AttributedString(markdown: text, options: options)
        } catch {
            return AttributedString(text)
        }
    }

    // MARK: - The List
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

    // MARK: - Done
    private var doneButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onDone()
        } label: {
            Text("Done")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(AppColors.deepBlue)
                .clipShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .background(AppColors.background)
    }
}

#if DEBUG
#Preview {
    SundayTakeView(review: .sample, date: Date(), due: [], onDone: {})
        .background(AppColors.background)
}
#endif
