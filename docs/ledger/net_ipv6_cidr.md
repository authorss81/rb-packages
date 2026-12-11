# net_ipv6_cidr — Slice 2 Hardening Ledger

Package: `packages/net_ipv6_cidr` (pkg-net-227)
Concept: `net_net_ipv6_cidr`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. Every existing public API
(`parse_ipv6`, `try_parse_ipv6`, `parse_ipv6_result`, `format_ipv6`,
`format_ipv6_expanded`, `parse_cidr6`, `try_parse_cidr6`,
`parse_cidr6_result`, `contains`, `prefix_mask`, `prefix_mask_groups`,
`host_mask`, `normalize`) and the original 27-test suite are preserved
unchanged. The package remains pure Redblue with no FFI, native shims,
external processes, or placeholder markers.

## Source changes

`src/net_ipv6_cidr.rb`:

- Added ASCII-only edge trimming (`_nic_is_ascii_whitespace`,
  `_nic_trim_ascii`) and routed IPv6, CIDR, record-text, and prefix inputs
  through it. ASCII space, tab, carriage return, and line feed are still
  trimmed as before. Generic `text.trim` previously also stripped Unicode
  whitespace such as NBSP, Ogham space, EN QUAD through HAIR SPACE, line and
  paragraph separators, NNBSP, and IDEOGRAPHIC SPACE; those characters are now
  rejected instead of silently hidden. All previously documented ASCII-padded
  inputs are unchanged.
- Added `_nic_format_groups` and made `_nic_make_cidr` use it instead of
  calling the public `format_ipv6`. This removes a self-referential call cycle
  that made `format_ipv6` raise `Unknown function 'format_ipv6'` for CIDR text
  and records containing a `/prefix`. `format_ipv6("2001:db8::1/48")`,
  `format_ipv6({address: "2001:db8::1/48"})`, and
  `format_ipv6({cidr: "2001:db8::1/48"})` now format the contained address
  consistently. `format_ipv6_expanded` inherits the same CIDR-aware behaviour.
- `_nic_try_groups_from_value` now falls back to a record's `cidr` field when
  no address field is present, so `format_ipv6`/`format_ipv6_expanded` accept
  CIDR records the same way `normalize` and `parse_cidr6` already did.
- `_nic_try_parse_cidr6` now derives a missing record prefix from an embedded
  `/prefix` in the record's address text or from a `[address, prefix]` address
  wrapper, instead of defaulting such records to `/128`. An explicit record
  prefix field and an explicit/suffixed `cidr` field still take precedence.
  Malformed embedded addresses propagate their typed error.
- No public signature, return shape, or previously documented valid input was
  removed.

## Tests

New canonical `tests/net_ipv6_cidr_slice2_hardening_test.rbl` (11 tests):

- CIDR-aware `format_ipv6` and `format_ipv6_expanded` for text, records,
  `[address, prefix]` wrappers, and mapped `/96` blocks.
- Record prefix derivation from address suffixes, address aliases, and
  `[address, prefix]` wrappers, plus explicit prefix/`cidr` precedence and
  malformed-suffix propagation.
- RFC 5952 compression matrix: longest run selection, leftmost tie-breaking,
  single-zero non-compression, leading/trailing/embedded runs, all-zero and
  all-ones endpoints, and parse/format round-trips.
- Dotted-quad rendering restricted to the IPv4-mapped range, with mapped `/96`
  network, last, mask, size, and containment, and a narrower
  `::ffff:192.168.1.10/120` boundary check.
- ASCII-only edge trimming around addresses, CIDR text, and prefixes, plus
  rejection of NBSP, vertical tab, form feed, EN SPACE, NNBSP, line/paragraph
  separators, IDEOGRAPHIC SPACE, and interior whitespace.
- Stable typed error kinds for empty input, multiple compression, empty and
  excessive groups, invalid hextets, zone IDs, unexpected/invalid prefixes,
  invalid IPv4 tails, interior whitespace, invalid types, and overlong input.
- Stable typed error kinds for malformed CIDR text, records, and lists,
  including list arity, invalid prefixes, bad hextet ranges, and deep nesting.
- Fail-closed handling of non-text and wrong-type values across every public
  API, plus valid padded prefix forms.
- Every prefix length `0` through `128` checked for mask/hostmask complement,
  network/broadcast aliases, containment at both endpoints, canonical CIDR
  idempotence, normalization, and CIDR-aware formatting.
- A 150-iteration deterministic stress loop over generated addresses and
  prefixes checking text, list, record, canonical, mask, normalization, and
  containment cross-form invariants.
- Pathological-size coverage: exact 64/65-character text boundaries, exact
  CIDR text-length boundaries, padded valid inputs, padded over-cap inputs,
  overlong prefixes, and deep list/record nesting bounded by
  `nesting_too_deep`.

## Verification

- `rb test tests/net_ipv6_cidr_test.rb`: 27/27 passing, exit 0 (original suite
  unchanged).
- `rb test tests/net_ipv6_cidr_slice2_hardening_test.rbl`: 11/11 passing,
  exit 0.
- `bash ops-core/verify.sh net_ipv6_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv6_cidr' passed delta verification (2 test file(s)).`
- `rb lint src/net_ipv6_cidr.rb` and `rb lint` on both test files: exit 0 with
  no warnings. `rb format --check src/net_ipv6_cidr.rb` and
  `rb format --check tests/net_ipv6_cidr_slice2_hardening_test.rbl`: exit 0.

No `[BLOCKED_BY_CORE]` condition was encountered.
