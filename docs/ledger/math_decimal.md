# math_decimal — Slice 2 Hardening Ledger

Package: `packages/math_decimal` (pkg-math-209)
Concept: `math_math_decimal`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs,
documented valid-input behavior, and the original 52-test `.rb` suite are
preserved. The package remains pure Redblue with no FFI, native shims,
external processes, placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/math_decimal.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it.
- `src/math_decimal.rb` is preserved as a byte-for-byte mirror for existing
  callers and existing `.rb` tests.
- `modules/math_decimal.rbl` resolves to the canonical source, and
  `modules/math_decimal.rb` resolves to the mirror.
- The original `tests/math_decimal_test.rb` is preserved unchanged. A `.rbl`
  mirror of its 52 tests was added for the canonical toolchain.

## Source changes (`src/math_decimal.rbl`, mirrored to `src/math_decimal.rb`)

- Added `_md_is_digits()` and `_md_require_digits()`. The exported big-integer
  helpers now reject non-text values, empty strings, and strings containing
  non-digit characters through the package error path instead of failing in
  an arithmetic loop or silently truncating input.
- `_md_big_divmod()` now normalizes and validates both operands and rejects a
  zero divisor before entering the subtraction loop. Previously a direct call
  such as `_md_big_divmod("10", "0")` could exhaust the VM step budget.
- `_md_big_subtract()` rejects a minuend smaller than the subtrahend instead of
  returning a wrapped digit string. Internal callers always subtract a larger
  or equal value, so valid division and rounding results are unchanged.
- `_md_big_multiply_single()` validates that the multiplier is a whole number
  from 0 to 9 and validates the multiplicand digits.
- `_md_big_add()`, `_md_big_multiply()`, and `_md_big_compare()` validate their
  digit-string operands.
- `_md_zeros()` requires a non-negative whole number count, and `_md_pow10()`
  routes its precision through `_md_require_scale()`.
- `_md_make()` now accepts either a number or a decimal coefficient and
  normalizes it through `decimal.from_number()` / `decimal.to_text()`. This
  fixes zero-numerator division and zero-product scale-overflow construction,
  which previously passed a bare number to `decimal.to_text()`.
- No public function names, signatures, return shapes, canonical-form rules,
  scale limits, rounding rules, or documented error semantics were removed or
  changed. Valid inputs continue to produce identical results.

## Tests

Existing suite preserved:

- `tests/math_decimal_test.rb` — original 52 tests unchanged.
- `tests/math_decimal_test.rbl` — 52-test canonical mirror.

New Slice 2 suites (42 tests):

- `tests/math_decimal_slice2_edge_test.rbl` — 14 tests covering canonical and
  boundary spellings, common whitespace shells, 100-zero leading budgets,
  decimal and number inputs, every accepted record shape plus documented
  precedence, explicit-scale rounding, scale-preserving addition/subtraction/
  multiplication, division at every supported precision, formatting
  padding/truncation/rounding/carry, rescale/round agreement, comparison and
  zero predicates, negate/abs, and 1000 maximum-scale additions.
- `tests/math_decimal_slice2_malformed_test.rbl` — 12 tests covering 43
  malformed text forms, Unicode digits and signs, unsupported top-level values,
  malformed coefficient/scale/value/text/fixed records, both operand positions
  for every binary operation, every zero-divisor representation, malformed
  unary and formatting inputs, all invalid place shapes and bounds, direct
  big-integer helper guards, valid helper results, and recovery after a failed
  call.
- `tests/math_decimal_slice2_spec_compliance_test.rbl` — 8 tests using frozen
  exact decimal vectors: drift-free binary addition, large exact values,
  half-away-from-zero rounding with `ROUND_HALF_UP` references, division
  precision vectors, 18/19-place limits, 39/40-digit boundaries, canonical
  text/fixed representation, and equivalence across every accepted input shape.
- `tests/math_decimal_slice2_stress_test.rbl` — 8 deterministic tests covering
  1000 cent additions plus 1000 cent subtractions, a 300-iteration Park–Miller
  mixed-sign identity sweep, 200 distributive-multiplication triples, 150
  self-divisions, parse/format round trips across all 19 scales, a dense
  comparison antisymmetry/transitivity grid, 300 zero/one identity cases, and
  50 large-value multiply/divide cycles.

## Verification

- `bash ops-core/verify.sh math_decimal target-repo` (run from the ops
  workspace root): exit 0,
  `[PASS] Package 'math_decimal' passed delta verification (6 test file(s))`.
- Canonical `.rbl` suites: 52/52, 14/14, 12/12, 8/8, and 8/8 passing.
- Backward-compatible `.rb` suite: 52/52 passing.
- `rb lint` passes for the canonical source, the `.rb` mirror, and every `.rbl`
  test suite.
- `rb format --check` passes for the canonical source and the four new Slice 2
  suites.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Fixed-point parsing, scale-preserving arithmetic, and half-away-from-zero
formatting semantics follow the Rust `rust_decimal` crate (MIT),
https://github.com/paupino/rust-decimal, and Go's `shopspring/decimal` package
(MIT), https://github.com/shopspring/decimal. Specification vectors were
cross-checked with Python's `decimal` module using `ROUND_HALF_UP`. This
package is an original pure Redblue implementation with no copied upstream
source, no C/Rust shims, and no FFI.
