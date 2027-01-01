//
//  SundayReviewView.swift
//  Sylly
//
//  The Sunday Review, one page at a time like a story: the cover, the color pages, then "My take".
//

import SwiftUI

struct SundayReviewView: View {

    // MARK: - Properties
    let review: SundayReview
    let date: Date
    let assignmentIDs: [UUID]   // the list Sylly got, its number 1 is the first one
    let due: [Assignment]       // the ones that weren't deleted, soonest first

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    // 0 = the cover
    @State private var currentPage = 0

    // The bars + the X
    private let headerHeight: CGFloat = 62

    // The cover, the color pages and the last page
    private var pageCount: Int {
        review.pages.count + 2
    }

    // MARK: - Body
    var body: some View {
        GeometryReader { screen in
            TabView(selection: $currentPage) {
                ForEach(0..<pageCount, id: \.self) { number in
                    page(number)
                        .padding(.top, headerHeight)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(backgroundColor(for: number))
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            pageTapped(at: location.x, screenWidth: screen.size.width)
                        }
                        .tag(number)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))      // swipe between pages, no dots
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                header
            }
        }
        .statusBarHidden()      // no clock, like an Instagram story
    }

    // MARK: - Taps
    // Left side goes back, the rest goes forward
    private func pageTapped(at x: CGFloat, screenWidth: CGFloat) {
        let leftSide = screenWidth / 3
        if x < leftSide {
            goTo(currentPage - 1)
        } else {
            goTo(currentPage + 1)
        }
    }

    private func goTo(_ number: Int) {
        if number < 0 || number >= pageCount {
            return
        }
        withAnimation {
            currentPage = number
        }
    }

    // MARK: - Pages
    @ViewBuilder
    private func page(_ number: Int) -> some View {
        if number == 0 {
            SundayCoverView(review: review, date: date)
        } else if number == pageCount - 1 {
            SundayTakeView(review: review, date: date, due: due, onDone: { dismiss() })
        } else {
            SundayColorPageView(
                page: review.pages[number - 1],
                assignments: assignments(on: number),
                picture: picture(for: number),
                date: date
            )
        }
    }

    private func assignments(on number: Int) -> [Assignment] {
        // Step 1: Sylly only sent numbers, so turn them into IDs
        var pageIDs: [UUID] = []
        for itemNumber in review.pages[number - 1].numbers {
            if itemNumber >= 1 && itemNumber <= assignmentIDs.count {
                pageIDs.append(assignmentIDs[itemNumber - 1])
            }
        }

        // Step 2: Find those assignments. A deleted one just isn't there.
        var found: [Assignment] = []
        for assignment in due {
            if pageIDs.contains(assignment.id) {
                found.append(assignment)
            }
        }
        return found
    }

    // The color of the class on this page
    private func colorName(for number: Int) -> String {
        return assignments(on: number).first?.course?.color ?? "brandprimary"
    }

    private func picture(for number: Int) -> String {
        if number == 1 {
            return "SyllyMagnify"
        }
        if number == 2 {
            return "SyllyLaptop"
        }
        return "SyllyWhitePhone"
    }

    private func backgroundColor(for number: Int) -> Color {
        if number == 0 {
            return AppColors.paper
        }
        if number == pageCount - 1 {
            return AppColors.background
        }
        // The light blue is the same as Sylly and hard to read on, so blue classes get the darker one
        if colorName(for: number).lowercased() == "brandprimary" {
            return AppColors.reviewBlue
        }
        return AppColors.tileColor(from: colorName(for: number), isDark: colorScheme == .dark)
    }

    // MARK: - Header
    private var headerColor: Color {
        if currentPage == 0 {
            return AppColors.ink
        }
        if currentPage == pageCount - 1 {
            return .primary
        }
        return .white
    }

    private var header: some View {
        VStack(spacing: 6) {
            bars
            HStack {
                // The cover already has the name on it
                if currentPage > 0 {
                    Text("Sunday Review")
                        .font(.headline)
                }
                Spacer()
                SundayCloseButton(color: headerColor)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .foregroundStyle(headerColor)
    }

    private var bars: some View {
        HStack(spacing: 5) {
            ForEach(0..<pageCount, id: \.self) { number in
                Capsule()
                    .frame(height: 4)
                    .opacity(number <= currentPage ? 1 : 0.28)
            }
        }
        // VoiceOver reads one thing, and swiping up or down changes the page
        .accessibilityElement()
        .accessibilityLabel("Page \(currentPage + 1) of \(pageCount)")
        .accessibilityAdjustableAction { direction in
            if direction == .increment {
                goTo(currentPage + 1)
            } else {
                goTo(currentPage - 1)
            }
        }
    }
}

// MARK: - Close Button
// The X. Apple's glass button on iOS 26, a plain one before that.
struct SundayCloseButton: View {
    let color: Color

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if #available(iOS 26.0, *) {
            Button {
                dismiss()
            } label: {
                xmark
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Close")
        } else {
            Button {
                dismiss()
            } label: {
                xmark
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }

    private var xmark: some View {
        Image(systemName: "xmark")
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(color)
    }
}

#if DEBUG
#Preview {
    SundayReviewView(review: .sample, date: Date(), assignmentIDs: [], due: [])
}
#endif
