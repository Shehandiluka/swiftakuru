import Foundation

/// When to show Apple's "Enjoying Swift Akuru?" rating sheet (SKStoreReviewController / requestReview).
/// Only for people who really use the keyboard, at most once per app version — and iOS itself
/// shows the sheet at most 3 times a year, so asking politely matters.
enum ReviewPolicy {
    static let minDays = 3          // opened the app on at least 3 different days
    static let minWords = 30        // the keyboard has learned at least 30 words from their typing

    static func shouldAsk(daysUsed: Int, wordsLearned: Int, keyboardOn: Bool, version: String, lastAskedVersion: String?) -> Bool {
        keyboardOn && daysUsed >= minDays && wordsLearned >= minWords && lastAskedVersion != version
    }

    /// Call once per app open; returns true when the sheet should be requested now (and remembers it).
    static func recordOpenAndCheck(defaults d: UserDefaults = .standard, today: Date = Date(), wordsLearned: Int, keyboardOn: Bool, version: String) -> Bool {
        let day = ISO8601DateFormatter.string(from: today, timeZone: .current, formatOptions: [.withFullDate])
        var days = Set(d.stringArray(forKey: "review.days") ?? [])
        days.insert(day)
        d.set(Array(days.sorted().suffix(30)), forKey: "review.days")
        guard shouldAsk(daysUsed: days.count, wordsLearned: wordsLearned, keyboardOn: keyboardOn, version: version, lastAskedVersion: d.string(forKey: "review.askedVersion")) else { return false }
        d.set(version, forKey: "review.askedVersion")
        return true
    }
}
