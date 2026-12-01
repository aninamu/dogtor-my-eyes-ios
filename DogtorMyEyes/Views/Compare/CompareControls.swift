import SwiftUI

/// Stable identifiers for UI automation. Changing one breaks UI tests, so treat these as API.
enum CompareAccessibilityID {
    static func rowChip(_ providerID: String) -> String { "compare.chip.\(providerID)" }
    static let detailToggle = "compare.detailToggle"
    static let tray = "compare.tray"
    static let trayStatus = "compare.tray.status"
    static let trayClear = "compare.tray.clear"
    static let trayOpen = "compare.tray.open"
    static let planPicker = "compare.planPicker"
    static let clearAll = "compare.clearAll"
    static let needMore = "compare.needMore"
    static func remove(_ providerID: String) -> String { "compare.remove.\(providerID)" }
    static func details(_ providerID: String) -> String { "compare.details.\(providerID)" }
    static func request(_ providerID: String) -> String { "compare.request.\(providerID)" }
}

enum CompareChipState {
    case selected
    case available
    case full

    init(_ provider: Provider, in store: ProviderStore) {
        if store.isInComparison(provider) {
            self = .selected
        } else {
            self = store.isComparisonFull ? .full : .available
        }
    }

    var actionName: String {
        switch self {
        case .selected: return "Remove from compare"
        case .available: return "Add to compare"
        case .full: return "Compare list full"
        }
    }
}

@MainActor
enum CompareFeedback {
    static func toggle(_ provider: Provider, in store: ProviderStore) {
        let change = store.toggleComparison(provider)
        let message = ProviderComparison.announcement(
            for: change,
            providerName: provider.name,
            selectedCount: store.comparisonIDs.count,
            limit: ProviderStore.comparisonLimit
        )
        AccessibilityNotification.Announcement(message).post()
    }
}

struct CompareChip: View {
    let state: CompareChipState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(
                state == .selected ? "Comparing" : "Compare",
                systemImage: state == .selected ? "checkmark.square.fill" : "plus.square.on.square"
            )
            .font(Theme.captionFont.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(state == .selected ? .white : Theme.deepTeal)
            .background(state == .selected ? Theme.teal : Theme.teal.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(state == .full)
        .opacity(state == .full ? 0.45 : 1)
        .accessibilityLabel(state.actionName)
    }
}

struct ComparisonTray: View {
    @Environment(ProviderStore.self) private var store
    let onCompare: () -> Void

    private var count: Int { store.comparisonProviders.count }

    private var hint: String {
        if count < ProviderStore.comparisonMinimum {
            return "Pick \(ProviderStore.comparisonMinimum - count) more to compare"
        }
        if store.isComparisonFull {
            return "Maximum reached"
        }
        return "Add up to \(ProviderStore.comparisonLimit - count) more, or compare now"
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                avatars
                status
                Spacer(minLength: 4)
                buttons
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    avatars
                    status
                }
                HStack(spacing: 10) {
                    buttons
                }
            }
        }
        .frame(maxWidth: 720)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.card.shadow(.drop(color: Theme.ink.opacity(0.12), radius: 8, y: -2)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Compare selection")
        .accessibilityIdentifier(CompareAccessibilityID.tray)
    }

    private var avatars: some View {
        HStack(spacing: -10) {
            ForEach(store.comparisonProviders) { provider in
                ProviderAvatar(provider: provider, size: 34)
                    .overlay(Circle().stroke(Theme.card, lineWidth: 2))
            }
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count) of \(ProviderStore.comparisonLimit) selected")
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.ink)
            Text(hint)
                .font(Theme.captionFont)
                .foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(CompareAccessibilityID.trayStatus)
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Clear") {
            store.clearComparison()
            AccessibilityNotification.Announcement("Compare list cleared.").post()
        }
        .font(Theme.bodyFont)
        .buttonStyle(.bordered)
        .tint(Theme.deepTeal)
        .accessibilityLabel("Clear compare list")
        .accessibilityIdentifier(CompareAccessibilityID.trayClear)

        Button(action: onCompare) {
            Label("Compare", systemImage: "rectangle.split.3x1")
                .font(Theme.headlineFont)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.teal)
        .disabled(!store.canCompare)
        .accessibilityHint(store.canCompare ? "Opens the side-by-side comparison" : "Select at least \(ProviderStore.comparisonMinimum) providers")
        .accessibilityIdentifier(CompareAccessibilityID.trayOpen)
    }
}

private struct ComparisonTrayModifier: ViewModifier {
    @Environment(ProviderStore.self) private var store
    @Environment(\.enabledFeatures) private var features
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showComparison = false

    func body(content: Content) -> some View {
        if features.contains(.compareProviders) {
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !store.comparisonIDs.isEmpty {
                        ComparisonTray { showComparison = true }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(reduceMotion ? nil : .snappy, value: store.comparisonIDs.isEmpty)
                .navigationDestination(isPresented: $showComparison) {
                    ComparisonView()
                }
        } else {
            content
        }
    }
}

extension View {
    /// Adds the compare selection tray and the comparison destination. Must sit inside a `NavigationStack`.
    func comparisonTray() -> some View {
        modifier(ComparisonTrayModifier())
    }
}
