import SwiftUI
import UniformTypeIdentifiers

struct ImportExportView: View {
    @ObservedObject var sessionManager: SessionManager
    @Environment(\.dismiss) var dismiss
    @State private var alertMessage = ""
    @State private var showingAlert = false
    @State private var showingImportConfirmation = false
    @State private var pendingImportURL: URL?
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Import/Export Analytics")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(white: 0.6)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                
                Spacer()
                
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .focusable(false)
            }
            .padding(30)
            .padding(.bottom, -10)
            
            VStack(spacing: 30) {
            // Export Section
            VStack(alignment: .leading, spacing: 15) {
                Text("Export Analytics")
                    .font(.headline)
                
                Text("Export your focus session data to a CSV file for Excel.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Button(action: { exportToCSV() }) {
                    Label("Export to CSV", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .focusable(false)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.platformControlBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                    )
            )
            
            // Import Section
            VStack(alignment: .leading, spacing: 15) {
                Text("Import Sessions")
                    .font(.headline)
                
                Text("Import session data from a previously exported CSV file.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Button(action: { importFromCSV() }) {
                    Label("Import from CSV", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryButtonStyle())
                .focusable(false)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.platformControlBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                    )
            )
            
            Spacer()
            }
        }
        .padding(.horizontal, 30)
        .padding(.bottom, 30)
        .frame(width: 500, height: 450)
        .alert(isPresented: $showingAlert) {
            Alert(
                title: Text("Export/Import"),
                message: Text(alertMessage),
                dismissButton: .default(Text("OK"))
            )
        }
        .alert("Warning: Import will overwrite data", isPresented: $showingImportConfirmation) {
            Button("Cancel", role: .cancel) {
                pendingImportURL = nil
            }
            Button("Import and Overwrite", role: .destructive) {
                if let url = pendingImportURL {
                    performImport(from: url)
                }
            }
        } message: {
            Text("This will replace ALL existing sessions with the imported data. This action cannot be undone.")
        }
    }
    
    private func exportToCSV() {
        #if os(macOS)
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.commaSeparatedText]
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        savePanel.nameFieldStringValue = "focus_analytics_\(dateFormatter.string(from: Date())).csv"
        
        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                do {
                    let csvContent = generateCSVContent()
                    try csvContent.write(to: url, atomically: true, encoding: .utf8)
                    
                    alertMessage = "Analytics exported successfully! You can open the file in Excel."
                    showingAlert = true
                } catch {
                    alertMessage = "Export failed: \(error.localizedDescription)"
                    showingAlert = true
                }
            }
        }
        #else
        // iOS export (share sheet) not implemented in this port; stubbed.
        alertMessage = "Export is available on the Mac app."
        showingAlert = true
        #endif
    }

    /// Resolve a session's category key to its best display name (stored name first).
    private func categoryName(forKey key: String, data: CategoryData) -> String {
        data.displayName(
            fallback: sessionManager.categories.first(where: { $0.id == key })?.name,
            key: key
        )
    }

    /// Minutes a category accounts for within a single session, using the session's
    /// real duration and proportion. Returns 0 for malformed sessions (totalCount 0).
    private func minutes(for data: CategoryData, in session: Session) -> Double {
        guard session.totalCount > 0 else { return 0 }
        return Double(session.duration) * Double(data.count) / Double(session.totalCount)
    }

    private func generateCSVContent() -> String {
        let allSessions = sessionManager.sessions
        var csv = ""

        // Title
        csv += "Focus Sessions Analytics Export\n"
        csv += "Generated on: \(DateFormatter.localizedString(from: Date(), dateStyle: .long, timeStyle: .short))\n\n"

        // The set of category names actually present in the data, resolved via the
        // name stored on each session (so renamed/UUID-keyed tasks export correctly).
        var presentCategories = Set<String>()
        for session in allSessions {
            for (key, data) in session.categories {
                presentCategories.insert(categoryName(forKey: key, data: data))
            }
        }
        let categories = presentCategories.sorted()

        // Summary Statistics — use real per-session durations, not a hardcoded 15.
        csv += "SUMMARY STATISTICS\n"
        csv += "Total Sessions,Total Hours,Total Minutes,Average Session (min),Most Productive Hour\n"

        let totalSessions = allSessions.count
        let totalMinutes = allSessions.reduce(0) { $0 + $1.duration }
        let totalHours = String(format: "%.1f", Double(totalMinutes) / 60.0)
        let avgSession = totalSessions > 0 ? Int(round(Double(totalMinutes) / Double(totalSessions))) : 0
        let mostProductiveHour = sessionManager.mostProductiveHour(for: .month)

        csv += CSV.row(["\(totalSessions)", totalHours, "\(totalMinutes)", "\(avgSession)", mostProductiveHour]) + "\n\n"

        // Category Breakdown
        csv += "CATEGORY BREAKDOWN\n"
        csv += "Category,Total Minutes,Total Hours,Percentage,Sessions\n"

        var categoryStats: [String: (minutes: Double, sessions: Int)] = [:]
        for session in allSessions {
            for (key, data) in session.categories {
                let name = categoryName(forKey: key, data: data)
                let existing = categoryStats[name] ?? (0, 0)
                categoryStats[name] = (existing.minutes + minutes(for: data, in: session), existing.sessions + 1)
            }
        }
        let breakdownTotal = categoryStats.values.reduce(0.0) { $0 + $1.minutes }

        for (category, stats) in categoryStats.sorted(by: { $0.value.minutes > $1.value.minutes }) {
            let mins = Int(round(stats.minutes))
            let hours = String(format: "%.1f", stats.minutes / 60.0)
            let percentage = breakdownTotal > 0
                ? String(format: "%.1f", stats.minutes / breakdownTotal * 100)
                : "0.0"
            csv += CSV.row([category, "\(mins)", hours, "\(percentage)%", "\(stats.sessions)"]) + "\n"
        }

        csv += "\n"

        // Daily Breakdown
        csv += "DAILY BREAKDOWN\n"
        csv += "Date,Day,Sessions,Total Minutes," + categories.map { CSV.escape("\($0) (min)") }.joined(separator: ",") + "\n"

        var dailyData: [Date: [Session]] = [:]
        for session in allSessions {
            let dayStart = Calendar.current.startOfDay(for: session.timestamp)
            dailyData[dayStart, default: []].append(session)
        }

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE"

        for (date, sessions) in dailyData.sorted(by: { $0.key > $1.key }) {
            let dateStr = dateFormatter.string(from: date)
            let dayStr = dayFormatter.string(from: date)
            let totalMin = sessions.reduce(0) { $0 + $1.duration }

            var categoryMinutes: [String: Double] = [:]
            for session in sessions {
                for (key, data) in session.categories {
                    categoryMinutes[categoryName(forKey: key, data: data), default: 0] += minutes(for: data, in: session)
                }
            }

            var fields = [dateStr, dayStr, "\(sessions.count)", "\(totalMin)"]
            fields += categories.map { "\(Int(round(categoryMinutes[$0] ?? 0)))" }
            csv += CSV.row(fields) + "\n"
        }

        csv += "\n"

        // All Sessions Detail
        csv += "ALL SESSIONS DETAIL\n"
        csv += "Date,Time,Description," + categories.map { CSV.escape($0) }.joined(separator: ",") + "\n"

        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"

        for session in allSessions.sorted(by: { $0.timestamp > $1.timestamp }) {
            let dateStr = dateFormatter.string(from: session.timestamp)
            let timeStr = timeFormatter.string(from: session.timestamp)

            // Aggregate this session's percentages by resolved display name.
            var pctByName: [String: Int] = [:]
            for (key, data) in session.categories {
                let pct = session.totalCount > 0 ? Int(Double(data.count) / Double(session.totalCount) * 100) : 0
                pctByName[categoryName(forKey: key, data: data), default: 0] += pct
            }

            var fields = [dateStr, timeStr, session.description]
            fields += categories.map { "\(pctByName[$0] ?? 0)%" }
            csv += CSV.row(fields) + "\n"
        }

        return csv
    }
    
    private func importFromCSV() {
        #if os(macOS)
        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.commaSeparatedText]
        openPanel.allowsMultipleSelection = false
        openPanel.message = "Select a CSV file exported from Focus Sessions"

        openPanel.begin { response in
            if response == .OK, let url = openPanel.url {
                pendingImportURL = url
                showingImportConfirmation = true
            }
        }
        #else
        // iOS import (document picker) not implemented in this port; stubbed.
        alertMessage = "Import is available on the Mac app."
        showingAlert = true
        #endif
    }
    
    private func performImport(from url: URL) {
        do {
            let csvContent = try String(contentsOf: url, encoding: .utf8)

            // Parse FIRST, into a fresh array — without touching existing data.
            let importedSessions = parseSessions(from: csvContent)

            // Only replace if we actually parsed something. A wrong/empty file must
            // never wipe the user's existing history.
            guard !importedSessions.isEmpty else {
                alertMessage = "No sessions found in that file. Your existing data was left unchanged. Make sure you selected a CSV exported from Focus Sessions."
                showingAlert = true
                pendingImportURL = nil
                return
            }

            sessionManager.replaceAllSessions(importedSessions)

            alertMessage = "Successfully imported \(importedSessions.count) sessions!"
            showingAlert = true
        } catch {
            alertMessage = "Import failed: \(error.localizedDescription). Your existing data was left unchanged."
            showingAlert = true
        }
        pendingImportURL = nil
    }
    
    /// Pure parse: build sessions from CSV text without mutating any stored state.
    /// Returns the parsed sessions (empty if the file isn't a recognizable export).
    private func parseSessions(from csv: String) -> [Session] {
        let lines = csv.components(separatedBy: .newlines)
        var parsed: [Session] = []
        var inSessionsSection = false
        var headerColumns: [String] = []
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        let timeFormatter12Hour = DateFormatter()
        timeFormatter12Hour.dateFormat = "h:mm a"
        
        
        for line in lines {
            let trimmedLine = line.trimmingCharacters(in: .whitespacesAndNewlines)
            
            // Skip empty lines
            if trimmedLine.isEmpty {
                continue
            }
            
            // Check for session detail section
            if trimmedLine == "ALL SESSIONS DETAIL" {
                inSessionsSection = true
                continue
            }
            
            // Only process lines in the sessions section
            if inSessionsSection {
                // Parse header to get category columns
                if trimmedLine.starts(with: "Date,Time,Description") {
                    headerColumns = parseCSVLine(trimmedLine)
                    continue
                }
                
                // Skip if we don't have headers yet
                if headerColumns.isEmpty {
                    continue
                }
                
                // Parse session data
                let columns = parseCSVLine(trimmedLine)
                if columns.count >= 3 {
                    // Extract basic session info
                    let dateStr = columns[0]
                    let timeStr = columns[1]
                    let description = columns[2]
                    
                    // Parse date and time
                    guard let date = dateFormatter.date(from: dateStr) else {
                        continue
                    }
                    
                    // Try both time formats
                    let time = timeFormatter.date(from: timeStr) ?? timeFormatter12Hour.date(from: timeStr)
                    guard let time = time else {
                        continue
                    }
                    
                    // Combine date and time
                    let calendar = Calendar.current
                    let dateComponents = calendar.dateComponents([.year, .month, .day], from: date)
                    let timeComponents = calendar.dateComponents([.hour, .minute], from: time)
                    
                    var combinedComponents = DateComponents()
                    combinedComponents.year = dateComponents.year
                    combinedComponents.month = dateComponents.month
                    combinedComponents.day = dateComponents.day
                    combinedComponents.hour = timeComponents.hour
                    combinedComponents.minute = timeComponents.minute
                    
                    guard let timestamp = calendar.date(from: combinedComponents) else {
                        continue
                    }
                    
                    // Parse categories
                    var categories: [String: CategoryData] = [:]
                    var totalPercentage = 0
                    
                    // Process category columns (starting from index 3)
                    for i in 3..<min(columns.count, headerColumns.count) {
                        let categoryName = headerColumns[i].replacingOccurrences(of: "\"", with: "")
                        let percentageStr = columns[i].replacingOccurrences(of: "%", with: "")
                        
                        if let percentage = Int(percentageStr), percentage > 0 {
                            // Find category - handle both "Documentation" and "Docs"
                            var matchedCategory: Category?
                            if categoryName == "Docs" || categoryName == "Documentation" {
                                matchedCategory = sessionManager.categories.first(where: { 
                                    $0.name == "Documentation" || $0.name == "Docs" 
                                })
                            } else {
                                matchedCategory = sessionManager.categories.first(where: { $0.name == categoryName })
                            }
                            
                            if let category = matchedCategory {
                                totalPercentage += percentage
                                categories[category.id] = CategoryData(
                                    color: category.color.toHex(),
                                    count: percentage,
                                    categoryName: category.name
                                )
                            } else {
                                // Unknown category column (e.g. a UUID-keyed task that
                                // isn't in the hardcoded list). Keep the data anyway,
                                // keyed and named by the column header, so import is
                                // lossless instead of silently dropping it.
                                totalPercentage += percentage
                                categories[categoryName] = CategoryData(
                                    color: "#808080",
                                    count: percentage,
                                    categoryName: categoryName
                                )
                            }
                        }
                    }
                    
                    // Create session if we have data (totalCount should be 100 for percentages)
                    if totalPercentage > 0 {
                        let session = Session(
                            date: timestamp,
                            timestamp: timestamp,
                            description: description,
                            categories: categories,
                            totalCount: 100  // Fixed to 100 since we're using percentages
                        )
                        
                        // De-dupe within the parsed batch only (no live-store access).
                        let exists = parsed.contains(where: {
                            $0.timestamp == session.timestamp && $0.description == session.description
                        })

                        if !exists {
                            parsed.append(session)
                        }
                    }
                }
            }
        }

        return parsed
    }
    
    private func parseCSVLine(_ line: String) -> [String] {
        var columns: [String] = []
        var currentColumn = ""
        var inQuotes = false
        
        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                columns.append(currentColumn)
                currentColumn = ""
            } else {
                currentColumn.append(char)
            }
        }
        
        // Add the last column
        if !currentColumn.isEmpty || line.last == "," {
            columns.append(currentColumn)
        }
        
        return columns
    }
}