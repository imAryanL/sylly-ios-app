//
//  StudySession.swift
//  Sylly
//
//  One day of an exam's study plan. An exam with sessions has a plan.
//

import Foundation
import SwiftData

@Model
class StudySession {
    var id: UUID
    var date: Date          // the day to study
    var title: String       // e.g. "Cells and mitosis"
    var steps: [StudyStep]
    var exam: Assignment?   // the exam this is for

    // Done once every step is checked. Computed, so it isn't saved.
    var isDone: Bool {
        if steps.isEmpty {
            return false
        }
        for step in steps {
            if !step.isDone {
                return false
            }
        }
        return true
    }

    init(date: Date, title: String, steps: [StudyStep]) {
        self.id = UUID()
        self.date = date
        self.title = title
        self.steps = steps
    }
}

// MARK: - Study Step
// One checkbox in a session, e.g. "Go over the parts of a cell"
struct StudyStep: Codable {
    var text: String
    var isDone: Bool = false
    var topic: String?    // the topic it's for, nil on review day
}
