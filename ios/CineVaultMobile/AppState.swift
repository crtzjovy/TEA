import Foundation
import SwiftUI
import AVFoundation
import CryptoKit

struct Persisted: Codable {
    var movies: [Movie] = []
    var myList: [Int] = []
    var progress: [Int: Int] = [:]
    var progressOrder: [Int] = []
    var nextId: Int = 1
}

@MainActor
final class AppState: ObservableObject {
    @Published var signedIn = false
    @Published var hasAccount = false
    @Published var username = ""
    @Published var movies: [Movie] = []
    @Published private(set) var titles: [Title] = []
    @Published var myList: Set<Int> = []
    @Published var progress: [Int: Int] = [:]
    @Published var progressOrder: [Int] = []
    @Published var importMessage = ""
    @Published var usedBytes: Int64 = 0

    private var nextId = 1
    private var isScanning = false

    init() {
        loadPersisted()
        hasAccount = Keychain.get("localUser") != nil && Keychain.get("localHash") != nil
        username = Keychain.get("localUser") ?? ""
        signedIn = hasAccount && UserDefaults.standard.bool(forKey: "signedIn")
    }

    // MARK: - Local account (a simple lock on this iPhone, nothing goes online)

    private func hashed(_ password: String, salt: String) -> String {
        SHA256.hash(data: Data((salt + password).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// Returns an error message, or nil when it worked.
    func createAccount(user: String, password: String) -> String? {
        let u = user.trimmingCharacters(in: .whitespaces)
        if u.count < 3 { return "Username needs at least 3 characters." }
        if password.count < 4 { return "Password needs at least 4 characters." }
        let salt = UUID().uuidString
        Keychain.set(u, for: "localUser")
        Keychain.set(salt, for: "localSalt")
        Keychain.set(hashed(password, salt: salt), for: "localHash")
        username = u
        hasAccount = true
        signedIn = true
        UserDefaults.standard.set(true, forKey: "signedIn")
        return nil
    }

    func signIn(user: String, password: String) -> String? {
        guard let u = Keychain.get("localUser"), let salt = Keychain.get("localSalt"),
              let h = Keychain.get("localHash") else { return "No account found. Please create one." }
        if u.lowercased() == user.trimmingCharacters(in: .whitespaces).lowercased(),
           hashed(password, salt: salt) == h {
            username = u
            signedIn = true
            UserDefaults.standard.set(true, forKey: "signedIn")
            return nil
        }
        return "Wrong username or password."
    }

    func signOut() {
        signedIn = false
        UserDefaults.standard.set(false, forKey: "signedIn")
    }

    /// Forgot the password: removes the account on this iPhone. Movies are NOT deleted.
    func resetAccount() {
        Keychain.remove("localUser")
        Keychain.remove("localSalt")
        Keychain.remove("localHash")
        username = ""
        hasAccount = false
        signedIn = false
        UserDefaults.standard.set(false, forKey: "signedIn")
    }

    // MARK: - Saving

    private func loadPersisted() {
        guard let data = try? Data(contentsOf: Store.libraryFile),
              let p = try? JSONDecoder().decode(Persisted.self, from: data) else { return }
        movies = p.movies
        myList = Set(p.myList)
        progress = p.progress
        progressOrder = p.progressOrder
        nextId = max(p.nextId, (p.movies.map { $0.id }.max() ?? 0) + 1)
        titles = groupTitles(movies)
    }

    private func save() {
        let p = Persisted(movies: movies, myList: Array(myList), progress: progress,
                          progressOrder: progressOrder, nextId: nextId)
        if let d = try? JSONEncoder().encode(p) { try? d.write(to: Store.libraryFile, options: .atomic) }
    }

    private func commit() {
        titles = groupTitles(movies)
        save()
    }

    // MARK: - Library

    func loadLibrary() async throws { await scan() }

    /// Finds new videos in the app folder, reads their length, makes a poster from the video, and drops
    /// entries whose file was deleted.
    func scan() async {
        if isScanning { return }
        isScanning = true
        defer { isScanning = false }

        let listing = await Task.detached(priority: .utility) { listVideoFiles() }.value
        usedBytes = listing.bytes
        let found = Set(listing.files)
        let before = movies.count
        movies.removeAll { !found.contains($0.file) || !$0.playable }   // not-playable entries come from the old build: re-add them
        let known = Set(movies.map { $0.file })
        let fresh = listing.files.filter { !known.contains($0) }.sorted()

        var i = 0
        for rel in fresh {
            i += 1
            importMessage = "Preparing \(i) of \(fresh.count)…"
            await addMovie(rel)
            titles = groupTitles(movies)
        }
        if !fresh.isEmpty || movies.count != before { commit() }
        importMessage = ""
    }

    private func addMovie(_ rel: String) async {
        let url = Store.root.appendingPathComponent(rel)
        let name = (rel as NSString).lastPathComponent
        let p = NameParser.parse(name)
        let native = VideoKinds.native.contains(url.pathExtension.lowercased())
        let id = nextId
        nextId += 1
        var minutes = 0
        var hasPoster = false
        if native {
            let asset = AVURLAsset(url: url)
            if let d = try? await asset.load(.duration), d.seconds.isFinite, d.seconds > 0 {
                minutes = Int(d.seconds / 60)
                hasPoster = await makePoster(asset: asset, seconds: d.seconds, id: id)
            }
        } else {
            // MKV, AVI ...: the VLC engine makes the poster
            let thumb = VLCThumbnailer()
            if let cg = await thumb.make(url: url),
               let data = UIImage(cgImage: cg).jpegData(compressionQuality: 0.8),
               (try? data.write(to: Store.posterURL(id), options: .atomic)) != nil {
                ImageCache.clear(id)
                hasPoster = true
            }
        }
        let display: String
        if let s = p.series { display = episodeLabel(s, p.season ?? 1, p.episode ?? 1) } else { display = p.title }
        let m = Movie(id: id, title: display, displayTitle: display, year: p.year, rating: 0,
                      minutes: minutes, genres: [], description: "", vj: p.vj, views: 0,
                      addedOn: ISO8601DateFormatter().string(from: Date()), hasPoster: hasPoster,
                      playable: true, series: p.series, season: p.season, episode: p.episode, file: rel)
        movies.insert(m, at: 0)
    }

    /// Picks a frame from the video (about 15% in, past intros and black frames) and saves it as the poster.
    private func makePoster(asset: AVURLAsset, seconds: Double, id: Int) async -> Bool {
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 720, height: 720)
        gen.requestedTimeToleranceBefore = .positiveInfinity
        gen.requestedTimeToleranceAfter = .positiveInfinity
        let at = min(max(seconds * 0.15, 5), max(seconds - 1, 0))
        do {
            let result = try await gen.image(at: CMTime(seconds: at, preferredTimescale: 600))
            guard let data = UIImage(cgImage: result.image).jpegData(compressionQuality: 0.8) else { return false }
            try data.write(to: Store.posterURL(id), options: .atomic)
            ImageCache.clear(id)
            return true
        } catch {
            return false
        }
    }

    /// Copies videos picked in the Files app into the app, then scans them in.
    func importFiles(_ urls: [URL]) async {
        var skipped = 0
        for (i, u) in urls.enumerated() {
            importMessage = "Copying \(i + 1) of \(urls.count)…"
            guard VideoKinds.all.contains(u.pathExtension.lowercased()) else { skipped += 1; continue }
            let ok = await Task.detached(priority: .utility) { () -> Bool in
                let access = u.startAccessingSecurityScopedResource()
                defer { if access { u.stopAccessingSecurityScopedResource() } }
                let dest = Store.root.appendingPathComponent(u.lastPathComponent)
                if FileManager.default.fileExists(atPath: dest.path) { return false }
                do {
                    try FileManager.default.copyItem(at: u, to: dest)
                    return true
                } catch {
                    return false
                }
            }.value
            if !ok { skipped += 1 }
        }
        await scan()
        importMessage = skipped > 0 ? "\(skipped) file(s) skipped (already added, not a video, or could not be copied)." : ""
    }

    func toggleList(_ movieId: Int) async {
        if myList.contains(movieId) { myList.remove(movieId) } else { myList.insert(movieId) }
        save()
    }

    func inList(_ t: Title) -> Bool { t.episodes.contains(where: { myList.contains($0.id) }) }

    func saveProgress(_ movieId: Int, seconds: Int) {
        progressOrder.removeAll { $0 == movieId }
        if seconds > 5 {
            progress[movieId] = seconds
            progressOrder.insert(movieId, at: 0)
        } else {
            progress[movieId] = nil
        }
        save()
    }

    func setMinutes(_ movieId: Int, _ minutes: Int) {
        if let i = movies.firstIndex(where: { $0.id == movieId }), movies[i].minutes != minutes {
            movies[i].minutes = minutes
            commit()
        }
    }

    func countView(_ movieId: Int) {
        if let i = movies.firstIndex(where: { $0.id == movieId }) {
            movies[i].views += 1
            commit()
        }
    }

    func applyEdit(to title: Title, name: String, year: Int, rating: Double, genres: [String], vj: String, desc: String) {
        for ep in title.episodes {
            guard let i = movies.firstIndex(where: { $0.id == ep.id }) else { continue }
            movies[i].year = year
            movies[i].rating = rating
            movies[i].genres = genres
            movies[i].vj = vj
            movies[i].description = desc
            if movies[i].series != nil {
                movies[i].series = name
                let label = episodeLabel(name, movies[i].season ?? 1, movies[i].episode ?? 1)
                movies[i].displayTitle = label
                movies[i].title = label
            } else {
                movies[i].title = name
                movies[i].displayTitle = name
            }
        }
        commit()
    }

    func delete(_ title: Title) {
        let ids = Set(title.episodes.map { $0.id })
        for ep in title.episodes {
            try? FileManager.default.removeItem(at: Store.videoURL(ep))
            try? FileManager.default.removeItem(at: Store.posterURL(ep.id))
            ImageCache.clear(ep.id)
            progress[ep.id] = nil
        }
        myList.subtract(ids)
        progressOrder.removeAll { ids.contains($0) }
        movies.removeAll { ids.contains($0.id) }
        commit()
        Task { await scan() }
    }
}
