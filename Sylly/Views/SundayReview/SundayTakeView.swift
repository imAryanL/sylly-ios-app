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

    // Grows with the student's text size
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 40

    // MARK: - Body
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                title
                opinion
                SundayWeekList(date: date, due: due)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            SundayBottomButton(title: "Done", action: onDone)
        }
    }

    // MARK: - Sylly's Opinion
    private var title: some View {
        HStack(spacing: 8) {
            Image(decorative: "SyllyTalking")
                .resizable()
                .scaledToFit()
                .frame(height: 80)
                .padding(.leading, 6)       // so the bubble points right at Sylly
            Text("My take")
                .font(.system(size: titleSize, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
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
}

// MARK: - Bottom Button
// The big blue button. The no internet page uses it too.
struct SundayBottomButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            action()
        } label: {
            Text(title)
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
