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
