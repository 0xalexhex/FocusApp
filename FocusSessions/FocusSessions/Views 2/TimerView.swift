import SwiftUI

struct TimerView: View {
    @ObservedObject var timerVM: TimerViewModel
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @State private var showingCategoryEditor = false

    var body: some View {
        VStack(spacing: 30) {
            // Minute bars visualization
            MinuteBarsView(minuteProgress: timerVM.minuteProgress)
                .frame(height: 100)

            // Timer display
            Text(timerVM.formattedTime)
                .font(.system(size: 72, weight: .ultraLight, design: .default))
                .foregroundColor(.white)
                .padding(.vertical, 20)

            // Control buttons
            HStack(spacing: 20) {
                if !timerVM.isRunning {
                    Button(action: { timerVM.startTimer() }) {
                        Label(timerVM.timeRemaining == 900 ? "Start Session" : "Resume",
systemImage: "play.fill")
                            .frame(minWidth: 150)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button(action: { timerVM.pauseTimer() }) {
                        Label("Pause", systemImage: "pause.fill")
                            .frame(minWidth: 150)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }

                Button(action: { timerVM.resetTimer() }) {
                    Label("Reset", systemImage: "arrow.clockwise")
                        .frame(minWidth: 100)
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            // Session complete view
            if timerVM.sessionComplete {
                SessionCompleteView(
                    timerVM: timerVM,
                    sessionManager: sessionManager,
                    showingCategoryEditor: $showingCategoryEditor
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.platformControlBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
        )
        .sheet(isPresented: $showingCategoryEditor) {
            CategoryEditorView(sessionManager: sessionManager, workFolderManager: workFolderManager)
        }
    }
}

struct BarView: View {
    let progress: Double

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(barColor)
            .frame(width: 20)
            .shadow(color: progress == 0 ? Color.blue.opacity(0.3) : Color.clear, radius: 4)
            .animation(.easeInOut, value: progress)
    }

    var barColor: Color {
        if progress == 0 {
            return Color.blue
        } else if progress < 1 {
            return Color.gray.opacity(0.7)
        } else {
            return Color.gray
        }
    }
}

struct MinuteBarsView: View {
    let minuteProgress: [Double]

    var body: some View {
        HStack(spacing: 6) {
            BarView(progress: minuteProgress[0])
            BarView(progress: minuteProgress[1])
            BarView(progress: minuteProgress[2])
            BarView(progress: minuteProgress[3])
            BarView(progress: minuteProgress[4])
            BarView(progress: minuteProgress[5])
            BarView(progress: minuteProgress[6])
            BarView(progress: minuteProgress[7])
            BarView(progress: minuteProgress[8])
            BarView(progress: minuteProgress[9])
            BarView(progress: minuteProgress[10])
            BarView(progress: minuteProgress[11])
            BarView(progress: minuteProgress[12])
            BarView(progress: minuteProgress[13])
            BarView(progress: minuteProgress[14])
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 15)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.gray.opacity(0.15))
        )
    }
}

struct SessionCompleteView: View {
    @ObservedObject var timerVM: TimerViewModel
    @ObservedObject var sessionManager: SessionManager
    @Binding var showingCategoryEditor: Bool
    @State private var showingAlert = false
    @State private var alertMessage = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Session Complete!")
                    .font(.title2)
                    .fontWeight(.semibold)

                Spacer()
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("What did you accomplish?")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                TextEditor(text: $timerVM.sessionNotes)
                    .font(.body)
                    .frame(minHeight: 100)
                    .padding(8)
                    .background(Color.platformTextBackground)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                    )
            }

            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text("Work Flow")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()

                    Button("Edit Categories") {
                        showingCategoryEditor = true
                    }
                    .buttonStyle(LinkButtonStyle())
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(sessionManager.categories) { category in
                        CategoryButton(
                            category: category,
                            count: timerVM.selectedCategories[category.id]?.count ?? 0,
                            onIncrement: {
                                timerVM.toggleCategory(category.id, color: category.color)
                            },
                            onDecrement: {
                                timerVM.decrementCategory(category.id)
                            }
                        )
                    }
                }

                if !timerVM.selectedCategories.isEmpty {
                    CategoryPreview(selectedCategories: timerVM.selectedCategories)
                        .frame(height: 28)
                }
            }

            Button(action: {
                if timerVM.saveSession(with: sessionManager) {
                    timerVM.resetTimer()
                } else {
                    if timerVM.sessionNotes.isEmpty {
                        alertMessage = "Please describe what you accomplished in this session!"
                    } else {
                        alertMessage = "Please select at least one category for this session!"
                    }
                    showingAlert = true
                }
            }) {
                Text("Save & Start New")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(30)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.platformControlBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
        )
        .alert(isPresented: $showingAlert) {
            Alert(
                title: Text("Missing Information"),
                message: Text(alertMessage),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

struct CategoryButton: View {
    let category: Category
    let count: Int
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    var body: some View {
        HStack {
            Circle()
                .fill(category.color)
                .frame(width: 16, height: 16)

            Text(category.name)
                .lineLimit(1)

            Spacer()

            HStack(spacing: 2) {
                // Minus button
                Button(action: onDecrement) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(count > 0 ? .red : Color.gray.opacity(0.3))
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(count == 0)
                
                // Count display
                Text("\(count)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(minWidth: 24)
                
                // Plus button
                Button(action: onIncrement) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.green)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(count > 0 ? category.color.opacity(0.1) : Color.platformTextBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(count > 0 ? category.color : Color.gray.opacity(0.2), lineWidth: 1)
                )
        )
    }
}

struct CategoryPreview: View {
    let selectedCategories: [String: TimerViewModel.CategorySelection]

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(Array(sortedCategories), id: \.key) { category in
                    Rectangle()
                        .fill(category.value.color)
                        .frame(width: geometry.size.width * percentage(for: category.key))
                }
            }
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }

    private var sortedCategories: [(key: String, value: TimerViewModel.CategorySelection)] {
        selectedCategories.sorted { $0.key < $1.key }
    }

    private var totalCount: Int {
        selectedCategories.values.reduce(0) { $0 + $1.count }
    }

    private func percentage(for category: String) -> Double {
        guard totalCount > 0 else { return 0 }
        return Double(selectedCategories[category]?.count ?? 0) / Double(totalCount)
    }
}

// Button Styles
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(12)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .shadow(radius: 0) // Explicitly remove any shadow
            .focusable(false) // Remove focus ring
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(Color.platformControlBackground)
            .foregroundColor(.primary)
            .cornerRadius(12)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .focusable(false) // Remove focus ring
    }
}

struct LinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption)
            .foregroundColor(.blue)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}
