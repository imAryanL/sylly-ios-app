//
//  Assignment.swift
//  Sylly
//
//

import Foundation
import SwiftData


@Model   // tells phone to save these individual assignments in the database
class Assignment {
    // info about the specific assignment
    var id: UUID
    var title: String
    var dueDate: Date
    var type: String
    var isCompleted: Bool
    var course: Course?  //   '?' means it's optional, this assignment belongs to a course, but it might exist without one temporarily

    // Stores the Apple Calendar event ID after export.
    // nil = not exported yet, String = already in calendar (prevents duplicates)
    var calendarEventID: String?

    // Canvas's ID for this assignment. nil = scanned or added by hand, not from Canvas
    var canvasID: String?

    // From the scan; nil = fall back to the default reminder ladder / title-only body
    var leadDays: Int?
    var reminderDate: Date?    // when its reminder comes, or already came
    var detail: String?
    var topics: [String]?   // exams + quizzes, for the exam prep plan

    // An exam's study plan, one session per day. Deleting the exam deletes these too.
    @Relationship(deleteRule: .cascade, inverse: \StudySession.exam)
    var studySessions: [StudySession]?

    // Midnight means no time was given — a scan only ever fills in the date.
    // Computed, so SwiftData doesn't store it; it just reads dueDate.
    var hasTime: Bool {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: dueDate)
        return parts.hour != 0 || parts.minute != 0
    }

    // Whole days from today to the due date, below zero when it's overdue.
    // Always use startOfDay() here. Without it, today at 5 PM to Friday at midnight
    // counts as 1 day instead of 2.
    var daysLeft: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dueDay = calendar.startOfDay(for: dueDate)
        return calendar.dateComponents([.day], from: today, to: dueDay).day ?? 0
    }

    var isExam: Bool {
        type.lowercased() == "exam"
    }

    // The label on the color tiles, like "in 2 days"
    var dueText: String {
        if daysLeft == 0 {
            return "Today"
        } else if daysLeft == 1 {
            return "in 1 day"
        } else if daysLeft > 1 && daysLeft < 7 {
            return "in \(daysLeft) days"
        } else if daysLeft >= 7 && daysLeft < 14 {
            return "in 1 week"
        } else if daysLeft >= 14 && daysLeft < 105 {   // up to about 15 weeks
            return "in \(daysLeft / 7) weeks"
        } else {
            // Far away or overdue, so just the date
            return dueDate.formatted(.dateTime.month(.abbreviated).day())
        }
    }

    init(
        title: String,
        dueDate: Date,
        type: String = "homework",    // if AI can't decide on what type it is, the default will always be as "homework"
        isCompleted: Bool = false,    // new assignments start as not finished (false)
        leadDays: Int? = nil,
        detail: String? = nil
    ){
        self.id = UUID()
        self.title = title
        self.dueDate = dueDate
        self.type = type
        self.isCompleted = isCompleted
        self.calendarEventID = nil  // No calendar event yet
        self.leadDays = leadDays
        self.detail = detail
    }
}
