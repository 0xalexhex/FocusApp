import SwiftUI
#if os(macOS)
import AppKit
#endif

struct AnalyticsView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @ObservedObject var dayPlanManager: DayPlanManager
    @State private var selectedTimeRange: TimeRange = .today
    @State private var showingHeatmap = false
    @State private var showingImportExport = false
    @State private var showingEditSession = false
    @State private var sessionToEdit: Session?
    
    var body: some View {
        VStack(spacing: 30) {
            // Header
            HStack {
                Text("Analytics")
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
                
                Picker("Time", selection: $selectedTimeRange) {
                    Text("Today").tag(TimeRange.today)
                    Text("Week").tag(TimeRange.week)
                    Text("Month").tag(TimeRange.month)
                }
                .pickerStyle(SegmentedPickerStyle())
                .frame(width: 200)
                .focusable(false)
            }
            
            // Stats Grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 20) {
                StatCard(
                    title: "Total Time",
                    value: formatTime(sessionManager.totalMinutes(for: selectedTimeRange))
                )
                
                StatCard(
                    title: "Sessions",
                    value: "\(sessionManager.sessionsForTimeRange(selectedTimeRange).count)"
                )
                
                StatCard(
                    title: "Avg Session",
                    value: {
                        let sessions = sessionManager.sessionsForTimeRange(selectedTimeRange)
                        guard !sessions.isEmpty else { return "0m" }
                        let avgMinutes = sessions.reduce(0) { $0 + $1.duration } / sessions.count
                        return "\(avgMinutes)m"
                    }()
                )
                
                StatCard(
                    title: "Most Productive",
                    value: sessionManager.mostProductiveHour(for: selectedTimeRange)
                )
            }
            
            // Timeline
            TimelineView(
                sessionManager: sessionManager,
                workFolderManager: workFolderManager,
                dayPlanManager: dayPlanManager,
                timeRange: selectedTimeRange,
                onEditSession: { session in
                    sessionToEdit = session
                    showingEditSession = true
                }
            )
            
            // Work Flow
            CategoryBreakdownView(
                breakdown: sessionManager.categoryBreakdown(for: selectedTimeRange)
            )
            
            // Heatmap toggle and export button
            HStack {
                Button(action: { showingHeatmap.toggle() }) {
                    Text(showingHeatmap ? "Hide Detailed Hourly Heatmap" : "Show Detailed Hourly Heatmap")
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.platformControlBackground)
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                }
                .buttonStyle(PlainButtonStyle())
                .focusable(false)
                
                Spacer()
                
                Button(action: { showingImportExport = true }) {
                    Image(systemName: "square.and.arrow.up.on.square")
                        .font(.system(size: 16))
                        .foregroundColor(Color(white: 0.6))
                }
                .buttonStyle(PlainButtonStyle())
                .help("Export to CSV")
            }
            
            if showingHeatmap {
                WeeklyHeatmapView(sessions: sessionManager.sessions)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(30)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.2),
                                Color(white: 0.33),
                                Color(white: 0.2)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .opacity(0.3)
                
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.06),
                                Color(white: 0.1)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .padding(2)
            }
        )
        .animation(.easeInOut, value: showingHeatmap)
        .sheet(isPresented: $showingImportExport) {
          ImportExportView(sessionManager: sessionManager)
                .padding()
        }
        .sheet(isPresented: $showingEditSession) {
            if let session = sessionToEdit,
               sessionManager.sessions.contains(where: { $0.id == session.id }) {
                SessionEditView2(
                    sessionManager: sessionManager,
                    workFolderManager: workFolderManager,
                    session: session,
                    isPresented: $showingEditSession
                )
            } else {
                VStack(spacing: 20) {
                    Text("Debug: Session Edit Error")
                        .font(.title)
                        .foregroundColor(.red)
                    Text("sessionToEdit is nil: \(sessionToEdit == nil)")
                        .foregroundColor(.white)
                    if let session = sessionToEdit {
                        Text("Session ID: \(session.id)")
                            .foregroundColor(.white)
                        Text("Session Description: \(session.description)")
                            .foregroundColor(.white)
                    }
                    Button("Close") { 
                        showingEditSession = false 
                        sessionToEdit = nil
                    }
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .frame(width: 400, height: 300)
                .background(Color.black.opacity(0.8))
                .cornerRadius(12)
                .padding()
            }
        }
    }
    
    private func formatTime(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        return "\(hours)h \(mins)m"
    }
}

