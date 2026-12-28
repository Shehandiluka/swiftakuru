import XCTest

/// The Singlish engine (Shared/Singlish.swift) — same cases as tests/singlish.test.js, but on the real Swift code.
final class SinglishTests: XCTestCase {
    static let cases: [(String, String)] = [
        ("amma", "අම්ම"),
        ("ammaa", "අම්මා"),
        ("thaaththaa", "තාත්තා"),
        ("thaththaa", "තත්තා"),
        ("lankaava", "ලන්කාව"),
        ("laxkaava", "ලංකාව"),
        ("shrii", "ශ්‍රී"),
        ("prashnaya", "ප්‍රශ්නය"),
        ("vidhyaava", "විද්‍යාව"),
        ("kohomadha", "කොහොමද"),
        ("mama", "මම"),
        ("oyaa", "ඔයා"),
        ("hodhayi", "හොදයි"),
        ("hozdhayi", "හොඳයි"),
        ("sthuthiyi", "ස්තුතියි"),
        ("aayuboovan", "ආයුබෝවන්"),
        ("aayubowan", "ආයුබොවන්"),
        ("geeya", "ගේය"),
        ("giiya", "ගීය"),
        ("kee", "කේ"),
        ("ee", "ඒ"),
        ("kii", "කී"),
        ("siKhaa", "සිඛා"),
        ("Ruthuva", "ඍතුව"),
        ("kRuthi", "කෘති"),
        ("paasala", "පාසල"),
        ("sinhala", "සින්හල"),
        ("sixhala", "සිංහල"),
        ("kaeema", "කෑම"),
        ("baeheyi", "බැහෙයි"),
        ("gedhara", "ගෙදර"),
        ("LamayaaTa", "ළමයාඨ"),
        ("lamayaata", "ලමයාට"),
        ("eyaa", "එයා"),
        ("Eka", "ඒක"),
        ("mokakdha", "මොකක්ද"),
        ("karanna", "කරන්න"),
        ("kaeevaadha", "කෑවාද"),
    ]

    func testConversionTable() {
        var failed: [String] = []
        for (roman, sinhala) in Self.cases where Singlish.convert(roman) != sinhala {
            failed.append("\(roman) → \(Singlish.convert(roman)) (expected \(sinhala))")
        }
        XCTAssertTrue(failed.isEmpty, failed.joined(separator: "\n"))
    }

    func testDAndDhAreDifferentLetters() {
        // the scheme: d = ඩ, dh = ද — the Home hint therefore says "kohomadha"
        XCTAssertEqual(Singlish.convert("kohomadha"), "කොහොමද")
        XCTAssertNotEqual(Singlish.convert("kohomada"), "කොහොමද")
    }

    func testPlainTextAndDigitsPassThrough() {
        XCTAssertEqual(Singlish.convert("123"), "123")
        XCTAssertEqual(Singlish.convert(""), "")
    }
}
