import Foundation
import SwiftUI

// =====================================
// MARK: - Original NBA Analyzer Models
// =====================================

struct Game: Identifiable, Hashable {
    let id = UUID()
    var homeTeam: String
    var awayTeam: String
    var isSelected: Bool = false

    var matchupDisplay: String {
        "\(awayTeam) @ \(homeTeam)"
    }
}

struct AnalysisResult: Identifiable {
    let id = UUID()
    let homeTeam: String
    let awayTeam: String
    let injuryAdvantage: String
    let homeLastGame: String
    let awayLastGame: String
    let homeWinPctAtHome: String
    let awayWinPctAtHome: String

    var matchupDisplay: String {
        "\(awayTeam) @ \(homeTeam)"
    }
}

struct NBATeams {
    static let all: [String] = [
        "Atlanta Hawks", "Boston Celtics", "Brooklyn Nets", "Charlotte Hornets",
        "Chicago Bulls", "Cleveland Cavaliers", "Dallas Mavericks", "Denver Nuggets",
        "Detroit Pistons", "Golden State Warriors", "Houston Rockets", "Indiana Pacers",
        "LA Clippers", "Los Angeles Lakers", "Memphis Grizzlies", "Miami Heat",
        "Milwaukee Bucks", "Minnesota Timberwolves", "New Orleans Pelicans", "New York Knicks",
        "Oklahoma City Thunder", "Orlando Magic", "Philadelphia 76ers", "Phoenix Suns",
        "Portland Trail Blazers", "Sacramento Kings", "San Antonio Spurs", "Toronto Raptors",
        "Utah Jazz", "Washington Wizards"
    ]
}

// =====================================
// MARK: - Parlay Picker Models (odds-based)
// =====================================

@MainActor
final class SettingsStore: ObservableObject {
    @AppStorage("pp_use_demo") var useDemoData: Bool = false
    @AppStorage("pp_odds_api_key") var oddsAPIKey: String = "807c3feeba50875c5e9a323617b75474"
    @AppStorage("pp_odds_bookmaker") var bookmaker: String = "draftkings"
    @AppStorage("pp_odds_regions") var regions: String = "us"
    @AppStorage("pp_markets_h2h") var marketsH2H: Bool = true
    @AppStorage("pp_markets_spreads") var marketsSpreads: Bool = true
    @AppStorage("pp_bdl_api_key") var bdlAPIKey: String = ""
    @AppStorage("claudeAPIKey") var claudeAPIKey: String = ""
    @AppStorage("pp_gemini_api_key") var geminiAPIKey: String = ""
    @AppStorage("pp_openai_api_key") var openAIAPIKey: String = ""
}

struct SmallText: ViewModifier {
    func body(content: Content) -> some View {
        content.scaleEffect(0.9, anchor: .leading)
    }
}
extension View {
    func smallText() -> some View { self.modifier(SmallText()) }
}

struct TeamEntry: Hashable, Codable {
    var abbr: String
    var isHome: Bool
    var ml: Int?
    var spreadPts: Double?
    var spreadPrice: Int?
}

struct Matchup: Hashable, Identifiable {
    let id = UUID()
    var label: String
    var weekdayLocal: String
    var timeLocal: String
    var home: TeamEntry
    var away: TeamEntry
    var startRaw: Date
}

struct ParlayLeg: Hashable {
    let gameLabel: String
    let pickAbbr: String
    let pickIsHome: Bool
    let implied: Double
}

struct PPParlayCombo: Hashable, Identifiable {
    let id = UUID()
    let legs: [ParlayLeg]
    let product: Double
    var simpleString: String {
        legs.sorted { $0.gameLabel < $1.gameLabel }
            .map { $0.pickAbbr + ($0.pickIsHome ? "*" : "") }
            .joined(separator: "-")
    }
}

struct RankRow: Identifiable, Hashable {
    let id = UUID()
    let rank: Int
    let riskPct: String
    let parlay: String
}

