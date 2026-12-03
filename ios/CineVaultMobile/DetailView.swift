import SwiftUI

struct DetailView: View {
    let title: Title
    @EnvironmentObject var state: AppState
    @State private var season = 1
    @State private var playing: Movie?
    @State private var editing = false
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

    private var seasons: [Int] {
        Array(Set(title.episodes.compactMap { $0.season })).sorted()
    }

    private var seasonEpisodes: [Movie] {
        title.episodes.filter { ($0.season ?? 0) == season }.sorted { ($0.episode ?? 0) < ($1.episode ?? 0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GeometryReader { geo in
                    BackdropImage(title: title).frame(width: geo.size.width, height: 230).clipped()
                }
                .frame(height: 230)

                VStack(alignment: .leading, spacing: 10) {
                    Text(title.name).font(.system(size: 26, weight: .heavy))
                    HStack(spacing: 10) {
                        if title.rating > 0 { Text("★ " + String(format: "%.1f", title.rating)).foregroundColor(Theme.gold) }
                        if !title.subtitle.isEmpty { Text(title.subtitle).foregroundColor(.gray) }
                        if !title.isSeries && title.lead.minutes > 0 {
                            Text("\(title.lead.minutes / 60)h \(title.lead.minutes % 60)m").foregroundColor(.gray)
                        }
                        if !title.vj.isEmpty {
                            Text(title.vj).font(.caption.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Theme.red).cornerRadius(4)
                        }
                    }
                    .font(.subheadline)

                    if !title.genres.isEmpty {
                        Text(title.genres.joined(separator: " · ")).font(.footnote).foregroundColor(.gray)
                    }

                    HStack(spacing: 10) {
                        Button { playing = title.lead } label: {
                            Label("Play", systemImage: "play.fill").font(.headline)
                                .frame(maxWidth: .infinity).padding(.vertical, 11)
                                .background(Color.white).foregroundColor(.black).cornerRadius(8)
                        }
                        Button { Task { await toggleList() } } label: {
                            Label(state.inList(title) ? "In My List" : "My List",
                                  systemImage: state.inList(title) ? "checkmark" : "plus")
                                .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 11)
                                .background(Theme.card).foregroundColor(.white).cornerRadius(8)
                        }
                    }

                    if !title.lead.description.isEmpty {
                        Text(title.lead.description).font(.callout).foregroundColor(Color(white: 0.8))
                    }

                    if title.isSeries {
                        if seasons.count > 1 {
                            Picker("Season", selection: $season) {
                                ForEach(seasons, id: \.self) { Text("Season \($0)").tag($0) }
                            }
                            .pickerStyle(.segmented)
                        }
                        ForEach(seasonEpisodes) { ep in
                            Button { playing = ep } label: {
                                HStack {
                                    Image(systemName: "play.circle.fill").font(.title2).foregroundColor(Theme.red)
                                    VStack(alignment: .leading) {
                                        Text("Episode \(ep.episode ?? 0)").font(.subheadline.bold())
                                        if let secs = state.progress[ep.id], secs > 5 {
                                            Text("Resume at \(secs / 60) min").font(.caption).foregroundColor(.gray)
                                        }
                                    }
                                    Spacer()
                                    if !ep.playable { Image(systemName: "exclamationmark.triangle").foregroundColor(.orange) }
                                }
                                .padding(12).background(Theme.card).cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 30)
        }
        .background(Color.black)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let s = title.lead.season, seasons.contains(s) { season = s } else if let f = seasons.first { season = f }
        }
        .fullScreenCover(item: $playing) { m in
            PlayerView(movie: m)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button { editing = true } label: { Label("Edit details", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete from this iPhone", systemImage: "trash")
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $editing) { EditTitleSheet(title: title) }
        .confirmationDialog("Delete \(title.name) from this iPhone?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { state.delete(title); dismiss() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The video file is removed to free space.")
        }
    }

    private func toggleList() async {
        if title.isSeries {
            let inList = title.episodes.filter { state.myList.contains($0.id) }
            if inList.isEmpty { await state.toggleList(title.lead.id) }
            else { for e in inList { await state.toggleList(e.id) } }
        } else {
            await state.toggleList(title.lead.id)
        }
    }
}

struct EditTitleSheet: View {
    let title: Title
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var year = ""
    @State private var rating = ""
    @State private var genres = ""
    @State private var vj = ""
    @State private var desc = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField("Title", text: $name) }
                Section("Details") {
                    TextField("Year", text: $year).keyboardType(.numberPad)
                    TextField("Rating (0 to 10)", text: $rating).keyboardType(.decimalPad)
                    TextField("Genres, separated by commas", text: $genres)
                    TextField("VJ (for example VJ Junior)", text: $vj)
                }
                Section("Description") {
                    TextField("About this title", text: $desc, axis: .vertical).lineLimit(3...8)
                }
            }
            .navigationTitle("Edit details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .onAppear {
                name = title.name
                year = title.lead.year > 0 ? String(title.lead.year) : ""
                rating = title.rating > 0 ? String(format: "%.1f", title.rating) : ""
                genres = title.genres.joined(separator: ", ")
                vj = title.vj
                desc = title.lead.description
            }
        }
    }

    private func save() {
        let r = Double(rating.replacingOccurrences(of: ",", with: ".")) ?? 0
        let gs = genres.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let n = name.trimmingCharacters(in: .whitespaces)
        state.applyEdit(to: title, name: n.isEmpty ? title.name : n, year: Int(year) ?? 0,
                        rating: min(max(r, 0), 10), genres: gs,
                        vj: vj.trimmingCharacters(in: .whitespaces), desc: desc)
        dismiss()
    }
}
