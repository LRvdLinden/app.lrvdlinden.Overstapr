import Foundation
import UserNotifications

/// Lokale meldingen: afloopdatums van contracten en de jaarlijkse zorgherinnering.
enum Reminders {
    static let zorgID = "reminder.zorg.yearly"

    /// Vraagt toestemming. Alleen aanroepen op een logisch moment (meldingen aanzetten of een afloopdatum invullen).
    @discardableResult
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    /// Plant meldingen 30 en 7 dagen voor het einde van een contract.
    static func schedule(for contract: Contract) {
        let center = UNUserNotificationCenter.current()
        cancel(for: contract.id)
        guard let end = contract.endDate else { return }
        for days in [30, 7] {
            guard let fire = Calendar.current.date(byAdding: .day, value: -days, to: end),
                  fire > .now else { continue }
            var comps = Calendar.current.dateComponents([.year, .month, .day], from: fire)
            comps.hour = 10
            let content = UNMutableNotificationContent()
            content.title = "\(contract.category.title) loopt over \(days) dagen af"
            content.body = contract.providerName.isEmpty
                ? "Vergelijk nu en voorkom dat je automatisch duurder uit bent."
                : "Je contract bij \(contract.providerName) loopt af. Vergelijk nu en stap op tijd over."
            content.sound = .default
            content.userInfo = ["url": "\(Config.urlScheme)://\(contract.category.rawValue)"]
            let request = UNNotificationRequest(identifier: "contract.\(contract.id.uuidString).\(days)",
                                                content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            center.add(request)
        }
    }

    static func cancel(for id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["contract.\(id.uuidString).30", "contract.\(id.uuidString).7"])
    }

    static func setZorgReminder(_ on: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [zorgID])
        guard on else { return }
        let content = UNMutableNotificationContent()
        content.title = "De nieuwe zorgpremies zijn bekend"
        content.body = "Vergelijk je zorgverzekering. Overstappen kan tot en met 31 december."
        content.sound = .default
        content.userInfo = ["url": "\(Config.urlScheme)://zorg"]
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(month: 11, day: 15, hour: 10), repeats: true)
        center.add(UNNotificationRequest(identifier: zorgID, content: content, trigger: trigger))
    }
}
