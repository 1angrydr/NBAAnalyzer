import SwiftUI

struct ContentView: View {
    @EnvironmentObject var viewModel: GamesViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(viewModel.todayFormatted)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)

                if viewModel.isLoadingInjuries {
                    ProgressView("Fetching injury report...")
                        .padding(.vertical, 48)
                } else if viewModel.injuriesFetched {
                    InjuryTableView(entries: viewModel.injuryEntries)

                    Button {
                        Task { await viewModel.fetchTodaysInjuries() }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.bordered)
                    .padding(.top, 4)
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "stethoscope")
                            .font(.system(size: 52))
                            .foregroundStyle(.orange)
                        Text("View today's NBA injury report")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                        Button {
                            Task { await viewModel.fetchTodaysInjuries() }
                        } label: {
                            Label("Fetch Injury Report", systemImage: "arrow.down.circle.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                    }
                    .padding(.vertical, 48)
                }
            }
            .padding()
        }
        .task {
            if !viewModel.injuriesFetched && !viewModel.isLoadingInjuries {
                await viewModel.fetchTodaysInjuries()
            }
        }
        .alert("Error", isPresented: $viewModel.showError) {
            Button("OK") {}
        } message: {
            Text(viewModel.errorMessage ?? "An unknown error occurred.")
        }
    }
}

// MARK: - Injury Table

struct InjuryTableView: View {
    let entries: [InjuryEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Text("Team")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Player")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Status")
                    .frame(width: 72, alignment: .leading)
                Text("Reason")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.system(size: 11, weight: .bold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.18))

            Divider()

            if entries.isEmpty {
                Text("No OUT/DOUBTFUL players reported for today's games.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    HStack(spacing: 8) {
                        Text(entry.team)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(entry.playerName)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(entry.status)
                            .foregroundStyle(entry.status.lowercased() == "out" ? .red : .orange)
                            .lineLimit(1)
                            .frame(width: 72, alignment: .leading)
                        Text(entry.reason)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.system(size: 11))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(index % 2 == 0 ? Color.clear : Color.gray.opacity(0.06))

                    Divider()
                }
            }
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    ContentView()
        .environmentObject(GamesViewModel(settings: SettingsStore()))
}
