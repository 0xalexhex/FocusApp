import SwiftUI

struct InteractiveTimelineView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @State private var isAddingSession = false
    @State private var isDragging = false
    @State private var dragStartTime: Date?
    @State private var dragEndTime: Date?
    @State private var showingSessionDetails = false
    @State private var selectedTimeRange: (start: Date, end: Date)?
    
    private var today: Date {
        Calendar.current.startOfDay(for: Date())
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Button(action: {
                    isAddingSession.toggle()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: isAddingSession ? "xmark" : "plus")
                            .font(.system(size: 14))
                        Text(isAddingSession ? "Cancel" : "Add Session")
                            .font(.system(size: 13))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(isAddingSession ? Color.red.opacity(0.2) : Color.blue.opacity(0.2))
                    .foregroundColor(isAddingSession ? Color.red : Color.blue)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isAddingSession ? Color.red : Color.blue, lineWidth: 1)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            if isAddingSession {
                Text("Click and drag on the timeline to select a time range")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(6)
            }
            
            TimelineView()
                .frame(height: 100)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color(white: 0.133), lineWidth: 1)
                )
        )
        .sheet(isPresented: $showingSessionDetails) {
            if let timeRange = selectedTimeRange {
                QuickSessionAddView(
                    sessionManager: sessionManager,
                    workFolderManager: workFolderManager,
                    startTime: timeRange.start,
                    endTime: timeRange.end,
                    isPresented: $showingSessionDetails
                )
            }
        }
    }
    
    @ViewBuilder
    private func TimelineView() -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color(red: 0.039, green: 0.039, blue: 0.039))
                    .cornerRadius(8)
                
                ForEach(Array(stride(from: 0, through: 24, by: 3)), id: \.self) { hour in
                    let x = CGFloat(hour) / 24.0 * geometry.size.width
                    
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(Color(white: 0.2))
                            .frame(width: 1, height: geometry.size.height - 20)
                        
                        Text(formatHour(hour))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .offset(y: geometry.size.height / 2 + 20)
                    }
                    .position(x: x, y: geometry.size.height / 2)
                }
                
                ForEach(todaySessions) { session in
                    if let position = calculatePosition(for: session, in: geometry.size) {
                        InteractiveSessionBlock(
                            session: session,
                            workFolderManager: workFolderManager
                        )
                        .frame(width: position.width, height: 50)
                        .position(x: position.x, y: (geometry.size.height - 30) / 2)
                    }
                }
            }
        }
    }
    
    private var todaySessions: [Session] {
        sessionManager.sessions.filter {
            Calendar.current.isDateInToday($0.timestamp)
        }.sorted { $0.timestamp < $1.timestamp }
    }
    
    private func calculatePosition(for session: Session, in size: CGSize) -> (x: CGFloat, width: CGFloat)? {
        let startX = timeToX(session.timestamp, in: size.width)
        let width = (CGFloat(session.duration) / (24.0 * 60.0)) * size.width
        
        return (x: startX + width / 2, width: max(width, 10))
    }
    
    private func timeToX(_ date: Date, in width: CGFloat) -> CGFloat {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let totalMinutes = hour * 60 + minute
        return (CGFloat(totalMinutes) / (24.0 * 60.0)) * width
    }
    
    private func formatHour(_ hour: Int) -> String {
        if hour == 0 || hour == 24 {
            return "12AM"
        } else if hour < 12 {
            return "\(hour)AM"
        } else if hour == 12 {
            return "12PM"
        } else {
            return "\(hour - 12)PM"
        }
    }
}

struct InteractiveSessionBlock: View {
    let session: Session
    @ObservedObject var workFolderManager: WorkFolderManager
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(sortedCategories, id: \.key) { category in
                    Rectangle()
                        .fill(categoryColor(for: category.key))
                        .frame(width: geometry.size.width * percentage(for: category.key))
                }
            }
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
            )
        }
        .help(sessionTooltip)
    }
    
    private var sortedCategories: [(key: String, value: CategoryData)] {
        session.categories.sorted { $0.key < $1.key }
    }
    
    private func percentage(for category: String) -> CGFloat {
        guard session.totalCount > 0 else { return 0 }
        guard let data = session.categories[category] else { return 0 }
        return CGFloat(data.count) / CGFloat(session.totalCount)
    }
    
    private func categoryColor(for categoryId: String) -> Color {
        if categoryId == "procrastinating" {
            return workFolderManager.procrastinatingColor
        } else {
            return Color(hex: session.categories[categoryId]?.color ?? "#888888") ?? .gray
        }
    }
    
    private var sessionTooltip: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        let time = formatter.string(from: session.timestamp)
        let duration = session.duration
        return "\(time) (\(duration)m): \(session.description)"
    }
}

