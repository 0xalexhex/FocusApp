import SwiftUI

struct ManualSessionView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @Binding var isPresented: Bool
    
    @State private var selectedDate: Date = Date()
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Date().addingTimeInterval(15 * 60)
    @State private var selectedFolder: String = ""
    @State private var selectedTask: String = ""
    @State private var sessionNotes: String = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    private var duration: Int {
        let interval = endDate.timeIntervalSince(startDate)
        return max(1, Int(interval / 60))
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Add Previous Session")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.white)
                
                VStack(alignment: .leading, spacing: 15) {
                    Text("Date")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.5))
                    
                    DatePicker("Select Date", selection: $selectedDate, displayedComponents: .date)
                        .datePickerStyle(CompactDatePickerStyle())
                        .labelsHidden()
                }
                
                VStack(alignment: .leading, spacing: 15) {
                    Text("Time Range")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.5))
                    
                    HStack {
                        VStack {
                            Text("Start Time")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            DatePicker("Start Time", selection: $startDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                        
                        Text("-")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        VStack {
                            Text("End Time")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            DatePicker("End Time", selection: $endDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                    
                    Text("Duration: \(duration) minutes")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // BEAUTIFUL FOLDER BUTTONS
                VStack(alignment: .leading, spacing: 15) {
                    Text("Work Folder")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.5))
                    
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(workFolderManager.workFolders) { folder in
                            Button(action: { 
                                selectedFolder = folder.name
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
                
                // BEAUTIFUL TASK BUTTONS
                if !selectedFolder.isEmpty {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("Task")
                            .font(.system(size: 13))
                            .foregroundColor(Color(white: 0.5))
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(sessionManager.categories) { category in
                                Button(action: { 
                                    selectedTask = category.name
                                }) {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(category.color)
                                            .frame(width: 16, height: 16)
                                        
                                        Text(category.name)
                                            .font(.system(size: 14))
                                            .lineLimit(1)
                                        
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(selectedTask == category.name ? category.color.opacity(0.2) : Color(white: 0.05))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(selectedTask == category.name ? category.color : Color(white: 0.15), lineWidth: 1)
                                            )
                                    )
                                    .foregroundColor(selectedTask == category.name ? .white : Color(white: 0.7))
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            
                            // Add procrastinating task button
                            Button(action: { 
                                selectedTask = workFolderManager.procrastinatingName
                            }) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(workFolderManager.procrastinatingColor)
                                        .frame(width: 16, height: 16)
                                    
                                    Text(workFolderManager.procrastinatingName)
                                        .font(.system(size: 14))
                                        .lineLimit(1)
                                    
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selectedTask == workFolderManager.procrastinatingName ? workFolderManager.procrastinatingColor.opacity(0.2) : Color(white: 0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(selectedTask == workFolderManager.procrastinatingName ? workFolderManager.procrastinatingColor : Color(white: 0.15), lineWidth: 1)
                                        )
                                )
                                .foregroundColor(selectedTask == workFolderManager.procrastinatingName ? .white : Color(white: 0.7))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
                
                VStack(alignment: .leading, spacing: 15) {
                    Text("Notes")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.5))
                    
                    TextEditor(text: $sessionNotes)
                        .font(.system(size: 15))
                        .foregroundColor(.white)
                        .scrollContentBackground(.hidden)
                        .frame(height: 100)
                        .padding(10)
                        .background(Color(red: 0.039, green: 0.039, blue: 0.039))
                        .cornerRadius(8)
                }
                
                HStack(spacing: 15) {
                    Button("Cancel") {
                        isPresented = false
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    
                    Button("Save Session") {
                        saveSession()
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
    }
    
    private func saveSession() {
        guard !selectedFolder.isEmpty else {
            alertMessage = "Please select a work folder"
            showingAlert = true
            return
        }
        
        guard !selectedTask.isEmpty else {
            alertMessage = "Please select a task"
            showingAlert = true
            return
        }
        
        guard duration > 0 else {
            alertMessage = "Invalid time range"
            showingAlert = true
            return
        }
        
        let description = sessionNotes.isEmpty ? "[\(selectedFolder)]" : "[\(selectedFolder)] \(sessionNotes)"

        // Build the category from the selected task so the session actually carries
        // its attribution (otherwise it logs as an empty/uncategorized block).
        var categories: [String: CategoryData] = [:]
        var totalCount = 0
        if !selectedTask.isEmpty {
            let color = colorForSelectedTask()
            categories[selectedTask] = CategoryData(
                color: color.toHex(),
                count: 1,
                categoryName: selectedTask
            )
            totalCount = 1
        }

        let session = Session(
            date: selectedDate,
            timestamp: startDate,
            description: description,
            categories: categories,
            totalCount: totalCount,
            duration: duration
        )

        sessionManager.addSession(session)
        isPresented = false
    }

    /// Resolve the color of the chosen task name from the category list / procrastinating.
    private func colorForSelectedTask() -> Color {
        if selectedTask == workFolderManager.procrastinatingName {
            return workFolderManager.procrastinatingColor
        }
        return sessionManager.categories.first(where: { $0.name == selectedTask })?.color ?? .blue
    }
}