import SwiftUI

struct SessionEditView2: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    // Edit a COPY identified by id, not a live array-subscript binding — deleting or
    // reordering the sessions array would otherwise leave a stale index and crash.
    @State var session: Session
    @Binding var isPresented: Bool
    
    @State private var selectedCategories: [String: Int] = [:]
    @State private var sessionNotes: String = ""
    @State private var selectedFolder: String = ""
    @State private var selectedProject: String = ""
    @State private var selectedTask: String = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var showingDeleteAlert = false
    @State private var showingWorkFolderEditor = false
    
    init(sessionManager: SessionManager, workFolderManager: WorkFolderManager, session: Session, isPresented: Binding<Bool>) {
        self.sessionManager = sessionManager
        self.workFolderManager = workFolderManager
        self._session = State(initialValue: session)
        self._isPresented = isPresented

        // Parse folder, project from description
        let description = session.description
        let folder: String
        let project: String
        let actualDescription: String
        
        if description.hasPrefix("[") && description.contains("]") {
            let components = description.components(separatedBy: "] ")
            let bracketContent = String(components[0].dropFirst())
            actualDescription = components.count > 1 ? components[1] : ""
            
            if bracketContent.contains(" - ") {
                let folderProjectComponents = bracketContent.components(separatedBy: " - ")
                folder = folderProjectComponents[0]
                project = folderProjectComponents.count > 1 ? folderProjectComponents[1] : ""
            } else {
                folder = bracketContent
                project = ""
            }
        } else {
            folder = ""
            project = ""
            actualDescription = description
        }
        
        _selectedFolder = State(initialValue: folder)
        _selectedProject = State(initialValue: project)
        _selectedTask = State(initialValue: "")
        _sessionNotes = State(initialValue: actualDescription)
        
        // Convert CategoryData to simple Int counts
        var categories: [String: Int] = [:]
        for (key, value) in session.categories {
            categories[key] = value.count
        }
        _selectedCategories = State(initialValue: categories)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Edit Session 📝")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.white)
                
                Text("Session Details")
                    .font(.system(size: 13))
                    .foregroundColor(Color(white: 0.5))
                
                VStack(alignment: .leading, spacing: 10) {
                    if !selectedFolder.isEmpty {
                        Text("Selected folder: \(selectedFolder)")
                            .font(.system(size: 14))
                            .foregroundColor(.white)
                    }
                    
                    if !selectedProject.isEmpty {
                        Text("Selected project: \(selectedProject)")
                            .font(.system(size: 14))
                            .foregroundColor(.white)
                    }
                    
                    if !selectedTask.isEmpty {
                        Text("Selected task: \(selectedTask)")
                            .font(.system(size: 14))
                            .foregroundColor(.white)
                    }
                }
                
                VStack(alignment: .leading, spacing: 10) {
                    Text("What did you accomplish?")
                        .font(.system(size: 13))
                        .foregroundColor(Color(white: 0.4))
                    
                    TextEditor(text: $sessionNotes)
                        .font(.system(size: 15))
                        .foregroundColor(.white)
                        .scrollContentBackground(.hidden)
                        .frame(height: 100)
                        .padding(15)
                        .background(Color(red: 0.039, green: 0.039, blue: 0.039))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(white: 0.133), lineWidth: 1)
                        )
                }
                
                HStack(spacing: 15) {
                    Button("Delete") {
                        showingDeleteAlert = true
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .foregroundColor(.red)
                    
                    Spacer()
                    
                    Button("Cancel") {
                        isPresented = false
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    
                    Button("Save Changes") {
                        saveChanges()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(30)
        }
        .background(Color(red: 0.067, green: 0.067, blue: 0.067))
        .alert(isPresented: $showingDeleteAlert) {
            Alert(
                title: Text("Delete Session"),
                message: Text("Are you sure you want to delete this session? This action cannot be undone."),
                primaryButton: .destructive(Text("Delete")) {
                    deleteSession()
                },
                secondaryButton: .cancel()
            )
        }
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
    }
    
    private func saveChanges() {
        let description: String
        if !selectedProject.isEmpty {
            description = sessionNotes.isEmpty ? "[\(selectedFolder) - \(selectedProject)]" : "[\(selectedFolder) - \(selectedProject)] \(sessionNotes)"
        } else {
            description = sessionNotes.isEmpty ? "[\(selectedFolder)]" : "[\(selectedFolder)] \(sessionNotes)"
        }
        
        session.description = description
        // Write the edited copy back by id (no stale-index binding).
        if let index = sessionManager.sessions.firstIndex(where: { $0.id == session.id }) {
            sessionManager.sessions[index] = session
            sessionManager.saveSessions()
        }
        isPresented = false
    }
    
    private func deleteSession() {
        if let index = sessionManager.sessions.firstIndex(where: { $0.id == session.id }) {
            sessionManager.sessions.remove(at: index)
            sessionManager.saveSessions()
        }
        isPresented = false
    }
}