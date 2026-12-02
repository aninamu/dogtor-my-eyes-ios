import XCTest
@testable import DogtorMyEyes

final class BreedCatalogTests: XCTestCase {
    private func bundledCatalog() throws -> BreedCatalog {
        let data: Data
        if let url = Bundle.main.url(forResource: "breeds", withExtension: "json") {
            data = try Data(contentsOf: url)
        } else {
            let path = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("DogtorMyEyes/Data/breeds.json")
            data = try Data(contentsOf: path)
        }
        return try JSONDecoder().decode(BreedCatalog.self, from: data)
    }

    func testBundledCatalogDecodesWithPopularBreedsAndCatchAlls() throws {
        let catalog = try bundledCatalog()

        XCTAssertGreaterThanOrEqual(catalog.specificBreeds.count, 25)
        XCTAssertEqual(catalog.generalBreeds.map(\.name), ["Mixed breed", "Other"])
        for name in ["Labrador Retriever", "French Bulldog", "Golden Retriever", "German Shepherd", "Poodle", "Collie", "Cocker Spaniel", "Pug"] {
            XCTAssertTrue(catalog.specificBreeds.contains { $0.name == name }, "Missing \(name)")
        }
    }

    func testBundledCatalogIsInternallyConsistent() throws {
        let catalog = try bundledCatalog()
        let conditionIDs = Set(catalog.conditions.map(\.id))

        XCTAssertEqual(Set(catalog.breeds.map(\.id)).count, catalog.breeds.count, "Duplicate breed id")
        XCTAssertEqual(conditionIDs.count, catalog.conditions.count, "Duplicate condition id")
        for breed in catalog.breeds {
            XCTAssertFalse(breed.note.isEmpty, breed.id)
            XCTAssertTrue(Set(breed.conditionIDs).isSubset(of: conditionIDs), "\(breed.id) references an unknown condition")
            if breed.isGeneral {
                XCTAssertTrue(breed.conditionIDs.isEmpty, "\(breed.id) should not map to conditions")
            }
        }
        for condition in catalog.conditions {
            XCTAssertFalse(condition.specialties.isEmpty, "\(condition.id) maps to no specialty")
        }
    }

    func testSpecificBreedsAreAlphabetical() throws {
        let names = try bundledCatalog().specificBreeds.map(\.name)
        XCTAssertEqual(names, names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
    }

    func testWellKnownBreedConditions() throws {
        let catalog = try bundledCatalog()
        func conditionIDs(_ breedID: String) throws -> [String] {
            try XCTUnwrap(catalog.breed(id: breedID)).conditionIDs
        }

        XCTAssertTrue(try conditionIDs("collie").contains("collieEyeAnomaly"))
        XCTAssertTrue(try conditionIDs("cocker-spaniel").contains("glaucoma"))
        XCTAssertTrue(try conditionIDs("cocker-spaniel").contains("cataracts"))
        XCTAssertTrue(try conditionIDs("pug").contains("cornealUlcers"))
        XCTAssertTrue(try conditionIDs("french-bulldog").contains("cornealUlcers"))
    }

    func testSpecialtiesForBreed() throws {
        let catalog = try bundledCatalog()

        XCTAssertEqual(catalog.specialties(for: try XCTUnwrap(catalog.breed(id: "collie"))), [.ophthalmology])
        XCTAssertEqual(catalog.specialties(for: try XCTUnwrap(catalog.breed(id: "pug"))), [.optometry, .ophthalmology])
        XCTAssertEqual(catalog.specialties(for: try XCTUnwrap(catalog.breed(id: "mixed-breed"))), [])
    }

    func testSearchMatchesNameAliasAndCondition() throws {
        let catalog = try bundledCatalog()

        XCTAssertEqual(catalog.specificBreeds(matching: "  ").count, catalog.specificBreeds.count)
        XCTAssertEqual(catalog.specificBreeds(matching: "frenchie").map(\.id), ["french-bulldog"])
        XCTAssertEqual(catalog.specificBreeds(matching: "BEAGLE").map(\.id), ["beagle"])
        XCTAssertTrue(catalog.specificBreeds(matching: "collie eye").contains { $0.id == "shetland-sheepdog" })
        XCTAssertTrue(catalog.specificBreeds(matching: "zzz").isEmpty)
        XCTAssertFalse(catalog.specificBreeds(matching: "mixed").contains { $0.isGeneral })
    }

    func testBreedDecodesWithoutOptionalFields() throws {
        let json = #"{"id":"test-dog","name":"Test Dog","note":"A note."}"#
        let breed = try JSONDecoder().decode(DogBreed.self, from: Data(json.utf8))

        XCTAssertEqual(breed.aliases, [])
        XCTAssertEqual(breed.conditionIDs, [])
        XCTAssertFalse(breed.isGeneral)
    }

    func testBrowseByBreedFlagIsOffByDefault() throws {
        let suite = "BreedCatalogTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(FeatureFlag.browseByBreed.defaultValue)
        XCTAssertFalse(FeatureFlags(defaults: defaults, arguments: []).isEnabled(.browseByBreed))
        XCTAssertFalse(FeatureFlags(defaults: defaults, arguments: []).enabledFlags.contains(.browseByBreed))
        XCTAssertTrue(FeatureFlags(defaults: defaults, arguments: ["--enable-browseByBreed"]).isEnabled(.browseByBreed))

        defaults.set(true, forKey: FeatureFlag.browseByBreed.defaultsKey)
        XCTAssertTrue(FeatureFlags(defaults: defaults, arguments: []).isEnabled(.browseByBreed))
        XCTAssertFalse(FeatureFlags(defaults: defaults, arguments: ["--disable-browseByBreed"]).isEnabled(.browseByBreed))
    }
}
