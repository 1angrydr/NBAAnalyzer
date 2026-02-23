import Foundation

class GeminiAPIService {
    private let model = "gemini-2.0-flash"
    private var baseURL: String {
        "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
    }

    // MARK: - Public Methods

    func fetchInjuryReport(teams: [String], apiKey: String) async throws -> [InjuryEntry] {
        let prompt = """
        You are an NBA injury analyst. Today is \(formattedDate()).
        The following NBA teams are playing today: \(teams.joined(separator: ", ")).

        Based on the official NBA injury report, list all players who are OUT or DOUBTFUL for today's games.

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "injuries": [
            {"team": "Boston Celtics", "player": "Jaylen Brown", "status": "Out", "reason": "Right ankle sprain"}
          ]
        }

        Sort entries alphabetically by team name. Omit teams with no OUT/DOUBTFUL players. If no injuries exist, return: {"injuries": []}
        """

        let text = try await callGemini(prompt: prompt, apiKey: apiKey)
        let jsonString = extractJSON(from: text)

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let injuries = parsed["injuries"] as? [[String: Any]] else {
            throw APIError.parsingError("Gemini: Could not parse injury JSON")
        }

        return injuries.compactMap { item in
            guard let team   = item["team"]   as? String,
                  let player = item["player"] as? String,
                  let status = item["status"] as? String,
                  let reason = item["reason"] as? String else { return nil }
            return InjuryEntry(team: team, playerName: player, status: status, reason: reason)
        }
    }

    func fetchPlayerProps(teams: [String], apiKey: String) async throws -> (points: [PlayerGameStat], assists: [PlayerGameStat], rebounds: [PlayerGameStat]) {
        let prompt = """
        You are an NBA statistics analyst. Today is \(formattedDate()).
        Teams playing today: \(teams.joined(separator: ", ")).

        For each stat category, identify the top 4 players from these teams and provide their last 3 game stats (game1 = most recent, game3 = oldest of the three).

        - Points: Top 4 scorers sorted descending by 3-game points total
        - Assists: Top 4 in assists sorted descending by 3-game assists total
        - Rebounds: Top 4 rebounders sorted descending by 3-game rebounds total

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "points":   [{"player": "Player Name", "game1": 32.0, "game2": 28.0, "game3": 25.0}],
          "assists":  [{"player": "Player Name", "game1": 10.0, "game2": 7.0,  "game3": 9.0}],
          "rebounds": [{"player": "Player Name", "game1": 14.0, "game2": 11.0, "game3": 12.0}]
        }
        """

        let text = try await callGemini(prompt: prompt, apiKey: apiKey)
        let jsonString = extractJSON(from: text)

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw APIError.parsingError("Gemini: Could not parse props JSON")
        }

