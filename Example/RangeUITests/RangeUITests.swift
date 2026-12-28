import XCTest

/// Two fingers choose everything between them, on a page as in a chart that is written in Swift. Only a UI test has fingers.
@MainActor
final class RangeUITests: XCTestCase {
    func testNumbersOnX() throws { try compare(["-axis", "x", "-values", "numbers"]) }
    func testNumbersOnY() throws { try compare(["-axis", "y", "-values", "numbers"]) }
    func testDates() throws { try compare(["-axis", "x", "-values", "dates"]) }

    /// Swift Charts has no ranges there. If this fails one day, the README has to say so.
    func testWords() {
        XCTAssertEqual(chosen(["-axis", "x", "-values", "words"], chart: "plain"), [])
        XCTAssertEqual(chosen(["-axis", "x", "-values", "words"], chart: "page"), [])
    }

    private func compare(_ arguments: [String]) throws {
        let ranges = try ["plain", "page"].map { chart in
            let all = chosen(arguments, chart: chart)
            XCTAssertGreaterThan(all.count, 2, "\(chart): \(all)")
            // The page hears of that, too.
            XCTAssertEqual(all.last, "nothing", "\(chart)")
            let ends = try XCTUnwrap(all.dropLast().last).split(separator: " ").compactMap { Double($0) }
            XCTAssertEqual(ends.count, 2, "\(chart): \(all)")
            return ends
        }
        // How many of the places on the way come through depends on the time.
        XCTAssertEqual(ranges[0][0], ranges[1][0], accuracy: 0.1, "\(ranges)")
        XCTAssertEqual(ranges[0][1], ranges[1][1], accuracy: 0.1, "\(ranges)")
        XCTAssertGreaterThan(ranges[0][1] - ranges[0][0], 0.1, "\(ranges)")
    }

    /// What the chart tells while two fingers turn around each other.
    private func chosen(_ arguments: [String], chart name: String) -> [String] {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-chart", name]
        app.launch()
        let chart = app.descendants(matching: .any)["chart"].firstMatch
        XCTAssertTrue(chart.waitForExistence(timeout: 30))
        chart.rotate(1, withVelocity: 1)
        let text = app.staticTexts["chosen"].firstMatch
        _ = text.waitForExistence(timeout: 5)
        return text.exists ? text.label.split(separator: ";").map(String.init) : []
    }
}
