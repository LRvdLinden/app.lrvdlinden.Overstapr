import SwiftUI
import SwiftData
import UserNotifications

@main
struct OverstaprApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("ui.appearance") private var appearance: AppearanceSetting = .system

    @State private var store = DataStore()
    @State private var lock = AppLock()
    @State private var router = Router()

    let container: ModelContainer = {
        let schema = Schema([Contract.self, SwitchRecord.self])
        let cloud = ModelConfiguration(schema: schema, cloudKitDatabase: .private(Config.cloudKitContainer))
        if let c = try? ModelContainer(for: schema, configurations: [cloud]) { return c }
        // Zonder iCloud (bv. niet ingelogd of in de simulator) lokaal opslaan.
        let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        return try! ModelContainer(for: schema, configurations: [local])
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(lock)
                .environment(router)
                .preferredColorScheme(appearance.colorScheme)
                .tint(Theme.accent)
                .onOpenURL { router.handle($0) }
                .onReceive(NotificationCenter.default.publisher(for: .openDeepLink)) { note in
                    if let url = note.object as? URL { router.handle(url) }
                }
        }
        .modelContainer(container)
    }
}

extension Notification.Name {
    static let openDeepLink = Notification.Name("overstapr.openDeepLink")
}

/// Vangt tikken op meldingen op en stuurt de deep link door.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if let s = response.notification.request.content.userInfo["url"] as? String, let url = URL(string: s) {
            await MainActor.run { NotificationCenter.default.post(name: .openDeepLink, object: url) }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

/// Navigatie tussen tabbladen en deep links (overstapr://energie, …/zorg, …/internet, …/mobiel, …/overstappen).
@MainActor
@Observable
final class Router {
    enum Tab: Hashable { case overview, compare, switches, settings }

    var tab: Tab = .overview
    var comparePath: [Category] = []

    func open(_ category: Category) {
        tab = .compare
        comparePath = [category]
    }

    func handle(_ url: URL) {
        guard url.scheme == Config.urlScheme else { return }
        let target = url.host ?? url.pathComponents.dropFirst().first ?? ""
        if let category = Category(rawValue: target) {
            open(category)
        } else {
            switch target {
            case "overstappen": tab = .switches
            case "instellingen": tab = .settings
            default: tab = .overview
            }
        }
    }
}
