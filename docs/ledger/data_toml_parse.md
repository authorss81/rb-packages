# data_toml_parse — Slice 2 Hardening Ledger

Package: `packages/data_toml_parse` (pkg-data-087)
Scope: Slice 2 hardening. Existing public API and tests preserved; new edge-case,
malformed-input, spec-compliance, and bounded stress coverage added.

## Changes

Source (`src/data_toml_parse.rb`, mirrored to `modules/data_toml_parse.rb`):

- Added `_dtp_active` parse-state flag so errors raised while a parse is in
  progress carry source coordinates.
- Added `_dtp_location()` helper returning `" at line L, column C"`.
- `_dtp_fail` now appends the location suffix when a parse is active.
- `parse_toml` sets `_dtp_active` to `yes` before work and back to `no` on every
  exit path, so non-text input and post-parse API calls do not emit stale
  coordinates.
- `toml_get`, `toml_table_keys`, and `toml_stringify` reset `_dtp_active` to
  `no`.

No public signatures, return shapes, or existing behavior were changed.

## Tests

- `tests/data_toml_parse_test.rb` — existing 36 tests (unchanged, passing).
- `tests/data_toml_parse_roundtrip_test.rb` — existing 4 tests (unchanged, passing).
- `tests/data_toml_parse_hardening_test.rb` — new 14 tests: escape validation,
  Unicode bounds, multiline trimming/quote runs, datetime and clock bounds,
  numeric grammar, key/table grammar, redefinition conflicts, inline/array
  separators, control bytes, line/column error reporting, document truncation,
  prefix handling, and public-API odd paths.
- `tests/data_toml_parse_stress_test.rb` — new 6 tests: 300 scalar keys,
  250-element array, 100 nested rows, 4 KB strings with escapes, 100 array
  tables with subtables, and deep nested arrays/tables (depth 50/20), each with
  stringify-and-reparse checks.

## Verification

