import SwiftUI

// This is the macOS app UI (window resizing, compact mode, wide layouts). iOS uses
// iOSRootView instead, so the whole file is macOS-only — it would otherwise pull in
// AppKit-only window APIs that don't exist on iOS.
#if os(macOS)
import AppKit

struct ContentView: View {
    @StateObject private var timerVM = TimerViewModel()
    @StateObject private var sessionManager = SessionManager()
    @StateObject private var workFolderManager = WorkFolderManager()
    @StateObject private var dayPlanManager = DayPlanManager()
    @StateObject private var dndManager = DNDManager()
    @State private var isCompactMode = false
    @State private var showingWorkFolderEditor = false
    @State private var showingManualSession = false
    @State private var showingSettings = false
    @State private var showingHistory = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            Group {
                if isCompactMode {
                    // Compact mode - only timer section
                    timerSection
                } else {
                    // Full mode - complete UI
                    ScrollView {
                        VStack(spacing: 20) {
                            // Header
                            VStack(spacing: 8) {
                                Text("Focus Sessions")
                                    .font(.system(size: 48, weight: .bold, design: .default))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [.white, Color(white: 0.6)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                
                                Text("Track your productivity in 15-minute blocks")
                                    .font(.system(size: 18))
                                    .foregroundColor(Color(white: 0.4))

                                HStack(spacing: 16) {
                                    Button(action: { showingHistory = true }) {
                                        Label("History", systemImage: "clock.arrow.circlepath")
                                            .font(.system(size: 12))
                                            .foregroundColor(Color(white: 0.55))
                                    }
                                    .buttonStyle(.plain)
                                    .focusable(false)

                                    Button(action: { showingSettings = true }) {
                                        Label("Settings", systemImage: "gearshape")
                                            .font(.system(size: 12))
                                            .foregroundColor(Color(white: 0.55))
                                    }
                                    .buttonStyle(.plain)
                                    .focusable(false)
                                }
                                .padding(.top, 4)
                            }
                            .padding(.bottom, 20)

                            // Timer Section
                            timerSection

                            // Day Plan Section
                            DayPlanView(
                                planManager: dayPlanManager,
                                sessionManager: sessionManager,
                                workFolderManager: workFolderManager
                            )

                            // Analytics Section
                            AnalyticsView(sessionManager: sessionManager, workFolderManager: workFolderManager, dayPlanManager: dayPlanManager)
                        }
                        .padding(40)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            
            // Session Complete Overlay
            if timerVM.sessionComplete {
                Color.black.opacity(0.8)
                    .ignoresSafeArea()
                    .onTapGesture { }
                    .onAppear {
                        if isCompactMode {
                            expandWindowForSessionComplete()
                        }
                    }
                
                ScrollView {
                    SimpleSessionCompleteView(
                        timerVM: timerVM, 
                        sessionManager: sessionManager,
                        workFolderManager: workFolderManager,
                        isCompactMode: isCompactMode,
                        onDismiss: restoreCompactWindow
                    )
                    .frame(maxWidth: 600)
                    .padding(.vertical, 30)
                    .padding(.horizontal, 25)
                }
                .scrollIndicators(.hidden)
                .frame(maxHeight: .infinity)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: timerVM.sessionComplete)
        .animation(.easeInOut(duration: 0.3), value: isCompactMode)
        .preferredColorScheme(.dark)
        .frame(
            minWidth: isCompactMode ? 600 : 680,
            idealWidth: isCompactMode ? 600 : 680,
            maxWidth: .infinity,
            minHeight: isCompactMode ? 260 : 600,
            idealHeight: isCompactMode ? 260 : 1131,
            maxHeight: .infinity
        )
        .sheet(isPresented: $showingWorkFolderEditor) {
            WorkFolderEditorView(workFolderManager: workFolderManager)
        }
        .sheet(isPresented: $showingManualSession) {
            ManualSessionView(
                sessionManager: sessionManager,
                workFolderManager: workFolderManager,
                isPresented: $showingManualSession
            )
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView(dndManager: dndManager) { showingSettings = false }
        }
        .sheet(isPresented: $showingHistory) {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Done") { showingHistory = false }
                        .focusable(false)
                        .padding(12)
                }
                SessionHistoryView(sessionManager: sessionManager)
            }
            .frame(width: 700, height: 640)
            .background(Color(red: 0.067, green: 0.067, blue: 0.067))
            .preferredColorScheme(.dark)
        }
        .onAppear {
            // Wire the timer's DND coordinator so focusing starts/stops with the block.
            timerVM.dndManager = dndManager
        }
    }

    // Timer section as a computed property
    private var timerSection: some View {
        VStack(spacing: 30) {
            // Show continuing text only in compact mode
            if isCompactMode,
               let lastFolder = UserDefaults.standard.string(forKey: "lastSelectedFolder"),
               !lastFolder.isEmpty {
                HStack(spacing: 4) {
                    Text("Continuing:")
                        .font(.system(size: 12))
                        .foregroundColor(Color(white: 0.5))
                    Text(lastFolder)
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.7))
                }
                .padding(.bottom, 10)
            }
            
            // Minute bars
            SimpleMinuteBarsView(timeRemaining: timerVM.timeRemaining, selectedCategories: timerVM.selectedCategories)
                .frame(height: 85)
                .padding(.horizontal, 50)
            
            // Control buttons
            HStack(spacing: 20) {
                // Start/Resume button when not running
                if !timerVM.isRunning {
                    Button(action: { 
                        timerVM.startTimer()
                    }) {
                        Text(timerVM.timeRemaining == 900 ? "Start Session" : "Resume")
                            .frame(minWidth: 150)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .focusable(false)
                    
                    // Reset button only shows when timer has been started
                    if timerVM.timeRemaining < 900 {
                        Button(action: { timerVM.resetTimer() }) {
                            Text("Reset")
                                .frame(minWidth: 100)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .focusable(false)
                    }
                    
                    // Add Previous Session button
                    Button(action: { showingManualSession = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 14))
                            Text("Add Previous")
                                .font(.system(size: 13))
                        }
                        .frame(minWidth: 100)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .focusable(false)
                } else {
                    // Pause button when running
                    Button(action: { timerVM.pauseTimer() }) {
                        Text("Pause")
                            .frame(minWidth: 150)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .focusable(false)
                }
            }
            
            // Compact mode toggle button
            Button(action: { 
                withAnimation(.easeInOut(duration: 0.3)) {
                    isCompactMode.toggle()
                    resizeWindow()
                }
            }) {
                Image(systemName: isCompactMode ? "chevron.down" : "chevron.up")
                    .font(.system(size: 14))
                    .foregroundColor(Color(white: 0.5))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .focusable(false)
            .help(isCompactMode ? "Show full view" : "Show compact view")
        }
        .padding(.vertical, 40)
        .padding(.horizontal, 30)
        .frame(maxWidth: 600)
        .background(
            ZStack {
                // Darker background
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.2).opacity(0.3),
                                Color(white: 0.33).opacity(0.3),
                                Color(white: 0.2).opacity(0.3)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                // Inner dark background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.4))
                    .padding(2)
            }
        )
    }
    
    private func resizeWindow() {
        DispatchQueue.main.async {
            if let window = NSApplication.shared.windows.first {
                let newSize = isCompactMode ? NSSize(width: 600, height: 260) : NSSize(width: 680, height: 1131)
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.3
                    window.animator().setFrame(NSRect(origin: window.frame.origin, size: newSize), display: true)
                }
                window.center()
            }
        }
    }
    
