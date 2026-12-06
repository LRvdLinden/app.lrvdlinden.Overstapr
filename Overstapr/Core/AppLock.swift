import Foundation
import LocalAuthentication
import Observation

/// Face ID / Touch ID / toegangscode-vergrendeling.
@MainActor
@Observable
final class AppLock {
    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false

    var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "lock.enabled") }
        set { UserDefaults.standard.set(newValue, forKey: "lock.enabled"); if !newValue { isLocked = false } }
    }

    init() {
        isLocked = UserDefaults.standard.bool(forKey: "lock.enabled")
    }

    var biometryName: String {
        let ctx = LAContext()
        _ = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch ctx.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "toegangscode"
        }
    }

    var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lockIfNeeded() {
        if isEnabled { isLocked = true }
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let ctx = LAContext()
        ctx.localizedCancelTitle = "Annuleer"
        do {
            if try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Ontgrendel Overstapr om je vaste lasten te bekijken.") {
                isLocked = false
            }
        } catch {
            // Gebruiker annuleerde; blijft vergrendeld.
        }
    }

    /// Bevestig met Face ID voordat de vergrendeling wordt aangezet.
    func verifyToEnable() async -> Bool {
        let ctx = LAContext()
        return (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Zet de vergrendeling van Overstapr aan.")) ?? false
    }
}
