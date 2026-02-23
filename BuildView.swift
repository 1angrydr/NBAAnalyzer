import SwiftUI

// =====================================
// MARK: - Parlays Tab (BuildView)
// =====================================
struct BuildView: View {
    @ObservedObject var vm: ParlayViewModel
    @Binding var selectedTab: AppTab

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Nav buttons
                    HStack(spacing: 10) {
                        Button { Task { await vm.refresh() } }
                        label: { Label("Refresh", systemImage: "arrow.clockwise") }
                        .buttonStyle(.borderedProminent)

                        Button { Task { await vm.stepDay(-1) } }
                        label: { Label("Prev", systemImage: "chevron.left") }
                        .buttonStyle(.bordered)

                        Button { Task { await vm.stepDay(1) } }
                        label: { Label("Next", systemImage: "chevron.right") }
                        .buttonStyle(.bordered)
                    }

                    if !vm.fetchStatus.isEmpty {
                        Text(vm.fetchStatus).foregroundStyle(.secondary).smallText()
                    }

                    Text("Showing: " + vm.showingDate.formatted(.dateTime.month().day().weekday()))
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !vm.duplicateWarning.isEmpty {
                        Text(vm.duplicateWarning).font(.system(size: 11)).foregroundColor(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if vm.matchups.isEmpty {
                        Text("No games yet. Tap **Refresh**.")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    } else {
                        // Selection status
                        HStack {
                            Text("Selected: \(vm.selectedGameIndices.count) of \(vm.matchups.count)")
                                .font(.system(size: 11))
                                .foregroundStyle(vm.canGenerateFromSelected ? .green : .secondary)
                            Spacer()
                            if !vm.selectedGameIndices.isEmpty {
                                Button("Clear Selection") { vm.selectedGameIndices.removeAll() }
                                    .font(.system(size: 11)).buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 4)

                        // Game rows with checkboxes
                        VStack(spacing: 12) {
                            ForEach(Array(vm.matchups.enumerated()), id: \.offset) { index, matchup in
                                GameSelectionRow(
                                    gameNumber: index + 1,
                                    matchup: matchup,
                                    isSelected: vm.selectedGameIndices.contains(index),
                                    onToggle: {
                                        if vm.selectedGameIndices.contains(index) {
                                            vm.selectedGameIndices.remove(index)
                                        } else {
                                            vm.selectedGameIndices.insert(index)
                                        }
                                    }
                                )
                            }
                        }
                        .padding()
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    Divider().padding(.vertical, 6)

                    // Generate buttons
                    VStack(spacing: 10) {
                        if vm.canGenerateFromSelected {
                            Button {
                                Task { await vm.generateParlaysFromSelected(); selectedTab = .risk }
                            } label: {
                                Label("Generate from Selected (8 parlays)", systemImage: "checkmark.circle.fill")
                            }
                            .buttonStyle(.borderedProminent).tint(.green)
                        }

                        Button {
                            Task { await vm.generateParlaysWithRisk(); selectedTab = .risk }
                        } label: {
                            Label("Generate All Combinations", systemImage: "tablecells")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding()
            }

            if vm.generating {
                Color.black.opacity(0.2).ignoresSafeArea()
                VStack(spacing: 10) {
                    ProgressView().scaleEffect(1.4)
                    Text("Generating...").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                .padding(20).background(.ultraThinMaterial).clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}

// =====================================
// MARK: - Game Selection Row
// =====================================
struct GameSelectionRow: View {
    let gameNumber: Int
    let matchup: Matchup
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14))
                    .foregroundColor(isSelected ? .green : .gray)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Game \(gameNumber)").font(.system(size: 14, weight: .bold))
                        Spacer()
                        Text("\(matchup.weekdayLocal) - \(matchup.timeLocal)")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 20) {
                        TeamOddsCompact(team: matchup.home)
                        Text("vs").font(.system(size: 11)).foregroundStyle(.secondary)
                        TeamOddsCompact(team: matchup.away)
                    }
                    .font(.system(size: 11, design: .monospaced))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
            .background(isSelected ? Color.green.opacity(0.1) : Color.secondary.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

struct TeamOddsCompact: View {
    let team: TeamEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(team.isHome ? team.abbr + "*" : team.abbr).font(.system(size: 11, weight: .semibold))
            if let ml = team.ml {
                Text("ML: \(ml > 0 ? "+" : "")\(ml)").font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }
}
