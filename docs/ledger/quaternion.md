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
  (2 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Spec Compliance and Stress Extension (current pass)

Added a third canonical `.rbl` suite, `tests/quaternion_spec_stress_test.rbl`
(19 tests), without changing the source or removing any prior test. The
existing `.rb` source already contained the required validation and
mixed-scale hardening, so this pass concentrates on independently exercising
specification identities and additional boundary/error coverage.

Specification identities:

- Full cyclic imaginary-unit table (`j*k=i`, `k*j=-i`, `k*i=j`, `i*k=-j`) plus
  `(i*j)*k = i*(j*k) = -1`.
- Pure-quaternion Hamilton product equals `(-dot, cross)` for a non-orthogonal
  pair of vectors.
- A `2*pi` rotation about four different axes is the negative identity.
- A half-turn quaternion is pure (`w` near zero) and squares to minus one.
- Normalization reverses sign under a negative scale, inverse of a product
  reverses factor order, and norm is multiplicative across `1e100`/`1e50`
  scale factors.
- Rotation by the inverse restores the original vector; a quarter turn about
  `z` maps each basis vector to the expected axis.

Boundary and error coverage:

- A mixed-magnitude huge axis (`1.7e308`, `1e308`, `5e-324`) still yields a
  unit quaternion; normalization keeps the dominant direction.
- `norm_squared` and `dot` agree for subnormal quaternions, and a subnormal
  times a huge component stays finite with zero vector parts.
- Zero-norm normalization, inversion, axis construction, and rotation reject
  both list and record forms, and the module remains usable afterwards.
- `new` rejects malformed parts in every position; binary entry points reject
  booleans, nested containers, and mixed-validity records; unary entry points
  reject wrong-length lists and records with a non-number part.

Stress:

- A deterministic LCG generates 300 moderate quaternions and checks inverse
  round trips, unit normalization, and rotation length preservation.

### Verification (current pass)

- `rb test packages/quaternion/tests/quaternion_test.rb`: 130/130 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_test.rbl`: 61/61 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_hardening_test.rbl`: 34/34
  passing, exit 0.
- `rb test packages/quaternion/tests/quaternion_spec_stress_test.rbl`: 19/19
  passing, exit 0.
- `rb lint packages/quaternion/tests/quaternion_spec_stress_test.rbl`: exit 0.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (4 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Attribution

The API semantics and Hamilton-convention rotation formulas continue to follow
the `three.js` quaternion implementation (MIT),
https://github.com/mrdoob/three.js/blob/dev/src/math/Quaternion.js, as recorded
in `rb.toml`. This package remains an original pure Redblue implementation with
no copied upstream source, C shim, or FFI.

## Slice 3 Acceptance Hardening (additional)

The Slice 3 hardening request was applied on top of the existing Slice 5
source. No existing public API, source file, or prior test was removed or
renamed; `src/quaternion.rb` and the original 130-test suite remain the
baseline. New work is confined to a canonical `.rbl` test suite so the
existing package keeps its working `.rb` entry point.

`packages/quaternion/tests/quaternion_test.rbl` (41 additional tests):

- Construction/spec boundaries: zero and negative zero, the largest finite
  `1.7e308` values, the smallest subnormal `5e-324` values, reflexive and
  symmetric `same`, and `close` at the exact tolerance boundary, across zero,
  with negative zero tolerance, and with a negative tolerance rejection.
- Algebra identities: additive commutativity, add/subtract round trips,
  scalar distribution and composition, scalar/Hamilton commutation,
  conjugation over add and scale, conjugation-invariant norm, `norm` versus
  `sqrt(dot(v, v))`, inverse as conjugate over squared norm, rotation as the
  quaternion sandwich, full turns, and half turns about every axis.
- Edge inputs: subnormal normalization and axis construction, negative zero
  angle, negated axis conjugation, list and extended-record rotations, and
  hugely scaled rotations including the zero vector.
- Error paths: malformed quaternion matrices on both sides of every binary
  entry point, malformed unary inputs, malformed axes/angles/vectors/rotations,
  catchable overflow in add, subtract, scale, multiply, `norm_squared`, and
  `dot`, plus module reuse after an overflowing call.
- Stress: 500 conjugate applications, 400 normalization idempotence checks,
  300 exact add/subtract round trips, 300 rotation length checks, 200 Hamilton
  associativity checks, 200 mixed-scale inverse round trips from `1e-99` to
  `1e100`, and 200 composed quarter turns compared against a direct rotation.

## Verification (Slice 3 hardening)

- `rb test packages/quaternion/tests/quaternion_test.rb`: 130/130 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_test.rbl`: 41/41 passing,
  exit 0.
- `rb lint` clean for the source and both test files.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (2 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Edge-Case Extension (current pass)

Added eight further boundary tests to the canonical `.rbl` suite without
changing the source or removing any prior test. Coverage added:

- Largest finite magnitude: `norm` of `±1.7e308` single components stays
  finite, `normalize` yields the identity, and `inverse` produces a positive
  subnormal reciprocal.
- `normalize` of a quaternion whose four components are all `1.7e308` in
  mixed signs reduces to `(0.5, -0.5, 0.5, -0.5)` with unit norm.
- Zero factors dominate huge components: multiplying a zero quaternion by a
  `1.7e308` quaternion in either order yields exact zero, `dot` with zero is
  zero in either order, and `norm_squared` of zero is zero, all without
  overflow.
- `rotate` rejects a zero rotation supplied as a list.
- `from_axis_angle` rejects an all negative-zero axis in both list and record
  form.
- `close` returns `no` for opposite `1e308` values even when the tolerance is
  `1.7e308`, because the true difference exceeds the representable tolerance.
- `same` and `close` accept extended records with extra fields on either side
  and across list/record forms.
- `rotate` normalizes a non-unit rotation supplied as a four-element list.

### Verification (current pass)

- `rb test packages/quaternion/tests/quaternion_test.rb`: 130/130 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_test.rbl`: 49/49 passing,
  exit 0.
- `rb lint` clean for the source and the `.rbl` test file.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (2 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Ceiling and Subnormal Extension (current delivery)

Added twelve further boundary tests to the canonical `.rbl` suite without
touching the source or removing any prior test (61 total). Coverage added:

- `norm` and `norm_squared` overflow just past the floating-point ceiling raise
  catchable errors, as do `dot` and `multiply` of `1e308`/`1.7e308` factors.
- `inverse` of the smallest subnormal `5e-324` raises a catchable error, and
  the module remains usable afterwards.
- `rotate` accepts a vector record carrying extra fields beyond `x`, `y`, `z`.
- `scale` by `0` and `-0.0` cancels the largest finite components exactly
  without overflowing, and `add`/`subtract` cancel `±1.7e308` exactly to zero.
- `close` compares correctly at the smallest subnormal tolerance `5e-324`.
- `from_axis_angle` accepts a huge uniform axis record with extra fields and
  remains unit length, and a huge finite angle `1e308` still yields a unit
  quaternion.
- `normalize` of negative subnormal components keeps the diagonal direction,
  `inverse` of a largest-finite component stays a positive representable
  subnormal, and `conjugate` of `±1.7e308` components is exact.

### Verification (current delivery)

- `rb test packages/quaternion/tests/quaternion_test.rb`: 130/130 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_test.rbl`: 61/61 passing,
  exit 0.
- `rb lint packages/quaternion/tests/quaternion_test.rbl`: exit 0.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (2 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Auto-Remediation Verification (current pass)

Verified the existing package against `ops-core/verify.sh` before changing
anything; all five test files already passed. No source blocker was found, so
`src/quaternion.rb` was left untouched and every prior test was preserved. The
pre-existing `tests/quaternion_edge_matrix_test.rbl` suite was extended in place
from 20 to 25 tests with additional edge coverage:

- Finite-range mixed huge components: `norm` of `[1e308, 1e308, 0, 0]` and
  `[0, 3e307, 4e307, 0]` stays finite and `normalize` yields the expected unit
  direction without overflow.
- `inverse` of a huge pure imaginary component (`1e308` and `-1e308`) returns
  the correct negative (or positive) subnormal reciprocal.
- `from_axis_angle` rejects `nothing`, booleans, strings, lists, and records in
  the angle slot.
- `close` handles signed zero across zero tolerance, rejects exact opposite
  signs at zero tolerance, and compares at the smallest subnormal tolerance.
- Full turns and half turns about canonical axes preserve huge vector
  components (`1e100`, `2e100`) within floating-point tolerance.

`README.md` now lists the edge-matrix suite among the test entry points.

### Verification (current pass)

- `rb test packages/quaternion/tests/quaternion_test.rb`: 130/130 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_test.rbl`: 61/61 passing,
  exit 0.
- `rb test packages/quaternion/tests/quaternion_hardening_test.rbl`: 34/34
  passing, exit 0.
- `rb test packages/quaternion/tests/quaternion_spec_stress_test.rbl`: 19/19
  passing, exit 0.
- `rb test packages/quaternion/tests/quaternion_edge_matrix_test.rbl`: 25/25
  passing, exit 0.
- `rb lint` clean for the source and every test file.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (5 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Completion Pass

Re-ran the full delta gate before editing; every existing test already passed.
No source blocker was found, so `src/quaternion.rb` was left untouched and no
prior test was removed. `tests/quaternion_edge_matrix_test.rbl` was extended in
place from 25 to 30 tests with five additional spec/edge assertions:

- Extended records with unrelated extra fields are accepted by `conjugate`,
  `scale`, `dot`, `norm_squared`, `normalize`, and `inverse`.
- `multiply` preserves a tagged quaternion on both sides of the identity and
  returns the scalar `norm_squared` when multiplied by its own conjugate.
- `from_axis_angle` matches the half-angle construction
  `(cos(θ/2), axis*sin(θ/2))` for a mixed-sign axis.
- A 40-step deterministic sweep checks `rotate` against the Rodrigues formula
  `v cosθ + (u×v) sinθ + u(u·v)(1-cosθ)`.
- `close` accepts tolerances just above the sum of opposite-sign magnitudes and
  rejects tolerances just below them without overflow.

### Verification (completion pass)

- `rb test packages/quaternion/tests/quaternion_edge_matrix_test.rbl`: 30/30
  passing, exit 0.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (5 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Auto-Remediation Edge Confirmation (current pass)

Re-ran `ops-core/verify.sh quaternion` before editing; the existing source and
all five prior test files already passed (274 tests total), so no source
blocker was found and `src/quaternion.rb` was left untouched. No prior test was
removed or renamed.

Added one canonical `.rbl` suite, `tests/quaternion_slice3_edge_test.rbl`
(10 tests), carrying the review-regression cases that had only existed in the
`.rb` suite into the canonical suite plus additional spec/error coverage:

- `dot` retains a representable unit term after `1e308`/`-1e308` and `2^53`
  mixed-scale cancellation, for several low-order values.
- `multiply` retains the `1e250`/`-1e54` low-order terms from both review
  repros and keeps representable `1e304`-scale partial sums finite.
- `rotate` retains the small `-1` component for quarter and half turns of
  `[1e308, 1, 1]` while preserving the huge components.
- `inverse` handles multi-component `1.4e-309` subnormal inputs without an
  intermediate overflow and round trips to the identity.
- `dot(value, value)` and `norm_squared(value)` agree for mixed-magnitude and
  subnormal finite values.
- Inverse of a unit quaternion equals its conjugate and round trips.
- Two sequential rotations agree with rotating by the composed Hamilton
  product.
- `from_axis_angle` normalizes a mixed-magnitude huge axis and leaves a vector
  parallel to that axis unchanged at a quarter turn.
- `same` and `close` distinguish opposite `1e308` values without overflowing.

### Verification (current pass)

- `rb test packages/quaternion/tests/quaternion_slice3_edge_test.rbl`: 10/10
  passing, exit 0.
- `rb lint packages/quaternion/tests/quaternion_slice3_edge_test.rbl`: exit 0.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (6 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Slice 3 Contract and Rotation-Group Extension (current delivery)

Re-ran `ops-core/verify.sh quaternion target-repo` before editing; the existing
source and all six prior test files already passed (284 tests total), so no
source blocker was found and `src/quaternion.rb` was left untouched. No prior
test was removed, renamed, or weakened.

Added one canonical `.rbl` suite,
`tests/quaternion_slice3_contract_test.rbl` (16 tests), covering algebra and
rotation-group contracts that were not yet asserted directly:

- The full ordered imaginary-unit multiplication table (`i*i = j*j = k*k =
  -1`, all six cross products with both signs) holds exactly.
- The Hamilton product distributes over addition on the left and right, and a
  real quaternion multiplies exactly like a scalar on both sides.
- Conjugation reverses a product, conjugation commutes with inversion, double
  inversion restores the original quaternion, and negating a quaternion
  negates its inverse.
- `norm` equals `sqrt(norm_squared)` for moderate, huge, subnormal, and
  mixed-magnitude finite values.
- Same-axis axis-angle rotations compose by adding their angles.
- Rotation preserves the dot product of two vectors, and maps an orthonormal
  basis to a unit, mutually orthogonal, right-handed basis (the basis cross
  products equal the rotated basis vectors).
- `from_axis_angle` stays unit for negative angles including `-1e308` and
  negative zero, and accepts axes with signed-zero components.
- `close` requires every component to be inside the tolerance, and `same`
  implies `close` at zero tolerance across zero, extreme, subnormal, and
  signed-zero values.
- `rotate` rejects zero rotations in list, record, and signed-zero record
  forms while remaining usable afterwards.
- A deterministic 100-rotation stress sweep rechecks lengths, pairwise
  orthogonality, and right-handedness of the rotated basis.

### Verification (current delivery)

- `rb test packages/quaternion/tests/quaternion_slice3_contract_test.rbl`:
  16/16 passing, exit 0.
- `rb lint packages/quaternion/tests/quaternion_slice3_contract_test.rbl`:
  exit 0.
- `bash ops-core/verify.sh quaternion target-repo` (run from the ops workspace
  root): exit 0, `[PASS] Package 'quaternion' passed delta verification
  (7 test file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.
