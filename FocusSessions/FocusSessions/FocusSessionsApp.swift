import SwiftUI

// macOS entry point (uses the macOS-only ContentView). The iOS target uses
// FocusSessionsiOSApp instead, so this whole file is macOS-only.
#if os(macOS)
@main
struct FocusSessionsApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 680, height: 1131)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}
#endif