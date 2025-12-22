import SwiftUI

/// Conversational planning: the user describes their commitments and tasks, the AI replies
/// (streaming) explaining how it scheduled things and embeds a plan; the user refines by
/// chatting. The latest plan in the conversation is what "Save plan" commits.
struct PlanChatView: View {
    @ObservedObject var planManager: DayPlanManager
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @Binding var isPresented: Bool

    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var isStreaming = false
    @State private var errorText: String?
    @State private var targetDate = Date()
    /// The plan extracted from the most recent assistant message (saveable).
    @State private var latestPlan: DayPlan?
    @FocusState private var inputFocused: Bool

    private var dateRange: ClosedRange<Date> {
        let today = Calendar.current.startOfDay(for: Date())
        let tenYears = Calendar.current.date(byAdding: .year, value: 10, to: today) ?? today
        return today...tenYears
    }

    private var chatPlanner: AIChatPlanner { AIProvider.selected.makeChatPlanner() }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().background(Color(white: 0.18))
            transcript
            if let errorText {
                Text(errorText)
                    .font(.system(size: 11))
                    .foregroundColor(.red)
                    .padding(.horizontal, 16)
            }
            inputBar
        }
        .frame(width: 600, height: 680)
        .background(Color(red: 0.067, green: 0.067, blue: 0.067))
        .preferredColorScheme(.dark)
        .onAppear {
            targetDate = planManager.selectedDate
            loadConversation(for: targetDate)
            inputFocused = true
        }
        .onChange(of: targetDate) { newDate in
            // Switching the planned day loads that day's saved conversation + plan.
            loadConversation(for: newDate)
        }
    }

    /// Load the saved chat for a day (or start a fresh greeting), and re-extract its plan.
    private func loadConversation(for date: Date) {
        let saved = ChatStore.load(for: date)
        messages = saved.isEmpty ? [ChatMessage(role: .assistant, text: greeting)] : saved
        // Recover the latest plan from the last assistant message that has a plan block.
        latestPlan = nil
        for m in messages.reversed() where m.role == .assistant {
            if let extracted = ChatPrompt.extractPlan(from: m.text, fallbackDate: date) {
                latestPlan = extracted.plan
                break
            }
        }
    }

    private var greeting: String {
        "Tell me your fixed commitments (calls, meetings) and what you want to get done, and I'll build a plan for the day and explain it. For example: \"I have calls at 9 and 3, and I need to read the book, do emails, and a deep-work session.\""
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Plan with AI")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                Text("via \(AIProvider.selected.displayName)")
                    .font(.system(size: 11))
                    .foregroundColor(Color(white: 0.45))
            }
            Spacer()
            DatePicker("", selection: $targetDate, in: dateRange, displayedComponents: .date)
                .labelsHidden()
            Button("Cancel") { isPresented = false }
                .focusable(false)
        }
        .padding(16)
    }

    // MARK: - Transcript

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                    // Live plan preview under the latest assistant content.
                    if let plan = latestPlan, !plan.blocks.isEmpty {
                        PlanPreview(plan: plan)
                            .id("planPreview")
                    }
                }
                .padding(16)
            }
            .onChange(of: messages.last?.text) { _ in
                withAnimation {
                    if latestPlan != nil {
                        proxy.scrollTo("planPreview", anchor: .bottom)
                    } else if let lastID = messages.last?.id {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    // MARK: - Input

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // Enter submits; Shift+Enter inserts a newline (TextField + onSubmit gives Enter-to-send).
            TextField("Message…", text: $input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...5)
                .focused($inputFocused)
                .onSubmit(send)
                .padding(10)
                .background(Color(white: 0.1))
                .cornerRadius(8)
                .disabled(isStreaming)

            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 24))
            }
            .buttonStyle(.plain)
            .focusable(false)
            .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isStreaming)

            Button("Save plan") { savePlan() }
                .buttonStyle(.borderedProminent)
                .focusable(false)
                .disabled(latestPlan == nil || (latestPlan?.blocks.isEmpty ?? true))
        }
        .padding(12)
    }

    // MARK: - Actions

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        errorText = nil
        input = ""
        messages.append(ChatMessage(role: .user, text: text))

        guard Keychain.hasAPIKey(account: AIProvider.selected.keychainAccount) else {
            errorText = "Add a \(AIProvider.selected.displayName) API key in Settings first."
            return
        }

        // Placeholder assistant message we stream into.
        let assistant = ChatMessage(role: .assistant, text: "")
        messages.append(assistant)
        let assistantID = assistant.id
        isStreaming = true

        let context = PlanningContext(
            intentions: "",
            hierarchy: workFolderManager.workFolders,
            loggedToday: sessionManager.sessionsForTimeRange(.today),
            existingPlan: latestPlan,
            targetDate: targetDate,
            now: Date()
        )
        // History sent to the model: everything except the empty placeholder.
        let history = messages.filter { !($0.id == assistantID && $0.text.isEmpty) }

        Task {
            do {
                var full = ""
                for try await chunk in chatPlanner.streamReply(history: history, context: context) {
                    full += chunk
                    await MainActor.run {
                        updateAssistant(assistantID, raw: full)
                    }
                }
                await MainActor.run {
                    isStreaming = false
                    // Persist the conversation under the day it planned.
                    ChatStore.save(messages, for: targetDate)
                }
            } catch {
                await MainActor.run {
                    errorText = (error as? AIPlannerError)?.errorDescription ?? error.localizedDescription
                    // Drop the empty/failed assistant bubble.
                    messages.removeAll { $0.id == assistantID && $0.text.isEmpty }
                    isStreaming = false
                }
            }
        }
    }

    /// Update the streaming assistant bubble. We store the RAW text (including the ```plan
    /// block) so the plan can be recovered when reloading a saved chat; the bubble strips
    /// the plan block at render time. Once a COMPLETE plan block arrives, capture it and
    /// follow the day the AI planned (e.g. user said "tomorrow").
    private func updateAssistant(_ id: UUID, raw: String) {
        guard let idx = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[idx].text = raw
        if let extracted = ChatPrompt.extractPlan(from: raw, fallbackDate: targetDate) {
            latestPlan = extracted.plan
            if !Calendar.current.isDate(extracted.targetDate, inSameDayAs: targetDate) {
                targetDate = extracted.targetDate
            }
        }
    }

    private func savePlan() {
        guard let plan = latestPlan else { return }
        planManager.setPlan(DayPlan(date: targetDate, blocks: plan.blocks.sorted { $0.startTime < $1.startTime }))
        planManager.selectedDate = Calendar.current.startOfDay(for: targetDate)
        isPresented = false
    }
}

