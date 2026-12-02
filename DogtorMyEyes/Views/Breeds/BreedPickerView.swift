import SwiftUI

struct BreedPickerView: View {
    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var store = store
        let results = store.breedSearchResults

        List {
            if let breedLoadError = store.breedLoadError {
                ContentUnavailableView(
                    "Couldn’t load breeds",
                    systemImage: "exclamationmark.triangle",
                    description: Text(breedLoadError)
                )
            } else {
                if results.isEmpty {
                    ContentUnavailableView.search(text: store.breedSearchText)
                }

                ForEach(sections(for: results), id: \.letter) { section in
                    Section {
                        ForEach(section.breeds) { breed in
                            row(for: breed)
                        }
                    } header: {
                        Text(section.letter)
                            .accessibilityAddTraits(.isHeader)
                    }
                }

                Section {
                    ForEach(store.breedCatalog.generalBreeds) { breed in
                        row(for: breed)
                    }
                } header: {
                    Text("Not listed?")
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    Text(BreedCatalog.disclaimer)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.muted)
                        .accessibilityIdentifier("breedPicker.disclaimer")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.sand.ignoresSafeArea())
        .navigationTitle("Browse by breed")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $store.breedSearchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search breeds or eye conditions"
        )
        .toolbar {
            if store.selectedBreed != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear") { store.clearBreed() }
                        .accessibilityLabel("Clear breed filter")
                        .accessibilityIdentifier("breedPicker.clear")
                }
            }
        }
        .onDisappear { store.breedSearchText = "" }
    }

    private func row(for breed: DogBreed) -> some View {
        BreedRow(
            breed: breed,
            conditions: store.breedCatalog.conditions(for: breed),
            isSelected: store.selectedBreedID == breed.id
        ) {
            store.selectBreed(breed)
            dismiss()
        }
    }

    private func sections(for breeds: [DogBreed]) -> [BreedSection] {
        let grouped = Dictionary(grouping: breeds) { String($0.name.prefix(1)).uppercased() }
        return grouped.keys.sorted().map { BreedSection(letter: $0, breeds: grouped[$0] ?? []) }
    }
}

private struct BreedSection {
    let letter: String
    let breeds: [DogBreed]
}

private struct BreedRow: View {
    let breed: DogBreed
    let conditions: [EyeCondition]
    let isSelected: Bool
    let action: () -> Void

    private var conditionSummary: String {
        conditions.map(\.displayName).joined(separator: ", ")
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(breed.name)
                        .font(Theme.headlineFont)
                        .foregroundStyle(Theme.ink)

                    if !conditions.isEmpty {
                        Label(conditionSummary, systemImage: "eye")
                            .font(Theme.captionFont.weight(.semibold))
                            .foregroundStyle(Theme.deepTeal)
                    }

                    Text(breed.note)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.teal)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(breed.name)
        .accessibilityValue(accessibilityValue)
        .accessibilityHint("Shows providers for this breed.")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
        .accessibilityIdentifier("breedPicker.row.\(breed.id)")
    }

    private var accessibilityValue: String {
        guard !conditions.isEmpty else { return breed.note }
        return "Common eye conditions: \(conditionSummary). \(breed.note)"
    }
}

/// Entry point row shown on Browse when the `browseByBreed` flag is on.
struct BreedEntryRow: View {
    let selectedBreed: DogBreed?

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Browse by breed")
                    .font(Theme.headlineFont)
                    .foregroundStyle(Theme.ink)
                Text(selectedBreed.map { "Selected: \($0.name)" } ?? "Find providers for your dog’s breed")
                    .font(Theme.captionFont)
                    .foregroundStyle(Theme.muted)
            }
        } icon: {
            Image(systemName: "pawprint.fill")
                .foregroundStyle(Theme.teal)
        }
        .accessibilityElement(children: .combine)
    }
}

struct BreedFilterChip: View {
    let breed: DogBreed
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 6) {
                Image(systemName: "pawprint.fill")
                Text(breed.name)
                Image(systemName: "xmark.circle.fill")
            }
            .font(Theme.captionFont.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(.white)
            .background(Theme.teal, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Breed filter: \(breed.name)")
        .accessibilityHint("Removes the breed filter.")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("browse.breedChip")
    }
}

struct BreedStatusBanner: View {
    let status: BreedFilterStatus

    var body: some View {
        if let message = status.message {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text(message)
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(BreedCatalog.disclaimer)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: status.isFallback ? "info.circle.fill" : "pawprint.circle.fill")
                    .foregroundStyle(status.isFallback ? Theme.warning : Theme.teal)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("browse.breedStatus")
        }
    }
}

#Preview {
    NavigationStack {
        BreedPickerView()
    }
    .environment(ProviderStore())
}
