//
//  StudyPlanSheet.swift
//  Sylly
//
//  Opens from "Make a study plan" on an exam. Pick the topics, then Create makes the plan.
//

import SwiftUI
import SwiftData

struct StudyPlanSheet: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let exam: Assignment

    // Tells the course page the plan is saved, so it can open it
    let onCreated: () -> Void

    @State private var topics: [String] = []
    @State private var newTopic: String = ""   // what's being typed in the "Add a topic" row
    @FocusState private var isTyping: Bool
    @State private var showSaveError: Bool = false

    // Typing a topic and tapping Create without pressing return counts too
    private var canCreate: Bool {
        return !topics.isEmpty || !trimmedNewTopic.isEmpty
    }

    private var trimmedNewTopic: String {
        return newTopic.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Body
    var body: some View {
        NavigationStack {
            Form {
                introSection
                topicsSection
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Study plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(AppColors.primary)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create") {
                        // Only close if it saved, otherwise show the alert
                        if createPlan() {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            dismiss()
                        } else {
                            showSaveError = true
                        }
                    }
                    .foregroundColor(canCreate ? AppColors.primary : .gray)
                    .fontWeight(.semibold)
                    .disabled(!canCreate)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            loadTopics()
        }
        .alert("Couldn't Save", isPresented: $showSaveError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Something went wrong saving this plan. Please try again.")
        }
    }

    // MARK: - Intro
    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("Get ready for \(exam.title)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(ClassInfoColors.navy)
                Text("I'll split your topics into small steps, so you're ready by \(examDateText).")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 8, trailing: 16))
        }
    }

    // MARK: - Topics
    private var topicsSection: some View {
        Section {
            ForEach(topics, id: \.self) { topic in
                HStack(spacing: 12) {
                    Button(action: { removeTopic(topic) }) {
                        Image(systemName: "minus.circle.fill")
                            .font(.title3)
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.borderless)   // only the minus removes it, not the whole row
                    .accessibilityLabel("Remove \(topic)")

                    Text(topic)
                }
            }

            HStack(spacing: 12) {
                Button(action: {
                    isTyping = true
                    addTopic()
                }) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(.green)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Add topic")

                TextField("Add a topic", text: $newTopic)
                    .focused($isTyping)
                    .submitLabel(.done)
                    .onSubmit {
                        addTopic()
                    }
            }
        } header: {
            Text("Topics")
        } footer: {
            if topics.isEmpty {
                Text("Add what your professor said will be on it, like chapters or units.")
            } else {
                Text("Take out anything that won't be on the exam.")
            }
        }
    }

    // MARK: - Helper Functions
    // Start with the topics from the syllabus, if it listed any
    private func loadTopics() {
        for topic in exam.topics ?? [] {
            if !topics.contains(topic) {
                topics.append(topic)
            }
        }
    }

    private func addTopic() {
        // Nothing typed, so there's nothing to add
        if trimmedNewTopic.isEmpty {
            return
        }
        // Skip one that's already in the list
        if !topics.contains(trimmedNewTopic) {
            topics.append(trimmedNewTopic)
        }
        newTopic = ""
        isTyping = true   // keep the keyboard open for the next one
    }

    private func removeTopic(_ topic: String) {
        withAnimation {
            topics.removeAll { $0 == topic }
        }
    }

    // MARK: - Create the Plan
    // Returns true if the save worked, false if it failed
    private func createPlan() -> Bool {
        // Step 1: Get the topics, plus one that's typed but not added yet
        var allTopics = topics
        if !trimmedNewTopic.isEmpty && !allTopics.contains(trimmedNewTopic) {
            allTopics.append(trimmedNewTopic)
        }

        // Step 2: Turn them into study sessions
        let sessions = StudyPlanner().makeSessions(topics: allTopics, examDate: exam.dueDate, today: Date())
        if sessions.isEmpty {
            return false
        }

        // Step 3: Take out an old plan, so the exam only ever has one
        for oldSession in exam.studySessions ?? [] {
            modelContext.delete(oldSession)
        }

        // Step 4: Put the new plan and the topics on the exam
        exam.studySessions = sessions
        exam.topics = allTopics

        // Step 5: Save it
        do {
            try modelContext.save()
            onCreated()
            return true
        } catch {
            // Undo everything, so the exam is how it was before
            modelContext.rollback()
            print("Error saving study plan: \(error)")
            return false
        }
    }

    // e.g. "Mon, Mar 1"
    private var examDateText: String {
        return exam.dueDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

// MARK: - Preview
#Preview {
    let container = try! ModelContainer(for: Course.self, Assignment.self, StudySession.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let exam = Assignment(title: "Midterm 1", dueDate: Calendar.current.date(byAdding: .day, value: 7, to: Date())!, type: "exam")
    exam.topics = ["Cell structure", "Cell membrane", "Photosynthesis"]
    container.mainContext.insert(exam)

    return StudyPlanSheet(exam: exam, onCreated: { })
        .modelContainer(container)
}
