import SwiftUI

struct PosterPlaceholder: View {
    let name: String
    var body: some View {
        let hue = Double(name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 360 }) / 360.0
        ZStack {
            LinearGradient(colors: [Color(hue: hue, saturation: 0.5, brightness: 0.45),
                                    Color(hue: hue, saturation: 0.6, brightness: 0.18)],
                           startPoint: .top, endPoint: .bottom)
            Text(name).font(.system(size: 14, weight: .bold)).multilineTextAlignment(.center)
                .padding(8).foregroundColor(.white)
        }
    }
}

struct PosterImage: View {
    let title: Title
    var body: some View {
        if title.hasPoster, let img = ImageCache.poster(title.posterMovieId) {
            Image(uiImage: img).resizable().scaledToFill()
        } else {
            PosterPlaceholder(name: title.name)
        }
    }
}

struct BackdropImage: View {
    let title: Title
    var body: some View {
        PosterImage(title: title)
    }
}

struct PosterCard: View {
    let title: Title
    var width: CGFloat = 118

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PosterImage(title: title)
                .frame(width: width, height: width * 1.5)
                .clipped()
                .cornerRadius(8)
                .overlay(alignment: .topLeading) {
                    if !title.vj.isEmpty {
                        Text(title.vj).font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Theme.red).foregroundColor(.white).cornerRadius(4).padding(5)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if title.rating > 0 {
                        Text("★ " + String(format: "%.1f", title.rating)).font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Color.black.opacity(0.7)).foregroundColor(Theme.gold).cornerRadius(4).padding(5)
                    }
                }
            Text(title.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).frame(width: width, alignment: .leading)
            Text(title.subtitle).font(.system(size: 10)).foregroundColor(.gray)
        }
    }
}

struct ShelfRow: View {
    let name: String
    let items: [Title]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.title3.bold()).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 10) {
                    ForEach(items) { t in
                        NavigationLink(value: t) { PosterCard(title: t) }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }
}
