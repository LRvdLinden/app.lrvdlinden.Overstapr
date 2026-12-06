import SwiftUI
import SwiftData

struct EnergyView: View {
    @Environment(DataStore.self) private var store
    @Environment(\.modelContext) private var context
    @Query private var contracts: [Contract]

    @AppStorage("profile.postcode") private var postcode = ""
    @AppStorage("profile.houseNumber") private var houseNumber = ""
    @AppStorage("profile.kwh") private var kwh: Double = 2_700
    @AppStorage("profile.gas") private var gas: Double = 1_100
    @AppStorage("energy.contractType") private var typeRaw = ContractType.fixed1.rawValue

    @State private var editingUsage = false
    @State private var confirmOffer: EnergyOffer?
    @State private var web: IdentifiableURL?
    @State private var startedSwitch = false

    private var type: Binding<ContractType> {
        Binding(get: { ContractType(rawValue: typeRaw) ?? .fixed1 }, set: { typeRaw = $0.rawValue })
    }

    private var current: Contract? { contracts.first { $0.category == .energie } }
    private var currentYearly: Double? { current.flatMap { $0.monthlyCost > 0 ? $0.monthlyCost * 12 : nil } }

    private var offers: [EnergyOffer] {
        store.data.energy.offers
            .filter { $0.contractType == type.wrappedValue }
            .sorted { $0.yearlyCost(kwh: kwh, gas: gas) < $1.yearlyCost(kwh: kwh, gas: gas) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                usageButton
                PillPicker(items: ContractType.allCases, label: { $0.label }, selection: type)

                if !store.data.energy.isLive {
                    comingSoon
                } else if offers.isEmpty {
                    ContentUnavailableView("Geen aanbiedingen", systemImage: "bolt.slash",
                                           description: Text("Er zijn nu geen \(type.wrappedValue.longLabel.lowercased())-contracten beschikbaar."))
                        .card()
                } else {
                    bestCard(offers[0])
                    if offers.count > 1 {
                        HStack {
                            Text("Ook goed").sectionLabel()
                            Spacer()
                            Text("\(offers.count) aanbiedingen").font(.caption).foregroundStyle(Theme.muted)
                        }
                        .padding(.top, 4)
                        VStack(spacing: 0) {
                            ForEach(offers.dropFirst().prefix(12)) { o in
                                Button { confirmOffer = o } label: { row(o) }.buttonStyle(.plain)
                                if o.id != offers.dropFirst().prefix(12).last?.id { Divider().overlay(Theme.line).padding(.leading, 64) }
                            }
                        }
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
                    }
                    footer
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 32)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Energie")
        .navigationBarTitleDisplayMode(.large)
        .refreshable { await store.refresh() }
        .sheet(isPresented: $editingUsage) { UsageSheet() }
        .sheet(item: $web) { SafariView(url: $0.url).ignoresSafeArea() }
        .confirmationDialog("Overstappen naar \(confirmOffer?.providerName ?? "")?", isPresented: Binding(
            get: { confirmOffer != nil }, set: { if !$0 { confirmOffer = nil } }), titleVisibility: .visible) {
            Button("Ga naar \(confirmOffer?.providerName ?? "aanbieder")") { if let o = confirmOffer { startSwitch(o) } }
            Button("Annuleer", role: .cancel) { confirmOffer = nil }
        } message: {
            Text("Je rondt de overstap af op de site van de aanbieder. Overstapr houdt daarna de stappen voor je bij.")
        }
        .sensoryFeedback(.success, trigger: startedSwitch)
    }

    // MARK: Onderdelen

    private var usageButton: some View {
        Button { editingUsage = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(Theme.muted)
                Text(usageText).font(.subheadline).foregroundStyle(Theme.text).lineLimit(2)
                Spacer()
                Text("Wijzig").font(.subheadline.weight(.bold)).foregroundStyle(Theme.accent)
            }
            .card(padding: 12)
        }
        .buttonStyle(.plain)
    }

    private var usageText: String {
        let address = postcode.isEmpty ? "Geen adres" : "\(postcode) \(houseNumber)"
        return "\(address) · \(Format.number(kwh)) kWh · \(Format.number(gas)) m³"
    }

    private func bestCard(_ o: EnergyOffer) -> some View {
        let yearly = o.yearlyCost(kwh: kwh, gas: gas)
        let provider = store.provider(id: o.providerId)
        let saving = currentYearly.map { $0 - yearly }
        let maxValue = max(yearly, currentYearly ?? yearly)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ProviderLogo(name: o.providerName, logo: provider?.logo, category: .energie, size: 46)
                VStack(alignment: .leading, spacing: 1) {
                    Text("BESTE DEAL").font(.caption2.weight(.heavy)).tracking(0.8).foregroundStyle(Category.energie.color)
                    Text(o.providerName).font(.headline.weight(.heavy)).foregroundStyle(Theme.text)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(Format.euro(yearly / 12, decimals: false))
                        .font(.system(size: 26, weight: .heavy, design: .rounded)).monospacedDigit().foregroundStyle(Theme.text)
                    Text("per maand").font(.caption2).foregroundStyle(Theme.muted)
                }
            }

            if let currentYearly {
                VStack(spacing: 8) {
                    barRow(label: "Nu", value: currentYearly / 12, fraction: currentYearly / maxValue, color: Theme.track, bold: false)
                    barRow(label: "Nieuw", value: yearly / 12, fraction: yearly / maxValue, color: Category.energie.chartColor, bold: true)
                }
            }

