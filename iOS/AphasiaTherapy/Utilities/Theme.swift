//
//  Theme.swift
//  AphasiaTherapy
//
//  Colors, buttons and cards shared by all screens. Follows the light or dark mode,
//  high contrast, and the text size, from the device or from the app's settings.
//

import SwiftUI

extension Color {
    init(_ rgb: RGB) {
        self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

struct Theme {
    let palette: Palette
    let isHighContrast: Bool

    init(dark: Bool, highContrast: Bool) {
        palette = Palette.make(dark: dark, highContrast: highContrast)
        isHighContrast = highContrast
    }

    var background: Color { Color(palette.background) }
    var card: Color { Color(palette.card) }
    var text: Color { Color(palette.text) }
    var secondaryText: Color { Color(palette.secondaryText) }
    var accent: Color { Color(palette.accent) }
    var onAccent: Color { Color(palette.onAccent) }
    var success: Color { Color(palette.success) }
    var warning: Color { Color(palette.warning) }
    var error: Color { Color(palette.error) }
    var border: Color { Color(palette.border) }

    /// A soft version of the color, for the card behind text in that color.
    func tint(_ color: KeyPath<Palette, RGB>) -> Color {
        Color(palette.tinted(palette[keyPath: color]))
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme(dark: false, highContrast: false)
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

// MARK: - Applying the settings

/// Applies the chosen appearance and text size to everything inside.
struct AppAppearance: ViewModifier {
    @ObservedObject var settings: SettingsStore

    func body(content: Content) -> some View {
        content
            .modifier(ThemeProvider(highContrast: settings.preferences.highContrast))
            .modifier(MinimumTextSize(isLarge: settings.preferences.largeText))
            .preferredColorScheme(settings.preferences.appearance.colorScheme)
    }
}

private struct ThemeProvider: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    let highContrast: Bool

    func body(content: Content) -> some View {
        let theme = Theme(dark: colorScheme == .dark, highContrast: highContrast || contrast == .increased)
        content
            .environment(\.theme, theme)
            .tint(theme.accent)
    }
}

/// Makes text larger, but never smaller than the person has set on the device.
private struct MinimumTextSize: ViewModifier {
    let isLarge: Bool

    func body(content: Content) -> some View {
        #if targetEnvironment(macCatalyst)
        content
            .textStyle(.body) // for text without a style of its own
            .environment(\.macTextScale, isLarge ? 1.35 : 1)
        #else
        content.dynamicTypeSize((isLarge ? DynamicTypeSize.xxxLarge : .xSmall)...)
        #endif
    }
}

private struct MacTextScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

private extension EnvironmentValues {
    /// macOS has no text size that apps follow, so on a Mac the app scales text itself.
    var macTextScale: CGFloat {
        get { self[MacTextScaleKey.self] }
        set { self[MacTextScaleKey.self] = newValue }
    }
}

private struct TextStyleModifier: ViewModifier {
    @Environment(\.macTextScale) private var scale
    let style: Font.TextStyle

    func body(content: Content) -> some View {
        #if targetEnvironment(macCatalyst)
        content.font(.system(size: size * scale, weight: style == .headline ? .semibold : .regular))
        #else
        content.font(.system(style))
        #endif
    }

    /// The standard sizes on iOS.
    private var size: CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .subheadline: return 15
        default: return 17
        }
    }
}

extension View {
    /// Use this instead of `font`, so that the large-text setting works on a Mac as well.
    func textStyle(_ style: Font.TextStyle) -> some View {
        modifier(TextStyleModifier(style: style))
    }
}

extension AppPreferences.Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Buttons

/// The main action of a screen. Large, because precise tapping can be difficult.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundColor(isEnabled ? theme.onAccent : theme.secondaryText)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isEnabled ? theme.accent : theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isEnabled ? Color.clear : theme.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    var fillsWidth = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 56)
            .foregroundColor(theme.accent)
            .background(RoundedRectangle(cornerRadius: 14).fill(theme.card))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.accent, lineWidth: 1.5))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
    static var compactSecondary: SecondaryButtonStyle { SecondaryButtonStyle(fillsWidth: false) }
}

// MARK: - Cards and layout

private struct CardModifier: ViewModifier {
    @Environment(\.theme) private var theme
    let tint: KeyPath<Palette, RGB>?

    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(tint.map(theme.tint) ?? theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(theme.isHighContrast ? theme.border : Color.clear, lineWidth: 1)
            )
    }
}

extension View {
    /// Puts the content on a card, softly colored when a tint is given.
    func card(tint: KeyPath<Palette, RGB>? = nil) -> some View {
        modifier(CardModifier(tint: tint))
    }

    /// Keeps lines short and controls close together on an iPad or a Mac.
    func readableWidth(_ width: CGFloat = 640) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }
}
