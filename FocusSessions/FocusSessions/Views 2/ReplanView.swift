import SwiftUI

/// The replan sheet: the user either hands the plan to the AI (with today's logged
/// sessions + procrastination as context) or edits the blocks by hand.
struct ReplanView: View {
    @ObservedObject var planManager: DayPlanManager
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @Binding var isPresented: Bool

    @State private var intentions = ""
    @State private var draftBlocks: [PlanBlock] = []
    @State private var isGenerating = false
    @State private var errorText: String?
    /// The day being planned. Defaults to the manager's selected day; can be any future date.
    @State private var targetDate = Date()

    private var dateRange: ClosedRange<Date> {
        let today = Calendar.current.startOfDay(for: Date())
        let tenYears = Calendar.current.date(byAdding: .year, value: 10, to: today) ?? today
        return today...tenYears
    }

    // Resolved from the selected provider at call time (so switching providers in
    // Settings takes effect without rebuilding this view).
    private var planner: AIPlanner { AIProvider.selected.makePlanner() }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Which day to plan
                    HStack {
                        Text("Day to plan")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(white: 0.5))
                        DatePicker("", selection: $targetDate, in: dateRange, displayedComponents: .date)
                            .labelsHidden()
                    }

                    // AI section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ask AI to plan")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(white: 0.5))
                        TextEditor(text: $intentions)
                            .frame(height: 70)
                            .font(.system(size: 14))
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(Color(white: 0.09))
                            .cornerRadius(8)
                            .overlay(alignment: .topLeading) {
                                if intentions.isEmpty {
                                    Text("What do you want to get done? Include calls, meetings, breaks — anything, not just tasks.")
                                        .foregroundColor(Color(white: 0.35))
                                        .font(.system(size: 14))
                                        .padding(14)
                                        .allowsHitTesting(false)
                                }
                            }

                        Button(action: generateWithAI) {
                            HStack {
                                if isGenerating { ProgressView().controlSize(.small) }
                                Text(isGenerating ? "Thinking…" : "Generate plan with AI")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isGenerating)
                        .focusable(false)

                        if !Keychain.hasAPIKey(account: AIProvider.selected.keychainAccount) {
                            Text("Add a \(AIProvider.selected.displayName) API key in Settings to use AI planning.")
                                .font(.system(size: 11))
                                .foregroundColor(.orange)
                        }
                        if let errorText {
                            Text(errorText)
                                .font(.system(size: 11))
                                .foregroundColor(.red)
                        }
                    }

                    Divider().background(Color(white: 0.2))

                    // Manual editing section
                    HStack {
                        Text("Or edit by hand")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color(white: 0.5))
                        Spacer()
                        Button("Add block") { addBlock() }
                            .focusable(false)
                    }

                    ForEach($draftBlocks) { $block in
                        EditableBlockRow(block: $block) {
                            draftBlocks.removeAll { $0.id == block.id }
                        }
                    }
                }
                .padding(20)
            }

            footer
        }
        .frame(width: 560, height: 620)
        .background(Color(red: 0.067, green: 0.067, blue: 0.067))
        .preferredColorScheme(.dark)
        .onAppear {
            // Open on the day the user is viewing, seeded with that day's existing blocks.
            targetDate = planManager.selectedDate
            draftBlocks = planManager.plan?.blocks ?? []
        }
        .onChange(of: targetDate) { newDate in
            // Switching the planned day swaps in that day's existing blocks for editing.
            let key = Calendar.current.startOfDay(for: newDate)
            draftBlocks = planManager.plans[key]?.blocks ?? []
        }
    }

    private var header: some View {
        HStack {
            Text("Replan your day")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
            Spacer()
            Button("Cancel") { isPresented = false }
                .focusable(false)
        }
        .padding(20)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Save plan") {
                planManager.setPlan(DayPlan(date: targetDate, blocks: draftBlocks.sorted { $0.startTime < $1.startTime }))
                planManager.selectedDate = Calendar.current.startOfDay(for: targetDate)
                isPresented = false
            }
            .buttonStyle(.borderedProminent)
            .disabled(draftBlocks.isEmpty)
            .focusable(false)
        }
        .padding(20)
    }

    private func addBlock() {
        let cal = Calendar.current
        // Default a new block to 9:00 on the target day, or right after the last block.
        let start: Date
        if let last = draftBlocks.last {
            start = cal.date(byAdding: .minute, value: last.durationMinutes, to: last.startTime) ?? last.startTime
        } else {
            start = cal.date(bySettingHour: 9, minute: 0, second: 0, of: targetDate) ?? targetDate
        }
        draftBlocks.append(PlanBlock(startTime: start))
    }

    private func generateWithAI() {
        errorText = nil
        isGenerating = true
        // Revise the user's IN-PROGRESS edits, not the last-saved plan — otherwise
        // manual edits made in this sheet are invisible to the AI.
        let basis = draftBlocks.isEmpty ? nil : DayPlan(date: targetDate, blocks: draftBlocks)
        let context = PlanningContext(
            intentions: intentions,
            hierarchy: workFolderManager.workFolders,
            loggedToday: sessionManager.sessionsForTimeRange(.today),
            existingPlan: basis,
            targetDate: targetDate,
            now: Date()
        )
        Task {
            do {
                let plan = try await planner.makePlan(context)
                await MainActor.run {
                    draftBlocks = plan.blocks
                    isGenerating = false
                }
            } catch {
                await MainActor.run {
                    errorText = (error as? AIPlannerError)?.errorDescription ?? error.localizedDescription
                    isGenerating = false
                }
            }
        }
    }
}

/// One editable row in the manual planner.
private struct EditableBlockRow: View {
    @Binding var block: PlanBlock
    var onDelete: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                DatePicker("", selection: $block.startTime, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .frame(width: 90)

                Stepper("\(block.durationMinutes)m", value: $block.durationMinutes, in: 15...240, step: 15)
                    .frame(width: 110)

                Spacer()

                Button(action: onDelete) {
                    Image(systemName: "trash").foregroundColor(.red)
                }
                .buttonStyle(.plain)
                .focusable(false)
            }
            TextField("Task", text: $block.taskName)
                .textFieldStyle(.roundedBorder)
            TextField("Goal", text: $block.goal)
                .textFieldStyle(.roundedBorder)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(white: 0.09)))
    }
}
