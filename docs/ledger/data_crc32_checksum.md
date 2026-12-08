# data_crc32_checksum — Review Hardening Ledger

Package: `packages/data_crc32_checksum` (pkg-data-109)
Scope: review hardening. Existing public behavior and all 27 original tests are
preserved; new edge-case and bounded-stress coverage was added.

## Changes

Source (`src/data_crc32_checksum.rb`, mirrored through the
`modules/data_crc32_checksum.rb` symlink):

- Replaced `export all` with an explicit public export list; `_dcx_*` helpers
  are no longer callable from outside the module.
- Added a 32,768-byte per-call input cap checked before text conversion and
  before list scanning. Over-limit inputs raise the package-prefixed catchable
  error instead of reaching the VM step budget.
- List validation now walks the list in place and returns it unchanged for
  normal numeric bytes. Only lists containing whole `decimal` values are
  normalized, using `append` rather than quadratic `push` copying.
- Whole `decimal` byte values in `0..255` are accepted consistently with
  decimal initial checksums.
- `crc32_update(state, data, algorithm)` now validates and honors the third
  argument as an algorithm override instead of silently ignoring it.
- `crc32_hex` classifies both optional text arguments, so an output style and
  an algorithm may appear in either text position.
- Bare all-digit expected text is parsed as decimal; bare text containing
  `a`-`f` remains hexadecimal; `0x` forces hexadecimal. This removes the
  8-digit decimal false positive and false negative without dropping bare hex
  support.
- Leading zeros are stripped before the decimal and hexadecimal length caps,
  so `"00000000000"` and `"0x000000000"` parse as zero.
- Unknown-algorithm errors no longer echo caller-supplied text, and over-long
  algorithm names are rejected before name matching.

## Tests

- `tests/data_crc32_checksum_test.rb` — existing 27 tests unchanged, passing.
- `tests/data_crc32_checksum_hardening_test.rb` — 8 tests covering decimal-vs-
  hex expected text, false-positive and false-negative regressions, UTF-8
  round trips, leading-zero widths, decimal byte values, state algorithm
  overrides, `crc32_hex` argument order, sanitized errors, and over-long
  algorithm names.
- `tests/data_crc32_checksum_stress_test.rb` — 4 tests covering in-limit list
  and text inputs within the step budget plus catchable over-limit list, text,
  and streaming rejections.

## Verification

- `rb test` for all three files: 39/39 passing.
- `bash ops-core/verify.sh data_crc32_checksum` (run from the ops root): exit 0.
- `rb lint` passes for the source and both new test files.

## Known limitation (non-blocking)

The 32,000,000-step VM budget remains a core limit for heavy linear hashing;
see `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-002. The package now fails
catchably at its explicit input cap rather than aborting mid-scan, and streaming
updates can process larger payloads in bounded chunks.
