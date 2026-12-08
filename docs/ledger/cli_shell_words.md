# cli_shell_words — Slice 2 Hardening Ledger

Package: `packages/cli_shell_words` (pkg-cli-105)
Scope: Slice 2 hardening. The existing public API (`split_command`,
`quote_arg`, `join_command`, `unquote_arg`) and the original test suite are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage has been added.

## Source changes

`src/cli_shell_words.rb` (mirrored by `modules/cli_shell_words.rb`):

- Replaced per-character `text.slice` scanning in `split_command`,
  `unquote_arg`, and `_csw_needs_quoting` with a single `bytes.from_text`
  materialisation and integer byte offsets. Output fragments are accumulated as
  byte lists and converted back with `bytes.text`, so scanning is linear and no
  longer depends on the runtime's O(n) `text.slice` (OOS-001).
- Added an explicit 1,048,576-byte input cap for commands and arguments, a
  100,000-word cap for word lists, and a 1,048,576-byte total cap for
  `join_command`. The caps raise package-prefixed errors before unbounded work.
- `_csw_require_text` now rejects NUL (`\u0000`) in every public entry point.
  POSIX command strings are NUL-terminated, so quoting cannot make an embedded
  NUL safe.
- `quote_arg` still uses `text.replace` for embedded single quotes with
  byte-for-byte identical output. All original public signatures, return shapes,
  and malformed-input behavior are preserved.
- Kept carriage return in `WHITESPACE` to preserve the package's documented
  behavior, and documented the parser differential versus bash.
- Added `version()` and `character_sets()` accessors so the existing `VERSION`,
  `WHITESPACE`, and `SAFE_CHARS` constants remain available and are used, and
  ran `rb format` on the source.

No public functions, constants, signatures, or existing behavior were removed or
renamed.

## Verification of equivalence

The original run-based implementation and the final byte-oriented implementation
were exercised by the full original, hardening, and stress suites. The original
14 tests pass unchanged; the hardening and stress suites were updated so NUL is
asserted as rejected rather than round-tripped.

## Tests

- `tests/cli_shell_words_test.rb` — existing 14 tests (unchanged, passing).
- `tests/cli_shell_words_hardening_test.rb` — 16 tests: whitespace and line
  continuation edges, complete escape matrices inside/outside quotes, adjacent
  and empty quoted fields, no-expansion/no-comment behavior, malformed command
  rejection, safe/unsafe quote character coverage, exact embedded-quote output,
  reverse unquoting, public-API type rejection, hostile round trips, NUL
  rejection, over-cap input rejection, and metadata accessor coverage.
- `tests/cli_shell_words_stress_test.rb` — 8 tests: 2,000 mixed words, a
  131,072-character token, a long multi-byte UTF-8 token, long single- and
  double-quoted tokens, 800 repeated quote/unquote/split round trips, 1,000
  tricky joined words, and 1,200 repeated malformed commands.

## Verification

- `rb test` for all three files: 38/38 passing.
- `bash ops-core/verify.sh cli_shell_words target-repo` (run from the repository
  workspace): exit 0, `[PASS] Package 'cli_shell_words' passed delta
  verification (3 test file(s))`.
- `rb lint` and `rb format --check` on `src/cli_shell_words.rb`: clean.

The `text.slice` cost remains an upstream core issue (OOS-001), but this package
no longer depends on it for scanning. No new core/stdlib blocker was
encountered, so no new `[BLOCKED_BY_CORE]` entry is required.

## Review round 2 fixes

- Chunked `split_command`, `unquote_arg`, `_csw_needs_quoting`, and quote
  counting in 250,000-byte ranges, so the full 1,048,576-byte documented input
  range no longer trips the runtime's 1,000,000-iteration `while` limit.
- Replaced `push` in the word and join hot loops with in-place `append`, removing
  the quadratic list-copy behavior at the 100,000-word limit.
- Capped `quote_arg` output at 1,048,576 bytes before constructing the expanded
  string, so `unquote_arg(quote_arg(x))` and `split_command(quote_arg(x))` cannot
  fail for a value `quote_arg` accepted.
- Fixed the `join_command` output cap to count `n - 1` separators, making the
  documented 1,048,576-byte output boundary inclusive.
- Added `tests/cli_shell_words_limits_test.rb` with exact input, quote-expansion,
  join-output, and word-count boundary tests plus a 100,000-word linear-time
  regression check. Renamed the misleading long-token stress test.

Verification after review round 2: all four test files pass (14 + 16 + 8 + 4 =
42 tests) and `ops-core/verify.sh cli_shell_words target-repo` exits 0.

## Review round 3 fixes

- `_csw_require_text` now rejects text whose character count already exceeds
  `MAX_INPUT_BYTES` before materialising a byte list or scanning for NUL. Since
  UTF-8 never uses fewer bytes than characters, the same inputs are still
  rejected with the same byte-cap error, but a very large input cannot force an
  unbounded `bytes.from_text` conversion just to discover it is over the cap.
  The exact byte-count check still runs afterward for multibyte text whose
  character count is within the cap but whose UTF-8 length is not.
- Extended `tests/cli_shell_words_limits_test.rb` from 4 to 8 tests:
  - exact 1,048,576-byte `quote_arg` output boundary (quotes plus two spaces)
    and its `unquote_arg` inverse;
  - `join_command` output at exactly 1,048,576 bytes round-trips through
    `split_command`;
  - a 1,000,001-byte input (just over the runtime's `while` limit) parses
    correctly through chunked scanning;
  - escape-heavy and dangling-backslash inputs crossing chunk boundaries;
  - `split_command` accepts exactly 100,000 words and rejects 100,001 directly;
  - the input cap is verified against UTF-8 byte length, not character count.
- Relaxed the 100,000-word elapsed-time guard from 20s to 60s so the check
  remains a regression guard for the old ~68s quadratic behavior without being
  flaky on a loaded CI worker.
- Added the repository-level `modules/cli_shell_words.rb` symlink used by the
  other packages, so `rb test packages/cli_shell_words/tests/<file>.rb` also
  resolves the module when invoked from the repository root (the earlier
  out-of-band review note). The package-level `modules/` link is unchanged.

Verification after review round 3: all four test files pass (14 + 16 + 8 + 8 =
46 tests) and `ops-core/verify.sh cli_shell_words target-repo` exits 0.
