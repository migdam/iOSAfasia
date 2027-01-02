//
//  Palette.swift
//  AphasiaTherapy
//
//  The colors of the app as plain numbers, so that their contrast can be tested.
//
//  Text has a contrast of at least 4.5:1 with what is behind it (WCAG AA), and at
//  least 7:1 (AAA) with high contrast on. Edges of controls have at least 3:1.
//

import Foundation

struct RGB: Equatable {
    let red: Double, green: Double, blue: Double // 0...1

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xff) / 255
        green = Double((hex >> 8) & 0xff) / 255
        blue = Double(hex & 0xff) / 255
    }

    /// This color painted over another one with the given opacity.
    func over(_ background: RGB, opacity: Double) -> RGB {
        func mix(_ top: Double, _ bottom: Double) -> Double { top * opacity + bottom * (1 - opacity) }
        return RGB(red: mix(red, background.red), green: mix(green, background.green), blue: mix(blue, background.blue))
    }

    /// WCAG contrast ratio, from 1 to 21.
    func contrast(with other: RGB) -> Double {
        let lighter = max(luminance, other.luminance), darker = min(luminance, other.luminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private var luminance: Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

struct Palette: Equatable {
    let background: RGB
    let card: RGB
    let text: RGB
    let secondaryText: RGB
    /// Buttons and links.
    let accent: RGB
    /// Text on a button filled with `accent`.
    let onAccent: RGB
    let success: RGB
    let warning: RGB
    let error: RGB
    /// Edges of cards and controls.
    let border: RGB

    /// How strongly a colored card is tinted, e.g. the green one behind "Correct!".
    static let tintOpacity = 0.12

    func tinted(_ color: RGB) -> RGB { color.over(card, opacity: Self.tintOpacity) }

    static func make(dark: Bool, highContrast: Bool) -> Palette {
        switch (dark, highContrast) {
        case (false, false): return light
        case (true, false): return darkMode
        case (false, true): return lightHighContrast
        case (true, true): return darkHighContrast
        }
    }

    private static let light = Palette(
        background: RGB(0xF2F2F7), card: RGB(0xFFFFFF), text: RGB(0x111114), secondaryText: RGB(0x55555C),
        accent: RGB(0x0B57C2), onAccent: RGB(0xFFFFFF), success: RGB(0x17692D), warning: RGB(0x8A4700),
        error: RGB(0xB3261E), border: RGB(0x85858B)
    )

    private static let darkMode = Palette(
        background: RGB(0x000000), card: RGB(0x1C1C1E), text: RGB(0xFFFFFF), secondaryText: RGB(0xBEBEC6),
        accent: RGB(0x7DB5FF), onAccent: RGB(0x000000), success: RGB(0x6CD98A), warning: RGB(0xFFB454),
        error: RGB(0xFF9A91), border: RGB(0x84848C)
    )

    private static let lightHighContrast = Palette(
        background: RGB(0xFFFFFF), card: RGB(0xFFFFFF), text: RGB(0x000000), secondaryText: RGB(0x1C1C1E),
        accent: RGB(0x003A8C), onAccent: RGB(0xFFFFFF), success: RGB(0x0A4A1B), warning: RGB(0x5E3000),
        error: RGB(0x850D08), border: RGB(0x000000)
    )

    private static let darkHighContrast = Palette(
        background: RGB(0x000000), card: RGB(0x000000), text: RGB(0xFFFFFF), secondaryText: RGB(0xF2F2F7),
        accent: RGB(0xA8D0FF), onAccent: RGB(0x000000), success: RGB(0x8CF0A6), warning: RGB(0xFFD08A),
        error: RGB(0xFFBAB4), border: RGB(0xFFFFFF)
    )
}
