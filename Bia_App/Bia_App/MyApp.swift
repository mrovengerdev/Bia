import SwiftUI

@main struct MyApp: App {
    /// One local store per process, opened here and owned by `AppStore`.
    @State private var store: AppStore

    init() {
        BiaFonts.register()
        _store = State(initialValue: AppStore(container: LocalStore.makeDefault()))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .task { await store.validateAppleCredential() }
        }
    }
}

/// Login → patient registration → main app.
struct RootView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Group {
            if store.session == nil {
                LoginView()
            } else if store.profile == nil {
                RegistrationView()
            } else {
                MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.session == nil)
        .animation(.easeInOut(duration: 0.25), value: store.profile == nil)
    }
}
