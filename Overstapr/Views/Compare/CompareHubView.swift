import SwiftUI
import SwiftData

struct CompareHubView: View {
    @Environment(Router.self) private var router
    @Environment(DataStore.self) private var store
    @Query private var contracts: [Contract]

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.comparePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeader(title: "Vergelijk", subtitle: "Kies wat je wilt vergelijken")
                        .padding(.top, 12)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                        ForEach(Category.allCases) { cat in
                            NavigationLink(value: cat) { tile(cat) }
                                .buttonStyle(.plain)
                        }
                    }
                    if store.data.generatedAt != nil {
                        Text("Gegevens via Daisycon · bijgewerkt \(Format.date(store.data.generatedAt!))")
                            .font(.caption2).foregroundStyle(Theme.muted)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 32)
                .frame(maxWidth: 720).frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Category.self) { cat in
                switch cat {
                case .energie: EnergyView()
                case .internet: InternetView()
                case .zorg: ZorgView()
                case .mobiel: MobileView()
                }
            }
        }
    }

    private func tile(_ cat: Category) -> some View {
        let current = contracts.first { $0.category == cat }
        return VStack(alignment: .leading, spacing: 14) {
            Image(systemName: cat.symbol)
                .font(.title2.weight(.bold))
                .foregroundStyle(cat.color)
                .frame(width: 48, height: 48)
                .background(cat.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(cat.title).font(.headline.weight(.heavy)).foregroundStyle(Theme.text)
                Text(current.map { "Nu \(Format.euro($0.monthlyCost)) p/m" } ?? "Nog niet ingevuld")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
