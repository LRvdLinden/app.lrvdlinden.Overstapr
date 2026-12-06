import Foundation

enum Config {
    static let bundleID = "app.lrvdlinden.overstapr"
    static let appGroup = "group.app.lrvdlinden.overstapr"
    static let cloudKitContainer = "iCloud.app.lrvdlinden.overstapr"
    static let urlScheme = "overstapr"

    /// Data die de GitHub Action dagelijks bijwerkt (aanbieders, logo's, energietarieven).
    static let dataURL = URL(string: "https://raw.githubusercontent.com/LRvdLinden/app.lrvdlinden.Overstapr/main/data/overstapr.json")!

    static let website = URL(string: "https://overstapr.lrvdlinden.app")!
    static let privacyURL = URL(string: "https://overstapr.lrvdlinden.app/privacy")!
    static let supportURL = URL(string: "https://overstapr.lrvdlinden.app/support")!
}

enum Format {
    static func euro(_ v: Double, decimals: Bool = true) -> String {
        v.formatted(.currency(code: "EUR")
            .locale(Locale(identifier: "nl_NL"))
            .precision(.fractionLength(decimals ? 2 : 0)))
    }

    static func number(_ v: Double, decimals: Int = 0) -> String {
        v.formatted(.number.locale(Locale(identifier: "nl_NL")).precision(.fractionLength(decimals)))
    }

    static func date(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "nl_NL")))
    }

    static func dateWithYear(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "nl_NL")))
    }

    static func daysUntil(_ date: Date, from now: Date = .now) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
    }

    static func daysText(_ days: Int) -> String {
        days == 1 ? "1 dag" : "\(days) dagen"
    }
}
