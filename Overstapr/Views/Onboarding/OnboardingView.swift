import SwiftUI

/// Welkomstscherm bij de eerste start: uitleg, adres en verbruik.
struct OnboardingView: View {
    var onFinish: () -> Void

    @AppStorage("profile.postcode") private var postcode = ""
    @AppStorage("profile.houseNumber") private var houseNumber = ""
    @AppStorage("profile.kwh") private var kwh: Double = 2_700
    @AppStorage("profile.gas") private var gas: Double = 1_100

    @State private var page = 0
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                address.tag(1)
                usage.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: page)

            VStack(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Capsule().fill(i == page ? Theme.accent : Theme.track)
                            .frame(width: i == page ? 22 : 8, height: 8)
                    }
                }
                .animation(.spring(response: 0.35), value: page)
                .accessibilityHidden(true)

                Button(page == 2 ? "Aan de slag" : "Volgende") {
                    focused = false
                    if page < 2 { page += 1 } else { onFinish() }
                }
                .buttonStyle(CTAButtonStyle())

                if page > 0 {
                    Button("Later invullen") { onFinish() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
            .frame(maxWidth: 520)
        }
        .background(Theme.background.ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: page)
    }

    private var welcome: some View {
        VStack(spacing: 26) {
            Spacer()
            OverstaprMark(size: 110)
            VStack(spacing: 10) {
                Text("Welkom bij Overstapr")
                    .font(.largeTitle.weight(.heavy)).foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                Text("Al je vaste lasten op één plek. Zie wat je betaalt, wanneer je kunt overstappen en hoeveel je bespaart.")
                    .font(.body).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 14) {
                feature(.energie, "Energie vergelijken met jouw verbruik")
                feature(.internet, "Internet en tv op jouw adres")
                feature(.zorg, "Op tijd herinnerd aan de zorgoverstap")
                feature(.mobiel, "Sim-only zonder gedoe")
            }
            .padding(.top, 6)
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: 520)
    }

    private func feature(_ cat: Category, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: cat.symbol)
                .font(.subheadline.weight(.bold)).foregroundStyle(cat.color)
                .frame(width: 34, height: 34)
                .background(cat.tint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
        }
    }

    private var address: some View {
        form(icon: "house.fill", color: Category.internet.color,
             title: "Waar woon je?",
             text: "Met je postcode en huisnummer zien we welke internetpakketten en energietarieven op jouw adres gelden.") {
            HStack(spacing: 10) {
                field("Postcode", text: $postcode)
                    .textInputAutocapitalization(.characters)
                    .textContentType(.postalCode)
                field("Huisnr.", text: $houseNumber)
                    .keyboardType(.numbersAndPunctuation)
                    .frame(width: 110)
            }
        }
    }

    private var usage: some View {
        form(icon: "bolt.fill", color: Category.energie.color,
             title: "Hoeveel verbruik je?",
             text: "Je jaarverbruik staat op je jaarafrekening. Weet je het niet precies? Een schatting is prima, je kunt het later aanpassen.") {
            VStack(spacing: 10) {
                numberField("Stroom", unit: "kWh per jaar", value: $kwh)
                numberField("Gas", unit: "m³ per jaar", value: $gas)
            }
        }
    }

    private func form<Content: View>(icon: String, color: Color, title: String, text: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Image(systemName: icon)
                .font(.title.weight(.bold)).foregroundStyle(color)
                .frame(width: 64, height: 64)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(title).font(.largeTitle.weight(.heavy)).foregroundStyle(Theme.text)
            Text(text).font(.body).foregroundStyle(Theme.muted)
            content().padding(.top, 6)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: 520)
    }

    private func field(_ label: String, text: Binding<String>) -> some View {
        TextField(label, text: text)
            .focused($focused)
            .font(.title3.weight(.semibold))
            .padding(.horizontal, 16).frame(height: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
    }

    private func numberField(_ label: String, unit: String, value: Binding<Double>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.body.weight(.bold)).foregroundStyle(Theme.text)
                Text(unit).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            TextField(label, value: value, format: .number.locale(Locale(identifier: "nl_NL")))
                .focused($focused)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.weight(.heavy)).monospacedDigit()
                .frame(width: 120)
        }
        .padding(.horizontal, 16).frame(height: 64)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
    }
}
