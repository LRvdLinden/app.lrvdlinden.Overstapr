import SwiftUI
import SafariServices

// MARK: - Logo van een aanbieder

/// Toont het echte logo van de aanbieder (uit de Daisycon-data). Zonder logo: een tegel met de beginletter.
struct ProviderLogo: View {
    let name: String
    let logo: URL?
    var category: Category = .energie
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(logo == nil ? category.tint : Color.white)
            if let logo {
                AsyncImage(url: logo, transaction: Transaction(animation: .easeIn(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit().padding(size * 0.14)
                    case .failure:
                        initial
                    default:
                        ProgressView().controlSize(.mini)
                    }
                }
            } else {
                initial
            }
        }
        .frame(width: size, height: size)
        .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(Theme.line, lineWidth: logo == nil ? 0 : 1))
        .accessibilityHidden(true)
    }

    private var initial: some View {
        Text(String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
            .font(.system(size: size * 0.4, weight: .heavy, design: .rounded))
            .foregroundStyle(category.color)
    }
}

// MARK: - Ringgrafiek

struct DonutSlice: Identifiable {
    let category: Category
    let value: Double
    var id: Category { category }
}

struct DonutChart: View {
    let slices: [DonutSlice]
    var lineWidth: CGFloat = 14

    private var total: Double { slices.reduce(0) { $0 + $1.value } }

    var body: some View {
        ZStack {
            Circle().stroke(Theme.surface2, lineWidth: lineWidth)
            if total > 0 {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                    Circle()
                        .trim(from: seg.start, to: max(seg.start, seg.end - gap))
                        .stroke(seg.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
            }
        }
        .padding(lineWidth / 2)
    }

    private var gap: Double { slices.filter { $0.value > 0 }.count > 1 ? 0.012 : 0 }

    private var segments: [(start: Double, end: Double, color: Color)] {
        var start = 0.0
        return slices.filter { $0.value > 0 }.map { s in
            let end = start + s.value / total
            defer { start = end }
            return (start, end, s.category.chartColor)
        }
    }
}

// MARK: - Aftelring

struct CountdownRing: View {
    let days: Int
    let fraction: Double
    let color: Color
    var size: CGFloat = 112

    var body: some View {
        ZStack {
            Circle().stroke(Theme.surface2, lineWidth: 10)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(days)")
                    .font(.system(size: size * 0.3, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
                Text(days == 1 ? "DAG" : "DAGEN")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Nog \(Format.daysText(days))")
    }
}

// MARK: - Voortgangsbalk

struct ProgressBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(color).frame(width: max(height, geo.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Chip / pil

struct Chip: View {
    let text: String
    var color: Color = Theme.text
    var background: Color = Theme.surface2

    var body: some View {
        Text(text)
            .font(.caption.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(background, in: Capsule())
    }
}

/// Segmentkiezer in de stijl van de app.
struct PillPicker<T: Hashable & Identifiable>: View {
    let items: [T]
    let label: (T) -> String
    @Binding var selection: T
    var activeColor: Color = Theme.cta
    var activeText: Color = Theme.onCTA

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let on = item == selection
                Button { selection = item } label: {
                    Text(label(item))
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .foregroundStyle(on ? activeText : Theme.muted)
                        .background(on ? activeColor : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Webweergave (vergelijkers en aanmelden bij aanbieder)

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let vc = SFSafariViewController(url: url)
        vc.preferredControlTintColor = UIColor(Theme.accent)
        return vc
    }

    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

struct IdentifiableURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

// MARK: - Affiliate-melding

struct AffiliateNote: View {
    var body: some View {
        Text("Overstapr is gratis. We ontvangen een vergoeding van de aanbieder als je via de app overstapt; dat verandert je prijs niet.")
            .font(.caption2)
            .foregroundStyle(Theme.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Terugknop-kop voor detailschermen

struct ScreenHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.largeTitle.weight(.heavy))
                .foregroundStyle(Theme.text)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
