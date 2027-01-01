//
//  SavedSundayReview.swift
//  Sylly
//
//  Saves this week's Sunday Review on the phone, so Sylly only writes it once a week.
//

import Foundation

struct SavedSundayReview: Codable {
    let review: SundayReview
    let date: Date              // when Sylly wrote it
    let assignmentIDs: [UUID]   // the list Sylly got, in the same order as its numbers
}

struct SundayReviewStore {

    private let name = "savedSundayReview"

    // MARK: - Save
    // Only keeps one, so the new week replaces the old one
    func save(_ newReview: SavedSundayReview) {
        do {
            let data = try JSONEncoder().encode(newReview)
            UserDefaults.standard.set(data, forKey: name)
        } catch {
            print("Couldn't save the Sunday Review: \(error)")
        }
    }

    // MARK: - Load
    // Nil means there's nothing for this week, so Sylly has to write one
    func load(on day: Date) -> SavedSundayReview? {
        guard let data = UserDefaults.standard.data(forKey: name) else {
            return nil
        }

        do {
            let saved = try JSONDecoder().decode(SavedSundayReview.self, from: data)

            // From last week
            if saved.date < weekStart(for: day) {
                return nil
            }
            return saved
        } catch {
            print("Couldn't read the saved Sunday Review: \(error)")
            return nil
        }
    }

    // MARK: - Week Start
    // The last Sunday at 6 PM, same as the notification
    func weekStart(for day: Date) -> Date {
        let sundaySixPM = DateComponents(hour: 18, minute: 0, second: 0, weekday: 1)
        let lastSunday = Calendar.current.nextDate(after: day, matching: sundaySixPM, matchingPolicy: .nextTime, direction: .backward)
        return lastSunday ?? day
    }
}
