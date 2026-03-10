// Cross-platform shim so the shared model/view code compiles on both macOS and iOS.
// macOS uses AppKit (NSColor/NSSound/NSWorkspace); iOS uses UIKit equivalents.

import SwiftUI

#if os(macOS)
import AppKit
typealias PlatformColor = NSColor
#else
import UIKit
import AudioToolbox
typealias PlatformColor = UIColor
#endif

extension Color {
    // Semantic background colors. AppKit has named system colors (controlBackground,
    // textBackground, windowBackground); iOS uses its grouped-background family.
    static var platformControlBackground: Color {
        #if os(macOS)
        return Color(NSColor.controlBackgroundColor)
        #else
        return Color(UIColor.secondarySystemBackground)
        #endif
    }

    static var platformTextBackground: Color {
        #if os(macOS)
        return Color(NSColor.textBackgroundColor)
        #else
        return Color(UIColor.tertiarySystemBackground)
        #endif
    }

    static var platformWindowBackground: Color {
        #if os(macOS)
        return Color(NSColor.windowBackgroundColor)
        #else
        return Color(UIColor.systemBackground)
        #endif
    }
}

enum Platform {
    /// Open a URL (used for the DND Shortcuts trigger).
    static func open(_ url: URL) {
        #if os(macOS)
        NSWorkspace.shared.open(url)
        #else
        UIApplication.shared.open(url)
        #endif
    }

    /// Play the session-complete chime. macOS has a named system sound; on iOS we
    /// fire a standard system sound.
    static func playChime() {
        #if os(macOS)
        if let sound = NSSound(named: NSSound.Name("Glass")) {
            sound.play()
        } else {
            NSSound.beep()
        }
        #else
        // 1057 = "Tink"-style system sound; no extra entitlement needed.
        AudioServicesPlaySystemSound(1057)
        #endif
    }
}
