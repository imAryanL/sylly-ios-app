//
//  ClassInfoView.swift
//  Sylly
//
//  The soft blue "Class info" card and the sheet it opens (Review + course page).
//

import SwiftUI

// Treats "" or "   " the same as nothing, so a blank row never shows
private func cleaned(_ text: String?) -> String? {
    guard let text = text else {
        return nil
    }
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return nil
    }
    return text
}

// One person in the People box (the professor or a TA)
struct ClassPerson {
    var name: String
    var role: String
    var email: String?
}

// One shape for both screens: Review has a ParsedSyllabus, the course page has a Course
struct ClassInfo {
    var courseName: String
    var classTimes: String?
    var officeHours: String?
    var professorName: String?
    var professorEmail: String?
    var teachingAssistants: [ParsedTA] = []
    var gradeWeights: [ParsedGradeWeight] = []
    var gradingBreakdown: String?
    var absenceLimit: String?
    var latePolicy: String?

    init(course: Course) {
        courseName = course.name
        classTimes = cleaned(course.classTimes)
        officeHours = cleaned(course.officeHours)
        professorName = cleaned(course.professorName)
        professorEmail = cleaned(course.professorEmail)
        teachingAssistants = course.teachingAssistants ?? []
        gradeWeights = course.gradeWeights ?? []
        gradingBreakdown = cleaned(course.gradingBreakdown)
        absenceLimit = cleaned(course.absenceLimit)
        latePolicy = cleaned(course.latePolicy)
    }

    init(syllabus: ParsedSyllabus) {
        courseName = syllabus.courseName
        classTimes = cleaned(syllabus.classTimes)
        officeHours = cleaned(syllabus.officeHours)
        professorName = cleaned(syllabus.professorName)
        professorEmail = cleaned(syllabus.professorEmail)
        teachingAssistants = syllabus.teachingAssistants ?? []
        gradeWeights = syllabus.gradeWeights ?? []
        gradingBreakdown = cleaned(syllabus.gradingBreakdown)
        absenceLimit = cleaned(syllabus.absenceLimit)
        latePolicy = cleaned(syllabus.latePolicy)
    }

    var hasSchedule: Bool {
        return classTimes != nil || officeHours != nil
    }

    var hasGrading: Bool {
        return !gradeWeights.isEmpty || gradingBreakdown != nil
    }

    var hasRules: Bool {
        return absenceLimit != nil || latePolicy != nil
    }

    var isEmpty: Bool {
        return !hasSchedule && people.isEmpty && !hasGrading && !hasRules
    }

    // Professor first, then the TAs
    var people: [ClassPerson] {
        var list: [ClassPerson] = []
        if let professorName = professorName {
            list.append(ClassPerson(name: professorName, role: "Professor", email: professorEmail))
        }
        for ta in teachingAssistants {
            list.append(ClassPerson(name: ta.name, role: "TA", email: ta.email))
        }
        return list
    }

