//
//  ClaudeService.swift
//  Sylly
//
//  Created by aryan on 2/2/26.
//
//  This service sends syllabus and study guide text to the Sylly proxy
//  and gets back structured data
//

import Foundation
import SwiftUI
import UIKit

// MARK: - Claude Service
// Talks to the Cloudflare worker, which holds the API key and the prompt.
class ClaudeService {

    // MARK: - API Configuration
    // var, so a test can point it at the Worker on my Mac
    var workerURL = "https://sylly-proxy.aryanl.workers.dev"

    // MARK: - Main Function: Parse Syllabus
    // Takes raw text from OCR and returns structured course data
    // Input: String (raw syllabus text from the OCR)
    // Output: ParsedSyllabus (course name, code, and assignments)
    func parseSyllabus(from text: String) async throws -> ParsedSyllabus {
        let jsonData = try await send(text, to: "scan-v2")

        // Decode throws Foundation's own error, which reaches the user as
        // "the data couldn't be read". Everything else here throws a ClaudeError.
        do {
            return try JSONDecoder().decode(ParsedSyllabus.self, from: jsonData)
        } catch {
            throw ClaudeError.parsingError
        }
    }

    // MARK: - Sort a Study Guide
    // Turns a study guide's text into topics, each with a few small steps.
    // No topics means there was nothing to study in it.
    func sortStudyGuide(from text: String) async throws -> ParsedStudyGuide {
        let jsonData = try await send(text, to: "study-guide")
        do {
            return try JSONDecoder().decode(ParsedStudyGuide.self, from: jsonData)
        } catch {
            throw ClaudeError.studyGuideError
        }
    }

    // MARK: - Write the Sunday Review
    // Sends the week's facts, gets back what Sylly wrote.
    // isFree = this is their free one, so the Worker's switch can say no
    func writeSundayReview(from facts: String, isFree: Bool) async throws -> SundayReview {
        let jsonData = try await send(facts, to: "sunday-review", isFree: isFree)
        do {
            return try JSONDecoder().decode(SundayReview.self, from: jsonData)
        } catch {
            throw ClaudeError.sundayReviewError
        }
    }

    // MARK: - Send to the Worker
    // Everything goes through here. Gives back Claude's answer as JSON.
    private func send(_ text: String, to path: String, isFree: Bool = false) async throws -> Data {

        // Step 1: Build the request
        // Points at the worker, not Anthropic
        guard let url = URL(string: "\(workerURL)/\(path)") else {
            throw ClaudeError.invalidURL
        }

        // Creates a request object and gives it the API URL
        var request = URLRequest(url: url)
        // Back to URLSession's default. 30s was too tight — a long syllabus can take
        // that long to come back, and a timeout loses the scan after the tokens are paid for.
        request.timeoutInterval = 60
        // Set the HTTP method to POST which means to send data
        request.httpMethod = "POST"

        // No API key here any more — the proxy holds it. identifierForVendor is what the
        // proxy counts scans against, so one phone can't hammer it.
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let deviceID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown-device"
        request.setValue(deviceID, forHTTPHeaderField: "x-sylly-device")

        // Step 2: Create the request body
        // Just the text. Model, prompt and token limit live in the proxy now.
        var requestBody: [String: Any] = [
            "text": text
        ]
        if isFree {
            requestBody["isFree"] = true
        }

        // Convert the dictionary to JSON data
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        // Step 3: Send the request and wait for response
        // URLSession is Apple's tool for making network requests
        let (data, response) = try await URLSession.shared.data(for: request)

        // Step 4: Check if the request was successful
        // HTTP 200 means "OK, it worked!"
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeError.invalidResponse
        }

        // The free Sunday Review is turned off, so the app shows the paywall
        if isFree && httpResponse.statusCode == 403 {
            throw ClaudeError.needsPro
        }

        // Using Claude HTTP Errors format for debugging if not working
        // If not 200, something went wrong
        if httpResponse.statusCode != 200 {
            // Try to get error message from response
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorInfo = errorJson["error"] as? [String: Any],
               let message = errorInfo["message"] as? String {
                throw ClaudeError.apiError(message)
            }
            throw ClaudeError.apiError("HTTP \(httpResponse.statusCode)")
        }

