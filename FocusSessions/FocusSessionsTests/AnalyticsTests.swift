import XCTest
@testable import FocusSessions

/// SessionManager analytics math, including the divide-by-zero guards.
final class AnalyticsTests: XCTestCase {

    private func makeManager(with sessions: [Session]) -> SessionManager {
        let m = SessionManager()
        // Replace whatever loaded/seeded with our controlled set (bypasses the load guard).
        m.replaceAllSessions(sessions)
        return m
    }

    private func todaySession(hour: Int, duration: Int, categories: [String: CategoryData], total: Int) -> Session {
        let start = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())!
        return Session(date: start, timestamp: start, description: "x",
                       categories: categories, totalCount: total, duration: duration)
    }

    func testTotalMinutesToday() {
        let s1 = todaySession(hour: 9, duration: 30, categories: ["a": CategoryData(color: "#111", count: 2, categoryName: "A")], total: 2)
        let s2 = todaySession(hour: 11, duration: 15, categories: ["a": CategoryData(color: "#111", count: 1, categoryName: "A")], total: 1)
        let m = makeManager(with: [s1, s2])
        XCTAssertEqual(m.totalMinutes(for: .today), 45)
    }

    func testCategoryBreakdownProportional() {
        // One 60-min session split 3:1 between two categories → 45 / 15 minutes.
        let s = todaySession(hour: 10, duration: 60, categories: [
            "a": CategoryData(color: "#111", count: 3, categoryName: "Alpha"),
            "b": CategoryData(color: "#222", count: 1, categoryName: "Beta"),
        ], total: 4)
        let m = makeManager(with: [s])
        let breakdown = m.categoryBreakdown(for: .today)
        let alpha = breakdown.first { $0.category == "Alpha" }
        let beta = breakdown.first { $0.category == "Beta" }
        XCTAssertEqual(alpha?.minutes, 45)
        XCTAssertEqual(beta?.minutes, 15)
        XCTAssertEqual(alpha?.percentage ?? 0, 75, accuracy: 0.5)
    }

    /// A malformed session with totalCount == 0 must NOT crash or produce NaN.
    func testZeroTotalCountIsSafe() {
        let bad = todaySession(hour: 10, duration: 30, categories: [
            "a": CategoryData(color: "#111", count: 1, categoryName: "A")
        ], total: 0)
        let m = makeManager(with: [bad])
        let breakdown = m.categoryBreakdown(for: .today)
        // Guarded: the zero-total session is skipped, so no NaN leaks in.
        for entry in breakdown {
            XCTAssertFalse(entry.percentage.isNaN)
            XCTAssertFalse(entry.minutes < 0)
        }
        // CSV export must not crash on a zero-total session.
        _ = m.exportToCSV()
    }

    func testMostProductiveHourEmptyIsDash() {
        let m = makeManager(with: [])
        XCTAssertEqual(m.mostProductiveHour(for: .today), "-")
    }

    func testCSVExportEscapesAndUsesStoredNames() {
        // A category name with a comma and a quote must be escaped, and the stored name used.
        let s = todaySession(hour: 9, duration: 15, categories: [
            "uuid-key": CategoryData(color: "#111", count: 1, categoryName: "Foo, \"bar\"")
        ], total: 1)
        let m = makeManager(with: [s])
        let csv = m.exportToCSV()
        XCTAssertTrue(csv.contains("Foo, \"\"bar\"\""), "interior quotes should be doubled and field quoted")
        XCTAssertFalse(csv.contains("uuid-key"), "raw key should not leak into CSV")
    }
}
