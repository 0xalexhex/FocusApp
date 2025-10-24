import SwiftUI

/// Shows today's time-blocked plan and lets the user mark how each block went.
/// The Replan button opens a sheet where the user edits the plan themselves or
/// hands it to the AI to regenerate from what's happened so far.
struct DayPlanView: View {
    @ObservedObject var planManager: DayPlanManager
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager

    @State private var showingReplan = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(planTitle)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                DatePicker("", selection: $planManager.selectedDate,
                           displayedComponents: .date)
                    .labelsHidden()
                Button(action: { showingReplan = true }) {
                    Label(planManager.plan == nil ? "Make a plan" : "Replan", systemImage: "wand.and.stars")
                }
                .buttonStyle(.borderedProminent)
                .focusable(false)
            }

            if let plan = planManager.plan, !plan.blocks.isEmpty {
                ForEach(plan.blocks) { block in
                    PlanBlockRow(block: block) { newStatus in
                        planManager.updateBlockStatus(block.id, to: newStatus)
                    }
                }
            } else {
                Text("No plan yet. Tap “Make a plan” to schedule your day in 15-minute blocks — by hand or with AI.")
                    .font(.system(size: 14))
                    .foregroundColor(Color(white: 0.5))
                    .padding(.vertical, 8)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(white: 0.133), lineWidth: 1))
        )
        .sheet(isPresented: $showingReplan) {
            PlanChatView(
                planManager: planManager,
                sessionManager: sessionManager,
                workFolderManager: workFolderManager,
                isPresented: $showingReplan
            )
        }
    }

    private var planTitle: String {
        let cal = Calendar.current
        if cal.isDateInToday(planManager.selectedDate) { return "Today's Plan" }
        if cal.isDateInTomorrow(planManager.selectedDate) { return "Tomorrow's Plan" }
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d"
        return "Plan — \(f.string(from: planManager.selectedDate))"
    }
}

private struct PlanBlockRow: View {
    let block: PlanBlock
    var onStatusChange: (PlanBlockStatus) -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(block.formattedStart)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                Text("\(block.durationMinutes)m")
                    .font(.system(size: 11))
                    .foregroundColor(Color(white: 0.45))
            }
            .frame(width: 56, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(block.taskName.isEmpty ? block.projectName : block.taskName)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                if !block.goal.isEmpty {
                    Text(block.goal)
                        .font(.system(size: 12))
                        .foregroundColor(Color(white: 0.55))
                        .lineLimit(2)
                }
                // Attribution line only for task-backed blocks; ad-hoc blocks
                // (call/meeting/break) have empty folder/project and show nothing here.
                if !block.folderName.isEmpty || !block.projectName.isEmpty {
                    Text([block.folderName, block.projectName].filter { !$0.isEmpty }.joined(separator: " › "))
                        .font(.system(size: 10))
                        .foregroundColor(Color(white: 0.35))
                }
            }

            Spacer()

            Menu {
                Button("Planned") { onStatusChange(.planned) }
                Button("Done") { onStatusChange(.done) }
                Button("Skipped") { onStatusChange(.skipped) }
                Button("Procrastinated") { onStatusChange(.procrastinated) }
            } label: {
                Text(statusLabel)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(statusColor.opacity(0.15))
                    .cornerRadius(6)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(white: 0.09)))
        .opacity(block.status == .planned ? 1.0 : 0.7)
    }

    private var statusLabel: String {
        switch block.status {
        case .planned: return "Planned"
        case .done: return "Done"
        case .skipped: return "Skipped"
        case .procrastinated: return "Procrastinated"
        }
    }

    private var statusColor: Color {
        switch block.status {
        case .planned: return Color(white: 0.6)
        case .done: return .green
        case .skipped: return .orange
        case .procrastinated: return .red
        }
    }
}
