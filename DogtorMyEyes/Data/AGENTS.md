# Provider fixture data

Applies when editing files in this directory (`providers.json`, `ProviderStore.swift`).

## `providers.json` schema

Each provider object must include:

| Field | Rules |
|-------|--------|
| `id` | Unique kebab-case slug (e.g. `biscuit-barkley`) |
| `specialty` | One of: `optometry`, `ophthalmology`, `pediatric`, `contactsAndFrames`, `lasikConsult` |
| `acceptedPlans` | Subset of `vsp`, `eyeMed`, `davis`, `spectera`, `outOfPocket` |
| `nextAvailable` | ISO8601 UTC timestamps ending in `Z` (e.g. `2026-10-27T14:00:00Z`) |
| `avatarColor` | 6-digit hex **without** `#` (e.g. `C4A35A`) |
| `rating` | Double 0–5 |
| `distanceMiles` | Non-negative double |

## Invariants

- Every provider **must** include `outOfPocket` in `acceptedPlans`. Out-of-pocket is always treated as in-network in app logic.
- Keep ~12 providers unless the user explicitly asks for more or fewer.
- After editing this file, run: `python3 scripts/verify_provider_logic.py`

## `breeds.json` schema

Backs the flagged "Browse by breed" feature. Providers have no breed-condition field, so this file is the only mapping.

- `conditions[]`: `id` (camelCase, unique), `displayName`, `specialties` (non-empty subset of the `specialty` values above).
- `breeds[]`: `id` (unique kebab-case), `name`, `aliases` (search synonyms), `conditions` (condition IDs), `note` (one factual sentence, ≤ 140 chars, informational, never diagnostic), optional `isGeneral`.
- Named breeds stay alphabetical by `name`. The two `isGeneral` entries, "Mixed breed" then "Other", come last and have no conditions.
- Every condition must be used by at least one breed. A breed with no well-known condition keeps `conditions: []` and says so in its note.
- After editing, run `python3 scripts/verify_provider_logic.py` (it validates this file and the breed filter/fallback).

## Decoder

`ProviderStore` loads with `JSONDecoder.dateDecodingStrategy = .iso8601`. Non-ISO8601 dates will fail the decode and empty the catalog.
