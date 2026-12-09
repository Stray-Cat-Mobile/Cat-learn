// Port of src/main.tsx and src/App.tsx
// Evidence: apps/Cat-learn/src/main.tsx, apps/Cat-learn/src/App.tsx

import SwiftUI

@main
struct CatLearnApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var networkMonitor = NetworkMonitor()

    var body: some Scene {
        WindowGroup {
            AppShellView(store: store, networkMonitor: networkMonitor)
                .preferredColorScheme(store.darkMode ? .dark : .light)
        }
    }
}