struct StatCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.title2)
                .fontWeight(.semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(
            ZStack {
                // Gradient overlay
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.15).opacity(0.3),
                                Color(white: 0.2).opacity(0.3)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.platformTextBackground.opacity(0.5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.1)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            }
        )
    }
}

struct TimelineView: View {
    @ObservedObject var sessionManager: SessionManager
    @ObservedObject var workFolderManager: WorkFolderManager
    @ObservedObject var dayPlanManager: DayPlanManager
    let timeRange: TimeRange
    let onEditSession: (Session) -> Void
    @State private var selectedSession: Session? = nil
    @State private var selectedSessionPosition: CGFloat = 0
    @State private var expandedWeek: Int? = nil
    @State private var isAddingSession = false
    @State private var dragStartTime: Date?
    @State private var dragEndTime: Date?
    @State private var isDragging = false
    @State private var showingSessionDetails = false
    @State private var selectedDateRange: (start: Date, end: Date)?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(timeRange == .month ? "Monthly Timeline" : timeRange == .week ? "Weekly Timeline" : "Today's Timeline")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, Color(white: 0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                
                Spacer()
                
                if timeRange == .today {
                    Button(action: {
                        isAddingSession.toggle()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: isAddingSession ? "xmark.circle" : "plus.circle")
                                .font(.system(size: 14))
                            Text(isAddingSession ? "Cancel" : "Add")
                                .font(.system(size: 13))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(isAddingSession ? Color.red.opacity(0.2) : Color.blue.opacity(0.2))
                        .foregroundColor(isAddingSession ? .red : .blue)
                        .cornerRadius(6)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .focusable(false)
                }
            }
            .padding(.bottom, 10)
            
            // Instructions when in add mode
            if isAddingSession && timeRange == .today {
                Text("Click and drag on the timeline to select a time range")
                    .font(.system(size: 12))
                    .foregroundColor(Color.blue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(6)
            }
            
            Group {
                if timeRange == .month {
                    MonthlyTimelineView(sessionManager: sessionManager, selectedSession: $selectedSession, expandedWeek: $expandedWeek, onEditSession: onEditSession)
                        .frame(maxHeight: 400)
                } else if timeRange == .week {
                    WeeklyTimelineView(sessionManager: sessionManager, selectedSession: $selectedSession, onEditSession: onEditSession)
                        .frame(maxHeight: 400)
                } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    VStack(spacing: 0) {
                        // Timeline with background and sessions
                        ZStack(alignment: .topLeading) {
                            // Background matching HTML #1a1a1a
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(red: 0.102, green: 0.102, blue: 0.102))
                                .frame(width: 1280, height: 60)
                            
                            // Hour grid lines (start from 1 to avoid line at x=0)
                            ForEach(1...15, id: \.self) { index in
                                Rectangle()
                                    .fill(Color.white.opacity(0.05))
                                    .frame(width: 1, height: 60)
                                    .position(x: CGFloat(index * 80), y: 30)
                            }
                            
                            // Selection overlay when dragging
                            if isDragging && isAddingSession, let start = dragStartTime, let end = dragEndTime {
                                let startX = timeToX(start)
                                let endX = timeToX(end)
                                let minX = min(startX, endX)
                                let width = abs(endX - startX)
                                
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.blue.opacity(0.3))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(Color.blue, lineWidth: 2)
                                    )
                                    .frame(width: max(width, 2), height: 40)
                                    .position(x: minX + width/2, y: 30)
                            }
                            
                            // Planned blocks (faint, behind real sessions): the day's
                            // intended schedule overlaid so plan-vs-actual is visible.
                            ForEach(plannedBlocksToday) { block in
                                if let x = planX(for: block) {
                                    PlannedBlockBar(block: block)
                                        .frame(width: calculateSessionWidth(duration: block.durationMinutes), height: 40)
                                        .position(x: x + calculateSessionWidth(duration: block.durationMinutes) / 2, y: 30)
                                }
                            }

                            // Session blocks with absolute positioning
                            ForEach(todaySessions) { session in
                                if let position = calculatePosition(for: session) {
                                    TimelineSessionBlock(session: session)
                                        .frame(width: calculateSessionWidth(duration: session.duration), height: 40)
                                        .onTapGesture {
                                            if !isAddingSession {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    if selectedSession?.id == session.id {
                                                        selectedSession = nil
                                                    } else {
                                                        selectedSession = session
                                                        selectedSessionPosition = position + 10
                                                    }
                                                }
                                            }
                                        }
                                        .popover(
                                            isPresented: .constant(selectedSession?.id == session.id),
                                            attachmentAnchor: .rect(.rect(CGRect(x: 10, y: 0, width: 0, height: 0))),
                                            arrowEdge: .top
                                        ) {
                                            SessionDetailPopover(session: session, sessionManager: sessionManager, onEdit: { onEditSession(session) })
                                        }
                                        .position(x: position + 10, y: 30) // Center the 20px block
                                }
                            }
                        }
                        .frame(width: 1280, height: 60)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    if isAddingSession {
                                        let time = xToTime(value.location.x)
                                        
                                        if !isDragging {
                                            isDragging = true
                                            dragStartTime = time
                                            dragEndTime = time
                                        } else {
                                            dragEndTime = time
                                        }
                                    }
                                }
                                .onEnded { value in
                                    if isAddingSession && isDragging {
                                        if let start = dragStartTime, let end = dragEndTime {
                                            let minTime = min(start, end)
                                            let maxTime = max(start, end)
                                            
                                            // Only create session if duration is at least 5 minutes
                                            let duration = maxTime.timeIntervalSince(minTime) / 60
                                            if duration >= 5 {
                                                selectedDateRange = (start: minTime, end: maxTime)
                                                showingSessionDetails = true
                                                isAddingSession = false
                                            }
                                        }
                                        
                                        isDragging = false
                                        dragStartTime = nil
                                        dragEndTime = nil
                                    }
                                }
                        )
                        .padding(.bottom, 20) // Add space for popover
                        
                        // Hour labels that scroll with timeline
                        HStack(spacing: 0) {
                            ForEach(7..<23, id: \.self) { hour in
                                Text(formatHour(hour))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(Color.white.opacity(0.5))
                                    .frame(width: 80, alignment: .leading)
                            }
                        }
                        .frame(width: 1280, height: 20, alignment: .leading)
                    }
                }
                .frame(height: 80)
                .padding(.top, 10) // Add space from the header text
                .onTapGesture {
                    selectedSession = nil
                }
                }
            }
        }
        .padding(20)
        .background(
            ZStack {
                // Gradient overlay
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.12).opacity(0.4),
                                Color(white: 0.18).opacity(0.4)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.platformWindowBackground.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.1)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            }
        )
        .clipped()
        .onChange(of: timeRange) { _ in
            // Reset selections when changing time range
            selectedSession = nil
            expandedWeek = nil
        }
        .sheet(isPresented: $showingSessionDetails) {
            if let selectedRange = selectedDateRange {
                QuickSessionAddView(
                    sessionManager: sessionManager,
                    workFolderManager: workFolderManager,
                    startTime: selectedRange.start,
                    endTime: selectedRange.end,
                    isPresented: $showingSessionDetails
                )
            }
        }
    }
    
    private func xToTime(_ x: CGFloat) -> Date {
        // Convert x position to time (7 AM = 0, 11 PM = 1280)
        let hoursFromStart = x / 80.0
        let totalHours = 7.0 + hoursFromStart
        let hours = Int(totalHours)
        let minutes = Int((totalHours - Double(hours)) * 60)
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var components = DateComponents()
        components.hour = hours
        components.minute = minutes
        
        return calendar.date(byAdding: components, to: today) ?? Date()
    }
    
    private func timeToX(_ date: Date) -> CGFloat {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        
        // Convert to position (7 AM = 0)
        let hoursFromStart = max(0, hour - 7)
        let minutePixels = (CGFloat(minute) / 60.0) * 80.0
        return CGFloat(hoursFromStart) * 80.0 + minutePixels
    }
    
    private var todaySessions: [Session] {
        sessionManager.sessions.filter { Calendar.current.isDateInToday($0.timestamp) }
    }

    /// The planned blocks for today (the day the Today timeline shows), if a plan exists.
    private var plannedBlocksToday: [PlanBlock] {
        let key = Calendar.current.startOfDay(for: Date())
        return dayPlanManager.plans[key]?.blocks ?? []
    }

    /// X position for a plan block on the 7AM-start, 80px/hour grid (nil if outside range).
    private func planX(for block: PlanBlock) -> CGFloat? {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: block.startTime)
        let minute = cal.component(.minute, from: block.startTime)
        guard hour >= 7 && hour < 23 else { return nil }
        return CGFloat(hour - 7) * 80.0 + (CGFloat(minute) / 60.0) * 80.0
    }
    
    private func calculatePosition(for session: Session) -> CGFloat? {
        let hour = Calendar.current.component(.hour, from: session.timestamp)
        let minute = Calendar.current.component(.minute, from: session.timestamp)
        
        guard hour >= 7 && hour < 23 else { return nil }
        
        // 80px per hour, offset from 7 AM
        let hoursFromStart = hour - 7
        let minutePixels = (CGFloat(minute) / 60.0) * 80.0
        let x = CGFloat(hoursFromStart) * 80.0 + minutePixels
        
        return x
    }
    
    private func calculateSessionWidth(duration: Int) -> CGFloat {
        // 80px per hour, so for minutes: (duration / 60) * 80
        // Minimum width of 20px for 15 minute sessions
        let width = (CGFloat(duration) / 60.0) * 80.0
        return max(width, 20.0)
    }
    
    private func formatHour(_ hour: Int) -> String {
        if hour < 12 {
            return "\(hour) AM"
        } else if hour == 12 {
            return "12 PM"
        } else {
            return "\(hour - 12) PM"
        }
    }
}