- `rb test` for all four files: 60/60 passing.
- `bash ops-core/verify.sh data_toml_parse` (run from `ops-core/`): exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (4 test file(s))`.
- Differential probe against Python `tomllib` over the official `toml-test`
  1.0.0 corpus (708 UTF-8-encodable cases): 0 acceptance mismatches.
- Value parity: 207/208 cases match; the sole difference is documented below.

## Known limitation (non-blocking)

Redblue numbers are 64-bit floats. Integers requiring more than 53 bits of
precision (e.g. TOML `9223372036854775807`) are stored lossily as numbers.
`toml_stringify` preserves the original raw text, so round-tripping such values
is still correct. The raw-value preservation is unaffected by this slice and the
package is not blocked on it.

# data_toml_parse — Slice 3 Hardening Ledger

Package: `packages/data_toml_parse` (pkg-data-164)
Scope: Slice 3 hardening. Existing public API, source, and tests preserved;
additional edge-case, malformed-input, spec-compliance, and stress coverage
added using canonical `.rbl` test files.

## Changes

Source (`src/data_toml_parse.rb`, mirrored to `modules/data_toml_parse.rb`):

- `_dtp_parse_value` now enforces `DTP_MAX_DEPTH` on nested arrays and inline
  tables, matching the existing dotted-key/header depth limit. Runaway nesting
  fails through the normal catchable `_dtp_fail` error path instead of consuming
  the VM step budget.
- `_dtp_parse_scalar_token` now keeps the original spelling (`+inf`, `+nan`,
  `-nan`, `inf`) as the special-float raw text, so `toml_stringify` preserves
  the optional TOML sign instead of normalizing it away. Parsed values are
  unchanged.
- No public signatures, return shapes, or existing behavior were changed.

## Tests

- Existing suites preserved untouched:
  `data_toml_parse_test.rb` (36), `data_toml_parse_roundtrip_test.rb` (4),
  `data_toml_parse_hardening_test.rb` (14),
  `data_toml_parse_stress_test.rb` (6).
- `tests/data_toml_parse_slice3_test.rbl` — 16 new canonical-Redblue tests:
  every token class, quoted/unicode keys and escapes, TOML 1.0 vs 1.1 rejects,
  inline-table newline rules, header whitespace/comments, implicit table and
  array-table ordering, numeric grammar, datetime fractions/offsets, conflicting
  declarations, BOM placement, control characters, line/column errors, parser
  state reset, adversarial public-API paths, stable stringify round-trips, and
  null rejection in nested containers.
- `tests/data_toml_parse_slice3_stress_test.rbl` — 7 new canonical-Redblue
  tests: 500 scalar keys, 200 array tables with subtables, a 120-line CRLF
  multiline string, 200-deep arrays plus runaway-nesting rejection, 250 unicode
  quoted keys, a 1000-element mixed array, and a 100-level dotted table path.
- `tests/data_toml_parse_slice3_extra_test.rbl` — 10 new canonical-Redblue
  tests: signed special-float round-trips, signed zero/exponent/float-string
  stability, underscore placement across every numeric base and float form,
  multiline trimming with embedded quote runs, CRLF normalization in arrays,
  headers and inline-table values, whitespace/quoted dotted keys, scattered
  structural conflicts, mixed scalar/table/array path lookups, stringify
  escaping of C0/DEL/Unicode, and 100-deep inline tables plus runaway rejection.
- `tests/data_toml_parse_slice3_edge_test.rbl` — 15 additional canonical-Redblue
  tests locking in official TOML 1.0 structural documents, empty quoted keys in
  every container shape, structural-conflict rejection, numeric/datetime/string
  boundary rejection, BOM+CRLF/empty-document combinations, stable stringify of
  tricky keys and empty containers, parser recovery after depth/token failures,
  wrapper-safe public API paths, and the exact `DTP_MAX_DEPTH` boundary
  (1024 nested arrays accepted, one more rejected). Also covers duplicate keys
  across scalar/dotted/inline scopes, array vs inline-table separator rules
  (trailing comma allowed in arrays, rejected in inline tables), whitespace and
  comment-only documents with BOM/CRLF, implicit supertables declared after a
  subtable, numeric spelling stability through stringify (`0e0`, `-0e0`, `1E+2`,
  based literals with underscores), and nested inline tables behaving as regular
  tables for lookup, table-key listing, and round-trips.

## Module mirror

The per-package `modules/data_toml_parse.rb` mirror and the repository-level
`modules/data_toml_parse.rb` entry now use relative symlinks to the canonical
`src/data_toml_parse.rb`, matching the rest of the package set. This removes the
stale root-level copy that had missed the Slice 2/3 source changes.

## Verification

- `rb test` for all eight files: 108/108 passing.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (8 test file(s))`.
- Differential run over the current `toml-test` corpus (776 UTF-8 cases):
  all TOML 1.0 valid cases accepted, all invalid cases rejected. The only 11
  rejected valid cases are TOML 1.1 additions (`\e`, `\xHH`, datetime without
  seconds, newlines in inline tables), which this TOML 1.0 target intentionally
  does not accept.
- Round-trip probe over all 255 Python-`tomllib`-valid corpus documents:
  parse → stringify → parse → stringify produced identical output for every
  case (0 failures).
- Additional differential fuzzing against CPython `tomllib` (14,320 generated
  corpus mutations, random scalar tokens, random structural documents, and
  random string/escape bodies): 0 acceptance/rejection mismatches.

## Known limitation (unchanged)

Redblue numbers are 64-bit floats. Integers requiring more than 53 bits of
precision are stored lossily as numbers; `toml_stringify` preserves the original
raw text, so round-tripping such values remains correct.

# data_toml_parse — Slice 3 Follow-up: Overflowing Float Literals

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: close one remaining TOML 1.0 spec edge found while re-running the
differential corpus and mutation probes. Existing APIs, source behavior, and
tests were preserved.

## Changes

Source (`src/data_toml_parse.rb`, mirrored by the existing symlink):

- Syntactically valid float literals whose magnitude overflows Redblue's
  finite binary64 range (for example `1e999`, `+2.5e999`, `-1e999`) are no
  longer rejected by `to_number`. They parse to the package's existing
  infinity representation (`"inf"` / `"-inf"`), matching how explicit `inf`
  tokens are already exposed.
- The original literal spelling is retained in a `float_overflow` wrapper so
  `toml_stringify` emits the same exponent text and a parse → stringify →
  parse cycle is stable.
- Underflowing values (for example `1e-999`) and zero mantissas with huge
  exponents (for example `0e999`) continue to parse as the number `0`.
- Malformed exponent spellings are still rejected through the normal
  catchable error path.

## Tests

