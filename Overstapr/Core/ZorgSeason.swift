import Foundation

/// De jaarlijkse overstapperiode voor de zorgverzekering.
/// Verzekeraars maken de nieuwe premies uiterlijk 12 november bekend; opzeggen kan tot en met 31 december.
struct ZorgSeason {
    let premiumsKnown: Date
    let cancelDeadline: Date
    let newPolicyStart: Date

    init(year: Int = Calendar.current.component(.year, from: .now)) {
        let cal = Calendar.current
        premiumsKnown = cal.date(from: DateComponents(year: year, month: 11, day: 12))!
        cancelDeadline = cal.date(from: DateComponents(year: year, month: 12, day: 31))!
        newPolicyStart = cal.date(from: DateComponents(year: year + 1, month: 1, day: 1))!
    }

    /// Ligt vandaag in de overstapperiode?
    func isOpen(on date: Date = .now) -> Bool {
        let cal = Calendar.current
        let d = cal.startOfDay(for: date)
        return d >= cal.startOfDay(for: premiumsKnown) && d <= cancelDeadline
    }

    func daysLeft(from date: Date = .now) -> Int { max(0, Format.daysUntil(cancelDeadline, from: date)) }

    var totalDays: Int { Format.daysUntil(cancelDeadline, from: premiumsKnown) }

    /// Fractie van de periode die nog over is (0…1), voor de aftelring.
    func remainingFraction(from date: Date = .now) -> Double {
        guard totalDays > 0 else { return 0 }
        return min(1, max(0, Double(daysLeft(from: date)) / Double(totalDays)))
    }

    /// Eerstvolgende periode (dit jaar als die nog niet voorbij is, anders volgend jaar).
    static func upcoming(from date: Date = .now) -> ZorgSeason {
        let year = Calendar.current.component(.year, from: date)
        let thisYear = ZorgSeason(year: year)
        return date <= thisYear.cancelDeadline ? thisYear : ZorgSeason(year: year + 1)
    }
}
