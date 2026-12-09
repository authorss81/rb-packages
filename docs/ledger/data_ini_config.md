# data_ini_config — Slice 3 Hardening Ledger

Package: `packages/data_ini_config` (pkg-data.formats.ini-156)
Scope: Slice 3 hardening. Existing public API, source, and original test suite
are preserved; additional edge-case, malformed-input, specification-compliance,
and stress coverage added with canonical `.rbl` test files.

## Changes

Source (`src/data_ini_config.rb`, mirrored byte-for-byte to
`modules/data_ini_config.rb`):

- `_ini_is_config` now requires a canonical shape: `kind` equal to
  `"ini_config"`, the `order`, `root`, and `sections` fields, with `order` a
  list and `root`/`sections` records. Previously any record whose `kind` field
  happened to equal `"ini_config"` was treated as a canonical config, so a
  plain data record such as `{kind: "ini_config", a: "1"}` lost all of its keys
  during lookup and serialization. Such records now follow the documented
  plain-record path: scalar fields are root keys and record fields are
  sections.
- `_ini_from_plain_record` now assigns default normalized parser options
  instead of reading a plain record's `options` field as parser configuration.
  A plain record with an ordinary `[options]` section (for example an INI
  document that happens to contain `[options]`) therefore serializes with
  default `=` delimiters and no hidden option leakage. Keying parser options
  still works through the second argument of `parse_ini`, as before.
- No public signatures, return shapes, or previously documented behavior were
  changed. Both fixes make plain-record handling match the existing README
  contract.

## Tests

Existing suite preserved untouched:

- `tests/data_ini_config_test.rb` — 90 tests covering the nominal API,
  malformed input, round-trips, and the original bounded stress cases.

New canonical-Redblue suites:

- `tests/data_ini_config_slice3_edge_test.rbl` — 14 tests: plain records with
  reserved field names and `[options]` sections, the documented manual
  canonical shape without a `version` field, custom delimiters and comment
  boundaries, quote-aware inline-comment stripping, empty and
  delimiter-leading values, valid/invalid key and section names, strict and
  case-insensitive duplicate policies, dotted lookup precedence, overloaded
  `set_key`/`set_no_value`/`set_root_key` ambiguity boundaries, malformed
  documents and option records, BOM plus mixed line endings, and unencodable
  serializer inputs.
- `tests/data_ini_config_slice3_spec_test.rbl` — 12 tests:
  configparser-style delimiter/whitespace/empty-value vectors, a comment
  recognition matrix, one-pair-only quote stripping, last-value-wins duplicate
  ordering, case-folding storage/lookup, no-value versus empty-value
  distinction, section trailing comments, literal percent/interpolation
  markers, canonical serialization vectors, plain-record equivalence,
  insertion-order stability, and unicode folding with case-preserving values.
- `tests/data_ini_config_slice3_stress_test.rbl` — 8 tests: 600 sections with
  three keys plus 100 root keys, 1000-character keys with 20000-character
  values, 300 sections surrounded by blank/comment noise, ten-pass duplicate
  section merging over 300 sections, 25 repeated round-trips, 200 unicode
  sections with five keys each, 500 no-value root keys with inline comments,
  and 500 CRLF sections compared against the LF document.

## Verification

- `rb test tests/data_ini_config_test.rb`: 90/90 passing, exit 0.
- `rb test tests/data_ini_config_slice3_edge_test.rbl`: 14/14 passing, exit 0.
- `rb test tests/data_ini_config_slice3_spec_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/data_ini_config_slice3_stress_test.rbl`: 8/8 passing, exit 0.
- `bash ops-core/verify.sh data_ini_config target-repo`: exit 0,
  `[PASS] Package 'data_ini_config' passed delta verification (4 test file(s))`.
- `rb lint src/data_ini_config.rb` and `rb format --check src/data_ini_config.rb`:
  clean, exit 0.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Format semantics remain modelled on Python configparser (PSF-2.0), the Rust
`ini` crate (MIT/Apache-2.0), and Go `gopkg.in/ini.v1` (Apache-2.0). This slice
adds original pure Redblue tests and small validation fixes; it uses no
upstream source code, FFI shims, or external processes.
