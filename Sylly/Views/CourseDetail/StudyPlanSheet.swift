//
//  StudyPlanSheet.swift
//  Sylly
//
//  Upload a study guide or pick the topics by hand, then Create makes the plan.
//  Also opens from Edit on the plan screen.
//

import SwiftUI
import SwiftData

struct StudyPlanSheet: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ProStore.self) private var proStore

    let exam: Assignment

    // true = the exam already has a plan, and this changes it
    var isEditing: Bool = false

    // Tells the screen underneath that the plan is saved
    let onSaved: () -> Void

    @State private var topics: [String] = []
    @State private var newTopic: String = ""   // what's being typed in the "Add a topic" row
    @FocusState private var isTyping: Bool
    @State private var showSaveError: Bool = false
    @State private var hasLoadedTopics: Bool = false

    // The study guide, once one is picked
    @State private var guidePages: [ScannedPage] = []
    @State private var guideName: String = ""
    @State private var guideTopics: [ParsedTopic] = []   // what Claude found. Empty = no guide yet
    @State private var isReading: Bool = false
    @State private var isFindingTopics: Bool = false   // the pages are read, now it's Claude's turn
    @State private var currentPage: Int = 1   // the page being read right now

    @State private var showFilePicker: Bool = false
    @State private var showCamera: Bool = false
    @State private var showPhotoLibrary: Bool = false
    @State private var showGuideError: Bool = false
    @State private var guideErrorMessage: String = ""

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
                // Editing starts from the plan you already have
                if !isEditing {
                    studyGuideSection
                }
                topicsSection
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isEditing ? "Edit study plan" : "Study plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(AppColors.primary)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Save" : "Create") {
                        // Only close if it saved, otherwise show the alert
                        if savePlan() {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            dismiss()
                        } else {
                            showSaveError = true
                        }
                    }
                    .foregroundColor(canCreate && !isReading ? AppColors.primary : .gray)
                    .fontWeight(.semibold)
                    .disabled(!canCreate || isReading)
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

        // MARK: - Study Guide Pickers
        .sheet(isPresented: $showFilePicker) {
            FilePicker(
                isStudyGuide: true,
                onFileName: { name in
                    guideName = name
                    showLoading()
                },
                capturedPages: $guidePages,
                errorMessage: $guideErrorMessage,
                showError: $showGuideError
            )
        }
        .sheet(isPresented: $showPhotoLibrary) {
            PhotoLibraryPicker(
                isStudyGuide: true,
                capturedPages: $guidePages,
                errorMessage: $guideErrorMessage,
                showError: $showGuideError
            )
        }
        .fullScreenCover(isPresented: $showCamera) {
            DocumentScannerView(scannedPages: $guidePages)
                .ignoresSafeArea()
        }
        // Pages came back from a picker, so start reading
        .onChange(of: guidePages.count) { _, count in
            if count > 0 {
                readStudyGuide()
            }
        }
        .alert("Check your study guide", isPresented: $showGuideError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(guideErrorMessage)
        }
    }

    // MARK: - Intro
    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(introTitle)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(ClassInfoColors.navy)
                Text(introText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 8, trailing: 16))
        }
    }

    // MARK: - Study Guide
    // Upload buttons, then loading, then the guide you picked
    private var studyGuideSection: some View {
        Section {
            if isReading {
                ReadingGuideCard(
                    isFindingTopics: isFindingTopics,
                    currentPage: currentPage,
                    pageCount: guidePages.count
                )
            } else if guideTopics.isEmpty {
                UploadGuideCard(
                    onPDF: { showFilePicker = true },
                    onCamera: { showCamera = true },
                    onLibrary: { showPhotoLibrary = true }
                )
            } else {
                PickedGuideCard(name: guideName, pageCount: guidePages.count, onRemove: removeGuide)
            }
        }
        .listRowBackground(ClassInfoColors.card)
    }

    // MARK: - Topics
    private var topicsSection: some View {
        Section {
            // Same section for both, so the gray rows fade into the topics
            if isReading {
                GrayTopicRows()
            } else {
                topicRows
                addTopicRow
            }
        } header: {
            Text(topicsHeader)
                .textCase(nil)
        } footer: {
            if isReading {
                EmptyView()
            } else if topics.isEmpty {
                Text("Add what your professor said will be on it, like chapters or units.")
            } else {
                Text("Take out anything that won't be on it.")
            }
        }
    }

    // Each topic with its minus button
    private var topicRows: some View {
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
    }

    // The green plus and the text box
    private var addTopicRow: some View {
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
    }

    // MARK: - Helper Functions
    // Start with the topics from the syllabus, if it listed any
    private func loadTopics() {
        // The camera covers this screen, so it can appear twice. Don't bring back removed topics.
        if hasLoadedTopics {
            return
        }
        hasLoadedTopics = true
        useSyllabusTopics()
    }

    private func useSyllabusTopics() {
        topics = []
        for topic in exam.topics ?? [] {
            if !topics.contains(topic) {
                topics.append(topic)
            }
        }
    }

    // MARK: - Read the Study Guide
    // Reads the pages, sends the text to Claude, and fills the list with what it found
    private func readStudyGuide() {
        // The camera has no page limit of its own
        if guidePages.count > maxStudyGuidePages {
            showGuideProblem("Sylly reads study guides up to \(maxStudyGuidePages) pages.")
            return
        }

        showLoading()

        Task {
            do {
                // Step 1: Read the text on every page
                let text = try await ScannerService().extractText(from: guidePages, findHandwriting: true) { pageNumber in
                    currentPage = pageNumber
                }

                // Step 2: Claude sorts it into topics
                withAnimation {
                    isFindingTopics = true
                }
                let guide = try await ClaudeService().sortStudyGuide(from: text)
                if guide.topics.isEmpty {
                    showGuideProblem("Sylly couldn't find any topics in that. Try another file, or add your topics by hand.")
                } else {
                    useGuide(guide)
                }
            } catch let error as ScannerError {
                showGuideProblem(error.localizedDescription)
            } catch {
                print("Study guide failed: \(error)")
                showGuideProblem("Sylly couldn't read that study guide. Check your internet and try again.")
            }
        }
    }

    // A PDF calls this as soon as it's picked, photos once they're ready to read
    private func showLoading() {
        isTyping = false
        isFindingTopics = false
        currentPage = 1
        withAnimation {
            isReading = true
        }
    }

    // Swap the list for the topics in the guide
    private func useGuide(_ guide: ParsedStudyGuide) {
        var names: [String] = []
        for topic in guide.topics {
            if !names.contains(topic.name) {
                names.append(topic.name)
            }
        }

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation {
            guideTopics = guide.topics
            topics = names
            isReading = false
        }
    }

    // The X on the guide. Back to the syllabus topics.
    private func removeGuide() {
        withAnimation {
            guidePages = []
            guideName = ""
            guideTopics = []
            useSyllabusTopics()
        }
    }

    // Back to the upload buttons, with the reason why
    private func showGuideProblem(_ message: String) {
        withAnimation {
            isReading = false
            guidePages = []
            guideName = ""
        }
        guideErrorMessage = message
        showGuideError = true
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

    // Turns the guide's steps into checkboxes that know their topic
    private func guideSteps() -> [StudyStep] {
        var steps: [StudyStep] = []
        for topic in guideTopics {
            for text in topic.steps {
                steps.append(StudyStep(text: text, topic: topic.name))
            }
        }
        return steps
    }

    // MARK: - Save the Plan
    // Returns true if the save worked, false if it failed
    private func savePlan() -> Bool {
        // Step 1: Get the topics, plus one that's typed but not added yet
        var allTopics = topics
        if !trimmedNewTopic.isEmpty && !allTopics.contains(trimmedNewTopic) {
            allTopics.append(trimmedNewTopic)
        }

        // Saved without changing anything, so leave the plan alone
        if isEditing && allTopics == exam.topics {
            return true
        }

        // Step 2: Turn them into study sessions. Editing keeps the finished topics.
        let planner = StudyPlanner()
        let daysAhead = planner.daysAhead(for: exam)
        var sessions: [StudySession] = []
        if isEditing {
            sessions = planner.remakeSessions(
                topics: allTopics,
                oldSessions: exam.studySessions ?? [],
                examDate: exam.dueDate,
                today: Date(),
                daysAhead: daysAhead
            )
        } else {
            sessions = planner.makeSessions(
                topics: allTopics,
                steps: guideSteps(),
                examDate: exam.dueDate,
                today: Date(),
                daysAhead: daysAhead
            )
        }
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

            // A new plan uses up the free one. Changing a plan doesn't.
            if !isEditing && !proStore.isPro {
                StudyPlanCounter().addPlan()
            }

            NotificationService.shared.refreshAll(context: modelContext)
            onSaved()
            return true
        } catch {
            // Undo everything, so the exam is how it was before
            modelContext.rollback()
            print("Error saving study plan: \(error)")
            return false
        }
    }

    private var introTitle: String {
        if guideTopics.isEmpty {
            return "Get ready for \(exam.title)"
        } else if guideTopics.count == 1 {
            return "I found 1 topic"
        } else {
            return "I found \(guideTopics.count) topics"
        }
    }

    private var introText: String {
        if isEditing {
            return "Topics you've finished stay checked off. I'll spread the rest over the days left."
        }
        if !guideTopics.isEmpty {
            return "Take out anything that won't be on \(exam.title), then tap Create."
        }
        return "I'll split your topics into small steps, so you're ready by \(examDateText)."
    }

    private var topicsHeader: String {
        if isEditing {
            return "Topics"
        } else if isReading || !guideTopics.isEmpty {
            return "From your study guide"
        } else if topics.isEmpty {
            return "No study guide? Add your topics"
        } else {
            return "No study guide? Use these topics"
        }
    }

    // e.g. "Mon, Mar 1"
    private var examDateText: String {
        return exam.dueDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

// MARK: - Upload Card
struct UploadGuideCard: View {

    let onPDF: () -> Void
    let onCamera: () -> Void
    let onLibrary: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(decorative: "SyllyReading")
                .resizable()
                .scaledToFit()
                .frame(width: 88, height: 88)

            VStack(spacing: 4) {
                Text("Upload your study guide")
                    .font(.headline)
                Text("Add the one your professor gave you. I'll read it and sort it into topics.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(ClassInfoColors.navy)

            Button(action: onPDF) {
                Label("Upload a PDF", systemImage: "arrow.up.doc.fill")
                    .font(.headline)
                    .foregroundColor(ClassInfoColors.pillText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(ClassInfoColors.pill)
                    .clipShape(Capsule())
            }

            Menu {
                Button(action: onCamera) {
                    Label("Take photos", systemImage: "camera")
                }
                Button(action: onLibrary) {
                    Label("Choose from library", systemImage: "photo.on.rectangle")
                }
            } label: {
                Label("Use photos", systemImage: "camera.fill")
                    .font(.headline)
                    .foregroundColor(ClassInfoColors.pill)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(ClassInfoColors.box)
                    .clipShape(Capsule())
            }
        }
        .buttonStyle(.borderless)   // each button taps on its own, not the whole card
        .padding(.vertical, 8)
    }
}

// MARK: - Reading Card
// The page being scanned, same animation as the syllabus scanner but smaller
struct ReadingGuideCard: View {

    let isFindingTopics: Bool
    let currentPage: Int
    let pageCount: Int   // 0 until the PDF is turned into pages

    var body: some View {
        VStack(spacing: 12) {
            ScanningDocument()
                .background(ClassInfoColors.box)
                .cornerRadius(14)
                .scaleEffect(0.8)
                .frame(width: 84, height: 106)
                .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(pageText)
                    .font(.subheadline)
                    .monospacedDigit()
            }
            .foregroundColor(ClassInfoColors.navy)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if isFindingTopics {
            return "Finding your topics"
        }
        return "Reading your pages"
    }

    // A blank space keeps the card the same height when there's nothing to count
    private var pageText: String {
        if isFindingTopics || pageCount == 0 {
            return " "
        }
        if pageCount == 1 {
            return "1 page"
        }
        return "Page \(currentPage) of \(pageCount)"
    }
}

// MARK: - Gray Topic Rows
// Stand in for the topics until the real ones are ready
struct GrayTopicRows: View {

    // One row for each number
    private let barWidths: [CGFloat] = [130, 70, 115, 190, 145]

    var body: some View {
        ForEach(barWidths, id: \.self) { width in
            HStack(spacing: 12) {
                Image(systemName: "circle.fill")
                    .font(.title3)
                    .foregroundColor(.primary.opacity(0.15))

                Capsule()
                    .fill(.primary.opacity(0.15))
                    .frame(width: width, height: 12)
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Picked Guide Card
// The file's name and pages, with an X to take it out
struct PickedGuideCard: View {

    let name: String
    let pageCount: Int
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .foregroundColor(ClassInfoColors.pill)
                .frame(width: 40, height: 40)
                .background(ClassInfoColors.box)
                .cornerRadius(10)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                // Photos don't have a file name
                Text(name.isEmpty ? "Your photos" : name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(2)
                Text(pageCount == 1 ? "1 page" : "\(pageCount) pages")
                    .font(.caption)
            }
            .foregroundColor(ClassInfoColors.navy)

            Spacer()

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundColor(ClassInfoColors.pill)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove study guide")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview
#Preview {
    let container = try! ModelContainer(for: Course.self, Assignment.self, StudySession.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let exam = Assignment(title: "Midterm 1", dueDate: Calendar.current.date(byAdding: .day, value: 7, to: Date())!, type: "exam")
    exam.topics = ["Cell structure", "Cell membrane", "Photosynthesis"]
    container.mainContext.insert(exam)

    return StudyPlanSheet(exam: exam, onSaved: { })
        .modelContainer(container)
        .environment(ProStore())
}
