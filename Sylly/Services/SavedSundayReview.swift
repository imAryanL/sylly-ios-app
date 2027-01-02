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
    // Nil means there's nothing to open, so Sylly has to write one
    func load(on day: Date, isPro: Bool) -> SavedSundayReview? {
        guard let data = UserDefaults.standard.data(forKey: name) else {
            return nil
        }

        do {
            let saved = try JSONDecoder().decode(SavedSundayReview.self, from: data)

            if isTooOld(saved, on: day, isPro: isPro) {
                return nil
            }
            return saved
        } catch {
            print("Couldn't read the saved Sunday Review: \(error)")
            return nil
        }
    }

    // MARK: - Too Old
    // Pro gets a new one every Sunday at 6 PM. The free one stays open for 7 days.
    private func isTooOld(_ saved: SavedSundayReview, on day: Date, isPro: Bool) -> Bool {
        if isPro {
            return saved.date < weekStart(for: day)
        }

        guard let endDate = Calendar.current.date(byAdding: .day, value: 7, to: saved.date) else {
            return true
        }
        return day >= endDate
    }

    // MARK: - Week Start
    // The last Sunday at 6 PM, same as the notification
    func weekStart(for day: Date) -> Date {
        let sundaySixPM = DateComponents(hour: 18, minute: 0, second: 0, weekday: 1)
        let lastSunday = Calendar.current.nextDate(after: day, matching: sundaySixPM, matchingPolicy: .nextTime, direction: .backward)
        return lastSunday ?? day
    }

    // When the next one comes. "Hide until next Sunday" on Home uses it.
    func nextSunday(after day: Date) -> Date {
        let sundaySixPM = DateComponents(hour: 18, minute: 0, second: 0, weekday: 1)
        let nextSunday = Calendar.current.nextDate(after: day, matching: sundaySixPM, matchingPolicy: .nextTime)
        return nextSunday ?? day
    }

    #if DEBUG
    func reset() {
        UserDefaults.standard.removeObject(forKey: name)
    }
    #endif
}
