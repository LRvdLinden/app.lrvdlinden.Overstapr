import SwiftUI
import SwiftData

struct OverviewView: View {
    @Environment(DataStore.self) private var store
    @Environment(Router.self) private var router
    @Query(sort: \Contract.createdAt) private var contracts: [Contract]

    @AppStorage("profile.kwh") private var kwh: Double = 2_700
    @AppStorage("profile.gas") private var gas: Double = 1_100

    @State private var editing: Contract?
    @State private var adding = false

    private var total: Double { contracts.reduce(0) { $0 + $1.monthlyCost } }

    private var slices: [DonutSlice] {
        Category.allCases.map { cat in
            DonutSlice(category: cat, value: contracts.filter { $0.category == cat }.reduce(0) { $0 + $1.monthlyCost })
        }
    }

    /// Echte besparing op energie, alleen als er live tarieven zijn én de gebruiker een energiecontract heeft.
    private var energySaving: Double? {
        guard store.data.energy.isLive,
              let current = contracts.first(where: { $0.category == .energie }), current.monthlyCost > 0,
              let best = store.data.energy.offers.map({ $0.yearlyCost(kwh: kwh, gas: gas) }).filter({ $0 > 0 }).min()
        else { return nil }
        let saving = current.monthlyCost * 12 - best
        return saving > 1 ? saving : nil
    }

    private var actions: [ActionItem] {
        var items: [ActionItem] = contracts.compactMap { c in
            guard let days = c.daysLeft, days >= 0, days <= 90 else { return nil }
            return ActionItem(category: c.category, days: days, caption: "tot je contract afloopt",
                              fraction: Double(days) / 90)
        }
        let season = ZorgSeason.upcoming()
        if season.isOpen() {
            items.append(ActionItem(category: .zorg, days: season.daysLeft(), caption: "om over te stappen",
                                    fraction: season.remainingFraction()))
        }
        return items.sorted { $0.days < $1.days }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if contracts.isEmpty {
                        emptyState
                    } else {
                        summaryCard
                        if !actions.isEmpty { actionSection }
                        contractsSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .refreshable { await store.refresh() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $adding) { ContractEditView(contract: nil) }
            .sheet(item: $editing) { ContractEditView(contract: $0) }
        }
    }

    // MARK: Onderdelen

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                Text("Vaste lasten").font(.largeTitle.weight(.heavy)).foregroundStyle(Theme.text)
            }
            Spacer()
            Button { adding = true } label: {
                Image(systemName: "plus")
                    .font(.headline.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            }
            .accessibilityLabel("Contract toevoegen")
        }
        .padding(.top, 12)
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: "Goedemorgen"
        case 12..<18: "Goedemiddag"
        default: "Goedenavond"
        }
    }

    private var summaryCard: some View {
        VStack(spacing: 18) {
            HStack(spacing: 20) {
                ZStack {
                    DonutChart(slices: slices)
                    VStack(spacing: 0) {
                        Text("per jaar").font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted)
                        Text(Format.euro(total * 12, decimals: false))
                            .font(.headline.weight(.heavy)).monospacedDigit()
                            .foregroundStyle(Theme.text)
                            .minimumScaleFactor(0.7).lineLimit(1)
                    }
                    .padding(.horizontal, 22)
                }
                .frame(width: 132, height: 132)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Per jaar \(Format.euro(total * 12, decimals: false))")

                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Per maand").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                        Text(Format.euro(total))
                            .font(.system(size: 28, weight: .heavy, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Theme.text)
                            .minimumScaleFactor(0.6).lineLimit(1)
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 6) {
                        ForEach(Category.allCases) { cat in
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 3).fill(cat.chartColor).frame(width: 8, height: 8)
                                Text(cat.shortTitle).font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }
            }

            if let saving = energySaving {
                Button { router.open(.energie) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "chart.line.downtrend.xyaxis").font(.title3.weight(.bold))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Bespaar tot \(Format.euro(saving, decimals: false)) per jaar").font(.body.weight(.heavy))
                            Text("Op je energiecontract").font(.caption.weight(.semibold)).opacity(0.75)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.body.weight(.bold))
                    }
                    .foregroundStyle(Theme.onCTA)
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .background(Theme.cta, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .card(padding: 20)
    }

    private var actionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Actie nodig").sectionLabel()
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(actions) { item in
                    Button { router.open(item.category) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.category.shortTitle.uppercased())
                                .font(.caption.weight(.heavy)).foregroundStyle(item.category.color)
                            Text(Format.daysText(item.days))
                                .font(.system(size: 26, weight: .heavy, design: .rounded)).monospacedDigit()
                                .foregroundStyle(Theme.text)
                                .minimumScaleFactor(0.7).lineLimit(1)
                            Text(item.caption).font(.caption).foregroundStyle(Theme.muted)
                            ProgressBar(fraction: item.fraction, color: item.category.chartColor, height: 4)
                                .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: 14)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var contractsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Mijn contracten").sectionLabel()
            VStack(spacing: 0) {
                ForEach(contracts) { c in
                    Button { editing = c } label: { ContractRow(contract: c) }
                        .buttonStyle(.plain)
                    if c.id != contracts.last?.id { Divider().overlay(Theme.line).padding(.leading, 68) }
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            OverstaprMark(size: 72)
            VStack(spacing: 6) {
                Text("Breng je vaste lasten in kaart")
                    .font(.title3.weight(.heavy)).foregroundStyle(Theme.text)
                Text("Voeg je energie, zorgverzekering, internet en mobiel toe. Dan zie je wat je betaalt, wanneer je kunt overstappen en waar je kunt besparen.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            Button("Eerste contract toevoegen") { adding = true }
                .buttonStyle(CTAButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .card(padding: 24)
        .padding(.top, 12)
    }
}

struct ActionItem: Identifiable {
    let category: Category
    let days: Int
    let caption: String
    let fraction: Double
    var id: String { "\(category.rawValue)-\(days)-\(caption)" }
}

struct ContractRow: View {
    @Environment(DataStore.self) private var store
    let contract: Contract

    var body: some View {
        let provider = store.provider(id: contract.providerID) ?? store.provider(named: contract.providerName)
        HStack(spacing: 12) {
            ProviderLogo(name: contract.providerName.isEmpty ? contract.category.title : contract.providerName,
                         logo: provider?.logo, category: contract.category, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(contract.category.title).font(.body.weight(.bold)).foregroundStyle(Theme.text)
                Text(subtitle).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.euro(contract.monthlyCost)).font(.body.weight(.heavy)).monospacedDigit().foregroundStyle(Theme.text)
                if let tag { Text(tag.0).font(.caption2.weight(.bold)).foregroundStyle(tag.1) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        [contract.providerName, contract.productName].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var tag: (String, Color)? {
        guard let end = contract.endDate, let days = contract.daysLeft else { return nil }
        if days < 0 { return ("Verlopen", Theme.muted) }
        if days <= 90 { return ("Loopt af \(Format.date(end))", contract.category.color) }
        return ("Tot \(Format.date(end))", Theme.muted)
    }
}