        // Step 5: Parse Claude's response
        // Claude returns JSON with the response inside "content"
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstContent = content.first,
              let responseText = firstContent["text"] as? String else {
            throw ClaudeError.parsingError
        }

        // Step 6: Clean up the response
        // Sometimes Claude wraps JSON in ```json blocks - remove them
        let cleanedResponse = responseText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Step 7: Back to data, so the caller can turn it into its own struct
        guard let jsonData = cleanedResponse.data(using: .utf8) else {
            throw ClaudeError.parsingError
        }
        return jsonData
    }
}

// MARK: - Data Models
// These structs match the JSON format Claude returns

struct ParsedSyllabus: Codable {
    let courseName: String
    let courseCode: String
    let assignments: [ParsedAssignment]

    // Nil means the syllabus didn't say. Missing keys decode to nil on their own.
    // var, not let — a `let` with a default never gets decoded.
    var latePolicy: String? = nil
    var officeHours: String? = nil
    var gradingBreakdown: String? = nil
    var professorName: String? = nil
    var professorEmail: String? = nil
    var teachingAssistants: [ParsedTA]? = nil
    var classTimes: String? = nil
    var absenceLimit: String? = nil
    var gradeWeights: [ParsedGradeWeight]? = nil
    var syllabusText: String? = nil   // set by the app, not Claude, so not in CodingKeys

    // JSON snake_case keys → Swift names
    enum CodingKeys: String, CodingKey {
        case courseName = "course_name"
        case courseCode = "course_code"
        case assignments
        case latePolicy = "late_policy"
        case officeHours = "office_hours"
        case gradingBreakdown = "grading_breakdown"
        case professorName = "professor_name"
        case professorEmail = "professor_email"
        case teachingAssistants = "teaching_assistants"
        case classTimes = "class_times"
        case absenceLimit = "absence_limit"
        case gradeWeights = "grade_weights"
    }
}

struct ParsedStudyGuide: Codable {
    let topics: [ParsedTopic]
}

struct ParsedTopic: Codable {
    let name: String       // "Mitosis"
    let steps: [String]    // "Explain the steps of mitosis"
}

// What Sylly wrote for one Sunday Review
struct SundayReview: Codable {
    let headline: String            // "Two Midterms, Two Days"
    let start: String               // "Start with Biology."
    let why: String                 // "World History is the very next day."
    let pages: [SundayReviewPage]   // the color pages, 1 to 3
    let myTake: [String]            // the paragraphs on the last page

    enum CodingKeys: String, CodingKey {
        case headline
        case start
        case why
        case pages
        case myTake = "my_take"
    }
}

struct SundayReviewPage: Codable {
    let label: String      // "Start here", "Then" or "Quick ones"
    let numbers: [Int]     // matches SundayReviewItem's number
    let title: String
    let reason: String
}

struct ParsedTA: Codable {
    let name: String
    var email: String? = nil
}

struct ParsedGradeWeight: Codable {
    let category: String
    let percent: Double   // Double so "12.5" decodes too
}

struct ParsedAssignment: Codable {
    let title: String
    let date: String      // Format: "YYYY-MM-DD"
    let type: String      // "exam", "quiz", "homework", "project"

    // Nil falls back to what the app already does: the 7/5/3/1 ladder, and a notification
    // body built from the title alone.
    var leadDays: Int? = nil
    var detail: String? = nil
    var topics: [String]? = nil   // exams + quizzes only

    enum CodingKeys: String, CodingKey {
        case title
        case date
        case type
        case leadDays = "lead_days"
        case detail
        case topics
    }
}

// MARK: - Claude Errors
// Custom error types for Claude API issues
enum ClaudeError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case apiError(String)
    case parsingError
    case studyGuideError
    case sundayReviewError
    case needsPro

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .apiError(let message):
            return "API Error: \(message)"
        case .parsingError:
            return "Sylly couldn't read that syllabus. Try scanning it again."
        case .studyGuideError:
            return "Sylly couldn't read that study guide. Try again."
        case .sundayReviewError:
            return "Sylly couldn't write your Sunday Review. Try again."
        case .needsPro:
            return "Sunday Review is part of Sylly Pro."
        }
    }
}
