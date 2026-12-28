//
//  StudyPlanCounter.swift
//  Sylly
//
//  Remembers how many free study plans this student has made. Deleting a plan doesn't give one back.
//

import Foundation

struct StudyPlanCounter {

    // How many study plans you can make without Pro, for an exam or a quiz
    static let freePlans = 1

    private let saved = KeychainNumber(name: "freeStudyPlansMade")

    func plansMade() -> Int {
        return saved.read()
    }

    func addPlan() {
        saved.addOne()
    }

    #if DEBUG
    func reset() {
        saved.reset()
    }
    #endif
}
