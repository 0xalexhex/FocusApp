import SwiftUI
import Combine

class SessionManager: ObservableObject {
    @Published var sessions: [Session] = []

    private let sessionsKey = "focusSessions"
    // Set when stored session data exists but failed to decode. While true we refuse
    // to overwrite the stored blob, so a transient/corrupt-read doesn't get turned
    // into permanent data loss by the next save.
    private(set) var loadFailed = false
    
    // ORIGINAL SIMPLE CATEGORIES - not tied to folders/projects
    var categories: [Category] = [
        Category(id: "strategy", name: "Strategy", color: Color(red: 0.2, green: 0.6, blue: 0.9)),
        Category(id: "research", name: "Research", color: Color(red: 0.3, green: 0.7, blue: 0.8))
    ]
    
    init() {
        loadSessions()
        #if DEBUG
        addTestSessions()
        #endif
    }
    
    private func loadSessions() {
        guard let data = UserDefaults.standard.data(forKey: sessionsKey) else {
            // No stored data yet — a fresh install. Safe to start empty and save later.
            return
        }
        do {
            sessions = try JSONDecoder().decode([Session].self, from: data)
        } catch {
            // Stored data exists but couldn't be decoded. Do NOT start from an empty
            // array that we'd then persist over the original blob — that would make a
            // recoverable read error into permanent loss. Keep the raw data intact and
            // block writes until the next successful launch.
            loadFailed = true
            print("⚠️ Failed to decode \(sessionsKey): \(error). Session data left untouched to avoid data loss.")
        }
    }


    func addSession(_ session: Session) {
        sessions.insert(session, at: 0)
        saveSessions()
    }

    func saveSessions() {
        guard !loadFailed else {
            print("⚠️ Skipping save: existing session data failed to load and would be overwritten.")
            return
        }
        if let encoded = try? JSONEncoder().encode(sessions) {
            UserDefaults.standard.set(encoded, forKey: sessionsKey)
        }
    }

