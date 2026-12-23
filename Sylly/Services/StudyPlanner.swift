//
//  StudyPlanner.swift
//  Sylly
//
//  Spreads an exam's topics over the days left before it. No Claude, just date math.
//

import Foundation

struct StudyPlanner {

    // MARK: - Pick the Study Days
    // example - 3 topics, 7 days left = Mon, Wed, Fri, and Sunday to review.
    // With 2 or more days, the last one is always the review day.
    func studyDays(topicCount: Int, examDate: Date, today: Date) -> [Date] {
        let calendar = Calendar.current
        let examDay = calendar.startOfDay(for: examDate)
        var firstDay = calendar.startOfDay(for: today)

        // Step 1: If the exam is far away, start two weeks before it
        let twoWeeksBefore = addDays(-14, to: examDay)
        if firstDay < twoWeeksBefore {
            firstDay = twoWeeksBefore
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
    func makeSessions(topics: [String], examDate: Date, today: Date) -> [StudySession] {

        // Step 1: Get the study days
        let days = studyDays(topicCount: topics.count, examDate: examDate, today: today)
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

        // Step 4: Make a session for each day, with one checkbox per topic
        var sessions: [StudySession] = []
        for number in 0..<daysForTopics.count {
            var steps: [StudyStep] = []
            if groups[number].count == 1 {
                // The title is already the topic, so don't repeat it
                steps.append(StudyStep(text: "Go over \(groups[number][0])"))
            } else {
                for topic in groups[number] {
                    steps.append(StudyStep(text: topic))
                }
            }
            let title = sessionTitle(for: groups[number])
            sessions.append(StudySession(date: daysForTopics[number], title: title, steps: steps))
        }

        // Step 5: Add the review session
        if days.count > 1 {
            let reviewSteps = [
                StudyStep(text: "Go over all your topics"),
                StudyStep(text: "Look again at anything that felt hard")
            ]
            sessions.append(StudySession(date: days[days.count - 1], title: "Review everything", steps: reviewSteps))
        }
        return sessions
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
