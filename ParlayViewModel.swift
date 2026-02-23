import Foundation
import SwiftUI

@MainActor
final class ParlayViewModel: ObservableObject {
    let settings: SettingsStore
    init(settings: SettingsStore) { self.settings = settings }

    @Published var showingDate: Date = Date()
    @Published var matchups: [Matchup] = []
    @Published var fetchStatus: String = ""
    @Published var generating: Bool = false
    @Published var duplicateWarning: String = ""
    @Published var selectedGameIndices: Set<Int> = []
    @Published var riskRows: [RankRow] = []
    @Published var rankedCSVText: String = ""
    @Published var availableTeamAbbrs: [String] = []

    var canGenerateFromSelected: Bool { selectedGameIndices.count == 3 }

    private var combos: [PPParlayCombo] = []

    // MARK: - Actions

    func refresh() async {
        fetchStatus = "Fetching..."
        defer { fetchStatus = "" }
        if settings.useDemoData {
            await loadDemo(for: Date()); postFetch(); return
        }
        let (target, events) = await findNextDayWithGames(start: Date())
        showingDate = target
        let odds = await fetchOdds(for: target)
        matchups = buildMatchups(fromESPN: events, withOdds: odds)
        postFetch()
    }

    func stepDay(_ delta: Int) async {
        fetchStatus = "Fetching..."
        defer { fetchStatus = "" }
        let next = Calendar.current.date(byAdding: .day, value: delta, to: showingDate) ?? showingDate
        showingDate = next
        if settings.useDemoData {
            await loadDemo(for: next); postFetch(); return
        }
        let ev = await fetchESPN(for: next)
        let target: Date; let events: [ESPNEvent]
        if ev.isEmpty {
            let (t, e2) = await findNextDayWithGames(start: next)
            target = t; events = e2; showingDate = t
        } else { target = next; events = ev }
        let odds = await fetchOdds(for: target)
        matchups = buildMatchups(fromESPN: events, withOdds: odds)
        postFetch()
    }

    func generateParlaysWithRisk() async {
        guard matchups.count >= 3 else { riskRows = []; rankedCSVText = ""; combos = []; return }
        generating = true; defer { generating = false }
        combos = []
        let n = matchups.count
        for i in 0..<n-2 {
            for j in i+1..<n-1 {
                for k in j+1..<n {
                    for mask in 0..<8 {
                        var legs: [ParlayLeg] = []
                        for (b, idx) in [i, j, k].enumerated() {
                            let m = matchups[idx]
                            let pickHome = (mask & (1 << b)) == 0
                            let chosen = pickHome ? m.home : m.away
                            let implied = impliedProb(chosen.ml) ?? (pickHome ? (2.0/3.0) : (1.0/3.0))
                            legs.append(ParlayLeg(gameLabel: m.label, pickAbbr: chosen.abbr, pickIsHome: pickHome, implied: implied))
                        }
                        let product = legs.reduce(1.0) { $0 * $1.implied }
                        combos.append(PPParlayCombo(legs: legs.sorted { $0.gameLabel < $1.gameLabel }, product: product))
                    }
                }
            }
        }
        combos.sort { $0.product < $1.product }
        buildRows()
    }

    func generateParlaysFromSelected() async {
        guard selectedGameIndices.count == 3 else { riskRows = []; rankedCSVText = ""; combos = []; return }
        generating = true; defer { generating = false }
        combos = []
        let indices = selectedGameIndices.sorted()
        for mask in 0..<8 {
            var legs: [ParlayLeg] = []
            for (b, idx) in indices.enumerated() {
                let m = matchups[idx]
                let pickHome = (mask & (1 << b)) == 0
                let chosen = pickHome ? m.home : m.away
                let implied = impliedProb(chosen.ml) ?? (pickHome ? (2.0/3.0) : (1.0/3.0))
                legs.append(ParlayLeg(gameLabel: m.label, pickAbbr: chosen.abbr, pickIsHome: pickHome, implied: implied))
            }
            let product = legs.reduce(1.0) { $0 * $1.implied }
            combos.append(PPParlayCombo(legs: legs.sorted { $0.gameLabel < $1.gameLabel }, product: product))
        }
        combos.sort { $0.product < $1.product }
        buildRows()
    }

