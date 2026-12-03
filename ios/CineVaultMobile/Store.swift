import Foundation
import UIKit

/// Where everything lives on the iPhone. Videos go in the app's Documents folder, which is visible in the
/// Files app (On My iPhone > CineVault) and to Finder / Apple Devices / iTunes file sharing.
enum Store {
    static var root: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var support: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CineVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    static var postersDir: URL {
        let u = support.appendingPathComponent("posters", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    static var libraryFile: URL { support.appendingPathComponent("library.json") }
    static func posterURL(_ id: Int) -> URL { postersDir.appendingPathComponent("\(id).jpg") }
    static func videoURL(_ m: Movie) -> URL { root.appendingPathComponent(m.file) }
}

enum VideoKinds {
    static let all: Set<String> = ["mp4", "m4v", "mov", "mkv", "avi", "wmv", "flv", "webm", "3gp"]
    /// Played by Apple's own player. Everything else (MKV, AVI, ...) is played by the built-in VLC engine.
    static let native: Set<String> = ["mp4", "m4v", "mov"]
}

/// Lists every video file under Documents (any folder depth) and their total size.
func listVideoFiles() -> (files: [String], bytes: Int64) {
    let base = Store.root
    var out: [String] = []
    var bytes: Int64 = 0
    guard let en = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.fileSizeKey],
                                                  options: [.skipsHiddenFiles]) else { return ([], 0) }
    while let obj = en.nextObject() {
        guard let url = obj as? URL else { continue }
        guard VideoKinds.all.contains(url.pathExtension.lowercased()) else { continue }
        let rel = Array(url.pathComponents.dropFirst(base.pathComponents.count)).joined(separator: "/")
        out.append(rel)
        bytes += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }
    return (out, bytes)
}

enum ImageCache {
    private static let cache = NSCache<NSString, UIImage>()

    static func poster(_ id: Int) -> UIImage? {
        let key = "\(id)" as NSString
        if let i = cache.object(forKey: key) { return i }
        guard let i = UIImage(contentsOfFile: Store.posterURL(id).path) else { return nil }
        cache.setObject(i, forKey: key)
        return i
    }

    static func clear(_ id: Int) { cache.removeObject(forKey: "\(id)" as NSString) }
}
