import Foundation

struct Movie: Codable, Identifiable, Hashable {
    var id: Int
    var title: String
    var displayTitle: String
    var year: Int
    var rating: Double
    var minutes: Int
    var genres: [String]
    var description: String
    var vj: String
    var views: Int
    var addedOn: String
    var hasPoster: Bool
    var playable: Bool
    var series: String?
    var season: Int?
    var episode: Int?
    var file: String          // path of the video inside the app's Documents folder
}

/// A card on the shelves: one movie, or ALL episodes of one series.
struct Title: Identifiable, Hashable {
    let id: String
    let lead: Movie          // the movie, or the newest episode of the series
    let episodes: [Movie]    // newest first

    var isSeries: Bool { episodes.count > 1 }
    var seasonCount: Int { Set(episodes.compactMap { $0.season }).count }
    var name: String { isSeries ? (lead.series ?? lead.displayTitle) : lead.displayTitle }
    var vj: String { episodes.first(where: { !$0.vj.isEmpty })?.vj ?? "" }
    var rating: Double { episodes.map { $0.rating }.max() ?? 0 }
    var views: Int { episodes.reduce(0) { $0 + $1.views } }
    var genres: [String] { lead.genres }
    var year: Int { lead.year }
    var hasPoster: Bool { episodes.contains(where: { $0.hasPoster }) }
    var posterMovieId: Int { episodes.first(where: { $0.hasPoster })?.id ?? lead.id }
    var subtitle: String {
        isSeries ? "\(max(1, seasonCount)) season\(seasonCount > 1 ? "s" : "") · \(episodes.count) ep" : (lead.year > 0 ? String(lead.year) : "")
    }
}

func normKey(_ s: String) -> String {
    String(s.lowercased().filter { $0.isLetter || $0.isNumber })
}

func episodeLabel(_ series: String, _ season: Int, _ episode: Int) -> String {
    series + " S" + String(format: "%02d", season) + "E" + String(format: "%02d", episode)
}

func groupTitles(_ movies: [Movie]) -> [Title] {
    var order: [String] = []
    var groups: [String: [Movie]] = [:]
    for m in movies {
        let key: String
        if let s = m.series { key = "s:" + normKey(s) } else { key = "m:\(m.id)" }
        if groups[key] == nil { order.append(key) }
        groups[key, default: []].append(m)
    }
    return order.compactMap { key in
        guard let eps = groups[key], let first = eps.first else { return nil }
        return Title(id: key, lead: first, episodes: eps)
    }
}
