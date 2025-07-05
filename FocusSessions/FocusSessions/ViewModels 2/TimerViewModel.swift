import SwiftUI
import Combine
#if os(macOS)
import AppKit
#endif

class TimerViewModel: ObservableObject {
    
    init() {
        loadLastSelectedCategories()
    }
    @Published var timeRemaining: Int = 900 // 15 minutes in seconds
    @Published var isRunning = false
    @Published var sessionComplete = false
    @Published var sessionNotes = ""
    @Published var selectedCategories: [String: CategorySelection] = [:]
    @Published var lastSelectedCategory: String? = nil
    @Published var defaultSessionNotes = ""
    
    private var timer: Timer?
    private var startTime: Date?

    /// Optional DND coordinator. When set, focusing begins on start and ends on
    /// complete/reset, and the completion sound is suppressed while in-app DND is on.
    weak var dndManager: DNDManager?

    struct CategorySelection {
        let color: Color
        var count: Int
    }
    
    var minutesRemaining: Int {
        timeRemaining / 60
    }
    
    var secondsRemaining: Int {
        timeRemaining % 60
    }
    
    var formattedTime: String {
        String(format: "%02d:%02d", minutesRemaining, secondsRemaining)
    }
    
    var progress: Double {
        Double(900 - timeRemaining) / 900.0
    }
    
    var minuteProgress: [Double] {
        let totalSeconds = 900.0
        let secondsElapsed = totalSeconds - Double(timeRemaining)
        let minutesElapsed = Int(secondsElapsed / 60)
        let secondsInCurrentMinute = secondsElapsed.truncatingRemainder(dividingBy: 60)
        
        return (0..<15).map { minute in
            if minute < minutesElapsed {
                return 1.0 // Fully elapsed
            } else if minute == minutesElapsed && secondsInCurrentMinute > 0 {
                return secondsInCurrentMinute / 60.0 // Partially elapsed
            } else {
                return 0.0 // Not yet reached
            }
        }
    }
    
    func startTimer() {
        isRunning = true
        startTime = Date()
        dndManager?.beginFocus()

        // [weak self] so a deallocated view model doesn't keep firing via the timer's
        // retained closure (the timer → closure → self cycle otherwise self-heals only
        // on invalidate()).
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.timeRemaining -= 1

            if self.timeRemaining <= 0 {
                self.completeSession()
            }
        }
    }

    func pauseTimer() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        dndManager?.endFocus()
    }

    func resetTimer() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        timeRemaining = 900
        sessionComplete = false
        sessionNotes = ""
        dndManager?.endFocus()
        // Don't reset selectedCategories here - they need to be available for session complete view
    }

    private func completeSession() {
        // End focus before the completion overlay; pauseTimer() also calls endFocus().
        pauseTimer()
        sessionComplete = true
        playNotificationSound()
        // Load default notes if available
        if !defaultSessionNotes.isEmpty {
            sessionNotes = defaultSessionNotes
        }
    }
    
    func testCompleteSession() {
        timeRemaining = 1
    }
    
    func toggleCategory(_ categoryId: String, color: Color) {
        if var selection = selectedCategories[categoryId] {
            selection.count += 1
            selectedCategories[categoryId] = selection
        } else {
            selectedCategories[categoryId] = CategorySelection(color: color, count: 1)
        }
    }
    
    func decrementCategory(_ categoryId: String) {
        guard var selection = selectedCategories[categoryId], selection.count > 0 else { return }
        
        selection.count -= 1
        if selection.count == 0 {
            selectedCategories.removeValue(forKey: categoryId)
        } else {
            selectedCategories[categoryId] = selection
        }
    }
    
    func saveSession(with sessionManager: SessionManager) -> Bool {
        guard !sessionNotes.isEmpty else { return false }
        guard !selectedCategories.isEmpty else { return false }
        
        let totalCount = selectedCategories.values.reduce(0) { $0 + $1.count }
        var categories: [String: CategoryData] = [:]
        
        for (key, value) in selectedCategories {
            categories[key] = CategoryData(color: value.color.toHex(), count: value.count)
        }
        
        let session = Session(
            date: Date(),
            timestamp: Date(),
            description: sessionNotes,
            categories: categories,
            totalCount: totalCount
        )
        
        sessionManager.addSession(session)
        resetTimer()
        return true
    }
    
    private func playNotificationSound() {
        // Respect in-app DND: stay silent while focusing. (Completion ends focus before
        // this is called, so the end-of-block chime still plays normally — this guards
        // any other in-session sound path.)
        if dndManager?.shouldSuppressAppSounds == true { return }
        Platform.playChime()
    }
    
    private func loadLastSelectedCategories() {
        // The "lastSelectedCategories" key is written by the completion flow as
        // [categoryKey: count] (see SimpleSessionCompleteView/InteractiveTimelineView).
        // Decode that same shape here; colors are resolved from the category/task
        // lists when the buttons render, so only counts need to persist.
        if let data = UserDefaults.standard.data(forKey: "lastSelectedCategories"),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            selectedCategories = decoded.mapValues { CategorySelection(color: .blue, count: $0) }
        }

        lastSelectedCategory = UserDefaults.standard.string(forKey: "lastSelectedCategoryName")
        defaultSessionNotes = UserDefaults.standard.string(forKey: "defaultSessionNotes") ?? ""
    }

    func saveDefaultSessionNotes() {
        UserDefaults.standard.set(sessionNotes, forKey: "defaultSessionNotes")
        defaultSessionNotes = sessionNotes
    }
    
    func loadDefaultSessionNotes() {
        sessionNotes = defaultSessionNotes
    }
}