import SwiftUI

@main struct MyApp: App {
    @State private var store = AppStore()

    init() {
        BiaFonts.register()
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
