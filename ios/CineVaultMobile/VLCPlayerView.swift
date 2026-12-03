import SwiftUI
import AVFoundation
import MobileVLCKit

struct VLCTrack: Identifiable {
    let id: Int32
    let name: String
}

final class VLCModel: NSObject, ObservableObject, VLCMediaPlayerDelegate {
    let player = VLCMediaPlayer()
    @Published var position = 0.0
    @Published var elapsed = "0:00"
    @Published var total = "0:00"
    @Published var playing = false
    @Published var failed = false
    @Published var audioTracks: [VLCTrack] = []
    @Published var subTracks: [VLCTrack] = []
    var dragging = false

    private var pendingSeekMs: Int32 = 0
    private var didStart = false
    private var sentLength = false
    private var lastSaved = 0.0
    private var lastTime = 0.0
    private var lastLength = 0.0
    var onProgress: ((Int) -> Void)?
    var onLength: ((Int) -> Void)?

    func start(url: URL, saved: Int) {
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        player.delegate = self
        player.media = VLCMedia(url: url)
        pendingSeekMs = saved > 5 ? Int32(saved * 1000) : 0
        lastSaved = Double(saved)
        player.play()
    }

    func stop() {
        if didStart {
            if lastLength > 0 && lastTime > lastLength - 30 { onProgress?(0) }
            else if lastTime > 5 { onProgress?(Int(lastTime)) }
        }
        player.stop()
        player.drawable = nil
        didStart = false
    }

    func togglePlay() {
        if player.isPlaying { player.pause() } else { player.play() }
    }

    func refreshTracks() {
        let an = player.audioTrackNames as? [String] ?? []
        let ai = player.audioTrackIndexes as? [NSNumber] ?? []
        audioTracks = zip(ai, an).map { pair in VLCTrack(id: pair.0.int32Value, name: pair.1) }
        let sn = player.videoSubTitlesNames as? [String] ?? []
        let si = player.videoSubTitlesIndexes as? [NSNumber] ?? []
        subTracks = zip(si, sn).map { pair in VLCTrack(id: pair.0.int32Value, name: pair.1) }
    }

    func mediaPlayerStateChanged(_ aNotification: Notification!) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let st = self.player.state
            self.playing = (st == .playing)
            if st == .error { self.failed = true }
            if st == .playing && !self.didStart {
                self.didStart = true
                if self.pendingSeekMs > 0 { self.player.time = VLCTime(int: self.pendingSeekMs) }
            }
            if st == .playing { self.refreshTracks() }
        }
    }

    func mediaPlayerTimeChanged(_ aNotification: Notification!) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let cur = Double(self.player.time.intValue) / 1000
            let len = Double(self.player.media?.length.intValue ?? 0) / 1000
            self.lastTime = cur
            self.lastLength = len
            self.elapsed = self.player.time.stringValue ?? "0:00"
            if len > 0 {
                self.total = self.player.media?.length.stringValue ?? "0:00"
                if !self.dragging { self.position = min(max(cur / len, 0), 1) }
                if !self.sentLength {
                    self.sentLength = true
                    self.onLength?(Int(len / 60))
                }
            }
            if cur - self.lastSaved >= 10 {
                self.lastSaved = cur
                self.onProgress?(Int(cur))
            }
        }
    }
}

struct VLCVideoView: UIViewRepresentable {
    let player: VLCMediaPlayer

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .black
        player.drawable = v
        return v
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

struct VLCPlayerView: View {
    let movie: Movie
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = VLCModel()
    @State private var controls = true
    @State private var scrub = 0.0
    @State private var missing = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VLCVideoView(player: model.player)
                .ignoresSafeArea()
                .onTapGesture { withAnimation { controls.toggle() } }

            if missing || model.failed {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundColor(.orange)
                    Text(missing ? "The video file is missing. Tap Scan in the Account tab."
                                 : "This video could not be played.")
                        .multilineTextAlignment(.center).padding(.horizontal, 30)
                }
            }

            if controls { overlay }
        }
        .onAppear {
            let url = Store.videoURL(movie)
            guard FileManager.default.fileExists(atPath: url.path) else { missing = true; return }
            let id = movie.id
            model.onProgress = { secs in state.saveProgress(id, seconds: secs) }
            model.onLength = { mins in state.setMinutes(id, mins) }
            model.start(url: url, saved: state.progress[id] ?? 0)
            state.countView(id)
        }
        .onDisappear { model.stop() }
        .onChange(of: model.position) { v in if !model.dragging { scrub = v } }
    }

    private var overlay: some View {
        VStack {
            HStack(spacing: 18) {
                Button { model.stop(); dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title).foregroundColor(.white.opacity(0.9))
                }
                Spacer()
                if model.audioTracks.count > 1 {
                    Menu {
                        ForEach(model.audioTracks) { t in
                            Button(t.name) { model.player.currentAudioTrackIndex = t.id; model.refreshTracks() }
                        }
                    } label: {
                        Image(systemName: "speaker.wave.2.fill").font(.title3).foregroundColor(.white)
                    }
                }
                if model.subTracks.count > 1 {
                    Menu {
                        ForEach(model.subTracks) { t in
                            Button(t.name) { model.player.currentVideoSubTitleIndex = t.id; model.refreshTracks() }
                        }
                    } label: {
                        Image(systemName: "captions.bubble.fill").font(.title3).foregroundColor(.white)
                    }
                }
            }
            .padding()
            Spacer()
            VStack(spacing: 6) {
                Slider(value: $scrub, in: 0...1, onEditingChanged: { editing in
                    model.dragging = editing
                    if !editing { model.player.position = Float(scrub) }
                })
                HStack {
                    Text(model.elapsed).font(.caption).foregroundColor(.white)
                    Spacer()
                    Text(model.total).font(.caption).foregroundColor(.white)
                }
                HStack(spacing: 40) {
                    Button { model.player.jumpBackward(10) } label: {
                        Image(systemName: "gobackward.10").font(.title)
                    }
                    Button { model.togglePlay() } label: {
                        Image(systemName: model.playing ? "pause.fill" : "play.fill").font(.system(size: 34))
                    }
                    Button { model.player.jumpForward(30) } label: {
                        Image(systemName: "goforward.30").font(.title)
                    }
                }
                .foregroundColor(.white)
            }
            .padding()
            .background(LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom))
        }
    }
}
