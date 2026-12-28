//
//  StudyPlanView.swift
//  Sylly
//
//  An exam's study plan: one card per study day, ending with the exam.
//

import SwiftUI
import SwiftData

struct StudyPlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ProStore.self) private var proStore

    let exam: Assignment

    @State private var showEditSheet = false
    @State private var showDeleteAlert = false
    @State private var showDeleteError = false

    // The day that's open besides today. nil = none
    @State private var openSessionID: UUID?

    // Goes up by 1 each time the exam card is tapped, which makes Sylly take a breath
    @State private var breathCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Data
    // The database doesn't keep them in order, so sort by day
    private var sessions: [StudySession] {
        let all = exam.studySessions ?? []
        return all.sorted { $0.date < $1.date }
    }

    // MARK: - Body
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                headerSection

                ForEach(sessions) { session in
                    HStack(alignment: .top, spacing: 12) {
                        DayLabel(date: session.date)
                        StudySessionCard(
                            session: session,
                            isToday: isToday(session),
                            isOpen: isToday(session) || openSessionID == session.id,
                            onTap: { openOrClose(session) }
                        )
                    }
                }

                HStack(alignment: .top, spacing: 12) {
                    DayLabel(date: exam.dueDate)
                    Button(action: breathe) {
                        examCard
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(AppColors.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    // On exam day there are no days left to change
                    if exam.dueDate >= startOfTomorrow {
                        Button(action: {
                            showEditSheet = true
                        }) {
                            Label("Edit Study Plan", systemImage: "pencil")
                        }
                    }
                    Button(role: .destructive, action: {
                        showDeleteAlert = true
                    }) {
                        Label("Delete Study Plan", systemImage: "trash")
                    }
                    .tint(.red)   // without this the trash icon is blue
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundColor(AppColors.primary)
                }
                .accessibilityLabel("More")
            }
        }
        .onAppear {
            openNextSession()
        }
        .sheet(isPresented: $showEditSheet) {
            StudyPlanSheet(exam: exam, isEditing: true, onSaved: {
                // The days are new, so open the next one again
                openNextSession()
            })
        }
        .alert("Delete Study Plan?", isPresented: $showDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                // Only go back if it's really gone, otherwise show the alert
                if deletePlan() {
                    dismiss()
                } else {
                    showDeleteError = true
                }
            }
        } message: {
            Text(deleteMessage)
        }
        .alert("Couldn't Delete", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Something went wrong deleting this plan. Please try again.")
        }
    }

    // MARK: - Delete Message
    // Free users can't make another plan, so tell them before they delete this one
    private var deleteMessage: String {
        if proStore.needsProForStudyPlan() {
            return "You'll lose your progress. To make a new plan or upload another study guide, you'll need Pro."
        }
        return "You'll lose your progress."
    }

    // MARK: - Delete the Plan
    // Returns true if the delete saved, false if it failed
    private func deletePlan() -> Bool {
        // Step 1: Delete every study day. The exam isn't touched.
        for session in sessions {
            modelContext.delete(session)
        }

        // Step 2: Save it
        do {
            try modelContext.save()
            NotificationService.shared.refreshAll(context: modelContext)
            return true
        } catch {
            // Undo it, so the whole plan comes back
            modelContext.rollback()
            print("Error deleting study plan: \(error)")
            return false
        }
    }

    // MARK: - Header
    // Exam name, course, and "4 sessions • 7 days to go"
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(exam.title)
                .font(.title)
                .fontWeight(.bold)
                .fixedSize(horizontal: false, vertical: true)

            if let course = exam.course {
                Text(course.name)
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 0) {
                Text("\(sessionCountText) • ")
                    .foregroundColor(.secondary)
                Text(daysLeftText)
                    .foregroundColor(AppColors.primary)
            }
            .font(.subheadline)
            .padding(.top, 4)
        }
        .padding(.top)
        .padding(.bottom, 8)
    }

    // MARK: - Exam Card
    // Always the last row. White like the other days, so the exam feels calm.
    private var examCard: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exam.dueDate.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(ClassInfoColors.pill)
                Text(exam.title)
                    .font(.headline)
                Text("Good luck bub,\nyou got this")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)

            Spacer()

            Image(decorative: "SyllyRelaxed")
                .resizable()
                .scaledToFit()
                .frame(width: 84, height: 84)
                // Normal size, bigger, then back to normal
                .phaseAnimator([1.0, breathSize, 1.0], trigger: breathCount) { image, size in
                    image.scaleEffect(size, anchor: .bottom)
                } animation: { _ in
                    .easeInOut(duration: 1.2)
                }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }

    // MARK: - Helper: Sylly's Breath
    private func breathe() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        breathCount += 1
    }

    // Stays the same size if the phone has Reduce Motion on
    private var breathSize: Double {
        if reduceMotion {
            return 1.0
        }
        return 1.2
    }

    // MARK: - Helper: Header Text
    private var sessionCountText: String {
        if sessions.count == 1 {
            return "1 session"
        }
        return "\(sessions.count) sessions"
    }

    private var daysLeftText: String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let examDay = calendar.startOfDay(for: exam.dueDate)
        let days = calendar.dateComponents([.day], from: today, to: examDay).day ?? 0

        if days < 0 {
            return "\(typeName) is over"
        } else if days == 0 {
            return "\(typeName) is today"
        } else if days == 1 {
            return "1 day to go"
        } else {
            return "\(days) days to go"
        }
    }

    // Quizzes can have plans too
    private var typeName: String {
        if exam.type.lowercased() == "quiz" {
            return "Quiz"
        }
        return "Exam"
    }

    private var startOfTomorrow: Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today
    }

    // MARK: - Helper: Open and Close
    private func isToday(_ session: StudySession) -> Bool {
        return Calendar.current.isDateInToday(session.date)
    }

    private func openOrClose(_ session: StudySession) {
        withAnimation {
            if openSessionID == session.id {
                openSessionID = nil
            } else {
                openSessionID = session.id
            }
        }
    }

    // Nothing to study today = open the next one, so there's always something to see
    private func openNextSession() {
        for session in sessions {
            if isToday(session) {
                return
            }
        }
        for session in sessions {
            if session.date > Date() {
                openSessionID = session.id
                return
            }
        }
    }
}

