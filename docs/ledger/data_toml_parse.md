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
