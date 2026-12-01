import SwiftUI

@main
struct DogtorMyEyesApp: App {
    @State private var store = ProviderStore()
    private let enabledFeatures = FeatureFlags().enabledFlags

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(\.enabledFeatures, enabledFeatures)
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            BrowseView()
                .tabItem {
                    Label("Browse", systemImage: "magnifyingglass")
                }

            FavoritesView()
                .tabItem {
                    Label("Favorites", systemImage: "heart.fill")
                }
        }
        .tint(Theme.teal)
        .preferredColorScheme(.light)
    }
}

#Preview {
    ContentView()
        .environment(ProviderStore())
        .environment(\.enabledFeatures, [.compareProviders])
}
