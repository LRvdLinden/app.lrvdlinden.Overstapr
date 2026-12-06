import SwiftUI
import SwiftData

struct MobileView: View {
    @Environment(DataStore.self) private var store
    @Query private var contracts: [Contract]
    @State private var web: IdentifiableURL?

    private var current: Contract? { contracts.first { $0.category == .mobiel } }
    private var providers: [Provider] { store.providers(in: .mobiel) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "simcard.fill")
                        .font(.title2.weight(.bold)).foregroundStyle(Category.mobiel.color)
                        .frame(width: 48, height: 48)
                        .background(Category.mobiel.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Text("Sim-only vergelijken").font(.title3.weight(.heavy)).foregroundStyle(Theme.text)
                    Text("Je nummer neem je gewoon mee. De meeste sim-only abonnementen zijn maandelijks opzegbaar.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    if let current {
                        Text("Je betaalt nu \(Format.euro(current.monthlyCost)) per maand.")
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.text)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                if let url = store.data.comparators.url(for: .mobiel) {
                    Button { web = IdentifiableURL(url: url) } label: {
                        Label("Vergelijk sim-only", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(CTAButtonStyle(color: Category.mobiel.chartColor, foreground: Theme.onCTA))
                } else {
                    ContentUnavailableView("Vergelijker komt binnenkort", systemImage: "simcard",
                                           description: Text("Straks vergelijk je hier alle sim-only abonnementen."))
                        .card()
                }

                if !providers.isEmpty {
                    Text("Aanbieders").sectionLabel().padding(.top, 6)
                    ProviderGrid(providers: providers) { web = $0.url.map(IdentifiableURL.init) }
                }
                AffiliateNote().padding(.top, 6)
            }
            .padding(.horizontal, 20).padding(.bottom, 32)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Mobiel")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $web) { SafariView(url: $0.url).ignoresSafeArea() }
    }
}
