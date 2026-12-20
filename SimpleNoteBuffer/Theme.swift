import AppKit
import SwiftUI

/// The window's colours for one appearance.
struct Theme {
    let isDark: Bool
    /// The sheet of paper under the text.
    let page: Color
    /// The sheets below it, of which only the edges show.
    let pile: Color
    /// Over the window's glass, so that it isn't merely grey.
    let veil: Color
    let stroke: Color
    /// Base for glyphs and small text, used at reduced opacity.
    let ink: Color

    /// Every slot has a colour of its own, so that the one wanted is found by
    /// eye before its first line is read. Each is dark enough for a white
    /// number on it (3.2 : 1 and up), and light enough for a dark window.
    private static let hues: [UInt32] = [
        0xE5604D, 0xD07A24, 0xA8861C, 0x4A934D, 0x1C9184,
        0x2A86BD, 0x4A74D9, 0x7E62D3, 0xB457B0, 0xD4547F,
    ]

    static func hue(_ slot: Int) -> Color { Color(rgb: hues[slot % hues.count]) }

    static let dark = Theme(
        isDark: true,
        page: Color(rgb: 0x202126),
        pile: Color(rgb: 0x3A3C45),
        veil: Color(rgb: 0x15161B).opacity(0.5),
        stroke: .white.opacity(0.08),
        ink: .white
    )

    static let light = Theme(
        isDark: false,
        page: .white,
        pile: .white,
        veil: .white.opacity(0.35),
        stroke: .black.opacity(0.09),
        ink: .black
    )

    static func of(_ scheme: ColorScheme) -> Theme { scheme == .dark ? dark : light }
}

/// The choice in the View menu: follow macOS, or pin one.
enum AppearanceSetting: String, CaseIterable {
    case system, light, dark

    static let key = "appearance"

    static var current: AppearanceSetting {
        UserDefaults.standard.string(forKey: key).flatMap(AppearanceSetting.init) ?? .system
    }

    var title: String {
        switch self {
        case .system: return "Auto, as macOS"
        case .light:  return "Day"
        case .dark:   return "Night"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light:  return "sun.max"
        case .dark:   return "moon"
        }
    }

    /// The whole app wears it — the text view's own colours follow.
    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light:  NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:   NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(.sRGB,
                  red: Double((rgb >> 16) & 0xFF) / 255,
                  green: Double((rgb >> 8) & 0xFF) / 255,
                  blue: Double(rgb & 0xFF) / 255)
    }
}
