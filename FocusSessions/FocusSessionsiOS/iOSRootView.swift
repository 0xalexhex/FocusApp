import SwiftUI

/// iOS-tailored root: a bottom tab bar over the shared model/viewmodel layer.
/// The shared managers are created once here and passed down, mirroring macOS ContentView.
struct iOSRootView: View {
    @StateObject private var timerVM = TimerViewModel()
    @StateObject private var sessionManager = SessionManager()
    @StateObject private var workFolderManager = WorkFolderManager()
    @StateObject private var dayPlanManager = DayPlanManager()
    @StateObject private var dndManager = DNDManager()

    var body: some View {
        TabView {
            iOSTimerView(
                timerVM: timerVM,
                sessionManager: sessionManager,
                workFolderManager: workFolderManager
            )
            .tabItem { Label("Timer", systemImage: "timer") }

            NavigationStack {
                ScrollView {
                    DayPlanView(
                        planManager: dayPlanManager,
                        sessionManager: sessionManager,
                        workFolderManager: workFolderManager
                    )
                    .padding()
                }
                .background(Color.black.ignoresSafeArea())
                .navigationTitle("Plan")
            }
            .tabItem { Label("Plan", systemImage: "calendar") }

            NavigationStack {
                ScrollView {
                    AnalyticsView(
                        sessionManager: sessionManager,
                        workFolderManager: workFolderManager,
                        dayPlanManager: dayPlanManager
                    )
                    .padding()
                }
                .background(Color.black.ignoresSafeArea())
                .navigationTitle("Analytics")
            }
            .tabItem { Label("Analytics", systemImage: "chart.bar") }

            NavigationStack {
                iOSSettingsTab(dndManager: dndManager, sessionManager: sessionManager)
            }
            .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(.white)
        .onAppear {
            // Wire DND to the timer (same as macOS ContentView).
            timerVM.dndManager = dndManager
        }
    }
}

/// Settings tab: reuses the shared SettingsView (no close button needed in a tab) plus
/// links to the folder editor and history.
private struct iOSSettingsTab: View {
    @ObservedObject var dndManager: DNDManager
    @ObservedObject var sessionManager: SessionManager
    @State private var showingHistory = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SettingsView(dndManager: dndManager) { }
                Button(action: { showingHistory = true }) {
                    Label("Session History", systemImage: "clock.arrow.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .padding(.horizontal)
            }
        }
        .background(Color(red: 0.067, green: 0.067, blue: 0.067).ignoresSafeArea())
        .navigationTitle("Settings")
        .sheet(isPresented: $showingHistory) {
            NavigationStack {
                SessionHistoryView(sessionManager: sessionManager)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingHistory = false }
                        }
                    }
            }
        }
    }
}
