import SwiftUI

enum AppTab: Hashable {
    case parlays
    case risk
    case injuryAdvantage
    case playerProps
    case settings
}

@main
struct NBAAnalyzerApp: App {
    @State private var showSplash = true
    @State private var selectedTab: AppTab = .parlays
    @StateObject private var settings = SettingsStore()
    @StateObject private var parlayVM: ParlayViewModel
    @StateObject private var gamesVM: GamesViewModel

    init() {
        let s = SettingsStore()
        _settings = StateObject(wrappedValue: s)
        _parlayVM = StateObject(wrappedValue: ParlayViewModel(settings: s))
        _gamesVM = StateObject(wrappedValue: GamesViewModel(settings: s))
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showSplash {
                    SplashView()
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                                withAnimation(.easeInOut(duration: 0.35)) { showSplash = false }
                            }
                        }
                } else {
                    TabView(selection: $selectedTab) {
                        NavigationStack {
                            BuildView(vm: parlayVM, selectedTab: $selectedTab)
                                .navigationTitle("Parlays")
                        }
                        .tabItem { Label("Parlays", systemImage: "bolt.circle") }
                        .tag(AppTab.parlays)

                        NavigationStack {
                            RiskView(vm: parlayVM)
                                .navigationTitle("Risk (High to Low)")
                        }
                        .tabItem { Label("Risk", systemImage: "chart.bar.doc.horizontal") }
                        .tag(AppTab.risk)

                        NavigationStack {
                            ContentView()
                                .environmentObject(gamesVM)
                                .navigationTitle("Injury Advantage")
                        }
                        .tabItem { Label("Injury Adv.", systemImage: "stethoscope") }
                        .tag(AppTab.injuryAdvantage)

                        NavigationStack {
                            PlayerPropsView()
                                .environmentObject(gamesVM)
                                .navigationTitle("Player Props")
                        }
                        .tabItem { Label("Player Props", systemImage: "person.3.fill") }
                        .tag(AppTab.playerProps)

                        NavigationStack {
                            SettingsView(settings: settings)
                                .navigationTitle("Settings")
                        }
                        .tabItem { Label("Settings", systemImage: "gearshape") }
                        .tag(AppTab.settings)
                    }
                    #if os(macOS)
                    .frame(minWidth: 800, minHeight: 600)
                    #endif
                }
            }
        }
    }
}

struct SplashView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [.blue.opacity(0.45), .purple.opacity(0.45)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "basketball")
                    .font(.system(size: 64, weight: .bold))
                Text("NBA Analyzer")
                    .font(.system(size: 28, weight: .semibold))
                ProgressView().scaleEffect(1.2).padding(.top, 6)
            }
            .foregroundStyle(.white)
        }
    }
}