            HStack(spacing: 8) {
                stat("BESPARING", saving.map { $0 > 0 ? "\(Format.euro($0, decimals: false))/jr" : "—" } ?? "—",
                     color: (saving ?? 0) > 0 ? Category.energie.color : Theme.text)
                stat("STROOM", o.kwhPrice.map { Format.euro($0) } ?? "—")
                stat("GAS", o.gasPrice.map { Format.euro($0) } ?? "—")
            }

            if o.green { Chip(text: "Groene stroom", color: Category.energie.color, background: Category.energie.tint) }

            Button("Overstappen naar \(o.providerName)") { confirmOffer = o }
                .buttonStyle(CTAButtonStyle())
        }
        .card(padding: 18, border: Category.energie.chartColor.opacity(0.45))
    }

    private func barRow(label: String, value: Double, fraction: Double, color: Color, bold: Bool) -> some View {
        HStack(spacing: 10) {
            Text(label).font(.caption.weight(bold ? .heavy : .semibold))
                .foregroundStyle(bold ? Category.energie.color : Theme.muted)
                .frame(width: 46, alignment: .leading)
            ProgressBar(fraction: fraction, color: color, height: 10)
            Text(Format.euro(value, decimals: false)).font(.footnote.weight(bold ? .heavy : .semibold)).monospacedDigit()
                .foregroundStyle(bold ? Theme.text : Theme.muted)
                .frame(width: 58, alignment: .trailing)
        }
    }

    private func stat(_ title: String, _ value: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.muted)
            Text(value).font(.subheadline.weight(.heavy)).monospacedDigit().foregroundStyle(color)
                .minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func row(_ o: EnergyOffer) -> some View {
        let yearly = o.yearlyCost(kwh: kwh, gas: gas)
        let saving = currentYearly.map { $0 - yearly }
        return HStack(spacing: 12) {
            ProviderLogo(name: o.providerName, logo: store.provider(id: o.providerId)?.logo, category: .energie, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(o.providerName).font(.body.weight(.bold)).foregroundStyle(Theme.text)
                Text([o.contractType.longLabel, o.green ? "groen" : nil].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.euro(yearly / 12, decimals: false)).font(.body.weight(.heavy)).monospacedDigit().foregroundStyle(Theme.text)
                if let saving, saving > 0 {
                    Text("− \(Format.euro(saving, decimals: false))/jr").font(.caption2.weight(.bold)).foregroundStyle(Category.energie.color)
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("Schatting op basis van je verbruik, incl. btw en vaste leveringskosten.")
            if let date = store.data.energy.updatedAt { Text("Tarieven bijgewerkt \(Format.date(date)).") }
            AffiliateNote().padding(.top, 4)
        }
        .font(.caption2).foregroundStyle(Theme.muted)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    private var comingSoon: some View {
        VStack(spacing: 14) {
            Image(systemName: "bolt.badge.clock.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Category.energie.color)
            Text("Energietarieven komen binnenkort")
                .font(.title3.weight(.heavy)).foregroundStyle(Theme.text)
            Text("We koppelen de actuele tarieven van alle energieleveranciers. Zodra ze binnen zijn, zie je hier direct wat je bespaart bij jouw verbruik.")
                .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            if let url = store.data.comparators.url(for: .energie, postcode: postcode, houseNumber: houseNumber) {
                Button("Vergelijk nu via de energievergelijker") { web = IdentifiableURL(url: url) }
                    .buttonStyle(CTAButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .card(padding: 24)
    }

    private func startSwitch(_ o: EnergyOffer) {
        let yearly = o.yearlyCost(kwh: kwh, gas: gas)
        let saving = max(0, (currentYearly ?? yearly) - yearly)
        let record = SwitchRecord(category: .energie, fromProvider: current?.providerName ?? "",
                                  toProvider: o.providerName, toProviderID: o.providerId,
                                  yearlySaving: saving, newMonthlyCost: yearly / 12, startDate: current?.endDate)
        context.insert(record)
        startedSwitch.toggle()
        confirmOffer = nil
        if let url = o.url ?? store.provider(id: o.providerId)?.url { web = IdentifiableURL(url: url) }
    }
}

/// Adres en verbruik aanpassen.
struct UsageSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("profile.postcode") private var postcode = ""
    @AppStorage("profile.houseNumber") private var houseNumber = ""
    @AppStorage("profile.kwh") private var kwh: Double = 2_700
    @AppStorage("profile.gas") private var gas: Double = 1_100

    var body: some View {
        NavigationStack {
            Form {
                Section("Adres") {
                    TextField("Postcode", text: $postcode)
                        .textInputAutocapitalization(.characters)
                        .textContentType(.postalCode)
                    TextField("Huisnummer", text: $houseNumber)
                        .keyboardType(.numbersAndPunctuation)
                }
                Section {
                    LabeledContent("Stroom (kWh per jaar)") {
                        TextField("kWh", value: $kwh, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Gas (m³ per jaar)") {
                        TextField("m³", value: $gas, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                } header: {
                    Text("Verbruik")
                } footer: {
                    Text("Je jaarverbruik staat op je jaarafrekening of in de app van je leverancier. Geen gas? Vul 0 in.")
                }
            }
            .navigationTitle("Adres en verbruik")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
