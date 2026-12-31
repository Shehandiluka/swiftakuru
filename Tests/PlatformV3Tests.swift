import XCTest

/// Swift AI 2.0 actions and the old-server fallback.
final class AIActionTests: XCTestCase {
    func testEveryActionHasTitleAndPromptWithTheText() {
        for a in AIClient.Action.allCases {
            XCTAssertFalse(a.title.isEmpty, "\(a)")
            XCTAssertTrue(a.prompt("HELLO-123").contains("HELLO-123"), "\(a) prompt must contain the text")
        }
    }
    func testV1ActionsAreTheOnesEveryServerKnows() {
        XCTAssertEqual(AIClient.Action.v1.count, 11)
        XCTAssertFalse(AIClient.Action.v1.contains(.summarize))
        XCTAssertTrue(AIClient.Action.v1.contains(.fix))
    }
    func testListActionsAreRepliesAndCaptions() {
        XCTAssertTrue(AIClient.Action.reply.isList)
        XCTAssertTrue(AIClient.Action.replyShort.isList)
        XCTAssertTrue(AIClient.Action.caption.isList)
        XCTAssertFalse(AIClient.Action.email.isList)
        XCTAssertFalse(AIClient.Action.summarize.isList)
    }
    func testServerBodyNormalAndCompat() {
        let normal = AIClient.serverBody(.summarize, text: "abc", compat: false)
        XCTAssertEqual(normal["action"], "summarize")
        XCTAssertEqual(normal["text"], "abc")
        // older server: same instruction through `ask`, text included
        let compat = AIClient.serverBody(.summarize, text: "abc", compat: true)
        XCTAssertEqual(compat["action"], "ask")
        XCTAssertTrue(compat["text"]!.hasPrefix("Summarize this text"))
        XCTAssertTrue(compat["text"]!.hasSuffix("abc"))
        XCTAssertLessThan(compat["text"]!.count, 3000, "server caps text at 3000 chars")
    }
    func testNoInventedFactsRuleOnGenerativeActions() {
        for a in [AIClient.Action.expand, .email, .message] {
            XCTAssertTrue(a.prompt("x").contains("Do not invent"), "\(a)")
        }
    }
}

final class TranslationHistoryTests: XCTestCase {
    private func store() -> TranslationHistory {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("th-\(UUID().uuidString).json")
        return TranslationHistory(url: u)
    }
    func testAddNewestFirstAndDeduplicate() {
        let h = store()
        h.add(source: "hello", sourceLang: "English", target: "si", translation: "ආයුබෝවන්", force: true)
        h.add(source: "thanks", sourceLang: "English", target: "si", translation: "ස්තූතියි", force: true)
        h.add(source: "hello", sourceLang: "English", target: "si", translation: "හෙලෝ", force: true)
        XCTAssertEqual(h.entries.map(\.source), ["hello", "thanks"])
        XCTAssertEqual(h.entries.first?.translation, "හෙලෝ")
    }
    func testFavouriteSurvivesClearAndDedupe() {
        let h = store()
        let e = h.add(source: "a", sourceLang: "English", target: "si", translation: "අ", force: true)!
        h.add(source: "b", sourceLang: "English", target: "si", translation: "බ", force: true)
        h.toggleFavorite(e.id)
        h.add(source: "a", sourceLang: "English", target: "si", translation: "අ2", force: true)
        XCTAssertTrue(h.entries.first!.favorite, "re-translating keeps the star")
        h.clear()
        XCTAssertEqual(h.entries.map(\.source), ["a"])
        h.clear(includingFavorites: true)
        XCTAssertTrue(h.entries.isEmpty)
    }
    func testPersistsAndCaps() {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("th-\(UUID().uuidString).json")
        let h = TranslationHistory(url: u)
        for i in 0..<(TranslationHistory.maxKept + 20) {
            h.add(source: "s\(i)", sourceLang: "English", target: "si", translation: "t\(i)", force: true)
        }
        XCTAssertEqual(h.entries.count, TranslationHistory.maxKept)
        XCTAssertEqual(TranslationHistory(url: u).entries.count, TranslationHistory.maxKept)
        XCTAssertEqual(h.search("s119").count, 1)
    }
    func testNothingSavedInPrivateMode() {
        let d = SharedStore.shared.defaults
        let was = d.bool(forKey: SharedStore.K.privateMode)
        d.set(true, forKey: SharedStore.K.privateMode)
        defer { d.set(was, forKey: SharedStore.K.privateMode) }
        let h = store()
        XCTAssertNil(h.add(source: "secret", sourceLang: "English", target: "si", translation: "x"))
        XCTAssertTrue(h.entries.isEmpty)
    }
    func testEmptyIgnored() {
        XCTAssertNil(store().add(source: "  ", sourceLang: "English", target: "si", translation: "x", force: true))
    }
}

