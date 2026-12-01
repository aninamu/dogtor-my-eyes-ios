import XCTest
@testable import DogtorMyEyes

final class FeatureFlagsTests: XCTestCase {
    private func isolatedDefaults() throws -> UserDefaults {
        let suite = "FeatureFlagsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testCompareDefaultIsOnInDebugBuildsOnly() throws {
        let flags = FeatureFlags(defaults: try isolatedDefaults(), arguments: [])
        #if DEBUG
        XCTAssertTrue(flags.isEnabled(.compareProviders))
        #else
        XCTAssertFalse(flags.isEnabled(.compareProviders))
        #endif
    }

    func testUserDefaultsOverrideDefault() throws {
        let flags = FeatureFlags(defaults: try isolatedDefaults(), arguments: [])

        flags.set(.compareProviders, enabled: false)
        XCTAssertFalse(flags.isEnabled(.compareProviders))
        XCTAssertFalse(flags.enabledFlags.contains(.compareProviders))

        flags.set(.compareProviders, enabled: true)
        XCTAssertTrue(flags.isEnabled(.compareProviders))
        XCTAssertTrue(flags.enabledFlags.contains(.compareProviders))

        flags.set(.compareProviders, enabled: nil)
        XCTAssertEqual(flags.isEnabled(.compareProviders), FeatureFlag.compareProviders.defaultValue)
    }

    func testLaunchArgumentsWinOverUserDefaults() throws {
        let defaults = try isolatedDefaults()

        defaults.set(true, forKey: FeatureFlag.compareProviders.defaultsKey)
        XCTAssertFalse(FeatureFlags(defaults: defaults, arguments: ["--disable-compareProviders"]).isEnabled(.compareProviders))

        defaults.set(false, forKey: FeatureFlag.compareProviders.defaultsKey)
        XCTAssertTrue(FeatureFlags(defaults: defaults, arguments: ["--enable-compareProviders"]).isEnabled(.compareProviders))
    }
}
