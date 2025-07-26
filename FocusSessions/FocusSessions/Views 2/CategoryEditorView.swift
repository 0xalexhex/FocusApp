import SwiftUI

// Dummy CategoryEditorView for compatibility
struct CategoryEditorView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    
    var body: some View {
        WorkFolderEditorView(workFolderManager: workFolderManager)
    }
}

// Old category editor - no longer used
/*
struct OldCategoryEditorView: View {
    @ObservedObject var sessionManager: SessionManager
    @Environment(\.dismiss) var dismiss
    @State private var editingCategories: [Category] = []
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Edit Categories")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button("Done") {
                    saveChanges()
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding()
            
            Divider()
            
            // Category list
            ScrollView {
                VStack(spacing: 15) {
                    ForEach(editingCategories.indices, id: \.self) { index in
                        CategoryEditRow(
                            category: $editingCategories[index],
                            onDelete: {
                                if editingCategories.count > 1 {
                                    editingCategories.remove(at: index)
                                }
                            }
                        )
                    }
                    
                    Button(action: addCategory) {
                        Label("Add New Category", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(AddButtonStyle())
                }
                .padding()
            }
        }
        .frame(width: 500, height: 400)
        .background(Color.platformWindowBackground)
        .onAppear {
            editingCategories = sessionManager.categories
        }
    }
    
    private func addCategory() {
        let newCategory = Category(
            id: "custom-\(Date().timeIntervalSince1970)",
            name: "New Category",
            color: Color(
                red: Double.random(in: 0...1),
                green: Double.random(in: 0...1),
                blue: Double.random(in: 0...1)
            )
        )
        editingCategories.append(newCategory)
    }
    
    private func saveChanges() {
        sessionManager.categories = editingCategories
        sessionManager.saveCategories()
    }
}

struct CategoryEditRow: View {
    @Binding var category: Category
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            ColorPicker("", selection: $category.color)
                .labelsHidden()
                .frame(width: 40)
            
            TextField("Category Name", text: $category.name)
                .textFieldStyle(RoundedBorderTextFieldStyle())
            
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .foregroundColor(.red)
            }
            .buttonStyle(PlainButtonStyle())
            .help("Delete category")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.platformControlBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
        )
    }
}

struct AddButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 12)
            .foregroundColor(.green)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.green.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.green.opacity(0.3), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}
*/