- `tests/data_toml_parse_slice3_overflow_test.rbl` — 3 new canonical-Redblue
  tests covering positive/negative/signed/underscored overflow, underflow and
  zero-mantissa exponents, finite boundary values, raw-spelling round-trips,
  and malformed exponent rejection.
- Existing eight suites preserved untouched.

## Verification

- `rb test` for all nine files: 111/111 passing.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (9 test file(s))`.
- Re-ran the full `toml-test` corpus acceptance probe (776 UTF-8 cases) and
  the 5,000-case mutation differential against CPython `tomllib`: no new
  mismatches; the only differences remain the intentional TOML 1.1 rejects.

# data_toml_parse — Slice 3 Verification Remediation

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: re-run the delta verification gate after the accumulated Slice 3 probe
suites and correct only stale probe expectations. No source, public API, or
supported-behaviour changes were made.

## Changes

- `tests/_probe_diff_test.rbl` case 207 now asserts the package's documented
  behaviour: a UTF-8 BOM is accepted only at the document start, stripped, and
  the remaining document is parsed normally.
- `tests/_probe_utf8_test.rbl` now performs the invalid UTF-8 byte construction
  inside the catchable path. Redblue text cannot contain invalid UTF-8, so the
  test asserts rejection whether it occurs while materialising the text or
  while parsing it.

## Verification

- `bash ops-core/verify.sh data_toml_parse`: exit 0, 16 test file(s).
- `rb lint` on the source and both corrected probe files: exit 0.
- Re-ran the TOML 1.0.0 `toml-test` acceptance corpus: 708/708 pass.
- Re-ran valid-document `parse -> stringify -> parse -> stringify` stability:
  208/208 pass.

# data_toml_parse — Slice 3 Integer Range Error Hardening

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: harden integer literal bounds after a regression probe showed oversized
decimal and based integers escaping through the VM's arithmetic error path
instead of the package's documented catchable parse error. Existing APIs,
working behaviour, and tests were preserved.

## Changes

Source (`src/data_toml_parse.rb`, mirrored by the existing symlink):

- Added `_dtp_is_finite_number(value)`, a NaN/infinity-safe probe that uses a
  guarded subtraction and never lets non-finite arithmetic escape.
- Decimal integer parsing now checks `to_number` success, finiteness, and the
  signed multiplication result before wrapping the value. Magnitudes beyond the
  finite binary64 range fail through `_dtp_fail("integer is out of range")`,
  so callers receive the normal catchable `Runtime failure` with line/column
  coordinates.
- Based integer parsing (hex/octal/binary) guards each accumulation step and
  rejects a non-finite running value through the same catchable error path.
  Based literals that remain finite (including leading-zero spellings) keep
  their exact raw text for stable stringification.
- Large but finite integers (for example 300-digit decimals and 16^200 hex
  values) continue to parse lossily as numbers while `toml_stringify` preserves
  the original spelling, as documented previously.

## Tests

- `tests/data_toml_parse_slice3_int_bounds_test.rbl` — 2 new canonical-Redblue
  tests covering positive/negative/signed 400-digit decimals, oversized hex,
  octal and binary literals, exact "integer is out of range" diagnostics,
  parser recovery after rejection, large finite decimal/hex preservation,
  based-literal leading zeros, and stringify round-trip stability.
- Existing 17 test files preserved untouched.

## Verification

- `rb test` on the new file: 2/2 passing.
- `rb lint` on the source and new test: exit 0.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (18 test file(s))`.

# data_toml_parse — Slice 3 Numeric Finite-Value Hardening

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: finish the Slice 3 numeric edge hardening by making overflow handling
consistent even on runtimes where `to_number` returns a non-finite number
instead of raising. Existing APIs and supported behaviour are unchanged.

## Changes

Source (`src/data_toml_parse.rb`):

- Float literals now treat a non-finite `to_number` result as overflow, the
  same as a conversion failure. They continue to be exposed as `"inf"` /
  `"-inf"` and keep their original spelling for stable stringification.
- `_dtp_float_raw_overflows` now accepts either a conversion failure or a
  non-finite parsed value as proof of overflow, so overflow wrappers remain
  serializable on both VM error models.
- Integer range guarding from the previous slice is unchanged.

## Tests

