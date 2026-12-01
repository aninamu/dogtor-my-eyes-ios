import Foundation

enum ComparisonHighlight: String, CaseIterable, Identifiable, Hashable {
    case topRated
    case closest
    case soonest

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .topRated: return "Top rated"
        case .closest: return "Closest"
        case .soonest: return "Soonest"
        }
    }

    var systemImage: String {
        switch self {
        case .topRated: return "star.circle.fill"
        case .closest: return "location.circle.fill"
        case .soonest: return "clock.badge.checkmark.fill"
        }
    }
}

enum ComparisonChange: Equatable {
    case added
    case removed
    case limitReached
}

/// Side-by-side facts for the providers a user picked, evaluated against one insurance plan.
struct ProviderComparison {
    let providers: [Provider]
    let plan: InsurancePlan

    func nextAvailable(for provider: Provider) -> Date? {
        provider.nextAvailable.min()
    }

    func isInNetwork(_ provider: Provider) -> Bool {
        provider.isInNetwork(for: plan)
    }

    var inNetworkCount: Int {
        providers.filter(isInNetwork).count
    }

    /// Ties on rating break on higher `reviewCount`, matching `ProviderSort.rating`.
    var topRatedIDs: Set<String> {
        guard let best = providers.max(by: { lhs, rhs in
            if lhs.rating == rhs.rating { return lhs.reviewCount < rhs.reviewCount }
            return lhs.rating < rhs.rating
        }) else { return [] }
        return winners { $0.rating == best.rating && $0.reviewCount == best.reviewCount }
    }

    var closestIDs: Set<String> {
        guard let best = providers.map(\.distanceMiles).min() else { return [] }
        return winners { $0.distanceMiles == best }
    }

    var soonestIDs: Set<String> {
        guard let best = providers.compactMap(nextAvailable(for:)).min() else { return [] }
        return winners { nextAvailable(for: $0) == best }
    }

    func highlights(for provider: Provider) -> [ComparisonHighlight] {
        ComparisonHighlight.allCases.filter { highlight in
            switch highlight {
            case .topRated: return topRatedIDs.contains(provider.id)
            case .closest: return closestIDs.contains(provider.id)
            case .soonest: return soonestIDs.contains(provider.id)
            }
        }
    }

    /// A highlight only means something when it separates providers, so a shared best value is not called out.
    private func winners(_ isBest: (Provider) -> Bool) -> Set<String> {
        guard providers.count >= 2 else { return [] }
        let ids = Set(providers.filter(isBest).map(\.id))
        return ids.count == providers.count ? [] : ids
    }

    static func announcement(for change: ComparisonChange, providerName: String, selectedCount: Int, limit: Int) -> String {
        switch change {
        case .added:
            return "Added \(providerName) to compare. \(selectedCount) of \(limit) selected."
        case .removed:
            return "Removed \(providerName) from compare. \(selectedCount) of \(limit) selected."
        case .limitReached:
            return "You can compare up to \(limit) providers. Remove one to add \(providerName)."
        }
    }
}
