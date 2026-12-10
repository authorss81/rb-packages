# math_geo_distance — Slice 2 Hardening Ledger

Package: `packages/math_geo_distance` (pkg-math-210)
Concept: `math_math_geo_distance`

Scope: additive Slice 2 hardening for edge cases, malformed inputs,
specification compliance, and deterministic stress coverage. The existing
public API, canonical `.rbl` source, mirrored `.rb` sources, and every prior
test are preserved. The package remains pure Redblue with no C/Rust FFI,
native shims, external processes, placeholders, or unfinished markers.

## Source changes

`src/math_geo_distance.rbl` (mirrored byte-for-byte to
`src/math_geo_distance.rb` and `modules/math_geo_distance.rb`; the package
`modules/math_geo_distance.rbl` remains a symlink to the canonical source):

- Vincenty's reduced latitudes now use the local `_geo_atan2` helper on
  `(1 - f) * sin(phi)` and `cos(phi)` instead of dividing `sin(phi)` by
  `cos(phi)` before calling `_geo_atan`. This is mathematically equivalent for
  ordinary latitudes but removes the near-zero cosine division at the poles,
  so exact and near-polar inputs stay finite and stable.

No public function names, signatures, return shapes, validation rules, or
documented behaviour changed. Haversine, initial bearing, destination point,
Vincenty distance, longitude/bearing normalisation, and the catchable
`math_geo_distance:` validation errors all retain their prior contracts.

## Tests

Existing suites (preserved unchanged, all passing):

- `tests/math_geo_distance_test.rb` — 59 tests.
- `tests/math_geo_distance_test.rbl` — 59 tests.
- `tests/math_geo_distance_edge_cases_test.rbl` — 14 tests.
- `tests/math_geo_distance_hardening_test.rbl` — 14 tests.
- `tests/math_geo_distance_slice2_hardening_test.rbl` — 12 tests.
- `tests/math_geo_distance_spec_compliance_test.rbl` — 12 tests.
- `tests/math_geo_distance_stress_test.rbl` — 6 tests.

New Slice 2 suite:

- `tests/math_geo_distance_slice2_edge_extra_test.rbl` — 14 tests:
  - non-finite and malformed values rejected in every `destination_point`
    argument position, plus coordinates just beyond each boundary;
  - exact same-point contracts at both poles and across the antimeridian for
    haversine, Vincenty, and initial bearing;
  - pole-to-equator, pole-to-pole, and equatorial-quarter Vincenty references;
  - antimeridian destination round trips, whole/double circumference returns,
    and half-circumference antipode placement;
  - boundary starts across every cardinal/intercardinal bearing and several
    distances, keeping results finite and bounded;
  - finite-number helper boundaries and malformed-type rejection;
  - longitude and bearing normalisation range invariants over positive,
    negative, zero, half-turn, and multiple-turn inputs;
  - malformed direct helper calls and a mixed valid/invalid stress loop that
    leaves every public function usable;
  - a deterministic 200-case coordinate grid checking finite, bounded,
    symmetric distance and normalised bearing results.

Additional Slice 2 suite:

- `tests/math_geo_distance_slice2_pole_invariants_test.rbl` — 5 tests:
  - pole-to-pole haversine and Vincenty distances stay symmetric and match
    their reference magnitudes;
  - zero-distance destination calls preserve latitude at ordinary and polar
    starts while keeping longitude bounded for every bearing, including
    extremely large positive and negative bearings;
  - longitude and bearing normalisation are stable exactly at the
    antimeridian and multiple-turn boundaries;
  - initial bearings from both poles follow the meridian;
  - a repeated mixed valid/invalid loop confirms every public function still
    produces its documented result after 50 rounds of caught failures.

## Verification

No `[BLOCKED_BY_CORE]` findings apply. From the ops workspace:

```bash
ops-core/verify.sh math_geo_distance target-repo
```

exits `0` after running all 9 `.rbl` and `.rb` test files (195 tests).
