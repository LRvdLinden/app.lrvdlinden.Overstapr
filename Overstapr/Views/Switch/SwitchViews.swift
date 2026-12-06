import SwiftUI
import SwiftData
import EventKit

/// Lijst met overstappen die via Overstapr zijn gestart.
struct SwitchListView: View {
    @Query(sort: \SwitchRecord.requestedAt, order: .reverse) private var records: [SwitchRecord]
    @Environment(Router.self) private var router

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: "Overstappen", subtitle: "Volg je overstappen stap voor stap").padding(.top, 12)
                    if records.isEmpty {
                        ContentUnavailableView {
                            Label("Nog geen overstappen", systemImage: "arrow.left.arrow.right.circle")
                        } description: {
                            Text("Stap je via Overstapr over, dan volg je hier elke stap tot je nieuwe contract ingaat.")
                        } actions: {
                            Button("Vergelijk energie") { router.open(.energie) }
                                .buttonStyle(CTAButtonStyle())
                                .frame(maxWidth: 280)
                        }
                        .card(padding: 24)
                    } else {
                        ForEach(records) { r in
                            NavigationLink(value: r.id) { SwitchCard(record: r) }.buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 32)
                .frame(maxWidth: 720).frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                if let r = records.first(where: { $0.id == id }) { SwitchTrackerView(record: r) }
            }
        }
    }
}

struct SwitchCard: View {
    let record: SwitchRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Chip(text: record.category.shortTitle.uppercased(), color: record.category.color, background: record.category.tint)
                Spacer()
                Text(record.completed ? "Afgerond" : "Stap \(min(record.stepsDone + 1, 4)) van 4")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
            }
            Text("Naar \(record.toProvider)").font(.headline.weight(.heavy)).foregroundStyle(Theme.text)
            ProgressBar(fraction: Double(record.stepsDone) / 4, color: record.category.chartColor)
            if record.yearlySaving > 0 {
                Text("Je bespaart \(Format.euro(record.yearlySaving, decimals: false)) per jaar")
                    .font(.caption.weight(.bold)).foregroundStyle(record.category.color)
            }
        }
        .card()
    }
}

/// Detail van één overstap, met de stappen die de gebruiker zelf afvinkt.
struct SwitchTrackerView: View {
    @Bindable var record: SwitchRecord
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var calendarMessage: String?
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ZStack {
                    Circle().fill(record.category.chartColor.opacity(0.12)).frame(width: 128, height: 128)
                    Circle().fill(record.category.chartColor).frame(width: 84, height: 84)
                    Image(systemName: record.completed ? "checkmark.seal.fill" : "checkmark")
                        .font(.system(size: 36, weight: .heavy)).foregroundStyle(Theme.onCTA)
                }
                .padding(.top, 8)
                .accessibilityHidden(true)
                VStack(spacing: 6) {
                    Text(record.completed ? "Overstap afgerond" : "Overstap aangevraagd")
                        .font(.title2.weight(.heavy)).foregroundStyle(Theme.text)
                    Text("Je gaat naar \(record.toProvider). Vink de stappen af zodra ze gebeurd zijn.")
                        .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                }

                HStack(spacing: 12) {
                    statCard("JE BESPAART", record.yearlySaving > 0 ? Format.euro(record.yearlySaving, decimals: false) : "—", "per jaar",
                             color: record.category.color)
                    statCard("STARTDATUM", record.startDate.map { Format.date($0) } ?? "—",
                             record.startDate.map { String(Calendar.current.component(.year, from: $0)) } ?? "nog onbekend")
                }