    private func expandWindowForSessionComplete() {
        DispatchQueue.main.async {
            if let window = NSApplication.shared.windows.first {
                let expandedSize = NSSize(width: 680, height: 630)
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.3
                    window.animator().setFrame(NSRect(origin: window.frame.origin, size: expandedSize), display: true)
                }
                window.center()
            }
        }
    }
    
    private func restoreCompactWindow() {
        if isCompactMode {
            DispatchQueue.main.async {
                if let window = NSApplication.shared.windows.first {
                    let compactSize = NSSize(width: 600, height: 260)
                    NSAnimationContext.runAnimationGroup { context in
                        context.duration = 0.3
                        window.animator().setFrame(NSRect(origin: window.frame.origin, size: compactSize), display: true)
                    }
                    window.center()
                }
            }
        }
    }
}

struct SimpleMinuteBarsView: View {
    let timeRemaining: Int
    let selectedCategories: [String: TimerViewModel.CategorySelection]
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<15) { minute in
                SimpleMinuteBar(minute: minute, timeRemaining: timeRemaining, selectedCategories: selectedCategories)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(white: 0.15).opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.gray.opacity(0.1), lineWidth: 0.5)
                )
        )
    }
}

struct SimpleMinuteBar: View {
    let minute: Int
    let timeRemaining: Int
    let selectedCategories: [String: TimerViewModel.CategorySelection]
    
