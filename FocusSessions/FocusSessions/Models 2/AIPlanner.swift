import Foundation

/// Errors surfaced from the AI planner to the UI.
enum AIPlannerError: LocalizedError {
    case missingAPIKey
    case network(String)
    case badResponse(String)
    case parse(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "No API key set. Add one in Settings."
        case .network(let m): return "Network error: \(m)"
        case .badResponse(let m): return "AI service error: \(m)"
        case .parse(let m): return "Couldn't read the AI's plan: \(m)"
        }
    }
}

/// Context handed to the planner so it can build (or revise) a realistic schedule.
struct PlanningContext {
    /// Free-text intentions for the day from the user.
    var intentions: String
    /// The folder → project → task hierarchy the plan must attribute blocks to.
    var hierarchy: [WorkFolder]
    /// Sessions already logged today (for replanning): what actually happened.
    var loggedToday: [Session]
    /// The existing plan being revised (nil when generating fresh).
    var existingPlan: DayPlan?
    /// The day to plan. May be today or any future date.
    var targetDate: Date
    /// "Now" — used only when targetDate is today, to plan from the current time forward.
    var now: Date
}

/// Provider-agnostic planner. Swap in other providers by conforming a new type.
protocol AIPlanner {
    func makePlan(_ context: PlanningContext) async throws -> DayPlan
}

// MARK: - Provider registry

/// Which AI backend the planner uses. Add a case + a factory branch to support more.
enum AIProvider: String, CaseIterable, Identifiable {
    case claude
    case deepseek

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claude: return "Claude (Anthropic)"
        case .deepseek: return "DeepSeek"
        }
    }

    /// Per-provider Keychain account, so each provider keeps its own key.
    var keychainAccount: String {
        "apiKey-\(rawValue)"
    }

    /// Where the user gets a key (shown in Settings).
    var keyPageURL: String {
        switch self {
        case .claude: return "https://console.anthropic.com/settings/keys"
        case .deepseek: return "https://platform.deepseek.com/api_keys"
        }
    }

    /// The currently-selected provider (persisted in UserDefaults by SettingsView).
    static var selected: AIProvider {
        AIProvider(rawValue: UserDefaults.standard.string(forKey: "aiProvider") ?? "claude") ?? .claude
    }

    /// Build the concrete planner for this provider. For DeepSeek, honors the
    /// chat/reasoner model choice stored in settings.
    func makePlanner() -> AIPlanner {
        switch self {
        case .claude:
            return ClaudePlanner()
        case .deepseek:
            let model = UserDefaults.standard.string(forKey: "deepseekModel") ?? "deepseek-chat"
            return DeepSeekPlanner(model: model)
        }
    }
}

/// Claude (Anthropic) implementation using the Messages API over raw URLSession.
/// Swift has no official Anthropic SDK, so this is a direct HTTP call — the
/// documented exception to "use the SDK". Endpoint/headers/model per the Claude API.
struct ClaudePlanner: AIPlanner {
    private let model = "claude-opus-4-8"
    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private let anthropicVersion = "2023-06-01"

    func makePlan(_ context: PlanningContext) async throws -> DayPlan {
        guard let apiKey = Keychain.get(account: AIProvider.claude.keychainAccount), !apiKey.isEmpty else {
            throw AIPlannerError.missingAPIKey
        }

        let prompt = PlanPrompt.buildPrompt(context)

        // Standard Messages API request body.
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "system": PlanPrompt.systemPrompt,
            "messages": [
                ["role": "user", "content": prompt]
            ],
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(anthropicVersion, forHTTPHeaderField: "anthropic-version")
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw AIPlannerError.parse("Failed to encode request: \(error.localizedDescription)")
        }

        let (data, response) = try await PlanHTTP.send(request)
        try PlanHTTP.checkStatus(data: data, response: response)

        // Response shape: { content: [ { type: "text", text: "..." }, ... ], ... }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = root["content"] as? [[String: Any]] else {
            throw AIPlannerError.parse("Unexpected response shape")
        }
        let text = content
            .filter { ($0["type"] as? String) == "text" }
            .compactMap { $0["text"] as? String }
            .joined()

        return try PlanPrompt.parsePlan(from: text, targetDate: context.targetDate)
    }
}

/// DeepSeek implementation. DeepSeek exposes an OpenAI-compatible Chat Completions API
/// (Bearer auth, messages array, response_format json_object) — a different shape than
/// Anthropic's Messages API, so it's its own conformance. Get a key at
/// https://platform.deepseek.com/api_keys.
struct DeepSeekPlanner: AIPlanner {
    let model: String  // "deepseek-chat" or "deepseek-reasoner"
    private let endpoint = URL(string: "https://api.deepseek.com/chat/completions")!

