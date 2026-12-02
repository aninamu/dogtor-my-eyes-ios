import Foundation

struct EyeCondition: Identifiable, Codable, Hashable {
    let id: String
    let displayName: String
    /// Provider specialties treated as relevant when a breed lists this condition.
    let specialties: [Specialty]
}

struct DogBreed: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let aliases: [String]
    let conditionIDs: [String]
    let note: String
    /// Catch-all entries ("Mixed breed", "Other") listed after the alphabetical breeds.
    let isGeneral: Bool

    init(
        id: String,
        name: String,
        aliases: [String] = [],
        conditionIDs: [String] = [],
        note: String,
        isGeneral: Bool = false
    ) {
        self.id = id
        self.name = name
        self.aliases = aliases
        self.conditionIDs = conditionIDs
        self.note = note
        self.isGeneral = isGeneral
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        aliases = try container.decodeIfPresent([String].self, forKey: .aliases) ?? []
        conditionIDs = try container.decodeIfPresent([String].self, forKey: .conditionIDs) ?? []
        note = try container.decode(String.self, forKey: .note)
        isGeneral = try container.decodeIfPresent(Bool.self, forKey: .isGeneral) ?? false
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, aliases, note, isGeneral
        case conditionIDs = "conditions"
    }
}

/// Bundled breed → eye condition → provider specialty mapping, loaded from `breeds.json`.
struct BreedCatalog: Codable, Hashable {
    let conditions: [EyeCondition]
    let breeds: [DogBreed]

    static let empty = BreedCatalog(conditions: [], breeds: [])

    static let disclaimer = "General information only, not medical advice. Ask a veterinarian about your dog's eyes."

    /// Named breeds, alphabetical by name.
    var specificBreeds: [DogBreed] {
        breeds
            .filter { !$0.isGeneral }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// "Mixed breed" and "Other", in fixture order.
    var generalBreeds: [DogBreed] {
        breeds.filter(\.isGeneral)
    }

    func breed(id: String) -> DogBreed? {
        breeds.first { $0.id == id }
    }

    func conditions(for breed: DogBreed) -> [EyeCondition] {
        breed.conditionIDs.compactMap { id in conditions.first { $0.id == id } }
    }

    /// Specialties relevant to a breed's common conditions, in `Specialty.allCases` order.
    func specialties(for breed: DogBreed) -> [Specialty] {
        let relevant = Set(conditions(for: breed).flatMap(\.specialties))
        return Specialty.allCases.filter(relevant.contains)
    }

    /// Named breeds whose name, alias, or condition name contains `query`. Empty query returns all.
    func specificBreeds(matching query: String) -> [DogBreed] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return specificBreeds }
        return specificBreeds.filter { breed in
            breed.name.localizedCaseInsensitiveContains(trimmed)
                || breed.aliases.contains { $0.localizedCaseInsensitiveContains(trimmed) }
                || conditions(for: breed).contains { $0.displayName.localizedCaseInsensitiveContains(trimmed) }
        }
    }
}

enum BreedFilterStatus: Equatable {
    case inactive
    case matched(DogBreed, specialties: [Specialty])
    /// The breed has no mapped conditions (e.g. "Mixed breed"), so no breed filter is applied.
    case noKnownConditions(DogBreed)
    /// The breed's specialties exist but none of them survive the other filters.
    case noMatchingProviders(DogBreed)

    var breed: DogBreed? {
        switch self {
        case .inactive: return nil
        case .matched(let breed, _), .noKnownConditions(let breed), .noMatchingProviders(let breed): return breed
        }
    }

    var isFallback: Bool {
        switch self {
        case .noKnownConditions, .noMatchingProviders: return true
        case .inactive, .matched: return false
        }
    }

    var message: String? {
        switch self {
        case .inactive:
            return nil
        case .matched(let breed, let specialties):
            let names = Self.joinedList(specialties.map(\.displayName))
            return "Showing \(names) providers for common \(breed.name) eye conditions."
        case .noKnownConditions(let breed):
            return "No breed-specific eye conditions listed for \(breed.name). Showing all providers that fit your other filters."
        case .noMatchingProviders(let breed):
            return "No providers for common \(breed.name) eye conditions fit your current filters. Showing all providers that fit your other filters instead."
        }
    }

    private static func joinedList(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) and \(items[1])"
        default: return items.dropLast().joined(separator: ", ") + ", and " + (items.last ?? "")
        }
    }
}