struct WeeklyTimelineView: View {
    @ObservedObject var sessionManager: SessionManager
    @Binding var selectedSession: Session?
    let onEditSession: (Session) -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(0..<7) { dayOffset in
                    let date = Calendar.current.date(byAdding: .day, value: -dayOffset, to: Date())!
                    let dayName = dayFormatter.string(from: date)
                    let dateString = dateFormatter.string(from: date)
                    let sessionsForDay = sessions(for: date)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        // Day header
                        HStack {
                            Text(dayName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                            Text(dateString)
                                .font(.system(size: 11))
                                .foregroundColor(Color.white.opacity(0.5))
                            Spacer()
                            if !sessionsForDay.isEmpty {
                                Text("\(sessionsForDay.count) sessions")
                                    .font(.system(size: 10))
                                    .foregroundColor(Color.white.opacity(0.5))
                            }
                        }
                        
                        // Day timeline
                        ZStack(alignment: .leading) {
                            // Background
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(red: 0.102, green: 0.102, blue: 0.102))
                                .frame(height: 32)
                            
                            // Sessions for this day
                            HStack(alignment: .center, spacing: 3) {
                                ForEach(sessionsForDay) { session in
                                    if session.totalCount > 0 {
                                        WeeklySessionBar(session: session)
                                            .onTapGesture {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    if selectedSession?.id == session.id {
                                                        selectedSession = nil
                                                    } else {
                                                        selectedSession = session
                                                    }
                                                }
                                            }
                                            .popover(
                                                isPresented: .constant(selectedSession?.id == session.id),
                                                attachmentAnchor: .point(.bottom),
                                                arrowEdge: .top
                                            ) {
                                                SessionDetailPopover(session: session, sessionManager: sessionManager, onEdit: { onEditSession(session) })
                                            }
                                    }
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 4)
                            .clipped()
                        }
                    }
                }
            }
        }
    }
    private func sessions(for date: Date) -> [Session] {
        sessionManager.sessions.filter {
            Calendar.current.isDate($0.timestamp, inSameDayAs: date)
        }.sorted { $0.timestamp < $1.timestamp }
    }
    
    private var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter
    }
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter
    }
}

