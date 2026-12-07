//
//  HomeView.swift
//  Sylly
//
//

import SwiftUI
import SwiftData

struct HomeView: View {
    // MARK: - Database
    @Query private var courses: [Course]

    // MARK: - Navigation
    @Binding var navigationState: NavigationState

    // Canvas courses not matched or skipped yet, from ContentView
    let newCanvasGroups: [CanvasCourseGroup]
    let onCanvasMatchClosed: () -> Void

    // MARK: - Body
    var body: some View {

        NavigationStack { // slides to a course when its card is tapped
            Group {
                // No card on the empty screen: there's no Sylly course to match to yet
                if courses.isEmpty {
                    EmptyHomeView(navigationState: $navigationState)
                } else {
                    FilledHomeView(courses: courses, newCanvasGroups: newCanvasGroups, onCanvasMatchClosed: onCanvasMatchClosed, navigationState: $navigationState)
                }
            }
            .navigationTitle("Sylly")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: SettingsView()) {
                        Image(systemName: AppIcons.settings)
                            .foregroundColor(AppColors.primary)
                            .fontWeight(.bold)
                    }
                }
                
            }
        }
    }
}

// MARK: - Filled Home View
// Home once at least one course exists
struct FilledHomeView: View {

    let courses: [Course]
    let newCanvasGroups: [CanvasCourseGroup]
    let onCanvasMatchClosed: () -> Void

    // MARK: - Navigation
    @Binding var navigationState: NavigationState

    @State private var showCanvasMatch = false

    // MARK: - Helper: Next Due Date
    private func getNextDueDate(for course: Course) -> Date {

            // Unfinished work due today or later
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let upcoming = course.assignments
                .filter { !$0.isCompleted && calendar.startOfDay(for: $0.dueDate) >= today }
                .sorted { $0.dueDate < $1.dueDate }

            // Nothing upcoming = distantFuture, so the course sinks to the bottom
            return upcoming.first?.dueDate ?? Date.distantFuture
        }

        // MARK: - Computed Property: Sorted Courses
        private var sortedCourses: [Course] {
            courses.sorted { course1, course2 in
                let date1 = getNextDueDate(for: course1)
                let date2 = getNextDueDate(for: course2)
                return date1 < date2
            }
        }

        // MARK: - Body
        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Goes away once every new Canvas course is matched or skipped
                    if !newCanvasGroups.isEmpty {
                        Button {
                            showCanvasMatch = true
                        } label: {
                            CanvasCoursesCard(count: newCanvasGroups.count)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }

                    Text("Your Courses")
                        .font(.headline)
                        .foregroundColor(.secondary)
                        .padding(.horizontal)
                    
                    ForEach(sortedCourses) { course in
                        NavigationLink(destination: CourseDetailView(course: course, navigationState: $navigationState)) {
                            CourseCard(course: course)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                        // Jumps to the Scan tab
                        Button(action: {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            navigationState = .scanning
                        }) {
                            Text("Scan another syllabus")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                // Same layout as the button on the empty screen.
                                .background(
                                    ZStack {
                                        AppColors.primary
                                        LinearGradient(
                                            stops: [
                                                .init(color: Color.white.opacity(0.14), location: 0.0),
                                                .init(color: Color.clear, location: 0.75),
                                                .init(color: Color.black.opacity(0.12), location: 1.0)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    }
                                )
                                .clipShape(Capsule())

                    }
                    .buttonStyle(PressableButtonStyle())
                    .padding(.horizontal)
                    .padding(.top, 8)
                }
                .padding(.vertical)
            }
            .background(AppColors.background)
            // Closing rechecks the list, so the card goes away after Import but stays after Cancel
            .sheet(isPresented: $showCanvasMatch, onDismiss: onCanvasMatchClosed) {
                CanvasMatchSheet(groups: newCanvasGroups)
            }
        }
    }

// MARK: - Canvas Courses Card
// Same size as a course card, orange so it stands out from them
struct CanvasCoursesCard: View {

    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "graduationcap.fill")
                .font(.title)
                .foregroundColor(.orange)
                .frame(width: 56, height: 56)
                .background(Color.white)
                .cornerRadius(12)

            VStack(alignment: .leading, spacing: 4) {
                Text(titleText)
                    .font(.headline)
                Text(subtitleText)
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.leading)
            }
            .foregroundColor(.white)

            Spacer()

            Image(systemName: AppIcons.chevronRight)
                .foregroundColor(.white)
        }
        .padding()
        .background(Color.orange)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5)
        .padding(.horizontal)
    }

    // "1 new Canvas course", or "2 new Canvas courses"
    private var titleText: String {
        if count == 1 {
            return "1 new Canvas course"
        }
        return "\(count) new Canvas courses"
    }

    // "it" for one course, "them" for more
    private var subtitleText: String {
        if count == 1 {
            return "Match it so new assignments show up on their own"
        }
        return "Match them so new assignments show up on their own"
    }
}

// MARK: - Preview
#Preview {
    // Fake courses so the layout shows up in Xcode
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Course.self, Assignment.self, configurations: config)
    
    // Add sample courses
    let course1 = Course(
        name: "Intro to AI",
        code: "CAP 4630",
        icon: "brain.head.profile",
        color: "blue"
    )
    
    let course2 = Course(
        name: "English 2",
        code: "ENC 1102",
        icon: "book.closed.fill",
        color: "orange"
    )
    
    let course3 = Course(
        name: "Life Science",
        code: "BSC 1005",
        icon: "leaf.fill",
        color: "green"
    )
    
    // Add sample assignments to course1
    let assignment1 = Assignment(
        title: "Midterm Exam",
        dueDate: Calendar.current.date(byAdding: .day, value: 2, to: Date())!,
        type: "exam"
    )
    assignment1.course = course1
    course1.assignments.append(assignment1)
    
    // Add sample assignment to course2
    let assignment2 = Assignment(
        title: "Essay",
        dueDate: Calendar.current.date(byAdding: .day, value: 5, to: Date())!,
        type: "homework"
    )
    assignment2.course = course2
    course2.assignments.append(assignment2)
    
    // Add sample assignment to course3
    let assignment3 = Assignment(
        title: "Lab Report",
        dueDate: Calendar.current.date(byAdding: .day, value: 14, to: Date())!,
        type: "project"
    )
    assignment3.course = course3
    course3.assignments.append(assignment3)
    
    // Insert into container
    container.mainContext.insert(course1)
    container.mainContext.insert(course2)
    container.mainContext.insert(course3)

    return HomeView(navigationState: .constant(.home), newCanvasGroups: [], onCanvasMatchClosed: {})
        .modelContainer(container)
}
