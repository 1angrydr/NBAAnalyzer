import SwiftUI

struct ResultsTableView: View {
    let results: [AnalysisResult]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(.orange)
                Text("Analysis Results")
                    .font(.system(size: 14, weight: .bold))
            }

            #if os(macOS)
            macOSTable
            #else
            iOSCards
            #endif
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - macOS: Proper table layout
    #if os(macOS)
    private var macOSTable: some View {
        VStack(spacing: 0) {
            // Header row
            HStack(spacing: 0) {
                tableHeader("Matchup", flex: 2)
                tableHeader("Injury Adv.", flex: 1)
                tableHeader("Home Last", flex: 1)
                tableHeader("Away Last", flex: 1)
                tableHeader("Home Win%", flex: 1)
                tableHeader("Away Win%", flex: 1)
            }
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.15))

            Divider()

            // Data rows
            ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                HStack(spacing: 0) {
                    tableCell(result.matchupDisplay, flex: 2, alignment: .leading)
                    injuryCell(result.injuryAdvantage, flex: 1)
                    lastGameCell(result.homeLastGame, flex: 1)
                    lastGameCell(result.awayLastGame, flex: 1)
                    tableCell(result.homeWinPctAtHome, flex: 1)
                    tableCell(result.awayWinPctAtHome, flex: 1)
                }
                .padding(.vertical, 8)
                .background(index % 2 == 0 ? Color.clear : Color.gray.opacity(0.05))

                if index < results.count - 1 {
                    Divider()
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
        )
    }

    private func tableHeader(_ text: String, flex: Int) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(minWidth: CGFloat(flex * 80))
    }

    private func tableCell(_ text: String, flex: Int, alignment: Alignment = .center) -> some View {
        Text(text)
            .font(.system(size: 11))
            .frame(maxWidth: .infinity, alignment: alignment)
            .frame(minWidth: CGFloat(flex * 80))
            .padding(.horizontal, 4)
    }

    private func injuryCell(_ value: String, flex: Int) -> some View {
        Text(value)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(injuryColor(value))
            .frame(maxWidth: .infinity)
            .frame(minWidth: CGFloat(flex * 80))
    }

    private func lastGameCell(_ value: String, flex: Int) -> some View {
        Text(value)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(lastGameColor(value))
            .frame(maxWidth: .infinity)
            .frame(minWidth: CGFloat(flex * 80))
    }
    #endif

    // MARK: - iOS: Card layout
    #if os(iOS)
    private var iOSCards: some View {
        ForEach(results) { result in
            VStack(spacing: 8) {
                // Matchup header
                Text(result.matchupDisplay)
                    .font(.system(size: 14, weight: .bold))
                    .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                // Stats grid
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    statBlock(
                        label: "Injury Adv.",
                        value: result.injuryAdvantage,
                        color: injuryColor(result.injuryAdvantage)
                    )
                    statBlock(
                        label: "Home Last",
                        value: result.homeLastGame,
                        color: lastGameColor(result.homeLastGame)
                    )
                    statBlock(
                        label: "Away Last",
                        value: result.awayLastGame,
                        color: lastGameColor(result.awayLastGame)
                    )
                }

                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    statBlock(
                        label: "\(result.homeTeam) Home Win%",
                        value: result.homeWinPctAtHome,
                        color: .primary
                    )
                    statBlock(
                        label: "\(result.awayTeam) Home Win%",
                        value: result.awayWinPctAtHome,
                        color: .primary
                    )
                }
            }
            .padding()
            .background(Color.orange.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.orange.opacity(0.3), lineWidth: 1)
            )
        }
    }

    private func statBlock(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(value)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }
    #endif

    // MARK: - Helpers
    private func injuryColor(_ value: String) -> Color {
        switch value {
        case "H": return .green
        case "A": return .red
        default: return .secondary
        }
    }

    private func lastGameColor(_ value: String) -> Color {
        switch value {
        case "HW", "AW": return .green
        case "HL", "AL": return .red
        default: return .primary
        }
    }
}

#Preview {
    ResultsTableView(results: [
        AnalysisResult(
            homeTeam: "Los Angeles Lakers",
            awayTeam: "Boston Celtics",
            injuryAdvantage: "H",
            homeLastGame: "HW",
            awayLastGame: "AL",
            homeWinPctAtHome: "65.2%",
            awayWinPctAtHome: "52.1%"
        ),
        AnalysisResult(
            homeTeam: "Golden State Warriors",
            awayTeam: "Miami Heat",
            injuryAdvantage: "0",
            homeLastGame: "HL",
            awayLastGame: "AW",
            homeWinPctAtHome: "58.3%",
            awayWinPctAtHome: "61.0%"
        )
    ])
    .padding()
}