struct MonthlyTimelineView: View {
    @ObservedObject var sessionManager: SessionManager
    @Binding var selectedSession: Session?
    @Binding var expandedWeek: Int?
    let onEditSession: (Session) -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(0..<4) { weekOffset in
                let weekStartDate = Calendar.current.date(byAdding: .weekOfYear, value: -weekOffset, to: Date())!
                let weekEndDate = Calendar.current.date(byAdding: .day, value: -6, to: weekStartDate)!
                let sessionsForWeek = sessionsForWeek(weekOffset)
                
                VStack(spacing: 8) {
                    // Week header
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            expandedWeek = expandedWeek == weekOffset ? nil : weekOffset
                        }
                    }) {
                        HStack {
                            Image(systemName: expandedWeek == weekOffset ? "chevron.down" : "chevron.right")
                                .font(.system(size: 14))
                                .foregroundColor(Color.white.opacity(0.6))
                            
                            Text("Week of \(weekDateFormatter.string(from: weekEndDate))")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            Text("\(sessionsForWeek.count) sessions")
                                .font(.system(size: 14))
                                .foregroundColor(Color.white.opacity(0.6))
                            
                            // Mini preview of categories
                            HStack(spacing: 3) {
                                ForEach(topCategories(for: sessionsForWeek), id: \.0) { category, color in
                                    Circle()
                                        .fill(color)
                                        .frame(width: 10, height: 10)
                                }
                            }
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(red: 0.102, green: 0.102, blue: 0.102))
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    // Expanded week details
                    if expandedWeek == weekOffset {
                        VStack(spacing: 8) {
                            ForEach(0..<7) { dayOffset in
                                let date = Calendar.current.date(byAdding: .day, value: -dayOffset, to: weekStartDate)!
                                let dayName = dayFormatter.string(from: date)
                                let dateString = dateFormatter.string(from: date)
                                let sessionsForDay = sessions(for: date)
                                
                                if !sessionsForDay.isEmpty {
                                    VStack(alignment: .leading, spacing: 3) {
                                        // Day header
                                        HStack {
                                            Text(dayName)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(.white)
                                            Text(dateString)
                                                .font(.system(size: 10))
                                                .foregroundColor(Color.white.opacity(0.5))
                                            Spacer()
                                            Text("\(sessionsForDay.count) sessions")
                                                .font(.system(size: 9))
                                                .foregroundColor(Color.white.opacity(0.5))
                                        }
                                        .padding(.horizontal, 8)
                                        
                                        // Day timeline
                                        ZStack(alignment: .leading) {
                                            RoundedRectangle(cornerRadius: 4)
                                                .fill(Color(red: 0.15, green: 0.15, blue: 0.15))
                                                .frame(height: 24)
                                            
                                            HStack(alignment: .center, spacing: 2) {
                                                ForEach(sessionsForDay) { session in
                                                    if session.totalCount > 0 {
                                                        WeeklySessionBar(session: session)
                                                            .onTapGesture {
                                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                                    if selectedSession?.id == session.id {
                                                                        selectedSession = nil
                                                                    } else {
                                                                        selectedSession = session
                                                                    }
                                                                }
                                                            }
                                                            .popover(
                                                                isPresented: .constant(selectedSession?.id == session.id),
                                                                attachmentAnchor: .point(.bottom),
                                                                arrowEdge: .top
                                                            ) {
                                                                SessionDetailPopover(session: session, sessionManager: sessionManager, onEdit: { onEditSession(session) })
                                                            }
                                                    }
                                                }
                                                Spacer()
                                            }
                                            .padding(.horizontal, 4)
                                            .clipped()
                                        }
                                        .padding(.horizontal, 8)
                                    }
                                }
                            }
                        }
                        .padding(.leading, 20)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .top)),
                            removal: .opacity.combined(with: .move(edge: .top))
                        ))
                    }
                }
            }
        }
        }
    }
    
    private func sessionsForWeek(_ weekOffset: Int) -> [Session] {
        let weekStartDate = Calendar.current.date(byAdding: .weekOfYear, value: -weekOffset, to: Date())!
        let weekEndDate = Calendar.current.date(byAdding: .day, value: -7, to: weekStartDate)!
        
        return sessionManager.sessions.filter { session in
            session.timestamp <= weekStartDate && session.timestamp > weekEndDate
        }
    }
    
    private func sessions(for date: Date) -> [Session] {
        sessionManager.sessions.filter {
            Calendar.current.isDate($0.timestamp, inSameDayAs: date)
        }.sorted { $0.timestamp < $1.timestamp }
    }
    
    private func topCategories(for sessions: [Session]) -> [(String, Color)] {
        var categoryTotals: [String: (count: Int, color: String, name: String)] = [:]

        for session in sessions {
            for (categoryId, data) in session.categories {
                let name = data.displayName(
                    fallback: sessionManager.categories.first(where: { $0.id == categoryId })?.name,
                    key: categoryId
                )
                if let existing = categoryTotals[categoryId] {
                    categoryTotals[categoryId] = (count: existing.count + data.count, color: data.color, name: name)
                } else {
                    categoryTotals[categoryId] = (count: data.count, color: data.color, name: name)
                }
            }
        }

        let sortedCategories = categoryTotals.sorted { $0.value.count > $1.value.count }
        return sortedCategories.prefix(3).map { (category) -> (String, Color) in
            let color = Color(hex: category.value.color) ?? .blue
            return (category.value.name, color)
        }
    }
    
    private var weekDateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter
    }
    
    private var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter
    }
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter
    }
}

