import Foundation
import SwiftUI

@MainActor
class GamesViewModel: ObservableObject {
    @Published var games: [Game] = []
    @Published var results: [AnalysisResult] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showError = false

    // Injury Advantage state
    @Published var injuryEntries: [InjuryEntry] = []
    @Published var isLoadingInjuries = false
    @Published var injuriesFetched = false

    // Player Props state
    @Published var propsPoints: [PlayerGameStat] = []
    @Published var propsAssists: [PlayerGameStat] = []
    @Published var propsRebounds: [PlayerGameStat] = []
    @Published var isLoadingProps = false
    @Published var propsFetched = false

    // Double Doubles state
    @Published var doubleDoubles: [DoubleDoubleStat] = []
    @Published var isLoadingDoubleDoubles = false
    @Published var doubleDoublesFetched = false

    let settings: SettingsStore
    private var todayTeams: [String] = []

    // Form fields
    @Published var homeTeamInput = ""
    @Published var awayTeamInput = ""
    @Published var homeTeamSuggestions: [String] = []
    @Published var awayTeamSuggestions: [String] = []

    private let apiService    = ClaudeAPIService()
    private let geminiService = GeminiAPIService()
    private let openAIService = OpenAIAPIService()

    init(settings: SettingsStore) {
        self.settings = settings
    }

    var allSelected: Bool {
        !games.isEmpty && games.allSatisfy { $0.isSelected }
    }

    var noneSelected: Bool {
        games.allSatisfy { !$0.isSelected }
    }

    var selectedGames: [Game] {
        games.filter { $0.isSelected }
    }

