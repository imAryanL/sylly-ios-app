//
//  SundayReviewCounter.swift
//  Sylly
//
//  Remembers if this student already got their free Sunday Review.
//

import Foundation

struct SundayReviewCounter {

    // How many Sunday Reviews you can get without Pro
    static let freeReviews = 1

    private let saved = KeychainNumber(name: "freeSundayReviewsUsed")

    func reviewsUsed() -> Int {
        return saved.read()
    }

    func addReview() {
        saved.addOne()
    }

    #if DEBUG
    func reset() {
        saved.reset()
    }
    #endif
}
