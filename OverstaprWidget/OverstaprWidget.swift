import WidgetKit
import SwiftUI

struct SummaryEntry: TimelineEntry {
    let date: Date
    let summary: WidgetSummary?
}

struct SummaryProvider: TimelineProvider {
    func placeholder(in context: Context) -> SummaryEntry { SummaryEntry(date: .now, summary: .placeholder) }

    func getSnapshot(in context: Context, completion: @escaping (SummaryEntry) -> Void) {
        completion(SummaryEntry(date: .now, summary: WidgetSummary.load() ?? .placeholder))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SummaryEntry>) -> Void) {
        // Elke nacht opnieuw, zodat de aftellers kloppen.
        let tomorrow = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: .now)!)
        completion(Timeline(entries: [SummaryEntry(date: .now, summary: WidgetSummary.load())], policy: .after(tomorrow)))
    }
}

private enum W {
    static let lime = Color(red: 0xC8 / 255, green: 0xF5 / 255, blue: 0x5A / 255)
    static func color(_ raw: String) -> Color {
        switch raw {
        case "zorg": Color(red: 1, green: 0x7A / 255, blue: 0x8A / 255)
        case "internet": Color(red: 0xA7 / 255, green: 0x8B / 255, blue: 0xFA / 255)
        case "mobiel": Color(red: 0x5E / 255, green: 0xEA / 255, blue: 0xD4 / 255)
        default: lime
        }
    }
    static func euro(_ v: Double) -> String {
        v.formatted(.currency(code: "EUR").locale(Locale(identifier: "nl_NL")).precision(.fractionLength(0)))
    }
    static func days(_ date: Date) -> Int {
        let cal = Calendar.current
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: date)).day ?? 0)
    }
}

struct OverstaprWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SummaryEntry

    var body: some View {
        Group {
            if let s = entry.summary, s.contractCount > 0 || !s.deadlines.isEmpty {
                switch family {
                case .systemSmall: small(s)
                default: medium(s)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Overstapr").font(.headline.weight(.heavy))
                    Text("Voeg je contracten toe in de app.").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .containerBackground(for: .widget) { Color(red: 0x0A / 255, green: 0x0E / 255, blue: 0x1A / 255) }
        .foregroundStyle(.white)
        .widgetURL(URL(string: "overstapr://overzicht"))
    }

    private func small(_ s: WidgetSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Per maand").font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
            Text(W.euro(s.monthlyTotal)).font(.system(size: 26, weight: .heavy, design: .rounded)).monospacedDigit()
                .minimumScaleFactor(0.6).lineLimit(1)
            Spacer(minLength: 0)
            if let d = s.deadlines.first {
                Text(d.title.uppercased()).font(.system(size: 10, weight: .heavy)).foregroundStyle(W.color(d.categoryRaw))
                Text("\(W.days(d.date)) dagen").font(.headline.weight(.heavy)).monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func medium(_ s: WidgetSummary) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Vaste lasten").font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
                Text(W.euro(s.monthlyTotal)).font(.system(size: 28, weight: .heavy, design: .rounded)).monospacedDigit()
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("per maand · \(s.contractCount) contracten").font(.caption2).foregroundStyle(.white.opacity(0.65))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(s.deadlines.prefix(3).enumerated()), id: \.offset) { _, d in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2).fill(W.color(d.categoryRaw)).frame(width: 4, height: 26)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(d.title).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                            Text("\(W.days(d.date)) dagen").font(.subheadline.weight(.heavy)).monospacedDigit()
                        }
                    }
                }
                if s.deadlines.isEmpty {
                    Text("Geen aflopende contracten").font(.caption).foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

@main
struct OverstaprWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OverstaprSummary", provider: SummaryProvider()) { entry in
            OverstaprWidgetView(entry: entry)
        }
        .configurationDisplayName("Vaste lasten")
        .description("Je maandtotaal en wanneer je kunt overstappen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
