import SwiftUI

/// iOS-native 15-minute timer screen + completion attribution sheet.
/// Reuses the shared TimerViewModel; the macOS timer UI (window resizing, wide layout)
/// isn't reused.
struct iOSTimerView: View {
    @ObservedObject var timerVM: TimerViewModel
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 36) {
                    Spacer()

                    // Big countdown
                    Text(timerVM.formattedTime)
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)

                    // 15 minute segments
                    HStack(spacing: 4) {
                        ForEach(0..<15, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.white.opacity(timerVM.minuteProgress[i] > 0 ? 0.2 + 0.8 * timerVM.minuteProgress[i] : 0.12))
                                .frame(height: 10)
                        }
                    }
                    .padding(.horizontal, 32)

                    // Controls
                    HStack(spacing: 16) {
                        if timerVM.isRunning {
                            controlButton("Pause", "pause.fill") { timerVM.pauseTimer() }
                        } else {
                            controlButton(timerVM.timeRemaining < 900 ? "Resume" : "Start", "play.fill") { timerVM.startTimer() }
                        }
                        if timerVM.timeRemaining < 900 {
                            controlButton("Reset", "arrow.counterclockwise") { timerVM.resetTimer() }
                        }
                    }

                    Spacer()
                    Text("Track your work in 15-minute blocks")
                        .font(.footnote)
                        .foregroundColor(Color(white: 0.45))
                        .padding(.bottom, 8)
                }
                .padding()
            }
            .navigationTitle("Focus")
            .navigationBarTitleDisplayMode(.inline)
            // Completion attribution as a sheet (phone-appropriate vs the Mac overlay).
            .sheet(isPresented: $timerVM.sessionComplete) {
                iOSSessionCompleteView(
                    timerVM: timerVM,
                    sessionManager: sessionManager,
                    workFolderManager: workFolderManager
                )
            }
        }
    }

    private func controlButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .semibold))
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(Color.white.opacity(0.12))
                .foregroundColor(.white)
                .clipShape(Capsule())
        }
    }
}

/// iOS attribution sheet shown when a block completes: pick folder → task, add a note, save.
/// Mirrors the macOS SimpleSessionCompleteView logic (folder/project/task → CategoryData
/// with stored categoryName) in a phone layout.
private struct iOSSessionCompleteView: View {
    @ObservedObject var timerVM: TimerViewModel
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager

    @State private var selectedFolder = ""
    @State private var selectedCategories: [String: Int] = [:]
    @State private var notes = ""
    @State private var alert = ""
    @State private var showingAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Which folder?") {
                    Picker("Folder", selection: $selectedFolder) {
                        Text("Select…").tag("")
                        ForEach(workFolderManager.workFolders) { f in
                            Text(f.name).tag(f.name)
                        }
                    }
                }

                if !selectedFolder.isEmpty {
                    Section("How did you spend the block?") {
                        ForEach(tasksForFolder(), id: \.id) { task in
                            taskRow(id: task.id, name: task.name, color: task.color)
                        }
                        taskRow(id: "procrastinating",
                                name: workFolderManager.procrastinatingName,
                                color: workFolderManager.procrastinatingColor)
                    }
                }

                Section("What did you accomplish?") {
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...5)
                }
            }
            .navigationTitle("Block complete")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard") { timerVM.resetTimer(); timerVM.selectedCategories = [:] }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
            .alert(alert, isPresented: $showingAlert) { Button("OK") {} }
        }
    }

    private func tasksForFolder() -> [WorkTask] {
        guard let folder = workFolderManager.workFolders.first(where: { $0.name == selectedFolder }) else { return [] }
        return folder.projects.flatMap { $0.tasks }
    }

    private func taskRow(id: String, name: String, color: Color) -> some View {
        let count = selectedCategories[id] ?? 0
        return HStack {
            Circle().fill(color).frame(width: 14, height: 14)
            Text(name)
            Spacer()
            if count > 0 {
                Button { decrement(id) } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless)
                Text("\(count)").monospacedDigit().frame(minWidth: 18)
            }
            Button { selectedCategories[id, default: 0] += 1 } label: { Image(systemName: "plus.circle.fill") }
                .buttonStyle(.borderless)
        }
    }

    private func decrement(_ id: String) {
        guard let c = selectedCategories[id] else { return }
        if c <= 1 { selectedCategories[id] = nil } else { selectedCategories[id] = c - 1 }
    }

    private func metadata(for key: String) -> (name: String, color: Color)? {
        if key == "procrastinating" {
            return (workFolderManager.procrastinatingName, workFolderManager.procrastinatingColor)
        }
        for folder in workFolderManager.workFolders {
            for project in folder.projects {
                if let t = project.tasks.first(where: { $0.id == key }) { return (t.name, t.color) }
            }
        }
        return nil
    }

    private func save() {
        guard !selectedFolder.isEmpty else { alert = "Pick a folder."; showingAlert = true; return }
        guard !selectedCategories.isEmpty else { alert = "Pick how you spent the block."; showingAlert = true; return }

        var categories: [String: CategoryData] = [:]
        for (key, count) in selectedCategories {
            guard let meta = metadata(for: key) else { continue }
            categories[key] = CategoryData(color: meta.color.toHex(), count: count, categoryName: meta.name)
        }
        let total = categories.values.reduce(0) { $0 + $1.count }
        let session = Session(
            date: Date(), timestamp: Date(),
            description: "[\(selectedFolder)] \(notes)",
            categories: categories, totalCount: total
        )
        sessionManager.addSession(session)
        UserDefaults.standard.set(selectedFolder, forKey: "lastSelectedFolder")
        timerVM.resetTimer()
        timerVM.selectedCategories = [:]
    }
}
