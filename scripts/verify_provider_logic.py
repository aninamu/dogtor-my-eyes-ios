#!/usr/bin/env python3
"""Mirror ProviderStore filter/in-network logic against providers.json (Linux CI stand-in)."""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "DogtorMyEyes" / "Data" / "providers.json"
BREEDS = ROOT / "DogtorMyEyes" / "Data" / "breeds.json"

SPECIALTY_DISPLAY = {
    "optometry": "Optometry",
    "ophthalmology": "Ophthalmology",
    "pediatric": "Pediatric",
    "contactsAndFrames": "Contacts & Frames",
    "lasikConsult": "LASIK Consult",
}


def is_in_network(provider: dict, plan: str) -> bool:
    if plan == "outOfPocket":
        return True
    return plan in provider["acceptedPlans"]


def filtered(
    providers: list[dict],
    *,
    plan: str,
    in_network_only: bool = True,
    specialty: str | None = None,
    search: str = "",
    sort: str = "distance",
) -> list[dict]:
    result = list(providers)
    if in_network_only:
        result = [p for p in result if is_in_network(p, plan)]
    if specialty:
        result = [p for p in result if p["specialty"] == specialty]
    query = search.strip().lower()
    if query:
        result = [
            p
            for p in result
            if query in p["name"].lower()
            or query in p["breed"].lower()
            or query in SPECIALTY_DISPLAY[p["specialty"]].lower()
        ]
    if sort == "distance":
        result.sort(key=lambda p: p["distanceMiles"])
    elif sort == "rating":
        result.sort(key=lambda p: (-p["rating"], -p["reviewCount"]))
    return result


def breed_specialties(catalog: dict, breed: dict) -> list[str]:
    """Mirror BreedCatalog.specialties(for:) — ordered like Specialty.allCases."""
    by_id = {c["id"]: c for c in catalog["conditions"]}
    relevant = {s for cid in breed.get("conditions", []) if cid in by_id for s in by_id[cid]["specialties"]}
    return [s for s in SPECIALTY_DISPLAY if s in relevant]


def filtered_for_breed(
    providers: list[dict],
    catalog: dict,
    breed_id: str | None,
    **kwargs,
) -> tuple[list[dict], str]:
    """Mirror ProviderStore.filteredProviders + breedFilterStatus."""
    base = filtered(providers, **kwargs)
    breed = next((b for b in catalog["breeds"] if b["id"] == breed_id), None)
    if breed is None:
        return base, "inactive"
    specialties = breed_specialties(catalog, breed)
    if not specialties:
        return base, "noKnownConditions"
    matched = [p for p in base if p["specialty"] in specialties]
    if not matched:
        return base, "noMatchingProviders"
    return matched, "matched"


def specific_breeds_matching(catalog: dict, query: str) -> list[dict]:
    """Mirror BreedCatalog.specificBreeds(matching:)."""
    by_id = {c["id"]: c for c in catalog["conditions"]}
    breeds = sorted((b for b in catalog["breeds"] if not b.get("isGeneral", False)), key=lambda b: b["name"].lower())
    q = query.strip().lower()
    if not q:
        return breeds
    return [
        b
        for b in breeds
        if q in b["name"].lower()
        or any(q in a.lower() for a in b.get("aliases", []))
        or any(q in by_id[c]["displayName"].lower() for c in b.get("conditions", []) if c in by_id)
    ]


def validate_breeds(catalog: dict) -> None:
    condition_ids = [c["id"] for c in catalog["conditions"]]
    assert len(condition_ids) == len(set(condition_ids)), "duplicate condition id"
    for condition in catalog["conditions"]:
        assert condition["displayName"].strip(), condition
        assert condition["specialties"], f"{condition['id']} maps to no specialty"
        for specialty in condition["specialties"]:
            assert specialty in SPECIALTY_DISPLAY, f"{condition['id']}: unknown specialty {specialty}"

    breeds = catalog["breeds"]
    ids = [b["id"] for b in breeds]
    assert len(ids) == len(set(ids)), "duplicate breed id"
    names = [b["name"].lower() for b in breeds]
    assert len(names) == len(set(names)), "duplicate breed name"
    used_conditions: set[str] = set()
    for breed in breeds:
        assert breed["id"] == breed["id"].lower() and " " not in breed["id"], f"{breed['id']} is not kebab-case"
        assert breed["note"].strip() and len(breed["note"]) <= 140, f"{breed['id']}: note empty or too long"
        for cid in breed.get("conditions", []):
            assert cid in condition_ids, f"{breed['id']}: unknown condition {cid}"
            used_conditions.add(cid)
        if breed.get("isGeneral", False):
            assert not breed.get("conditions"), f"{breed['id']}: general entries carry no conditions"
    assert used_conditions == set(condition_ids), f"unused conditions: {set(condition_ids) - used_conditions}"

    general = [b["name"] for b in breeds if b.get("isGeneral", False)]
    assert general == ["Mixed breed", "Other"], general
    specific = [b for b in breeds if not b.get("isGeneral", False)]
    assert len(specific) >= 25, "expected a reasonable set of popular breeds"
    assert [b["name"].lower() for b in specific] == sorted(b["name"].lower() for b in specific), "breeds not alphabetical"


