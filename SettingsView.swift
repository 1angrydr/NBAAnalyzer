import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    @State private var showOddsKey: Bool = false
    @State private var showBDLKey: Bool = false
    @State private var showClaudeKey: Bool = false
    @State private var showGeminiKey: Bool = false
    @State private var showOpenAIKey: Bool = false

    private let knownBooks = ["draftkings", "fanduel", "betmgm", "caesars", "pointsbetus", "wynnbet", "betrivers"]

    var body: some View {
        Form {
            Section(header: Text("Data Source")) {
                Toggle("Use Demo Data (ignore live fetch)", isOn: $settings.useDemoData)
                    .font(.system(size: 11))
            }

            Section(header: Text("AI Services — Fallback Order: Claude → Gemini → ChatGPT"),
                    footer: Text("All three keys are used. If Claude fails, Gemini is tried, then ChatGPT.").font(.system(size: 11))) {
                // Claude
                HStack {
                    Text("Claude (Primary)").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Button(showClaudeKey ? "Hide" : "Show") { withAnimation { showClaudeKey.toggle() } }
                        .buttonStyle(.bordered).font(.system(size: 11))
                }
                if showClaudeKey {
                    TextField("sk-ant-...", text: $settings.claudeAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true).font(.system(size: 11))
                } else {
                    SecureField("sk-ant-...", text: $settings.claudeAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true).font(.system(size: 11))
                }

                Divider()

                // Gemini
                HStack {
                    Text("Gemini 2.0 Flash (Backup 1)").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Button(showGeminiKey ? "Hide" : "Show") { withAnimation { showGeminiKey.toggle() } }
                        .buttonStyle(.bordered).font(.system(size: 11))
                }
                if showGeminiKey {
                    TextField("AIza...", text: $settings.geminiAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true).font(.system(size: 11))
                } else {
                    SecureField("AIza...", text: $settings.geminiAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true).font(.system(size: 11))
                }

                Divider()

                // OpenAI
                HStack {
                    Text("ChatGPT GPT-4o (Backup 2)").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Button(showOpenAIKey ? "Hide" : "Show") { withAnimation { showOpenAIKey.toggle() } }
                        .buttonStyle(.bordered).font(.system(size: 11))
                }
                if showOpenAIKey {
                    TextField("sk-...", text: $settings.openAIAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true).font(.system(size: 11))
                } else {
                    SecureField("sk-...", text: $settings.openAIAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true).font(.system(size: 11))
                }
            }

            Section(header: Text("Odds API")) {
                HStack {
                    Text("API Key").font(.system(size: 11))
                    Spacer()
                    Button(showOddsKey ? "Hide" : "Show") {
                        withAnimation { showOddsKey.toggle() }
                    }
                    .buttonStyle(.bordered).font(.system(size: 11))
                }
                if showOddsKey {
                    TextField("Paste your The Odds API key", text: $settings.oddsAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true)
                        .font(.system(size: 11))
                } else {
                    SecureField("Paste your The Odds API key", text: $settings.oddsAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true)
                        .font(.system(size: 11))
                }

                Picker("Bookmaker", selection: $settings.bookmaker) {
                    ForEach(knownBooks, id: \.self) { Text($0).tag($0) }
                }
                .font(.system(size: 11))

                TextField("Regions (e.g., us or us,us2)", text: $settings.regions)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled(true)
                    .font(.system(size: 11))

                Toggle("Market: Moneyline (h2h)", isOn: $settings.marketsH2H).font(.system(size: 11))
                Toggle("Market: Spreads", isOn: $settings.marketsSpreads).font(.system(size: 11))
            }

            Section(header: Text("NBA Stats (Balldontlie)"),
                    footer: Text("All-Star tier key for player/team stats.").font(.system(size: 11))) {
                HStack {
                    Text("API Key").font(.system(size: 11))
                    Spacer()
                    Button(showBDLKey ? "Hide" : "Show") {
                        withAnimation { showBDLKey.toggle() }
                    }
                    .buttonStyle(.bordered).font(.system(size: 11))
                }
                if showBDLKey {
                    TextField("Paste your Balldontlie key", text: $settings.bdlAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true)
                        .font(.system(size: 11))
                } else {
                    SecureField("Paste your Balldontlie key", text: $settings.bdlAPIKey)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled(true)
                        .font(.system(size: 11))
                }
            }

            Section(header: Text("Legend")) {
                VStack(alignment: .leading, spacing: 8) {
                    legendRow(symbol: "H", description: "Home team has injury advantage", color: .green)
                    legendRow(symbol: "A", description: "Away team has injury advantage", color: .red)
                    legendRow(symbol: "0", description: "No significant injury advantage", color: .secondary)
                    Divider()
                    legendRow(symbol: "HW", description: "Home team won their last game", color: .green)
                    legendRow(symbol: "HL", description: "Home team lost their last game", color: .red)
                    legendRow(symbol: "AW", description: "Away team won their last game", color: .green)
                    legendRow(symbol: "AL", description: "Away team lost their last game", color: .red)
                    Divider()
                    legendRow(symbol: "*", description: "Home team (in parlay combinations)", color: .primary)
                }
            }

            Section(footer: Text("Tip: After changing API options, go to Parlays tab and Refresh.").font(.system(size: 11))) {
                Button("Clear All API Keys", role: .destructive) {
                    settings.oddsAPIKey = ""
                    settings.bdlAPIKey = ""
                    settings.claudeAPIKey = ""
                    settings.geminiAPIKey = ""
                    settings.openAIAPIKey = ""
                }
                .font(.system(size: 11))
            }
        }
        .formStyle(.grouped)
    }

    private func legendRow(symbol: String, description: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Text(symbol)
                .font(.system(size: 11, weight: .bold).monospaced())
                .foregroundStyle(color)
                .frame(width: 30)
            Text(description)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SettingsView(settings: SettingsStore())
}