// =====================================
// MARK: - ESPN JSON DTOs
// =====================================
struct ESPNScoreboard: Decodable { let events: [ESPNEvent] }
struct ESPNEvent: Decodable { let date: String?; let competitions: [ESPNCompetition]? }
struct ESPNCompetition: Decodable { let competitors: [ESPNCompetitor]? }
struct ESPNCompetitor: Decodable { let homeAway: String?; let team: ESPNTeamDTO? }
struct ESPNTeamDTO: Decodable { let displayName: String?; let shortDisplayName: String? }

// =====================================
// MARK: - The Odds API JSON DTOs
// =====================================
struct OddsEvent: Decodable {
    struct Bookmaker: Decodable {
        struct Market: Decodable {
            struct Outcome: Decodable {
                let name: String
                let price: Int?
                let point: Double?
            }
            let key: String
            let outcomes: [Outcome]
        }
        let key: String
        let markets: [Market]
    }
    let id: String
    let commence_time: String
    let home_team: String
    let away_team: String
    let bookmakers: [Bookmaker]
}

// =====================================
// MARK: - Abbreviations
// =====================================
let TEAM_ABBR: [String: String] = [
    "Atlanta Hawks": "ATL", "Boston Celtics": "BOS", "Brooklyn Nets": "BKN", "Charlotte Hornets": "CHA",
    "Chicago Bulls": "CHI", "Cleveland Cavaliers": "CLE", "Dallas Mavericks": "DAL", "Denver Nuggets": "DEN",
    "Detroit Pistons": "DET", "Golden State Warriors": "GSW", "Houston Rockets": "HOU", "Indiana Pacers": "IND",
    "LA Clippers": "LAC", "Los Angeles Clippers": "LAC", "Los Angeles Lakers": "LAL", "Memphis Grizzlies": "MEM",
    "Miami Heat": "MIA", "Milwaukee Bucks": "MIL", "Minnesota Timberwolves": "MIN", "New Orleans Pelicans": "NOP",
    "New York Knicks": "NYC", "Oklahoma City Thunder": "OKC", "Orlando Magic": "ORL", "Philadelphia 76ers": "PHI",
    "Phoenix Suns": "PHX", "Portland Trail Blazers": "POR", "Sacramento Kings": "SAC", "San Antonio Spurs": "SAS",
    "Toronto Raptors": "TOR", "Utah Jazz": "UTA", "Washington Wizards": "WAS"
]

let NICK_ABBR: [String: String] = [
    "Hawks": "ATL", "Celtics": "BOS", "Nets": "BKN", "Hornets": "CHA", "Bulls": "CHI", "Cavaliers": "CLE",
    "Mavericks": "DAL", "Nuggets": "DEN", "Pistons": "DET", "Warriors": "GSW", "Rockets": "HOU", "Pacers": "IND",
    "Clippers": "LAC", "Lakers": "LAL", "Grizzlies": "MEM", "Heat": "MIA", "Bucks": "MIL", "Timberwolves": "MIN",
    "Pelicans": "NOP", "Knicks": "NYC", "Thunder": "OKC", "Magic": "ORL", "76ers": "PHI", "Sixers": "PHI",
    "Suns": "PHX", "Trail Blazers": "POR", "Blazers": "POR", "Kings": "SAC", "Spurs": "SAS", "Raptors": "TOR",
    "Jazz": "UTA", "Wizards": "WAS"
]

// =====================================
// MARK: - Injury Report Models
// =====================================
struct InjuryEntry: Identifiable {
    let id = UUID()
    let team: String
    let playerName: String
    let status: String
    let reason: String
}

// =====================================
// MARK: - Player Props Models
// =====================================
struct PlayerGameStat: Identifiable {
    let id = UUID()
    let playerName: String
    let game1: Double
    let game2: Double
    let game3: Double
    var total: Double { game1 + game2 + game3 }
}

// =====================================
// MARK: - Double Doubles Models
// =====================================
struct DoubleDoubleStat: Identifiable {
    let id = UUID()
    let rank: Int
    let playerName: String
    let team: String
    let count: Int
}