struct QuickSessionAddView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    let startTime: Date
    let endTime: Date
    @Binding var isPresented: Bool
    
    @State private var selectedFolder: String = ""
    @State private var selectedProject: String = ""
    @State private var selectedCategories: [String: Int] = [:]
    @State private var sessionNotes: String = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var defaultSaved = false
    @State private var showingWorkFolderEditor = false
    
    private var duration: Int {
        Int(endTime.timeIntervalSince(startTime) / 60)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Add Session")
                    .font(.title2)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                
                Text("\(formatTime(startTime)) - \(formatTime(endTime)) (\(duration) minutes)")
                    .font(.headline)
                    .foregroundColor(.secondary)
                
                VStack(alignment: .leading, spacing: 15) {
                    Text("Work Folder")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.5))
                    
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(workFolderManager.workFolders) { folder in
                            Button(action: { 
                                selectedFolder = folder.name
                                selectedProject = "" // Reset project when folder changes
                            }) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(folder.color)
                                        .frame(width: 16, height: 16)
                                    
                                    Text(folder.name)
                                        .font(.system(size: 14))
                                        .lineLimit(1)
                                    
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selectedFolder == folder.name ? folder.color.opacity(0.2) : Color(white: 0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(selectedFolder == folder.name ? folder.color : Color(white: 0.15), lineWidth: 1)
                                        )
                                )
                                .foregroundColor(selectedFolder == folder.name ? .white : Color(white: 0.7))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
                
                // Projects section - show when folder is selected
                if !selectedFolder.isEmpty {
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            Text("Project")
                                .font(.system(size: 13))
                                .foregroundColor(Color(white: 0.5))
                            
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
                        
                        if let folder = workFolderManager.workFolders.first(where: { $0.name == selectedFolder }) {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                ForEach(folder.projects) { project in
                                    Button(action: { 
                                        selectedProject = project.name
                                    }) {
                                        HStack(spacing: 8) {
                                            Circle()
                                                .fill(project.color)
                                                .frame(width: 16, height: 16)
                                            
                                            Text(project.name)
                                                .font(.system(size: 14))
                                                .lineLimit(1)
                                            
                                            Spacer()
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(selectedProject == project.name ? project.color.opacity(0.2) : Color(white: 0.05))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .stroke(selectedProject == project.name ? project.color : Color(white: 0.15), lineWidth: 1)
                                                )
                                        )
                                        .foregroundColor(selectedProject == project.name ? .white : Color(white: 0.7))
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                        }
                    }
                }
                
                if !selectedFolder.isEmpty && !selectedProject.isEmpty {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("How did you spend your time?")
                            .font(.system(size: 13))
                            .foregroundColor(Color(white: 0.5))
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            // Show tasks from the selected project
                            if let folder = workFolderManager.workFolders.first(where: { $0.name == selectedFolder }),
                               let project = folder.projects.first(where: { $0.name == selectedProject }) {
                                ForEach(project.tasks) { task in
                                    QuickCategoryButton(
                                        name: task.name,
                                        color: task.color,
                                        count: selectedCategories[task.id] ?? 0,
                                        onIncrement: { self.toggleCategory(task.id) },
                                        onDecrement: { self.decrementCategory(task.id) }
                                    )
                                }
                            }
                            
                            // Show default tasks
                            ForEach(workFolderManager.defaultTasks) { task in
                                QuickCategoryButton(
                                    name: task.name,
                                    color: task.color,
                                    count: selectedCategories[task.id] ?? 0,
                                    onIncrement: { self.toggleCategory(task.id) },
                                    onDecrement: { self.decrementCategory(task.id) }
                                )
                            }
                        }
                        
                        if !selectedCategories.isEmpty {
                            QuickCategoryPreviewBar(selectedCategories: selectedCategories, sessionManager: sessionManager, workFolderManager: workFolderManager, selectedFolder: selectedFolder, selectedProject: selectedProject)
                                .frame(height: 28)
                        }
                    }
                    
                    Divider()
                        .background(Color(white: 0.2))
                        .padding(.vertical, 5)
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
                            selectedProject = ""
                            selectedCategories = [:]
                            sessionNotes = ""
                            defaultSaved = false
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
                            // Save as default (simplified - just save the text)
                            UserDefaults.standard.set(sessionNotes, forKey: "defaultSessionNotes")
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
                        .opacity(sessionNotes.isEmpty ? 0.5 : 1.0)
                        .disabled(sessionNotes.isEmpty)
                        .focusable(false)
                    }
                    
                    ZStack(alignment: .topLeading) {
                        if sessionNotes.isEmpty {
                            Text("What did you accomplish in this session?")
                                .font(.system(size: 15))
                                .foregroundColor(Color(white: 0.4))
                                .padding(15)
                        }
                        
                        TextEditor(text: $sessionNotes)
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
                        isPresented = false
                    }) {
                        Text("Cancel")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    
                    Button(action: {
                        saveSession()
                    }) {
                        Text("Save Session")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(30)
        }
        .background(Color(red: 0.067, green: 0.067, blue: 0.067))
        .alert(isPresented: $showingAlert) {
            Alert(
                title: Text("Error"),
                message: Text(alertMessage),
                dismissButton: .default(Text("OK"))
            )
        }
        .sheet(isPresented: $showingWorkFolderEditor) {
            WorkFolderEditorView(workFolderManager: workFolderManager)
        }
        .onAppear {
            // Load default notes if available
            if let defaultNotes = UserDefaults.standard.string(forKey: "defaultSessionNotes"), !defaultNotes.isEmpty {
                sessionNotes = defaultNotes
            }
            
            // Load last selected folder, project, and categories
            selectedFolder = UserDefaults.standard.string(forKey: "lastSelectedFolder") ?? ""
            selectedProject = UserDefaults.standard.string(forKey: "lastSelectedProject") ?? ""
            
            if let savedCategoriesData = UserDefaults.standard.data(forKey: "lastSelectedCategories"),
               let savedCategories = try? JSONDecoder().decode([String: Int].self, from: savedCategoriesData) {
                selectedCategories = savedCategories
            }
        }
    }
    
    private func saveSession() {
        guard !selectedFolder.isEmpty else {
            alertMessage = "Please select a work folder"
            showingAlert = true
            return
        }
        
        guard !selectedProject.isEmpty else {
            alertMessage = "Please select a project"
            showingAlert = true
            return
        }
        
        guard !selectedCategories.isEmpty else {
            alertMessage = "Please select how you spent your time"
            showingAlert = true
            return
        }
        
        // Convert selected categories to the format SessionManager expects
        var categories: [String: CategoryData] = [:]
        
        for (categoryId, count) in selectedCategories {
            // Find task from the selected project first
            if let folder = workFolderManager.workFolders.first(where: { $0.name == selectedFolder }),
               let project = folder.projects.first(where: { $0.name == selectedProject }),
               let task = project.tasks.first(where: { $0.id == categoryId }) {
                categories[categoryId] = CategoryData(
                    color: task.color.toHex(),
                    count: count,
                    categoryName: task.name
                )
            }
            // Then check default tasks
            else if let defaultTask = workFolderManager.defaultTasks.first(where: { $0.id == categoryId }) {
                categories[categoryId] = CategoryData(
                    color: defaultTask.color.toHex(),
                    count: count,
                    categoryName: defaultTask.name
                )
            }
        }

        let totalCount = categories.values.reduce(0) { $0 + $1.count }
        let description = sessionNotes.isEmpty ? "[\(selectedFolder) - \(selectedProject)]" : "[\(selectedFolder) - \(selectedProject)] \(sessionNotes)"
        
        let session = Session(
            date: Calendar.current.startOfDay(for: startTime),
            timestamp: startTime,
            description: description,
            categories: categories,
            totalCount: totalCount,
            duration: duration
        )
        
        sessionManager.addSession(session)
        
        // Save selections for next session
        UserDefaults.standard.set(selectedFolder, forKey: "lastSelectedFolder")
        UserDefaults.standard.set(selectedProject, forKey: "lastSelectedProject")
        
        if let encodedCategories = try? JSONEncoder().encode(selectedCategories) {
            UserDefaults.standard.set(encodedCategories, forKey: "lastSelectedCategories")
        }
        
        isPresented = false
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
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
}

struct QuickCategoryButton: View {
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

struct QuickCategoryPreviewBar: View {
    let selectedCategories: [String: Int]
    let sessionManager: SessionManager
    let workFolderManager: WorkFolderManager
    let selectedFolder: String
    let selectedProject: String
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(Array(selectedCategories.keys.sorted()), id: \.self) { categoryId in
                    Rectangle()
                        .fill(categoryColor(for: categoryId))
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
    
    private func categoryColor(for categoryId: String) -> Color {
        // Check project tasks first
        if let folder = workFolderManager.workFolders.first(where: { $0.name == selectedFolder }),
           let project = folder.projects.first(where: { $0.name == selectedProject }),
           let task = project.tasks.first(where: { $0.id == categoryId }) {
            return task.color
        }
        // Check default tasks
        else if let defaultTask = workFolderManager.defaultTasks.first(where: { $0.id == categoryId }) {
            return defaultTask.color
        }
        return .gray
    }
}