    func makePlan(_ context: PlanningContext) async throws -> DayPlan {
        guard let apiKey = Keychain.get(account: AIProvider.deepseek.keychainAccount), !apiKey.isEmpty else {
            throw AIPlannerError.missingAPIKey
        }

        let prompt = PlanPrompt.buildPrompt(context)

        var body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": PlanPrompt.systemPrompt],
                ["role": "user", "content": prompt],
            ],
            "max_tokens": 4096,
            "stream": false,
        ]
        // deepseek-reasoner doesn't support response_format json_object; only request it
        // for deepseek-chat. The prompt also demands bare JSON, and parsePlan strips fences.
        if model == "deepseek-chat" {
            body["response_format"] = ["type": "json_object"]
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw AIPlannerError.parse("Failed to encode request: \(error.localizedDescription)")
        }

        let (data, response) = try await PlanHTTP.send(request)
        try PlanHTTP.checkStatus(data: data, response: response)

        // OpenAI-compatible shape: { choices: [ { message: { content: "..." } } ] }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let text = message["content"] as? String else {
            print("⚠️ DeepSeek: unexpected response shape. Body:\n\(String(data: data, encoding: .utf8) ?? "<non-utf8>")")
            throw AIPlannerError.parse("Unexpected response shape from DeepSeek")
        }

        return try PlanPrompt.parsePlan(from: text, targetDate: context.targetDate)
    }
}

// MARK: - Shared HTTP helpers

enum PlanHTTP {
    static func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await URLSession.shared.data(for: request)
        } catch {
            throw AIPlannerError.network(error.localizedDescription)
        }
    }

    static func checkStatus(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw AIPlannerError.badResponse("No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? "status \(http.statusCode)"
            throw AIPlannerError.badResponse("HTTP \(http.statusCode): \(detail)")
        }
    }
}

// MARK: - Shared prompt construction & response parsing (provider-agnostic)

enum PlanPrompt {
    static let systemPrompt = """
    You are a focus-planning assistant for a macOS app that tracks work in 15-minute blocks.
    You produce a realistic time-blocked schedule for the day the user asks about.

    RULES:
    - Each block's duration must be a multiple of 15 minutes (15, 30, 45, ...). A block's
      start time does NOT have to fall on a 15-minute boundary — a 9:00–9:15 call is fine.
    - EVERYTHING the user wants on the schedule becomes a block, including things that are
      NOT in their task hierarchy: calls, meetings, breaks, lunch, errands, appointments.
      Put the description in "taskName" (e.g. "Standup call", "Lunch") and leave
      "folderName"/"projectName" as "" for these ad-hoc blocks.
    - When a block IS focused work that matches the provided hierarchy, attribute it by
      setting folderName/projectName/taskName to names taken EXACTLY from the hierarchy.
    - Be realistic: leave small gaps, don't pack the whole day, and account for what the
      user already did or procrastinated on (when that context is given).
    - Respond with ONLY a JSON object, no prose, no markdown fences. Shape:
    {
      "blocks": [
        {
          "startTime": "HH:mm",          // 24-hour local time
          "durationMinutes": 30,
          "folderName": "...",           // "" for ad-hoc (non-task) blocks
          "projectName": "...",          // "" for ad-hoc blocks
          "taskName": "...",             // the task name, OR the ad-hoc item ("9am call")
          "goal": "one concrete sentence"
        }
      ]
    }
    """

