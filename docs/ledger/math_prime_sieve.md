# math_prime_sieve — Slice 2 Hardening Ledger

Package: `packages/math_prime_sieve` (pkg-math-127)
Scope: Slice 2 hardening plus review follow-up. The existing public API and all
40 original tests are preserved unchanged. New edge-case, malformed-input,
spec-compliance, bounded factorization, and stress coverage has been added.

## Canonical `.rbl` entry

Slice 2 now publishes `src/math_prime_sieve.rbl` as the canonical package
entry, and `package.json`/`rb.toml` point at it. `modules/math_prime_sieve.rbl`
in both the package and the repository root resolve to the canonical source.
The original `src/math_prime_sieve.rb`, the original `.rb` tests, and the
existing `.rb` module symlink are preserved unchanged for backward
compatibility. The `.rbl` source is a byte-for-byte mirror of the hardened
`.rb` source, so both entry points expose the same API and behavior.

## Source changes

`src/math_prime_sieve.rb` (mirrored by the package and repository `modules/`
symlinks):

- Added `_mps_is_finite` and routed `_mps_require_whole` through it. The
  standard `value is not value` (NaN) and `value - value is not 0` (infinity)
  probes now live in one place, so every public entry point applies the same
  finite-number rule before whole-number and safe-range checks.
- Added an explicit safe-ceiling check immediately after `next_prime` adjusts a
  candidate to a `6k +/- 1` form. A search whose first adjusted candidate lands
  above the IEEE-754 safe range now raises the package-prefixed
  `next prime exceeds the safe integer range` error directly, instead of
  leaking the generic `is_prime` safe-range message from the loop condition.
- Replaced `export all` with an explicit export list containing only the ten
  documented public functions plus the module's sieve, nth-prime, and safe
  range constants. Internal `_mps_*` helpers are no longer exported.
- Replaced the bit-at-a-time `_mps_mul_mod` loop with exact decimal
  multiplication and remainder. Products of two safe-range residues exceed the
  IEEE-754 integer precision, so decimal arithmetic keeps them exact while
  eliminating the overflow risk and the dominant cost in Miller-Rabin and rho.
- Replaced Floyd's-step Pollard rho with Brent's variant: one function
  evaluation per step, batched GCDs (`MPS_RHO_BATCH = 128`), up to eight
  deterministic constants beginning with `c = 1`, a per-attempt ceiling of
  250,000 evaluations, and a per-`prime_factors` ceiling of 2,000,000
  evaluations. Exhausting the per-call ceiling raises the catchable
  package-prefixed error `factorization exceeded the work limit` rather than
  letting the VM step budget abort the process.
- Added an integer-square-root perfect-square shortcut inside `_mps_pollard_rho`
  so exact large-prime squares such as `94,381,613^2` factor immediately.
- Added `tests` regressions for `94,381,613^2`, `94,063,843 * 94,689,703`,
  a safe-range semiprime portfolio, the `50,000`th prime, and package-prefixed
  rejection messages.
- No public function names, signatures, return shapes, or existing behavior
  inside the documented limits were changed.

`README.md` now documents the deterministic Miller-Rabin and Brent-rho
thresholds and work ceiling, the `1,000,000` sieve limit, the `50,000`
nth-prime limit, the accurate composite-marking strategy, and all three test
suites.

## Tests

- `tests/math_prime_sieve_test.rb` — existing 40 tests (unchanged, passing).
- `tests/math_prime_sieve_hardening_test.rb` — 17 tests:
  - tiny sieve limits from the negative safe floor through nine;
  - sieve-cap rejection at `1,000,001`, ten million, the safe ceiling, and
    `10^18`;
  - Carmichael numbers and the strong pseudoprimes `3,215,031,751` and
    `341,550,071,728,321`;
  - values immediately below, at, and above the `10^12` trial-division
    boundary, including products of large primes and a large prime square;
  - the largest safe prime `9,007,199,254,740,881`, the safe ceiling, and both
    safe-range rejections;
  - prime powers (`2^40`, `3^25`), `15!`, and `10^12` factorization shape;
  - large semiprimes near `10^12`, `10^15`, and the safe ceiling, plus the
    factorization of the safe ceiling itself;
  - non-positive, unsafe, fractional, text, `nothing`, boolean, container, and
    decimal input rejection across every public entry point;
  - package-prefixed diagnostic identity for sieve caps, whole-number and
    safe-range rejections, nth-prime bounds, next-prime ceilings, factor
    positivity, and twin-prime boundaries;
  - large prime gaps and safe-ceiling behavior for `next_prime`;
  - known nth primes through the 5,000th plus the position cap;
  - `count_primes`, `sieve_primes`, `is_composite`,
    `largest_prime_factor`, and `is_twin_prime` edge and boundary behavior,
    including large twin primes near `10^12`.
- `tests/math_prime_sieve_edge_cases_test.rbl` — 8 additive tests:
  - `next_prime` predecessor behavior from the negative safe floor through the
    first primes;
  - the exact `1,000,000` sieve cap, its 78,498-prime count and last values,
    plus the package-prefixed cap rejection;
  - a three-prime product above the trial-division boundary and large prime
    squares including `94,906,001^2`;
  - prime powers `5^17` and `7^15` above the trial boundary;
  - malformed inputs for `count_primes` and `largest_prime_factor`;
  - package-prefixed diagnostics for all ten public entry points;
  - list-shape and factor-ordering/product reconstruction invariants.
- `tests/math_prime_sieve_stress_test.rb` — 11 tests:
  - the full `1,000,000` sieve with 78,498 primes, last value `999,983`, and a
    strict ascending-order scan;
  - sieve/`is_prime` agreement for every value from 0 through 5,000;
  - medium prime counts at 100,000 and 200,000;
  - the 9,999th and 10,000th primes plus a sieve cross-check;
  - the 50,000th prime (`611,953`) and the package-prefixed position-cap error;
  - a dense 2-through-2,000 factorization interval checking primality,
    ordering, and product reconstruction;
  - `18!`, `2^50`, and `3^30` factorization stress;
  - a semiprime just below the safe ceiling (`94906001 * 94906051`);
  - the hard review regressions `94,381,613^2` and
    `94,063,843 * 94,689,703`, the prime square `1,000,003^2`, and a
    safe-range semiprime portfolio that must complete with correct factors;
  - high-value prime-gap walking from one million to the largest safe prime;
  - twin-prime agreement with `is_prime` for every value from 0 through 5,000.

## Verification

- Canonical `.rbl` suites: `math_prime_sieve_test.rbl` 40/40,
  `math_prime_sieve_hardening_test.rbl` 17/17,
  `math_prime_sieve_stress_test.rbl` 11/11, and
  `math_prime_sieve_edge_cases_test.rbl` 8/8 passing.
- Backward-compatible `.rb` suites: 40/40, 17/17, and 11/11 passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'math_prime_sieve' passed delta
  verification (7 test file(s))`.
- `rb lint src/math_prime_sieve.rbl`: exit 0.
- `rb format --check src/math_prime_sieve.rbl`: exit 0.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

The Sieve of Eratosthenes, `6k +/- 1` trial division, deterministic
Miller-Rabin, incremental prime search, and Pollard's rho follow the semantics
of SymPy `sympy.ntheory` (BSD-3-Clause) and CPython mathematical reference
implementations, as recorded in `rb.toml`. This package remains an original
pure Redblue implementation with no copied upstream source and no FFI shims.
