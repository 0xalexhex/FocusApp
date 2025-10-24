import Foundation
import SwiftUI
import Combine

/// Status of a single planned block as the day progresses.
enum PlanBlockStatus: String, Codable {
    case planned        // not yet done
    case done           // completed as planned
    case skipped        // intentionally not done
    case procrastinated // time went to something off-plan / distraction
}

/// One time-blocked entry in a day plan. Maps onto the app's 15-minute session model:
/// each block is one (or a few) 15-minute focus sessions aimed at a goal.
struct PlanBlock: Identifiable, Codable {
    var id: String
    var startTime: Date          // when the block is scheduled to begin
    var durationMinutes: Int     // typically a multiple of 15
    var folderName: String       // attribution: which work folder
    var projectName: String      // which project within the folder
    var taskName: String         // which task
    var goal: String             // what "done" looks like for this block
    var status: PlanBlockStatus

    enum CodingKeys: String, CodingKey {
        case id, startTime, durationMinutes, folderName, projectName, taskName, goal, status
    }

    init(id: String = UUID().uuidString,
         startTime: Date,
         durationMinutes: Int = 15,
         folderName: String = "",
         projectName: String = "",
         taskName: String = "",
         goal: String = "",
         status: PlanBlockStatus = .planned) {
        self.id = id
        self.startTime = startTime
        self.durationMinutes = durationMinutes
        self.folderName = folderName
        self.projectName = projectName
        self.taskName = taskName
        self.goal = goal
        self.status = status
    }

    // Defensive decode (see [[focus-sessions-ai-dnd-decisions]] / CLAUDE.md persistence rules):
    // every field falls back so older/partial data never fails the whole plan decode.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        startTime = try c.decodeIfPresent(Date.self, forKey: .startTime) ?? Date()
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 15
        folderName = try c.decodeIfPresent(String.self, forKey: .folderName) ?? ""
        projectName = try c.decodeIfPresent(String.self, forKey: .projectName) ?? ""
        taskName = try c.decodeIfPresent(String.self, forKey: .taskName) ?? ""
        goal = try c.decodeIfPresent(String.self, forKey: .goal) ?? ""
        let rawStatus = try c.decodeIfPresent(String.self, forKey: .status) ?? "planned"
        status = PlanBlockStatus(rawValue: rawStatus) ?? .planned
    }

    private static let startFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()

    var formattedStart: String {
        PlanBlock.startFormatter.string(from: startTime)
    }
}

/// A day's time-blocked schedule.
struct DayPlan: Codable {
    var date: Date
    var blocks: [PlanBlock]

    enum CodingKeys: String, CodingKey { case date, blocks }

    init(date: Date = Date(), blocks: [PlanBlock] = []) {
        self.date = date
        self.blocks = blocks
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        blocks = try c.decodeIfPresent([PlanBlock].self, forKey: .blocks) ?? []
    }
}

/// Owns the user's plans (one per day, for today or any future date) and persists them
/// to UserDefaults, following the same load-failed guard as SessionManager (a corrupt
/// read never overwrites data). Plans are keyed by day so a plan made for "tomorrow" or a
/// date weeks out survives until that day passes.
class DayPlanManager: ObservableObject {
    /// All stored plans, keyed by the start-of-day of their date.
    @Published private(set) var plans: [Date: DayPlan] = [:]
    /// The day currently shown/edited in the UI. Defaults to today.
    @Published var selectedDate: Date = Calendar.current.startOfDay(for: Date())

    private let planKey = "dayPlansData"
    private(set) var loadFailed = false

    init() {
        loadPlans()
    }

    /// The plan for the currently-selected day (nil if none yet).
    var plan: DayPlan? {
        plans[Calendar.current.startOfDay(for: selectedDate)]
    }

    private func loadPlans() {
        guard let data = UserDefaults.standard.data(forKey: planKey) else { return }
        do {
            let stored = try JSONDecoder().decode([DayPlan].self, from: data)
            let cal = Calendar.current
            // Keep recent past (so old plans stay reviewable), today, and future.
            // Prune only plans older than ~90 days to bound storage growth.
            let floor = cal.date(byAdding: .day, value: -90, to: cal.startOfDay(for: Date())) ?? .distantPast
            for p in stored where cal.startOfDay(for: p.date) >= floor {
                plans[cal.startOfDay(for: p.date)] = p
            }
        } catch {
            loadFailed = true
            print("⚠️ Failed to decode \(planKey): \(error). Plan data left untouched.")
        }
    }

    func save() {
        guard !loadFailed else {
            print("⚠️ Skipping save: existing plan data failed to load and would be overwritten.")
            return
        }
        if let encoded = try? JSONEncoder().encode(Array(plans.values)) {
            UserDefaults.standard.set(encoded, forKey: planKey)
        }
    }

    func setPlan(_ newPlan: DayPlan) {
        loadFailed = false
        plans[Calendar.current.startOfDay(for: newPlan.date)] = newPlan
        save()
    }

    func updateBlockStatus(_ blockID: String, to status: PlanBlockStatus) {
        let key = Calendar.current.startOfDay(for: selectedDate)
        guard var p = plans[key],
              let idx = p.blocks.firstIndex(where: { $0.id == blockID }) else { return }
        p.blocks[idx].status = status
        plans[key] = p
        save()
    }

    /// Remove the plan for the currently-selected day.
    func clearSelected() {
        loadFailed = false
        plans[Calendar.current.startOfDay(for: selectedDate)] = nil
        save()
    }
}
