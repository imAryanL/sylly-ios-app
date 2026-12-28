//
//  CourseDetailView.swift
//  Sylly
//
//

import SwiftUI
import SwiftData

struct CourseDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ProStore.self) private var proStore

    let course: Course
    // Navigation binding so I can trigger the scanner from here
    @Binding var navigationState: NavigationState

    @State private var showEditSheet = false
    @State private var showDeleteAlert = false
    @State private var selectedAssignment: Assignment?
    @State private var showAddAssignmentSheet = false
    @State private var showClassInfo = false
    @State private var examToPlan: Assignment?      // opens the setup sheet
    @State private var examWithPlan: Assignment?    // opens the plan screen
    @State private var examAfterEdit: Assignment?   // its plan opens once the edit sheet closes
    @State private var showPaywall = false          // the free study plan is used up
    @State private var sharedPDF: SharedPDF?        // opens the share sheet
    @State private var showShareError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if course.hasError || course.assignments.isEmpty {
                headerSection
                classInfoSection
                if course.hasError {
                    CourseErrorView(onRescan: {
                        // Go back to the previous screen, then open the scanner
                        dismiss()
                        navigationState = .scanning
                    })
                } else {
                    EmptyCourseView()
                }
            } else {
                // Header + card scroll away with the list, so the list gets the whole screen
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        headerSection
                        classInfoSection
                        AssignmentListView(
                            course: course,
                            onAssignmentTap: { assignment in
                                selectedAssignment = assignment
                            },
                            onPlanTap: { exam in
                                openPlan(for: exam)
                            }
                        )
                    }
                }
            }
        }
        .background(AppColors.background)
        .navigationBarTitleDisplayMode(.inline)

        .toolbar {
            // MARK: - Share Button
            // Only when there's something to share
            if !course.assignments.isEmpty {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        shareCourse()
                    }) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(AppColors.primary)
                    }
                    .accessibilityLabel("Share Course")
                }
            }

            // MARK: - Top Right Menu Button
            // Three-dot menu for edit/delete options
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {  // Creates a dropdown menu
                    Button(action: {
                        showAddAssignmentSheet = true
                    }) {
                        Label("Add Assignment", systemImage: "plus")
                    }
                    Button(action: {
                        showEditSheet = true
                    }) {
                        Label("Edit Course", systemImage: "pencil")
                    }
                    Button(role: .destructive, action: {
                        showDeleteAlert = true
                    }) {
                        Label("Delete Course", systemImage: "trash")
                    }
                    .tint(.red)   // without this the trash icon is blue
                } label: {
                    Image(systemName: "ellipsis")  // Three dots icon
                        .foregroundColor(AppColors.primary)  // Make it blue
                }
            }
        }

        .sheet(isPresented: $showClassInfo) {
            ClassInfoSheet(info: classInfo)
        }

        // MARK: - Add Assignment Sheet
        .sheet(isPresented: $showAddAssignmentSheet) {
            AddAssignmentSheet(course: course)
        }

        // MARK: - Edit Course Sheet
        .sheet(isPresented: $showEditSheet) {
            EditCourseSheet(
                courseName: Binding(
                    get: { course.name },
                    set: { course.name = $0 }
                ),
                courseCode: Binding(
                    get: { course.code },
                    set: { course.code = $0 }
                ),
                courseIcon: Binding(
                    get: { course.icon },
                    set: { course.icon = $0 }
                ),
                courseColor: Binding(
                    get: { course.color },
                    set: { course.color = $0 }
                )
            )
        }

        // MARK: - Edit Assignment Sheet
        // Uses .sheet(item:) instead of .sheet(isPresented:) to avoid a SwiftUI race condition where the sheet opens before
        // selectedAssignment is set, causing a blank screen on first tap
        .sheet(item: $selectedAssignment, onDismiss: openPlanAfterEdit) { assignment in
            EditAssignmentDetailSheet(assignment: assignment, onPlanTap: {
                examAfterEdit = assignment
            })
        }

        // MARK: - Study Plan
        .sheet(item: $examToPlan) { exam in
            StudyPlanSheet(exam: exam, onSaved: {
                examWithPlan = exam
            })
        }
        .navigationDestination(item: $examWithPlan) { exam in
            StudyPlanView(exam: exam)
        }

        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(isForStudyPlan: true)
        }

        // MARK: - Share Course
        .sheet(item: $sharedPDF) { pdf in
            ShareSheet(url: pdf.url)
                .presentationDetents([.medium, .large])
        }
        .alert("Couldn't make the PDF", isPresented: $showShareError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Please try sharing this course again.")
        }

        // MARK: - Delete Confirmation Alert
        .alert("Delete Course?", isPresented: $showDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deleteCourse()
            }
        } message: {
            Text("Are you sure you want to delete \(course.name) and all its assignments? This cannot be undone.")
        }
    }

    // MARK: - Helper Computed Properties
    // Count the total number of assignments for this course
    private var totalAssignments: Int {
        course.assignments.count  // .count gives you number of items in the array as a whole number
    }

    // Count only the assignments that are NOT completed yet
    private var remainingAssignments: Int {
        // .filter keeps only items where the condition is true
        // !$0.isCompleted means "where isCompleted is false"
        course.assignments.filter { !$0.isCompleted }.count
    }

    // Course title, code, and "8 Assignments • 4 Remaining"
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {

            Text(course.name)
                .font(.title)
                .fontWeight(.bold)
                // Keeps the full name instead of truncating
                .fixedSize(horizontal: false, vertical: true)

            // The code is optional for a course added by hand
            if !course.code.isEmpty {
                Text(course.code)
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 0) {
                Text("\(totalAssignments) Assignments • ")
                    .foregroundColor(.secondary)
                Text("\(remainingAssignments) Remaining")
                    .foregroundColor(AppColors.primary)
            }
            .font(.subheadline)
            .padding(.top, 4)
        }
        .padding()
    }

    @ViewBuilder
    private var classInfoSection: some View {
        if !classInfo.isEmpty {
            ClassInfoCard(
                title: classInfo.classTimes == nil ? "Class info" : "When and where",
                subtitle: classInfo.classTimes ?? classInfo.summary,
                onView: { showClassInfo = true }
            )
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    private var classInfo: ClassInfo {
        ClassInfo(course: course)
    }

    // Opens the plan if the exam has one, otherwise the sheet to make it
    private func openPlan(for exam: Assignment) {
        let sessions = exam.studySessions ?? []
        if !sessions.isEmpty {
            examWithPlan = exam     // a plan they already made always opens
        } else if proStore.needsProForStudyPlan() {
            showPaywall = true
        } else {
            examToPlan = exam
        }
    }

    // Two sheets can't be open at once, so this waits for the edit sheet to close
    private func openPlanAfterEdit() {
        if let exam = examAfterEdit {
            examAfterEdit = nil
            openPlan(for: exam)
        }
    }

    // MARK: - Share Course Function
    // Makes the PDF, then opens the share sheet with it
    private func shareCourse() {
        if let url = CoursePDFView(course: course).makePDF() {
            sharedPDF = SharedPDF(url: url)
        } else {
            showShareError = true
        }
    }

    // MARK: - Delete Course Function
    private func deleteCourse() {
        // Remove the course from the model context
        modelContext.delete(course)

        do {
            try modelContext.save()
            NotificationService.shared.refreshAll(context: modelContext)
            // Go back to previous screen after successful deletion
            dismiss()
        } catch {
            print("Error deleting course: \(error)")
        }
    }
}

#Preview {
    // This creates fake data to preview the screen in Xcode
    let course = Course(
        name: "Intro to Artificial Intelligence",
        code: "CAP 4630",
        icon: "brain.head.profile",
        color: "brandprimary"
    )

    // Create sample assignments to test with
    let assignment1 = Assignment(title: "Midterm Exam", dueDate: Date(), type: "exam")
    let assignment2 = Assignment(title: "Problem Set 3", dueDate: Date(), type: "homework")
    let assignment3 = Assignment(title: "Quiz 2", dueDate: Date(), type: "quiz")
    let assignment4 = Assignment(title: "Quiz 1", dueDate: Date(), type: "quiz", isCompleted: true)

    // Add the assignments to the course
    course.assignments = [assignment1, assignment2, assignment3, assignment4]

    // Preview wrapped in NavigationStack so back button works
    return NavigationStack {
        CourseDetailView(course: course, navigationState: .constant(.home))
    }
    .environment(ProStore())
}