struct WeeklySessionBar: View {
    let session: Session
    
    var body: some View {
        Group {
            // Session bar only (no time label to avoid overlap)
            if session.categories.count > 1 {
                HStack(spacing: 0) {
                    ForEach(sortedCategories, id: \.key) { category in
                        Rectangle()
                            .fill(Color(hex: category.value.color) ?? .blue)
                            .frame(width: 20 * percentage(for: category.key))
                    }
                }
                .frame(width: 20, height: 24)
                .cornerRadius(3)
            } else if let mainCategory = session.categories.first {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(hex: mainCategory.value.color) ?? .blue)
                    .frame(width: 20, height: 24)
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.blue)
                    .frame(width: 20, height: 24)
            }
        }
        .help("\(timeFormatter.string(from: session.timestamp)): \(session.description)")
    }
    
    private var sortedCategories: [(key: String, value: CategoryData)] {
        session.categories.sorted { $0.key < $1.key }
    }
    
    private var totalCount: Int {
        session.totalCount
    }
    
    private func percentage(for category: String) -> CGFloat {
        guard totalCount > 0 else { return 0 }
        guard let data = session.categories[category] else { return 0 }
        return CGFloat(data.count) / CGFloat(totalCount)
    }
    
    private var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mma"
        return formatter
    }
}

