import SwiftUI

struct SessionHistoryView: View {
    @ObservedObject var sessionManager: SessionManager
    @State private var selectedDate = Date()
    @State private var showingExportAlert = false
    
    private var selectedDateSessions: [Session] {
        sessionManager.sessions.filter {
            Calendar.current.isDate($0.timestamp, inSameDayAs: selectedDate)
        }
    }
    
    var body: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                Text("Session History")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Spacer()
                
                DatePicker("", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(CompactDatePickerStyle())
                
                Button(action: exportSessions) {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(ExportButtonStyle())
            }
            
            // Timeline for selected date
            if !selectedDateSessions.isEmpty {
                DayTimelineView(sessions: selectedDateSessions, sessionManager: sessionManager)
                    .frame(height: 80)
            }
            
            // Session list
            ScrollView {
                LazyVStack(spacing: 12) {
                    if selectedDateSessions.isEmpty {
                        Text("No sessions on this date")
                            .foregroundColor(.secondary)
                            .padding(.top, 50)
                    } else {
                        ForEach(selectedDateSessions) { session in
                            SessionRow(session: session, sessionManager: sessionManager)
                        }
                    }
                }
                .padding(.vertical)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.platformControlBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
        )
        .alert(isPresented: $showingExportAlert) {
            Alert(
                title: Text("Export Successful"),
                message: Text("Sessions exported to FocusSessions_Export.csv on your Desktop"),
                dismissButton: .default(Text("OK"))
            )
        }
    }
    
    private func exportSessions() {
        let csv = sessionManager.exportToCSV()
        let filename = "FocusSessions_Export_\(Date().timeIntervalSince1970).csv"
        
        if let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first {
            let fileURL = desktopURL.appendingPathComponent(filename)
            
            do {
                try csv.write(to: fileURL, atomically: true, encoding: .utf8)
                showingExportAlert = true
            } catch {
                print("Error exporting: \(error)")
            }
        }
    }
}

struct DayTimelineView: View {
    let sessions: [Session]
    let sessionManager: SessionManager
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.platformTextBackground)
                
                // Hour markers
                ForEach(Array(stride(from: 0, through: 24, by: 6)), id: \.self) { hour in
                    let x = CGFloat(hour) / 24.0 * geometry.size.width
                    
                    VStack(spacing: 4) {
                        Rectangle()
                            .fill(Color.gray.opacity(0.2))
                            .frame(width: 1, height: geometry.size.height)
                        
                        Text(formatHour(hour))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .offset(y: geometry.size.height / 2 + 20)
                    }
                    .position(x: x, y: geometry.size.height / 2)
                }
                
                // Session blocks
                ForEach(sessions) { session in
                    if let position = calculatePosition(for: session, in: geometry.size) {
                        SessionTimelineBlock(session: session, sessionManager: sessionManager)
                            .frame(width: position.width, height: 40)
                            .position(x: position.x, y: geometry.size.height / 2)
                    }
                }
            }
        }
        .padding(.bottom, 30) // Space for hour labels
    }
    
    private func calculatePosition(for session: Session, in size: CGSize) -> (x: CGFloat, width: CGFloat)? {
        let hour = Calendar.current.component(.hour, from: session.timestamp)
        let minute = Calendar.current.component(.minute, from: session.timestamp)
        
        let totalMinutes = hour * 60 + minute
        let x = (CGFloat(totalMinutes) / (24.0 * 60.0)) * size.width
        let width = (15.0 / (24.0 * 60.0)) * size.width
        
        return (x: x + width / 2, width: width)
    }
    
    private func formatHour(_ hour: Int) -> String {
        if hour == 0 || hour == 24 {
            return "12 AM"
        } else if hour < 12 {
            return "\(hour) AM"
        } else if hour == 12 {
            return "12 PM"
        } else {
            return "\(hour - 12) PM"
        }
    }
}

struct SessionTimelineBlock: View {
    let session: Session
    let sessionManager: SessionManager
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(sortedCategories, id: \.key) { category in
                if let width = width(for: category.key) {
                    Rectangle()
                        .fill(Color(hex: category.value.color) ?? .blue)
                        .frame(width: width)
                }
            }
        }
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        )
        .help("\(session.formattedTime): \(session.description)")
    }
    
    private var sortedCategories: [(key: String, value: CategoryData)] {
        session.categories.sorted { $0.key < $1.key }
    }
    
    private func width(for category: String) -> CGFloat? {
        guard session.totalCount > 0 else { return nil }
        guard let data = session.categories[category] else { return nil }
        return CGFloat(data.count) / CGFloat(session.totalCount)
    }
}

struct SessionRow: View {
    let session: Session
    let sessionManager: SessionManager
    
    var body: some View {
        HStack(spacing: 20) {
            // Time info
            VStack(alignment: .leading, spacing: 4) {
                Text(session.formattedDate)
                    .font(.caption)
                    .fontWeight(.medium)
                
                Text(session.formattedTime)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(width: 80, alignment: .leading)
            
            // Category indicators
            HStack(spacing: 2) {
                ForEach(sortedCategories, id: \.key) { category in
                    if let percentage = percentage(for: category.key) {
                        Rectangle()
                            .fill(Color(hex: category.value.color) ?? .blue)
                            .frame(width: 4, height: 30)
                            .cornerRadius(2)
                            .help("\(category.value.displayName(fallback: categoryName(for: category.key), key: category.key)): \(Int(percentage))%")
                    }
                }
            }
            .frame(width: 40)
            
            // Description
            Text(session.description)
                .font(.body)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.platformTextBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                )
        )
    }
    
    private var sortedCategories: [(key: String, value: CategoryData)] {
        session.categories.sorted { $0.key < $1.key }
    }
    
    private func percentage(for category: String) -> Double? {
        guard session.totalCount > 0 else { return nil }
        guard let data = session.categories[category] else { return nil }
        return (Double(data.count) / Double(session.totalCount)) * 100
    }
    
    private func categoryName(for categoryId: String) -> String {
        sessionManager.categories.first(where: { $0.id == categoryId })?.name ?? categoryId
    }
}

struct ExportButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.green.opacity(0.1))
            .foregroundColor(.green)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.green.opacity(0.3), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}