# ai_bm25_rank — Slice 3 Hardening Ledger

Package: `packages/ai_bm25_rank` (pkg-ai.inference.bm25-140)
Concept: `ai.inference.bm25_rank`
Scope: edge cases, malformed inputs, spec compliance, and bounded stress
coverage. The existing public API, manifests, README contract, and all 92
original tests in `tests/ai_bm25_rank_test.rb` are preserved unchanged. New
test files use the canonical `.rbl` extension; the existing `.rb` source and
test remain supported and untouched.

## Changes

Source (`src/ai_bm25_rank.rb`, already mirrored through
`packages/ai_bm25_rank/modules/ai_bm25_rank.rb` and the repository-root
`modules/ai_bm25_rank.rb` symlinks):

- Extended the token split pattern from `[^\pL\pN]+` to `[^\pL\pN\pM]+` so
  Unicode combining marks stay attached to their base letters. Previously a
  decomposed `café` token became `cafe` (the accent mark was treated as a
  separator) and Indic words such as `हिन्दी` were split at vowel signs.
- Added `MARK_ONLY_PATTERN` (`\A\pM+\z`) and skip tokens that consist only of
  combining marks. This keeps orphan variation/combining marks from becoming
  lexical terms while preserving marks that are attached to letters or numbers.
- No public function names, signatures, record shapes, scoring formulas,
  documented limits, or finite-input results were changed. All 92 original
  assertions still pass.

## Tests

Existing `tests/ai_bm25_rank_test.rb` (92 tests) is untouched and passes.

New canonical `tests/ai_bm25_rank_test.rbl` (13 tests):

- Nominal tokenization, options, term frequencies, IDF, document scoring,
  ranking, aliases, empty/filtered inputs, explicit `nothing` fallbacks,
  non-mutation, determinism, and catchable malformed-input errors.

New `tests/ai_bm25_rank_hardening_test.rbl` (21 tests):

- Composed versus decomposed Unicode, Indic combining marks, mark-only tokens,
  emoji separators, and mark-aware stopword matching.
- Foreign scalar and member types for tokenizers, query/document/corpus values,
  option containers, boolean options, numeric options, and stopword containers.
- Full option-alias agreement (`lower`, `min_len`, `keep_numeric`, `stop_words`,
  `stop`, `b_param`, `idf`, `top_k`, `topk`).
- `k1`/`b` boundaries and out-of-range rejection, alias precedence for limits,
  IDF count ranges and the `2^53` cap, multi-token IDF terms, non-mutation on
  failure, recovery after failures, the 1024-query-token boundary, and the
  4096-code-point token cap with combining marks.
- Cross-check that every `rank_corpus` score equals the matching `score_doc`
  result across four corpora, six queries, and seven option sets.

New `tests/ai_bm25_rank_stress_test.rbl` (3 tests):

- A call at exactly 1,000,000 documented work cells, repeated for determinism.
- A 5000-token term stream with 100 distinct terms and exact counts/order.
- One thousand mixed-score documents with stable ties, monotonic scores, and a
  truncated top-three ranking.

## Verification

- `rb test` per file: original 92/92, canonical 13/13, hardening 21/21,
  stress 3/3 — all passing.
- `bash ops-core/verify.sh ai_bm25_rank target-repo` (run from the ops root):
  exit 0.
- `rb lint` passes for the source and all test files.

## Known limitation

The package does not normalize Unicode (NFC/NFD). Composed and decomposed
spellings of the same word remain distinct terms, although combining marks are
now preserved instead of discarded. No `[BLOCKED_BY_CORE]` condition was hit;
`\pM` regex support and all required runtime primitives are available in
Redblue v0.16.1.
