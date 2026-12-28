//
//  EditAssignmentDetailSheet.swift
//  Sylly
//

import SwiftUI
import SwiftData
import UIKit

struct EditAssignmentDetailSheet: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ProStore.self) private var proStore

    @State private var title: String = ""
    @State private var dueDate: Date = Date()
    @State private var assignmentTime: Date = Date()
    @State private var hasTime: Bool = false
    @State private var assignmentType: String = "homework"
    @State private var isCompleted: Bool = false

    @State private var showDeleteAlert = false
    @State private var showSaveError = false
    @State private var saveErrorMessage = ""

    // Canvas IDs the user deleted, comma-joined, so the refresh doesn't add them back
    @AppStorage("canvasDeletedItems") private var canvasDeletedItems = ""

    // Canvas IDs whose due date the user changed, so the refresh keeps their date
    @AppStorage("canvasEditedDates") private var canvasEditedDates = ""

    let assignment: Assignment

    // Tells the course page to open the study plan once this closes
    var onPlanTap: () -> Void = { }

    let assignmentTypes = ["Exam", "Quiz", "HW", "Project"]

    // MARK: - Body
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Title")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        TextField("Assignment title", text: $title)
                    }

                    DatePicker(selection: $dueDate, displayedComponents: .date) {
                        HStack {
                            SettingsIcon(icon: "calendar", color: .red)
                            Text("Date")
                        }
                    }

                    Toggle(isOn: $hasTime) {
                        HStack {
                            SettingsIcon(icon: "clock.fill", color: .orange)
                            Text("Set a time")
                        }
                    }
                    .tint(AppColors.primary)

                    if hasTime {
                        DatePicker("Time", selection: $assignmentTime, displayedComponents: .hourAndMinute)
                    }

                    Picker("Type", selection: $assignmentType) {
                        ForEach(assignmentTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    // Without this the row keeps a "Type" label and squashes the control.
                    .labelsHidden()
                }

                Section {
                    Toggle(isOn: $isCompleted) {
                        HStack {
                            SettingsIcon(icon: "checkmark", color: .green)
                            Text("Completed")
                        }
                    }
                    .tint(AppColors.primary)
                }

                if canHavePlan {
                    Section {
                        Button(action: openStudyPlan) {
                            HStack {
                                SettingsIcon(icon: AppIcons.study, color: AppColors.primary)
                                Text("Study plan")
                                    .foregroundColor(.primary)
                                if planAction == "Make" && proStore.needsProForStudyPlan() {
                                    ProBadge()
                                }
                                Spacer()
                                Text(planAction)
                                    .foregroundColor(.secondary)
                                Image(systemName: AppIcons.chevronRight)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                        }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteAlert = true
                    } label: {
                        Text("Delete this assignment")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit assignment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(AppColors.primary)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        // Only close if it actually saved — otherwise the sheet
                        // slides away and you assume the edit went through
                        if saveAssignment() {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            dismiss()
                        } else {
                            showSaveError = true
                        }
                    }
                    .foregroundColor(title.trimmingCharacters(in: .whitespaces).isEmpty ? .gray : AppColors.primary)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .alert("Delete Assignment?", isPresented: $showDeleteAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    if deleteAssignment() {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        dismiss()
                    } else {
                        showSaveError = true
                    }
                }
            } message: {
                Text("This assignment will be deleted from the course.")
            }
            .alert("Something went wrong", isPresented: $showSaveError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(saveErrorMessage)
            }
            .onAppear {
                title = assignment.title
                dueDate = assignment.dueDate
                isCompleted = assignment.isCompleted
                hasTime = assignment.hasTime

                // No time set yet, so start the picker at 11:59 PM instead of midnight —
                // midnight would just save straight back as "no time".
                if hasTime {
                    assignmentTime = assignment.dueDate
                } else {
                    assignmentTime = Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: assignment.dueDate) ?? assignment.dueDate
                }

                // Map the stored lowercase type to the picker's display format
                // Database stores: "exam", "quiz", "homework", "project"
                // Picker expects: "Exam", "Quiz", "HW", "Project"
                switch assignment.type.lowercased() {
                case "homework", "hw":
                    assignmentType = "HW"
                case "exam":
                    assignmentType = "Exam"
                case "quiz":
                    assignmentType = "Quiz"
                case "project":
                    assignmentType = "Project"
                default:
                    assignmentType = assignment.type
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Study Plan
    // Only an exam or quiz after today. Follows what's picked on this screen, even before Save.
    private var canHavePlan: Bool {
        if assignmentType != "Exam" && assignmentType != "Quiz" {
            return false
        }
        let calendar = Calendar.current
        let isAfterToday = dueDate > Date() && !calendar.isDateInToday(dueDate)
        return isAfterToday && !isCompleted
    }

    // The gray word on the right of the Study plan row
    private var planAction: String {
        let sessions = assignment.studySessions ?? []
        if sessions.isEmpty {
            return "Make"
        }
        return "View"
    }

    // Save first, so the plan uses the date on this screen
    private func openStudyPlan() {
        if saveAssignment() {
            onPlanTap()
            dismiss()
        } else {
            showSaveError = true
        }
    }

    // MARK: - Helper Functions
    // Returns true if the save succeeded, false if it failed
    private func saveAssignment() -> Bool {
        // Step 1: Update basic assignment fields from the edit form
        assignment.title = title
        // Convert picker display format back to lowercase for database
        // "HW" -> "homework", everything else just lowercased
        let newType = assignmentType == "HW" ? "homework" : assignmentType.lowercased()

        // Lead time was picked for the old type, so drop it and fall back to the
        // ladder. Detail stays — fixing a type doesn't change what the work is.
        if newType != assignment.type {
            assignment.leadDays = nil
        }

        assignment.type = newType
        assignment.isCompleted = isCompleted

        // Step 2: Separate date and time into individual components
        // The date picker and time picker work independently, so I need to combine them
        let calendar = Calendar.current
        let dateComponents = calendar.dateComponents([.year, .month, .day], from: dueDate)
        let timeComponents = calendar.dateComponents([.hour, .minute], from: assignmentTime)

        // Step 3: Merge date and time components back together
        // Create a new DateComponents object with both date (year/month/day) and time (hour/minute)
        var combinedComponents = DateComponents()
        combinedComponents.year = dateComponents.year
        combinedComponents.month = dateComponents.month
        combinedComponents.day = dateComponents.day

        if hasTime {
            combinedComponents.hour = timeComponents.hour
            combinedComponents.minute = timeComponents.minute
        } else {
            // Toggle off means no time given — store midnight, same as a fresh scan
            combinedComponents.hour = 0
            combinedComponents.minute = 0
        }

        // Step 4: Convert combined components back to a single Date object for the database
        // ?? dueDate means "if conversion fails, use the original date as fallback"
        let oldDueDate = assignment.dueDate
        assignment.dueDate = calendar.date(from: combinedComponents) ?? dueDate

        // Minute-level, since Canvas times have seconds (11:59:59) the pickers can't keep
        let dateChanged = !calendar.isDate(assignment.dueDate, equalTo: oldDueDate, toGranularity: .minute)

        // An exam's study plan moves with it
        StudyPlanner().movePlan(for: assignment, oldDate: oldDueDate, context: modelContext)

        // Step 5: Save the updated assignment to the SwiftData database
        // do/try/catch is error handling - if save fails, it prints the error
        do {
            try modelContext.save()

            // The user's date wins, so the Canvas refresh stops changing this one
            if dateChanged, let canvasID = assignment.canvasID {
                if canvasEditedDates.isEmpty {
                    canvasEditedDates = canvasID
                } else {
                    canvasEditedDates = canvasEditedDates + "," + canvasID
                }
            }

            // Rebuild after the save, not before — the new due date has to be in
            // the database first or the reminder gets booked on the old one
            NotificationService.shared.refreshAll(context: modelContext)
            return true
        } catch {
            // Throw away the edits sitting in memory too, or the screen keeps
            // showing changes the database never took
            modelContext.rollback()
            saveErrorMessage = "Your changes couldn't be saved. Please try again."
            print("Error saving assignment: \(error)")
            return false
        }
    }

    // Returns true if the deletion succeeded, false if it failed
    private func deleteAssignment() -> Bool {
        // Read it before deleting, the assignment is gone after
        let canvasID = assignment.canvasID   // "event-assignment-12345", or nil if not from Canvas

        // Step 1: Remove the assignment from the database
        modelContext.delete(assignment)

        // Step 2: Commit the deletion to the database
        // do/try/catch is error handling - if deletion fails, it prints the error
        do {
            try modelContext.save()

            // Only after the save worked, so a failed delete doesn't hide it for good
            if let canvasID = canvasID {
                if canvasDeletedItems.isEmpty {
                    canvasDeletedItems = canvasID
                } else {
                    canvasDeletedItems = canvasDeletedItems + "," + canvasID
                }
            }

            NotificationService.shared.refreshAll(context: modelContext)
            return true
        } catch {
            // Put the assignment back — it's only gone from memory so far
            modelContext.rollback()
            saveErrorMessage = "This assignment couldn't be deleted. Please try again."
            print("Error deleting assignment: \(error)")
            return false
        }
    }
}

// MARK: - Preview
#Preview {
    EditAssignmentDetailSheet(
        assignment: Assignment(
            title: "Midterm Exam",
            dueDate: Date(),
            type: "exam"
        )
    )
    .environment(ProStore())
}
