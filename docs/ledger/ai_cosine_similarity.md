# ai_cosine_similarity — Slice 2 Hardening Ledger

Package: `packages/ai_cosine_similarity` (pkg-ai-128)
Concept: `ai_ai_cosine_similarity`

Scope: implement and harden the pure-Redblue vector cosine similarity package
with edge-case handling, malformed-input rejection, spec-compliance coverage,
and bounded stress tests. No C/Rust FFI, host process, placeholder, or TODO was
introduced.

## Repository state found

The capability registry in `authorss81/rb-pkg` already registered
`ai_cosine_similarity@0.1.0` (`index/ai/_c/ai_cosine_similarity.json`,
`capabilities/ai_ai_cosine_similarity.json`, taxonomy entry with required
functions `dot_product`, `vector_norm`, `normalize_vector`,
`cosine_similarity`). The `target-repo` snapshot did not contain the package
directory or any of its source/tests, so the package was implemented from the
registered concept spec and kept wire-compatible with the sibling
`ai_cosine_sim` primitives (the same four metric functions plus aliases).

## Public API

`src/ai_cosine_similarity.rbl` exports:

- `dot_product(first, second)`
- `vector_norm(vector)`
- `normalize_vector(vector)`
- `cosine_similarity(first, second)`
- `rank_by_score(query, candidates, options)` — stable descending-score ranking
  of vectors, vector records, raw scores, or pre-scored records
- aliases `dot`, `norm`, `normalize`, `cosine`, `cosine_sim`, `cosine_distance`,
  and `rank`

Vectors are non-empty lists of finite numbers. Caller metadata is preserved on
the ranking path, ties keep input order, and every function is pure.

## Source hardening

- Added `_acs_is_finite_number`; NaN (`value is not value`) and infinities
  (`value - value is not 0`) are rejected before arithmetic even if a future
  runtime starts producing them.
- Added `ACS_MAX_VECTOR_LENGTH = 131072` and reject over-limit vectors with a
  catchable package error before the expensive work starts, keeping a single
  call inside the VM step budget.
- Norm and cosine similarity scale by the largest component magnitude before
  squaring, so huge and tiny finite vectors do not overflow/underflow
  prematurely. Normalization divides scaled components directly and is stable
  even when the true norm exceeds the finite range.
- Norms whose true value leaves the finite number range are guard-checked and
  rejected with a catchable package error. Dot products and cosine results whose
  true value leaves the finite number range are rejected through the runtime's
  catchable overflow path instead of leaking a non-finite value.
- Sums use compensated (Kahan) accumulation for high-dimensional accuracy.
- Replaced copy-on-`push` result construction with in-place `append` so large
  accepted vectors and candidate corpora stay linear.
- Normalizes a component that is exactly zero (including negative zero) to the
  literal `0` so a negative sign cannot leak into sign-sensitive consumers.
- Ranking validates limits (`limit`, `top_k`, `topk`, `k`), rejects negative or
  fractional limits, skips `nothing` aliases, ignores unknown option fields, and
  rejects malformed candidate records and non-numeric scores.
- Replaced the ambiguous `_acs_is_vector`-only error path with
  `_acs_check_vector`, which distinguishes over-limit from malformed input.
- Every internal failure path now returns `_acs_fail(...)` directly instead of
  falling through, so a caught assertion cannot continue with a malformed
  vector, a mismatched pair, a zero scale, or a non-finite result.

## Tests

- `tests/ai_cosine_similarity_test.rbl` — 38 nominal, contract, alias, ranking,
  immutability, and failure-isolation tests.
- `tests/ai_cosine_similarity_hardening_test.rbl` — 12 edge-case tests:
  negative zero, maximum-finite normalization, exact 131,072-component cap
  acceptance followed by cap-plus-one rejection for all four required functions,
  malformed elements at first/middle/last positions, nested/record/nothing
  elements, invalid limit aliases, invalid score records and candidate aliases,
  empty-corpus limit validation, raw-score ties, and argument immutability after
  failures.
- `tests/ai_cosine_similarity_stress_test.rbl` — 5 bounded stress tests:
  8,192-component primitives with expected norm/dot values, 2,000-candidate
  stable ranking with top-k, 300 deterministic repeated calls, mixed-magnitude
  stability, and 200 alternating success/failure calls.
- `tests/ai_cosine_similarity_extra_hardening_test.rbl` — 7 additive tests:
  cosine distance, alias ranking and limits, candidate alias precedence,
  query validation before empty-corpus return, malformed second vectors,
  unknown option fields, and invalid candidate/options types.
- `tests/ai_cosine_similarity_edge_cases_test.rbl` — 13 additional boundary and
  error-propagation tests: distance range/symmetry, single-component and
  single-zero vectors, zero/equal-length/beyond-length limits, all-`nothing`
  options, invalid earlier alias precedence, nested metadata preservation for
  vector and pre-scored candidates, alias error propagation, non-vector
  argument shapes for every primitive, integer-valued components, stable ties
  under truncation and repetition, scaled/subnormal direction retention, and
  argument immutability after failed ranking.
- `tests/ai_cosine_similarity_spec_compliance_test.rbl` — 12 spec-compliance
  and extreme-value tests: subnormal direction/unit length, mixed-scale dot
  products, finite-maximum acceptance with overflow rejection, exact extreme
  cosine values, normalization of extreme candidates with metadata retention,
  non-vector query rejection, first-non-`nothing` limit precedence with a zero
  limit, candidate alias fallback versus invalid-value rejection, pre-scored
  record metadata, alias-surface immutability, empty/single-element corpus
  limits, and a bounded 400-candidate extreme ranking determinism check.

## Verification

- `rb test` for all six test files: 87/87 passing (38 main + 12 hardening +
  7 extra hardening + 13 edge cases + 5 stress + 12 spec compliance), exit 0.
- `rb lint` passes for the source and all test files.
- `ops-core/verify.sh ai_cosine_similarity target-repo` from the ops root:
  exit 0 (6 test files).

## Known limitations

- The runtime cannot construct NaN or infinity from source (division by zero
  raises), so the finiteness guard is defensive and not directly exercised by a
  test. Finite overflow paths are exercised and rejected.
- `try` / `catch` exposes only the generic text `error` (OOS-004 in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`), so tests isolate failure causes by
  rejecting one condition at a time and then asserting the same call succeeds
  after the offending value is removed.

No `[BLOCKED_BY_CORE]` condition blocked this package.
