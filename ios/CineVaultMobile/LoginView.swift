import SwiftUI

struct LoginView: View {
    @EnvironmentObject var state: AppState
    @State private var username = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var message = ""
    @State private var confirmReset = false

    private var creating: Bool { !state.hasAccount }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "film.stack.fill")
                    .font(.system(size: 54)).foregroundColor(Theme.red).padding(.top, 50)
                Text("CINEVAULT").font(.system(size: 30, weight: .heavy)).tracking(4)
                Text(creating ? "Create your account on this iPhone" : "Sign in")
                    .font(.subheadline).foregroundColor(.gray).padding(.bottom, 6)

                field("Username", text: $username)
                secure("Password", text: $password)
                if creating { secure("Repeat password", text: $confirm) }

                if !message.isEmpty {
                    Text(message).font(.footnote).foregroundColor(.orange).multilineTextAlignment(.center)
                }

                Button(action: go) {
                    Text(creating ? "Create account" : "Sign in").bold()
                        .frame(maxWidth: .infinity).padding().background(Theme.red)
                        .foregroundColor(.white).cornerRadius(10)
                }

                if !creating {
                    Button("Forgot password?") { confirmReset = true }
                        .font(.subheadline).padding(.top, 4)
                }
            }
            .padding(.horizontal, 24)
        }
        .background(Color.black.ignoresSafeArea())
        .alert("Reset account?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { state.resetAccount(); message = ""; password = "" }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the account on this iPhone so you can create a new one. Your movies are not deleted.")
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .padding().background(Theme.card).cornerRadius(10)
    }

    private func secure(_ title: String, text: Binding<String>) -> some View {
        SecureField(title, text: text).padding().background(Theme.card).cornerRadius(10)
    }

    private func go() {
        message = ""
        if creating {
            if password != confirm { message = "The two passwords do not match."; return }
            if let e = state.createAccount(user: username, password: password) { message = e }
        } else {
            if let e = state.signIn(user: username, password: password) { message = e }
        }
    }
}
