import XCTest
@testable import DogtorMyEyes

final class ProviderComparisonTests: XCTestCase {
    private func makeProvider(
        id: String,
        plans: [InsurancePlan] = [.outOfPocket],
        rating: Double = 4.5,
        reviewCount: Int = 10,
        distance: Double = 1.0,
        slots: [Date] = [Date(timeIntervalSince1970: 1_000)]
    ) -> Provider {
        Provider(
            id: id,
            name: "Dr. \(id)",
            breed: "Beagle",
            specialty: .optometry,
            acceptedPlans: plans,
            rating: rating,
            reviewCount: reviewCount,
            distanceMiles: distance,
            bio: "",
            services: [],
            nextAvailable: slots,
            avatarColor: "C4A35A"
        )
    }

    private var catalog: [Provider] {
        (1...5).map { makeProvider(id: "p\($0)", distance: Double($0)) }
    }

    // MARK: Selection

    func testToggleAddsInPickOrderAndRemoves() {
        let store = ProviderStore(providers: catalog)

        XCTAssertEqual(store.toggleComparison(catalog[2]), .added)
        XCTAssertEqual(store.toggleComparison(catalog[0]), .added)
        XCTAssertEqual(store.comparisonProviders.map(\.id), ["p3", "p1"])
        XCTAssertTrue(store.isInComparison(catalog[2]))

        XCTAssertEqual(store.toggleComparison(catalog[2]), .removed)
        XCTAssertEqual(store.comparisonIDs, ["p1"])
        XCTAssertFalse(store.isInComparison(catalog[2]))
    }

    func testSingleSelectionCannotCompare() {
        let store = ProviderStore(providers: catalog)
        XCTAssertFalse(store.canCompare)

        store.toggleComparison(catalog[0])
        XCTAssertFalse(store.canCompare)

        store.toggleComparison(catalog[1])
        XCTAssertTrue(store.canCompare)
    }

    func testLimitBlocksFourthProviderButAllowsRemoval() {
        let store = ProviderStore(providers: catalog)
        catalog.prefix(3).forEach { store.toggleComparison($0) }

        XCTAssertTrue(store.isComparisonFull)
        XCTAssertFalse(store.canAddToComparison(catalog[3]))
        XCTAssertTrue(store.canAddToComparison(catalog[0]))

        XCTAssertEqual(store.toggleComparison(catalog[3]), .limitReached)
        XCTAssertEqual(store.comparisonIDs, ["p1", "p2", "p3"])

        store.removeFromComparison(catalog[1])
        XCTAssertFalse(store.isComparisonFull)
        XCTAssertEqual(store.toggleComparison(catalog[3]), .added)
        XCTAssertEqual(store.comparisonIDs, ["p1", "p3", "p4"])
    }

    func testClearEmptiesSelection() {
        let store = ProviderStore(providers: catalog)
        catalog.prefix(3).forEach { store.toggleComparison($0) }

        store.clearComparison()

        XCTAssertTrue(store.comparisonIDs.isEmpty)
        XCTAssertTrue(store.comparisonProviders.isEmpty)
        XCTAssertFalse(store.canCompare)
    }

    func testChipStateReflectsSelectionAndLimit() {
        let store = ProviderStore(providers: catalog)
        XCTAssertEqual(CompareChipState(catalog[0], in: store), .available)

        catalog.prefix(3).forEach { store.toggleComparison($0) }

        XCTAssertEqual(CompareChipState(catalog[0], in: store), .selected)
        XCTAssertEqual(CompareChipState(catalog[4], in: store), .full)
    }

