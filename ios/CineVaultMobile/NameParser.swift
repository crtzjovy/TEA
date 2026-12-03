import Foundation

struct ParsedName {
    var title: String = ""
    var year: Int = 0
    var vj: String = ""
    var series: String?
    var season: Int?
    var episode: Int?
}

/// Turns a file name such as "Black Panther (2018) VJ Junior 1080p.mp4" or "Money Heist S02E03.mp4"
/// into a title, year, VJ and (for series) season / episode.
enum NameParser {
    private static func first(_ pattern: String, in s: String) -> NSTextCheckingResult? {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        return re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s))
    }

    private static func text(_ m: NSTextCheckingResult, _ i: Int, in s: String) -> String? {
        guard i < m.numberOfRanges, m.range(at: i).location != NSNotFound,
              let r = Range(m.range(at: i), in: s) else { return nil }
        return String(s[r])
    }

    private static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "(", with: " ").replacingOccurrences(of: ")", with: " ")
            .replacingOccurrences(of: "[", with: " ").replacingOccurrences(of: "]", with: " ")
        t = t.replacingOccurrences(of: " +", with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: CharacterSet(charactersIn: " -–—_"))
    }

    private static func cutJunk(_ s: String) -> String {
        let pattern = #"(?i)\b(480p|576p|720p|1080p|2160p|4k|bluray|blu-ray|brrip|bdrip|webrip|web-dl|webdl|hdrip|hdtv|dvdrip|x264|x265|h264|h265|hevc|aac|hdcam|camrip)\b"#
        if let m = first(pattern, in: s), let r = Range(m.range, in: s) {
            let before = clean(String(s[s.startIndex..<r.lowerBound]))
            if !before.isEmpty { return before }
        }
        return s
    }

    static func parse(_ fileName: String) -> ParsedName {
        var s = (fileName as NSString).deletingPathExtension
        s = s.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: ".", with: " ")
        var out = ParsedName()

        // VJ tag, e.g. "VJ Junior" or "VJ Ice P"
        if let m = first(#"(?i)\bVJ[ -]+([A-Za-z]+)(?:[ -]+([A-Za-z])(?=[ -]|$))?"#, in: s),
           let r = Range(m.range, in: s) {
            var name = "VJ " + (text(m, 1, in: s) ?? "").capitalized
            if let x = text(m, 2, in: s) { name += " " + x.uppercased() }
            out.vj = name
            s.removeSubrange(r)
        }

        // Series: S01E02 or 1x02
        let epMatch = first(#"(?i)\bS(\d{1,2})[ -]*E(\d{1,3})\b"#, in: s)
            ?? first(#"(?i)\b(\d{1,2})x(\d{2,3})\b"#, in: s)
        if let m = epMatch, let r = Range(m.range, in: s),
           let a = Int(text(m, 1, in: s) ?? ""), let b = Int(text(m, 2, in: s) ?? "") {
            let prefix = cutJunk(clean(String(s[s.startIndex..<r.lowerBound])))
            if !prefix.isEmpty {
                out.series = prefix
                out.season = a
                out.episode = b
                out.title = prefix
                return out
            }
        }

        // Movie: cut at the year, then at quality tags
        var t = s
        if let m = first(#"[\(\[]?\b((?:19|20)\d{2})\b[\)\]]?"#, in: t), let r = Range(m.range, in: t) {
            out.year = Int(text(m, 1, in: t) ?? "") ?? 0
            let before = clean(String(t[t.startIndex..<r.lowerBound]))
            t = before.isEmpty ? clean(t.replacingCharacters(in: r, with: " ")) : before
        }
        t = cutJunk(clean(t))
        out.title = t.isEmpty ? clean(s) : t
        if out.title.isEmpty { out.title = (fileName as NSString).deletingPathExtension }
        return out
    }
}