def main() -> int:
    providers = json.loads(DATA.read_text())
    assert len(providers) == 12

    biscuit = next(p for p in providers if p["id"] == "biscuit-barkley")
    assert is_in_network(biscuit, "vsp")
    assert not is_in_network(biscuit, "davis")
    assert is_in_network(biscuit, "outOfPocket")

    vsp = filtered(providers, plan="vsp", in_network_only=True)
    assert all(is_in_network(p, "vsp") for p in vsp)
    assert "biscuit-barkley" in {p["id"] for p in vsp}
    assert "rex-refract" not in {p["id"] for p in vsp}  # davis/outOfPocket only

    pediatric = filtered(providers, plan="vsp", in_network_only=False, specialty="pediatric")
    assert {p["id"] for p in pediatric} == {"pip-pupil", "daisy-dilate"}

    beagles = filtered(providers, plan="vsp", in_network_only=False, search="beagle")
    assert {p["id"] for p in beagles} == {"pip-pupil"}

    by_distance = filtered(providers, plan="outOfPocket", in_network_only=True, sort="distance")
    distances = [p["distanceMiles"] for p in by_distance]
    assert distances == sorted(distances)

    by_rating = filtered(providers, plan="outOfPocket", in_network_only=True, sort="rating")
    ratings = [(p["rating"], p["reviewCount"]) for p in by_rating]
    assert ratings == sorted(ratings, key=lambda t: (-t[0], -t[1]))

    catalog = json.loads(BREEDS.read_text())
    validate_breeds(catalog)
    breed = {b["id"]: b for b in catalog["breeds"]}
    assert breed_specialties(catalog, breed["collie"]) == ["ophthalmology"]
    assert breed_specialties(catalog, breed["pug"]) == ["optometry", "ophthalmology"]
    assert breed_specialties(catalog, breed["mixed-breed"]) == []

    collie, status = filtered_for_breed(providers, catalog, "collie", plan="vsp", in_network_only=True)
    assert status == "matched"
    assert {p["id"] for p in collie} == {"luna-lensworth", "mabel-macula"}

    pug, status = filtered_for_breed(providers, catalog, "pug", plan="davis", in_network_only=True)
    assert status == "matched"
    assert {p["specialty"] for p in pug} <= {"optometry", "ophthalmology"}
    assert "rex-refract" in {p["id"] for p in pug}

    # Breed specialties conflict with the specialty chip: fall back to the unnarrowed list.
    fallback, status = filtered_for_breed(providers, catalog, "collie", plan="vsp", in_network_only=False, specialty="pediatric")
    assert status == "noMatchingProviders"
    assert {p["id"] for p in fallback} == {"pip-pupil", "daisy-dilate"}

    mixed, status = filtered_for_breed(providers, catalog, "mixed-breed", plan="vsp", in_network_only=True)
    assert status == "noKnownConditions"
    assert mixed == vsp

    none_selected, status = filtered_for_breed(providers, catalog, None, plan="vsp", in_network_only=True)
    assert status == "inactive" and none_selected == vsp

    assert [b["id"] for b in specific_breeds_matching(catalog, "frenchie")] == ["french-bulldog"]
    assert "cocker-spaniel" in {b["id"] for b in specific_breeds_matching(catalog, "glaucoma")}
    assert specific_breeds_matching(catalog, "zzz") == []

    print(f"OK — {len(providers)} providers, filter/in-network logic verified")
    print(f"VSP in-network count: {len(vsp)}")
    print(f"OK — {len(catalog['breeds'])} breeds, {len(catalog['conditions'])} conditions, breed filter/fallback verified")
    return 0


if __name__ == "__main__":
    sys.exit(main())
