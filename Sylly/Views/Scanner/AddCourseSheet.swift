//
//  AddCourseSheet.swift
//  Sylly
//
//  Sheet for adding a course by hand, for when there's no syllabus to scan.
//

import SwiftUI
import SwiftData
import UIKit

struct AddCourseSheet: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    // Hands the new course back to the Scan screen
    let onAdded: (Course) -> Void

    @State private var name: String = ""
    @State private var code: String = ""
    @State private var icon: String = "book.closed.fill"
    @State private var color: String = "brandprimary"
    @State private var showSaveError: Bool = false

    // Lets a tap anywhere in the row open the keyboard
    private enum CourseField {
        case name
        case code
    }
    @FocusState private var focusedField: CourseField?

    // A name of only spaces doesn't count
    private var nameIsEmpty: Bool {
        return name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: - Body
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        Image(systemName: icon)
                            .font(.system(size: 40))
                            .foregroundColor(.white)
                            .frame(width: 80, height: 80)
                            .background(AppColors.color(from: color))
                            .cornerRadius(16)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Course") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Name")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        TextField("Course name", text: $name)
                            .focused($focusedField, equals: .name)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        focusedField = .name
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Code (optional)")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        TextField("Course code", text: $code)
                            .focused($focusedField, equals: .code)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        focusedField = .code
                    }
                }

                // Same pickers as Edit course
                Section("Color") {
                    ColorPickerRow(selectedColor: $color)
                }

                Section("Icon") {
                    IconPickerGrid(selectedIcon: $icon, selectedColor: color)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("New course")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(AppColors.primary)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add") {
                        // Only close if it saved, otherwise show the alert
                        if addCourse() {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            dismiss()
                        } else {
                            showSaveError = true
                        }
                    }
                    .foregroundColor(nameIsEmpty ? .gray : AppColors.primary)
                    .fontWeight(.semibold)
                    .disabled(nameIsEmpty)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .alert("Couldn't Save", isPresented: $showSaveError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Something went wrong saving this course. Please try again.")
        }
    }

    // MARK: - Helper Functions
    // Returns true if the save worked, false if it failed
    private func addCourse() -> Bool {
        // Step 1: Trim extra spaces from both ends
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedCode = code.trimmingCharacters(in: .whitespaces)

        // Step 2: Create the course
        let newCourse = Course(name: trimmedName, code: trimmedCode, icon: icon, color: color)
        // Saving to the database SwiftData
        modelContext.insert(newCourse)

        // Step 3: Save it
        do {
            try modelContext.save()
            onAdded(newCourse)
            return true
        } catch {
            // Take the course back out, so tapping Add again can't make two
            modelContext.rollback()
            print("Error saving new course: \(error)")
            return false
        }
    }
}

// MARK: - Preview
#Preview {
    AddCourseSheet(onAdded: { _ in })
        .modelContainer(for: Course.self, inMemory: true)
}