    private var progress: Double {
        let totalSeconds = 900.0
        let elapsedSeconds = totalSeconds - Double(timeRemaining)
        let minutesElapsed = elapsedSeconds / 60.0
        
        if Double(minute) < minutesElapsed - 1 {
            return 1.0 // Fully elapsed
        } else if Double(minute) < minutesElapsed {
            // Current minute - show partial progress
            let secondsInCurrentMinute = elapsedSeconds.truncatingRemainder(dividingBy: 60)
            return secondsInCurrentMinute / 60.0
        } else {
            return 0.0 // Not yet reached
        }
    }
    
    private var barColor: Color {
        if progress == 0 {
            return Color(red: 0.058, green: 0.647, blue: 0.914) // #0ea5e9
        } else if progress < 1 {
            return Color(red: 0.058, green: 0.647, blue: 0.914)
        } else {
            return Color(white: 0.267) // #444
        }
    }
    
    var body: some View {
        ZStack {
            // White glow background for each minute
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.white.opacity(0.25))
                .frame(width: 22, height: 70)
                .blur(radius: 2)
            
            // Progress bar
            RoundedRectangle(cornerRadius: 6)
                .fill(
                    progress < 1 && progress > 0 ?
                    LinearGradient(
                        gradient: Gradient(stops: [
                            .init(color: Color(white: 0.267), location: progress),
                            .init(color: Color(red: 0.058, green: 0.647, blue: 0.914), location: progress)
                        ]),
                        startPoint: .bottom,
                        endPoint: .top
                    ) :
                    LinearGradient(
                        gradient: Gradient(colors: [barColor]),
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .frame(width: 20)
                .shadow(color: progress == 0 ? Color(red: 0.058, green: 0.647, blue: 0.914).opacity(0.3) : Color.clear, radius: 4)
                .animation(.easeInOut(duration: 0.5), value: progress)
        }
    }
}

struct SimpleSessionCompleteView: View {
    @ObservedObject var timerVM: TimerViewModel
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    let isCompactMode: Bool
    let onDismiss: () -> Void
    
    @State private var selectedFolder: String = ""
    @State private var selectedCategories: [String: Int] = [:]
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var showingWorkFolderEditor = false
    @State private var defaultSaved = false
    
    var body: some View {
        scrollContent
            .padding(isCompactMode ? 15 : 30)
            .background(backgroundView)
            .alert(isPresented: $showingAlert) {
                Alert(
                    title: Text("Missing Information"),
                    message: Text(alertMessage),
                    dismissButton: .default(Text("OK"))
                )
            }
            .sheet(isPresented: $showingWorkFolderEditor) {
                WorkFolderEditorView(workFolderManager: workFolderManager)
            }
            .onAppear {
                loadLastSelections()
            }
    }
    
    private var scrollContent: some View {
        VStack(alignment: .leading, spacing: isCompactMode ? 10 : 20) {
            Text("Session Complete! 🎉")
                .font(.system(size: isCompactMode ? 16 : 20, weight: .medium))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(white: 0.7)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            
            // Simple folder selection only
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text("What were you working on?")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button(action: { showingWorkFolderEditor = true }) {
                        Text("Edit")
                            .font(.system(size: 11))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color(white: 0.2))
                            .foregroundColor(.white)
                            .cornerRadius(6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color(white: 0.267), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                    .focusable(false)
                }
                
                // Simple category buttons (Work, Planning, Personal, Other)
                HStack(spacing: 10) {
                    ForEach(workFolderManager.workFolders) { folder in
                        Button(action: { 
                            selectedFolder = folder.name
                        }) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(folder.color)
                                    .frame(width: 12, height: 12)
                                
                                Text(folder.name)
                                    .font(.system(size: 13))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(selectedFolder == folder.name ? folder.color.opacity(0.2) : Color(white: 0.1))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(selectedFolder == folder.name ? folder.color : Color(white: 0.2), lineWidth: 1)
                                    )
                            )
                            .foregroundColor(selectedFolder == folder.name ? .white : Color(white: 0.7))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                
                // Tasks - show immediately after folder selection.
                // Driven by the selected folder's projects/tasks (the real hierarchy),
                // not a hardcoded category list.
                if !selectedFolder.isEmpty {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("How did you spend your time?")
                            .font(.system(size: 13))
                            .foregroundColor(Color(white: 0.5))

                        ForEach(projectsForSelectedFolder()) { project in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(project.name.uppercased())
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(Color(white: 0.4))

                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                    ForEach(project.tasks) { task in
                                        SimpleCategoryButton(
                                            name: task.name,
                                            color: task.color,
                                            count: selectedCategories[task.id] ?? 0,
                                            onIncrement: { self.toggleCategory(task.id) },
                                            onDecrement: { self.decrementCategory(task.id) }
                                        )
                                    }
                                }
                            }
                        }

                        // Procrastinating is always available, independent of folder.
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            SimpleCategoryButton(
                                name: workFolderManager.procrastinatingName,
                                color: workFolderManager.procrastinatingColor,
                                count: selectedCategories["procrastinating"] ?? 0,
                                onIncrement: { self.toggleCategory("procrastinating") },
                                onDecrement: { self.decrementCategory("procrastinating") }
                            )
                        }

