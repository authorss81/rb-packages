# cli_text_wrap — Slice 2 Hardening Ledger

Package: `packages/cli_text_wrap` (pkg-cli-190)
Concept: `cli_cli_text_wrap`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All existing public APIs
(`wrap_text`, `wrap_words`, `indent_text`, `truncate_text`) and the original 25
tests in `tests/cli_text_wrap_test.rb` are preserved. The package remains pure
Redblue with no FFI, native shims, external processes, or placeholder markers.

## Layout changes

- Added canonical `src/cli_text_wrap.rbl`. The original
  `src/cli_text_wrap.rb` remains in place and is byte-identical to the canonical
  module so both import paths behave the same.
- Added `modules/cli_text_wrap.rbl`, `modules/cli_text_wrap.rb` (already
  present), repository-root `modules/cli_text_wrap.rbl`, and repository-root
  `modules/cli_text_wrap.rb` links so `import cli_text_wrap` resolves from both
  the package root and the workspace root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/cli_text_wrap.rbl`, concept id `cli_cli_text_wrap`, and upstream
  attribution metadata.
- Added a canonical `.rbl` nominal/edge/failure test plus dedicated Slice 2
  hardening, specification, and stress test files. The original `.rb` test file
  is untouched.

## Slice 2 source changes

`src/cli_text_wrap.rbl` (mirrored exactly into `src/cli_text_wrap.rb`):

- Fixed a real trailing-carriage-return crash. The logical-line splitter tested
  `index + 1 < length(value)` and then sliced at `index + 1` in one `and`
  expression. Redblue evaluates both sides, so a final `\r` at the end of the
  input raised an out-of-range slice error. The guard and slice are now nested,
  making `wrap_text("a\r", ...)`, `wrap_words("a\r", ...)`, and
  `indent_text("a\r", ...)` deterministic.
- Added finite-number validation to the shared whole-number helper. `NaN` and
  positive or negative infinity are rejected before floor/minimum checks or
  indentation loops, so a future runtime that can surface non-finite values
  cannot hang an indentation call.
- Extended the C0 word-separator set from space/tab/CR/LF to also include
  vertical tab (`U+000B`) and form feed (`U+000C`), matching the Python
  `textwrap` whitespace convention. CR, LF, and CRLF continue to be hard line
  breaks.
- Replaced non-short-circuit `and` guards around escape-tail slicing with nested
  checks in `_ctw_osc_link_state` and the ANSI-state scanner. Unterminated or
  malformed OSC/CSI tails can no longer evaluate a slice after a failed bounds
  test.
- No public signatures, return shapes, or previously valid inputs were removed
  or altered. All original behavior for greedy wrapping, hard breaks,
  indentation, display-width truncation, East Asian widths, emoji grapheme
  clusters, and ANSI SGR/OSC state is retained.

## Slice 2 tests

Original `tests/cli_text_wrap_test.rb` (25 tests) is untouched and still
passes.

New canonical `tests/cli_text_wrap_test.rbl` (8 tests) provides nominal,
edge, and failure coverage in `.rbl` form for all four public functions,
including C0 whitespace, hard breaks, Unicode widths, ANSI atomicity, and
catchable malformed-input errors.

New `tests/cli_text_wrap_slice2_hardening_test.rbl` (11 tests) adds:

- Trailing CR, lone CR, CRLF, and repeated trailing CR handling across
  `wrap_text`, `wrap_words`, and `indent_text`.
- Very large finite widths that must not split fitting content or allocate
  proportional work, plus integral-float widths and zero-width truncation.
- Width-record precedence (`width` over `columns`), nested width records,
  suffix/ellipsis precedence, nested prefixes, and integral-float prefixes.
- Malformed width and prefix records: missing width, fractional columns,
  negative widths, non-text suffixes, non-text prefixes, booleans, and empty
  records.
- Invalid word entries of every non-text kind (numbers, booleans, `nothing`,
  lists, records, nested lists) and malformed argument types for every API.
- Empty, whitespace-only, newline-only, and CRLF-only inputs, including
  trailing-newline preservation.
- Unterminated and malformed escape tails (`ESC`, `ESC[`, `ESC]...`, DCS, C1
  CSI/OSC), truncated SGR closing, and full-width ANSI passthrough.
- Long-word splitting with wide characters, combining sequences, ZWJ emoji,
  skin-tone modifiers, and keycaps without splitting grapheme clusters.
- Empty and wider-than-width suffixes, wide suffix characters, and SGR reset
  edge cases (`1;0`, `0;31`, and empty parameters).
- C0 NUL/BEL/DEL zero-width handling without treating them as word breaks.
- `wrap_words` list segmentation for leading, trailing, doubled, and embedded
  newlines.

New `tests/cli_text_wrap_slice2_spec_test.rbl` (8 tests) pins:

- The display-width model for ASCII, CJK, combining marks, flags, skin tones,
  keycaps, and variation selectors, including exact wrap boundaries.
- ANSI CSI/OSC zero width, color preservation across wrap, 256-color,
  truecolor, colon-SGR, and OSC 8 hyperlink state closing.
- C0 whitespace collapsing with CR/LF/CRLF hard breaks and blank-line
  preservation.
- Greedy packing at exact width, width minus one, long-word splitting, and
  whitespace normalization.
- `wrap_words` list/text equivalence and default-width behavior.
- Truncation at exact width, one-column deficits, wide and combining clusters,
  empty and wide suffixes, zero width, and full-width passthrough.
- Indentation newline normalization, trailing newline handling, blank lines,
  empty/zero/float prefixes, and wide literal prefixes.
- Default width and record width compatibility with the original contract.

New `tests/cli_text_wrap_slice2_stress_test.rbl` (9 tests) adds:

- A 1,500-word paragraph wrapped at width 40, with every line verified by
  truncation and round-tripped through `wrap_words` and `wrap_text`.
- An 8,000-character single word split into 100 exact 80-column chunks and
  reconstructed without loss.
- 2,000 CJK characters wrapped at width 61 into 67 display-safe lines and
  reconstructed without loss.
- 1,000 ANSI-colored words with balanced SGR spans, wrap idempotence, and line
  width verification.
- An 11,000-character OSC payload kept atomic while the following visible text
  wraps, plus a long OSC 8 hyperlink payload.
- 1,000 blank lines preserved through wrapping and indentation.
- 1,500 token list wrapped and rejoined losslessly.
- Repeated wrap/truncate cycles proving idempotence.
- A deterministic 1,000-iteration mixed-control corpus (C0 whitespace, CR/LF,
  ESC, CSI, OSC/DCS/C1, CJK, emoji, regional indicators, combining marks, ZWJ,
  and skin tones) that must never raise.

## Slice 2 verification

- `rb test tests/cli_text_wrap_test.rb`: 25/25 passing, exit 0 (original suite
  unchanged).
- `rb test tests/cli_text_wrap_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_text_wrap_slice2_hardening_test.rbl`: 11/11 passing,
  exit 0.
- `rb test tests/cli_text_wrap_slice2_spec_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_text_wrap_slice2_stress_test.rbl`: 9/9 passing, exit 0.
- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (5 test file(s)).`
- `rb lint` on the canonical source, mirrored source, and all new `.rbl` tests:
  exit 0. The only warnings are the pre-existing unused `VERSION` constant in
  the source and its mirror.

No core blocker was encountered: the package compiles with Redblue v0.16.1 and
every test file runs to completion.

## Attribution

Behavior and API design are informed by battle-tested MIT, Apache-2.0, BSD and
PSF-licensed implementations: Python `textwrap` (PSF-2.0), Rust `textwrap`
(MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap` (MIT), and
the POSIX `wcwidth`/`fold` conventions. The implementation remains original pure
Redblue with no copied upstream source, C shims, FFI, native extensions,
placeholders, or external processes.
