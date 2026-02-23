import Foundation

class ClaudeAPIService {
    private let baseURL = "https://api.anthropic.com/v1/messages"

    func analyzeGames(games: [Game], apiKey: String) async throws -> [AnalysisResult] {
        let matchups = games.map { "\($0.awayTeam) @ \($0.homeTeam)" }.joined(separator: "\n")
        let today = formattedDate()

        let prompt = """
        Analyze the following NBA games scheduled for \(today). For each game, provide:

        1. **Injury Advantage**: Based on current injury reports, who benefits?
           - "H" if the home team has the advantage (away team has more/worse injuries)
           - "A" if the away team has the advantage (home team has more/worse injuries)
           - "0" if neither team has a significant injury advantage

        2. **Home Team Last Game Result**: Did the home team win or lose their most recent game?
           - "HW" for home team won their last game
           - "HL" for home team lost their last game

        3. **Away Team Last Game Result**: Did the away team win or lose their most recent game?
           - "AW" for away team won their last game
           - "AL" for away team lost their last game

        4. **Home Win % at Home**: Each team's win percentage when playing at home this season (as a percentage like "65.2%")

        Games to analyze:
        \(matchups)

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "results": [
            {
              "homeTeam": "Team Name",
              "awayTeam": "Team Name",
              "injuryAdvantage": "H",
              "homeLastGame": "HW",
              "awayLastGame": "AL",
              "homeWinPctAtHome": "65.2%",
              "awayWinPctAtHome": "45.8%"
            }
          ]
        }
        """

        let requestBody: [String: Any] = [
            "model": "claude-sonnet-4-5-20250929",
            "max_tokens": 2048,
            "messages": [
                ["role": "user", "content": prompt]
            ]
        ]

        guard let url = URL(string: baseURL) else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw APIError.httpError(statusCode: httpResponse.statusCode, body: errorBody)
        }

