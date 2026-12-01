import SwiftUI

struct ComparisonView: View {
    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var bookingProvider: Provider?
    @State private var detailProvider: Provider?

    var body: some View {
        @Bindable var store = store
        let comparison = store.comparison

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if comparison.providers.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing to compare", systemImage: "rectangle.split.3x1")
                    } description: {
                        Text("Tap Compare on two or three providers to see them side by side.")
                    } actions: {
                        Button("Choose providers") { dismiss() }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.teal)
                    }
                } else {
                    coverageHeader(comparison, plan: $store.selectedPlan)

                    if comparison.providers.count < ProviderStore.comparisonMinimum {
                        needMoreBanner
                    }

                    if dynamicTypeSize.isAccessibilitySize {
                        stackedLayout(comparison)
                    } else {
                        gridLayout(comparison)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 960)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.sand.ignoresSafeArea())
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear") {
                    store.clearComparison()
                    dismiss()
                }
                .disabled(comparison.providers.isEmpty)
                .accessibilityLabel("Clear compare list")
                .accessibilityIdentifier(CompareAccessibilityID.clearAll)
            }
        }
        .sheet(item: $bookingProvider) { provider in
            BookingSheet(provider: provider)
        }
        // Value-based links do not push reliably on top of the isPresented destination that shows this screen.
        .navigationDestination(item: $detailProvider) { provider in
            ProviderDetailView(provider: provider)
        }
    }

    // MARK: Header

    private func coverageHeader(_ comparison: ProviderComparison, plan: Binding<InsurancePlan>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    coverageLabel
                    planPicker(plan)
                }
                VStack(alignment: .leading, spacing: 4) {
                    coverageLabel
                    planPicker(plan)
                }
            }

            Text("\(comparison.inNetworkCount) of \(comparison.providers.count) in-network for \(comparison.plan.displayName)")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.muted)
        }
    }

    private var coverageLabel: some View {
        Text("Coverage for")
            .font(Theme.bodyFont)
            .foregroundStyle(Theme.ink)
    }

    private func planPicker(_ plan: Binding<InsurancePlan>) -> some View {
        Picker("Insurance plan", selection: plan) {
            ForEach(InsurancePlan.allCases) { option in
                Text(option.displayName).tag(option)
            }
        }
        .pickerStyle(.menu)
        .tint(Theme.teal)
        .accessibilityIdentifier(CompareAccessibilityID.planPicker)
    }

    private var needMoreBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(Theme.teal)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text("Add at least one more provider to compare side by side.")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.ink)
                Button("Choose providers") { dismiss() }
                    .font(Theme.headlineFont)
                    .tint(Theme.teal)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(CompareAccessibilityID.needMore)
    }

    // MARK: Side-by-side

    private func gridLayout(_ comparison: ProviderComparison) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 8) {
            GridRow {
                ForEach(comparison.providers) { provider in
                    columnHeader(provider)
                }
            }

            ForEach(ComparisonRow.allCases) { row in
                GridRow {
                    Text(row.title)
                        .font(Theme.headlineFont)
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 10)
                        .gridCellColumns(comparison.providers.count)
                        .accessibilityAddTraits(.isHeader)
                }
                GridRow {
                    ForEach(comparison.providers) { provider in
                        let highlighted = row.highlight.map { comparison.highlights(for: provider).contains($0) } ?? false
                        cellContent(row, provider: provider, comparison: comparison)
                            .padding(10)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(
                                highlighted ? Theme.success.opacity(0.12) : Theme.card,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(row.title), \(provider.name)")
                            .accessibilityValue(accessibilityValue(row, provider: provider, comparison: comparison))
                    }
                }
            }

            GridRow {
                ForEach(comparison.providers) { provider in
                    actions(provider)
                        .padding(.top, 10)
                }
            }
        }
    }

    private func columnHeader(_ provider: Provider) -> some View {
        VStack(spacing: 8) {
            ProviderAvatar(provider: provider, size: 56)
            Text(provider.name)
                .font(Theme.headlineFont)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            removeButton(provider, showsTitle: true)
        }
        .padding(.top, 14)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: Stacked (accessibility text sizes)

    private func stackedLayout(_ comparison: ProviderComparison) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(comparison.providers) { provider in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        Text(provider.name)
                            .font(Theme.titleFont)
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 8)
                        removeButton(provider, showsTitle: false)
                    }

                    ForEach(ComparisonRow.allCases) { row in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.title)
                                .font(Theme.captionFont.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                            cellContent(row, provider: provider, comparison: comparison)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(row.title)
                        .accessibilityValue(accessibilityValue(row, provider: provider, comparison: comparison))
                    }

                    actions(provider)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement(children: .contain)
            }
        }
    }

    // MARK: Cells

    @ViewBuilder
    private func cellContent(_ row: ComparisonRow, provider: Provider, comparison: ProviderComparison) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            switch row {
            case .specialty:
                Image(systemName: provider.specialty.systemImage)
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.teal)
                Text(provider.specialty.displayName)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(provider.breed)
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.muted)
            case .rating:
                Label(String(format: "%.1f", provider.rating), systemImage: "star.fill")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.teal)
                Text("\(provider.reviewCount) reviews")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.muted)
            case .distance:
                Text(String(format: "%.1f mi", provider.distanceMiles))
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.ink)
            case .coverage:
                NetworkBadge(inNetwork: comparison.isInNetwork(provider))
            case .nextAvailable:
                if let date = comparison.nextAvailable(for: provider) {
                    Text(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                        .font(Theme.headlineFont)
                        .foregroundStyle(Theme.ink)
                    Text(date.formatted(date: .omitted, time: .shortened))
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.muted)
                } else {
                    Text("No openings listed")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.muted)
                }
            case .plans:
                ForEach(provider.acceptedPlans) { plan in
                    Text(plan.displayName)
                        .font(Theme.captionFont.weight(plan == comparison.plan ? .bold : .regular))
                        .foregroundStyle(plan == comparison.plan ? Theme.ink : Theme.muted)
                }
            }

            if let highlight = row.highlight, comparison.highlights(for: provider).contains(highlight) {
                Label(highlight.displayName, systemImage: highlight.systemImage)
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundStyle(Theme.success)
            }
        }
    }

    private func accessibilityValue(_ row: ComparisonRow, provider: Provider, comparison: ProviderComparison) -> String {
        var value: String
        switch row {
        case .specialty:
            value = "\(provider.specialty.displayName), \(provider.breed)"
        case .rating:
            value = String(format: "%.1f stars", provider.rating) + ", \(provider.reviewCount) reviews"
        case .distance:
            value = String(format: "%.1f miles away", provider.distanceMiles)
        case .coverage:
            let status = comparison.isInNetwork(provider) ? "In-network" : "Out-of-network"
            value = "\(status) for \(comparison.plan.displayName)"
        case .nextAvailable:
            value = comparison.nextAvailable(for: provider)?.formatted(date: .complete, time: .shortened) ?? "No openings listed"
        case .plans:
            value = provider.acceptedPlans.map(\.displayName).joined(separator: ", ")
        }
        if let highlight = row.highlight, comparison.highlights(for: provider).contains(highlight) {
            value += ". \(highlight.displayName)"
        }
        return value
    }

    // MARK: Actions

    private func removeButton(_ provider: Provider, showsTitle: Bool) -> some View {
        Button {
            store.removeFromComparison(provider)
            AccessibilityNotification.Announcement(
                ProviderComparison.announcement(
                    for: .removed,
                    providerName: provider.name,
                    selectedCount: store.comparisonIDs.count,
                    limit: ProviderStore.comparisonLimit
                )
            ).post()
        } label: {
            Group {
                if showsTitle {
                    Label("Remove", systemImage: "xmark")
                        .font(Theme.captionFont.weight(.semibold))
                } else {
                    Image(systemName: "xmark.circle.fill")
                        .font(Theme.headlineFont)
                }
            }
            .foregroundStyle(Theme.muted)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(provider.name) from compare")
        .accessibilityIdentifier(CompareAccessibilityID.remove(provider.id))
    }

    private func actions(_ provider: Provider) -> some View {
        VStack(spacing: 8) {
            Button {
                bookingProvider = provider
            } label: {
                Text("Request")
                    .font(Theme.captionFont.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.teal)
            .disabled(provider.nextAvailable.isEmpty)
            .accessibilityLabel("Request appointment with \(provider.name)")
            .accessibilityIdentifier(CompareAccessibilityID.request(provider.id))

            Button {
                detailProvider = provider
            } label: {
                Text("Details")
                    .font(Theme.captionFont.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
            .tint(Theme.deepTeal)
            .accessibilityLabel("View details for \(provider.name)")
            .accessibilityIdentifier(CompareAccessibilityID.details(provider.id))
        }
    }
}

private enum ComparisonRow: String, CaseIterable, Identifiable {
    case specialty
    case rating
    case distance
    case coverage
    case nextAvailable
    case plans

    var id: String { rawValue }

    var title: String {
        switch self {
        case .specialty: return "Specialty"
        case .rating: return "Rating"
        case .distance: return "Distance"
        case .coverage: return "Your coverage"
        case .nextAvailable: return "Next available"
        case .plans: return "Accepted plans"
        }
    }

    var highlight: ComparisonHighlight? {
        switch self {
        case .rating: return .topRated
        case .distance: return .closest
        case .nextAvailable: return .soonest
        case .specialty, .coverage, .plans: return nil
        }
    }
}

#Preview {
    let store = ProviderStore()
    for id in ["biscuit-barkley", "daisy-dilate", "frame-fernando"] {
        if let provider = store.provider(id: id) {
            store.toggleComparison(provider)
        }
    }
    return NavigationStack {
        ComparisonView()
    }
    .environment(store)
}
