# web_url_encode — Slice 2 Hardening Ledger

Package: `packages/web_url_encode` (pkg-web-115)
Scope: Slice 2 hardening. Existing public API and all 22 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/web_url_encode.rb`, mirrored through `modules/web_url_encode.rb`):

- `percent_encode` now accumulates output fragments in a list and joins them
  once. This removes repeated string concatenation from the hot byte loop while
  keeping the exact RFC 3986 unreserved set, uppercase `%XX` escapes, and
  `+` space mapping for form encoding.
- Added `hex_value_byte()` and rewrote `percent_decode` to scan
  `bytes.from_text(value)` directly. Percent escapes and `+` are ASCII, so this
  is byte-correct for multibyte UTF-8 and linear in the input size instead of
  slicing one character at a time.
- Percent-decoded byte sequences are validated by `bytes.text`; invalid UTF-8
  (lone continuation bytes, overlong forms, surrogate encodings, values above
  `U+10FFFF`, and truncated multibyte sequences) now raises a package-prefixed
  catchable error instead of leaking the raw VM message.
- `form_urlencoded_build` now rejects pair items whose length is not exactly
  two. Previously extra elements were silently ignored.
- Builder keys and values are validated: keys may be text, numbers, or
  `nothing`, while values may additionally be booleans or a list of scalars.
  Nested list values and record keys or values raise a catchable error instead
  of being rendered with `to_text` as bracket/record text.
- No public signatures, return shapes, documented encoding rules, or existing
  behavior for valid inputs were changed.

## Tests

- `tests/web_url_encode_test.rb` — existing 22 tests unchanged, plus 3 new
  hardening tests (control bytes and invalid UTF-8, empty keys and encoded
  duplicates, malformed builder containers).
- `tests/web_url_encode_hardening_test.rb` — 15 tests covering the exact
  RFC 3986 unreserved set, every reserved ASCII punctuation byte, NUL and
  control bytes, one- through four-byte UTF-8 boundaries, lowercase and
  mixed-case escapes, truncated and non-hex escapes, invalid UTF-8 forms, form
  component plus/space behavior, empty and encoded form keys, duplicate names,
  literal `?`, `#`, `;`, `=`, `&`, CRLF and Unicode values, non-text parse
  rejection, scalar builder values, empty keys, malformed builder containers,
  duplicate-preserving pair round trips, and component/form agreement on
  unreserved bytes.
- `tests/web_url_encode_stress_test.rb` — 8 tests covering a large mixed
  component and form round trip, every printable ASCII byte through both
  codecs, UTF-8 boundary sequences with uppercase escape checks, 600 unique
  form pairs, 500 duplicate keys keeping the last value, 400 built pairs plus
  300 expanded list values, 1000 repeated percent escapes, and a reserved-heavy
  value through both build/parse and component encode/decode.

## Verification

- `rb test` for all three files: 48/48 passing (25 + 15 + 8).
- `bash ops-core/verify.sh web_url_encode target-repo` (run from the ops root):
  exit 0, `[PASS] Package 'web_url_encode' passed delta verification
  (3 test file(s))`.
- `rb lint` passes for the source and all three test files.
- No `[BLOCKED_BY_CORE]` items.

## Known limitation (non-blocking)

`form_urlencoded_parse_pairs` preserves an empty form key as `["", value]`, and
`collections.field(form, "")` reads it back. Redblue's `keys()` omits the empty
field name from a named record, so an empty key is not listed by `keys(form)`.
This is a runtime record-shape detail, not a codec failure; the ordered pair API
is the lossless way to inspect such input.

## Attribution

RFC 3986 percent-encoding and `application/x-www-form-urlencoded` semantics
continue to follow Python `urllib.parse` (PSF-2.0), Go `net/url`
(BSD-3-Clause), the Rust `url` crate `form_urlencoded` module
(MIT/Apache-2.0), Node.js `querystring` (MIT), and the WHATWG URL Standard as
recorded in `rb.toml`. This package remains an original pure Redblue
implementation with no copied upstream source and no FFI shims.
