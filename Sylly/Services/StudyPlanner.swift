//
//  StudyPlanner.swift
//  Sylly
//
//  Spreads an exam's topics over the days left before it. No Claude, just date math.
//

import Foundation
import SwiftData

struct StudyPlanner {

    // MARK: - How Early a Plan Starts
    // A quiz covers less, so two weeks before is too early to remember it
    func daysAhead(for exam: Assignment) -> Int {
        if exam.type.lowercased() == "quiz" {
            return 5
        }
        return 14
    }

    // MARK: - Pick the Study Days
    // example - 3 topics, 7 days left = Mon, Wed, Fri, and Sunday to review.
    // With 2 or more days, the last one is always the review day.
    func studyDays(topicCount: Int, examDate: Date, today: Date, daysAhead: Int = 14) -> [Date] {
        let calendar = Calendar.current
        let examDay = calendar.startOfDay(for: examDate)
        var firstDay = calendar.startOfDay(for: today)

        // Step 1: If the exam is far away, wait until it's closer. Two weeks before, or 5 days for a quiz.
        let earliestDay = addDays(-daysAhead, to: examDay)
        if firstDay < earliestDay {
            firstDay = earliestDay
        }

        // Step 2: Count the days left
        let daysLeft = calendar.dateComponents([.day], from: firstDay, to: examDay).day ?? 0
        if daysLeft < 1 || topicCount < 1 {
            return []
        }
        // Exam is tomorrow, so everything happens today
        if daysLeft == 1 {
            return [firstDay]
        }

        // Step 3: Save the last day for review, the rest are for topics
        let topicDays = daysLeft - 1
        let sessionCount = min(topicCount, topicDays)

        // Step 4: Space the topic days out evenly
        var days: [Date] = []
        for number in 0..<sessionCount {
            let daysFromStart = number * topicDays / sessionCount
            days.append(addDays(daysFromStart, to: firstDay))
        }

        // Step 5: Add the review day, the day before the exam
        days.append(addDays(-1, to: examDay))
        return days
    }

    // MARK: - Make the Sessions
    // Puts the topics onto the study days. Doesn't save anything yet.
    // steps are the ones Claude found in the study guide, for every topic
    func makeSessions(topics: [String], steps: [StudyStep] = [], examDate: Date, today: Date, daysAhead: Int = 14) -> [StudySession] {

        // Step 1: Get the study days
        let days = studyDays(topicCount: topics.count, examDate: examDate, today: today, daysAhead: daysAhead)
        if days.isEmpty {
            return []
        }

        // Step 2: The last day is for review, unless there's only one day
        var daysForTopics = days
        if days.count > 1 {
            daysForTopics.removeLast()
        }

        // Step 3: Split the topics into one group per day, in order
        // example - 8 topics over 3 days = 3, 3, 2
        var groups: [[String]] = Array(repeating: [], count: daysForTopics.count)
        for number in 0..<topics.count {
            let groupNumber = number * daysForTopics.count / topics.count
            groups[groupNumber].append(topics[number])
        }

        // Step 4: Make a session for each day, with its topics' steps
        var sessions: [StudySession] = []
        for number in 0..<daysForTopics.count {
            let daySteps = pickSteps(for: groups[number], from: steps)
            let title = sessionTitle(for: groups[number])
            sessions.append(StudySession(date: daysForTopics[number], title: title, steps: daySteps))
        }

        // Step 5: Add the review session
        if days.count > 1 {
            sessions.append(reviewSession(on: days[days.count - 1]))
        }
        return sessions
    }