    /// 24-hour formatter shared by the prompt — must match the HH:mm format the model
    /// is told to emit, so re-fed existing-plan times parse cleanly on the next round.
    private static let hhmmFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d, yyyy"
        return f
    }()

    static func buildPrompt(_ ctx: PlanningContext) -> String {
        var lines: [String] = []

        let cal = Calendar.current
        let planningToday = cal.isDate(ctx.targetDate, inSameDayAs: ctx.now)
        let dateStr = dateFormatter.string(from: ctx.targetDate)
        if planningToday {
            lines.append("Plan TODAY (\(dateStr)). The current time is \(hhmmFormatter.string(from: ctx.now)) — schedule only from now until the end of the day; do not put blocks before the current time.")
        } else {
            lines.append("Plan the FULL day of \(dateStr) (a future date). Schedule a normal working day from morning onward.")
        }

        lines.append("\nUser's intentions / requests for that day:\n\(ctx.intentions.isEmpty ? "(none given)" : ctx.intentions)")

        lines.append("\nAvailable folders → projects → tasks (use these names exactly):")
        for folder in ctx.hierarchy {
            lines.append("- Folder: \(folder.name)")
            for project in folder.projects {
                let taskNames = project.tasks.map { $0.name }.joined(separator: ", ")
                lines.append("  - Project: \(project.name) | tasks: \(taskNames.isEmpty ? "(none)" : taskNames)")
            }
        }

        if planningToday && !ctx.loggedToday.isEmpty {
            lines.append("\nAlready logged today (most recent first):")
            for s in ctx.loggedToday.prefix(20) {
                let cats = s.categories.values
                    .compactMap { $0.categoryName }
                    .joined(separator: ", ")
                lines.append("- \(s.formattedTime), \(s.duration)min: \(s.description) [\(cats)]")
            }
        }

        if let existing = ctx.existingPlan {
            lines.append("\nThe user is REVISING an existing plan. Carry over what still makes sense, drop or move what's stale, and account for blocks marked procrastinated:")
            for b in existing.blocks {
                lines.append("- \(hhmmFormatter.string(from: b.startTime)) \(b.durationMinutes)min [\(b.status.rawValue)] \(b.taskName): \(b.goal)")
            }
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Response parsing

    static func parsePlan(from text: String, targetDate: Date) throws -> DayPlan {
        // The model is told to return bare JSON, but strip a stray ```json fence just in case.
        let cleaned = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let data = cleaned.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) else {
            print("⚠️ parsePlan: not valid JSON. Raw text:\n\(cleaned)")
            throw AIPlannerError.parse("Response was not valid JSON")
        }

        // Be tolerant of how the model nests the blocks: a top-level array, the expected
        // {"blocks":[...]}, or any object whose single array value holds the blocks.
        let rawBlocks: [[String: Any]]
        if let arr = json as? [[String: Any]] {
            rawBlocks = arr
        } else if let obj = json as? [String: Any] {
            if let b = obj["blocks"] as? [[String: Any]] {
                rawBlocks = b
            } else if let b = obj.values.compactMap({ $0 as? [[String: Any]] }).first {
                rawBlocks = b
            } else {
                print("⚠️ parsePlan: no blocks array found. Raw text:\n\(cleaned)")
                throw AIPlannerError.parse("The plan had no schedule blocks")
            }
        } else {
            print("⚠️ parsePlan: unexpected JSON top level. Raw text:\n\(cleaned)")
            throw AIPlannerError.parse("Unexpected plan format")
        }

        let cal = Calendar.current
        // Anchor every block's wall-clock time to the day being planned.
        let dayStart = cal.startOfDay(for: targetDate)

        let blocks: [PlanBlock] = rawBlocks.compactMap { dict -> PlanBlock? in
            guard let rawTime = dict["startTime"] as? String else {
                print("⚠️ parsePlan: block missing startTime: \(dict)")
                return nil
            }
            // Expect strict 24-hour HH:mm (what the model is told to emit). Reject anything
            // with trailing junk (e.g. "9:00 AM") rather than silently misparsing it —
            // dropping " PM" would turn 21:00 into 09:00.
            let parts = rawTime.trimmingCharacters(in: .whitespaces).split(separator: ":")
            guard parts.count == 2,
                  let h = Int(parts[0]), (0...23).contains(h),
                  let m = Int(parts[1]), (0...59).contains(m) else {
                print("⚠️ parsePlan: dropping block with unparseable time \"\(rawTime)\"")
                return nil
            }
            let start = cal.date(bySettingHour: h, minute: m, second: 0, of: dayStart) ?? dayStart
            // durationMinutes may decode as Int, Double, or NSNumber via JSONSerialization.
            let duration: Int
            if let i = dict["durationMinutes"] as? Int { duration = i }
            else if let d = dict["durationMinutes"] as? Double { duration = Int(d) }
            else { duration = 15 }
            return PlanBlock(
                startTime: start,
                durationMinutes: max(15, duration),
                folderName: dict["folderName"] as? String ?? "",
                projectName: dict["projectName"] as? String ?? "",
                taskName: dict["taskName"] as? String ?? "",
                goal: dict["goal"] as? String ?? ""
            )
        }.sorted { $0.startTime < $1.startTime }

        guard !blocks.isEmpty else {
            print("⚠️ parsePlan: 0 usable blocks from \(rawBlocks.count) raw. Raw text:\n\(cleaned)")
            throw AIPlannerError.parse("The AI returned no usable blocks")
        }
        return DayPlan(date: dayStart, blocks: blocks)
    }
}
