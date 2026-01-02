import XCTest
@testable import FocusSessions

/// The AI chat plan extraction — the logic that broke before (parsing mid-stream
/// fragments) and the natural-language date handling.
final class AIChatTests: XCTestCase {

    private let day = Calendar.current.startOfDay(for: Date())

    func testLastClosedPlanJSONReturnsNilWhileStreaming() {
        // Open fence, no closing ``` yet — must return nil (don't parse a fragment).
        let midStream = "Here's your plan:\n```plan\n{\"blocks\":[{\"startTime\":\"09:00\""
        XCTAssertNil(ChatPrompt.lastClosedPlanJSON(in: midStream))
    }

    func testLastClosedPlanJSONReturnsJSONWhenClosed() {
        let complete = "Sure!\n```plan\n{\"blocks\":[]}\n```\nAnything else?"
        let json = ChatPrompt.lastClosedPlanJSON(in: complete)
        XCTAssertEqual(json, "{\"blocks\":[]}")
    }

    func testExtractPlanParsesBlocks() {
        let text = """
        I scheduled your call first.
        ```plan
        {"blocks":[{"startTime":"09:00","durationMinutes":15,"folderName":"","projectName":"","taskName":"Recruiter call","goal":"sync"}]}
        ```
        """
        let extracted = ChatPrompt.extractPlan(from: text, fallbackDate: day)
        XCTAssertNotNil(extracted)
        XCTAssertEqual(extracted?.plan.blocks.count, 1)
        XCTAssertEqual(extracted?.plan.blocks.first?.taskName, "Recruiter call")
        XCTAssertEqual(extracted?.plan.blocks.first?.durationMinutes, 15)
    }

    func testExtractPlanHonorsExplicitDate() {
        let text = """
        ```plan
        {"date":"2027-01-15","blocks":[{"startTime":"08:00","durationMinutes":30,"taskName":"X","goal":"y"}]}
        ```
        """
        let extracted = ChatPrompt.extractPlan(from: text, fallbackDate: day)
        XCTAssertNotNil(extracted)
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: extracted!.targetDate)
        XCTAssertEqual(comps.year, 2027)
        XCTAssertEqual(comps.month, 1)
        XCTAssertEqual(comps.day, 15)
    }

    func testDisplayTextStripsPlanBlock() {
        let text = "Here is the plan.\n```plan\n{\"blocks\":[]}\n```"
        XCTAssertEqual(ChatPrompt.displayText(text), "Here is the plan.")
    }

    func testParsePlanRejectsMalformedTimes() {
        // "25:99" out of range, "9:00 AM" not HH:mm → both dropped; one valid remains.
        let text = """
        ```plan
        {"blocks":[
          {"startTime":"25:99","durationMinutes":15,"taskName":"bad1","goal":""},
          {"startTime":"9:00 AM","durationMinutes":15,"taskName":"bad2","goal":""},
          {"startTime":"14:30","durationMinutes":30,"taskName":"good","goal":""}
        ]}
        ```
        """
        let extracted = ChatPrompt.extractPlan(from: text, fallbackDate: day)
        XCTAssertEqual(extracted?.plan.blocks.count, 1)
        XCTAssertEqual(extracted?.plan.blocks.first?.taskName, "good")
    }

    func testParsePlanThrowsOnNonJSON() {
        XCTAssertThrowsError(try PlanPrompt.parsePlan(from: "not json at all", targetDate: day))
    }

    func testProviderRegistry() {
        XCTAssertEqual(AIProvider.claude.keychainAccount, "apiKey-claude")
        XCTAssertEqual(AIProvider.deepseek.keychainAccount, "apiKey-deepseek")
        XCTAssertEqual(AIProvider.allCases.count, 2)
    }
}