                        if !selectedCategories.isEmpty {
                            CategoryPreviewBar(
                                selectedCategories: selectedCategories,
                                colorResolver: { self.categoryColor(forKey: $0) }
                            )
                            .frame(height: 28)
                        }
                    }

                    Divider()
                        .background(Color(white: 0.2))
                        .padding(.vertical, 5)
                }
            }
            
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("What did you accomplish?")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.4))
                    
                    Spacer()
                    
                    Button(action: {
                        // Reset everything
                        selectedFolder = ""
                        selectedCategories = [:]
                        timerVM.sessionNotes = ""
                        defaultSaved = false
                        // Clear saved categories too
                        UserDefaults.standard.removeObject(forKey: "lastSelectedCategories")
                        UserDefaults.standard.removeObject(forKey: "lastSelectedFolder")
                    }) {
                        Text("Reset")
                            .font(.system(size: 11))
                            .foregroundColor(Color(white: 0.5))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(white: 0.08))
                            .cornerRadius(4)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(Color(white: 0.15), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                    .focusable(false)
                    
                    Button(action: {
                        timerVM.saveDefaultSessionNotes()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            defaultSaved = true
                        }
                        // Reset after 2 seconds
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                defaultSaved = false
                            }
                        }
                    }) {
                        Text(defaultSaved ? "Default saved!" : "Set as default")
                            .font(.system(size: 11))
                            .foregroundColor(Color(white: 0.5))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(white: 0.08))
                            .cornerRadius(4)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(Color(white: 0.15), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                    .opacity(timerVM.sessionNotes.isEmpty ? 0.5 : 1.0)
                    .disabled(timerVM.sessionNotes.isEmpty)
                    .focusable(false)
                }
                
                ZStack(alignment: .topLeading) {
                    if timerVM.sessionNotes.isEmpty {
                        Text("What did you accomplish in this session?")
                            .font(.system(size: 15))
                            .foregroundColor(Color(white: 0.4))
                            .padding(15)
                    }
                    
                    TextEditor(text: $timerVM.sessionNotes)
                        .font(.system(size: 15))
                        .foregroundColor(.white)
                        .scrollContentBackground(.hidden)
                        .frame(height: 100)
                        .padding(15)
                }
                .background(Color(red: 0.039, green: 0.039, blue: 0.039))
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(white: 0.133), lineWidth: 1)
                )
            }
            
            HStack(spacing: 15) {
                Button(action: {
                    timerVM.resetTimer()
                    timerVM.selectedCategories = [:]
                    onDismiss()
                }) {
                    Text("Exit")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryButtonStyle())
                
                Button(action: {
                    if selectedFolder.isEmpty {
                        alertMessage = "Please select what you were working on!"
                        showingAlert = true
                    } else if selectedCategories.isEmpty {
                        alertMessage = "Please select how you spent your time!"
                        showingAlert = true
                    } else {
                        saveSession()
                    }
                }) {
                    Text("Save & Continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }
    
    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color(white: 0.133), lineWidth: 1)
            )
    }
    
    private func loadLastSelections() {
        selectedFolder = UserDefaults.standard.string(forKey: "lastSelectedFolder") ?? ""
        
        if let savedCategoriesData = UserDefaults.standard.data(forKey: "lastSelectedCategories"),
           let savedCategories = try? JSONDecoder().decode([String: Int].self, from: savedCategoriesData) {
            selectedCategories = savedCategories
        }
    }
    
    private func toggleCategory(_ categoryId: String) {
        if selectedCategories[categoryId] == nil {
            selectedCategories[categoryId] = 1
        } else {
            selectedCategories[categoryId]! += 1
        }
    }
    
    private func decrementCategory(_ category: String) {
        guard let count = selectedCategories[category], count > 0 else { return }
        
        if count == 1 {
            selectedCategories.removeValue(forKey: category)
        } else {
            selectedCategories[category] = count - 1
        }
    }
    
    /// Projects (with their tasks) belonging to the currently selected folder.
    private func projectsForSelectedFolder() -> [WorkProject] {
        workFolderManager.workFolders.first(where: { $0.name == selectedFolder })?.projects ?? []
    }

    /// Resolve a category key (a task id, or "procrastinating") to its name + color
    /// from the live hierarchy. Returns nil for unknown keys.
    private func taskMetadata(forKey key: String) -> (name: String, color: Color)? {
        if key == "procrastinating" {
            return (workFolderManager.procrastinatingName, workFolderManager.procrastinatingColor)
        }
        for folder in workFolderManager.workFolders {
            for project in folder.projects {
                if let task = project.tasks.first(where: { $0.id == key }) {
                    return (task.name, task.color)
                }
            }
        }
        return nil
    }

    private func categoryColor(forKey key: String) -> Color {
        taskMetadata(forKey: key)?.color ?? .gray
    }

    private func saveSession() {
        // Build self-describing categories: store the resolved name on each so the
        // session survives later renames/deletions of the underlying task.
        var categories: [String: CategoryData] = [:]

        for (categoryId, count) in selectedCategories {
            guard let meta = taskMetadata(forKey: categoryId) else { continue }
            categories[categoryId] = CategoryData(
                color: meta.color.toHex(),
                count: count,
                categoryName: meta.name
            )
        }

        let totalCount = categories.values.reduce(0) { $0 + $1.count }
        let description = "[\(selectedFolder)] \(timerVM.sessionNotes)"
        
        let session = Session(
            date: Date(),
            timestamp: Date(),
            description: description,
            categories: categories,
            totalCount: totalCount
        )
        
        sessionManager.addSession(session)
        
        // Save selections for next session
        UserDefaults.standard.set(selectedFolder, forKey: "lastSelectedFolder")
        
        if let encodedCategories = try? JSONEncoder().encode(selectedCategories) {
            UserDefaults.standard.set(encodedCategories, forKey: "lastSelectedCategories")
        }
        
        timerVM.resetTimer()
        timerVM.selectedCategories = [:]
        onDismiss()
        
        // Automatically start a new session
        timerVM.startTimer()
    }
}

