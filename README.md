# Dogtor My Eyes

SwiftUI iOS marketplace for browsing **in-network eye care** — every provider is a dog.

## Features

- Browse ~12 dog eye-care providers with specialty filters
- Insurance plan picker (VSP, EyeMed, Davis Vision, Spectera, Out of Pocket)
- In-network filter, search, and sort by distance or rating
- Provider detail with bio, services, accepted plans, and next slots
- Local appointment request sheet (no backend)
- Favorites persisted with `UserDefaults`
- Browse by dog breed (behind the default-off `browseByBreed` flag, see below)

## Browse by breed (`browseByBreed` flag)

A **Your dog → Browse by breed** row on the Browse tab opens a searchable, alphabetical list of common dog breeds, plus **Mixed breed** and **Other**. Each breed shows a short note on well-known breed-associated eye conditions. The notes are general information, not medical advice, and the app says so.

Picking a breed adds a removable chip on Browse and narrows the provider list to specialties relevant to that breed's conditions. It combines with the plan, in-network toggle, specialty chips, search, and sort. If the breed has no mapped conditions, or no provider survives the other filters, the list falls back to everything that fits the other filters and a banner explains why. The selection is session-only and is not persisted.

**Data.** Providers only carry a single `specialty`, so the mapping lives in `DogtorMyEyes/Data/breeds.json`: each breed lists condition IDs, and each condition lists the provider specialties treated as relevant (for example, Collie → Collie eye anomaly → Ophthalmology; Pug → corneal ulcers, dry eye → Optometry and Ophthalmology). Schema and rules are in [DogtorMyEyes/Data/AGENTS.md](DogtorMyEyes/Data/AGENTS.md).

**Flag.** `FeatureFlag.browseByBreed` in `DogtorMyEyes/Support/FeatureFlags.swift` is off in every build. Turn it on with the launch argument `--enable-browseByBreed`, or `-FeatureFlag.browseByBreed YES`, or by setting the `FeatureFlag.browseByBreed` UserDefaults key. `--disable-browseByBreed` always wins.

**Removing the feature.** Delete `DogtorMyEyes/Views/Breeds/`, `DogtorMyEyes/Models/DogBreed.swift`, `DogtorMyEyes/Data/breeds.json`, `DogtorMyEyesTests/Breed*Tests.swift`, the `browseByBreed` case, the `showsBreedBrowse` blocks in `BrowseView`, the "Browse by breed" section in `ProviderStore` (restore `filteredProviders` to the base filter), and the breed checks in `scripts/verify_provider_logic.py`. To ship it, flip `defaultValue` to `true` instead.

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
  Models/DogBreed.swift
  Data/providers.json
  Data/breeds.json
  Data/ProviderStore.swift
  Support/FeatureFlags.swift
  Views/...
DogtorMyEyesTests/
  ProviderStoreTests.swift
  BreedCatalogTests.swift
  BreedFilterTests.swift
```

CI (`.github/workflows/ios-ci.yml`) runs `scripts/verify_provider_logic.py` and `xcodebuild test` on a macOS runner.

Mock data lives in `DogtorMyEyes/Data/providers.json`. There is no auth and no network layer.
