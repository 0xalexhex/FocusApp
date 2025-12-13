import Foundation

/// A single chat turn.
struct ChatMessage: Identifiable, Equatable, Codable {
    enum Role: String, Codable { case user, assistant }
    var id = UUID()
    var role: Role
    var text: String
}

/// Persists AI planning conversations, keyed by the day they planned, so the user can
/// reopen a past day's chat. Stored in UserDefaults as JSON (same convention as the app).
enum ChatStore {
    private static let key = "planChats"

    private static func all() -> [String: [ChatMessage]] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: [ChatMessage]].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: Calendar.current.startOfDay(for: date))
    }

    static func load(for date: Date) -> [ChatMessage] {
        all()[dayKey(date)] ?? []
    }

    static func save(_ messages: [ChatMessage], for date: Date) {
        var map = all()
        // Don't persist a conversation that's just the canned greeting.
        if messages.count <= 1 {
            map[dayKey(date)] = nil
        } else {
            map[dayKey(date)] = messages
        }
        if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// Provider-agnostic streaming chat planner. Streams the assistant's reply token-by-token.
/// The assistant talks normally AND embeds the current schedule as a fenced ```plan JSON
/// block; the UI extracts that for the saveable DayPlan.
protocol AIChatPlanner {
    /// Stream the assistant's reply to `history` (which already ends with the user turn).
    /// Yields incremental text chunks.
    func streamReply(history: [ChatMessage], context: PlanningContext) -> AsyncThrowingStream<String, Error>
}

// MARK: - Chat prompt & plan extraction

enum ChatPrompt {
    static func systemPrompt(_ ctx: PlanningContext) -> String {
        let cal = Calendar.current
        let planningToday = cal.isDate(ctx.targetDate, inSameDayAs: ctx.now)
        let df = DateFormatter(); df.dateFormat = "EEEE, MMMM d, yyyy"
        let timeFmt = DateFormatter(); timeFmt.dateFormat = "HH:mm"
        let dateStr = df.string(from: ctx.targetDate)

        var hierarchy = "Available folders → projects → tasks the user works on:\n"
        if ctx.hierarchy.isEmpty {
            hierarchy += "(none configured)\n"
        } else {
            for folder in ctx.hierarchy {
                hierarchy += "- \(folder.name)\n"
                for project in folder.projects {
                    let tasks = project.tasks.map { $0.name }.joined(separator: ", ")
                    hierarchy += "  - \(project.name): \(tasks.isEmpty ? "(no tasks)" : tasks)\n"
                }
            }
        }

        let todayStr = df.string(from: ctx.now)
        let dayFraming = planningToday
            ? "The selected day is TODAY (\(dateStr)). It is currently \(timeFmt.string(from: ctx.now))."
            : "The selected day is \(dateStr)."

        return """
        You are a friendly, concise day-planning assistant for an app that tracks work in 15-minute blocks. Today's date is \(todayStr). \(dayFraming)

        How to work with the user:
        - The user will tell you their FIXED commitments (calls, meetings at specific times) and the things they want to get done (read a book, emails, deep work, etc.).
        - Build a realistic time-blocked schedule that honors the fixed commitments exactly, and fits the other work around them. Leave small gaps; don't pack every minute.
        - In your reply, BRIEFLY explain how you scheduled things and why (e.g. "I put deep work in the morning before your 9am call"). Keep prose short and skimmable.
        - Then ask if they want to change anything. When they reply with changes, update the schedule.
        - A block can be focused work (attribute it to a folder/project/task from the list below) OR an ad-hoc item like a call/meeting/break/lunch (leave folder/project empty).
        - Durations are multiples of 15 minutes; a fixed commitment can start at any time (e.g. a 9:00–9:15 call).
        - WHICH DAY: if the user names a day ("tomorrow", "Friday", "the 28th"), plan THAT day and set "date" in the plan JSON accordingly (compute it from today's date \(todayStr)). If they don't name a day, use the selected day above. When planning today, don't schedule blocks before the current time.

        \(hierarchy)

        CRITICAL output format: after your prose, ALWAYS include the full current schedule as a fenced code block tagged `plan` containing ONLY JSON of this shape (24-hour times, date as YYYY-MM-DD):
        ```plan
        {"date":"YYYY-MM-DD","blocks":[{"startTime":"HH:mm","durationMinutes":30,"folderName":"","projectName":"","taskName":"...","goal":"..."}]}
        ```
        Always include the COMPLETE schedule (all blocks) in the plan block every time, not just changes. Put the plan block last in your reply.
        """
    }

    /// Result of extracting a plan: the schedule plus the date the model planned for
    /// (which may differ from the picker if the user said "tomorrow" etc.).
    struct Extracted {
        let plan: DayPlan
        let targetDate: Date
    }

    /// Extract the last COMPLETE ```plan ... ``` block. Returns nil while the fence is
    /// still streaming (open) — critical: parsing a truncated fragment always fails, so we
    /// only parse once the closing ``` has arrived. `fallbackDate` is used when the model
    /// didn't include a date in the block.
    static func extractPlan(from assistantText: String, fallbackDate: Date) -> Extracted? {
        guard let json = lastClosedPlanJSON(in: assistantText) else { return nil }

        // The model may include a "date" (YYYY-MM-DD); honor it so "tomorrow" lands right.
        var planDate = fallbackDate
        if let data = json.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let dateStr = obj["date"] as? String,
           let parsed = isoDateFormatter.date(from: dateStr) {
            planDate = parsed
        }
        guard let plan = try? PlanPrompt.parsePlan(from: json, targetDate: planDate) else { return nil }
        return Extracted(plan: plan, targetDate: planDate)
    }

    private static let isoDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// Pull the JSON inside the last ```plan fence ONLY if that fence is closed.
    /// Returns nil for an open (still-streaming) fence so we don't parse fragments.
    static func lastClosedPlanJSON(in text: String) -> String? {
        guard let openRange = text.range(of: "```plan", options: .backwards) else { return nil }
        let afterOpen = text[openRange.upperBound...]
        guard let closeRange = afterOpen.range(of: "```") else { return nil } // still streaming
        return String(afterOpen[..<closeRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The user-visible prose with the ```plan block stripped out (so the chat bubble
    /// shows the explanation, not raw JSON).
    static func displayText(_ assistantText: String) -> String {
        guard let openRange = assistantText.range(of: "```plan", options: .backwards) else {
            return assistantText.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return String(assistantText[..<openRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - SSE line reader shared by both providers

enum SSE {
    /// Open a streaming request and yield assistant text deltas. `extractDelta` pulls the
    /// incremental text out of one parsed SSE `data:` JSON object (provider-specific).
    static func stream(_ request: URLRequest,
                       extractDelta: @escaping ([String: Any]) -> String?) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                        // Drain the error body for a useful message.
                        var body = ""
                        for try await line in bytes.lines { body += line }
                        continuation.finish(throwing: AIPlannerError.badResponse("HTTP \(http.statusCode): \(body)"))
                        return
                    }
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        guard let data = payload.data(using: .utf8),
                              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                        if let delta = extractDelta(obj), !delta.isEmpty {
                            continuation.yield(delta)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AIPlannerError.network(error.localizedDescription))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

// MARK: - Claude streaming chat

struct ClaudeChatPlanner: AIChatPlanner {
    private let model = "claude-opus-4-8"
    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    func streamReply(history: [ChatMessage], context: PlanningContext) -> AsyncThrowingStream<String, Error> {
        guard let apiKey = Keychain.get(account: AIProvider.claude.keychainAccount), !apiKey.isEmpty else {
            return AsyncThrowingStream { $0.finish(throwing: AIPlannerError.missingAPIKey) }
        }
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "stream": true,
            "system": ChatPrompt.systemPrompt(context),
            "messages": history.map { ["role": $0.role.rawValue, "content": $0.text] },
        ]
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        // Anthropic SSE: events with {type:"content_block_delta", delta:{type:"text_delta", text:"..."}}
        return SSE.stream(request) { obj in
            guard (obj["type"] as? String) == "content_block_delta",
                  let delta = obj["delta"] as? [String: Any],
                  (delta["type"] as? String) == "text_delta" else { return nil }
            return delta["text"] as? String
        }
    }
}

// MARK: - DeepSeek streaming chat

struct DeepSeekChatPlanner: AIChatPlanner {
    let model: String
    private let endpoint = URL(string: "https://api.deepseek.com/chat/completions")!

    func streamReply(history: [ChatMessage], context: PlanningContext) -> AsyncThrowingStream<String, Error> {
        guard let apiKey = Keychain.get(account: AIProvider.deepseek.keychainAccount), !apiKey.isEmpty else {
            return AsyncThrowingStream { $0.finish(throwing: AIPlannerError.missingAPIKey) }
        }
        var messages: [[String: Any]] = [["role": "system", "content": ChatPrompt.systemPrompt(context)]]
        messages += history.map { ["role": $0.role.rawValue, "content": $0.text] }
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "stream": true,
            "messages": messages,
        ]
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        // OpenAI SSE: {choices:[{delta:{content:"..."}}]}
        return SSE.stream(request) { obj in
            guard let choices = obj["choices"] as? [[String: Any]],
                  let delta = choices.first?["delta"] as? [String: Any] else { return nil }
            return delta["content"] as? String
        }
    }
}

// MARK: - Provider factory for chat

extension AIProvider {
    func makeChatPlanner() -> AIChatPlanner {
        switch self {
        case .claude:
            return ClaudeChatPlanner()
        case .deepseek:
            let model = UserDefaults.standard.string(forKey: "deepseekModel") ?? "deepseek-chat"
            return DeepSeekChatPlanner(model: model)
        }
    }
}
