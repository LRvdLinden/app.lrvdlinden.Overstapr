import SwiftUI
import SwiftData

/// Contract toevoegen of bewerken.
struct ContractEditView: View {
    let contract: Contract?
    var preset: Category = .energie

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(DataStore.self) private var store

    @State private var category: Category = .energie
    @State private var providerName = ""
    @State private var providerID: String?
    @State private var productName = ""
    @State private var monthlyCost: Double?
    @State private var hasEndDate = false
    @State private var endDate = Calendar.current.date(byAdding: .month, value: 6, to: .now)!
    @State private var notes = ""
    @State private var confirmDelete = false
    @State private var saved = false

    private var suggestions: [Provider] {
        let all = store.providers(in: category)
        guard !providerName.isEmpty else { return Array(all.prefix(8)) }
        return all.filter { $0.name.localizedCaseInsensitiveContains(providerName) && $0.name != providerName }.prefix(8).map { $0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Soort", selection: $category) {
                        ForEach(Category.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                }
                Section {
                    TextField("Aanbieder", text: $providerName)
                        .textInputAutocapitalization(.words)
                        .onChange(of: providerName) { _, new in
                            if store.providers(in: category).first(where: { $0.name == new }) == nil { providerID = nil }
                        }
                    if !suggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(suggestions) { p in
                                    Button {
                                        providerName = p.name
                                        providerID = p.id
                                    } label: {
                                        HStack(spacing: 6) {
                                            ProviderLogo(name: p.name, logo: p.logo, category: p.category, size: 24)
                                            Text(p.name).font(.footnote.weight(.semibold))
                                        }
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(Theme.surface2, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }
                    TextField(productPlaceholder, text: $productName)
                } header: { Text("Aanbieder") }

                Section {
                    LabeledContent("Per maand") {
                        TextField("€ 0,00", value: $monthlyCost, format: .currency(code: "EUR").locale(Locale(identifier: "nl_NL")))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    Toggle("Einddatum contract", isOn: $hasEndDate)
                    if hasEndDate {
                        DatePicker("Loopt af op", selection: $endDate, displayedComponents: .date)
                            .environment(\.locale, Locale(identifier: "nl_NL"))
                    }
                } header: {
                    Text("Kosten")
                } footer: {
                    if hasEndDate { Text("Je krijgt 30 en 7 dagen van tevoren een melding.") }
                }

                Section("Notitie") {
                    TextField("Bijvoorbeeld klantnummer of bijzonderheden", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }

                if contract != nil {
                    Section {
                        Button("Contract verwijderen", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(contract == nil ? "Contract toevoegen" : "Contract bewerken")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") { save() }.disabled((monthlyCost ?? 0) <= 0).fontWeight(.bold)
                }
            }
            .confirmationDialog("Dit contract verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Verwijder", role: .destructive) {
                    if let contract {
                        Reminders.cancel(for: contract.id)
                        context.delete(contract)
                    }
                    dismiss()
                }
            }
            .sensoryFeedback(.success, trigger: saved)
            .onAppear(perform: load)
        }
    }

    private var productPlaceholder: String {
        switch category {
        case .energie: "Product, bv. vast 1 jaar groen"
        case .zorg: "Polis, bv. basis + tand"
        case .internet: "Pakket, bv. glasvezel 500 + tv"
        case .mobiel: "Bundel, bv. 20 GB"
        }
    }

    private func load() {
        guard let c = contract else { category = preset; return }
        category = c.category
        providerName = c.providerName
        providerID = c.providerID
        productName = c.productName
        monthlyCost = c.monthlyCost
        notes = c.notes
        if let end = c.endDate { hasEndDate = true; endDate = end }
    }

    private func save() {
        let target: Contract
        if let contract {
            target = contract
        } else {
            target = Contract(category: category, providerName: "", monthlyCost: 0)
            context.insert(target)
        }
        target.category = category
        target.providerName = providerName.trimmingCharacters(in: .whitespaces)
        target.providerID = providerID
        target.productName = productName.trimmingCharacters(in: .whitespaces)
        target.monthlyCost = monthlyCost ?? 0
        target.endDate = hasEndDate ? endDate : nil
        target.notes = notes
        saved.toggle()

        if hasEndDate {
            Task {
                if await Reminders.requestAuthorization() { Reminders.schedule(for: target) }
            }
        } else {
            Reminders.cancel(for: target.id)
        }
        dismiss()
    }
}
