import SwiftUI
import UIKit

extension Color {
    /// Kleur met een aparte waarde voor licht en donker.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { trait in
            let v = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255,
                           green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }

    init(hex v: UInt32) {
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// Huisstijl van Overstapr: rustig licht thema en premium donker thema, met één kleur per categorie.
enum Theme {
    static let background = Color(light: 0xF4F6FA, dark: 0x0A0E1A)
    static let surface = Color(light: 0xFFFFFF, dark: 0x141A2B)
    static let surface2 = Color(light: 0xEEF1F6, dark: 0x1C2338)
    static let line = Color(light: 0xDCE3F0, dark: 0x232B42)
    static let text = Color(light: 0x0F172A, dark: 0xF5F7FB)
    static let muted = Color(light: 0x5B6474, dark: 0x9AA4B8)
    static let track = Color(light: 0xE3E7EF, dark: 0x2A3350)

    /// Tint van knoppen, schakelaars en links.
    static let accent = Color(light: 0x3F6212, dark: 0xC8F55A)
    /// Vlakke CTA-knop: altijd limoen met donkere tekst (goed leesbaar in beide modi).
    static let cta = Color(hex: 0xC8F55A)
    static let onCTA = Color(hex: 0x0A0E1A)

    static let radius: CGFloat = 22
}

/// De vier categorieën van vaste lasten.
enum Category: String, CaseIterable, Identifiable, Codable {
    case energie, zorg, internet, mobiel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .energie: "Energie"
        case .zorg: "Zorgverzekering"
        case .internet: "Internet & tv"
        case .mobiel: "Mobiel"
        }
    }

    var shortTitle: String {
        switch self {
        case .energie: "Energie"
        case .zorg: "Zorg"
        case .internet: "Internet"
        case .mobiel: "Mobiel"
        }
    }

    var symbol: String {
        switch self {
        case .energie: "bolt.fill"
        case .zorg: "heart.fill"
        case .internet: "wifi"
        case .mobiel: "simcard.fill"
        }
    }

    /// Kleur voor tekst en iconen (contrastrijk in licht en donker).
    var color: Color {
        switch self {
        case .energie: Color(light: 0x3F6212, dark: 0xC8F55A)
        case .zorg: Color(light: 0xBE123C, dark: 0xFF7A8A)
        case .internet: Color(light: 0x6D28D9, dark: 0xA78BFA)
        case .mobiel: Color(light: 0x0F766E, dark: 0x5EEAD4)
        }
    }

    /// Kleur voor grafieken en vlakken.
    var chartColor: Color {
        switch self {
        case .energie: Color(light: 0x84CC16, dark: 0xC8F55A)
        case .zorg: Color(light: 0xF43F5E, dark: 0xFF7A8A)
        case .internet: Color(light: 0x8B5CF6, dark: 0xA78BFA)
        case .mobiel: Color(light: 0x14B8A6, dark: 0x5EEAD4)
        }
    }

    var tint: Color { chartColor.opacity(0.16) }
}

/// Automatisch / Licht / Donker — keuze in Instellingen.
enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: LocalizedStringKey {
        switch self { case .system: "Automatisch"; case .light: "Licht"; case .dark: "Donker" }
    }
    var colorScheme: ColorScheme? {
        switch self { case .system: nil; case .light: .light; case .dark: .dark }
    }
}

// MARK: - Herbruikbare stijlen

struct CardStyle: ViewModifier {
    var padding: CGFloat = 16
    var borderColor: Color = Theme.line
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(borderColor, lineWidth: 1))
    }
}

extension View {
    func card(padding: CGFloat = 16, border: Color = Theme.line) -> some View {
        modifier(CardStyle(padding: padding, borderColor: border))
    }

    func sectionLabel() -> some View {
        self.font(.footnote.weight(.bold))
            .foregroundStyle(Theme.muted)
            .textCase(.uppercase)
            .tracking(0.8)
    }
}

struct CTAButtonStyle: ButtonStyle {
    var color: Color = Theme.cta
    var foreground: Color = Theme.onCTA
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.heavy))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(color, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.bold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
