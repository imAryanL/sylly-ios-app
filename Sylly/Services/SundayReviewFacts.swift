//
//  SundayReviewFacts.swift
//  Sylly
//
//  The facts Sylly gets for the Sunday Review. No professor info and no syllabus text.
//

import Foundation

// One thing that's due
struct SundayReviewItem: Codable {
    let number: Int         // Claude answers with this number
    let title: String
    let className: String
    let type: String        // "exam", "quiz", "homework", "project"
    let dueDate: String     // e.g. "Thursday, January 21"
    let hasStudyPlan: Bool
}

// One class, nil = the syllabus didn't say
struct SundayReviewClass: Codable {
    let name: String
    let gradeWeights: [ParsedGradeWeight]?
    let latePolicy: String?
}

// Everything Sylly gets, in one message
struct SundayReviewMessage: Codable {
    let today: String
    let items: [SundayReviewItem]
    let classes: [SundayReviewClass]
}

struct SundayReviewFacts {

    // MARK: - What's Due
    // Unfinished work from the day they open it through the next 2 weeks, soonest first
    func dueAssignments(from day: Date, in assignments: [Assignment]) -> [Assignment] {
        let calendar = Calendar.current

        // Today counts too, since a lot of homework is due Sunday night
        let firstDay = calendar.startOfDay(for: day)

        // Today + 14 more days
        guard let endDay = calendar.date(byAdding: .day, value: 15, to: firstDay) else {
            return []
        }

        var due: [Assignment] = []
        for assignment in assignments {
            if assignment.isCompleted {
                continue
            }
            if assignment.dueDate < firstDay || assignment.dueDate >= endDay {
                continue
            }
            // A 9 AM exam is already over at 6 PM
            if assignment.hasTime && assignment.dueDate < day {
                continue
            }
            due.append(assignment)
        }

        // Same day goes by name, so "Discussion 1" is before "Discussion 2"
        due.sort { first, second in
            if first.dueDate == second.dueDate {
                return first.title.localizedStandardCompare(second.title) == .orderedAscending
            }
            return first.dueDate < second.dueDate
        }
        return due
    }

    // MARK: - Items
    // Numbers what's due: 1, 2, 3...
    func makeItems(from due: [Assignment]) -> [SundayReviewItem] {
        var items: [SundayReviewItem] = []
        var number = 1

        for assignment in due {
            let sessions = assignment.studySessions ?? []

            let item = SundayReviewItem(
                number: number,
                title: assignment.title,
                className: assignment.course?.name ?? "No class",
                type: assignment.type,
                dueDate: dayText(assignment.dueDate),
                hasStudyPlan: !sessions.isEmpty
            )
            items.append(item)
            number += 1
        }
        return items
    }

    // MARK: - Classes
    // Each class once, even with 5 things due
    func makeClasses(from due: [Assignment]) -> [SundayReviewClass] {
        var classes: [SundayReviewClass] = []
        var addedIDs: [UUID] = []

        for assignment in due {
            guard let course = assignment.course else {
                continue
            }
            if addedIDs.contains(course.id) {
                continue
            }

            let classFacts = SundayReviewClass(
                name: course.name,
                gradeWeights: course.gradeWeights,
                latePolicy: course.latePolicy
            )
            classes.append(classFacts)
            addedIDs.append(course.id)
        }
        return classes
    }

    // MARK: - The Message
    // Puts it all together as JSON text, ready for ClaudeService
    func makeMessage(on day: Date, for assignments: [Assignment]) throws -> String {
        let due = dueAssignments(from: day, in: assignments)

        let message = SundayReviewMessage(
            today: dayText(day),
            items: makeItems(from: due),
            classes: makeClasses(from: due)
        )
        let data = try JSONEncoder().encode(message)
        return String(decoding: data, as: UTF8.self)
    }

    // "Thursday, January 21"
    private func dayText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter.string(from: date)
    }

    // MARK: - Print the Facts
    // For the TESTING section: prints today's facts in Xcode
    #if DEBUG
    func printFacts(from assignments: [Assignment]) {
        let due = dueAssignments(from: Date(), in: assignments)

        print("SUNDAY FACTS: \(due.count) things due")
        for item in makeItems(from: due) {
            print(item)
        }
        for classFacts in makeClasses(from: due) {
            print(classFacts)
        }
        print("END OF SUNDAY FACTS")
    }
    #endif
}
