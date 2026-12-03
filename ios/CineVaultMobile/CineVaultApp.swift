import SwiftUI

@main
struct CineVaultApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
                .tint(Theme.red)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !state.signedIn {
                LoginView()
            } else {
                TabView {
                    HomeView().tabItem { Label("Home", systemImage: "house.fill") }
                    SearchView(myListOnly: false).tabItem { Label("Search", systemImage: "magnifyingglass") }
                    SearchView(myListOnly: true).tabItem { Label("My List", systemImage: "plus.rectangle.on.rectangle") }
                    AccountView().tabItem { Label("Account", systemImage: "person.crop.circle") }
                }
            }
        }
        .task { await state.scan() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await state.scan() } }
        }
    }
}

enum Theme {
    static let red = Color(red: 0.90, green: 0.035, blue: 0.078)
    static let gold = Color(red: 0.95, green: 0.78, blue: 0.30)
    static let card = Color(white: 0.12)
}