        return try parseResponse(data: data)
    }

    // MARK: - Response Parsing

    private func parseResponse(data: Data) throws -> [AnalysisResult] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstBlock = content.first,
              let text = firstBlock["text"] as? String else {
            throw APIError.parsingError("Could not extract text from API response")
        }

        // Extract JSON from the response text (handle markdown code blocks)
        let jsonString = extractJSON(from: text)

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let results = parsed["results"] as? [[String: Any]] else {
            throw APIError.parsingError("Could not parse analysis JSON from response")
        }

        return results.compactMap { result in
            guard let homeTeam = result["homeTeam"] as? String,
                  let awayTeam = result["awayTeam"] as? String,
                  let injuryAdvantage = result["injuryAdvantage"] as? String,
                  let homeLastGame = result["homeLastGame"] as? String,
                  let awayLastGame = result["awayLastGame"] as? String,
                  let homeWinPctAtHome = result["homeWinPctAtHome"] as? String,
                  let awayWinPctAtHome = result["awayWinPctAtHome"] as? String else {
                return nil
            }

            return AnalysisResult(
                homeTeam: homeTeam,
                awayTeam: awayTeam,
                injuryAdvantage: injuryAdvantage,
                homeLastGame: homeLastGame,
                awayLastGame: awayLastGame,
                homeWinPctAtHome: homeWinPctAtHome,
                awayWinPctAtHome: awayWinPctAtHome
            )
        }
    }

    private func extractJSON(from text: String) -> String {
        // Try to find JSON in markdown code block
        if let range = text.range(of: "```json\n"),
           let endRange = text.range(of: "\n```", range: range.upperBound..<text.endIndex) {
            return String(text[range.upperBound..<endRange.lowerBound])
        }
        if let range = text.range(of: "```\n"),
           let endRange = text.range(of: "\n```", range: range.upperBound..<text.endIndex) {
            return String(text[range.upperBound..<endRange.lowerBound])
        }
        // Try to find raw JSON object
        if let start = text.firstIndex(of: "{"),
           let end = text.lastIndex(of: "}") {
            return String(text[start...end])
        }
        return text
    }

    func fetchInjuryReport(teams: [String], apiKey: String) async throws -> [InjuryEntry] {
        let teamList = teams.joined(separator: ", ")
        let today = formattedDate()

        let prompt = """
        You are an NBA injury analyst. Today is \(today).
        The following NBA teams are playing today: \(teamList).

        Based on the official NBA injury report, list all players who are OUT or DOUBTFUL for today's games.

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "injuries": [
            {"team": "Boston Celtics", "player": "Jaylen Brown", "status": "Out", "reason": "Right ankle sprain"}
          ]
        }

        Sort entries alphabetically by team name. Omit teams with no OUT/DOUBTFUL players. If no injuries exist, return: {"injuries": []}
        """

        let data = try await callClaude(prompt: prompt, apiKey: apiKey)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            throw APIError.parsingError("Could not extract text from response")
        }

        let jsonString = extractJSON(from: text)
        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let injuries = parsed["injuries"] as? [[String: Any]] else {
            throw APIError.parsingError("Could not parse injury JSON")
        }

        return injuries.compactMap { item in
            guard let team = item["team"] as? String,
                  let player = item["player"] as? String,
                  let status = item["status"] as? String,
                  let reason = item["reason"] as? String else { return nil }
            return InjuryEntry(team: team, playerName: player, status: status, reason: reason)
        }
    }

    func fetchPlayerProps(teams: [String], apiKey: String) async throws -> (points: [PlayerGameStat], assists: [PlayerGameStat], rebounds: [PlayerGameStat]) {
        let teamList = teams.joined(separator: ", ")
        let today = formattedDate()

        let prompt = """
        You are an NBA statistics analyst. Today is \(today).
        Teams playing today: \(teamList).

        For each stat category, identify the top 4 players from these teams and provide their last 3 game stats (game1 = most recent, game3 = oldest of the three).

        - Points: Top 4 scorers sorted descending by 3-game points total
        - Assists: Top 4 in assists sorted descending by 3-game assists total
        - Rebounds: Top 4 rebounders sorted descending by 3-game rebounds total

        IMPORTANT: Respond ONLY with valid JSON in this exact format, no other text:
        {
          "points": [{"player": "Player Name", "game1": 32.0, "game2": 28.0, "game3": 25.0}],
          "assists": [{"player": "Player Name", "game1": 10.0, "game2": 7.0, "game3": 9.0}],
          "rebounds": [{"player": "Player Name", "game1": 14.0, "game2": 11.0, "game3": 12.0}]
        }
        """

        let data = try await callClaude(prompt: prompt, apiKey: apiKey)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            throw APIError.parsingError("Could not extract text from response")
        }

        let jsonString = extractJSON(from: text)
        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw APIError.parsingError("Could not parse props JSON")
        }

        func parseStats(_ arr: [[String: Any]]) -> [PlayerGameStat] {
            arr.prefix(4).compactMap { item -> PlayerGameStat? in
                guard let player = item["player"] as? String else { return nil }
                let g1 = (item["game1"] as? Double) ?? Double(item["game1"] as? Int ?? 0)
                let g2 = (item["game2"] as? Double) ?? Double(item["game2"] as? Int ?? 0)
                let g3 = (item["game3"] as? Double) ?? Double(item["game3"] as? Int ?? 0)
                return PlayerGameStat(playerName: player, game1: g1, game2: g2, game3: g3)
            }
        }

        let points   = parseStats((parsed["points"]   as? [[String: Any]]) ?? []).sorted { $0.total > $1.total }
        let assists  = parseStats((parsed["assists"]  as? [[String: Any]]) ?? []).sorted { $0.total > $1.total }
        let rebounds = parseStats((parsed["rebounds"] as? [[String: Any]]) ?? []).sorted { $0.total > $1.total }

        return (points, assists, rebounds)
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

        let data = try await callClaude(prompt: prompt, apiKey: apiKey)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let text = content.first?["text"] as? String else {
            throw APIError.parsingError("Could not extract text from response")
        }

        return try parseDoubleDoubles(from: text)
    }

    private func parseDoubleDoubles(from text: String) throws -> [DoubleDoubleStat] {
        let jsonString = extractJSON(from: text)
        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let entries = parsed["doubleDoubles"] as? [[String: Any]] else {
            throw APIError.parsingError("Could not parse double doubles JSON")
        }
        return entries.compactMap { item in
            guard let player = item["player"] as? String,
                  let team   = item["team"]   as? String else { return nil }
            let rank  = (item["rank"]  as? Int) ?? 0
            let count = (item["count"] as? Int) ?? 0
            return DoubleDoubleStat(rank: rank, playerName: player, team: team, count: count)
        }.sorted { $0.count > $1.count }
    }

    private func callClaude(prompt: String, apiKey: String) async throws -> Data {
        let requestBody: [String: Any] = [
            "model": "claude-sonnet-4-6",
            "max_tokens": 2048,
            "messages": [["role": "user", "content": prompt]]
        ]

        guard let url = URL(string: baseURL) else { throw APIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard httpResponse.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown"
            throw APIError.httpError(statusCode: httpResponse.statusCode, body: body)
        }
        return data
    }

    private func formattedDate() -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        return formatter.string(from: Date())
    }
}

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int, body: String)
    case parsingError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let code, let body):
            return "HTTP \(code): \(body)"
        case .parsingError(let msg):
            return "Parsing error: \(msg)"
        }
    }
}
