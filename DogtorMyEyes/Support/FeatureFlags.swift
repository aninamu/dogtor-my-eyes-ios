import Foundation
import SwiftUI

enum FeatureFlag: String, CaseIterable {
    case compareProviders

    var defaultValue: Bool {
        switch self {
        case .compareProviders:
            #if DEBUG
            return true
            #else
            return false
            #endif
        }
    }

    var defaultsKey: String { "FeatureFlag.\(rawValue)" }
}

/// Resolution order: launch argument (`--enable-<flag>` / `--disable-<flag>`), then UserDefaults, then the flag's default.
/// UserDefaults also picks up `-FeatureFlag.<flag> YES` launch arguments through the argument domain.
struct FeatureFlags {
    private let defaults: UserDefaults
    private let arguments: [String]

    init(defaults: UserDefaults = .standard, arguments: [String] = ProcessInfo.processInfo.arguments) {
        self.defaults = defaults
        self.arguments = arguments
    }

    func isEnabled(_ flag: FeatureFlag) -> Bool {
        if arguments.contains("--disable-\(flag.rawValue)") { return false }
        if arguments.contains("--enable-\(flag.rawValue)") { return true }
        if defaults.object(forKey: flag.defaultsKey) != nil {
            return defaults.bool(forKey: flag.defaultsKey)
        }
        return flag.defaultValue
    }

    func set(_ flag: FeatureFlag, enabled: Bool?) {
        if let enabled {
            defaults.set(enabled, forKey: flag.defaultsKey)
        } else {
            defaults.removeObject(forKey: flag.defaultsKey)
        }
    }

    /// Resolved once at launch so a flag cannot flip mid-session.
    var enabledFlags: Set<FeatureFlag> {
        Set(FeatureFlag.allCases.filter(isEnabled))
    }
}

extension EnvironmentValues {
    @Entry var enabledFeatures: Set<FeatureFlag> = []
}
