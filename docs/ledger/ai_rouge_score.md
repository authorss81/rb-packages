# ai_rouge_score — Slice 2 Hardening Ledger

Package: `packages/ai_rouge_score` (pkg-ai-232)
Concept: `ai_ai_rouge_score`

Scope: read the existing pure-Redblue ROUGE implementation and tests, preserve
every working public API and test, then extend edge-case handling, malformed
input rejection, specification coverage, and bounded stress. No C/Rust FFI,
shim, placeholder, or TODO was added.

## Repository state found

The package already shipped a working Slice 1 implementation and an initial
hardening suite:

- `src/ai_rouge_score.rb` with `tokenize`, `lcs_length`, `rouge_n`, `rouge_l`,
  `score`, `rouge`, `rouge_n_score`, and `rouge_l_score`
- `tests/ai_rouge_score_test.rb` (32 tests)
- `tests/ai_rouge_score_hardening_test.rb` (20 tests)
- `modules/ai_rouge_score.rb` import symlink
- matching `package.json` and `rb.toml` metadata with ROUGE attribution

All 52 pre-existing tests passed before this slice. They remain unchanged and
still pass.

## Source hardening

- The n-gram work guard now charges nothing when either side cannot produce an
  n-gram for the requested order. Such a pair has no possible overlap, so the
  scorer returns a zero record with the correct per-side window counts without
  constructing keys or consuming comparison budget. A short or empty side with
  a high-but-legal `n` therefore returns `0` instead of failing for work it
  never performs. When both sides can produce windows, the conservative
  `tokens * order` charge is retained, so the documented two-sided work-limit
  rejections are unchanged.
- The candidate-side n-gram key estimate is only computed and charged for
  references that can also produce that order, avoiding unnecessary key walks
  and key-budget failures for one-sided high orders.
- `_ars_is_finite` now rejects NaN and infinity for `n` and `beta` before any
  modulo, comparison, multiplication, or division, so non-finite numeric
  extremes fail through the controlled error path instead of leaking a NaN
  score.
- `multi_reference` and all of its aliases are now validated even when the
  reference argument is a single text string. Previously a malformed multi
  flag was silently ignored on that path because the text fast path returned
  before option parsing.
- `src/ai_rouge_score.rbl` is added as the canonical source, byte-identical to
  `src/ai_rouge_score.rb`, which remains as the legacy main entry point.
  `modules/ai_rouge_score.rbl` is added alongside the existing `.rb` symlink.

No successful call changes its result for in-limit inputs. The behavior changes
are limited to malformed multi-reference flags and to high orders that cannot
produce n-grams on either side.

## Tests added

`tests/ai_rouge_score_slice2_edge_test.rbl` (10 tests):

- orders above either token count returning zero, including asymmetric token
  lengths and the full `score` path
- maximum order `250000` accepted and `250001` rejected with a controlled error
- integral floating-point orders matching integer orders and fractional or zero
  orders rejected
- beta zero using precision, beta `1000000` accepted, and over-limit or text
  betas rejected
- malformed multi-reference flags rejected for text references, including
  aliases, while valid yes/no values still work
- unknown option keys ignored, empty option records using defaults, and empty
  candidates with non-empty references staying finite
- exactly `64` references accepted and `65` rejected
- non-finite `n` and `beta` values (NaN and infinity) rejected through the
  package error path while later calls still succeed
- impossible high-order windows with an empty or shorter side returning zero
  without key construction or work-budget rejection, including the full
  `score` path

`tests/ai_rouge_score_slice2_malformed_test.rbl` (7 tests):

- candidate value matrix (missing, booleans, numbers, records, empty list)
- non-text token entries in candidates and references
- malformed reference shapes, mixed text/token-list references, and deeply
  nested token lists
- non-record options across `rouge_n`, `rouge_l`, `score`, and `lcs_length`,
  with the numeric `rouge_l` beta overload preserved
- 80 alias/value combinations across lowercase, detail, multi-reference,
  order, and beta aliases, with every alias required to reject the same
  malformed value
- wrong nested value types inside option records
- 50 alternating failure/success calls proving the module stays usable

`tests/ai_rouge_score_slice2_stress_test.rbl` (6 tests):

- clipped unigram and bigram counts on 1,000-token candidates against
  500-token references
- exact high-order matching at the candidate length and zero above it
- exact n-gram work-budget boundary at 500 x 500 tokens with order 250, and
  fast rejection of the next token
- accepted 400 x 400 LCS work and fast rejection of 501 x 501 LCS work
- exact aggregation across the maximum 64 references through both `rouge_l`
  and `score`
- token-count and token-length boundaries at `1024`/`1025` tokens and
  `4096`/`4097` characters, plus Unicode whitespace tokenization

## Additional contract hardening pass

- Added `_ars_guard_reference_batch` to preflight multi-reference members before
  per-reference tokenization. It validates text/list shapes, per-reference token
  and character limits, and aggregate reference character/token budgets using
  the same package-controlled error messages as `_ars_tokens`. Malformed nested
  members therefore fail before any scoring work, and the guard never rejects an
  input that the existing per-reference limits would have accepted.
- Added `tests/ai_rouge_score_slice2_contract_test.rbl` (14 tests) covering:
  - all public aliases (`rouge`, `rouge_n_score`, `rouge_l_score`) including
    options, detail records, and shared error paths
  - boolean, numeric-string, list, record, NaN, infinity, out-of-range, and
    wrong-type values for every option alias
  - the numeric `rouge_l` beta overload at `-0.0`, `0.0`, `1e-300`, `2`, and
    `1000000`, plus non-finite and non-numeric rejection
  - canonical option precedence, `nothing` alias skipping, and unknown keys
  - Unicode line/paragraph separators, control characters, NUL, and ngram key
    isolation for colon and control-character delimiters
  - forced multi-reference empty members at 2, 64, and 65 references through
    both `rouge_l` and `rouge_n`
  - deterministic automatic reference detection for token lists and spaced or
    tabbed text references, plus forced single-token-list behavior
  - preflight rejection of 1,025-token nested members and 65 references
  - detail `p`/`r`/`f` aliases for per-call, max, mean, and nested score records
  - exact `score` max/mean/top-level aggregates with an empty reference member
  - 20 rounds of mixed failures across all entry points followed by successful
    recovery, and malformed candidates/references for every exported function

## Verification

- `rb test` passes for all seven test files (96 tests).
- `ops-core/verify.sh ai_rouge_score target-repo` (run from the ops root):
  exit 0, 7 test files, 96 tests passing — every pre-existing test preserved
  plus the Slice 2 edge, malformed, stress, extra, and contract additions.
- `src/ai_rouge_score.rb` and `src/ai_rouge_score.rbl` remain byte-identical.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.