struct SimpleCategoryButton: View {
    let name: String
    let color: Color
    let count: Int
    let onIncrement: () -> Void
    let onDecrement: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            // Main content area - clickable for increment
            HStack {
                Circle()
                    .fill(color)
                    .frame(width: 18, height: 18)
                
                Text(name)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Spacer()
                
                // Minus button - only visible when count > 0
                if count > 0 {
                    Button(action: onDecrement) {
                        Image(systemName: "minus.circle")
                            .font(.system(size: 14))
                            .foregroundColor(Color(white: 0.35))
                            .opacity(0.6)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .focusable(false)
                    .opacity(0.7)
                    
                    Text("\(count)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(color)
                        .frame(minWidth: 24)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(color.opacity(0.15))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(color.opacity(0.3), lineWidth: 1)
                                )
                        )
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .onTapGesture {
                onIncrement()
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(count > 0 ? color.opacity(0.1) : Color(white: 0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(count > 0 ? color : Color(white: 0.15), lineWidth: 1)
                )
        )
    }
}

struct CategoryPreviewBar: View {
    let selectedCategories: [String: Int]
    /// Resolves a category key to its color (from the live folder/task hierarchy).
    let colorResolver: (String) -> Color

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(Array(selectedCategories.keys.sorted()), id: \.self) { categoryId in
                    Rectangle()
                        .fill(colorResolver(categoryId))
                        .frame(width: geometry.size.width * percentage(for: categoryId))
                }
            }
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color(white: 0.15), lineWidth: 1)
        )
    }

    private var totalCount: Int {
        selectedCategories.values.reduce(0, +)
    }

    private func percentage(for category: String) -> Double {
        guard totalCount > 0 else { return 0 }
        return Double(selectedCategories[category] ?? 0) / Double(totalCount)
    }
}
#endif