    /// Explicitly replace the entire session list (e.g. a validated import). This is an
    /// intentional, user-confirmed overwrite, so it clears the load-failed guard.
    func replaceAllSessions(_ newSessions: [Session]) {
        loadFailed = false
        sessions = newSessions
        saveSessions()
    }
    
    
    // Analytics functions
    func sessionsForTimeRange(_ range: TimeRange) -> [Session] {
        let now = Date()
        
        switch range {
        case .today:
            return sessions.filter { Calendar.current.isDateInToday($0.timestamp) }
        case .week:
            let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: now)!
            return sessions.filter { $0.timestamp > weekAgo }
        case .month:
            let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: now)!
            return sessions.filter { $0.timestamp > monthAgo }
        }
    }
    
    func totalMinutes(for range: TimeRange) -> Int {
        sessionsForTimeRange(range).reduce(0) { $0 + $1.duration }
    }
    
    func categoryBreakdown(for range: TimeRange) -> [(category: String, percentage: Double, minutes: Int, color: Color)] {
        let rangeSessions = sessionsForTimeRange(range)
        var categoryMinutes: [String: (minutes: Double, color: String)] = [:]
        var totalMinutes = 0.0
        
        // Track the best-known display name per category key alongside its minutes.
        var categoryNames: [String: String] = [:]

        for session in rangeSessions {
            // Guard against malformed sessions (totalCount == 0) that would otherwise
            // produce NaN/inf and poison every percentage below.
            guard session.totalCount > 0 else { continue }
            let sessionDuration = Double(session.duration)
            for (cat, data) in session.categories {
                if categoryMinutes[cat] == nil {
                    categoryMinutes[cat] = (minutes: 0, color: data.color)
                }
                categoryNames[cat] = data.displayName(
                    fallback: categories.first(where: { $0.id == cat })?.name,
                    key: cat
                )
                // Calculate minutes for this category based on its proportion in the session
                let categoryProportion = Double(data.count) / Double(session.totalCount)
                let categorySessionMinutes = sessionDuration * categoryProportion
                categoryMinutes[cat]!.minutes += categorySessionMinutes
                totalMinutes += categorySessionMinutes
            }
        }

        return categoryMinutes.map { (category, data) in
            let percentage = totalMinutes > 0 ? (data.minutes / totalMinutes) * 100 : 0
            let minutes = Int(round(data.minutes))
            let color = Color(hex: data.color) ?? .blue
            let categoryName = categoryNames[category] ?? category
            return (category: categoryName, percentage: percentage, minutes: minutes, color: color)
        }.sorted { $0.percentage > $1.percentage }
    }
    
    func mostProductiveHour(for range: TimeRange) -> String {
        let rangeSessions = sessionsForTimeRange(range)
        var hourCounts = Array(repeating: 0, count: 24)
        
        for session in rangeSessions {
            let hour = Calendar.current.component(.hour, from: session.timestamp)
            hourCounts[hour] += 1
        }
        
        guard let maxHour = hourCounts.enumerated().max(by: { $0.1 < $1.1 }) else {
            return "-"
        }
        
        if maxHour.1 == 0 {
            return "-"
        }
        
        let hour = maxHour.0
        if hour == 0 {
            return "12 AM"
        } else if hour < 12 {
            return "\(hour) AM"
        } else if hour == 12 {
            return "12 PM"
        } else {
            return "\(hour - 12) PM"
        }
    }
    
    func exportToCSV() -> String {
        var csv = "Date,Time,Categories,Description\n"

        for session in sessions {
            let categories = session.categories.map { (cat, data) -> String in
                let percentage = session.totalCount > 0
                    ? Int((Double(data.count) / Double(session.totalCount)) * 100)
                    : 0
                let categoryName = data.displayName(
                    fallback: self.categories.first(where: { $0.id == cat })?.name,
                    key: cat
                )
                return "\(categoryName)(\(percentage)%)"
            }.joined(separator: "; ")

            csv += [session.formattedDate, session.formattedTime, categories, session.description]
                .map { CSV.escape($0) }
                .joined(separator: ",") + "\n"
        }

        return csv
    }
    
    #if DEBUG
    private func addTestSessions() {
        let calendar = Calendar.current
        let now = Date()
        
        // Only add test sessions if there are no sessions for today
        let todaySessions = sessionsForTimeRange(.today)
        if todaySessions.isEmpty {
            // Session at 9 AM - Planning
            if let date9AM = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: now) {
                let session1 = Session(
                    date: now,
                    timestamp: date9AM,
                    description: "Morning planning session",
                    categories: ["planning": CategoryData(color: "#3b82f6", count: 15)],
                    totalCount: 15
                )
                sessions.append(session1)
            }
            
            // Session at 10:30 AM - Low Level Work
            if let date1030AM = calendar.date(bySettingHour: 10, minute: 30, second: 0, of: now) {
                let session2 = Session(
                    date: now,
                    timestamp: date1030AM,
                    description: "Working on core features",
                    categories: ["low-level": CategoryData(color: "#ef4444", count: 15)],
                    totalCount: 15
                )
                sessions.append(session2)
            }
            
            // Session at 2:30 PM - Procrastinating
            if let date230PM = calendar.date(bySettingHour: 14, minute: 30, second: 0, of: now) {
                let session3 = Session(
                    date: now,
                    timestamp: date230PM,
                    description: "Got distracted by social media",
                    categories: ["procrastinating": CategoryData(color: "#84cc16", count: 15)],
                    totalCount: 15
                )
                sessions.append(session3)
            }
            
            // Session at 4 PM - Documentation
            if let date4PM = calendar.date(bySettingHour: 16, minute: 0, second: 0, of: now) {
                let session4 = Session(
                    date: now,
                    timestamp: date4PM,
                    description: "Writing API documentation",
                    categories: ["docs": CategoryData(color: "#22c55e", count: 15)],
                    totalCount: 15
                )
                sessions.append(session4)
            }
            
            // Session at 3 PM - Mixed (Planning + Docs)
            if let date3PM = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: now) {
                let session5 = Session(
                    date: now,
                    timestamp: date3PM,
                    description: "Planning documentation structure",
                    categories: [
                        "planning": CategoryData(color: "#3b82f6", count: 10),
                        "docs": CategoryData(color: "#fbbf24", count: 5)
                    ],
                    totalCount: 15
                )
                sessions.append(session5)
            }
            
            // Current time session - Planning
            let currentSession = Session(
                date: now,
                timestamp: now,
                description: "Planning next sprint",
                categories: ["planning": CategoryData(color: "#3b82f6", count: 15)],
                totalCount: 15
            )
            sessions.append(currentSession)
            
            saveSessions()
        }
    }
    #endif
}

