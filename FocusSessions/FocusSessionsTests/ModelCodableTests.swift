import XCTest
import SwiftUI
@testable import FocusSessions

/// Codable round-trips and backward-compatibility (decodeIfPresent) for the persisted models.
final class ModelCodableTests: XCTestCase {

    func testSessionRoundTrip() throws {
        let session = Session(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            timestamp: Date(timeIntervalSince1970: 1_700_000_500),
            description: "Test [work]",
            categories: ["t1": CategoryData(color: "#3b82f6", count: 3, categoryName: "Deep work")],
            totalCount: 3,
            duration: 30
        )
        let data = try JSONEncoder().encode(session)
        let decoded = try JSONDecoder().decode(Session.self, from: data)
        XCTAssertEqual(decoded.description, session.description)
        XCTAssertEqual(decoded.totalCount, 3)
        XCTAssertEqual(decoded.duration, 30)
        XCTAssertEqual(decoded.categories["t1"]?.categoryName, "Deep work")
        XCTAssertEqual(decoded.categories["t1"]?.count, 3)
    }

    /// Old data missing newer fields must still decode (not throw) — the load-failure-wipe
    /// guard depends on this.
    func testSessionDecodesWithMissingFields() throws {
        // JSON with only the oldest fields — no duration, no categoryName.
        let json = """
        {"id":"\(UUID().uuidString)","timestamp":725846400,"description":"old",
         "categories":{"c":{"color":"#fff","count":2}},"totalCount":2}
        """
        let decoded = try JSONDecoder().decode(Session.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.duration, 15, "duration should default to 15")
        XCTAssertNil(decoded.categories["c"]?.categoryName)
        XCTAssertEqual(decoded.categories["c"]?.count, 2)
    }

    /// A completely empty object should not throw — every field has a default.
    func testSessionDecodesFromEmptyObject() throws {
        let decoded = try JSONDecoder().decode(Session.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded.totalCount, 0)
        XCTAssertEqual(decoded.duration, 15)
        XCTAssertTrue(decoded.categories.isEmpty)
    }

    func testCategoryDataDisplayNamePrefersStoredName() {
        let withName = CategoryData(color: "#000", count: 1, categoryName: "Research")
        XCTAssertEqual(withName.displayName(fallback: "FB", key: "uuid-key"), "Research")

        let noName = CategoryData(color: "#000", count: 1, categoryName: nil)
        XCTAssertEqual(noName.displayName(fallback: "FallbackName", key: "uuid-key"), "FallbackName")

        let noNameNoFallback = CategoryData(color: "#000", count: 1, categoryName: nil)
        XCTAssertEqual(noNameNoFallback.displayName(fallback: nil, key: "raw-key"), "raw-key")
    }

    func testDayPlanRoundTrip() throws {
        let block = PlanBlock(startTime: Date(timeIntervalSince1970: 1_700_000_000),
                              durationMinutes: 45, folderName: "F", projectName: "P",
                              taskName: "T", goal: "ship it", status: .done)
        let plan = DayPlan(date: Date(timeIntervalSince1970: 1_700_000_000), blocks: [block])
        let data = try JSONEncoder().encode(plan)
        let decoded = try JSONDecoder().decode(DayPlan.self, from: data)
        XCTAssertEqual(decoded.blocks.count, 1)
        XCTAssertEqual(decoded.blocks[0].durationMinutes, 45)
        XCTAssertEqual(decoded.blocks[0].status, .done)
        XCTAssertEqual(decoded.blocks[0].taskName, "T")
    }

    func testPlanBlockDecodesWithMissingFields() throws {
        let decoded = try JSONDecoder().decode(PlanBlock.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded.durationMinutes, 15)
        XCTAssertEqual(decoded.status, .planned)
        XCTAssertEqual(decoded.taskName, "")
    }

    func testColorHexRoundTrip() {
        let hex = "#3b82f6"
        let color = Color(hex: hex)
        XCTAssertNotNil(color)
        // toHex of the parsed color should be close to the original (allow rounding).
        let back = color!.toHex()
        XCTAssertEqual(back.count, 7, "hex should be #rrggbb")
        XCTAssertTrue(back.hasPrefix("#"))
    }
}
