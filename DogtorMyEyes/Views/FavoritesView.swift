import SwiftUI

struct FavoritesView: View {
    @Environment(ProviderStore.self) private var store
    @Environment(\.enabledFeatures) private var features

    var body: some View {
        NavigationStack {
            Group {
                if store.favoriteProviders.isEmpty {
                    ContentUnavailableView(
                        "No favorites yet",
                        systemImage: "heart",
                        description: Text("Tap the heart on a provider to save them here.")
                    )
                } else {
                    List(store.favoriteProviders) { provider in
                        NavigationLink(value: provider.id) {
                            ProviderRow(
                                provider: provider,
                                plan: store.selectedPlan,
                                isFavorite: true,
                                onToggleFavorite: { store.toggleFavorite(provider) },
                                compareState: features.contains(.compareProviders) ? CompareChipState(provider, in: store) : nil,
                                onToggleCompare: { CompareFeedback.toggle(provider, in: store) }
                            )
                        }
                        .accessibilityIdentifier("favoritesRow.\(provider.id)")
                    }
                }
            }
            .navigationTitle("Favorites")
            .comparisonTray()
            .navigationDestination(for: String.self) { id in
                if let provider = store.provider(id: id) {
                    ProviderDetailView(provider: provider)
                } else {
                    ContentUnavailableView("Provider not found", systemImage: "questionmark.circle")
                }
            }
            .background(Theme.sand.ignoresSafeArea())
        }
    }
}

#Preview {
    FavoritesView()
        .environment(ProviderStore())
        .environment(\.enabledFeatures, [.compareProviders])
}
