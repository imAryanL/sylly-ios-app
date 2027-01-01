//
//  SundayCoverView.swift
//  Sylly
//
//  The front page of the Sunday Review, drawn like a newspaper. The same in dark mode.
//

import SwiftUI

struct SundayCoverView: View {

    // MARK: - Properties
    let review: SundayReview
    let date: Date      // the day it was written

    // These grow with the student's text size
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize = 43
    @ScaledMetric(relativeTo: .title2) private var leadSize = 23

    // MARK: - Body
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                NewspaperTop(date: date)

                headline
                    .padding(.top, 13)

                Image(decorative: "SyllyReporter")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 280)
                    .padding(.top, 16)

                lead
                    .padding(.top, 14)
                inside
                    .padding(.top, 15)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(AppColors.ink)
        .background(AppColors.paper)
    }

    // MARK: - Headline
    private var headline: some View {
        Text(review.headline)
            .font(.system(size: headlineSize, weight: .heavy, design: .serif))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
            .closeLines()
    }

    // MARK: - What to Start With
    private var lead: some View {
        // The first part is bold, like "Start with Biology."
        (Text(review.start).fontWeight(.bold) + Text(" ") + Text(review.why))
            .font(.system(size: leadSize, design: .serif))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Inside
    // What's on the next pages. The cover is page 1, so they start at 2.
    private var inside: some View {
        VStack(alignment: .leading, spacing: 6) {
            line(height: 1)
                .opacity(0.3)
                .padding(.bottom, 5)

            Text("Inside")
                .fontWeight(.heavy)

            ForEach(review.pages.indices, id: \.self) { index in
                HStack {
                    Text(review.pages[index].title)
                    Spacer()
                    Text("\(index + 2)")
                }
            }
        }
        .font(.system(.body, design: .serif))
    }

    private func line(height: CGFloat) -> some View {
        Rectangle()
            .fill(AppColors.ink)
            .frame(height: height)
    }
}

// MARK: - Top of the Page
// The newspaper's name and the date. The loading screen uses it too.
struct NewspaperTop: View {
    let date: Date

    @ScaledMetric(relativeTo: .title) private var nameSize = 32

    var body: some View {
        VStack(spacing: 10) {
            Text("The Sunday Review")
                .font(.system(size: nameSize, weight: .heavy, design: .serif))
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            VStack(spacing: 4) {
                line
                HStack {
                    Text(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))    // "Sunday, January 17"
                    Spacer()
                    Text("By Sylly")
                }
                .font(.system(.footnote, design: .serif))
                line
            }
        }
    }

    private var line: some View {
        Rectangle()
            .fill(AppColors.ink)
            .frame(height: 1.5)
    }
}

// MARK: - Close Lines
// For the big titles, like a real front page. Only iOS 26 and up can do it.
extension View {
    @ViewBuilder
    func closeLines() -> some View {
        if #available(iOS 26.0, *) {
            self.lineHeight(.multiple(factor: 0.98))
        } else {
            self
        }
    }
}

// MARK: - Sample
// For the preview and the TESTING section, so it doesn't cost credits
#if DEBUG
extension SundayReview {
    // The sample is about this Sunday in my own classes
    static let sampleDate = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 17, hour: 18)) ?? Date()

    static let sample = SundayReview(
        headline: "Two Midterms, Two Days",
        start: "Start with Biology.",
        why: "World History is the very next day.",
        pages: [
            SundayReviewPage(label: "Start here", numbers: [5], title: "Biology midterm", reason: "It's the first of two midterms this week."),
            SundayReviewPage(label: "Then", numbers: [6], title: "World History midterm", reason: "The day after Biology. Study a little of both each day."),
            SundayReviewPage(label: "Quick ones", numbers: [1, 2, 3], title: "3 discussion posts", reason: "Biological Bases takes no late work, so get these in first.")
        ],
        myTake: [
            "Whoever scheduled this week owes you a snack. **Tonight:** finish the 3 posts, then start Biology.",
            "Monday, study Biology and History, and look at Quiz 1. **Open the JavaScript Project early**, so Friday isn't a hostage situation."
        ]
    )
}
#endif

#if DEBUG
#Preview {
    SundayCoverView(review: .sample, date: Date())
}
#endif
