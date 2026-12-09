# net_uri_parse — Slice 3 Hardening Ledger

Package: `packages/net_uri_parse` (pkg-net-163)
Concept: `net_net_uri_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 110 original tests and every public
API (`parse_uri`, `normalize_uri`, `join_uri`, `query_pairs`, `format_uri`) are
preserved unchanged. The package remains pure Redblue with no FFI, native
shims, external processes, or placeholder markers.

## Source changes

`src/net_uri_parse.rb` (mirrored through the `modules/net_uri_parse.rb`
symlink):

- Added `is_ascii_trim_space` and `trim_ascii` helpers. `parse_uri` now trims
  only ASCII space, tab, carriage return, and line feed from the input edges.
  Previously the generic `trim` also stripped Unicode whitespace and vertical
  tab/form feed, silently hiding forbidden boundary characters.
- Extended `is_forbidden_code_point` so raw Unicode whitespace is rejected
  inside every component instead of passing through. This covers NBSP
  (U+00A0), OGHAM SPACE MARK (U+1680), the EN QUAD through HAIR SPACE run
  (U+2000..U+200A), NARROW NO-BREAK SPACE (U+202F), MEDIUM MATHEMATICAL SPACE
  (U+205F), and IDEOGRAPHIC SPACE (U+3000). Existing C0/C1, DEL, format
  control, line-separator, and paragraph-separator rejections are unchanged.
- Vertical tab (U+000B) and form feed (U+000C) are no longer trimmed at the
  edges; because they are C0 controls they now reach the component validators
  and are rejected. Leading/trailing ASCII space, tab, CR, and LF continue to
  be accepted and trimmed.

No public signatures, return shapes, or documented valid inputs were removed.
Valid UTF-8 text (for example `café` and emoji paths), percent escapes,
IPv6/IPvFuture literals, zone identifiers, empty authorities, and all existing
normalization and join behavior are unchanged.

## Tests

New canonical test file `tests/net_uri_parse_edge_test.rbl` (11 tests):

- ASCII-only edge trimming plus rejection of NBSP, OGHAM, U+2000..U+200A,
  U+202F, U+205F, U+3000, U+2028, vertical tab, and form feed at both edges and
  inside path components, while valid Unicode path text still parses.
- Malformed percent escapes in path, query, fragment, user-info, and reg-name
  host, including trailing incomplete escapes, non-hex digits, and nested
  valid-prefix failures; acceptance of lowercase escapes and percent-normalized
  forms.
- Raw delimiter and control rejection in the correct components, including the
  RFC 3986 rule that raw `@` is valid in path/query/fragment but not in
  user-info, and that a second raw `#` is invalid in a fragment.
- Authority edge cases (empty host, empty port, user-info with empty host,
  colon-only authority, IPv6 empty port) and port boundaries with leading zero
  runs, `0`, `65535`, oversized/negative/signed/spaced/hex/multi-colon forms.
- IPv6 group-count boundaries, `::` compression, embedded IPv4, zone
  identifiers, and IPvFuture acceptance/rejection matrices.
- Normalization of default ports, host case and percent canonicalization, dot
  segments, query/fragment escapes, opaque paths, Unicode-whitespace rejection,
  idempotence, and `format_uri(parse_uri(x))` stability.
- RFC 3986 reference-resolution matrix plus authority-free double-slash guards,
  empty query/fragment replacement, relative-base clamping, and malformed
  base/reference rejection.
- `format_uri` round trips for empty authorities, unusual ports, opaque URIs,
  and non-record rejection.
- Query decoding edge cases (`nothing`, empty, bare names, empty names,
  repeated `&`, `+`/`%2B`, `%25` nesting, malformed escapes) and a
  1,500-duplicate-key stress case.
- Stress coverage for 500 mixed dot-segment cycles, 1,000 percent escapes, and
  800 parent segments in `join_uri`.
- A deterministic malformed-input corpus that asserts every accepted parse
  re-serializes and reparses to a stable `href`, and every accepted
  normalization is idempotent.

## Verification

- `rb test packages/net_uri_parse/tests/net_uri_parse_test.rb`: 110/110 passing,
  exit 0 (original suite unchanged).
- `rb test packages/net_uri_parse/tests/net_uri_parse_edge_test.rbl`: 11/11
  passing, exit 0.
- `bash ops-core/verify.sh net_uri_parse target-repo`: exit 0,
  `[PASS] Package 'net_uri_parse' passed delta verification (2 test file(s)).`
- `rb lint src/net_uri_parse.rb` and `rb lint tests/net_uri_parse_edge_test.rbl`:
  exit 0 with no warnings.
- `rb format --check` reports that the files would be reformatted. This is the
  same pre-existing behavior as the original source and test files (the local
  formatter rewrites `import ... as` to `to`, collapses array literals, and
  rewrites comparison spellings), so the new test file follows the existing
  package style rather than being swept.

No `[BLOCKED_BY_CORE]` condition was encountered.