struct SessionBlock: View {
    let session: Session
    let sessionManager: SessionManager
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(sortedCategories, id: \.key) { category in
                Rectangle()
                    .fill(Color(hex: category.value.color) ?? .blue)
                    .frame(width: percentage(for: category.key))
            }
        }
        .frame(height: 40)
        .cornerRadius(6)
        .help("\(session.formattedTime): \(session.description)")
    }
    
    private var sortedCategories: [(key: String, value: CategoryData)] {
        session.categories.sorted { $0.key < $1.key }
    }
    
    private var totalCount: Int {
        session.totalCount
    }
    
    private func percentage(for category: String) -> CGFloat? {
        guard totalCount > 0 else { return nil }
        guard let data = session.categories[category] else { return nil }
        return CGFloat(data.count) / CGFloat(totalCount)
    }
}

/// Faint, dashed "intended" bar for a planned block — drawn behind real session blocks
/// so the user sees what they planned vs. what they actually logged.
struct PlannedBlockBar: View {
    let block: PlanBlock

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .foregroundColor(Color.white.opacity(0.25))
            .background(
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.04))
            )
            .overlay(
                Text(block.taskName.isEmpty ? block.projectName : block.taskName)
                    .font(.system(size: 9))
                    .foregroundColor(Color.white.opacity(0.4))
                    .lineLimit(1)
                    .padding(.horizontal, 4),
                alignment: .leading
            )
            .help("Planned: \(block.taskName.isEmpty ? block.projectName : block.taskName) — \(block.goal)")
    }
}

