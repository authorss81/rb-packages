# data_csv_table — Slice 3 Hardening Ledger

Package: `packages/data_csv_table` (pkg-data.formats.csv-157)
Concept: `data.formats.csv_table`
Scope: Slice 3 hardening (edge cases, malformed inputs, RFC 4180 spec
compliance, and bounded stress coverage). The existing public API, manifests,
README contract, and all 63 original tests in
`tests/data_csv_table_test.rb` are preserved unchanged. New canonical files use
the `.rbl` extension; the existing `.rb` source, test, and module symlinks
remain supported and untouched.

## Changes

Source (`src/data_csv_table.rb`, mirrored through
`packages/data_csv_table/modules/data_csv_table.rb` and repository-root
`modules/data_csv_table.rb`):

- Added `_dct_is_whole_number`, a finite whole-number predicate that also
  rejects non-finite values without relying on later arithmetic. It now backs
  column indexes, row indexes, `has_column`, `get_cell`, and `set_cell`, so
  integral floats such as `1.0` remain accepted while fractional and
  non-finite values fail deterministically.
- Rejected the UTF-8 BOM as a structural character: delimiter, quote, and
  escape options now fail when set to the BOM, and comment markers may not
  begin with the BOM. This prevents a quoted first field from being
  misread as the global input BOM during its own round-trip.
- Strengthened `_dct_is_table` to require a record-shaped table with a list
  `header`, a list `rows`, and a record `options` (plus the existing `kind`
  check). Malformed or merely kind-tagged records now fail through the package
  error path instead of reaching field access with inconsistent shapes.
- Made text column lookup use the table `index` when it is a valid record and
  fall back to the ordered header otherwise, preserving first-occurrence
  duplicate semantics while tolerating index-less reconstructed tables.
- Kept parser and writer behavior for all previously valid inputs unchanged:
  BOM stripping, LF/CRLF/CR records, quoted delimiters, doubled quotes,
  optional escapes, comments, empty fields, ragged rows, deterministic
  serialization, immutable mutations, and record conversion.

## Tests

Existing `tests/data_csv_table_test.rb` (63 tests) is untouched and passes.

New canonical `tests/data_csv_table_hardening_test.rbl` (18 tests):

- BOM structural-character rejection across parser, row parser, and writer.
- Malformed table records rejected by headers, rows, row count, selection,
  serialization, and mutation entry points.
- Integral-float indexes accepted; fractional and out-of-range indexes
  rejected; whole-number helper coverage.
- Empty, newline-only, delimiter-only, quoted-empty, CR-only, mixed-line-ending,
  comment-at-EOF, multibyte comment, and custom CR/LF embedded-break cases.
- Multibyte quote/delimiter/escape/comment round-trips, every documented writer
  quoting trigger, and quote-disabled safe/unsafe field matrices.
- Strict and lenient malformed-quote matrices, invalid option combinations and
  non-record options across all constructors, filters, and the writer.
- NUL, bell, vertical tab, form feed, combining marks, emoji, CJK, and astral
  plane text preservation; BOM handling limited to input start.
- Duplicate-header and strict-width rules for `from_rows`, `from_records`, and
  `parse_csv`; ragged selections, filters, groups, and mutation validation;
  sparse/scalar/invalid record conversion.

New canonical `tests/data_csv_table_stress_test.rbl` (6 tests):

- 5,000 mixed rows with quoted, commented, tabbed, and embedded-newline cells
  round-tripped through comments and serialization.
- A 120,000-character quoted field preserved through parse, write, record
  conversion, and rebuild.
- Thousands of addressable columns round-tripped by name and index.
- Thousands of distinct group keys retained in first-seen order.
- Six repeated parse/write cycles with custom delimiter, quote, escape,
  comment, and line-ending options staying byte stable.
- Adversarial long quote and escape runs fail fast without hanging.

## Verification

- `rb test tests/data_csv_table_test.rb`: 63/63 passing.
- `rb test tests/data_csv_table_hardening_test.rbl`: 18/18 passing.
- `rb test tests/data_csv_table_stress_test.rbl`: 6/6 passing.
- `rb lint` passes for the source and both new test files.
- `bash ops-core/verify.sh data_csv_table target-repo`: exit 0,
  `[PASS] Package 'data_csv_table' passed delta verification (3 test
  file(s))`.

No `[BLOCKED_BY_CORE]` items were encountered.

## Attribution

RFC 4180 quoting, embedded newline handling, header indexing, filtering,
grouping, and canonical emission continue to follow the Python `csv` module
(PSF-2.0), the Rust `csv` crate (Unlicense OR MIT), Go `encoding/csv`
(BSD-3-Clause), and Node `csv-parse` (MIT). This package remains an original
pure Redblue implementation with no copied upstream source, FFI shims, native
extensions, placeholders, or external processes.