    func filteredByTeams(abbr1: String, abbr2: String) -> [RankRow] {
        riskRows.filter { row in
            let tokens = row.parlay.split(separator: "-").map { $0.replacingOccurrences(of: "*", with: "") }
            let hit1 = abbr1.isEmpty || tokens.contains(abbr1)
            let hit2 = abbr2.isEmpty || tokens.contains(abbr2)
            return hit1 && hit2
        }
    }

    // MARK: - Helpers

    private func postFetch() {
        computeDuplicateWarning()
        availableTeamAbbrs = allAbbrs()
        resetResults()
    }

    private func buildRows() {
        var rows: [RankRow] = []; var csv: [String] = ["Parlay #,Risk %,Combination"]
        for (i, c) in combos.enumerated() {
            let pct = String(format: "%.1f", c.product * 100.0)
            rows.append(RankRow(rank: i+1, riskPct: pct, parlay: c.simpleString))
            csv.append("\(i+1),\(pct),\(c.simpleString)")
        }
        riskRows = rows; rankedCSVText = csv.joined(separator: "\n")
    }

    private func resetResults() { combos = []; riskRows = []; rankedCSVText = ""; selectedGameIndices = [] }
    private func allAbbrs() -> [String] { var s = Set<String>(); for m in matchups { s.insert(m.home.abbr); s.insert(m.away.abbr) }; return s.sorted() }
    private func impliedProb(_ a: Int?) -> Double? { guard let a = a else { return nil }; return a < 0 ? Double(-a) / (Double(-a) + 100.0) : 100.0 / (Double(a) + 100.0) }
    private func computeDuplicateWarning() {
        var count: [String: Int] = [:]
        for m in matchups { count[m.home.abbr, default: 0] += 1; count[m.away.abbr, default: 0] += 1 }
        let dups = count.filter { $0.value > 1 }.map { $0.key }.sorted()
        duplicateWarning = dups.isEmpty ? "" : "Warning: duplicate teams - " + dups.joined(separator: ", ")
    }

    private func abbr(for fullName: String?) -> String {
        guard let f = fullName?.trimmingCharacters(in: .whitespacesAndNewlines), !f.isEmpty else { return "???" }
        if let a = TEAM_ABBR[f] { return a }
        if let last = f.split(separator: " ").last.map(String.init), let a2 = NICK_ABBR[last] { return a2 }
        return String(f.uppercased().prefix(3))
    }

    private func localWeekday(_ d: Date) -> String { d.formatted(.dateTime.weekday()) }
    private func localTime(_ d: Date) -> String { let df = DateFormatter(); df.calendar = .init(identifier: .gregorian); df.timeZone = .current; df.dateFormat = "h:mm a"; return df.string(from: d) }
    private func parseISO(_ s: String?) -> Date? {
        guard let s = s else { return nil }
        let f1 = ISO8601DateFormatter(); f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f1.date(from: s) { return d }
        let f2 = ISO8601DateFormatter(); f2.formatOptions = [.withInternetDateTime]
        return f2.date(from: s)
    }

    // MARK: - ESPN
    private func fetchESPN(for day: Date) async -> [ESPNEvent] {
        let df = DateFormatter(); df.calendar = .init(identifier: .gregorian); df.timeZone = .current; df.dateFormat = "yyyyMMdd"
        guard var comps = URLComponents(string: "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard") else { return [] }
        comps.queryItems = [URLQueryItem(name: "dates", value: df.string(from: day))]
        guard let url = comps.url else { return [] }
        do { let (data, _) = try await URLSession.shared.data(from: url); return try JSONDecoder().decode(ESPNScoreboard.self, from: data).events }
        catch { print("ESPN: \(error)"); return [] }
    }

    private func findNextDayWithGames(start: Date) async -> (Date, [ESPNEvent]) {
        var d = start
        for _ in 0..<30 { let ev = await fetchESPN(for: d); if !ev.isEmpty { return (d, ev) }; d = Calendar.current.date(byAdding: .day, value: 1, to: d) ?? d }
        return (start, [])
    }

