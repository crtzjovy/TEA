import SwiftUI
import AVKit

@MainActor
final class PlayerModel: ObservableObject {
    @Published var player: AVPlayer?
    @Published var error: String?

    private var observer: Any?
    private var lastSaved = 0.0
    private var onProgress: ((Int) -> Void)?

    func start(movie: Movie, saved: Int, onProgress: @escaping (Int) -> Void) {
        stop()
        self.onProgress = onProgress
        error = nil
        guard movie.playable else {
            let ext = (movie.file as NSString).pathExtension.uppercased()
            error = "iPhone cannot play \(ext) videos. Convert it to MP4 (H.264) on your PC, then add it again."
            return
        }
        let url = Store.videoURL(movie)
        guard FileManager.default.fileExists(atPath: url.path) else {
            error = "The video file is missing. Tap Scan in the Account tab."
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        let p = AVPlayer(url: url)
        if saved > 5 { p.seek(to: CMTime(seconds: Double(saved), preferredTimescale: 600)) }
        lastSaved = Double(saved)
        observer = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 1, preferredTimescale: 1), queue: .main) { [weak self] t in
            let secs = t.seconds
            Task { @MainActor in
                guard let self = self, secs.isFinite else { return }
                if secs - self.lastSaved >= 10 {
                    self.lastSaved = secs
                    self.onProgress?(Int(secs))
                }
            }
        }
        player = p
        p.play()
    }

    func stop() {
        if let p = player {
            let t = p.currentTime().seconds
            if t.isFinite {
                let d = p.currentItem?.duration.seconds ?? 0
                if d.isFinite && d > 0 && t > d - 30 { onProgress?(0) }   // finished: forget the position
                else if t > 5 { onProgress?(Int(t)) }
            }
            p.pause()
            if let o = observer { p.removeTimeObserver(o) }
        }
        observer = nil
        player = nil
    }
}

/// Picks the right engine: Apple's player for MP4/M4V/MOV, the VLC engine for MKV and the rest.
struct PlayerView: View {
    let movie: Movie
    var body: some View {
        if VideoKinds.native.contains((movie.file as NSString).pathExtension.lowercased()) {
            NativePlayerView(movie: movie)
        } else {
            VLCPlayerView(movie: movie)
        }
    }
}

struct NativePlayerView: View {
    let movie: Movie
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = PlayerModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let p = model.player {
                VideoPlayer(player: p).ignoresSafeArea()
            } else if let e = model.error {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundColor(.orange)
                    Text(e).multilineTextAlignment(.center).padding(.horizontal, 30)
                }
            } else {
                ProgressView().tint(.white)
            }
            VStack {
                HStack {
                    Button { model.stop(); dismiss() } label: {
                        Image(systemName: "xmark.circle.fill").font(.title).foregroundColor(.white.opacity(0.85))
                    }
                    Spacer()
                }
                Spacer()
            }
            .padding()
        }
        .onAppear {
            let id = movie.id
            if model.player == nil {
                model.start(movie: movie, saved: state.progress[id] ?? 0) { secs in
                    state.saveProgress(id, seconds: secs)
                }
                if model.player != nil { state.countView(id) }
            }
        }
        .onDisappear { model.stop() }
    }
}