        return (
            parseStats((parsed["points"]   as? [[String: Any]]) ?? []),
            parseStats((parsed["assists"]  as? [[String: Any]]) ?? []),
            parseStats((parsed["rebounds"] as? [[String: Any]]) ?? [])
        )
    }

    func analyzeGames(games: [Game], apiKey: String) async throws -> [AnalysisResult] {
        let matchups = games.map { "\($0.awayTeam) @ \($0.homeTeam)" }.joined(separator: "\n")
        let prompt = """
        Analyze the following NBA games scheduled for \(formattedDate()). For each game provide:
        1. Injury Advantage: "H" (home benefits), "A" (away benefits), or "0" (no advantage)
        2. Home Team Last Game: "HW" or "HL"
        3. Away Team Last Game: "AW" or "AL"
        4. Home Win % at Home and Away Win % at Home (as percentages)

        Games:
        \(matchups)

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "results": [
            {
              "homeTeam": "Team Name", "awayTeam": "Team Name",
              "injuryAdvantage": "H", "homeLastGame": "HW", "awayLastGame": "AL",
              "homeWinPctAtHome": "65.2%", "awayWinPctAtHome": "45.8%"
            }
          ]
        }
        """

        let text = try await callGemini(prompt: prompt, apiKey: apiKey)
        let jsonString = extractJSON(from: text)

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let results = parsed["results"] as? [[String: Any]] else {
            throw APIError.parsingError("Gemini: Could not parse analysis JSON")
        }

        return results.compactMap { r in
            guard let home  = r["homeTeam"]        as? String,
                  let away  = r["awayTeam"]        as? String,
                  let inj   = r["injuryAdvantage"] as? String,
                  let hLast = r["homeLastGame"]    as? String,
                  let aLast = r["awayLastGame"]    as? String,
                  let hPct  = r["homeWinPctAtHome"] as? String,
                  let aPct  = r["awayWinPctAtHome"] as? String else { return nil }
            return AnalysisResult(homeTeam: home, awayTeam: away, injuryAdvantage: inj,
                                  homeLastGame: hLast, awayLastGame: aLast,
                                  homeWinPctAtHome: hPct, awayWinPctAtHome: aPct)
        }
    }

    func fetchDoubleDoubles(apiKey: String) async throws -> [DoubleDoubleStat] {
        let prompt = """
        You are an NBA statistics analyst for the current NBA season.

        List the top 10 NBA players ranked by total double doubles recorded this season.
        A double double = recording 10 or more in two statistical categories (pts+reb, pts+ast, or reb+ast) in a single game.

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "doubleDoubles": [
            {"rank": 1, "player": "Nikola Jokic", "team": "Denver Nuggets", "count": 42},
            {"rank": 2, "player": "Domantas Sabonis", "team": "Sacramento Kings", "count": 38}
          ]
        }

        Provide exactly 10 entries sorted by count descending.
        """

        let text = try await callGemini(prompt: prompt, apiKey: apiKey)
        let jsonString = extractJSON(from: text)

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let entries = parsed["doubleDoubles"] as? [[String: Any]] else {
            throw APIError.parsingError("Gemini: Could not parse double doubles JSON")
        }

        return entries.compactMap { item in
            guard let player = item["player"] as? String,
                  let team   = item["team"]   as? String else { return nil }
            let rank  = (item["rank"]  as? Int) ?? 0
            let count = (item["count"] as? Int) ?? 0
            return DoubleDoubleStat(rank: rank, playerName: player, team: team, count: count)
        }.sorted { $0.count > $1.count }
    }

    // MARK: - Private Helpers

    private func callGemini(prompt: String, apiKey: String) async throws -> String {
        let urlStr = "\(baseURL)?key=\(apiKey)"
        guard let url = URL(string: urlStr) else { throw APIError.invalidURL }

        let body: [String: Any] = ["contents": [["parts": [["text": prompt]]]]]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown"
            throw APIError.httpError(statusCode: http.statusCode, body: "Gemini: \(msg)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content    = candidates.first?["content"] as? [String: Any],
              let parts      = content["parts"] as? [[String: Any]],
              let text       = parts.first?["text"] as? String else {
            throw APIError.parsingError("Gemini: Could not extract response text")
        }
        return text
    }

    private func parseStats(_ arr: [[String: Any]]) -> [PlayerGameStat] {
        arr.prefix(4).compactMap { item -> PlayerGameStat? in
            guard let player = item["player"] as? String else { return nil }
            let g1 = (item["game1"] as? Double) ?? Double(item["game1"] as? Int ?? 0)
            let g2 = (item["game2"] as? Double) ?? Double(item["game2"] as? Int ?? 0)
            let g3 = (item["game3"] as? Double) ?? Double(item["game3"] as? Int ?? 0)
            return PlayerGameStat(playerName: player, game1: g1, game2: g2, game3: g3)
        }.sorted { $0.total > $1.total }
    }

    private func extractJSON(from text: String) -> String {
        if let r = text.range(of: "```json\n"), let e = text.range(of: "\n```", range: r.upperBound..<text.endIndex) {
            return String(text[r.upperBound..<e.lowerBound])
        }
        if let r = text.range(of: "```\n"), let e = text.range(of: "\n```", range: r.upperBound..<text.endIndex) {
            return String(text[r.upperBound..<e.lowerBound])
        }
        if let s = text.firstIndex(of: "{"), let e = text.lastIndex(of: "}") {
            return String(text[s...e])
        }
        return text
    }

    private func formattedDate() -> String {
        let f = DateFormatter(); f.dateStyle = .long; return f.string(from: Date())
    }
}