    // MARK: - Odds API
    private func fetchOdds(for day: Date) async -> [OddsEvent] {
        let key = settings.oddsAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return [] }
        var markets: [String] = []; if settings.marketsH2H { markets.append("h2h") }; if settings.marketsSpreads { markets.append("spreads") }; if markets.isEmpty { markets = ["h2h"] }
        var comps = URLComponents(string: "https://api.the-odds-api.com/v4/sports/basketball_nba/odds")!
        comps.queryItems = [.init(name: "regions", value: settings.regions), .init(name: "oddsFormat", value: "american"), .init(name: "markets", value: markets.joined(separator: ",")), .init(name: "bookmakers", value: settings.bookmaker), .init(name: "apiKey", value: key)]
        do { let (data, _) = try await URLSession.shared.data(from: comps.url!); return try JSONDecoder().decode([OddsEvent].self, from: data) }
        catch { print("Odds: \(error)"); return [] }
    }

    private func buildMatchups(fromESPN events: [ESPNEvent], withOdds odds: [OddsEvent]) -> [Matchup] {
        func norm(_ s: String?) -> String { (s ?? "").lowercased().replacingOccurrences(of: ".", with: "").trimmingCharacters(in: .whitespacesAndNewlines) }
        func extract(_ e: OddsEvent, _ bm: String) -> (Int?, Int?, (Double?, Int?), (Double?, Int?)) {
            guard let bk = e.bookmakers.first(where: { $0.key.lowercased() == bm.lowercased() }) else { return (nil, nil, (nil, nil), (nil, nil)) }
            var mlH: Int?, mlA: Int?, spHP: Double?, spHPr: Int?, spAP: Double?, spAPr: Int?
            for m in bk.markets {
                if m.key == "h2h" { for o in m.outcomes { if norm(o.name) == norm(e.home_team) { mlH = o.price }; if norm(o.name) == norm(e.away_team) { mlA = o.price } } }
                if m.key == "spreads" { for o in m.outcomes { if norm(o.name) == norm(e.home_team) { spHP = o.point; spHPr = o.price }; if norm(o.name) == norm(e.away_team) { spAP = o.point; spAPr = o.price } } }
            }
            return (mlH, mlA, (spHP, spHPr), (spAP, spAPr))
        }
        var out: [Matchup] = []
        for (idx, ev) in events.enumerated() {
            guard let comp = ev.competitions?.first, let comps = comp.competitors, comps.count == 2 else { continue }
            let homeFull = comps.first(where: { $0.homeAway?.lowercased() == "home" })?.team?.displayName ?? "Home"
            let awayFull = comps.first(where: { $0.homeAway?.lowercased() == "away" })?.team?.displayName ?? "Away"
            let homeAb = abbr(for: homeFull); let awayAb = abbr(for: awayFull)
            let start = parseISO(ev.date) ?? Date()
            let (mlH, mlA, spH, spA) = odds.first(where: { $0.home_team.caseInsensitiveCompare(homeFull) == .orderedSame && $0.away_team.caseInsensitiveCompare(awayFull) == .orderedSame }).map { extract($0, settings.bookmaker) } ?? (nil, nil, (nil, nil), (nil, nil))
            out.append(Matchup(label: "Game \(idx+1)  \(homeAb)* vs \(awayAb)", weekdayLocal: localWeekday(start), timeLocal: localTime(start),
                               home: TeamEntry(abbr: homeAb, isHome: true, ml: mlH, spreadPts: spH.0, spreadPrice: spH.1),
                               away: TeamEntry(abbr: awayAb, isHome: false, ml: mlA, spreadPts: spA.0, spreadPrice: spA.1), startRaw: start))
        }
        return out
    }

    // MARK: - Demo
    private func loadDemo(for date: Date) async {
        let wd = date.formatted(.dateTime.weekday())
        func M(_ l: String, _ h: String, _ a: String, _ t: String) -> Matchup {
            Matchup(label: l, weekdayLocal: wd, timeLocal: t, home: TeamEntry(abbr: h, isHome: true, ml: -120, spreadPts: -2.5, spreadPrice: -110), away: TeamEntry(abbr: a, isHome: false, ml: +100, spreadPts: +2.5, spreadPrice: -105), startRaw: date)
        }
        matchups = [M("Game 1  NYC* vs PHX","NYC","PHX","5:00 PM"), M("Game 2  IND* vs HOU","IND","HOU","7:00 PM"), M("Game 3  BOS* vs GSW","BOS","GSW","8:00 PM"), M("Game 4  MIL* vs MIN","MIL","MIN","9:00 PM")]
    }
}
