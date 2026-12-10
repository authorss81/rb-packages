# math_num_integer — Slice 2 Hardening Ledger

Package: `packages/math_num_integer` (pkg-math-186)
Concept: `math_math_num_integer`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. The existing public API and all
45 original tests are preserved unchanged. New test files use the canonical
`.rbl` extension. The package remains pure Redblue with no C/Rust FFI, native
shims, external processes, placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/math_num_integer.rbl` is now the canonical package entry. `package.json`
  `main` and `rb.toml` `main`/`entry`/`entrypoint` point at it.
- `src/math_num_integer.rb` is preserved as a byte-for-byte mirror for existing
  callers. `packages/math_num_integer/modules/math_num_integer.rbl` and the
  repository-root `modules/math_num_integer.rbl` resolve to the canonical
  source; the existing `.rb` module links still resolve to the mirrored `.rb`
  source.
- `tests/math_num_integer_test.rbl` is a byte-for-byte mirror of the original
  `tests/math_num_integer_test.rb`, so the canonical toolchain runs the same
  45-test nominal/edge suite. The original `.rb` test remains unchanged.

## Source changes

`src/math_num_integer.rbl` (mirrored by `src/math_num_integer.rb`):

- Added `_mni_is_finite`, which rejects non-numbers, NaN, and infinity before
  any numeric comparison or `math.floor` call.
- Routed `_mni_require_whole` through `_mni_is_finite` after the existing
  number check. Every public entry point (`gcd`, `lcm`, `extended_gcd`,
  `mod_inverse`, `gcd_lcm`, and `is_coprime`) now applies the same explicit
  finite-number rule before whole-number and safe-range validation. The
  existing `must be a number`, `must be a whole number`, and safe-range
  diagnostics are unchanged for the values they already covered.
- No public function name, signature, return shape, safe-range rule, overflow
  behavior, or documented valid-input result was changed. The original 45
  tests still pass byte-for-byte.

## Tests

Existing suite preserved:

- `tests/math_num_integer_test.rb` — 45/45 passing.
- `tests/math_num_integer_test.rbl` — canonical mirror, 45/45 passing.

New Slice 2 suites:

- `tests/math_num_integer_hardening_test.rbl` — 15 tests:
  - malformed first/second argument matrices across `gcd`, `lcm`,
    `extended_gcd`, `mod_inverse`, `gcd_lcm`, and `is_coprime` using
    `nothing`, booleans, text, empty/populated lists, empty/populated records,
    and decimal objects;
  - fractional and unsafe-number rejection across every public entry point,
    including values immediately outside both safe-range bounds;
  - direct finite-guard coverage for ordinary safe values, signed zero,
    non-numbers, and containers, plus division-by-zero rejection through the
    public error path;
  - package-prefixed diagnostic identity for whole-number, safe-range, zero
    modulus, non-invertible value, and `lcm` overflow errors;
  - signed-zero and whole-float equivalence across all public functions;
  - safe-ceiling gcd/lcm/extended-gcd/modular-inverse identities, including the
    `2` inverse modulo `2^53 - 1` and negative modular inverses;
  - `lcm` overflow rejection without corrupting later calls and
    `gcd_lcm` validation of the `lcm` side after a valid `gcd`.
- `tests/math_num_integer_spec_test.rbl` — 7 tests:
  - independent gcd vectors spanning Euclid examples, primes, powers, and
    safe-ceiling values, checking divisor properties and symmetry;
  - independent lcm vectors and the `gcd * lcm = a * b` product identity;
  - published extended-gcd coefficient vectors for `(240, 46)`, `(10, 4)`,
    `(8, 9)`, `(99, 78)`, `(17, 3120)`, and zero inputs;
  - Bezout identity checks over signed and near-ceiling inputs using exact
    decimal multiplication;
  - modular-inverse reference vectors including negative values, negative
    moduli, `123456789` modulo `1000000007`, and the safe ceiling;
  - canonical-inverse range and identity checks with decimal exactness;
  - `gcd_lcm`/`is_coprime` agreement with `gcd` and `lcm` across zero, one,
    coprime, composite, and safe-boundary cases.
- `tests/math_num_integer_stress_test.rbl` — 5 deterministic tests:
  - an exhaustive `1..80` by `1..80` gcd/lcm/extended-gcd sweep checking
    divisors, symmetry, product identity, and Bezout reconstruction;
  - a signed sweep through magnitude `60` checking sign invariance, consecutive
    coprimality, and lcm products;
  - a modular-inverse sweep over 28 moduli and 121 candidate values, covering
    canonical range, normalized remainders, negative moduli, and rejection of
    non-coprime values;
  - a 150-iteration deterministic Park–Miller LCG sweep that validates gcd
    divisibility, signed symmetry, exact Bezout reconstruction, safe `lcm`
    acceptance/overflow rejection, and prime-modulus inverses;
  - a near-ceiling portfolio covering the safe maximum, powers of two, safe
    boundary neighbors, negative inputs, exact lcm values, and expected lcm
    overflow rejections.
- `tests/math_num_integer_edge_test.rbl` — 5 tests:
  - zero and unit identities across `gcd`, `lcm`, `extended_gcd`, `gcd_lcm`,
    `is_coprime`, and `mod_inverse`, including the `(0, 0)` extended-gcd case
    and a negative unit multiple at the safe ceiling;
  - division-by-zero arguments on both sides of every public entry point,
    with post-error recovery;
  - exact safe-boundary neighbours, including signed gcd, lcm, extended-gcd
    Bezout reconstruction, and canonical modular inverses;
  - exact `lcm` overflow boundaries just below and above the safe maximum;
  - canonical modular-inverse range and product identity for signed units and
    near-ceiling values, using exact decimal multiplication.
- `tests/math_num_integer_slice2_hardening_test.rbl` — 7 tests:
  - malformed argument matrices across every public API on both sides;
  - fractional and out-of-range rejection with post-error recovery;
  - zero-modulus and non-invertible modular-inverse failure paths;
  - signed-zero and negative-modulus normalization;
  - signed boundary Bezout identity using exact decimal reconstruction;
  - `lcm` safe-boundary acceptance and overflow rejection;
  - 30 rounds of interleaved failures confirming no result corruption.
- `tests/math_num_integer_slice2_extra_test.rbl` — 6 tests:
  - whole-number float inputs (`12.0`, `0 - 4.0`) accepted identically to
    integers across every public entry point;
  - negative unit modulus (`-1`) and near-ceiling negative moduli, including
    exact canonical inverses modulo `-(2^53 - 1)`;
  - large shared factors and exact `lcm` values near the safe ceiling;
  - gcd associativity and the `gcd * lcm = |a| * |b|` identity for mixed signs;
  - extreme signed Bezout reconstruction over ceiling neighbours;
  - 25 rounds of interleaved boundary failures with clean recovery.

## Verification

- `bash ops-core/verify.sh math_num_integer target-repo` (run from the ops
  workspace root): exit 0,
  `[PASS] Package 'math_num_integer' passed delta verification (8 test file(s))`.
- Canonical `.rbl` suites: 45 (original mirror), 15 (hardening), 7 (slice2),
  6 (extra), 7 (spec), 5 (stress), and 5 (edge) — all passing.
- Preserved `.rb` suite: 45/45 passing.
- `rb lint` on the canonical source and all `.rbl` suites: exit 0.
- `rb format --check` on the canonical source and all `.rbl` suites: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

The gcd, lcm, and extended-gcd semantics follow the battle-proven
`num-integer` crate (MIT OR Apache-2.0),
https://github.com/rust-num/num-integer, including its `ExtendedGcd` record
with `gcd`, `x`, and `y` fields. Reference values were independently generated
with Python's `math.gcd`/`math.lcm` and an independent extended-Euclid
implementation. `mod_inverse` is the standard extended Euclidean modular
inverse. This package is an original pure Redblue implementation with no
copied upstream source code and no FFI.