enum TimeRange {
    case today, week, month
}

// Work Folder Management
struct WorkProject: Identifiable, Codable {
    let id: String
    var name: String
    var color: Color
    var isDefault: Bool
    var tasks: [WorkTask]
    
    enum CodingKeys: String, CodingKey {
        case id, name, color, isDefault, tasks
    }
    
    init(id: String = UUID().uuidString, name: String, color: Color, isDefault: Bool = false, tasks: [WorkTask]? = nil) {
        self.id = id
        self.name = name
        self.color = color
        self.isDefault = isDefault
        // ACTUAL ORIGINAL tasks from the screenshot
        self.tasks = tasks ?? [
            WorkTask(name: "Strategy", color: Color(red: 0.2, green: 0.6, blue: 0.9)),
            WorkTask(name: "Research", color: Color(red: 0.3, green: 0.7, blue: 0.8)),
            WorkTask(name: "Procrastinating", color: Color(red: 1.0, green: 0.6, blue: 0.0))
        ]
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        let colorHex = try container.decode(String.self, forKey: .color)
        color = Color(hex: colorHex) ?? .blue
        isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
        tasks = try container.decodeIfPresent([WorkTask].self, forKey: .tasks) ?? [
            WorkTask(name: "Strategy", color: Color(red: 0.2, green: 0.6, blue: 0.9)),
            WorkTask(name: "Research", color: Color(red: 0.3, green: 0.7, blue: 0.8)),
            WorkTask(name: "Procrastinating", color: Color(red: 1.0, green: 0.6, blue: 0.0))
        ]
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(color.toHex(), forKey: .color)
        try container.encode(isDefault, forKey: .isDefault)
        try container.encode(tasks, forKey: .tasks)
    }
}

struct WorkFolder: Identifiable, Codable {
    let id: String
    var name: String
    var color: Color
    var projects: [WorkProject]
    
    enum CodingKeys: String, CodingKey {
        case id, name, color, projects
    }
    
    init(id: String = UUID().uuidString, name: String, color: Color, projects: [WorkProject] = []) {
        self.id = id
        self.name = name
        self.color = color
        self.projects = projects
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        let colorHex = try container.decode(String.self, forKey: .color)
        color = Color(hex: colorHex) ?? .blue
        projects = try container.decodeIfPresent([WorkProject].self, forKey: .projects) ?? []
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(color.toHex(), forKey: .color)
        try container.encode(projects, forKey: .projects)
    }
}

struct WorkTask: Identifiable, Codable {
    let id: String
    var name: String
    var color: Color
    
    enum CodingKeys: String, CodingKey {
        case id, name, color
    }
    
    init(id: String = UUID().uuidString, name: String, color: Color) {
        self.id = id
        self.name = name
        self.color = color
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        let colorHex = try container.decode(String.self, forKey: .color)
        color = Color(hex: colorHex) ?? .blue
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(color.toHex(), forKey: .color)
    }
}

class WorkFolderManager: ObservableObject {
    @Published var workFolders: [WorkFolder] = []
    @Published var procrastinatingName: String = "Procrastinating"
    @Published var procrastinatingColor: Color = Color(red: 1.0, green: 0.6, blue: 0.0) // Orange
    @Published var defaultTasks: [WorkTask] = []
    
    private let workFoldersKey = "workFoldersData"
    private let procrastinatingKey = "procrastinatingSettings"
    private let defaultTasksKey = "defaultTasks"
    // See SessionManager.loadFailed — blocks overwriting folder data that exists but
    // failed to decode.
    private(set) var loadFailed = false
    
    init() {
        loadWorkFolders()
        loadProcrastinatingSettings()
        loadDefaultTasks()
    }
    