struct TimelineSessionBlock: View {
    let session: Session

    var body: some View {
        GeometryReader { geometry in
            if session.categories.count > 1 {
                // Multiple categories - show proportional segments within the full width
                HStack(spacing: 0) {
                    ForEach(sortedCategories, id: \.key) { category in
                        Rectangle()
                            .fill(Color(hex: category.value.color) ?? .blue)
                            .frame(width: geometry.size.width * percentage(for: category.key))
                    }
                }
                .frame(height: 40)
                .cornerRadius(4)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )
            } else if let mainCategory = session.categories.first {
                // Single category
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(hex: mainCategory.value.color) ?? .blue)
                    .frame(height: 40)
                    .shadow(color: Color(hex: mainCategory.value.color)?.opacity(0.4) ?? .blue.opacity(0.4), radius: 4)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.blue)
                    .frame(height: 40)
            }
        }
        .frame(height: 40)
        .help(sessionTooltip)
        #if os(macOS)
        .onHover { inside in
            if inside {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        #endif
    }

    private var sortedCategories: [(key: String, value: CategoryData)] {
        session.categories.sorted { $0.key < $1.key }
    }
    
    private var totalCount: Int {
        session.totalCount
    }
    
    private func percentage(for category: String) -> CGFloat {
        guard totalCount > 0 else { return 0 }
        guard let data = session.categories[category] else { return 0 }
        return CGFloat(data.count) / CGFloat(totalCount)
    }
    
    private var sessionTooltip: String {
        var tooltip = "\(session.formattedTime) (\(session.duration)m)"
        if session.categories.count > 1 {
            tooltip += "\n"
            for category in sortedCategories {
                let percent = Int(percentage(for: category.key) * 100)
                let name = category.value.displayName(fallback: nil, key: category.key)
                tooltip += "\n• \(name): \(percent)%"
            }
        }
        tooltip += "\n\n\(session.description)"
        return tooltip
    }
}

struct SessionDetailPopover: View {
    let session: Session
    let sessionManager: SessionManager
    let onEdit: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header
            HStack {
                Text(session.formattedTime)
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("\(session.duration)m")
                    .font(.system(size: 11))
                    .foregroundColor(.blue)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(4)
                Text(session.formattedDate)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            
            // Description
            Text(session.description)
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            
            // Categories breakdown
            if !session.categories.isEmpty {
                Divider()
                    .padding(.vertical, 2)
                
                Text("Categories:")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                
                ForEach(Array(session.categories.sorted { $0.key < $1.key }), id: \.key) { category, data in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(hex: data.color) ?? .blue)
                            .frame(width: 10, height: 10)
                        
                        Text(data.displayName(fallback: getCategoryName(for: category), key: category))
                            .font(.system(size: 12))

                        Spacer()

                        Text("\(session.totalCount > 0 ? Int((Double(data.count) / Double(session.totalCount)) * 100) : 0)%")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            // Edit button
            Divider()
                .padding(.vertical, 4)
            
            Button(action: onEdit) {
                HStack {
                    Image(systemName: "pencil")
                        .font(.system(size: 12))
                    Text("Edit Session")
                        .font(.system(size: 12))
                }
                .foregroundColor(.blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(4)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(12)
        .frame(width: 220)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.platformControlBackground)
                .shadow(radius: 6)
        )
    }
    
    private func getCategoryName(for categoryId: String) -> String {
        sessionManager.categories.first { $0.id == categoryId }?.name ?? categoryId
    }
}

struct CategoryBreakdownView: View {
    let breakdown: [(category: String, percentage: Double, minutes: Int, color: Color)]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Work Flow")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(white: 0.7)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            
            if breakdown.isEmpty {
                Text("No work flow data yet")
                    .font(.system(size: 14))
                    .foregroundColor(Color(white: 0.5))
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .frame(alignment: .center)
            } else {
                ForEach(breakdown, id: \.category) { item in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(item.category)
                            .fontWeight(.medium)
                        
                        Spacer()
                        
                        Text("\(item.minutes / 60)h \(item.minutes % 60)m")
                            .foregroundColor(.secondary)
                    }
                    
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.platformTextBackground)
                                .frame(height: 32)
                            
