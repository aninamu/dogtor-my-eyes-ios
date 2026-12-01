# Dogtor My Eyes

SwiftUI iOS marketplace for browsing **in-network eye care** — every provider is a dog.

## Features

- Browse ~12 dog eye-care providers with specialty filters
- Insurance plan picker (VSP, EyeMed, Davis Vision, Spectera, Out of Pocket)
- In-network filter, search, and sort by distance or rating
- Provider detail with bio, services, accepted plans, and next slots
- Local appointment request sheet (no backend)
- Favorites persisted with `UserDefaults`
- Compare two or three providers side by side (behind the `compareProviders` feature flag)

## Feature flags

Flags live in `DogtorMyEyes/Support/FeatureFlags.swift` and resolve in this order: launch argument, then `UserDefaults`, then the flag's default.

| Flag | Default | Override |
|------|---------|----------|
| `compareProviders` | On in Debug, off in Release | `--enable-compareProviders` / `--disable-compareProviders`, or `-FeatureFlag.compareProviders YES` |

## Requirements

- Xcode 16+ (tested against Xcode 27.x tooling)
- iOS 18.0+ simulator or device

## Open & run

Requires macOS with Xcode 16+.

```bash
open DogtorMyEyes.xcodeproj
```

Or from the command line:

```bash
xcodebuild \
  -scheme DogtorMyEyes \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  build test
```

On Linux (no Xcode), validate fixture + filter logic with:

```bash
python3 scripts/verify_provider_logic.py
```

## Project layout

```
DogtorMyEyes/
  DogtorMyEyesApp.swift
  Theme.swift
  Models/Provider.swift
  Data/providers.json
  Data/ProviderStore.swift
  Support/FeatureFlags.swift
  Views/...
  Views/Compare/...
DogtorMyEyesTests/
  ProviderStoreTests.swift
  ProviderComparisonTests.swift
  FeatureFlagsTests.swift
DogtorMyEyesUITests/
  CompareProvidersUITests.swift
```

CI (`.github/workflows/ios-ci.yml`) runs unit and UI tests on an iPhone simulator, reruns the UI tests on an iPad simulator, and uploads the UI-test screenshots as the `screenshots` artifact.

Mock data lives in `DogtorMyEyes/Data/providers.json`. There is no auth and no network layer.