    func testComparisonUsesSelectedPlan() {
        let vspOnly = makeProvider(id: "vsp", plans: [.vsp, .outOfPocket])
        let davisOnly = makeProvider(id: "davis", plans: [.davis, .outOfPocket])
        let store = ProviderStore(providers: [vspOnly, davisOnly], selectedPlan: .vsp)
        store.toggleComparison(vspOnly)
        store.toggleComparison(davisOnly)

        XCTAssertEqual(store.comparison.inNetworkCount, 1)
        XCTAssertTrue(store.comparison.isInNetwork(vspOnly))
        XCTAssertFalse(store.comparison.isInNetwork(davisOnly))

        store.selectedPlan = .outOfPocket
        XCTAssertEqual(store.comparison.inNetworkCount, 2)
    }

    // MARK: Highlights

    func testHighlightsPickBestRatingDistanceAndSoonestSlot() {
        let early = Date(timeIntervalSince1970: 100)
        let late = Date(timeIntervalSince1970: 900)
        let a = makeProvider(id: "a", rating: 4.9, distance: 3.0, slots: [late, early])
        let b = makeProvider(id: "b", rating: 4.5, distance: 1.0, slots: [late])
        let comparison = ProviderComparison(providers: [a, b], plan: .vsp)

        XCTAssertEqual(comparison.nextAvailable(for: a), early)
        XCTAssertEqual(comparison.highlights(for: a), [.topRated, .soonest])
        XCTAssertEqual(comparison.highlights(for: b), [.closest])
    }

    func testRatingTieBreaksOnReviewCount() {
        let fewer = makeProvider(id: "fewer", rating: 4.9, reviewCount: 10)
        let more = makeProvider(id: "more", rating: 4.9, reviewCount: 200)
        let comparison = ProviderComparison(providers: [fewer, more], plan: .vsp)

        XCTAssertEqual(comparison.topRatedIDs, ["more"])
    }

    func testSharedBestValueIsNotHighlighted() {
        let a = makeProvider(id: "a", distance: 2.0)
        let b = makeProvider(id: "b", distance: 2.0)
        let comparison = ProviderComparison(providers: [a, b], plan: .vsp)

        XCTAssertTrue(comparison.closestIDs.isEmpty)
        XCTAssertTrue(comparison.topRatedIDs.isEmpty)
        XCTAssertTrue(comparison.soonestIDs.isEmpty)
    }

    func testTiedWinnersAmongThreeAreBothHighlighted() {
        let a = makeProvider(id: "a", distance: 1.0)
        let b = makeProvider(id: "b", distance: 1.0)
        let c = makeProvider(id: "c", distance: 4.0)
        let comparison = ProviderComparison(providers: [a, b, c], plan: .vsp)

        XCTAssertEqual(comparison.closestIDs, ["a", "b"])
    }

    func testSingleProviderHasNoHighlights() {
        let comparison = ProviderComparison(providers: [makeProvider(id: "solo")], plan: .vsp)
        XCTAssertTrue(comparison.highlights(for: comparison.providers[0]).isEmpty)
    }

    func testProviderWithoutSlotsIsNeverSoonest() {
        let open = makeProvider(id: "open")
        let booked = makeProvider(id: "booked", slots: [])
        let comparison = ProviderComparison(providers: [open, booked], plan: .vsp)

        XCTAssertNil(comparison.nextAvailable(for: booked))
        XCTAssertEqual(comparison.soonestIDs, ["open"])
    }

    func testAnnouncements() {
        XCTAssertEqual(
            ProviderComparison.announcement(for: .added, providerName: "Dr. Pip", selectedCount: 2, limit: 3),
            "Added Dr. Pip to compare. 2 of 3 selected."
        )
        XCTAssertEqual(
            ProviderComparison.announcement(for: .removed, providerName: "Dr. Pip", selectedCount: 0, limit: 3),
            "Removed Dr. Pip from compare. 0 of 3 selected."
        )
        XCTAssertEqual(
            ProviderComparison.announcement(for: .limitReached, providerName: "Dr. Pip", selectedCount: 3, limit: 3),
            "You can compare up to 3 providers. Remove one to add Dr. Pip."
        )
    }
}