    // e.g. "Dr. Bob, 3 TAs, grading"
    var summary: String {
        var parts: [String] = []
        if let professorName = professorName {
            parts.append(professorName)
        }
        let taCount = teachingAssistants.count
        if taCount == 1 {
            parts.append("1 TA")
        } else if taCount > 1 {
            parts.append("\(taCount) TAs")
        }
        if hasGrading {
            parts.append("grading")
        }
        if parts.isEmpty {
            if hasSchedule {
                parts.append("class times")
            }
            if hasRules {
                parts.append("rules")
            }
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Colors
// Light + dark versions live in Assets.xcassets (the ClassInfo… color sets)
enum ClassInfoColors {
    static let card = Color("ClassInfoCard")
    static let sheet = Color("ClassInfoSheet")
    static let box = Color("ClassInfoBox")
    static let navy = Color("ClassInfoNavy")
    static let pill = Color("ClassInfoPill")
    static let pillText = Color("ClassInfoPillText")

    // Grading bar segments, darkest first
    static let segments: [Color] = [
        Color(red: 0.12, green: 0.36, blue: 0.49),
        Color(red: 0.25, green: 0.56, blue: 0.75),
        Color(red: 0.49, green: 0.73, blue: 0.87),
        Color(red: 0.71, green: 0.85, blue: 0.93),
        Color(red: 0.60, green: 0.66, blue: 0.71),
        Color(red: 0.80, green: 0.84, blue: 0.86)
    ]
}

// MARK: - Card
struct ClassInfoCard: View {
    let title: String
    let subtitle: String
    let onView: () -> Void

    var body: some View {
        Button(action: onView) {
            HStack(spacing: 12) {
                Image("SyllyReading")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(subtitle)
                        .font(.subheadline)
                        .opacity(0.8)
                        .lineLimit(3)   // long "time, building, room" strings need the room
                }
                .foregroundColor(ClassInfoColors.navy)

                Spacer()

                Text("View")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(ClassInfoColors.pillText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(ClassInfoColors.pill)
                    .clipShape(Capsule())
            }
            .padding(14)
            .background(ClassInfoColors.card)
            .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Sheet
struct ClassInfoSheet: View {
    let info: ClassInfo
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // NavigationStack only for the toolbar: iOS 26 draws its close button in glass
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    header

                    if info.isEmpty {
                        emptyMessage
                    }

                    if info.hasSchedule {
                        VStack(alignment: .leading, spacing: 0) {
                            if let classTimes = info.classTimes {
                                InfoRow(icon: "clock", title: classTimes, subtitle: "When and where")
                            }
                            if info.classTimes != nil && info.officeHours != nil {
                                Divider()
                            }
                            if let officeHours = info.officeHours {
                                InfoRow(icon: "door.left.hand.open", title: "Office hours", subtitle: officeHours)
                            }
                        }
                        .infoBox()
                    }

                    if !info.people.isEmpty {
                        sectionTitle("People")
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(info.people, id: \.name) { person in
                                PersonRow(person: person)
                                // A line between people, not after the last one
                                if person.name != info.people.last?.name {
                                    Divider()
                                }
                            }
                        }
                        .infoBox()
                    }

                    if info.hasGrading {
                        sectionTitle("Grading")
                        VStack(alignment: .leading, spacing: 0) {
                            if info.gradeWeights.isEmpty {
                                // Older scans only have the sentence, no numbers
                                Text(info.gradingBreakdown ?? "")
                                    .font(.subheadline)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.vertical, 12)
                            } else {
                                GradingBar(weights: info.gradeWeights)
                                    .padding(.vertical, 14)
                            }
                        }
                        .infoBox()
                    }

                    if info.hasRules {
                        sectionTitle("Rules")
                        VStack(alignment: .leading, spacing: 0) {
                            if let absenceLimit = info.absenceLimit {
                                InfoRow(icon: "person", title: "Absences", subtitle: absenceLimit)
                            }
                            if info.absenceLimit != nil && info.latePolicy != nil {
                                Divider()
                            }
                            if let latePolicy = info.latePolicy {
                                InfoRow(icon: "hourglass", title: "Late work", subtitle: latePolicy)
                            }
                        }
                        .infoBox()
                    }
                }
                .padding(20)
            }
            .background(ClassInfoColors.sheet.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Class info")
                .font(.title2)
                .fontWeight(.bold)
            Text(info.courseName)
                .font(.subheadline)
                .opacity(0.7)
        }
        .foregroundColor(ClassInfoColors.navy)
        .padding(.bottom, 6)
    }

    private var emptyMessage: some View {
        VStack(spacing: 12) {
            Image("SyllyReading")
                .resizable()
                .scaledToFit()
                .frame(width: 110, height: 110)

            Text("I couldn't find any class info in your syllabus")
                .font(.headline)
                .multilineTextAlignment(.center)

            Text("Class times, your professor, grading and rules show up here when the syllabus lists them.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .foregroundColor(ClassInfoColors.navy)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .infoBox()
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(ClassInfoColors.navy.opacity(0.75))
            .padding(.top, 8)
    }
}

// The white rounded box each sheet section sits in
extension View {
    func infoBox() -> some View {
        self
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ClassInfoColors.box)
            .cornerRadius(14)
    }
}

// MARK: - Rows
struct InfoRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundColor(ClassInfoColors.pill)
                .frame(width: 20)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .fontWeight(.medium)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 12)
    }
}

