//
//  SundayColorPageView.swift
//  Sylly
//
//  One color page of the Sunday Review, like "Start here: Biology midterm". SundayReviewView draws the color.
//

import SwiftUI

struct SundayColorPageView: View {

    // MARK: - Properties
    let page: SundayReviewPage
    let assignments: [Assignment]   // what this page is about, soonest first
    let picture: String

    // Only two sizes on the page: the title, and .title3 for everything else
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 46

    // MARK: - Day
    // "Wednesday", or "Monday to Thursday" when they're on different days
    private var dayText: String {
        guard let first = assignments.first, let last = assignments.last else {
            return ""
        }
        let firstDay = first.dueDate.formatted(.dateTime.weekday(.wide))
        let lastDay = last.dueDate.formatted(.dateTime.weekday(.wide))

        if Calendar.current.isDate(first.dueDate, inSameDayAs: last.dueDate) {
            return firstDay
        }
        return "\(firstDay) to \(lastDay)"
    }

    // MARK: - Class Name
    // Empty when the page mixes classes, then the list says which class each one is for
    private var className: String {
        guard let firstCourse = assignments.first?.course else {
            return ""
        }
        for assignment in assignments {
            if assignment.course?.id != firstCourse.id {
                return ""
            }
        }
        return firstCourse.name
    }

    // "Biology midterm" already says the class, so it doesn't need it again
    private var showsClassName: Bool {
        if className.isEmpty {
            return false
        }
        return !page.title.lowercased().contains(className.lowercased())
    }

    private func listText(for assignment: Assignment) -> String {
        if className.isEmpty, let course = assignment.course {
            return "\(assignment.title), \(course.name)"
        }
        return assignment.title
    }

    // MARK: - Body
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            words
                .layoutPriority(1)      // Sylly shrinks first, not the words
            Spacer(minLength: 16)
            Image(decorative: picture)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 260)
                .frame(maxWidth: .infinity)     // in the middle
        }
        .padding(.horizontal, 16)       // lines up with "Sunday Review" at the top
        .padding(.top, 20)
        .padding(.bottom, 12)
        .foregroundStyle(.white)
    }

    // MARK: - Words
    private var words: some View {
        VStack(alignment: .leading, spacing: 20) {
            // What it is
            VStack(alignment: .leading, spacing: 6) {
                Text(page.label)
                    .fontWeight(.semibold)
                Text(page.title)
                    .font(.system(size: titleSize, weight: .bold))
                    .closeLines()
                    .accessibilityAddTraits(.isHeader)
            }

            // Which class and when
            VStack(alignment: .leading, spacing: 2) {
                if showsClassName {
                    Text(className)
                }
                if !dayText.isEmpty {
                    Text(dayText)
                }
            }
            .fontWeight(.semibold)

            Text(page.reason)

            if assignments.count > 1 {
                list
            }
        }
        .font(.title3)
        .minimumScaleFactor(0.6)
    }

    // The names of everything on this page, 4 at most, in a see-through box
    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(assignments.prefix(4)) { assignment in
                Text(listText(for: assignment))
            }
            if assignments.count > 4 {
                Text("+ \(assignments.count - 4) more")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

#if DEBUG
#Preview {
    SundayColorPageView(page: SundayReview.sample.pages[0], assignments: [], picture: "SyllyMagnify")
        .background(.green)
}
#endif