    // MARK: - Find the Finished Topics
    // A topic is finished when all of its steps are checked. Doesn't change the plan.
    func finishedTopics(topics: [String], sessions: [StudySession]) -> [String] {
        var finished: [String] = []

        for topic in topics {
            // Step 1: Count the topic's steps, and how many are checked
            var stepCount = 0
            var checkedCount = 0
            for session in sessions {
                for step in session.steps {
                    if step.topic == topic {
                        stepCount += 1
                        if step.isDone {
                            checkedCount += 1
                        }
                    }
                }
            }

            // Step 2: Keep it if they're all checked
            if stepCount > 0 && checkedCount == stepCount {
                finished.append(topic)
            }
        }
        return finished
    }

    // MARK: - Remake the Sessions
    // For a plan that changed. Finished topics stay, the rest go over the days left.
    // Doesn't save anything. Empty means there are no days left, so keep the old plan.
    func remakeSessions(topics: [String], oldSessions: [StudySession], examDate: Date, today: Date, daysAhead: Int = 14) -> [StudySession] {
        let startOfToday = Calendar.current.startOfDay(for: today)

        // Step 1: Stop if the exam is today or over
        if studyDays(topicCount: topics.count, examDate: examDate, today: today).isEmpty {
            return []
        }

        // Step 2: Find the topics that still need studying
        let finished = finishedTopics(topics: topics, sessions: oldSessions)
        var unfinished: [String] = []
        for topic in topics {
            if !finished.contains(topic) {
                unfinished.append(topic)
            }
        }

        // Step 3: Get every step from the old plan, so moved topics keep their steps and checks
        var oldSteps: [StudyStep] = []
        for oldSession in oldSessions {
            oldSteps.append(contentsOf: oldSession.steps)
        }

        // Step 4: Keep the finished topics on their old days
        var sessions: [StudySession] = []
        var finishedToday: [String] = []
        for oldSession in oldSessions.sorted(by: { $0.date < $1.date }) {
            let done = finishedTopics(topics: topics, sessions: [oldSession])
            if done.isEmpty {
                continue
            }
            if oldSession.date < startOfToday {
                let doneSteps = pickSteps(for: done, from: oldSteps)
                sessions.append(StudySession(date: oldSession.date, title: sessionTitle(for: done), steps: doneSteps))
            } else {
                // Finished today, or early for a later day
                finishedToday.append(contentsOf: done)
            }
        }

        // Step 5: Give the unfinished topics new days. If there are none, only the review is left.
        if unfinished.isEmpty {
            sessions.append(reviewSession(on: addDays(-1, to: Calendar.current.startOfDay(for: examDate))))
        } else {
            let tomorrow = addDays(1, to: startOfToday)
            let examIsTomorrow = Calendar.current.isDate(examDate, inSameDayAs: tomorrow)
            let todayIsDone = isTodayDone(oldSessions: oldSessions, finishedToday: finishedToday, today: today)

            // Don't add more to a finished day, unless it's the last one before the exam
            var firstDay = startOfToday
            if todayIsDone && !examIsTomorrow {
                firstDay = tomorrow
            }
            sessions.append(contentsOf: makeSessions(topics: unfinished, steps: oldSteps, examDate: examDate, today: firstDay, daysAhead: daysAhead))
        }
        if finishedToday.isEmpty {
            return sessions
        }

        // Step 6: Put today's finished topics on today's card, or make one
        let finishedSteps = pickSteps(for: finishedToday, from: oldSteps)
        for session in sessions {
            if session.date == startOfToday {
                session.steps = finishedSteps + session.steps
                return sessions
            }
        }
        sessions.append(StudySession(date: startOfToday, title: sessionTitle(for: finishedToday), steps: finishedSteps))
        return sessions
    }

    // MARK: - Move the Plan
    // Call after an exam's date changes. The screen or service calling this does the saving.
    func movePlan(for exam: Assignment, oldDate: Date, context: ModelContext) {
        // Only the time changed, so the study days are still right
        if Calendar.current.isDate(exam.dueDate, inSameDayAs: oldDate) {
            return
        }
        swapPlan(for: exam, context: context)
    }

