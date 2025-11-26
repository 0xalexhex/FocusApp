import Foundation
import SwiftUI
import Combine
#if os(macOS)
import AppKit
#endif

/// Manages "Do Not Disturb" behavior during a focus block.
///
/// macOS gives third-party apps NO public API to toggle the system Focus/DND —
/// sandboxed or not. So this does two things:
///   1. In-app DND: while focusing, the app suppresses its OWN notification sound
///      and popups and exposes `isFocusing` so the UI can show a focused state.
///   2. Optional system Focus: if the user names a Shortcuts shortcut that turns on
///      a macOS Focus, we trigger it via the `shortcuts://` URL scheme. The user
///      builds that shortcut themselves (the only sanctioned path to system Focus).
class DNDManager: ObservableObject {
    /// True while a focus block is active. Drives UI and sound suppression.
    @Published var isFocusing = false

    // Settings, persisted in UserDefaults. NOTE: @AppStorage only works inside a View /
    // DynamicProperty — in an ObservableObject it won't publish changes through
    // objectWillChange, so bindings from SettingsView wouldn't reliably round-trip.
    // Use plain @Published with didSet persistence instead.
    @Published var inAppDNDEnabled: Bool {
        didSet { UserDefaults.standard.set(inAppDNDEnabled, forKey: Keys.inApp) }
    }
    @Published var autoOnSession: Bool {
        didSet { UserDefaults.standard.set(autoOnSession, forKey: Keys.autoOn) }
    }
    @Published var systemFocusShortcutName: String {
        didSet { UserDefaults.standard.set(systemFocusShortcutName, forKey: Keys.shortcut) }
    }

    private enum Keys {
        static let inApp = "dndInAppEnabled"
        static let autoOn = "dndAutoOnSession"
        static let shortcut = "dndShortcutName"
    }

    init() {
        let d = UserDefaults.standard
        inAppDNDEnabled = d.object(forKey: Keys.inApp) as? Bool ?? true
        autoOnSession = d.object(forKey: Keys.autoOn) as? Bool ?? true
        systemFocusShortcutName = d.string(forKey: Keys.shortcut) ?? ""
    }

    /// Whether the app should stay silent right now (timer checks this before playing sounds).
    var shouldSuppressAppSounds: Bool {
        inAppDNDEnabled && isFocusing
    }

    /// Begin focusing — called when a 15-minute block starts. In-app focus state is set
    /// regardless of auto-on (so sound suppression works); only the system-Focus shortcut
    /// is gated on the auto-on toggle.
    func beginFocus() {
        isFocusing = true
        if autoOnSession {
            triggerSystemFocusShortcut(turnOn: true)
        }
    }

    /// End focusing — called when a block completes, is reset, or paused. Always pairs the
    /// OFF shortcut with whatever begin turned on.
    func endFocus() {
        guard isFocusing else { return }
        isFocusing = false
        if autoOnSession {
            triggerSystemFocusShortcut(turnOn: false)
        }
    }

    /// Fire the user-configured Shortcut, if any. We pass the on/off intent as input so a
    /// single shortcut can branch, but most users will just make it set a Focus on run.
    private func triggerSystemFocusShortcut(turnOn: Bool) {
        let name = systemFocusShortcutName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }

        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "run-shortcut"
        components.queryItems = [
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "input", value: "text"),
            URLQueryItem(name: "text", value: turnOn ? "on" : "off"),
        ]
        guard let url = components.url else { return }
        // Opens the Shortcuts app to run the named shortcut. No-op if it doesn't exist.
        Platform.open(url)
    }
}
