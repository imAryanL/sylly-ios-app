//
//  SundayReviewLoader.swift
//  Sylly
//
//  Opens first. Shows this week's saved Sunday Review, or asks Sylly to write one.
//

import SwiftUI

struct SundayReviewLoader: View {

    // MARK: - Properties
    let assignments: [Assignment]
    let date: Date

    @Environment(ProStore.self) private var proStore
    @Environment(\.dismiss) private var dismiss

    // Empty until there's a review to show
    @State private var saved: SavedSundayReview?

    // The list Sylly got. Its numbers only match this one.
    @State private var due: [Assignment] = []

    // What Sylly says when it couldn't write it
    @State private var errorText: String?

    // So opening it once never pays twice
    @State private var hasStarted = false

    // True when they need Pro to get a new one
    @State private var showPaywall = false

    // Same as the story, so nothing jumps when it opens
    private let headerHeight: CGFloat = 62

    // MARK: - Body
    var body: some View {
        ZStack {
            if let saved {
                SundayReviewView(review: saved.review, date: saved.date, assignmentIDs: saved.assignmentIDs, due: due)
            } else if let errorText {
                SundayOfflineView(message: errorText, date: date, due: due, onTryAgain: startWriting)
                    .padding(.top, headerHeight)
                    .background(AppColors.background)
                    .overlay(alignment: .topTrailing) {
                        closeButton(color: .primary)
                    }
            } else if showPaywall {
                PaywallView(isForSundayReview: true, onClose: paywallClosed)
            } else {
                SundayLoadingView(date: date)
                    .padding(.top, headerHeight)
                    .background(AppColors.paper)
                    .overlay(alignment: .topTrailing) {
                        closeButton(color: AppColors.ink)
                    }
            }
        }
        .statusBarHidden(!showPaywall)
        .onAppear {
            if hasStarted {
                return
            }
            hasStarted = true
            openReview()
        }
    }

    // MARK: - Close
    // The same spot as the X on the story
    private func closeButton(color: Color) -> some View {
        SundayCloseButton(color: color)
            .padding(.top, 14)
            .padding(.trailing, 16)
    }

    // MARK: - Open
    private func openReview() {
        // Already wrote this week's, so no loading and no internet needed
        if let thisWeek = SundayReviewStore().load(on: date, isPro: proStore.isPro) {
            due = findAssignments(with: thisWeek.assignmentIDs)
            saved = thisWeek
            return
        }

        // The free one is used up
        if proStore.needsProForSundayReview() {
            showPaywall = true
            return
        }

        startWriting()
    }

    // If they bought Pro, Sylly writes it right away. If not, everything closes.
    private func paywallClosed() {
        if proStore.isPro {
            startWriting()
        } else {
            dismiss()
        }
    }

    // Keeps going if they close the screen, so it still gets saved
    private func startWriting() {
        errorText = nil
        showPaywall = false
        Task {
            await writeReview()
        }
    }

    // The saved list without the deleted ones, soonest first
    private func findAssignments(with ids: [UUID]) -> [Assignment] {
        var found: [Assignment] = []
        for id in ids {
            for assignment in assignments {
                if assignment.id == id {
                    found.append(assignment)
                }
            }
        }

        // A date could have changed since Sunday
        found.sort { $0.dueDate < $1.dueDate }
        return found
    }

    // MARK: - Ask Sylly
    private func writeReview() async {
        // Step 1: Get what's due, and remember the IDs in the same order
        let facts = SundayReviewFacts()
        due = facts.dueAssignments(from: date, in: assignments)

        var ids: [UUID] = []
        for assignment in due {
            ids.append(assignment.id)
        }

        do {
            // Step 2: Ask Sylly
            let message = try facts.makeMessage(on: date, for: due)
            let isFree = !proStore.isPro
            let answer = try await ClaudeService().writeSundayReview(from: message, isFree: isFree)

            // Step 3: Save it
            let newReview = SavedSundayReview(review: answer, date: date, assignmentIDs: ids)
            SundayReviewStore().save(newReview)

            // Step 4: Count the free one. A week with nothing due doesn't use it up.
            if isFree && !ids.isEmpty {
                SundayReviewCounter().addReview()
            }

            withAnimation {
                saved = newReview
            }
        } catch ClaudeError.needsPro {
            // The free ones are turned off in the Worker
            showPaywall = true
        } catch {
            print("Sunday Review error: \(error.localizedDescription)")

            // URLError = the phone couldn't reach Sylly
            if error is URLError {
                errorText = "I need the internet to write this one."
            } else {
                errorText = "I couldn't write this one."
            }
        }
    }
}
