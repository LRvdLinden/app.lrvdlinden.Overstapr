import Foundation
import SwiftData

/// Een vast contract van de gebruiker. Alle velden hebben een standaardwaarde (eis van CloudKit).
@Model
final class Contract {
    var id: UUID = UUID()
    var categoryRaw: String = Category.energie.rawValue
    var providerName: String = ""
    var providerID: String?
    var productName: String = ""
    var monthlyCost: Double = 0
    var endDate: Date?
    var notes: String = ""
    var createdAt: Date = Date()

    init(category: Category, providerName: String, providerID: String? = nil, productName: String = "",
         monthlyCost: Double, endDate: Date? = nil, notes: String = "") {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.providerName = providerName
        self.providerID = providerID
        self.productName = productName
        self.monthlyCost = monthlyCost
        self.endDate = endDate
        self.notes = notes
        self.createdAt = .now
    }

    var category: Category {
        get { Category(rawValue: categoryRaw) ?? .energie }
        set { categoryRaw = newValue.rawValue }
    }

    var daysLeft: Int? { endDate.map { Format.daysUntil($0) } }
}

/// Een overstap die de gebruiker via Overstapr heeft gestart. De gebruiker vinkt de stappen zelf af,
/// want de status bij de aanbieder kunnen we niet uitlezen.
@Model
final class SwitchRecord {
    var id: UUID = UUID()
    var categoryRaw: String = Category.energie.rawValue
    var fromProvider: String = ""
    var toProvider: String = ""
    var toProviderID: String?
    var yearlySaving: Double = 0
    var newMonthlyCost: Double = 0
    var requestedAt: Date = Date()
    var startDate: Date?
    var confirmed: Bool = false
    var oldCancelled: Bool = false
    var completed: Bool = false

    init(category: Category, fromProvider: String, toProvider: String, toProviderID: String?,
         yearlySaving: Double, newMonthlyCost: Double, startDate: Date?) {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.fromProvider = fromProvider
        self.toProvider = toProvider
        self.toProviderID = toProviderID
        self.yearlySaving = yearlySaving
        self.newMonthlyCost = newMonthlyCost
        self.requestedAt = .now
        self.startDate = startDate
    }

    var category: Category { Category(rawValue: categoryRaw) ?? .energie }

    var stepsDone: Int { 1 + (confirmed ? 1 : 0) + (oldCancelled ? 1 : 0) + (completed ? 1 : 0) }
}
