import XCTest
@testable import DogtorMyEyes

final class BreedFilterTests: XCTestCase {
    private func provider(
        _ id: String,
        specialty: Specialty,
        plans: [InsurancePlan],
        distance: Double,
        rating: Double = 4.5
    ) -> Provider {
        Provider(
            id: id,
            name: "Dr. \(id)",
            breed: "Beagle",
            specialty: specialty,
            acceptedPlans: plans,
            rating: rating,
            reviewCount: 10,
            distanceMiles: distance,
            bio: "",
            services: [],
            nextAvailable: [Date()],
            avatarColor: "C4A35A"
        )
    }

    private var sampleProviders: [Provider] {
        [
            provider("optom-vsp", specialty: .optometry, plans: [.vsp, .outOfPocket], distance: 3.0),
            provider("ophth-vsp", specialty: .ophthalmology, plans: [.vsp, .outOfPocket], distance: 4.0),
            provider("ophth-eyemed", specialty: .ophthalmology, plans: [.eyeMed, .outOfPocket], distance: 1.0, rating: 5.0),
            provider("peds-vsp", specialty: .pediatric, plans: [.vsp, .outOfPocket], distance: 2.0)
        ]
    }

    private let catalog = BreedCatalog(
        conditions: [
            EyeCondition(id: "collieEyeAnomaly", displayName: "Collie eye anomaly", specialties: [.ophthalmology]),
            EyeCondition(id: "dryEye", displayName: "Dry eye", specialties: [.optometry, .ophthalmology])
        ],
        breeds: [
            DogBreed(id: "collie", name: "Collie", conditionIDs: ["collieEyeAnomaly"], note: "CEA."),
            DogBreed(id: "pug", name: "Pug", conditionIDs: ["dryEye"], note: "Dry eye."),
            DogBreed(id: "mixed-breed", name: "Mixed breed", note: "Depends.", isGeneral: true)
        ]
    )

    private func makeStore(plan: InsurancePlan = .vsp) -> ProviderStore {
        ProviderStore(providers: sampleProviders, selectedPlan: plan, breedCatalog: catalog)
    }

    private func breed(_ id: String) throws -> DogBreed {
        try XCTUnwrap(catalog.breed(id: id))
    }

    func testNoBreedLeavesFiltersUnchanged() {
        let store = makeStore()
        store.inNetworkOnly = false

        XCTAssertEqual(store.breedFilterStatus, .inactive)
        XCTAssertNil(store.breedFilterStatus.message)
        XCTAssertEqual(store.filteredProviders.map(\.id), ["ophth-eyemed", "peds-vsp", "optom-vsp", "ophth-vsp"])
    }

    func testBreedNarrowsToRelevantSpecialties() throws {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectBreed(try breed("collie"))

        XCTAssertEqual(store.filteredProviders.map(\.id), ["ophth-eyemed", "ophth-vsp"])
        XCTAssertEqual(store.breedFilterStatus, .matched(try breed("collie"), specialties: [.ophthalmology]))
        XCTAssertFalse(store.breedFilterStatus.isFallback)
        XCTAssertEqual(store.breedFilterStatus.message, "Showing Ophthalmology providers for common Collie eye conditions.")
    }

    func testBreedWithMultipleSpecialtiesKeepsSortOrder() throws {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectBreed(try breed("pug"))

        XCTAssertEqual(store.filteredProviders.map(\.id), ["ophth-eyemed", "optom-vsp", "ophth-vsp"])
        XCTAssertEqual(store.breedFilterStatus.message, "Showing Optometry and Ophthalmology providers for common Pug eye conditions.")

        store.sort = .rating
        XCTAssertEqual(store.filteredProviders.first?.id, "ophth-eyemed")
    }

    func testBreedCombinesWithInsurancePlan() throws {
        let store = makeStore(plan: .vsp)
        store.inNetworkOnly = true
        store.selectBreed(try breed("collie"))

        XCTAssertEqual(store.filteredProviders.map(\.id), ["ophth-vsp"])

        store.selectedPlan = .eyeMed
        XCTAssertEqual(store.filteredProviders.map(\.id), ["ophth-eyemed"])
    }

