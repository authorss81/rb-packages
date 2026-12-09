# data_uuid_parse — Slice 2 Hardening Ledger

Package: `packages/data_uuid_parse` (pkg-data-126)
Scope: Slice 2 hardening: edge cases, malformed inputs, RFC 9562 spec
compliance, and bounded stress coverage. The existing public API and all 15
original tests are preserved unchanged; the module implementation was extended
without removing or renaming any existing function.

## Changes

Source (`src/data_uuid_parse.rb`, reached through the existing
`modules/data_uuid_parse.rb` symlink):

- Added a 64-character post-trim text guard. The longest valid form is 47
  characters (`urn:uuid:` + braces + canonical text), so over-long inputs are
  rejected before hex scanning or lowercasing. Text that is valid after
  surrounding-whitespace trimming still parses.
- Added `_dup_try_number` and used it in byte-list normalization. Whole decimal
  values such as `255.0` are converted to integers; NaN, infinities,
  fractional values, negative values, values above 255, strings, booleans,
  `nothing`, nested lists, and over-range integers are rejected.
- Preserved the existing sentinel contract: `uuid_parse`, `uuid_format`, the
  format helpers, `uuid_hex`, `uuid_version`, and `uuid_variant` return
  `nothing`; `uuid_is_valid`, `uuid_is_nil`, and `uuid_is_max` return `no`.
- Added `uuid_is_valid(value)` for text and sixteen-byte lists.
- Added `uuid_variant(value)` classifying byte 8 as `ncs` (`0xxxxxxx`),
  `rfc9562` (`10xxxxxx`), `microsoft` (`110xxxxx`), or `future` (`111xxxxx`)
  per RFC 9562 Section 4.1.
- Added `uuid_is_max(value)` for the RFC 9562 Max UUID (all 128 bits set),
  complementing the existing nil check.
- Added `uuid_hex(value)` and `uuid_format_compact` alias, plus
  `uuid_format_upper`, `uuid_format_braced`, and `uuid_format_urn`.
- Factored canonical and compact rendering through shared helpers so every
  format helper validates input identically.
- Malformed inputs already rejected by the previous implementation remain
  rejected: wrong lengths, misplaced or repeated hyphens, underscores, dots,
  colons, spaces, plus/slash separators, unknown prefixes, duplicate URN
  prefixes, nested or unmatched braces, and non-hex characters.

## Tests

- `tests/data_uuid_parse_test.rb` — original 15 tests unchanged and passing.
- `tests/data_uuid_parse_hardening_test.rbl` — 12 tests covering braced and
  compact URN combinations, CRLF/tab trimming, length and separator mutations,
  malformed URN and brace wrappers, non-hex/control/NUL/non-ASCII characters at
  the start, middle, and end, non-text parse inputs, fractional and over-range
  byte lists, whole-decimal byte normalization, the full validity API, all
  four variant boundary transitions, every version nibble from 0 through 15,
  nil versus max UUIDs, and every format helper in both text and list form.
- `tests/data_uuid_parse_stress_test.rbl` — 7 tests covering 256 patterned
  byte-list round trips, every textual length from 0 through 40, every
  single-character mutation of canonical text across eight invalid characters,
  500 equivalent canonical/compact/uppercase/braced/URN renderings, all 4,096
  byte-position/value combinations, over-long text rejection across every
  public API, whitespace-padded valid text, and repeated conversions of the
  nil, max, version-4, and version-7 UUIDs.

## Verification

- `rb test tests/data_uuid_parse_test.rb`: 15/15 passing.
- `rb test tests/data_uuid_parse_hardening_test.rbl`: 12/12 passing.
- `rb test tests/data_uuid_parse_stress_test.rbl`: 7/7 passing.
- `bash ops-core/verify.sh data_uuid_parse target-repo`: exit 0,
  `[PASS] Package 'data_uuid_parse' passed delta verification (3 test
  file(s))`.
- `rb lint` passes for the source and all three test files.

No `[BLOCKED_BY_CORE]` items were encountered.

## Attribution

The text forms, version nibble, variant bit layout, nil UUID, and Max UUID
continue to follow RFC 9562 (which obsoletes the RFC 4122 layout) and RFC 8141
URN syntax. Parsing and classification behavior is informed by Python's `uuid`
module (PSF-2.0), Go's `github.com/google/uuid` (BSD-3-Clause), and the Rust
`uuid` crate (Apache-2.0 OR MIT). This package remains an original pure
Redblue implementation with no copied upstream source, FFI shims, native
extensions, placeholders, or external processes.