    var todayFormatted: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d, yyyy"
        return formatter.string(from: Date())
    }

    func addGame() {
        let home = homeTeamInput.trimmingCharacters(in: .whitespaces)
        let away = awayTeamInput.trimmingCharacters(in: .whitespaces)

        guard !home.isEmpty, !away.isEmpty else {
            errorMessage = "Please enter both home and away teams."
            showError = true
            return
        }

        let game = Game(homeTeam: home, awayTeam: away, isSelected: true)
        games.append(game)
        homeTeamInput = ""
        awayTeamInput = ""
        homeTeamSuggestions = []
        awayTeamSuggestions = []
    }

    func removeGame(_ game: Game) {
        games.removeAll { $0.id == game.id }
    }

    func toggleSelection(for game: Game) {
        if let index = games.firstIndex(where: { $0.id == game.id }) {
            games[index].isSelected.toggle()
        }
    }

    func selectAll() {
        for index in games.indices {
            games[index].isSelected = true
        }
    }

    func deselectAll() {
        for index in games.indices {
            games[index].isSelected = false
        }
    }

    func toggleSelectAll() {
        if allSelected {
            deselectAll()
        } else {
            selectAll()
        }
    }

    func updateSuggestions(for field: String, query: String) {
        let filtered = query.isEmpty ? [] : NBATeams.all.filter {
            $0.localizedCaseInsensitiveContains(query)
        }
        if field == "home" {
            homeTeamSuggestions = filtered
        } else {
            awayTeamSuggestions = filtered
        }
    }

    func analyzeSelected() async {
        guard hasAnyAIKey else {
            errorMessage = "Please set at least one AI API key (Claude, Gemini, or ChatGPT) in Settings."
            showError = true
            return
        }

        let selected = selectedGames
        guard !selected.isEmpty else {
            errorMessage = "Please select at least one game to analyze."
            showError = true
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            results = try await analyzeGamesWithFallback(games: selected)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }

        isLoading = false
    }

    func clearResults() {
        results = []
    }

    func clearAll() {
        games = []
        results = []
    }

    // MARK: - Injury Advantage

    func fetchTodaysInjuries() async {
        guard hasAnyAIKey else {
            errorMessage = "Please set at least one AI API key (Claude, Gemini, or ChatGPT) in Settings."
            showError = true
            return
        }
        isLoadingInjuries = true
        do {
            let teams = try await fetchESPNTeams()
            todayTeams = teams
            let injuries = try await fetchInjuriesWithFallback(teams: teams)
            injuryEntries = injuries.sorted {
                $0.team == $1.team ? $0.playerName < $1.playerName : $0.team < $1.team
            }
            injuriesFetched = true
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
        isLoadingInjuries = false
    }

    // MARK: - Player Props

    func fetchPlayerProps() async {
        guard hasAnyAIKey else {
            errorMessage = "Please set at least one AI API key (Claude, Gemini, or ChatGPT) in Settings."
            showError = true
            return
        }
        isLoadingProps = true
        do {
            let teams: [String]
            if todayTeams.isEmpty {
                let fetched = try await fetchESPNTeams()
                todayTeams = fetched
                teams = fetched
            } else {
                teams = todayTeams
            }
            let (points, assists, rebounds) = try await fetchPropsWithFallback(teams: teams)
            propsPoints   = points
            propsAssists  = assists
            propsRebounds = rebounds
            propsFetched  = true
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
        isLoadingProps = false
    }

    // MARK: - AI Key Check

    private var hasAnyAIKey: Bool {
        !settings.claudeAPIKey.isEmpty || !settings.geminiAPIKey.isEmpty || !settings.openAIAPIKey.isEmpty
    }

    // MARK: - Fallback Chains (Claude → Gemini → ChatGPT)

    private func analyzeGamesWithFallback(games: [Game]) async throws -> [AnalysisResult] {
        var last: Error = APIError.parsingError("No AI API keys configured.")
        if !settings.claudeAPIKey.isEmpty {
            do { return try await apiService.analyzeGames(games: games, apiKey: settings.claudeAPIKey) } catch { last = error }
        }
        if !settings.geminiAPIKey.isEmpty {
            do { return try await geminiService.analyzeGames(games: games, apiKey: settings.geminiAPIKey) } catch { last = error }
        }
        if !settings.openAIAPIKey.isEmpty {
            do { return try await openAIService.analyzeGames(games: games, apiKey: settings.openAIAPIKey) } catch { last = error }
        }
        throw last
    }

    private func fetchInjuriesWithFallback(teams: [String]) async throws -> [InjuryEntry] {
        var last: Error = APIError.parsingError("No AI API keys configured.")
        if !settings.claudeAPIKey.isEmpty {
            do { return try await apiService.fetchInjuryReport(teams: teams, apiKey: settings.claudeAPIKey) } catch { last = error }
        }
        if !settings.geminiAPIKey.isEmpty {
            do { return try await geminiService.fetchInjuryReport(teams: teams, apiKey: settings.geminiAPIKey) } catch { last = error }
        }
        if !settings.openAIAPIKey.isEmpty {
            do { return try await openAIService.fetchInjuryReport(teams: teams, apiKey: settings.openAIAPIKey) } catch { last = error }
        }
        throw last
    }

    private func fetchPropsWithFallback(teams: [String]) async throws -> (points: [PlayerGameStat], assists: [PlayerGameStat], rebounds: [PlayerGameStat]) {
        var last: Error = APIError.parsingError("No AI API keys configured.")
        if !settings.claudeAPIKey.isEmpty {
            do { return try await apiService.fetchPlayerProps(teams: teams, apiKey: settings.claudeAPIKey) } catch { last = error }
        }
        if !settings.geminiAPIKey.isEmpty {
            do { return try await geminiService.fetchPlayerProps(teams: teams, apiKey: settings.geminiAPIKey) } catch { last = error }
        }
        if !settings.openAIAPIKey.isEmpty {
            do { return try await openAIService.fetchPlayerProps(teams: teams, apiKey: settings.openAIAPIKey) } catch { last = error }
        }
        throw last
    }

    private func fetchDoubleDoublesWithFallback() async throws -> [DoubleDoubleStat] {
        var last: Error = APIError.parsingError("No AI API keys configured.")
        if !settings.claudeAPIKey.isEmpty {
            do { return try await apiService.fetchDoubleDoubles(apiKey: settings.claudeAPIKey) } catch { last = error }
        }
        if !settings.geminiAPIKey.isEmpty {
            do { return try await geminiService.fetchDoubleDoubles(apiKey: settings.geminiAPIKey) } catch { last = error }
        }
        if !settings.openAIAPIKey.isEmpty {
            do { return try await openAIService.fetchDoubleDoubles(apiKey: settings.openAIAPIKey) } catch { last = error }
        }
        throw last
    }

    // MARK: - Double Doubles

    func fetchDoubleDoubles() async {
        guard hasAnyAIKey else {
            errorMessage = "Please set at least one AI API key (Claude, Gemini, or ChatGPT) in Settings."
            showError = true
            return
        }
        isLoadingDoubleDoubles = true
        do {
            doubleDoubles = try await fetchDoubleDoublesWithFallback()
            doubleDoublesFetched = true
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
        isLoadingDoubleDoubles = false
    }

    // MARK: - ESPN Helper

    private func fetchESPNTeams() async throws -> [String] {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        let dateStr = formatter.string(from: Date())
        let urlStr = "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard?dates=\(dateStr)"
        guard let url = URL(string: urlStr) else { return [] }
        let (data, _) = try await URLSession.shared.data(from: url)
        let scoreboard = try JSONDecoder().decode(ESPNScoreboard.self, from: data)
        var teams: [String] = []
        for event in scoreboard.events {
            for comp in event.competitions ?? [] {
                for competitor in comp.competitors ?? [] {
                    if let name = competitor.team?.displayName {
                        teams.append(name)
                    }
                }
            }
        }
        return teams
    }
}