                VStack(alignment: .leading, spacing: 0) {
                    step("Aanvraag verstuurd", Format.dateWithYear(record.requestedAt), done: true, isCurrent: false, toggle: nil)
                    step("Bevestiging van \(record.toProvider)", "Meestal binnen 2 werkdagen per e-mail",
                         done: record.confirmed, isCurrent: !record.confirmed) { record.confirmed.toggle() }
                    step("Oude contract opgezegd", "De nieuwe aanbieder regelt dit meestal voor je",
                         done: record.oldCancelled, isCurrent: record.confirmed && !record.oldCancelled) { record.oldCancelled.toggle() }
                    step("Nieuw contract gaat in", "Geef op de startdatum je meterstanden door",
                         done: record.completed, isCurrent: record.oldCancelled && !record.completed, last: true) { record.completed.toggle() }
                }
                .card(padding: 16)
                .sensoryFeedback(.success, trigger: record.stepsDone)

                DatePicker("Startdatum", selection: Binding(
                    get: { record.startDate ?? Calendar.current.date(byAdding: .month, value: 1, to: .now)! },
                    set: { record.startDate = $0 }), displayedComponents: .date)
                    .environment(\.locale, Locale(identifier: "nl_NL"))
                    .font(.body.weight(.semibold))
                    .card(padding: 14)

                if record.startDate != nil {
                    Button { Task { await addToCalendar() } } label: {
                        Label("Zet startdatum in agenda", systemImage: "calendar.badge.plus")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                if let calendarMessage {
                    Text(calendarMessage).font(.footnote).foregroundStyle(Theme.muted)
                }

                Button("Overstap verwijderen", role: .destructive) { confirmDelete = true }
                    .font(.footnote.weight(.semibold))
                    .padding(.top, 8)
            }
            .padding(.horizontal, 20).padding(.bottom, 32)
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(record.category.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Deze overstap verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Verwijder", role: .destructive) { context.delete(record); dismiss() }
        }
    }

    private func statCard(_ title: String, _ value: String, _ caption: String, color: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2.weight(.bold)).foregroundStyle(Theme.muted)
            Text(value).font(.title2.weight(.heavy)).monospacedDigit().foregroundStyle(color)
                .minimumScaleFactor(0.7).lineLimit(1)
            Text(caption).font(.caption).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14)
    }

    private func step(_ title: String, _ subtitle: String, done: Bool, isCurrent: Bool, last: Bool = false,
                      toggle: (() -> Void)?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Button { toggle?() } label: {
                    ZStack {
                        Circle().fill(done ? record.category.chartColor : Theme.surface)
                        Circle().strokeBorder(done || isCurrent ? record.category.chartColor : Theme.track, lineWidth: 2)
                        if done { Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(Theme.onCTA) }
                    }
                    .frame(width: 26, height: 26)
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(toggle == nil)
                .accessibilityLabel(done ? "\(title), afgerond" : "\(title), nog niet afgerond")
                .accessibilityHint(toggle == nil ? "" : "Tik om af te vinken")
                if !last {
                    Rectangle().fill(done ? record.category.chartColor : Theme.track).frame(width: 2).frame(minHeight: 12)
                }
            }
            .frame(width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.bold)).foregroundStyle(done || isCurrent ? Theme.text : Theme.muted)
                Text(subtitle).font(.caption).foregroundStyle(Theme.muted)
            }
            .padding(.top, 10).padding(.bottom, 12)
            Spacer(minLength: 0)
        }
    }

    private func addToCalendar() async {
        guard let start = record.startDate else { return }
        let store = EKEventStore()
        do {
            guard try await store.requestWriteOnlyAccessToEvents() else {
                calendarMessage = "Geen toegang tot je agenda. Je kunt dit aanzetten in Instellingen."
                return
            }
            let event = EKEvent(eventStore: store)
            event.title = "Start \(record.category.title.lowercased()) bij \(record.toProvider)"
            event.notes = "Geef vandaag je meterstanden door. — Overstapr"
            event.startDate = Calendar.current.startOfDay(for: start)
            event.endDate = event.startDate
            event.isAllDay = true
            event.calendar = store.defaultCalendarForNewEvents
            try store.save(event, span: .thisEvent)
            calendarMessage = "Toegevoegd aan je agenda."
        } catch {
            calendarMessage = "Toevoegen aan je agenda is niet gelukt."
        }
    }
}
