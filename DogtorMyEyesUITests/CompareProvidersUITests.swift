import UIKit
import XCTest

/// Rows are listed in-network for VSP and sorted by distance: frame-fernando, biscuit-barkley, daisy-dilate, nori-nearpoint.
final class CompareProvidersUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Flows

    func testPickTwoProvidersAndCompare() {
        let app = launch()

        addToCompare("biscuit-barkley", in: app)
        XCTAssertTrue(trayStatus(in: app).label.contains("1 of 3 selected"))
        XCTAssertFalse(app.buttons["compare.tray.open"].isEnabled, "Compare needs at least two providers")

        addToCompare("daisy-dilate", in: app)
        XCTAssertTrue(trayStatus(in: app).label.contains("2 of 3 selected"))

        openComparison(in: app)
        XCTAssertTrue(app.buttons["compare.details.biscuit-barkley"].exists)
        XCTAssertTrue(app.buttons["compare.request.daisy-dilate"].exists)

        app.buttons["compare.remove.daisy-dilate"].tap()
        XCTAssertTrue(element("compare.needMore", in: app).waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["compare.remove.daisy-dilate"].exists)
    }

    func testDetailsAndRequestFromComparison() {
        let app = launch()
        addToCompare("frame-fernando", in: app)
        addToCompare("biscuit-barkley", in: app)
        openComparison(in: app)

        scrollIntoView(app.buttons["compare.request.frame-fernando"], in: app).tap()
        XCTAssertTrue(app.navigationBars["Request appointment"].waitForExistence(timeout: 3))
        app.navigationBars["Request appointment"].buttons["Cancel"].tap()

        scrollIntoView(app.buttons["compare.details.biscuit-barkley"], in: app).tap()
        XCTAssertTrue(app.navigationBars["Provider"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Dr. Biscuit Barkley, OD"].exists)
    }

    func testMaximumOfThreeAndClear() {
        let app = launch()
        addToCompare("frame-fernando", in: app)
        addToCompare("biscuit-barkley", in: app)
        addToCompare("daisy-dilate", in: app)
        XCTAssertTrue(trayStatus(in: app).label.contains("3 of 3 selected"))

        openRow("nori-nearpoint", in: app)
        let toggle = detailToggle(in: app)
        XCTAssertFalse(toggle.isEnabled, "A fourth provider cannot be added")
        goBack(in: app)

        app.buttons["compare.tray.clear"].tap()
        XCTAssertTrue(element("compare.tray", in: app).waitForNonExistence(timeout: 3))
    }

    func testFlagOffHidesCompare() {
        let app = launch(flagEnabled: false)
        openRow("biscuit-barkley", in: app)
        XCTAssertTrue(app.navigationBars["Provider"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["compare.detailToggle"].exists)
    }

    // MARK: Screenshots

    func testCaptureComparisonScreenshots() {
        let app = launch()
        addToCompare("frame-fernando", in: app)
        addToCompare("biscuit-barkley", in: app)
        addToCompare("daisy-dilate", in: app)
        snapshot("browse-with-tray")

        openComparison(in: app)
        snapshot("comparison")
        scrollIntoView(app.buttons["compare.request.frame-fernando"], in: app)
        snapshot("comparison-scrolled")
        app.swipeDown()
        app.swipeDown()

        let picker = app.buttons["compare.planPicker"]
        if picker.exists {
            picker.tap()
            let davis = app.buttons["Davis Vision"]
            if davis.waitForExistence(timeout: 3) {
                davis.tap()
                snapshot("comparison-davis")
            }
        }
    }

    func testAccessibilityTextSizeUsesStackedLayout() {
        let app = launch(extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        addToCompare("frame-fernando", in: app)
        addToCompare("biscuit-barkley", in: app)

        openComparison(in: app)
        XCTAssertTrue(app.buttons["compare.remove.frame-fernando"].exists)
        snapshot("comparison-accessibility-text")
    }

    // MARK: Helpers

    private func launch(flagEnabled: Bool = true, extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            flagEnabled ? "--enable-compareProviders" : "--disable-compareProviders",
            "-selectedInsurancePlan", "vsp",
        ] + extraArguments
        app.launch()
        return app
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func trayStatus(in app: XCUIApplication) -> XCUIElement {
        let status = element("compare.tray.status", in: app)
        XCTAssertTrue(status.waitForExistence(timeout: 3))
        return status
    }

    /// Swipes until the element sits clear of the bottom tray and tab bar, which float over scrolling content.
    @discardableResult
    private func scrollIntoView(_ target: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        var attempts = 0
        while attempts < 10 {
            if target.exists, target.isHittable {
                let overlays = [app.tabBars.firstMatch, element("compare.tray", in: app)]
                    .filter(\.exists)
                    .map(\.frame)
                if !overlays.contains(where: { $0.intersects(target.frame) }) {
                    break
                }
            }
            app.swipeUp(velocity: .slow)
            attempts += 1
        }
        XCTAssertTrue(target.exists, "Could not scroll to \(target)")
        return target
    }

    private func openRow(_ providerID: String, in app: XCUIApplication) {
        let row = element("providerRow.\(providerID)", in: app)
        XCTAssertTrue(app.navigationBars["Dogtor My Eyes"].waitForExistence(timeout: 5))
        scrollIntoView(row, in: app).tap()
    }

    private func detailToggle(in app: XCUIApplication) -> XCUIElement {
        let toggle = app.buttons["compare.detailToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        return scrollIntoView(toggle, in: app)
    }

    private func addToCompare(_ providerID: String, in app: XCUIApplication) {
        openRow(providerID, in: app)
        detailToggle(in: app).tap()
        goBack(in: app)
    }

    private func goBack(in app: XCUIApplication) {
        app.navigationBars["Provider"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Dogtor My Eyes"].waitForExistence(timeout: 5))
    }

    private func openComparison(in app: XCUIApplication) {
        let open = app.buttons["compare.tray.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 3))
        open.tap()
        XCTAssertTrue(app.navigationBars["Compare"].waitForExistence(timeout: 5))
    }

    /// Kept on the result bundle, and also written to `SCREENSHOT_DIR` when CI passes `TEST_RUNNER_SCREENSHOT_DIR`.
    private func snapshot(_ name: String) {
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(device)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let directory = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? screenshot.pngRepresentation.write(to: folder.appendingPathComponent("\(device)-\(name).png"))
    }
}