    // MARK: - Move Missed Days
    // Runs each time the app opens. Topics from a skipped day go onto the days left.
    func moveMissedDays(context: ModelContext) {
        let request = FetchDescriptor<Assignment>()
        guard let assignments = try? context.fetch(request) else { return }

        // Step 1: Remake every plan with a missed day
        var somethingMoved = false
        for assignment in assignments {
            if !assignment.isCompleted && hasMissedDay(assignment) {
                swapPlan(for: assignment, context: context)
                somethingMoved = true
            }
        }
        if !somethingMoved {
            return
        }

        // Step 2: Save them
        do {
            try context.save()
        } catch {
            // Put the plans back, the next open tries again
            context.rollback()
            print("Couldn't move missed days: \(error)")
        }
    }

    // MARK: - Helper: Has a Missed Day
    // True if a day before today still has something unchecked
    private func hasMissedDay(_ exam: Assignment) -> Bool {
        let startOfToday = Calendar.current.startOfDay(for: Date())
        for session in exam.studySessions ?? [] {
            if session.date < startOfToday && !session.isDone {
                return true
            }
        }
        return false
    }

    // MARK: - Helper: Swap the Plan
    // Replaces the old study days with new ones. Doesn't save.
    private func swapPlan(for exam: Assignment, context: ModelContext) {
        // Step 1: Stop if there's no plan
        let oldSessions = exam.studySessions ?? []
        if oldSessions.isEmpty {
            return
        }

        // Step 2: Work out the new days. Empty means none are left, so the plan stays as it is.
        let newSessions = remakeSessions(
            topics: exam.topics ?? [],
            oldSessions: oldSessions,
            examDate: exam.dueDate,
            today: Date(),
            daysAhead: daysAhead(for: exam)
        )
        if newSessions.isEmpty {
            return
        }

        // Step 3: Swap the old days for the new ones
        for oldSession in oldSessions {
            context.delete(oldSession)
        }
        exam.studySessions = newSessions
    }

    // MARK: - Helper: Is Today Done
    // True if something was finished today and nothing on today's card is left
    private func isTodayDone(oldSessions: [StudySession], finishedToday: [String], today: Date) -> Bool {
        if finishedToday.isEmpty {
            return false
        }
        for session in oldSessions {
            if Calendar.current.isDate(session.date, inSameDayAs: today) && !session.isDone {
                return false
            }
        }
        return true
    }

    // MARK: - Helper: Pick Steps
    // The steps for one day's topics. A topic with no steps gets one "Go over" checkbox.
    private func pickSteps(for topics: [String], from steps: [StudyStep]) -> [StudyStep] {
        var daySteps: [StudyStep] = []
        for topic in topics {
            var topicSteps: [StudyStep] = []
            for step in steps {
                if step.topic == topic {
                    topicSteps.append(step)
                }
            }
            if topicSteps.isEmpty {
                topicSteps.append(StudyStep(text: "Go over \(topic)", topic: topic))
            }
            daySteps.append(contentsOf: topicSteps)
        }
        return daySteps
    }

    // MARK: - Helper: Review Session
    private func reviewSession(on date: Date) -> StudySession {
        let steps = [
            StudyStep(text: "Go over all your topics"),
            StudyStep(text: "Look again at anything that felt hard")
        ]
        return StudySession(date: date, title: "Review everything", steps: steps)
    }

    // MARK: - Helper: Session Title
    // "Cell structure", "Cell structure and Mitosis", or "Cell structure + 2 more"
    private func sessionTitle(for topics: [String]) -> String {
        if topics.count == 1 {
            return topics[0]
        } else if topics.count == 2 {
            return "\(topics[0]) and \(topics[1])"
        } else {
            return "\(topics[0]) + \(topics.count - 1) more"
        }
    }

    // MARK: - Helper: Add Days
    private func addDays(_ count: Int, to date: Date) -> Date {
        return Calendar.current.date(byAdding: .day, value: count, to: date) ?? date
    }
}
