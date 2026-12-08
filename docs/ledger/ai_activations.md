# ai_activations — Slice 3 Hardening Ledger

Package: `packages/ai_activations` (pkg-pkg-141)
Concept: `ai.inference.activations`

Scope: harden the existing pure-Redblue activation package with edge-case
handling, malformed-input rejection, spec-compliance coverage, and bounded
stress tests. All existing public functions, behavior, manifests, and original
tests are preserved. No C/Rust FFI, host process, placeholder, or TODO was
introduced.

## Public API (unchanged)

`src/ai_activations.rb` (mirrored through `modules/ai_activations.rb` and
`packages/ai_activations/modules/ai_activations.rb`) still exports:

- `relu(value)`
- `leaky_relu(value, alpha)`
- `sigmoid(value)`
- `tanh(value)`
- `softmax(value)`
- `argmax(value)`

Signatures, return shapes, elementwise list behavior, default `alpha` of `0.01`,
and tie-breaking (lowest index) are unchanged.

## Source hardening

- Replaced `export all` with an explicit export list for only the documented
  public functions. The list records the supported public surface, but in
  Redblue v0.16.0 `export` does **not** make non-exported members unreachable:
  the `_aa_*` helpers remain callable from outside the module. This is logged as
  a `[BLOCKED_BY_CORE]` runtime limitation (OOS-003 in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`). The helpers are pure and hardened, so
  exposing them does not bypass the length cap or alter public results.
- Hardened `_aa_activate_scalar` to dispatch explicitly on `mode` and reject an
  unknown mode with a catchable error. Previously any unrecognized mode silently
  fell through to the tanh branch. Because the helper is externally reachable
  under OOS-003, it now also validates its direct `value` and `alpha` arguments
  with package-level errors instead of relying on native math failures.
- `_aa_fail` call sites now use explicit `give back _aa_fail(...)` control flow.
  If assertions were ever compiled out, an invalid or over-cap value returns
  immediately instead of falling through and copying an oversized list. The
  unreachable trailing `give back nothing` was removed.
- Added `_aa_is_finite_number`: rejects non-numbers, `NaN`
  (`value is not value`), and infinities (`value - value is not 0`) before any
  arithmetic. This makes the documented "finite numbers" contract enforced even
  if a future runtime starts producing non-finite values from arithmetic.
- `leaky_relu` now applies an explicit overflow policy. When `alpha` is greater
  than `1`, it compares `abs(value)` against `AA_MAX_FINITE / alpha` before
  multiplying and raises a catchable package error for an out-of-range product.
  The multiplication is also guarded defensively so an exact-boundary rounding
  case is converted to the same package error instead of a native overflow.
- `_aa_vector` distinguishes an over-limit list from a malformed list and
  reports the 131,072-entry cap in the catchable error. Validation rejects
  nested lists, records, booleans, `nothing`, text, and any non-finite element.
- `leaky_relu` validates `alpha` as a finite number before the existing
  non-negative check. Passing `nothing` still selects the `0.01` default.
- Replaced copy-on-`push` result construction in `_aa_vector`, `_aa_activate`,
  and `softmax` with in-place `append`. Large accepted vectors are now linear in
  their length instead of quadratic.
- Introduced `AA_MAX_VECTOR_LENGTH = 131072`, `AA_SOFTMAX_FLOOR = 745`,
  `AA_TANH_SERIES_LIMIT = 0.0001`, and `AA_MAX_FINITE` as named constants so the
  cap, the stable softmax underflow floor, the tanh series boundary, and the
  overflow threshold are documented in one place.
- `tanh` now uses the series `x - x^3/3` for `abs(x) < 0.0001` before falling
  back to the exp-based formula. The old formula lost all precision when
  `exp(-abs(x))` rounded to `1`, so tiny inputs such as `1e-17` collapsed to
  exactly `0` and lost their sign. Tiny inputs now keep their magnitude and sign.
- Removed the unreachable softmax zero-total guard; the maximum element always
  contributes `exp(0) = 1`, so the total cannot be zero.
- Kept the stable softmax formulation: subtract the maximum score before
  exponentiation and treat contributions more than 745 below the maximum as
  zero, which is below the smallest representable double and avoids underflow
  work without changing the distribution.

## Tests

`tests/ai_activations_test.rb`: all 36 original tests remain, with the weak
input-immutability and large-vector stress assertions extended to check output
values instead of only output lengths. The suite now has 54 tests: 18 more than
the original 36. The previous 200,000-entry cap test was replaced by
exact-boundary tests, and additional edge-case tests cover overflow and direct
helper validation.

Coverage includes:

- tiny-argument `tanh` values (`1e-8`, `1e-12`, `1e-14`, `1e-17`, `-1.7e-17`),
  sign preservation, the series/exp boundary, and elementwise tiny-vector input
- `sigmoid` and `softmax` accuracy for tiny arguments near the half/ uniform
  points
- exactly 131,072 entries accepted by all six public functions, with value,
  length, argmax, and softmax sum-to-one assertions
- exactly 131,073 entries rejected by all six public functions at the boundary,
  followed by truncating the same list to 131,072 entries and asserting every
  function succeeds, which isolates the cap as the only failure cause
- scalar, vector, and directly-called-helper `leaky_relu` overflow rejection for
  finite inputs whose scaled product would leave the finite double range
- unknown internal activation modes rejected rather than silently treated as
  tanh, and direct helper calls rejecting malformed values and slopes
- nested lists, records, booleans, and `nothing` rejected by scalar activations,
  softmax, and argmax
- `leaky_relu` default slope when `alpha` is `nothing`; invalid text, boolean,
  list, and negative slopes
- input-list immutability with output-value checks for sigmoid, tanh,
  leaky_relu, softmax, relu, and argmax
- softmax underflow for distant scores, score-shift equivalence, and uniform
  output for equal negative and positive scores
- argmax repeated extrema, all-equal vectors, and input immutability
- bounded stress over a 4,096-element vector through every public function,
  including representative relu, leaky_relu, sigmoid, and tanh value checks plus
  a softmax sum-to-one check (the test asserts values rather than claiming a
  specific wall-clock complexity)

## Known limitations ([BLOCKED_BY_CORE])

- OOS-003: Redblue v0.16.0 does not enforce module-member visibility for an
  explicit `export` list. `A._aa_is_finite_number(1)` and
  `A._aa_activate_scalar(5, "bogus", 0)` are reachable from outside the module.
  Mitigation: all helpers are pure, bounded, reject unknown modes, and
  `_aa_activate_scalar` validates its direct `value` and `alpha` arguments with
  package-level errors; the hidden-helper claim in the previous ledger draft was
  incorrect and has been removed.
- OOS-004: `try` / `catch` delivers only the generic text `error` to the catch
  binding in this runtime, so tests cannot assert that the over-cap error
  message contains `131072`. Mitigation: the suite asserts exact-cap success and
  cap-plus-one rejection for all six functions, then truncates the rejected list
  to 131,072 entries and asserts every function succeeds, which isolates the cap
  path from unrelated errors and step-budget aborts.
- The current runtime cannot construct `NaN` or infinity from source, so the
  finiteness guard is defensive and not directly exercised by a test. Overflow
  from finite `leaky_relu` operands is exercised and now rejected by the package
  before any overflowing arithmetic can escape.

## Verification

- `rb test packages/ai_activations/tests/ai_activations_test.rb`: 54/54 passing,
  exit 0.
- `rb format --check` and `rb lint` pass for the source and test file.
- `ops-core/verify.sh ai_activations` from the ops root: exit 0.

No C/Rust FFI, shim, placeholder, or TODO is present in the package source.
