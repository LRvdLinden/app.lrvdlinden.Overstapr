import SwiftUI
import SwiftData
import WidgetKit

struct RootView: View {
    @Environment(DataStore.self) private var store
    @Environment(AppLock.self) private var lock
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context

    @AppStorage("onboarding.done") private var onboardingDone = false
    @State private var showSplash = true

    @Query private var contracts: [Contract]

    var body: some View {
        @Bindable var router = router
        ZStack {
            Theme.background.ignoresSafeArea()

            if onboardingDone {
                TabView(selection: $router.tab) {
                    OverviewView()
                        .tabItem { Label("Overzicht", systemImage: "house.fill") }
                        .tag(Router.Tab.overview)
                    CompareHubView()
                        .tabItem { Label("Vergelijk", systemImage: "arrow.left.arrow.right") }
                        .tag(Router.Tab.compare)
                    SwitchListView()
                        .tabItem { Label("Overstappen", systemImage: "checklist") }
                        .tag(Router.Tab.switches)
                    SettingsView()
                        .tabItem { Label("Instellingen", systemImage: "gearshape.fill") }
                        .tag(Router.Tab.settings)
                }
            } else {
                OnboardingView { onboardingDone = true }
                    .transition(.opacity)
            }

            if lock.isLocked && !showSplash {
                LockView()
                    .transition(.opacity)
                    .zIndex(2)
            }

            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: onboardingDone)
        .animation(.easeInOut(duration: 0.25), value: lock.isLocked)
        .reviewPrompt(isCalm: onboardingDone && !lock.isLocked && !showSplash)
        .task {
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(.easeOut(duration: 0.35)) { showSplash = false }
            if lock.isLocked { await lock.unlock() }
        }
        .task { await store.refresh() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                lock.lockIfNeeded()
                updateWidget()
            case .active:
                if lock.isLocked && !showSplash { Task { await lock.unlock() } }
            default: break
            }
        }
        .onChange(of: contracts.map(\.monthlyCost)) { _, _ in updateWidget() }
        .onChange(of: contracts.count) { _, _ in updateWidget() }
    }

    /// Zet de samenvatting klaar voor de widget.
    private func updateWidget() {
        let deadlines = contracts.compactMap { c -> WidgetSummary.Deadline? in
            guard let end = c.endDate, end >= Calendar.current.startOfDay(for: .now) else { return nil }
            return .init(title: c.category.title, categoryRaw: c.categoryRaw, date: end)
        }
        let season = ZorgSeason.upcoming()
        var all = deadlines
        if season.isOpen() {
            all.append(.init(title: "Zorgverzekering", categoryRaw: Category.zorg.rawValue, date: season.cancelDeadline))
        }
        WidgetSummary(monthlyTotal: contracts.reduce(0) { $0 + $1.monthlyCost },
                      contractCount: contracts.count,
                      yearlySavingPotential: nil,
                      deadlines: all.sorted { $0.date < $1.date },
                      updatedAt: .now).save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Splash

struct SplashView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Color(hex: 0x0A0E1A).ignoresSafeArea()
            VStack(spacing: 18) {
                OverstaprMark(size: 96, progress: animate ? 1 : 0)
                Text("Overstapr")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .opacity(animate ? 1 : 0)
                    .offset(y: animate ? 0 : 8)
            }
        }
        .onAppear { withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) { animate = true } }
        .accessibilityLabel("Overstapr")
    }
}

/// Het merkteken: twee pijlen die van richting wisselen (overstappen), met € in het midden.
struct OverstaprMark: View {
    var size: CGFloat
    var progress: CGFloat = 1

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(Color(hex: 0x141A2B))
            Circle()
                .trim(from: 0.05, to: 0.05 + 0.4 * progress)
                .stroke(Color(hex: 0xC8F55A), style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .frame(width: size * 0.58)
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: 0.55, to: 0.55 + 0.4 * progress)
                .stroke(Color(hex: 0xFF7A8A), style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .frame(width: size * 0.58)
                .rotationEffect(.degrees(-90))
            Text("€")
                .font(.system(size: size * 0.3, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .scaleEffect(0.6 + 0.4 * progress)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Vergrendeling

struct LockView: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 22) {
                OverstaprMark(size: 76)
                Text("Overstapr is vergrendeld")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.text)
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Label("Ontgrendel met \(lock.biometryName)", systemImage: "faceid")
                }
                .buttonStyle(CTAButtonStyle())
                .frame(maxWidth: 320)
                .disabled(lock.isAuthenticating)
            }
            .padding(32)
        }
    }
}
