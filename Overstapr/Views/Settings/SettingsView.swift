import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(AppLock.self) private var lock
    @Environment(DataStore.self) private var store

    @AppStorage("ui.appearance") private var appearance: AppearanceSetting = .system
    @AppStorage("lock.enabled") private var lockEnabled = false
    @AppStorage("reminder.zorg") private var zorgReminder = false
    @AppStorage("onboarding.done") private var onboardingDone = true
    @AppStorage("profile.postcode") private var postcode = ""
    @AppStorage("profile.houseNumber") private var houseNumber = ""
    @AppStorage("profile.kwh") private var kwh: Double = 2_700
    @AppStorage("profile.gas") private var gas: Double = 1_100

    @State private var editingUsage = false
    @State private var showWhatsNew = false
    @State private var lockToggle = false

    var body: some View {
        NavigationStack {
            Form {
                // 1. App-specifieke instellingen
                Section("Mijn gegevens") {
                    Button { editingUsage = true } label: {
                        LabeledContent("Adres", value: postcode.isEmpty ? "Niet ingevuld" : "\(postcode) \(houseNumber)")
                    }
                    .foregroundStyle(Theme.text)
                    Button { editingUsage = true } label: {
                        LabeledContent("Verbruik", value: "\(Format.number(kwh)) kWh · \(Format.number(gas)) m³")
                    }
                    .foregroundStyle(Theme.text)
                }

                Section {
                    Toggle("Vergrendel met \(lock.biometryName)", isOn: $lockToggle)
                        .disabled(!lock.isAvailable)
                } header: {
                    Text("Beveiliging")
                } footer: {
                    Text("Overstapr vraagt om \(lock.biometryName) als je de app opent.")
                }

                Section {
                    Toggle("Zorgherinnering op 15 november", isOn: $zorgReminder)
                } header: {
                    Text("Meldingen")
                } footer: {
                    Text("Meldingen over aflopende contracten zet je aan door een einddatum bij een contract in te vullen.")
                }

                // 2. Weergave
                Section("Weergave") {
                    Picker("Weergave", selection: $appearance) {
                        ForEach(AppearanceSetting.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                // 3. Links
                Section {
                    Link(destination: Config.privacyURL) { Label("Privacyverklaring", systemImage: "hand.raised") }
                    Link(destination: Config.supportURL) { Label("Support en contact", systemImage: "questionmark.circle") }
                    Button { showWhatsNew = true } label: { Label("Wat is nieuw", systemImage: "sparkles") }
                    Button { onboardingDone = false } label: { Label("Toon het welkomstscherm", systemImage: "hand.wave") }
                } footer: {
                    Text("Tarieven en aanbieders via Daisycon. Overstapr ontvangt een vergoeding als je via de app overstapt; dat verandert je prijs niet.")
                }

                // 4. Ontdekken
                Section {
                    MoreAppsCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text(MoreAppsText.current.section)
                }

                // 5. App-info
                Section {
                    AppInfoFooter()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Instellingen")
            .sheet(isPresented: $editingUsage) { UsageSheet() }
            .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
            .onAppear { lockToggle = lockEnabled }
            .onChange(of: lockToggle) { _, on in
                guard on != lockEnabled else { return }
                if on {
                    Task {
                        if await lock.verifyToEnable() { lockEnabled = true } else { lockToggle = false }
                    }
                } else {
                    lockEnabled = false
                }
            }
            .onChange(of: zorgReminder) { _, on in
                Task {
                    if on {
                        let allowed = await Reminders.requestAuthorization()
                        if !allowed { zorgReminder = false; return }
                    }
                    Reminders.setZorgReminder(on)
                }
            }
        }
    }
}

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Versie \(version)").font(.title.weight(.heavy)).foregroundStyle(Theme.text)
                    item(.energie, "Energie vergelijken", "Bekijk wat je bespaart bij jouw verbruik, per contractsoort.")
                    item(.internet, "Internet en tv", "Vergelijk pakketten die op jouw adres beschikbaar zijn.")
                    item(.zorg, "Zorgverzekering", "Aftellen naar 31 december en een jaarlijkse herinnering.")
                    item(.mobiel, "Overstappen volgen", "Vink elke stap af tot je nieuwe contract ingaat.")
                }
                .padding(24)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } } }
        }
    }

    private func item(_ cat: Category, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: cat.symbol)
                .font(.headline).foregroundStyle(cat.color)
                .frame(width: 40, height: 40)
                .background(cat.tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline.weight(.bold)).foregroundStyle(Theme.text)
                Text(text).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }
}
