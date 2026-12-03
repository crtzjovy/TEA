import SwiftUI
import UniformTypeIdentifiers

/// Button that opens the Files app so you can pick videos to copy into CineVault.
struct AddVideosButton: View {
    @EnvironmentObject var state: AppState
    @State private var picking = false

    var body: some View {
        Button { picking = true } label: {
            Label("Add videos from Files", systemImage: "plus.circle.fill")
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { Task { await state.importFiles(urls) } }
        }
    }
}

struct AccountView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.fill").font(.system(size: 40)).foregroundColor(Theme.red)
                        VStack(alignment: .leading) {
                            Text(state.username).font(.headline)
                            Text("Offline account on this iPhone").font(.caption).foregroundColor(.gray)
                        }
                    }
                }

                Section("Your library") {
                    Text("\(state.movies.count) video\(state.movies.count == 1 ? "" : "s") on this iPhone")
                    Text("Space used: " + ByteCountFormatter.string(fromByteCount: state.usedBytes, countStyle: .file))
                        .foregroundColor(.gray)
                }

                Section("Add movies") {
                    AddVideosButton()
                    Button { Task { await state.scan() } } label: {
                        Label("Scan for new files", systemImage: "arrow.clockwise")
                    }
                    if !state.importMessage.isEmpty {
                        Text(state.importMessage).font(.footnote).foregroundColor(.orange)
                    }
                    Text("You can also copy videos from your PC with Apple Devices / iTunes (File Sharing > CineVault), or save them in the Files app under On My iPhone > CineVault. Then tap Scan. MP4, M4V, MOV, MKV, AVI and more all play inside the app.")
                        .font(.footnote).foregroundColor(.gray)
                }

                Section {
                    Button("Sign out", role: .destructive) { state.signOut() }
                }
            }
            .navigationTitle("Account")
        }
    }
}
