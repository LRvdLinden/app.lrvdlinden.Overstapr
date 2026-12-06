import SwiftUI
import SwiftData

/// Zorgverzekering: alleen informeren en doorverwijzen naar een vergelijker met AFM-vergunning — geen eigen advies.
struct ZorgView: View {
    @Environment(DataStore.self) private var store
    @Query private var contracts: [Contract]
    @AppStorage("reminder.zorg") private var reminder = false
    @State private var web: IdentifiableURL?
    @State private var addingPolicy = false

    private let season = ZorgSeason.upcoming()
    private var current: Contract? { contracts.first { $0.category == .zorg } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                seasonCard
                policyCard
                timeline

                if let url = store.data.comparators.url(for: .zorg) {
                    Button { web = IdentifiableURL(url: url) } label: {
                        Label("Vergelijk zorgverzekeringen", systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(CTAButtonStyle(color: Category.zorg.chartColor, foreground: Theme.onCTA))
                } else {
                    ContentUnavailableView("Vergelijker komt binnenkort", systemImage: "heart.text.square",
                                           description: Text("Straks vergelijk je hier alle zorgverzekeringen via een onafhankelijke vergelijker."))
                        .card()
                }

                Toggle(isOn: $reminder) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Elk jaar herinneren").font(.body.weight(.bold)).foregroundStyle(Theme.text)
                        Text("Op 15 november, als de nieuwe premies bekend zijn").font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                .tint(Category.zorg.chartColor)
                .card(padding: 14)

                Text("Overstapr geeft geen advies over verzekeringen. Je vergelijkt en sluit af bij een onafhankelijke vergelijker met een AFM-vergunning.")
                    .font(.caption2).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20).padding(.bottom, 32)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Zorgverzekering")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $web) { SafariView(url: $0.url).ignoresSafeArea() }
        .sheet(isPresented: $addingPolicy) { ContractEditView(contract: nil, preset: .zorg) }
        .onChange(of: reminder) { _, on in
            Task {
                if on {
                    let allowed = await Reminders.requestAuthorization()
                    if !allowed { reminder = false; return }
                }
                Reminders.setZorgReminder(on)
            }
        }
    }

    private var seasonCard: some View {
        HStack(spacing: 18) {
            if season.isOpen() {
                CountdownRing(days: season.daysLeft(), fraction: season.remainingFraction(), color: Category.zorg.chartColor)
            } else {
                CountdownRing(days: max(0, Format.daysUntil(season.premiumsKnown)), fraction: 1, color: Theme.track)
            }
            VStack(alignment: .leading, spacing: 6) {
                Chip(text: season.isOpen() ? "OVERSTAPPERIODE" : "NOG NIET OPEN",
                     color: Category.zorg.color, background: Category.zorg.tint)
                Text(season.isOpen() ? "Opzeggen kan t/m 31 december" : "Overstappen kan vanaf \(Format.date(season.premiumsKnown))")
                    .font(.headline.weight(.heavy)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Je nieuwe verzekeraar zegt je oude polis voor je op.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18, border: Category.zorg.chartColor.opacity(0.4))
    }

    @ViewBuilder
    private var policyCard: some View {
        if let current {
            VStack(alignment: .leading, spacing: 12) {
                Text("Jouw polis").sectionLabel()
                HStack(spacing: 12) {
                    ProviderLogo(name: current.providerName.isEmpty ? "Zorg" : current.providerName,
                                 logo: store.provider(id: current.providerID)?.logo ?? store.provider(named: current.providerName)?.logo,
                                 category: .zorg, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(current.providerName.isEmpty ? "Zorgverzekering" : current.providerName)
                            .font(.body.weight(.bold)).foregroundStyle(Theme.text)
                        if !current.productName.isEmpty {
                            Text(current.productName).font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                    Spacer()
                    Text("\(Format.euro(current.monthlyCost)) p/m").font(.headline.weight(.heavy)).monospacedDigit().foregroundStyle(Theme.text)
                }
            }
            .card()
        } else {
            Button { addingPolicy = true } label: {
                HStack {
                    Image(systemName: "plus.circle.fill").foregroundStyle(Category.zorg.color)
                    Text("Voeg je huidige zorgverzekering toe").font(.body.weight(.bold)).foregroundStyle(Theme.text)
                    Spacer()
                }
                .card(padding: 14)
            }
            .buttonStyle(.plain)
        }
    }

    private var timeline: some View {
        let now = Date.now
        let steps: [(String, Date)] = [
            ("Nieuwe premies bekend", season.premiumsKnown),
            ("Vergelijken en afsluiten", season.premiumsKnown),
            ("Laatste dag opzeggen", season.cancelDeadline),
            ("Nieuwe polis gaat in", season.newPolicyStart),
        ]
        let currentIndex: Int = {
            if now < season.premiumsKnown { return 0 }
            if now <= season.cancelDeadline { return 1 }
            return 3
        }()
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        Circle()
                            .fill(i < currentIndex ? Category.zorg.chartColor : Theme.surface)
                            .overlay(Circle().strokeBorder(i <= currentIndex ? Category.zorg.chartColor : Theme.track, lineWidth: 2))
                            .frame(width: 14, height: 14)
                            .padding(.top, 3)
                        if i < steps.count - 1 {
                            Rectangle().fill(i < currentIndex ? Category.zorg.chartColor : Theme.track)
                                .frame(width: 2).frame(minHeight: 22)
                        }
                    }
                    HStack {
                        Text(step.0).font(.subheadline.weight(.bold))
                            .foregroundStyle(i == currentIndex ? Theme.text : Theme.muted)
                        Spacer()
                        Text(i == 1 && currentIndex == 1 ? "nu" : Format.date(step.1))
                            .font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                    }
                    .padding(.bottom, 14)
                }
            }
        }
        .card(padding: 16)
        .accessibilityElement(children: .combine)
    }
}