                            RoundedRectangle(cornerRadius: 8)
                                .fill(item.color)
                                .frame(width: item.percentage > 0 ? max(50, geometry.size.width * item.percentage / 100) : 0, height: 32)
                            
                            if item.percentage > 0 {
                                Text("\(Int(item.percentage))%")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 10)
                                    .offset(x: min(max(50, geometry.size.width * item.percentage / 100) - 40, geometry.size.width - 40))
                            } else {
                                Text("0%")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.secondary)
                                    .padding(.leading, 10)
                            }
                        }
                    }
                    .frame(height: 32)
                }
            }
            }
        }
        .padding(20)
        .background(
            ZStack {
                // Gradient overlay
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.12).opacity(0.4),
                                Color(white: 0.18).opacity(0.4)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.platformWindowBackground.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.1)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            }
        )
    }
}

struct WeeklyHeatmapView: View {
    let sessions: [Session]
    
    private let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Weekly Hourly Heatmap")
                .font(.headline)
            
            HStack(spacing: 8) {
                // Day labels
                VStack(spacing: 3) {
                    ForEach(days, id: \.self) { day in
                        Text(day)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(height: 20)
                    }
                }
                
                // Heatmap grid
                VStack(spacing: 3) {
                    ForEach(0..<7) { dayIndex in
                        HStack(spacing: 3) {
                            ForEach(0..<24) { hour in
                                HeatmapCell(intensity: intensity(for: dayIndex, hour: hour))
                                    .frame(width: 20, height: 24)
                            }
                        }
                    }
                    
                    // Hour labels
                    HStack(spacing: 3) {
                        ForEach(0..<24) { hour in
                            Text(hour % 3 == 0 ? "\(hour)" : "")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: 20)
                        }
                    }
                }
            }
            
            // Legend
            HStack(spacing: 10) {
                Text("Less")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                ForEach([0.0, 0.2, 0.4, 0.6, 0.8, 1.0], id: \.self) { intensity in
                    HeatmapCell(intensity: intensity)
                        .frame(width: 20, height: 24)
                }
                
                Text("More")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 10)
        }
        .padding()
        .background(
            ZStack {
                // Gradient overlay
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(white: 0.12).opacity(0.4),
                                Color(white: 0.18).opacity(0.4)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.platformWindowBackground.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.1)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            }
        )
    }
    
    private func intensity(for dayIndex: Int, hour: Int) -> Double {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
        let relevantSessions = sessions.filter { $0.timestamp > weekAgo }
        
        let count = relevantSessions.filter { session in
            let sessionDay = (Calendar.current.component(.weekday, from: session.timestamp) + 5) % 7
            let sessionHour = Calendar.current.component(.hour, from: session.timestamp)
            return sessionDay == dayIndex && sessionHour == hour
        }.count
        
        let maxCount = 5.0 // Assume max 5 sessions per hour for scaling
        return min(Double(count) / maxCount, 1.0)
    }
}

struct HeatmapCell: View {
    let intensity: Double
    
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color(for: intensity))
    }
    
    private func color(for intensity: Double) -> Color {
        if intensity == 0 {
            return Color(red: 0.039, green: 0.098, blue: 0.161)
        } else if intensity < 0.25 {
            return Color(red: 0.055, green: 0.298, blue: 0.573)
        } else if intensity < 0.5 {
            return Color(red: 0.055, green: 0.498, blue: 0.788)
        } else if intensity < 0.75 {
            return Color(red: 0.055, green: 0.647, blue: 0.914)
        } else {
            return Color(red: 0.22, green: 0.741, blue: 0.973)
        }
    }
}
