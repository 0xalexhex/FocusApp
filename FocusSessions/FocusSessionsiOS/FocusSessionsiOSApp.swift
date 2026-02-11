import SwiftUI

// iOS entry point. The macOS app uses FocusSessionsApp (window-sized, command menus);
// iOS is a tab-based phone app sharing the same model/viewmodel layer.
#if os(iOS)
@main
#endif
struct FocusSessionsiOSApp: App {
    var body: some Scene {
        WindowGroup {
            iOSRootView()
                .preferredColorScheme(.dark)
        }
    }
}
