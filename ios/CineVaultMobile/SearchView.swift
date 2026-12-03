import SwiftUI

struct SearchView: View {
    let myListOnly: Bool
    @EnvironmentObject var state: AppState
    @State private var query = ""
    @State private var genre = ""
    @State private var vj = ""

    private var genres: [String] { Array(Set(state.movies.flatMap { $0.genres })).sorted() }
    private var vjs: [String] { Array(Set(state.movies.map { $0.vj }.filter { !$0.isEmpty })).sorted() }

    private var results: [Title] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = state.movies.filter { m in
            if myListOnly && !state.myList.contains(m.id) { return false }
            if !genre.isEmpty && !m.genres.contains(genre) { return false }
            if vj == "Non-translated" { if !m.vj.isEmpty { return false } }
            else if !vj.isEmpty && m.vj != vj { return false }
            if q.isEmpty { return true }
            return m.displayTitle.lowercased().contains(q)
                || m.vj.lowercased().contains(q)
                || m.genres.contains(where: { $0.lowercased().contains(q) })
        }
        return groupTitles(list)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10, alignment: .top)], spacing: 14) {
                    ForEach(results) { t in
                        NavigationLink(value: t) { PosterCard(title: t, width: 108) }.buttonStyle(.plain)
                    }
                }
                .padding()
                if results.isEmpty {
                    Text(myListOnly ? "Your list is empty. Open a movie and tap My List." : "Nothing found.")
                        .foregroundColor(.gray).padding(.top, 40)
                }
            }
            .background(Color.black)
            .navigationTitle(myListOnly ? "My List" : "Search")
            .navigationDestination(for: Title.self) { DetailView(title: $0) }
            .searchable(text: $query, prompt: "Title, genre or VJ")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Picker("Genre", selection: $genre) {
                            Text("All genres").tag("")
                            ForEach(genres, id: \.self) { Text($0).tag($0) }
                        }
                        Picker("VJ", selection: $vj) {
                            Text("All VJs").tag("")
                            Text("Non-translated").tag("Non-translated")
                            ForEach(vjs, id: \.self) { Text($0).tag($0) }
                        }
                    } label: {
                        Image(systemName: (genre.isEmpty && vj.isEmpty) ? "line.3.horizontal.decrease.circle"
                                                                         : "line.3.horizontal.decrease.circle.fill")
                    }
                }
            }
        }
    }
}