// MARK: - Day Label
// "Mon" over "22", to the left of each card
struct DayLabel: View {

    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date.formatted(.dateTime.weekday(.abbreviated)))
                .font(.caption)
                .foregroundColor(isToday ? ClassInfoColors.pill : .secondary)
            Text(date.formatted(.dateTime.day()))
                .font(.headline)
                .foregroundColor(isToday ? ClassInfoColors.pill : .primary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(width: 42)
        .padding(.top, 8)
    }

    private var isToday: Bool {
        return Calendar.current.isDateInToday(date)
    }
}

// MARK: - Study Session Card
// Today is blue and always open. The other days open when tapped.
struct StudySessionCard: View {
    @Environment(\.modelContext) private var modelContext

    let session: StudySession
    let isToday: Bool
    let isOpen: Bool
    let onTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isToday {
                titleRow
            } else {
                Button(action: onTap) {
                    titleRow
                }
                .buttonStyle(.plain)
            }

            if isOpen {
                ForEach(session.steps.indices, id: \.self) { index in
                    if startsNewTopic(at: index) {
                        topicName(session.steps[index].topic ?? "")
                            .padding(.top, spaceAboveTopic(at: index))
                    }
                    Button(action: { checkStep(at: index) }) {
                        stepRow(session.steps[index])
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(isToday ? ClassInfoColors.card : Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }

    // MARK: - Title Row
    private var titleRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                if isToday {
                    Text("Today")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(ClassInfoColors.pill)
                    Text(todayTitle)
                        .font(.headline)
                        .foregroundColor(ClassInfoColors.navy)
                } else {
                    Text(session.title)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text(stepCountText)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)   // stops long titles getting cut short

            Spacer()

            if !isToday {
                Image(systemName: isOpen ? "chevron.down" : AppIcons.chevronRight)
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
        .contentShape(Rectangle())   // the empty part of the row can be tapped too
    }

    // MARK: - Topic Name
    // The small title above a topic's steps
    private func topicName(_ name: String) -> some View {
        Text(name)
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(isToday ? ClassInfoColors.navy : .primary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    // Every topic on this day. Review day has none.
    private var topics: [String] {
        var names: [String] = []
        for step in session.steps {
            if let topic = step.topic {
                if !names.contains(topic) {
                    names.append(topic)
                }
            }
        }
        return names
    }

    // The names are right below, so today only says how many there are
    private var todayTitle: String {
        if topics.count > 1 {
            return "\(topics.count) topics"
        }
        return session.title
    }

    // True on a topic's first step, so its name only shows once
    private func startsNewTopic(at index: Int) -> Bool {
        // With one topic, the card's title already says it
        if topics.count < 2 {
            return false
        }
        if index == 0 {
            return true
        }
        return session.steps[index].topic != session.steps[index - 1].topic
    }

    // The first topic is already close to the title, the others need a gap
    private func spaceAboveTopic(at index: Int) -> CGFloat {
        if index == 0 {
            return 0
        } else {
            return 8
        }
    }

    // MARK: - Step Row
    private func stepRow(_ step: StudyStep) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: step.isDone ? AppIcons.checkmark : AppIcons.circle)
                .foregroundColor(ClassInfoColors.pill)
                .accessibilityHidden(true)
            Text(step.text)
                .strikethrough(step.isDone)
                .foregroundColor(step.isDone ? .secondary : .primary)
                .multilineTextAlignment(.leading)
        }
        .font(.subheadline)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())   // the whole row can be tapped, not just the circle
        .accessibilityAddTraits(step.isDone ? .isSelected : [])
    }

    // MARK: - Check a Step
    // Tap once to check it, tap again to undo
    private func checkStep(at index: Int) {
        // Step 1: Flip it, so not done becomes done
        withAnimation {
            session.steps[index].isDone.toggle()
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        // Step 2: Save it
        do {
            try modelContext.save()
            // A finished day doesn't need its reminder anymore
            NotificationService.shared.refreshAll(context: modelContext)
        } catch {
            // Undo the check, so the screen only shows what's really saved
            modelContext.rollback()
            print("Error saving step: \(error)")
        }
    }

    // "3 steps", or "Done" once they're all checked
    private var stepCountText: String {
        if session.isDone {
            return "Done"
        } else if session.steps.count == 1 {
            return "1 step"
        } else {
            return "\(session.steps.count) steps"
        }
    }
}

// MARK: - Preview
#Preview {
    // A fake exam a week away, with a plan made by StudyPlanner
    let container = try! ModelContainer(for: Course.self, Assignment.self, StudySession.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let course = Course(name: "Life Science", code: "BSC 1005", icon: "leaf.fill", color: "green")
    let examDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())!
    let exam = Assignment(title: "Midterm 1", dueDate: examDate, type: "exam")
    container.mainContext.insert(course)
    course.assignments = [exam]
    exam.studySessions = StudyPlanner().makeSessions(
        topics: ["Cell structure", "Mitosis", "Cell membrane", "Photosynthesis"],
        examDate: examDate,
        today: Date()
    )

    return NavigationStack {
        StudyPlanView(exam: exam)
    }
    .modelContainer(container)
    .environment(ProStore())
}