// MARK: - Subviews

private struct MessageBubble: View {
    let message: ChatMessage
    // Assistant messages store raw text (with the ```plan block); strip it for display.
    private var display: String {
        message.role == .assistant ? ChatPrompt.displayText(message.text) : message.text
    }
    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }
            Text(display.isEmpty ? "…" : display)
                .font(.system(size: 14))
                .foregroundColor(message.role == .user ? .white : Color(white: 0.9))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(message.role == .user ? Color.accentColor.opacity(0.85) : Color(white: 0.12))
                .cornerRadius(12)
                .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
            if message.role == .assistant { Spacer(minLength: 40) }
        }
    }
}

private struct PlanPreview: View {
    let plan: DayPlan
    private static let timeFmt: DateFormatter = {
        let f = DateFormatter(); f.timeStyle = .short; return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PROPOSED SCHEDULE")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Color(white: 0.4))
            ForEach(plan.blocks) { block in
                HStack(alignment: .top, spacing: 8) {
                    Text(Self.timeFmt.string(from: block.startTime))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 70, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(block.taskName.isEmpty ? block.projectName : block.taskName)
                            .font(.system(size: 13))
                            .foregroundColor(.white)
                        if !block.goal.isEmpty {
                            Text(block.goal)
                                .font(.system(size: 11))
                                .foregroundColor(Color(white: 0.5))
                        }
                    }
                    Spacer()
                    Text("\(block.durationMinutes)m")
                        .font(.system(size: 11))
                        .foregroundColor(Color(white: 0.4))
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.08)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(white: 0.16), lineWidth: 1))
    }
}
