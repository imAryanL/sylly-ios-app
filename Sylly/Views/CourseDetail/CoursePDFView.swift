//
//  CoursePDFView.swift
//  Sylly
//
//  The page a friend gets when you share a course. Made to look good without the app.
//

import SwiftUI

// One month on the page, with everything due in it
struct PDFMonth: Identifiable {
    let id = UUID()
    var name: String
    var assignments: [Assignment]
}

struct CoursePDFView: View {

    // MARK: - Properties
    let course: Course

    // Normal US paper size
    private let pageWidth: CGFloat = 612
    private let pageHeight: CGFloat = 792
    private let bottomHeight: CGFloat = 194

    // Only the biggest dates, so the page stays short and easy to read.
    // A class with no info has an empty middle, so it gets a few more.
    private var assignmentLimit: Int {
        if gradeWeights.isEmpty && goodToKnow.isEmpty {
            return 8
        }
        return 5
    }

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                titlePart
                    .frame(height: 124, alignment: .bottom)    // room for a 2-line class name

                Rectangle()
                    .fill(AppColors.primary)
                    .frame(height: 2)
                    .padding(.bottom, 8)

                datesPart

                infoPart
                    .padding(.top, 26)
            }
            .padding(.horizontal, 44)
            .padding(.top, 30)

            Spacer(minLength: 0)

            bottomPart
        }
        .frame(width: pageWidth, height: pageHeight)
        .background(Color.white)
        // Paper is always white, even if the phone is in dark mode
        .environment(\.colorScheme, .light)
    }

    // MARK: - Title Part
    private var titlePart: some View {
        HStack(alignment: .bottom, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(course.name)
                    .font(.system(size: 29, weight: .bold))
                    .foregroundColor(ClassInfoColors.navy)
                    // Long names use 2 lines, then get a little smaller
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text(subtitle)
                    .font(.system(size: 16))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.bottom, 12)

            Spacer(minLength: 0)

            Text("I read the whole\nsyllabus. Here's what\nyou need to know.")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(ClassInfoColors.navy)
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(ClassInfoColors.card)
                .cornerRadius(14)
                .fixedSize()
                .padding(.bottom, 32)

            Image("SyllyReading")
                .resizable()
                .scaledToFit()
                .frame(width: 110, height: 110)
        }
    }

    // MARK: - Dates Part
    private var datesPart: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(months) { month in
                HStack(alignment: .top, spacing: 0) {
                    Text(month.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(ClassInfoColors.pill)
                        .frame(width: 120, alignment: .leading)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(month.assignments) { assignment in
                            assignmentRow(assignment)
                        }
                    }
                }
                .padding(.vertical, 8)

                Divider()
            }

            if hiddenCount > 0 {
                Text(moreText)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(ClassInfoColors.pill)
                    .padding(.top, 12)
            }
        }
    }

    // One line: "15 Mon   Exam 1   Chapters 1-4"
    private func assignmentRow(_ assignment: Assignment) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(assignment.dueDate.formatted(.dateTime.day()))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(ClassInfoColors.navy)
                .frame(width: 36, alignment: .leading)

            Text(assignment.dueDate.formatted(.dateTime.weekday(.abbreviated)))
                .font(.system(size: 14))
                .foregroundColor(.gray)
                .frame(width: 58, alignment: .leading)

            // Uses the first one that fits, so a long detail is hidden instead of cut off
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    rowTitle(assignment)
                    Text(assignment.detail ?? "")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                }
                rowTitle(assignment)
            }
        }
        .lineLimit(1)
    }

    private func rowTitle(_ assignment: Assignment) -> some View {
        Text(assignment.title)
            .font(.system(size: 15, weight: titleWeight(for: assignment)))
            .foregroundColor(ClassInfoColors.navy)
    }

    // MARK: - Info Part
    // Grade bars and "Good to know". Each side only shows if the syllabus had it.
    private var infoPart: some View {
        HStack(alignment: .top, spacing: 30) {
            if !gradeWeights.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    partTitle("What it's worth")
                    ForEach(gradeWeights, id: \.category) { weight in
                        gradeBar(weight)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !goodToKnow.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    partTitle("Good to know")
                    ForEach(goodToKnow, id: \.self) { fact in
                        Text(fact)
                            .font(.system(size: 13))
                            .foregroundColor(ClassInfoColors.navy)
                            .lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func partTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(ClassInfoColors.pill)
    }

    // 40% is an 80pt bar, 20% is a 40pt bar
    private func gradeBar(_ weight: ParsedGradeWeight) -> some View {
        HStack(spacing: 8) {
            Text(weight.category)
                .font(.system(size: 13))
                .foregroundColor(ClassInfoColors.navy)
                .lineLimit(1)
                .frame(width: 84, alignment: .leading)

            Capsule()
                .fill(AppColors.primary)
                .frame(width: min(weight.percent * 2, 110), height: 11)

            Text("\(weight.percent.formatted())%")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(ClassInfoColors.navy)
        }
    }

    // MARK: - Bottom Part
    // The part that makes them curious about the app
    private var bottomPart: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bottomTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)    // long exam names get smaller
                    Text("Want a plan for it?")
                }
                .font(.system(size: 21, weight: .bold))
                .foregroundColor(ClassInfoColors.navy)
                .frame(width: 290, alignment: .leading)
                Text("I made this page from one syllabus. Show me yours and I'll do the same. Your first study plan is free.")
                    .font(.system(size: 14))
                    .foregroundColor(ClassInfoColors.navy)
                    .frame(width: 270, alignment: .leading)
                Text("Get Sylly on the App Store")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(ClassInfoColors.pill)
                    .clipShape(Capsule())
                    .padding(.top, 4)
            }
            .padding(.top, 18)

            Spacer()

            planPeek
                .padding(.top, 18)
        }
        .padding(.horizontal, 44)
        .frame(width: pageWidth, height: bottomHeight, alignment: .top)
        .background(ClassInfoColors.card)
        .clipped()    // cuts off the phone at the edge of the page, on purpose
    }

    // A little phone with a sample study plan on it
    private var planPeek: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(nextExam?.title ?? "Midterm")
                .font(.system(size: 13, weight: .bold))
                .lineLimit(1)

            VStack(alignment: .leading, spacing: 7) {
                Text("Today")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(ClassInfoColors.pill)
                peekStep("Read over your notes")
                peekStep("Learn the key terms")
                peekStep("Do practice problems")
                peekStep("Go over what felt hard")
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ClassInfoColors.card)
            .cornerRadius(10)
        }
        .foregroundColor(ClassInfoColors.navy)
        .padding(14)
        .frame(width: 200, height: 240, alignment: .top)
        .background(Color.white)
        .cornerRadius(24)
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(ClassInfoColors.navy, lineWidth: 5)
        )
    }

    private func peekStep(_ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "circle")
                .font(.system(size: 11))
                .foregroundColor(ClassInfoColors.pill)
            Text(text)
                .font(.system(size: 12))
        }
    }

    // MARK: - Helper: Grade Weights
    // The 5 worth the most
    private var gradeWeights: [ParsedGradeWeight] {
        let weights = course.gradeWeights ?? []
        let sorted = weights.sorted { $0.percent > $1.percent }
        return Array(sorted.prefix(5))
    }

    // MARK: - Helper: Good To Know
    // The syllabus's own words. Skips anything it didn't have.
    private var goodToKnow: [String] {
        var facts: [String] = []

        if let absences = course.absenceLimit, !absences.isEmpty {
            facts.append(absences)
        }
        if let latePolicy = course.latePolicy, !latePolicy.isEmpty {
            facts.append(latePolicy)
        }
        if let officeHours = course.officeHours, !officeHours.isEmpty {
            facts.append("Office hours: \(officeHours)")
        }

        return facts
    }

    // MARK: - Helper: Next Exam
    // Only one that's after today, so it never offers a plan for an exam that's over
    private var nextExam: Assignment? {
        var exams: [Assignment] = []

        for assignment in biggest {
            let isExam = assignment.type.lowercased() == "exam"
            let isToday = Calendar.current.isDateInToday(assignment.dueDate)

            if isExam && assignment.dueDate > Date() && !isToday {
                exams.append(assignment)
            }
        }

        return exams.min { $0.dueDate < $1.dueDate }
    }

    // "Exam 1 is Feb 15."
    private var bottomTitle: String {
        if let exam = nextExam {
            let day = exam.dueDate.formatted(.dateTime.month(.abbreviated).day())
            return "\(exam.title) is \(day)."
        }
        return "Got an exam coming up?"
    }

    // MARK: - Helper: Subtitle
    // "BIO 210 · Dr. Elena Marsh". Leaves out whatever the syllabus didn't have.
    private var subtitle: String {
        var parts: [String] = []

        if course.code != "N/A" && !course.code.isEmpty {
            parts.append(course.code)
        }
        if let professor = course.professorName, !professor.isEmpty {
            parts.append(professor)
        }

        return parts.joined(separator: " · ")
    }

    // MARK: - Helper: Title Weight
    // Exams are bold, so they stand out
    private func titleWeight(for assignment: Assignment) -> Font.Weight {
        if assignment.type.lowercased() == "exam" {
            return .bold
        }
        return .medium
    }

    // MARK: - Helper: Upcoming
    // Everything from today on. If the class is already over, use all of it.
    private var upcoming: [Assignment] {
        let today = Calendar.current.startOfDay(for: Date())
        let left = course.assignments.filter { $0.dueDate >= today }

        if left.isEmpty {
            return course.assignments
        }
        return left
    }

    // MARK: - Helper: Importance
    // Lower number = shown first
    private func importance(of assignment: Assignment) -> Int {
        let type = assignment.type.lowercased()

        if type == "exam" {
            return 1
        } else if type == "project" {
            return 2
        } else if type == "quiz" {
            return 3
        } else {
            return 4
        }
    }

    // MARK: - Helper: Biggest
    // The most important ones first, and the soonest first when two are the same type
    private var biggest: [Assignment] {
        let sorted = upcoming.sorted { first, second in
            let firstNumber = importance(of: first)
            let secondNumber = importance(of: second)

            if firstNumber == secondNumber {
                return first.dueDate < second.dueDate
            }
            return firstNumber < secondNumber
        }
        return Array(sorted.prefix(assignmentLimit))
    }

    // MARK: - Helper: More Text
    // How many dates didn't make it onto the page
    private var hiddenCount: Int {
        return upcoming.count - biggest.count
    }

    private var moreText: String {
        if hiddenCount == 1 {
            return "+ 1 more date. I can keep track of all of them."
        }
        return "+ \(hiddenCount) more dates. I can keep track of all of them."
    }

    // MARK: - Helper: Months
    // Puts the biggest ones back in date order, then starts a new month each time the month changes
    private var months: [PDFMonth] {
        let byDate = biggest.sorted { $0.dueDate < $1.dueDate }
        var result: [PDFMonth] = []

        for assignment in byDate {
            // "Jan 2027". The year is there so nobody has to guess.
            let name = assignment.dueDate.formatted(.dateTime.month(.abbreviated).year())

            if result.last?.name == name {
                result[result.count - 1].assignments.append(assignment)
            } else {
                result.append(PDFMonth(name: name, assignments: [assignment]))
            }
        }

        return result
    }

    // MARK: - Make the PDF
    // Draws the page into a PDF file and gives back where it was saved. Nil if something went wrong.
    @MainActor
    func makePDF() -> URL? {
        // "/" and ":" can't be in a file name
        let fileName = course.name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileName).pdf")

        var page = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let pdf = CGContext(fileURL as CFURL, mediaBox: &page, nil) else {
            return nil
        }

        let renderer = ImageRenderer(content: self)
        renderer.render { _, drawPage in
            pdf.beginPDFPage(nil)
            drawPage(pdf)

            // The whole blue part at the bottom opens the App Store. A PDF counts up from the bottom, so y is 0.
            if let appStore = URL(string: "https://apps.apple.com/app/id6759631749") {
                let bottom = CGRect(x: 0, y: 0, width: pageWidth, height: bottomHeight)
                pdf.setURL(appStore as CFURL, for: bottom)
            }

            pdf.endPDFPage()
        }
        pdf.closePDF()

        return fileURL
    }
}

// MARK: - Share Sheet
// The PDF that's ready to share. Identifiable so .sheet(item:) can open it.
struct SharedPDF: Identifiable {
    let id = UUID()
    let url: URL
}

// Apple's normal share sheet (AirDrop, Messages...). It's UIKit, so it needs this wrapper.
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        return UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