// Work Folder Editor View
struct WorkFolderEditorView: View {
    @ObservedObject var workFolderManager: WorkFolderManager
    @Environment(\.dismiss) private var dismiss
    @State private var editingFolderIndex: Int? = nil
    @State private var editingTaskIndex: Int? = nil
    @State private var editingProjectIndex: Int? = nil
    @State private var tempFolderName = ""
    @State private var tempTaskName = ""
    @State private var tempProjectName = ""
    @State private var editingDefaultTaskIndex: Int? = nil
    @State private var tempDefaultTaskName = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Edit Work Folders")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(white: 0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                
                Spacer()
                
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(Color(white: 0.4))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
                .focusable(false)
                #if os(macOS)
                .onHover { hovering in
                    if hovering {
                        NSCursor.pointingHand.push()
                    } else {
                        NSCursor.pop()
                    }
                }
                #endif
            }
            .padding(30)
            
            // Content
            ScrollView {
                VStack(spacing: 24) {
                    // Default Tasks Settings  
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Default Tasks")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            Text("Always included in every folder")
                                .font(.system(size: 12))
                                .foregroundColor(Color(white: 0.5))
                        }
                        
                        // Default tasks list with add/remove
                        VStack(spacing: 8) {
                            ForEach(workFolderManager.defaultTasks.indices, id: \.self) { index in
                                HStack {
                                    ColorPicker("", selection: Binding(
                                        get: { workFolderManager.defaultTasks[index].color },
                                        set: { newColor in
                                            workFolderManager.updateDefaultTask(at: index, name: workFolderManager.defaultTasks[index].name, color: newColor)
                                        }
                                    ))
                                    .labelsHidden()
                                    .frame(width: 30, height: 25)
                                    
                                    if editingDefaultTaskIndex == index {
                                        TextField("Task name", text: $tempDefaultTaskName, onCommit: {
                                            workFolderManager.updateDefaultTask(at: index, name: tempDefaultTaskName, color: workFolderManager.defaultTasks[index].color)
                                            editingDefaultTaskIndex = nil
                                        })
                                        .textFieldStyle(PlainTextFieldStyle())
                                        .font(.system(size: 14))
                                        .foregroundColor(.white)
                                        .padding(6)
                                        .background(Color(white: 0.2))
                                        .cornerRadius(6)
                                    } else {
                                        Text(workFolderManager.defaultTasks[index].name)
                                            .font(.system(size: 14))
                                            .foregroundColor(Color(white: 0.8))
                                            .onTapGesture {
                                                tempDefaultTaskName = workFolderManager.defaultTasks[index].name
                                                editingDefaultTaskIndex = index
                                                editingFolderIndex = nil
                                                editingTaskIndex = nil
                                                editingProjectIndex = nil
                                            }
                                    }
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        workFolderManager.deleteDefaultTask(at: index)
                                    }) {
                                        Image(systemName: "minus.circle.fill")
                                            .font(.system(size: 16))
                                            .foregroundColor(Color(red: 0.8, green: 0.3, blue: 0.3))
                                            .opacity(0.8)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(Color(white: 0.1))
                                .cornerRadius(8)
                            }
                            
                            // Add new task button
                            Button(action: {
                                workFolderManager.addDefaultTask()
                            }) {
                                HStack {
                                    Image(systemName: "plus.circle")
                                        .font(.system(size: 14))
                                    Text("Add Default Task")
                                        .font(.system(size: 14))
                                }
                                .foregroundColor(.blue)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.blue.opacity(0.3), lineWidth: 1)
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(24)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color(white: 0.133), lineWidth: 1)
                            )
                    )
                    ForEach(workFolderManager.workFolders.indices, id: \.self) { folderIndex in
                        VStack(alignment: .leading, spacing: 18) {
                            // Folder header
                            HStack(spacing: 12) {
                                ColorPicker("", selection: Binding(
                                    get: { workFolderManager.workFolders[folderIndex].color },
                                    set: { newColor in
                                        workFolderManager.updateWorkFolder(at: folderIndex, name: workFolderManager.workFolders[folderIndex].name, color: newColor)
                                    }
                                ))
                                .labelsHidden()
                                .frame(width: 30, height: 25)
                                
                                if editingFolderIndex == folderIndex && editingProjectIndex == nil && editingTaskIndex == nil {
                                    TextField("Folder name", text: $tempFolderName, onCommit: {
                                        workFolderManager.workFolders[folderIndex].name = tempFolderName
                                        workFolderManager.saveWorkFolders()
                                        editingFolderIndex = nil
                                    })
                                    .textFieldStyle(PlainTextFieldStyle())
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(8)
                                    .background(Color(white: 0.2))
                                    .cornerRadius(6)
                                } else {
                                    Text(workFolderManager.workFolders[folderIndex].name)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundColor(.white)
                                        .onTapGesture {
                                            tempFolderName = workFolderManager.workFolders[folderIndex].name
                                            editingFolderIndex = folderIndex
                                            editingTaskIndex = nil
                                            editingProjectIndex = nil
                                            editingDefaultTaskIndex = nil
                                        }
                                }
                                
                                Spacer()
                                
                                Button(action: {
                                    workFolderManager.deleteWorkFolder(at: folderIndex)
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 16))
                                        .foregroundColor(Color(red: 0.9, green: 0.4, blue: 0.4))
                                        .opacity(0.8)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .focusable(false)
                            }
                            
                            // Projects Section
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Projects/Jobs")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(Color(white: 0.7))
                                    .padding(.top, 8)
                                
                                ForEach(Array(safeProjectIndices(folderIndex: folderIndex)), id: \.self) { projectIndex in
                                    HStack(spacing: 10) {
                                        ColorPicker("", selection: Binding(
                                            get: { 
                                                return safeGetProjectColor(folderIndex: folderIndex, projectIndex: projectIndex)
                                            },
                                            set: { newColor in
                                                safeUpdateProjectColor(folderIndex: folderIndex, projectIndex: projectIndex, color: newColor)
                                            }
                                        ))
                                        .labelsHidden()
                                        .frame(width: 25, height: 20)
                                        
                                        if editingProjectIndex == projectIndex && editingFolderIndex == folderIndex && editingTaskIndex == nil {
                                            TextField("Project name", text: $tempProjectName, onCommit: {
                                                safeUpdateProjectName(folderIndex: folderIndex, projectIndex: projectIndex, name: tempProjectName)
                                                editingProjectIndex = nil
                                            })
                                            .textFieldStyle(PlainTextFieldStyle())
                                            .font(.system(size: 13))
                                            .foregroundColor(.white)
                                            .padding(5)
                                            .background(Color(white: 0.2))
                                            .cornerRadius(4)
                                        } else {
                                            Text(safeGetProjectName(folderIndex: folderIndex, projectIndex: projectIndex))
                                                .font(.system(size: 13))
                                                .foregroundColor(Color(white: 0.85))
                                                .onTapGesture {
                                                    tempProjectName = safeGetProjectName(folderIndex: folderIndex, projectIndex: projectIndex)
                                                    editingFolderIndex = folderIndex
                                                    editingProjectIndex = projectIndex
                                                    editingTaskIndex = nil
                                                    editingDefaultTaskIndex = nil
                                                }
                                        }
                                        
                                        Spacer()
                                        
                                        // Default toggle
                                        Button(action: {
                                            safeToggleProjectDefault(folderIndex: folderIndex, projectIndex: projectIndex)
                                        }) {
                                            Image(systemName: safeGetProjectIsDefault(folderIndex: folderIndex, projectIndex: projectIndex) ? "star.fill" : "star")
                                                .font(.system(size: 14))
                                                .foregroundColor(safeGetProjectIsDefault(folderIndex: folderIndex, projectIndex: projectIndex) ? .yellow : Color(white: 0.4))
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                        .help("Set as default project")
                                        
                                        Button(action: {
                                            workFolderManager.deleteProject(folderIndex: folderIndex, projectIndex: projectIndex)
                                        }) {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.system(size: 16))
                                                .foregroundColor(Color(red: 0.8, green: 0.3, blue: 0.3))
                                                .opacity(0.8)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                    }
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 4)
                                }
                                
                                Button(action: {
                                    let randomColor = Color(
                                        red: Double.random(in: 0.3...0.9),
                                        green: Double.random(in: 0.3...0.9),
                                        blue: Double.random(in: 0.3...0.9)
                                    )
                                    workFolderManager.addProject(
                                        to: folderIndex,
                                        name: "New Project",
                                        color: randomColor,
                                        isDefault: workFolderManager.workFolders[folderIndex].projects.isEmpty
                                    )
                                }) {
                                    HStack {
                                        Image(systemName: "plus.circle")
                                            .font(.system(size: 12))
                                        Text("Add Project")
                                            .font(.system(size: 12))
                                    }
                                    .foregroundColor(Color(white: 0.6))
                                    .padding(.vertical, 4)
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(.leading, 20)
                            }
                            
                            // Show tasks for each project
                            ForEach(workFolderManager.workFolders[folderIndex].projects.indices, id: \.self) { projectIndex in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Tasks for \(workFolderManager.workFolders[folderIndex].projects[projectIndex].name)")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(Color(white: 0.6))
                                        .padding(.top, 10)
                                    
                                    ForEach(Array(safeTaskIndices(folderIndex: folderIndex, projectIndex: projectIndex)), id: \.self) { taskIndex in
                                        HStack(spacing: 10) {
                                            ColorPicker("", selection: Binding(
                                                get: { 
                                                    return safeGetTaskColor(folderIndex: folderIndex, projectIndex: projectIndex, taskIndex: taskIndex)
                                                },
                                                set: { newColor in
                                                    safeUpdateTaskColor(folderIndex: folderIndex, projectIndex: projectIndex, taskIndex: taskIndex, color: newColor)
                                                }
                                            ))
                                            .labelsHidden()
                                            .frame(width: 25, height: 20)
                                            
                                            if editingTaskIndex == taskIndex && editingProjectIndex == projectIndex && editingFolderIndex == folderIndex {
                                                TextField("Task name", text: $tempTaskName, onCommit: {
                                                    if folderIndex < workFolderManager.workFolders.count,
                                                       projectIndex < workFolderManager.workFolders[folderIndex].projects.count,
                                                       taskIndex < workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.count {
                                                        workFolderManager.updateProjectTask(
                                                            folderIndex: folderIndex,
                                                            projectIndex: projectIndex,
                                                            taskIndex: taskIndex,
                                                            name: tempTaskName,
                                                            color: workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].color
                                                        )
                                                    }
                                                    editingTaskIndex = nil
                                                })
                                                .textFieldStyle(PlainTextFieldStyle())
                                                .font(.system(size: 12))
                                                .foregroundColor(.white)
                                                .padding(5)
                                                .background(Color(white: 0.2))
                                                .cornerRadius(4)
                                            } else {
                                                Text(folderIndex < workFolderManager.workFolders.count &&
                                                     projectIndex < workFolderManager.workFolders[folderIndex].projects.count &&
                                                     taskIndex < workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.count 
                                                     ? workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].name 
                                                     : "")
                                                    .font(.system(size: 12))
                                                    .foregroundColor(Color(white: 0.8))
                                                    .onTapGesture {
                                                        if folderIndex < workFolderManager.workFolders.count,
                                                           projectIndex < workFolderManager.workFolders[folderIndex].projects.count,
                                                           taskIndex < workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.count {
                                                            tempTaskName = workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].name
                                                            editingFolderIndex = folderIndex
                                                            editingProjectIndex = projectIndex
                                                            editingTaskIndex = taskIndex
                                                            editingDefaultTaskIndex = nil
                                                        }
                                                    }
                                            }
                                            
                                            Spacer()
                                            
                                            Button(action: {
                                                if folderIndex < workFolderManager.workFolders.count,
                                                   projectIndex < workFolderManager.workFolders[folderIndex].projects.count,
                                                   taskIndex < workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.count {
                                                    workFolderManager.removeProjectTask(
                                                        folderIndex: folderIndex,
                                                        projectIndex: projectIndex,
                                                        taskIndex: taskIndex
                                                    )
                                                }
                                            }) {
                                                Image(systemName: "minus.circle.fill")
                                                    .font(.system(size: 16))
                                                    .foregroundColor(Color(red: 0.8, green: 0.3, blue: 0.3))
                                                    .opacity(0.8)
                                            }
                                            .buttonStyle(PlainButtonStyle())
                                        }
                                        .padding(.horizontal, 30)
                                        .padding(.vertical, 3)
                                    }
                                    
                                    Button(action: {
                                        workFolderManager.addTaskToProject(
                                            folderIndex: folderIndex,
                                            projectIndex: projectIndex
                                        )
                                    }) {
                                        HStack {
                                            Image(systemName: "plus.circle")
                                                .font(.system(size: 11))
                                            Text("Add Task")
                                                .font(.system(size: 11))
                                        }
                                        .foregroundColor(Color(white: 0.5))
                                        .padding(.vertical, 3)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                    .padding(.leading, 30)
                                }
                            }
                        }
                        .padding(24)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color(white: 0.133), lineWidth: 1)
                                )
                        )
                    }
                    
                    // Add folder button
                    Button(action: {
                        workFolderManager.addWorkFolder()
                    }) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20))
                            Text("Add New Work Folder")
                                .font(.system(size: 16, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color(white: 0.2))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color(white: 0.3), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
        }
        .frame(width: 600, height: 700)
        .background(Color(red: 0.039, green: 0.039, blue: 0.039))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(white: 0.133), lineWidth: 1)
        )
    }
    
    private func safeTaskIndices(folderIndex: Int, projectIndex: Int) -> Range<Int> {
        guard folderIndex < workFolderManager.workFolders.count else { return 0..<0 }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return 0..<0 }
        return workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.indices
    }
    
    private func safeGetTaskColor(folderIndex: Int, projectIndex: Int, taskIndex: Int) -> Color {
        guard folderIndex < workFolderManager.workFolders.count else { return .gray }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return .gray }
        guard taskIndex < workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.count else { return .gray }
        return workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].color
    }
    
    private func safeUpdateTaskColor(folderIndex: Int, projectIndex: Int, taskIndex: Int, color: Color) {
        guard folderIndex < workFolderManager.workFolders.count else { return }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return }
        guard taskIndex < workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks.count else { return }
        
        let taskName = workFolderManager.workFolders[folderIndex].projects[projectIndex].tasks[taskIndex].name
        workFolderManager.updateProjectTask(
            folderIndex: folderIndex,
            projectIndex: projectIndex,
            taskIndex: taskIndex,
            name: taskName,
            color: color
        )
    }
    
    // Safe helper functions for project access
    private func safeProjectIndices(folderIndex: Int) -> Range<Int> {
        guard folderIndex < workFolderManager.workFolders.count else { return 0..<0 }
        return workFolderManager.workFolders[folderIndex].projects.indices
    }
    
    private func safeGetProjectColor(folderIndex: Int, projectIndex: Int) -> Color {
        guard folderIndex < workFolderManager.workFolders.count else { return .gray }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return .gray }
        return workFolderManager.workFolders[folderIndex].projects[projectIndex].color
    }
    
    private func safeUpdateProjectColor(folderIndex: Int, projectIndex: Int, color: Color) {
        guard folderIndex < workFolderManager.workFolders.count else { return }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return }
        
        let project = workFolderManager.workFolders[folderIndex].projects[projectIndex]
        workFolderManager.updateProject(
            folderIndex: folderIndex,
            projectIndex: projectIndex,
            name: project.name,
            color: color,
            isDefault: project.isDefault
        )
    }
    
    private func safeGetProjectName(folderIndex: Int, projectIndex: Int) -> String {
        guard folderIndex < workFolderManager.workFolders.count else { return "" }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return "" }
        return workFolderManager.workFolders[folderIndex].projects[projectIndex].name
    }
    
    private func safeGetProjectIsDefault(folderIndex: Int, projectIndex: Int) -> Bool {
        guard folderIndex < workFolderManager.workFolders.count else { return false }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return false }
        return workFolderManager.workFolders[folderIndex].projects[projectIndex].isDefault
    }
    
    private func safeUpdateProjectName(folderIndex: Int, projectIndex: Int, name: String) {
        guard folderIndex < workFolderManager.workFolders.count else { return }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return }
        
        let project = workFolderManager.workFolders[folderIndex].projects[projectIndex]
        workFolderManager.updateProject(
            folderIndex: folderIndex,
            projectIndex: projectIndex,
            name: name,
            color: project.color,
            isDefault: project.isDefault
        )
    }
    
    private func safeToggleProjectDefault(folderIndex: Int, projectIndex: Int) {
        guard folderIndex < workFolderManager.workFolders.count else { return }
        guard projectIndex < workFolderManager.workFolders[folderIndex].projects.count else { return }
        
        let project = workFolderManager.workFolders[folderIndex].projects[projectIndex]
        workFolderManager.updateProject(
            folderIndex: folderIndex,
            projectIndex: projectIndex,
            name: project.name,
            color: project.color,
            isDefault: !project.isDefault
        )
    }
}