    private func loadWorkFolders() {
        if let data = UserDefaults.standard.data(forKey: workFoldersKey) {
            // Stored folder data exists. Decode it; if decoding fails, keep the raw
            // blob and block saves rather than clobbering it with the defaults below.
            do {
                workFolders = try JSONDecoder().decode([WorkFolder].self, from: data)
                return
            } catch {
                loadFailed = true
                print("⚠️ Failed to decode \(workFoldersKey): \(error). Folder data left untouched.")
                return
            }
        }
        // No stored data yet — seed the default folders.
        workFolders = [
                WorkFolder(
                    name: "Audit - Cantina",
                    color: Color(red: 1.0, green: 0.8, blue: 0.0), // Yellow
                    projects: [
                        WorkProject(name: "Security Review", color: Color(red: 1.0, green: 0.7, blue: 0.0), isDefault: true),
                        WorkProject(name: "Documentation", color: Color(red: 0.9, green: 0.6, blue: 0.0))
                    ]
                ),
                WorkFolder(
                    name: "Planning",
                    color: Color(red: 0.058, green: 0.647, blue: 0.914), // Blue
                    projects: [
                        WorkProject(name: "Sprint Planning", color: Color(red: 0.1, green: 0.6, blue: 0.9), isDefault: true),
                        WorkProject(name: "Architecture", color: Color(red: 0.0, green: 0.5, blue: 0.8))
                    ]
                ),
                WorkFolder(
                    name: "App",
                    color: Color(red: 0.518, green: 0.8, blue: 0.086), // Green
                    projects: [
                        WorkProject(name: "Feature Development", color: Color(red: 0.4, green: 0.8, blue: 0.1), isDefault: true),
                        WorkProject(name: "Bug Fixes", color: Color(red: 0.6, green: 0.7, blue: 0.0)),
                        WorkProject(name: "Testing", color: Color(red: 0.3, green: 0.9, blue: 0.2))
                    ]
                ),
                WorkFolder(
                    name: "Other",
                    color: Color(red: 0.6, green: 0.6, blue: 0.6), // Gray
                    projects: [
                        WorkProject(name: "Meetings", color: Color(red: 0.7, green: 0.7, blue: 0.7), isDefault: true),
                        WorkProject(name: "Research", color: Color(red: 0.5, green: 0.5, blue: 0.5))
                    ]
                )
            ]
        saveWorkFolders()
    }

    func saveWorkFolders() {
        guard !loadFailed else {
            print("⚠️ Skipping save: existing folder data failed to load and would be overwritten.")
            return
        }
        if let encoded = try? JSONEncoder().encode(workFolders) {
            UserDefaults.standard.set(encoded, forKey: workFoldersKey)
        }
    }
    
    private func loadProcrastinatingSettings() {
        if let data = UserDefaults.standard.data(forKey: procrastinatingKey),
           let settings = try? JSONDecoder().decode(ProcrastinatingSettings.self, from: data) {
            procrastinatingName = settings.name
            procrastinatingColor = Color(hex: settings.colorHex) ?? Color(red: 1.0, green: 0.6, blue: 0.0)
        }
    }
    