struct PersonRow: View {
    let person: ClassPerson

    var body: some View {
        HStack(spacing: 12) {
            Text(initials)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(ClassInfoColors.pill)
                .frame(width: 40, height: 40)
                .background(ClassInfoColors.card)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(person.name)
                    .font(.body)
                    .fontWeight(.medium)
                Text(roleText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if let email = person.email, let url = URL(string: "mailto:\(email)") {
                Link(destination: url) {
                    Image(systemName: "envelope")
                        .font(.subheadline)
                        .foregroundColor(ClassInfoColors.pill)
                        .frame(width: 44, height: 44)
                        .background(ClassInfoColors.card)
                        .clipShape(Circle())
                }
                .accessibilityLabel("Email \(person.name)")
            }
        }
        .padding(.vertical, 10)
    }

    private var roleText: String {
        if person.email == nil {
            return "\(person.role) · no email listed"
        }
        return person.role
    }

    // "Dr. Bob Wasabi" → "EM" (titles like Dr. skipped)
    private var initials: String {
        var letters = ""
        for word in person.name.split(separator: " ") {
            if word.hasSuffix(".") {
                continue
            }
            if let first = word.first {
                letters.append(first)
            }
            if letters.count == 2 {
                break
            }
        }
        return letters.uppercased()
    }
}

// MARK: - Grading bar
struct GradingBar: View {
    let weights: [ParsedGradeWeight]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // GeometryReader tells us how wide the bar is, so each piece can be sized by its percent
            GeometryReader { geo in
                HStack(spacing: 3) {
                    ForEach(weights.indices, id: \.self) { index in
                        Rectangle()
                            .fill(color(at: index))
                            .frame(width: segmentWidth(weights[index], barWidth: geo.size.width))
                    }
                }
            }
            .frame(height: 12)
            .clipShape(Capsule())

            LazyVGrid(columns: legendColumns, alignment: .leading, spacing: 10) {
                ForEach(weights.indices, id: \.self) { index in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(color(at: index))
                            .frame(width: 8, height: 8)
                        Text(weights[index].category)
                            .font(.subheadline)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(formatted(weights[index].percent))%")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                }
            }
        }
    }

    // Two columns cut names like "Assignments" off, so long names get one column
    private var legendColumns: [GridItem] {
        for weight in weights {
            if weight.category.count > 10 {
                return [GridItem(.flexible())]
            }
        }
        return [GridItem(.flexible(), spacing: 20), GridItem(.flexible())]
    }

    // More than 6 categories reuses the colors from the start
    private func color(at index: Int) -> Color {
        let segments = ClassInfoColors.segments
        return segments[index % segments.count]
    }

    private func segmentWidth(_ weight: ParsedGradeWeight, barWidth: CGFloat) -> CGFloat {
        var totalPercent = 0.0
        for item in weights {
            totalPercent += item.percent
        }
        if totalPercent <= 0 {
            return 0
        }

        // Take the 3pt gaps out first, then split what's left by percent
        let gapSpace = CGFloat(weights.count - 1) * 3
        let usableWidth = barWidth - gapSpace
        let share = weight.percent / totalPercent
        return max(0, usableWidth * share)
    }

    // 15.0 → "15", 12.5 → "12.5"
    private func formatted(_ percent: Double) -> String {
        if percent == percent.rounded() {
            return String(Int(percent))
        }
        return String(percent)
    }
}
