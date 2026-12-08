# quaternion — Slice 5 Hardening Ledger

Package: `packages/quaternion` (pkg-math.linear-138)
Concept id: `math.linear_algebra.quaternion`

Scope: Slice 5 review remediation on top of Slice 4. The existing public API,
all package files, and all 125 prior tests are preserved. `dot`, `multiply`,
`norm_squared`, and `rotate` now use compensated, mixed-scale accumulation so
large cancelling terms no longer drop small representable contributions, and
regression tests cover the review's `1e308`/`1e154`/`1` cancellation repros.

## Source changes

`packages/quaternion/src/quaternion.rb` (mirrored by
`packages/quaternion/modules/quaternion.rb`):

- Kept the Slice 4 input validation, `close` overflow safety, explicit export
  list, scaled norm/normalize/inverse paths, and `inverse` division order.
- Replaced the direct left-to-right dot and Hamilton product formulas with a
  shared exponent representation: each factor is decomposed into a mantissa and
  a power-of-two exponent, products combine by mantissa multiplication and
  exponent addition, and contributions are summed in magnitude-partitioned
  groups.
- Added Neumaier compensated accumulation for each magnitude group. A group is
  scaled by its largest exponent, summed with compensation, then rescaled; lower
  magnitude groups are processed separately and folded into the final result.
  This preserves terms such as `1` beside `+1e308` / `-1e308` cancellation and
  `2` beside overflowing `1e616` products, without requiring an overflowing
  intermediate.
- Routed `norm_squared` through the same compensated sum as `dot(value, value)`
  so the documented dot/norm-squared identity continues to hold exactly for
  mixed-magnitude finite values.
- Rewrote `rotate` to build the normalized rotation-matrix coefficients with
  compensated sums, apply the matrix to the vector with mixed-scale summation,
  and snap sub-epsilon (`< 1e-15`) rotation coefficients to zero. The snap keeps
  canonical quarter and half turns exact when huge vector components multiply a
  coefficient that is only floating-point residue, while ordinary rotations
  remain unchanged.
- Removed the superseded `_q_product3`, `_q_dot_scaled`, and
  `_q_multiply_scaled` fallbacks; the new mixed-scale helpers replace them.
  Internal helper variables use distinct prefixes because Redblue module
  variables are shared across calls, and the grouped summation is iterative so
  recursive helper calls cannot clobber live state.
- No public signatures, return shapes, Hamilton conventions, or documented
  valid inputs were removed or renamed.

## Tests

`tests/quaternion_test.rb` — original 125 tests unchanged and passing, plus 5
new review-regression tests (130 total):

- `dot` preserves `1` and `2` after `1e308` cancellation, preserves `2` when
  the individual products overflow as `1e616`, and preserves a unit beside a
  `2^53` cancellation.
- `multiply` preserves the `1e250` and `-1e54` low-order terms from the review
  repros, including all four output components for both cases.
- `multiply` still returns finite representable partial sums at `1e154`.
- `rotate` returns the exact small `-1` component for quarter-turn and
  half-turn rotations of `[1e308, 1, 1]` while preserving the huge components.
- `dot(value, value)` and `norm_squared(value)` agree for mixed-magnitude
  finite inputs.

`rb test packages/quaternion/tests/quaternion_test.rb` reports 130 total,
130 passed, 0 failed, 0 skipped, exit code 0. `rb lint` is clean for both the
source and the test file.

## Verification

- `rb test packages/quaternion/tests/quaternion_test.rb`: 130/130 passing,
  exit 0.
- `rb lint packages/quaternion/src/quaternion.rb`: exit 0.
- `rb lint packages/quaternion/tests/quaternion_test.rb`: exit 0.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (1 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Attribution

The API semantics and Hamilton-convention rotation formulas continue to follow
the `three.js` quaternion implementation (MIT),
https://github.com/mrdoob/three.js/blob/dev/src/math/Quaternion.js, as recorded
in `rb.toml`. This package remains an original pure Redblue implementation with
no copied upstream source, C shim, or FFI.