    func testBreedCombinesWithSearch() throws {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectBreed(try breed("pug"))
        store.searchText = "optom"

        XCTAssertEqual(store.filteredProviders.map(\.id), ["optom-vsp"])
        XCTAssertEqual(store.breedFilterStatus, .matched(try breed("pug"), specialties: [.optometry, .ophthalmology]))
    }

    func testFallsBackWhenOtherFiltersExcludeBreedSpecialties() throws {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectedSpecialty = .pediatric
        store.selectBreed(try breed("collie"))

        XCTAssertEqual(store.filteredProviders.map(\.id), ["peds-vsp"])
        XCTAssertEqual(store.breedFilterStatus, .noMatchingProviders(try breed("collie")))
        XCTAssertTrue(store.breedFilterStatus.isFallback)
        XCTAssertEqual(
            store.breedFilterStatus.message,
            "No providers for common Collie eye conditions fit your current filters. Showing all providers that fit your other filters instead."
        )
    }

    func testFallsBackToAllProvidersWhenNoProviderHasBreedSpecialty() throws {
        let optometryOnly = sampleProviders.filter { $0.specialty != .ophthalmology }
        let store = ProviderStore(providers: optometryOnly, selectedPlan: .vsp, breedCatalog: catalog)
        store.inNetworkOnly = false
        store.selectBreed(try breed("collie"))

        XCTAssertEqual(Set(store.filteredProviders.map(\.id)), Set(optometryOnly.map(\.id)))
        XCTAssertEqual(store.breedFilterStatus, .noMatchingProviders(try breed("collie")))
    }

    func testBreedWithoutConditionsFallsBackToAllProviders() throws {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectBreed(try breed("mixed-breed"))

        XCTAssertEqual(store.filteredProviders.count, sampleProviders.count)
        XCTAssertEqual(store.breedFilterStatus, .noKnownConditions(try breed("mixed-breed")))
        XCTAssertTrue(store.breedFilterStatus.isFallback)
        XCTAssertNotNil(store.breedFilterStatus.message)
    }

    func testClearingBreedRestoresList() throws {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectBreed(try breed("collie"))
        XCTAssertEqual(store.selectedBreed?.id, "collie")

        store.clearBreed()

        XCTAssertNil(store.selectedBreed)
        XCTAssertEqual(store.breedFilterStatus, .inactive)
        XCTAssertEqual(store.filteredProviders.count, sampleProviders.count)
    }

    func testUnknownBreedIDIsIgnored() {
        let store = makeStore()
        store.inNetworkOnly = false
        store.selectedBreedID = "not-a-breed"

        XCTAssertNil(store.selectedBreed)
        XCTAssertEqual(store.breedFilterStatus, .inactive)
        XCTAssertEqual(store.filteredProviders.count, sampleProviders.count)
    }

    func testBreedSearchResultsComeFromStore() {
        let store = makeStore()

        XCTAssertEqual(store.breedSearchResults.map(\.id), ["collie", "pug"])
        store.breedSearchText = "dry"
        XCTAssertEqual(store.breedSearchResults.map(\.id), ["pug"])
    }

    func testBundledStoreLoadsBreedsAndMatchesRealProviders() throws {
        let store = ProviderStore(userDefaults: try XCTUnwrap(UserDefaults(suiteName: "BreedFilterTests")), bundle: .main)
        guard store.loadError == nil else { throw XCTSkip("Host app bundle not available") }
        XCTAssertNil(store.breedLoadError)

        store.inNetworkOnly = false
        store.selectedSpecialty = nil
        store.searchText = ""
        let collie = try XCTUnwrap(store.breedCatalog.breed(id: "collie"))
        store.selectBreed(collie)

        XCTAssertFalse(store.breedFilterStatus.isFallback)
        XCTAssertTrue(store.filteredProviders.allSatisfy { $0.specialty == .ophthalmology })
        XCTAssertTrue(store.filteredProviders.contains { $0.id == "luna-lensworth" })
    }
}
