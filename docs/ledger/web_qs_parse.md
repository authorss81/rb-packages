# web_qs_parse — Slice 2 Hardening Ledger

Package: `packages/web_qs_parse` (pkg-web-207)
Concept: `web_web_qs_parse`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress. All existing public APIs, documented
valid-input behavior, and the original 40-test `.rb` suite are preserved. The
package remains pure Redblue with no FFI, native shims, external processes,
placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/web_qs_parse.rbl` is the canonical package entry; `package.json` and
  `rb.toml` now point `main`/`entry` at it.
- `src/web_qs_parse.rb` is preserved as a byte-for-byte mirror for existing
  callers and existing `.rb` tests.
- `modules/web_qs_parse.rbl` resolves to the canonical source; the existing
  `modules/web_qs_parse.rb` symlink still resolves to the mirror.
- The original `tests/web_qs_parse_test.rb` is preserved unchanged. A `.rbl`
  mirror of its 40 tests was added for the canonical toolchain.

## Source changes (`src/web_qs_parse.rbl`, mirrored to `src/web_qs_parse.rb`)

- Added `_qs_is_key_scalar()` and used it in `_qs_pair_item_entries()`. Pair
  keys derived from list pairs or `{key, value}` records must be text, a number,
  a boolean, or `nothing`; list/record keys now raise a catchable package error
  instead of being rendered through `to_text`.
- Parameter list pairs now require exactly two elements. A pair with one
  element or with extra trailing elements raises the package error path instead
  of silently ignoring data.
- `_qs_parse_pairs()` now rejects a non-text `separator` option before the
  empty or fragment-only short circuit, so invalid options are still reported
  for `""`, `"?"`, and `"#fragment"` inputs. An empty text separator continues
  to fall back to `"&"`, and semicolons remain ordinary data unless explicitly
  selected as the separator.
- `{key: nothing, value: ...}` parameter records are accepted as an explicit
  empty key, matching list-pair keys and `_qs_is_key_scalar()`. A record that
  lacks the `key` field entirely is still rejected.
- `_qs_max_array_index()` now requires a whole number. Negative values,
  fractional numbers such as `2.5`, booleans, non-digit text, lists, and
  records raise a catchable package error. Integer-valued numbers such as
  `10.0` and digit text such as `"10"` remain accepted.
- Percent-decoded byte sequences are validated through a guarded `bytes.text`
  call. Invalid UTF-8 now raises a package-prefixed catchable error instead of
  leaking the raw VM failure.
- Sparse lists that contain `nothing` holes now stringify with numeric bracket
  indices while omitting only the holes. This preserves the positions of the
  remaining values through a parse/build/parse cycle and prevents phantom empty
  values. Dense scalar lists still expand into repeated keys by default, and a
  top-level `nothing` value still becomes an empty value.
- No public function names, signatures, return shapes, documented encoding
  rules, or valid-input behavior were removed or changed.

## Tests

Existing suite preserved:

- `tests/web_qs_parse_test.rb` — original 40 tests unchanged.
- `tests/web_qs_parse_test.rbl` — 40-test canonical mirror.

New Slice 2 suites:

- `tests/web_qs_parse_slice2_edge_test.rbl` — 14 tests covering plus/space and
  encoded-delimiter distinctions, lowercase hex, double encoding, Unicode and
  control bytes, empty segments, fragments, repeated and empty keys, literal
  multi-character separators, semicolons as data, deep and sparse bracket
  paths, container promotion and overwrite order, zero-padded keys, literal
  unmatched brackets, empty-container stringification, sorting, text-input
  options, deep merge overlays, sparse-index merge appends, and Unicode nested
  round trips.
- `tests/web_qs_parse_slice2_malformed_test.rbl` — 10 rejection matrices for
  non-text queries, incomplete/non-hex escapes, invalid UTF-8 (lone
  continuation, overlong, surrogate, out-of-range, truncated), non-text
  separators, `max_array_index` validation and caps, unsupported stringify
  containers, malformed pair arity, non-scalar pair keys, non-collection merge
  inputs, and catchability without corrupting later calls.
- `tests/web_qs_parse_slice2_spec_compliance_test.rbl` — 9 tests using frozen
  Python `urllib.parse.parse_qs` vectors (`keep_blank_values` both ways), query
  fragment behavior, Node.js `qs` bracket vectors, PHP `parse_str` scalar/array
  shapes, an exhaustive 0–127 form-urlencoded byte table, canonical
  `stringify_qs` forms, tricky scalar parse/build round trips, and
  `merge_params` overlay/order rules.
- `tests/web_qs_parse_slice2_stress_test.rbl` — 9 deterministic tests covering
  500 unique pairs, 400 duplicate keys, 120 nested rows, 200 list elements,
  escape-dense and Unicode runs, a 100-level bracket path, 300-key merges with
  overlapping overlays, 100 seeded fuzz round trips, and stable duplicate
  parse-build cycles.
- `tests/web_qs_parse_slice2_sparse_oracle_test.rbl` — 6 tests covering sparse
  list stringification and round trips, leading/trailing/all-hole lists, dense
  scalar-list defaults, 12 frozen flat form vectors compared as canonical
  sorted pairs, and nested normal-key parse/build idempotence.
- `tests/web_qs_parse_slice2_autoremediation_test.rbl` — 7 tests covering
  separator validation before empty/fragment short circuits, fragment and empty
  segment boundaries, percent escape boundaries in keys and values, the
  `max_array_index` cap at every path depth, explicit-empty-key and sparse-hole
  stringification, deep merge overlays with container replacement, and
  reusability after failed option validation.

## Verification

- `rb test` across the canonical `.rbl` suites: 103/103 passing
  (40 + 14 + 8 + 10 + 9 + 9 + 6 + 7).
- Preserved `.rb` suite: 40/40 passing.
- `bash ops-core/verify.sh web_qs_parse target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'web_qs_parse' passed delta
  verification (9 test file(s))`.
- `rb lint` passes for the canonical source and every `.rbl` suite.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Known limitation (non-blocking)

`parse_qs` and `parse_nested` preserve an empty field name. `keys()` lists the
empty name for records produced by this package, but code should prefer
`collections.field(record, "")` when reading it back. This is a runtime record
shape detail, not a parsing failure.

## Attribution

`application/x-www-form-urlencoded` and `parse_qs` semantics continue to follow
Python `urllib.parse` (PSF-2.0). Bracket nesting continues to follow Node.js
`qs` (BSD-3-Clause) and PHP `parse_str` (PHP-3.01). Query construction
continues to follow Go `net/url` (BSD-3-Clause) and the WHATWG URL Standard as
recorded in `rb.toml`. This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.
