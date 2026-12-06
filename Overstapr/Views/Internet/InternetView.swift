import SwiftUI
import SwiftData

/// Internet & tv: adres + wensen, daarna de vergelijker van Daisycon (alleen aanbieders die op jouw adres leveren).
struct InternetView: View {
    @Environment(DataStore.self) private var store
    @Query private var contracts: [Contract]

    @AppStorage("profile.postcode") private var postcode = ""
    @AppStorage("profile.houseNumber") private var houseNumber = ""
    @AppStorage("internet.speed") private var speedRaw = Speed.s500.rawValue
    @AppStorage("internet.tv") private var wantsTV = true
    @AppStorage("internet.phone") private var wantsPhone = false

    @State private var web: IdentifiableURL?
    @State private var editingAddress = false

    enum Speed: Int, CaseIterable, Identifiable {
        case s100 = 100, s250 = 250, s500 = 500, s1000 = 1000
        var id: Int { rawValue }
        var label: String { self == .s1000 ? "1 Gb" : "\(rawValue)" }
    }

    private var speed: Binding<Speed> {
        Binding(get: { Speed(rawValue: speedRaw) ?? .s500 }, set: { speedRaw = $0.rawValue })
    }

    private var current: Contract? { contracts.first { $0.category == .internet } }
    private var providers: [Provider] { store.providers(in: .internet) }
    private var comparator: URL? { store.data.comparators.url(for: .internet, postcode: postcode, houseNumber: houseNumber) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                addressCard
                wishesCard

                if let comparator {
                    Button {
                        web = IdentifiableURL(url: comparator)
                    } label: {
                        Label("Vergelijk op jouw adres", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(CTAButtonStyle(color: Category.internet.chartColor, foreground: Theme.onCTA))
                    .disabled(postcode.isEmpty)
                } else {
                    ContentUnavailableView("Vergelijker komt binnenkort", systemImage: "wifi",
                                           description: Text("Straks vergelijk je hier alle internet- en tv-pakketten die op jouw adres beschikbaar zijn."))
                        .card()
                }

                if let current {
                    HStack {
                        Text("Je betaalt nu").font(.subheadline).foregroundStyle(Theme.muted)
                        Spacer()
                        Text("\(Format.euro(current.monthlyCost)) p/m").font(.subheadline.weight(.heavy)).foregroundStyle(Theme.text)
                    }
                    .card(padding: 14)
                }

                if !providers.isEmpty {
                    Text("Aanbieders in de vergelijking").sectionLabel().padding(.top, 6)
                    ProviderGrid(providers: providers) { web = $0.url.map(IdentifiableURL.init) }
                }
                AffiliateNote().padding(.top, 6)
            }
            .padding(.horizontal, 20).padding(.bottom, 32)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Internet & tv")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $web) { SafariView(url: $0.url).ignoresSafeArea() }
        .sheet(isPresented: $editingAddress) { UsageSheet() }
    }

    private var addressCard: some View {
        Button { editingAddress = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "house.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.onCTA)
                    .frame(width: 40, height: 40)
                    .background(Category.internet.chartColor, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(postcode.isEmpty ? "Vul je adres in" : "\(postcode) \(houseNumber)")
                        .font(.headline.weight(.heavy)).foregroundStyle(Theme.text)
                    Text("We tonen alleen pakketten die hier leverbaar zijn")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text("Wijzig").font(.subheadline.weight(.bold)).foregroundStyle(Category.internet.color)
            }
            .card(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var wishesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Snelheid").sectionLabel()
                Spacer()
                Text(speed.wrappedValue == .s1000 ? "1.000" : "\(speed.wrappedValue.rawValue)")
                    .font(.title2.weight(.heavy)).monospacedDigit().foregroundStyle(Theme.text)
                + Text(" Mbit/s").font(.footnote.weight(.bold)).foregroundStyle(Theme.muted)
            }
            PillPicker(items: Speed.allCases, label: { $0.label }, selection: speed,
                       activeColor: Category.internet.chartColor, activeText: Theme.onCTA)
            Toggle("Met tv", isOn: $wantsTV)
            Toggle("Met vaste telefoon", isOn: $wantsPhone)
        }
        .tint(Category.internet.chartColor)
        .font(.body.weight(.semibold))
        .foregroundStyle(Theme.text)
        .card()
    }
}

/// Raster met logo's van aanbieders.
struct ProviderGrid: View {
    let providers: [Provider]
    var onTap: (Provider) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
            ForEach(providers) { p in
                Button { onTap(p) } label: {
                    VStack(spacing: 8) {
                        ProviderLogo(name: p.name, logo: p.logo, category: p.category, size: 48)
                        Text(p.name).font(.caption.weight(.semibold)).foregroundStyle(Theme.text)
                            .lineLimit(2).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 96)
                    .card(padding: 10)
                }
                .buttonStyle(.plain)
                .disabled(p.url == nil)
                .accessibilityLabel(p.name)
            }
        }
    }
}
