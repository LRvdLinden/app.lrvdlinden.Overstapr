import Foundation

/// Samenvatting die de app in de App Group zet, zodat de widget hem kan tonen.
/// Dit bestand hoort bij zowel de app als de widget-extensie.
struct WidgetSummary: Codable, Equatable {
    struct Deadline: Codable, Equatable {
        let title: String
        let categoryRaw: String
        let date: Date
    }

    var monthlyTotal: Double
    var contractCount: Int
    var yearlySavingPotential: Double?
    var deadlines: [Deadline]
    var updatedAt: Date

    static let appGroup = "group.app.lrvdlinden.overstapr"
    static let key = "widget.summary"

    static let placeholder = WidgetSummary(monthlyTotal: 0, contractCount: 0, yearlySavingPotential: nil,
                                           deadlines: [], updatedAt: .now)

    static func load() -> WidgetSummary? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSummary.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.appGroup)?.set(data, forKey: Self.key)
    }
}
