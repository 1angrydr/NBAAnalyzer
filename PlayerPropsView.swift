import SwiftUI

struct PlayerPropsView: View {
    @EnvironmentObject var viewModel: GamesViewModel

    private var anythingLoading: Bool {
        viewModel.isLoadingDoubleDoubles || viewModel.isLoadingProps
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(viewModel.todayFormatted)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)

                // ── Double Doubles Section ──────────────────────────────
                if viewModel.isLoadingDoubleDoubles {
                    ProgressView("Fetching double doubles leaders...")
                        .padding(.vertical, 20)
                } else if viewModel.doubleDoublesFetched {
                    DoubleDoublesTable(stats: viewModel.doubleDoubles)
                }

                // ── Player Props Section ────────────────────────────────
                if viewModel.isLoadingProps {
                    ProgressView("Fetching player props...")
                        .padding(.vertical, 20)
                } else if viewModel.propsFetched {
                    PropsStatTable(title: "Points — Last 3 Games", stats: viewModel.propsPoints)
                    PropsStatTable(title: "Assists — Last 3 Games", stats: viewModel.propsAssists)
                    PropsStatTable(title: "Rebounds — Last 3 Games", stats: viewModel.propsRebounds)
                }

                // ── Empty State ─────────────────────────────────────────
                if !viewModel.propsFetched && !viewModel.doubleDoublesFetched && !anythingLoading {
                    VStack(spacing: 16) {
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 52))
                            .foregroundStyle(.orange)
                        Text("View top player stats for today")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                        Button {
                            Task {
                                await viewModel.fetchDoubleDoubles()
                                await viewModel.fetchPlayerProps()
                            }
                        } label: {
                            Label("Fetch Player Stats", systemImage: "arrow.down.circle.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                    }
                    .padding(.vertical, 48)
                }

                // ── Refresh (shown once data is loaded) ─────────────────
                if (viewModel.propsFetched || viewModel.doubleDoublesFetched) && !anythingLoading {
                    Button {
                        Task {
                            await viewModel.fetchDoubleDoubles()
                            await viewModel.fetchPlayerProps()
                        }
                    } label: {
                        Label("Refresh All", systemImage: "arrow.clockwise")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.bordered)
                    .padding(.top, 4)
                }
            }
            .padding()
        }
        .task {
            if !viewModel.doubleDoublesFetched && !viewModel.isLoadingDoubleDoubles {
                await viewModel.fetchDoubleDoubles()
            }
            if !viewModel.propsFetched && !viewModel.isLoadingProps {
                await viewModel.fetchPlayerProps()
            }
        }
        .alert("Error", isPresented: $viewModel.showError) {
            Button("OK") {}
        } message: {
            Text(viewModel.errorMessage ?? "An unknown error occurred.")
        }
    }
}

// MARK: - Double Doubles Table

struct DoubleDoublesTable: View {
    let stats: [DoubleDoubleStat]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title
            Text("Double Doubles Leaders — Current Season")
                .font(.system(size: 13, weight: .bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.15))

            // Column headers
            HStack(spacing: 0) {
                Text("#")
                    .frame(width: 28, alignment: .center)
                Text("Player")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Team")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("DD")
                    .frame(width: 44, alignment: .center)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            if stats.isEmpty {
                Text("No data available.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                ForEach(Array(stats.prefix(10).enumerated()), id: \.element.id) { index, stat in
                    HStack(spacing: 0) {
                        Text("\(index + 1)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .center)
                        Text(stat.playerName)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(stat.team)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("\(stat.count)")
                            .fontWeight(.bold)
                            .foregroundStyle(.blue)
                            .frame(width: 44, alignment: .center)
                    }
                    .font(.system(size: 12))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(index % 2 == 0 ? Color.clear : Color.gray.opacity(0.06))

                    if index < min(stats.count, 10) - 1 { Divider() }
                }
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Props Stat Table

struct PropsStatTable: View {
    let title: String
    let stats: [PlayerGameStat]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title header
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.18))

            // Column headers
            HStack(spacing: 0) {
                Text("Player")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Game 1")
                    .frame(width: 60, alignment: .center)
                Text("Game 2")
                    .frame(width: 60, alignment: .center)
                Text("Game 3")
                    .frame(width: 60, alignment: .center)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            if stats.isEmpty {
                Text("No data available.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                ForEach(Array(stats.enumerated()), id: \.element.id) { index, stat in
                    HStack(spacing: 0) {
                        Text(stat.playerName)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(formatStat(stat.game1))
                            .fontWeight(.semibold)
                            .frame(width: 60, alignment: .center)
                        Text(formatStat(stat.game2))
                            .fontWeight(.semibold)
                            .frame(width: 60, alignment: .center)
                        Text(formatStat(stat.game3))
                            .fontWeight(.semibold)
                            .frame(width: 60, alignment: .center)
                    }
                    .font(.system(size: 12))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(index % 2 == 0 ? Color.clear : Color.gray.opacity(0.06))

                    if index < stats.count - 1 { Divider() }
                }
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func formatStat(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}

#Preview {
    PlayerPropsView()
        .environmentObject(GamesViewModel(settings: SettingsStore()))
}