    func saveProcrastinatingSettings() {
        let settings = ProcrastinatingSettings(name: procrastinatingName, colorHex: procrastinatingColor.toHex())
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: procrastinatingKey)
        }
    }
    
    private func loadDefaultTasks() {
        if let data = UserDefaults.standard.data(forKey: defaultTasksKey),
           let decodedTasks = try? JSONDecoder().decode([WorkTask].self, from: data) {
            defaultTasks = decodedTasks
        } else {
            // Initialize with procrastinating task by default
            defaultTasks = [
                WorkTask(name: procrastinatingName, color: procrastinatingColor)
            ]
            saveDefaultTasks()
        }
    }
    
    func saveDefaultTasks() {
        if let encoded = try? JSONEncoder().encode(defaultTasks) {
            UserDefaults.standard.set(encoded, forKey: defaultTasksKey)
        }
    }
    
    func addDefaultTask() {
        let randomColor = Color(red: Double.random(in: 0...1), green: Double.random(in: 0...1), blue: Double.random(in: 0...1))
        let newTask = WorkTask(name: "New Task", color: randomColor)
        defaultTasks.append(newTask)
        saveDefaultTasks()
    }
    
    func updateDefaultTask(at index: Int, name: String, color: Color) {
        guard index < defaultTasks.count else { return }
        defaultTasks[index].name = name
        defaultTasks[index].color = color
        saveDefaultTasks()
    }
    
    func deleteDefaultTask(at index: Int) {
        guard index < defaultTasks.count else { return }
        defaultTasks.remove(at: index)
        saveDefaultTasks()
    }
    
    func addWorkFolder() {
        let randomColor = Color(red: Double.random(in: 0...1), green: Double.random(in: 0...1), blue: Double.random(in: 0...1))
        let newFolder = WorkFolder(
            name: "New Folder",
            color: randomColor,
            projects: [
                WorkProject(name: "Default Project", color: randomColor, isDefault: true)
            ]
        )
        workFolders.append(newFolder)
        saveWorkFolders()
    }
    
    func addProject(to folderIndex: Int, name: String, color: Color, isDefault: Bool = false) {
        guard folderIndex < workFolders.count else { return }
        
        // If setting as default, unset all other defaults in this folder
        if isDefault {
            for i in 0..<workFolders[folderIndex].projects.count {
                workFolders[folderIndex].projects[i].isDefault = false
            }
        }
        
        let newProject = WorkProject(name: name, color: color, isDefault: isDefault)
        workFolders[folderIndex].projects.append(newProject)
        saveWorkFolders()
    }
    
    func updateProject(folderIndex: Int, projectIndex: Int, name: String, color: Color, isDefault: Bool) {
        guard folderIndex < workFolders.count,
              projectIndex < workFolders[folderIndex].projects.count else { return }
        
        // If setting as default, unset all other defaults in this folder
        if isDefault {
            for i in 0..<workFolders[folderIndex].projects.count {
                if i != projectIndex {
                    workFolders[folderIndex].projects[i].isDefault = false
                }
            }
        }
        
        workFolders[folderIndex].projects[projectIndex].name = name
        workFolders[folderIndex].projects[projectIndex].color = color
        workFolders[folderIndex].projects[projectIndex].isDefault = isDefault
        saveWorkFolders()
    }
    
    func deleteProject(folderIndex: Int, projectIndex: Int) {
        guard folderIndex < workFolders.count,
              projectIndex < workFolders[folderIndex].projects.count else { return }
        
        workFolders[folderIndex].projects.remove(at: projectIndex)
        saveWorkFolders()
    }
    
    func getDefaultProject(for folderIndex: Int) -> WorkProject? {
        guard folderIndex < workFolders.count else { return nil }
        return workFolders[folderIndex].projects.first(where: { $0.isDefault })
    }
    
    func deleteWorkFolder(at index: Int) {
        guard index < workFolders.count else { return }
        workFolders.remove(at: index)
        saveWorkFolders()
    }
    
    func updateWorkFolder(at index: Int, name: String, color: Color) {
        guard index < workFolders.count else { return }
        workFolders[index].name = name
        workFolders[index].color = color
        saveWorkFolders()
    }
    
    // Project Task Management
    func addTaskToProject(folderIndex: Int, projectIndex: Int) {
        guard folderIndex < workFolders.count,
              projectIndex < workFolders[folderIndex].projects.count else { return }
        
        let projectColor = workFolders[folderIndex].projects[projectIndex].color
        let newTask = WorkTask(
            name: "New Task",
            color: Color(
                red: projectColor.components.red * 0.8,
                green: projectColor.components.green * 0.8,
                blue: projectColor.components.blue * 0.8
            )
        )
        workFolders[folderIndex].projects[projectIndex].tasks.append(newTask)
        saveWorkFolders()
    }
    
    func updateProjectTask(folderIndex: Int, projectIndex: Int, taskIndex: Int, name: String, color: Color) {
        guard folderIndex < workFolders.count,
              projectIndex < workFolders[folderIndex].projects.count,
              taskIndex < workFolders[folderIndex].projects[projectIndex].tasks.count else { return }
        
        workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].name = name
        workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].color = color
        saveWorkFolders()
    }
    
    func removeProjectTask(folderIndex: Int, projectIndex: Int, taskIndex: Int) {
        guard folderIndex < workFolders.count,
              projectIndex < workFolders[folderIndex].projects.count,
              taskIndex < workFolders[folderIndex].projects[projectIndex].tasks.count else { return }
        
        workFolders[folderIndex].projects[projectIndex].tasks.remove(at: taskIndex)
        saveWorkFolders()
    }
    
    func moveProjectTasks(folderIndex: Int, projectIndex: Int, from source: IndexSet, to destination: Int) {
        guard folderIndex < workFolders.count,
              projectIndex < workFolders[folderIndex].projects.count else { return }
        
        workFolders[folderIndex].projects[projectIndex].tasks.move(fromOffsets: source, toOffset: destination)
        saveWorkFolders()
    }
}

struct ProcrastinatingSettings: Codable {
    let name: String
    let colorHex: String
}