final class VoiceInboxTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let n = "vi-\(UUID().uuidString)"
        return UserDefaults(suiteName: n)!
    }
    func testPendingOnceThenUsed() {
        let d = defaults(), used = defaults()
        VoiceInbox.put("  මම හොඳින්  ", defaults: d)
        let p = VoiceInbox.pending(defaults: d, used: used)
        XCTAssertEqual(p?.text, "මම හොඳින්")
        VoiceInbox.markUsed(p!.id, used: used)
        XCTAssertNil(VoiceInbox.pending(defaults: d, used: used), "inserted once only")
        VoiceInbox.put("again", defaults: d)
        XCTAssertEqual(VoiceInbox.pending(defaults: d, used: used)?.text, "again", "a new dictation shows again")
    }
    func testExpiresAfterTTL() {
        let d = defaults()
        let t0 = Date()
        VoiceInbox.put("old", defaults: d, now: t0)
        XCTAssertNotNil(VoiceInbox.pending(defaults: d, used: defaults(), now: t0.addingTimeInterval(60)))
        XCTAssertNil(VoiceInbox.pending(defaults: d, used: defaults(), now: t0.addingTimeInterval(VoiceInbox.ttl + 1)))
    }
    func testEmptyNotStoredAndClear() {
        let d = defaults()
        VoiceInbox.put("   ", defaults: d)
        XCTAssertNil(VoiceInbox.pending(defaults: d, used: defaults()))
        VoiceInbox.put("x", defaults: d)
        VoiceInbox.clear(defaults: d)
        XCTAssertNil(VoiceInbox.pending(defaults: d, used: defaults()))
    }
}

final class ClipboardFileTests: XCTestCase {
    func testRoundTripSortAndSearch() {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("cb-\(UUID().uuidString).json")
        let now = Date()
        let items = [
            ClipboardFile.Item(text: "old note", pinned: false, date: now.addingTimeInterval(-100)),
            ClipboardFile.Item(text: "pinned address", pinned: true, date: now.addingTimeInterval(-500)),
            ClipboardFile.Item(text: "new note", pinned: false, date: now),
        ]
        ClipboardFile.save(items, u)
        let back = ClipboardFile.load(u)
        XCTAssertEqual(back.count, 3)
        XCTAssertEqual(ClipboardFile.sorted(back).map(\.text), ["pinned address", "new note", "old note"])
        XCTAssertEqual(ClipboardFile.sorted(back, matching: "NOTE").map(\.text), ["new note", "old note"])
        XCTAssertNotNil(ClipboardFile.modified(u))
        try? FileManager.default.removeItem(at: u)
        XCTAssertNil(ClipboardFile.modified(u))
        XCTAssertTrue(ClipboardFile.load(u).isEmpty)
    }
    func testReadsFilesWrittenByOlderKeyboards() throws {
        // the keyboard's old Item had the same three fields; Date encodes as seconds since 2001
        let json = #"[{"text":"hi","pinned":true,"date":700000000}]"#
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("cb-\(UUID().uuidString).json")
        try Data(json.utf8).write(to: u)
        XCTAssertEqual(ClipboardFile.load(u).first?.text, "hi")
        XCTAssertEqual(ClipboardFile.load(u).first?.pinned, true)
    }
}

final class PrivacyManifestTests: XCTestCase {
    func testFileTimestampReasonDeclared() throws {
        // Shared/Resources is part of the test bundle's sources
        let b = Bundle(for: Self.self)
        guard let u = b.url(forResource: "PrivacyInfo", withExtension: "xcprivacy") else { throw XCTSkip("manifest not copied into the test bundle") }
        let p = try PropertyListSerialization.propertyList(from: Data(contentsOf: u), format: nil) as! [String: Any]
        let apis = (p["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []).compactMap { $0["NSPrivacyAccessedAPIType"] as? String }
        XCTAssertTrue(apis.contains("NSPrivacyAccessedAPICategoryFileTimestamp"))
        XCTAssertEqual((p["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 8)
        XCTAssertEqual(p["NSPrivacyTracking"] as? Bool, false)
    }
}

final class ReviewPolicyTests: XCTestCase {
    func testOnlyRegularUsersOncePerVersion() {
        XCTAssertFalse(ReviewPolicy.shouldAsk(daysUsed: 3, wordsLearned: 100, keyboardOn: false, version: "2.2.0", lastAskedVersion: nil))
        XCTAssertFalse(ReviewPolicy.shouldAsk(daysUsed: 2, wordsLearned: 100, keyboardOn: true, version: "2.2.0", lastAskedVersion: nil))
        XCTAssertFalse(ReviewPolicy.shouldAsk(daysUsed: 3, wordsLearned: 10, keyboardOn: true, version: "2.2.0", lastAskedVersion: nil))
        XCTAssertTrue(ReviewPolicy.shouldAsk(daysUsed: 3, wordsLearned: 30, keyboardOn: true, version: "2.2.0", lastAskedVersion: "2.1.6"))
        XCTAssertFalse(ReviewPolicy.shouldAsk(daysUsed: 9, wordsLearned: 900, keyboardOn: true, version: "2.2.0", lastAskedVersion: "2.2.0"))
    }
    func testCountsDistinctDaysAndAsksOnce() {
        let d = UserDefaults(suiteName: "rp-\(UUID().uuidString)")!
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        func open(_ day: Int) -> Bool { ReviewPolicy.recordOpenAndCheck(defaults: d, today: t0.addingTimeInterval(Double(day) * 86400), wordsLearned: 50, keyboardOn: true, version: "2.2.0") }
        XCTAssertFalse(open(0)); XCTAssertFalse(open(0)); XCTAssertFalse(open(1))
        XCTAssertTrue(open(2), "third different day")
        XCTAssertFalse(open(3), "not again in the same version")
    }
}
