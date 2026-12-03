import SwiftUI

struct Shelf { let name: String; let items: [Title] }

struct HomeView: View {
    @EnvironmentObject var state: AppState

    private var shelves: [Shelf] {
        var out: [Shelf] = []
        let cont = state.progressOrder.compactMap { mid in
            state.titles.first(where: { t in t.episodes.contains(where: { $0.id == mid }) })
        }
        var seen = Set<String>()
        let continueItems = cont.filter { seen.insert($0.id).inserted }
        if !continueItems.isEmpty { out.append(Shelf(name: "Continue watching", items: continueItems)) }
        if !state.titles.isEmpty { out.append(Shelf(name: "Recently added", items: Array(state.titles.prefix(20)))) }
        let films = state.titles.filter { $0.lead.series == nil }
        if !films.isEmpty { out.append(Shelf(name: "Movies", items: Array(films.prefix(40)))) }
        let shows = state.titles.filter { $0.lead.series != nil }
        if !shows.isEmpty { out.append(Shelf(name: "Series", items: Array(shows.prefix(40)))) }
        let most = state.titles.filter { $0.views > 0 }.sorted { $0.views > $1.views }
        if !most.isEmpty { out.append(Shelf(name: "Most watched", items: Array(most.prefix(20)))) }
        let vjs = Set(state.titles.map { $0.vj }.filter { !$0.isEmpty }).sorted()
        for v in vjs.prefix(6) {
            out.append(Shelf(name: v, items: Array(state.titles.filter { $0.vj == v }.prefix(30))))
        }
        var counts: [String: Int] = [:]
        for t in state.titles { for g in t.genres { counts[g, default: 0] += 1 } }
        let top = counts.sorted { $0.value > $1.value }.prefix(6).map { $0.key }
        for g in top {
            out.append(Shelf(name: g, items: Array(state.titles.filter { $0.genres.contains(g) }.prefix(25))))
        }
        return out
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    let hero = Array(state.titles.filter { $0.hasPoster }.prefix(8))
                    if !hero.isEmpty { HeroBanner(items: hero) }
                    ForEach(shelves, id: \.name) { s in ShelfRow(name: s.name, items: s.items) }
                    if state.titles.isEmpty {
                        VStack(spacing: 14) {
                            Text("No movies yet.").font(.headline)
                            Text("Add videos from your Files app, or copy them from your PC (see the Account tab).")
                                .font(.footnote).foregroundColor(.gray).multilineTextAlignment(.center)
                            AddVideosButton().buttonStyle(.borderedProminent)
                            if !state.importMessage.isEmpty {
                                Text(state.importMessage).font(.footnote).foregroundColor(.orange)
                            }
                        }
                        .frame(maxWidth: .infinity).padding(.top, 120).padding(.horizontal, 30)
                    }
                }
                .padding(.bottom, 30)
            }
            .background(Color.black)
            .refreshable { try? await state.loadLibrary() }
            .navigationDestination(for: Title.self) { DetailView(title: $0) }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct HeroBanner: View {
    let items: [Title]
    @State private var index = 0
    private let timer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $index) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, t in
                ZStack(alignment: .bottomLeading) {
                    GeometryReader { geo in
                        BackdropImage(title: t).frame(width: geo.size.width, height: geo.size.height).clipped()
                    }
                    LinearGradient(colors: [.clear, .black.opacity(0.95)], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 8) {
                        if !t.vj.isEmpty {
                            Text(t.vj).font(.caption.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Theme.red).cornerRadius(4)
                        }
                        Text(t.name).font(.system(size: 28, weight: .heavy)).lineLimit(2)
                        Text(heroMeta(t)).font(.footnote).foregroundColor(.gray)
                        NavigationLink(value: t) {
                            Label("Play / Info", systemImage: "play.fill").font(.subheadline.bold())
                                .padding(.horizontal, 18).padding(.vertical, 9)
                                .background(Color.white).foregroundColor(.black).cornerRadius(6)
                        }
                    }
                    .padding(.horizontal).padding(.bottom, 34)
                }
                .tag(i)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .frame(height: 430)
        .onReceive(timer) { _ in
            withAnimation { index = (index + 1) % max(1, items.count) }
        }
    }

    private func heroMeta(_ t: Title) -> String {
        var parts: [String] = []
        if t.rating > 0 { parts.append("★ " + String(format: "%.1f", t.rating)) }
        parts.append(t.subtitle)
        if !t.isSeries && t.lead.minutes > 0 { parts.append("\(t.lead.minutes / 60)h \(t.lead.minutes % 60)m") }
        return parts.filter { !$0.isEmpty }.joined(separator: "  ·  ")
    }
}