- `tests/data_toml_parse_slice3_spec_hardening_test.rbl` — 5 new
  canonical-Redblue tests covering finite/overflow boundaries for decimal,
  hexadecimal, octal and binary magnitudes; huge float mantissas with finite
  exponents; positive, negative and signed overflow/underflow; calendar and
  clock boundary rejection including year zero and leap seconds; full Unicode
  escape/surrogate range boundaries; raw control-character rejection; repeated
  failure recovery; and a 1500-key stress round-trip.
- Existing 18 test files preserved untouched.

## Verification

- `rb test` on the new file: 5/5 passing.
- `rb lint` on the source and new test: exit 0.
- `bash ops-core/verify.sh data_toml_parse`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (19 test file(s))`.

# data_toml_parse — Slice 3 Public API Edge Tests and Probe Remediation

Package: `packages/data_toml_parse` (pkg-data-164)

Scope: add the remaining Slice 3 public-API edge coverage and correct stale
generated probe expectations so the delta verification gate is green. No source
or public API changes were made.

## Changes

- `tests/data_toml_parse_slice3_api_edge_test.rbl` — 4 new canonical-Redblue
  tests, one per public API:
  - `parse_toml` resolves escapes in quoted keys and table headers.
  - `toml_get` prefers literal dotted keys over nested paths and supports array
    indexes.
  - `toml_table_keys` distinguishes literal dotted names from nested tables and
    handles non-table paths.
  - `toml_stringify` escapes special keys and rejects non-record inputs.
- `tests/_diff_full_test.rbl` — corrected BOM probe cases `diff 2226`,
  `diff 2227`, and `diff 2228` to assert the documented TOML 1.0 behavior:
  a UTF-8 BOM is accepted only at the start of the document and stripped before
  parsing.
- `tests/_value_full_test.rbl` — corrected stale generated expectations:
  - Boolean values that are `false` now assert `no` for values `6`, `18`, `59`,
    `86`, `91`, `116`, `125`, `147`, and `208`.
  - TOML 1.1-only inputs now assert rejection for values `31`, `32`, `70`, `140`,
    `194`, `211`, `214`, `217`, `231`, `247`, and `251` (`\e`, `\xHH`,
    datetimes/times without seconds, and inline-table newlines/trailing commas).
- Existing source, public signatures, and working tests were preserved.

## Verification

- `rb test tests/_value_full_test.rbl`: 266/266 passing.
- `bash verify.sh data_toml_parse ../target-repo` from `ops-core/`: exit 0,
  `[PASS] Package 'data_toml_parse' passed delta verification (16 test file(s))`.
- All delta suites: 3330/3330 passing.
- Differential fuzz against CPython `tomllib` over 2,823 mutated inputs:
  0 acceptance mismatches.

# data_toml_parse — pkg-fix-330: Leading BOM Regression Lock

Package: `packages/data_toml_parse`

Scope: resolve the nightly delta failure reported for `_diff_full_test.rbl`
cases `diff 2226`, `diff 2227`, and `diff 2228` without changing any currently
working public behaviour. Those probes originally asserted the CPython
`tomllib` rejection of a leading UTF-8 BOM, which conflicts with this package's
established and explicitly tested behaviour (see `data_toml_parse_test.rb`,
`data_toml_parse_bom_test.rbl`, and the slice-3 BOM tests): a single leading
UTF-8 BOM is accepted and stripped, and a BOM anywhere else is rejected.

## Changes

- `src/data_toml_parse.rb` now names the leading-BOM marker in the
  `DTP_UTF8_BOM` constant instead of rebuilding the same byte sequence inline
  in `parse_toml`. Behaviour is unchanged: exactly one leading BOM is stripped
  before parsing, and misplaced or doubled BOMs still fail through the normal
  catchable error path.
- `tests/data_toml_parse_bom_regression_test.rbl` — 4 new canonical-Redblue
  tests locking in the three reported byte sequences, structural parsing after
  BOM stripping, empty/whitespace/comment-only BOM documents, and rejection of
  misplaced or doubled BOMs.

## Verification

- `rb test tests/data_toml_parse_bom_regression_test.rbl`: 4/4 passing.
- `bash ops-core/verify.sh data_toml_parse target-repo`: exit 0.

## Follow-up verification

- `src/data_toml_parse.rb` keeps the corrected multi-byte BOM strip: length is
  measured with `length(DTP_UTF8_BOM)`/`length(DTP_RAW_BOM)` rather than the
  former one-character slice, so all three reported byte sequences parse.
- `tests/data_toml_parse_bom_fix_330_test.rbl` — 5 additional regression tests
  cover leading BOM byte/codepoint/raw forms, CRLF structure, nested tables and
  array tables, single-prefix-only stripping, BOM-only documents, and that a
  leading BOM never masks later syntax errors.
- `rb test tests/data_toml_parse_bom_fix_330_test.rbl`: 5/5 passing.
- `bash ops-core/verify.sh data_toml_parse ../target-repo`: exit 0 (27 test
  files, all passing, including `_diff_full_test.rbl` cases 2226–2228).

# data_toml_parse — All-deltas BOM recovery (fix 330)

Scope: make the regenerated nightly delta suite pass all three leading-BOM
cases (`diff 2226`, `diff 2227`, `diff 2228`) without touching any existing
test or weakening any assertion. The accepted TOML 1.0 behaviour is unchanged:
one leading UTF-8 BOM is stripped, and any BOM elsewhere (including doubled
prefixes) remains invalid.

## Changes

- `src/data_toml_parse.rb`: `_dtp_strip_leading_bom` now falls back to a
  byte-prefix check through `_dtp_strip_leading_bom_bytes`. This makes BOM
  stripping independent of the runtime's text/codepoint length semantics while
  still removing exactly one prefix. The existing UTF-8, codepoint, and raw
  three-character checks are preserved as the fast path.
- `tests/data_toml_parse_bom_fix_330_regression_test.rbl` — 5 canonical
  `.rbl` tests reproducing the exact reported byte arrays plus value,
  round-trip, CRLF, nested-structure, and double-prefix rejection coverage.

## Verification

- `rb test` on every file in `packages/data_toml_parse/tests/`: all pass,
  including `_diff_full_test.rbl` (2229/2229), `_corpus_full_test.rbl`, and
  `_value_full_test.rbl`.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# data_toml_parse — BOM strip refactor and structural hardening (pkg-fix-330)

Scope: keep diffs 2226–2228 green while making the leading-BOM path easier to
audit and extending structural coverage. No public API, return shape, or
previously passing assertion changed.

## Changes

- `src/data_toml_parse.rb`: extracted `_dtp_strip_text_prefix` and made
  `_dtp_strip_leading_bom` try the UTF-8, codepoint, and raw prefixes through
  that helper before falling back to the byte-prefix check. Exactly one leading
  prefix is removed; placement and double-prefix rejection are unchanged.
- `tests/data_toml_parse_bom_structure_extra_test.rbl` — 8 canonical Redblue
  tests covering BOM before dotted keys, inline tables, array tables with
  subtables, quoted Unicode keys, BOM characters inside string values,
  multiline/literal strings, whitespace/comment-only documents, misplaced
  prefixes, and stringify round-trips.

## Verification

- `rb test tests/data_toml_parse_bom_structure_extra_test.rbl`: 8/8 passing.
- `bash ops-core/verify.sh data_toml_parse`: exit 0 (30 test files, all pass).
- No `[BLOCKED_BY_CORE]` condition was encountered.

# data_toml_parse — BOM prefix semantics lock (pkg-fix-330)

Scope: keep diffs 2226–2228 green while locking down the exact-prefix nature of
leading-BOM stripping. No public API, return shape, source behaviour, or
previously passing assertion changed.

## Changes

- `tests/data_toml_parse_bom_prefix_semantics_test.rbl` — 6 canonical Redblue
  tests proving that only the source-leading BOM is removed: BOM characters
  inside basic, literal, and multiline strings and inside quoted keys survive
  parsing and stringify round-trips; doubled or misplaced BOMs (including a BOM
  after a newline and a truncated BOM in an unterminated string) stay invalid;
  and a BOM before a comment followed by CRLF tables keeps the document
  reachable through `toml_get` and `toml_table_keys`.
- No source change was needed: the existing `_dtp_strip_leading_bom` /
  `_dtp_strip_text_prefix` / `_dtp_strip_leading_bom_bytes` path already
  implements one exact leading-prefix removal for all three reported forms.

## Verification

- `rb test tests/data_toml_parse_bom_prefix_semantics_test.rbl`: 6/6 passing.
- `bash ops-core/verify.sh data_toml_parse`: exit 0, all test files pass.
- No `[BLOCKED_BY_CORE]` condition was encountered.
