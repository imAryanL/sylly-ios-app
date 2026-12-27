//
//  ScheduleView.swift
//  Sylly
//
//  The Calendar tab: Month or Semester, picked with the switch on top.
//

import SwiftUI
import SwiftData

struct ScheduleView: View {
    // MARK: - Database
    @Environment(\.modelContext) private var modelContext
    @Query private var assignments: [Assignment]
    @State private var selectedDate: Date = Date()
    @State private var showSemester = false   // the tabs on top, Month comes first
    @State private var displayedMonth = Date()   // which month the grid shows while browsing
    @Binding var navigationState: NavigationState

    // MARK: - Ask for Notification Permission
    // Anyone who updated to 1.0.5 already scanned before reminders existed, so they
    // never reach the ask in SuccessView. Catch them here, with their assignments
    // on screen behind the popup so the reason for it is obvious.
    private func askForNotificationsIfNeeded() async {
        // Nothing to remind about — a brand new user gets asked after their first scan
        if assignments.isEmpty {
            return
        }

        let status = await NotificationService.shared.currentStatus()

        // Already answered, one way or the other
        if status != .notDetermined {
            return
        }

        let granted = await NotificationService.shared.requestPermission()

        // Their existing assignments have no reminders yet — book them all now
        if granted {
            NotificationService.shared.refreshAll(context: modelContext)
        }
    }

    // MARK: - Body
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("View", selection: $showSemester) {
                        Text("Month").tag(false)
                        Text("Semester").tag(true)
                    }
                    .pickerStyle(.segmented)

                    if showSemester {
                        SemesterView(assignments: assignments) { day in
                            openInMonth(day)
                        }
                    } else {
                        monthView
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            .background(AppColors.background)
            .navigationTitle("Calendar")
            // Only shows once the user moves off today or browses to another month
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !showSemester && !isOnToday {
                        Button("Today") {
                            withAnimation {
                                selectedDate = Date()
                                displayedMonth = Date()
                            }
                        }
                    }
                }
            }
            .task {
                await askForNotificationsIfNeeded()
            }
        }
    }

    // MARK: - Month View
    // Sylly's message, the month, then what's due from the picked day on
    private var monthView: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 10) {
                if hasWorkAhead {
                    examMessage
                }

                MonthGridView(
                    displayedMonth: $displayedMonth,
                    selectedDate: $selectedDate,
                    assignments: assignments
                )
            }

            if nextUp.isEmpty {
                // Sylly is already on top when there's work, so only one shows
                EmptyScheduleView(showMascot: !hasWorkAhead)
            } else {
                ForEach(daysWithWork, id: \.self) { day in
                    daySection(for: day)
                }
            }
        }
    }

    // MARK: - Open In Month
    // From a week in Semester
    private func openInMonth(_ day: Date) {
        withAnimation {
            selectedDate = day
            displayedMonth = day
            showSemester = false
        }
    }

    // MARK: - Computed Property: Is On Today
    // Today is picked, and the grid is showing this month
    private var isOnToday: Bool {
        let calendar = Calendar.current
        return calendar.isDateInToday(selectedDate) && calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month)
    }

    // MARK: - Computed Property: Has Work Ahead
    private var hasWorkAhead: Bool {
        !unfinishedWork(in: assignments, from: Date()).isEmpty
    }

    // MARK: - Computed Property: Sylly's Message
    // About the exams, since those are what a student needs to see coming
    private var examMessage: SyllyMessage {
        // Step 1: Find the exams ahead, and count the ones in the next 7 days
        var examsAhead: [Assignment] = []
        var examsThisWeek = 0

        for assignment in unfinishedWork(in: assignments, from: Date()) {
            if assignment.isExam {
                examsAhead.append(assignment)
                if assignment.daysLeft < 7 {
                    examsThisWeek += 1
                }
            }
        }

        guard let firstExam = examsAhead.first else {
            return SyllyMessage(title: "No exams coming up", detail: "I checked twice. Here's what's due next.")
        }
        let className = firstExam.course?.name ?? firstExam.title

        // Step 2: Say how many there are, and when the first one is
        if examsThisWeek == 0 {
            let date = firstExam.dueDate.formatted(.dateTime.month(.abbreviated).day())
            return SyllyMessage(title: "No exams in the next 7 days", detail: "Next one is \(className), \(date). We have time.")
        } else if examsThisWeek == 1 {
            return SyllyMessage(title: "1 exam in the next 7 days", detail: "It's \(className), \(dayName(for: firstExam)). \(cheer(for: firstExam))")
        } else {
            return SyllyMessage(title: "\(examsThisWeek) exams in the next 7 days", detail: "\(className) is first, \(dayName(for: firstExam)). \(cheer(for: firstExam))")
        }
    }

    // "today", "tomorrow" or "on Monday"
    private func dayName(for exam: Assignment) -> String {
        if exam.daysLeft == 0 {
            return "today"
        } else if exam.daysLeft == 1 {
            return "tomorrow"
        }
        return "on \(exam.dueDate.formatted(.dateTime.weekday(.wide)))"
    }

    private func cheer(for exam: Assignment) -> String {
        if exam.daysLeft == 0 {
            return "Good luck bub."
        }
        return "You got this."
    }

    // MARK: - Computed Property: Next Up
    // The next five things from the day you tapped, but it always finishes the day it stops on
    private var nextUp: [Assignment] {
        var cards: [Assignment] = []

        for assignment in unfinishedWork(in: assignments, from: selectedDate) {
            if let last = cards.last {
                let isNewDay = !Calendar.current.isDate(assignment.dueDate, inSameDayAs: last.dueDate)
                if isNewDay && cards.count >= 5 {
                    break
                }
            }
            cards.append(assignment)
        }
        return cards
    }

    // MARK: - Computed Property: Days With Work
    // Each day in nextUp once, for the headings
    private var daysWithWork: [Date] {
        var days: [Date] = []
        for assignment in nextUp {
            let day = Calendar.current.startOfDay(for: assignment.dueDate)
            if !days.contains(day) {
                days.append(day)
            }
        }
        return days
    }

    // MARK: - Day Section
    // "Thursday, Dec 31" with "in 5 days" across from it, then that day's rows
    private func daySection(for day: Date) -> some View {
        let sameDay = nextUp.filter { Calendar.current.isDate($0.dueDate, inSameDayAs: day) }
        let dueThatDay = examsFirst(sameDay)

        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .fontWeight(.semibold)
                Spacer()
                // Overdue and far away days only say the date, and that's already on the left
                if let first = dueThatDay.first, first.daysLeft >= 0 && first.daysLeft < 105 {
                    Text(first.dueText)
                }
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            .padding(.horizontal, 3)

            ForEach(dueThatDay) { assignment in
                ScheduleCard(assignment: assignment, navigationState: $navigationState)
            }
        }
    }
}

// MARK: - Preview
#Preview {
    ScheduleView(navigationState: .constant(.home))
            // wrap it in a 'Data Provider' so the @Query doesn't crash
            // use 'inMemory' so the test data doesn't accidentally save to the actual app
        .modelContainer(for: [Course.self, Assignment.self], inMemory: true)
}
