# math_linear_regression — Slice 2 Hardening Ledger

Package: `packages/math_linear_regression` (pkg-math-187)
Concept: `math_math_linear_regression`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. The existing public API, the
canonical `.rbl` source, the mirrored `.rb` source, and every existing test
are preserved unchanged. All new files use the canonical `.rbl` extension. The
package remains pure Redblue with no C/Rust FFI, native shims, external
processes, placeholders, or TODOs.

## Source review

`src/math_linear_regression.rbl` already implements the Slice 2 contract, so
no behavioural source change was required for this remediation pass:

- Every coordinate and model coefficient is checked for finiteness before
  arithmetic; NaN and infinity are rejected through the package error path.
- Fitting uses an origin shift plus per-axis scaling before squaring, so large
  offsets and magnitudes do not overflow the variance sums. `r_squared`
  accumulates normalized residuals and deviations, keeping the score scale
  invariant.
- All documented input shapes are accepted: separate `x`/`y` lists, a list of
  `[x, y]` or `{x, y}` points, `{xs, ys}`, `{x, y}`, and `{points}` records.
- Malformed lists, mismatched lengths, fewer than two points, non-numeric or
  non-finite values, constant-x sequences, invalid models, and malformed
  prediction targets raise catchable errors.
- Model aliases `m`/`b`, list models `[slope, intercept]`, prediction over
  scalars, point records, and mixed point lists, and the model-only,
  model-plus-values, and direct `r_squared` forms are supported.

## Tests

Existing suites (preserved unchanged, all passing):

- `tests/math_linear_regression_test.rb` — 40 tests.
- `tests/math_linear_regression_test.rbl` — 40 tests.
- `tests/math_linear_regression_api_contract_test.rbl` — 20 tests.
- `tests/math_linear_regression_edge_cases_test.rbl` — 19 tests.
- `tests/math_linear_regression_hardening_test.rbl` — 16 tests.
- `tests/math_linear_regression_more_hardening_test.rbl` — 27 tests.
- `tests/math_linear_regression_spec_compliance_test.rbl` — 7 tests.
- `tests/math_linear_regression_stress_test.rbl` — 5 tests.

New Slice 2 suite:

- `tests/math_linear_regression_deep_edge_test.rbl` — 14 tests:
  - direct coverage of `_lr_has` and `_lr_number_list`, including falsey
    fields, empty lists, and non-list/non-numeric elements;
  - a flat fit with a huge x offset keeps slope `0`, intercept exact, and
    prediction bounded;
  - a huge y offset with small representable steps keeps a perfect score and
    finite coefficients;
  - tiny variance around one still recovers the exact slope;
  - duplicate x values with constant y fit a zero slope;
  - `{points: ...}` records mixing list and record points;
  - the slope/intercept prediction triple over point records and nested lists;
  - scalar prediction reading only the `x` field of a point record;
  - `r_squared` three-argument and model-only paths through the `m`/`b` alias,
    including recomputation and stored-score branches;
  - malformed stored `predicted`, `xs`, and `ys` model fields are rejected;
  - `slope` and `intercept` tolerate extra record fields and remain correct.

## Verification

No `[BLOCKED_BY_CORE]` findings apply. From the ops workspace:

```bash
ops-core/verify.sh math_linear_regression target-repo
```

exits `0` after running all `.rbl` and `.rb` test files.
