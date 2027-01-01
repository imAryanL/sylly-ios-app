//
//  NotificationService.swift
//  Sylly
//
//  Due-date reminders, study reminders and the Sunday Review. All local to the phone.
//

import Foundation
import UserNotifications
import SwiftData

// A reminder that's ready, but not booked with iOS yet
struct WaitingReminder {
    let date: Date
    let request: UNNotificationRequest
}

class NotificationService {
    static let shared = NotificationService()

    // refreshAll fills this list, then books it
    private var waitingReminders: [WaitingReminder] = []

    // Study reminders go out at 4pm, after most classes and before the 6pm ones
    let studyReminderHour = 16

    // The popup only shows the first time, after that iOS just returns the answer
    func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            print("Notification permission failed: \(error.localizedDescription)")
            return false
        }
    }

    // Settings needs this: once denied, only the iOS Settings app can turn them back on
    func currentStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    // Fallback days-before by type, when the scan didn't give its own number
    func defaultLeadDays(for type: String) -> Int {
        switch type.lowercased() {
        case "exam":
            return 7
        case "project":
            return 5
        case "quiz":
            return 3
        default:
            return 1
        }
    }

    // Normal reminder day already passed: next 6pm before it's due, or nil
    func lateReminderDate(before dueDate: Date) -> Date? {
        let calendar = Calendar.current
        let now = Date()

        guard var candidate = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now) else {
            return nil
        }

        // 6pm today is already gone, so aim for tomorrow
        if candidate < now {
            guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: candidate) else {
                return nil
            }
            candidate = tomorrow
        }

        // Next 6pm is past the deadline, so an hour from now instead
        if candidate >= dueDate {
            guard let soon = calendar.date(byAdding: .hour, value: 1, to: now) else {
                return nil
            }

            if soon >= dueDate {
                return nil
            }

            return soon
        }

        return candidate
    }

    // One reminder at 6pm, a few days before. It only comes once.
    func scheduleReminder(for assignment: Assignment) {
        // The scan's number if it's 1–30, otherwise the default by type
        var leadDays = defaultLeadDays(for: assignment.type)
        if let scannedLeadDays = assignment.leadDays, scannedLeadDays >= 1, scannedLeadDays <= 30 {
            leadDays = scannedLeadDays
        }

        let calendar = Calendar.current

        // Pinned to 6pm, a lot of due dates have no time and show as midnight
        guard let remindDay = calendar.date(byAdding: .day, value: -leadDays, to: assignment.dueDate),
              var fireDate = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: remindDay) else {
            return
        }

        if fireDate < Date() {
            // They already got it, so don't send it again
            if let lastReminder = assignment.reminderDate, lastReminder < Date() {
                return
            }

            // Added late, so take the next 6pm that still beats the due date
            let lateDate = lateReminderDate(before: assignment.dueDate)

            // One is already coming sooner, so keep it. If not, it moves an hour every time Sylly opens.
            if let coming = assignment.reminderDate, coming < (lateDate ?? assignment.dueDate) {
                fireDate = coming
            } else if let lateDate {
                fireDate = lateDate
            } else {
                return
            }
        }

        assignment.reminderDate = fireDate
        addReminder(for: assignment, on: fireDate, id: assignment.id.uuidString)
    }

    // Exams are the only ones that get a second reminder, at 6pm the day before
    func scheduleExamReminder(for exam: Assignment) {
        let calendar = Calendar.current

        guard let dayBefore = calendar.date(byAdding: .day, value: -1, to: exam.dueDate),
              let fireDate = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: dayBefore) else {
            return
        }

        // 6pm the day before is already gone
        if fireDate < Date() {
            return
        }

        // Added late, so the first reminder is that same evening. One is enough.
        if let firstReminder = exam.reminderDate, calendar.isDate(firstReminder, inSameDayAs: fireDate) {
            return
        }

        addReminder(for: exam, on: fireDate, id: "\(exam.id.uuidString)-day-before")
    }

    // Writes the reminder and puts it on the list
    private func addReminder(for assignment: Assignment, on fireDate: Date, id: String) {
        let calendar = Calendar.current

        // Count from when it fires, so a late reminder doesn't say "due in 7 days"
        let fireDay = calendar.startOfDay(for: fireDate)
        let dueDay = calendar.startOfDay(for: assignment.dueDate)
        let daysLeft = calendar.dateComponents([.day], from: fireDay, to: dueDay).day ?? 0

        var dueText = "due in \(daysLeft) days"
        if daysLeft == 1 {
            dueText = "due tomorrow"
        }
        if daysLeft == 0 {
            dueText = "due today"
        }

        // Code is shorter than the name. "N/A" means the syllabus had no code.
        var courseLabel = "Sylly"
        if let course = assignment.course {
            if course.code == "N/A" || course.code.isEmpty {
                courseLabel = course.name
            } else {
                courseLabel = course.code
            }
        }

        // "BIO 101 · Chapters 1-6 · due in 7 days", middle part only if there is one
        var bodyParts = [courseLabel]
        if let detail = assignment.detail {
            bodyParts.append(detail)
        }
        bodyParts.append(dueText)

        let content = UNMutableNotificationContent()
        content.title = assignment.title
        content.body = bodyParts.joined(separator: " · ")
        content.sound = .default

        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)

        let request = UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: trigger
        )

        waitingReminders.append(WaitingReminder(date: fireDate, request: request))
    }

    // Sunday Review: the week's unfinished work, exams first, then quizzes, then the rest.
    func weekAssignments(after sunday: Date, from assignments: [Assignment]) -> [Assignment] {
        let calendar = Calendar.current

        // The week is Monday 12am up to (not including) the next Monday 12am
        let sundayStart = calendar.startOfDay(for: sunday)
        guard let monday = calendar.date(byAdding: .day, value: 1, to: sundayStart),
              let nextMonday = calendar.date(byAdding: .day, value: 8, to: sundayStart) else {
            return []
        }

        // Soonest first, so each group below stays in date order
        let byDate = assignments.sorted { $0.dueDate < $1.dueDate }

        var exams: [Assignment] = []
        var quizzes: [Assignment] = []
        var others: [Assignment] = []

        for assignment in byDate {
            if assignment.isCompleted {
                continue
            }
            if assignment.dueDate < monday || assignment.dueDate >= nextMonday {
                continue
            }

            let type = assignment.type.lowercased()
            if type == "exam" {
                exams.append(assignment)
            } else if type == "quiz" {
                quizzes.append(assignment)
            } else {
                others.append(assignment)
            }
        }

        return exams + quizzes + others
    }

    // So each item fits on one line: "Introduction to Sociology" → "Sociology". Also used by the widget.
    func shortCourseName(_ name: String) -> String {
        var short = name

        // Drop the opening words
        let prefixes = ["introduction to ", "intro to ", "principles of ", "fundamentals of ", "foundations of "]
        for prefix in prefixes {
            if short.lowercased().hasPrefix(prefix) && short.count > prefix.count {
                short = String(short.dropFirst(prefix.count))
                break
            }
        }

        // "Human Anatomy and Physiology" → "Human Anatomy"
        let cuts = [" and ", " & ", ":"]
        for cut in cuts {
            if let range = short.range(of: cut), range.lowerBound != short.startIndex {
                short = String(short[..<range.lowerBound])
            }
        }

        // Still too long, cut it off
        if short.count > 18 {
            short = String(short.prefix(17)).trimmingCharacters(in: .whitespaces) + "…"
        }

        return short
    }

    // Short class name, or the title if the assignment has no class.
    private func reviewCourseName(for item: Assignment) -> String {
        if let course = item.course {
            return shortCourseName(course.name)
        }
        return item.title
    }

    // Up to 3 items, then "+ N more" (lock screen shows 4 lines). Nil on a quiet week.
    func sundayReviewBody(for items: [Assignment]) -> String? {
        if items.isEmpty {
            return nil
        }

        var lines: [String] = []

        // Short weekday name, e.g. "Thu"
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEE"

        for item in items.prefix(3) {
            let day = dayFormatter.string(from: item.dueDate)
            lines.append("\(reviewCourseName(for: item)) · \(item.type.capitalized) \(day)")      // "Sociology · Exam Thu"
        }

        if items.count > 3 {
            lines.append("+ \(items.count - 3) more")
        }

        return lines.joined(separator: "\n")
    }

    // Books the Sunday Review for the next 4 Sundays at 6pm, skipping quiet weeks.
    func scheduleSundayReviews(from assignments: [Assignment]) {
        let calendar = Calendar.current

        // Next Sunday 6pm (weekday 1 = Sunday)
        let sundaySixPM = DateComponents(hour: 18, minute: 0, weekday: 1)
        guard let firstSunday = calendar.nextDate(after: Date(), matching: sundaySixPM, matchingPolicy: .nextTime) else {
            return
        }

        for week in 0..<4 {
            guard let sunday = calendar.date(byAdding: .day, value: week * 7, to: firstSunday) else {
                continue
            }

            let items = weekAssignments(after: sunday, from: assignments)

            // Quiet week, no notification
            guard let body = sundayReviewBody(for: items) else {
                continue
            }

            let content = UNMutableNotificationContent()
            content.title = "Sunday Review"
            content.body = body
            content.sound = .default

            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: sunday)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)

            let request = UNNotificationRequest(
                identifier: "sunday-review-\(week)",
                content: content,
                trigger: trigger
            )

            waitingReminders.append(WaitingReminder(date: sunday, request: request))
        }
    }

    // MARK: - Study Reminders
    // What's left to study on one day, soonest exam first
    func studySessions(on day: Date, from assignments: [Assignment]) -> [StudySession] {
        let calendar = Calendar.current
        let byDate = assignments.sorted { $0.dueDate < $1.dueDate }

        var sessions: [StudySession] = []
        for exam in byDate {
            // Done, or the exam is that day or already over
            if exam.isCompleted || calendar.startOfDay(for: exam.dueDate) <= day {
                continue
            }
            for session in exam.studySessions ?? [] {
                if calendar.isDate(session.date, inSameDayAs: day) && !session.isDone {
                    sessions.append(session)
                }
            }
        }
        return sessions
    }

    // "Study today: Chain rule", or "2 things to study today"
    func studyReminderTitle(for sessions: [StudySession]) -> String {
        if sessions.count == 1 {
            return "Study today: \(sessions[0].title)"
        }
        return "\(sessions.count) things to study today"
    }

    // One session: "For Exam 2, in 3 days". More: one line each, up to 3, then "+ N more".
    func studyReminderBody(for sessions: [StudySession], on day: Date) -> String {
        if sessions.count == 1, let exam = sessions[0].exam {
            let calendar = Calendar.current
            let startOfDay = calendar.startOfDay(for: day)
            let examDay = calendar.startOfDay(for: exam.dueDate)
            let days = calendar.dateComponents([.day], from: startOfDay, to: examDay).day ?? 0

            if days == 1 {
                return "For \(exam.title), tomorrow"
            }
            return "For \(exam.title), in \(days) days"
        }

        var lines: [String] = []
        for session in sessions.prefix(3) {
            if let exam = session.exam {
                lines.append("\(session.title) for \(exam.title)")
            }
        }
        if sessions.count > 3 {
            lines.append("+ \(sessions.count - 3) more")
        }
        return lines.joined(separator: "\n")
    }

    // Books one a day for the next 2 weeks, skipping days with nothing to study
    func scheduleStudyReminders(from assignments: [Assignment]) {
        let calendar = Calendar.current

        for number in 0..<14 {
            guard let day = calendar.date(byAdding: .day, value: number, to: calendar.startOfDay(for: Date())),
                  let fireDate = calendar.date(bySettingHour: studyReminderHour, minute: 0, second: 0, of: day) else {
                continue
            }

            // 4pm today is already gone
            if fireDate < Date() {
                continue
            }

            let sessions = studySessions(on: day, from: assignments)
            if sessions.isEmpty {
                continue
            }

            let content = UNMutableNotificationContent()
            content.title = studyReminderTitle(for: sessions)
            content.body = studyReminderBody(for: sessions, on: day)
            content.sound = .default

            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)

            let request = UNNotificationRequest(
                identifier: "study-\(number)",
                content: content,
                trigger: trigger
            )

            waitingReminders.append(WaitingReminder(date: fireDate, request: request))
        }
    }

    // MARK: - Book the List
    // iOS keeps 64 per app and can drop the wrong ones, so only book the soonest 60.
    // The rest get their turn, because this runs every time Sylly opens.
    private func bookReminders() {
        let soonestFirst = waitingReminders.sorted { $0.date < $1.date }

        for reminder in soonestFirst.prefix(60) {
            UNUserNotificationCenter.current().add(reminder.request)
        }
    }

    // Wipes every pending reminder.
    func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    // One of the notification switches in Settings. Never touched counts as on.
    func isSwitchOn(_ name: String) -> Bool {
        if let saved = UserDefaults.standard.object(forKey: name) as? Bool {
            return saved
        }
        return true
    }

    // Wipes and rebuilds every reminder. Call after any assignment or study plan change.
    func refreshAll(context: ModelContext) {
        let request = FetchDescriptor<Assignment>()

        // Read before wiping, so a failed read doesn't leave zero reminders
        guard let assignments = try? context.fetch(request) else {
            print("Couldn't read assignments — leaving the existing reminders alone")
            return
        }

        cancelAll()
        waitingReminders = []

        // Only book the kinds that are on in Settings
        if isSwitchOn("dueDatesOn") {
            for assignment in assignments {
                if assignment.isCompleted {
                    continue
                }
                scheduleReminder(for: assignment)
                if assignment.isExam {
                    scheduleExamReminder(for: assignment)
                }
            }
        }

        if isSwitchOn("studyRemindersOn") {
            scheduleStudyReminders(from: assignments)
        }

        // Pro only. ProStore saves this one.
        let isPro = UserDefaults.standard.bool(forKey: "isPro")
        if isPro && isSwitchOn("sundayReviewOn") {
            scheduleSundayReviews(from: assignments)
        }

        bookReminders()

        // Keeps the reminder dates we just set
        do {
            try context.save()
        } catch {
            print("Couldn't save the reminder dates: \(error)")
        }

        // Keep the Up Next widget in step with every change
        WidgetSnapshot.shared.saveWidgetSnapshot(from: assignments)
    }

}
