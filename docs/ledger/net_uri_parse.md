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
- Completed the Unicode Cf format-control rejection set by adding the ARABIC
  NUMBER SIGN through ARABIC NUMBER MARK ABOVE run (U+0600..U+0605) and the
  ARABIC POUND MARK ABOVE / ARABIC PIASTRE MARK ABOVE pair (U+0890..U+0891).
  These were the remaining Unicode format controls that could previously pass
  through a raw path, query, fragment, or user-info component.
- Vertical tab (U+000B) and form feed (U+000C) are no longer trimmed at the
  edges; because they are C0 controls they now reach the component validators
  and are rejected. Leading/trailing ASCII space, tab, CR, and LF continue to
  be accepted and trimmed.
- Replaced relative-path dot removal with the uriparser-compatible segment
  algorithm. This preserves trailing separators after a final `..`
  (`a/b/..` -> `a/`, `a//b/..` -> `a//`), keeps essential leading `.` segments
  so relative references cannot become rooted or acquire a scheme
  (`.//evil` -> `.//evil`, `./a:b` -> `./a:b`), and clamps `..` at the root of
  rootless scheme paths (`urn:../a` -> `urn:a`, `urn:a/b/..` -> `urn:a/`)
  without weakening the existing authority-free `//` guard.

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

Additional canonical test file `tests/net_uri_parse_hardening_test.rbl`
(12 tests) added during the re-verification pass:

- The complete RFC 3986 section 5.4 reference-resolution corpus, including the
  abnormal cases `../../../g`, `../../../../g`, `g..`, `..g`, `./../g`,
  `g;x=1/../y`, and strict `http:g`.
- Default-port removal for every supported scheme (`http`, `https`, `ftp`,
  `ws`, `wss`), non-default ports preserved, uppercase schemes folded, and
  leading-zero ports canonicalized.
- IPv4-looking reg-names (`1.2.3.999`, `01.2.3.4`, `1.2.3.4.5`) remain valid
  reg-names instead of being forced through IPv4 validation.
- Embedded IPv4 tails counted as two IPv6 groups, including `::`-compressed
  and full eight-group forms, with leading-zero and over-range octets rejected.
- Percent-escape case folding and unreserved decoding across host, user-info,
  path, query, fragment, and the `%2541` double-escape case.
- Query separators (`;`, `?`, `#`) stay literal unless percent-encoded, with
  empty names, bare names, and mixed `+`/`%20`/`%2B` decoding covered.
- Malformed IPv6/IPvFuture/zone literals and port spellings fail closed.
- Non-text arguments are rejected by `parse_uri`, `normalize_uri`,
  `query_pairs`, `format_uri`, and both `join_uri` arguments, while
  `query_pairs(nothing)` remains the documented empty result.
- Empty-component round trips (`//`, `///`, `?`, `#`, `http://@`, `http://:@`,
  opaque `urn:` references, empty IPv6 ports) plus `format_uri` double-slash
  guards.
- Relative normalization regressions for trailing separators after `..`,
  empty-root collapse, essential leading `.` segments, colon-bearing leading
  segments, and idempotence of the repaired outputs.
- Rootless scheme normalization regressions proving `..` clamps at the path
  root while authority-free `//` paths still gain the protective `.` segment.
- Bounded stress: 1,000 mixed dot-segment cycles, 2,000 percent escapes, 1,000
  clamped parent segments, and 2,000 query pairs with a duplicate key.

Additional canonical test file `tests/net_uri_parse_slice3_test.rbl` (4 tests)
added during the Slice 3 re-verification pass:

- Percent-decoded query keys that are not valid record identifiers (spaces,
  digits, dots, dashes, colons, plus, slash, and non-ASCII) still populate
  `query_pairs`, `query_params`, `keys`, and the `href` round trip, and
  normalize idempotently without decoding reserved or non-ASCII escapes.
- Valid escapes that decode to control bytes (NUL, tab, DEL) are preserved in
  `query_pairs`, while invalid UTF-8 sequences decode lossily to U+FFFD and
  never fail record construction or `format_uri`.
- Scheme boundary cases (`+`, `-`, `.` in the tail; leading digit, underscore,
  and dash rejected as scheme starts; empty authority in `http:///x`) and
  reserved/non-ASCII query normalization.
- 1,200-duplicate non-identifier query key stress proving keys remain grouped,
  ordered by first appearance, and stable through normalize/parse round trips.

Additional canonical test file `tests/net_uri_parse_test.rbl` (5 tests) added
during the Slice 3 canonical-layout pass:

- Nominal API contract covering every field of `parse_uri`, duplicate query
  last-value semantics, `format_uri` round trips, normalization, reference
  joining with a replaced fragment, and `query_pairs` including `nothing`.
- Empty-component and authority boundaries (`//`, `///`, empty host, empty
  username/password, empty and max ports, empty IPv6 port) plus opaque schemes
  and relative first-segment colon handling.
- A malformed-input corpus for bad percent escapes, raw `@`, IPv6/IPvFuture and
  zone failures, oversized/signed ports, spaces, controls, backslashes, double
  `#`, and bracketed path/query text, with all five public entry points
  rejecting non-text arguments.
- Rejection of the additional Unicode Cf controls (U+0600..U+0605,
  U+0890..U+0891) at both edges and inside paths, while valid `café` text still
  parses.
- Bounded stress: 300 dot-segment cycles stay idempotent, and a 501-pair query
  keeps parse/format/normalize stable.

## Verification

- `rb test packages/net_uri_parse/tests/net_uri_parse_test.rb`: 110/110 passing,
  exit 0 (original suite unchanged).
- `rb test packages/net_uri_parse/tests/net_uri_parse_edge_test.rbl`: 11/11
  passing, exit 0.
- `rb test packages/net_uri_parse/tests/net_uri_parse_hardening_test.rbl`:
  12/12 passing, exit 0.
- `rb test packages/net_uri_parse/tests/net_uri_parse_slice3_test.rbl`:
  4/4 passing, exit 0.
- `rb test packages/net_uri_parse/tests/net_uri_parse_test.rbl`:
  5/5 passing, exit 0.
- `bash ops-core/verify.sh net_uri_parse target-repo`: exit 0,
  `[PASS] Package 'net_uri_parse' passed delta verification (5 test file(s)).`
- Differential fuzzing against an independent RFC 3986 reference matched
  1,200 randomized `join_uri` cases and 1,200 randomized root-relative
  normalization cases; relative-path normalization was also idempotent across
  1,500 randomized inputs.
- Differential normalization against PHP 8.5.4 `Uri\Rfc3986\Uri::toString()`
  matched 1,498 of 1,499 randomized references; the only difference is the
  intentional authority-free `//` guard (`x:/..//a` stays
  `x:/.//a`, not `x://a`).
- `rb lint src/net_uri_parse.rb`, `rb lint
  tests/net_uri_parse_edge_test.rbl`, `rb lint
  tests/net_uri_parse_hardening_test.rbl`, `rb lint
  tests/net_uri_parse_slice3_test.rbl`, and `rb lint
  tests/net_uri_parse_test.rbl`: exit 0 with no warnings.
- `rb format --check` reports that the files would be reformatted. This is the
  same pre-existing behavior as the original source and test files (the local
  formatter rewrites `import ... as` to `to`, collapses array literals, and
  rewrites comparison spellings), so the new test file follows the existing
  package style rather than being swept.

No `[BLOCKED_BY_CORE]` condition was encountered.
