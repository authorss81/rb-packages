# net_mac_addr — Slice 3 Hardening Ledger

Package: `packages/net_mac_addr` (pkg-net.protocols.mac-153)
Concept: `net.protocols.mac_addr`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 19 original tests and every public
API are preserved unchanged. The package remains pure Redblue with no FFI,
native shims, external processes, or placeholder markers. The existing source
file stays at `src/net_mac_addr.rb`; the new hardening suite uses the canonical
`.rbl` extension.

## Specification references

- IEEE 802 MAC-48 and EUI-64 addressing, including the I/G multicast bit and
  the U/L locally-administered bit in the first octet.
- RFC 7042 IANA MAC-48/EUI-64 textual conventions (colon, hyphen, Cisco
  dotted, and compact forms).
- RFC 4291 modified EUI-64 interface identifiers used by IPv6.

## Source changes

`src/net_mac_addr.rb` (mirrored through the `modules/net_mac_addr.rb`
symlink):

- Added `NMA_WHITESPACE`, `NMA_MAX_RAW_TEXT`, and `NMA_MAX_TEXT` constants plus
  `_nma_is_whitespace` and `_nma_trim_ascii` helpers.
- Text trimming now removes only ASCII space, tab, carriage return, and line
  feed. Previously `text.trim` stripped Unicode whitespace as well, so input
  padded with NBSP (U+00A0), U+2028, or U+3000 was silently accepted. Such
  input now reaches the strict hex parsers and is rejected, along with
  zero-width characters, byte-order marks, and embedded control characters.
  Existing acceptance of ASCII-padded text is unchanged.
- Added early input bounds: 256 raw characters before trimming and 64
  characters after trimming for text input. Oversized input is rejected before
  `split`, per-part validation, or per-character hex scanning, preventing
  pathological work on hostile strings.
- Applied the same bounds defensively inside the compact-hex helper, so every
  text path is bounded even if a future caller bypasses the primary parser.
- No public signatures, return shapes, documented valid inputs, or existing
  tests were removed.

## New test file

`tests/net_mac_addr_edge_test.rbl` — 12 tests, 100% passing:

- ASCII-only whitespace trimming, including rejection of NBSP, U+2028, U+3000,
  zero-width space, and BOM padding.
- Embedded whitespace, NUL, vertical tab, form feed, escape, and DEL rejection;
  acceptance of trailing ASCII CR/LF.
- Raw and trimmed length bounds, including 10,000-character and 5,000-character
  hostile inputs and 120-space padding past the raw limit.
- Separator placement and group-width strictness across colon, hyphen, Cisco
  dotted, and compact forms, including leading/trailing/repeated separators and
  invalid group counts.
- Case normalization and round-trips through every presentation style.
- Octet-list normalization rejecting bad lengths, fractional values,
  out-of-range values, booleans, strings, nested lists, and records while
  preserving integral floats.
- I/G and U/L classification across every first-octet value 0–255.
- Broadcast detection at every octet position for MAC-48 and EUI-64.
- OUI extraction across every first-octet value and for EUI-64.
- EUI-64 `ff:fe` marker placement and MAC-48/EUI-64/modified-EUI-64
  round-trips across every first-octet value.
- 300-iteration deterministic generated-address stress round-trips through all
  presentation styles and both EUI-64 conversion directions.
- Hostile-text smoke coverage calling every public helper to confirm invalid
  input never raises and always returns the documented `nothing`/`no` shape.

## Verification

- `rb test packages/net_mac_addr/tests/net_mac_addr_test.rb`: 19/19 passing,
  exit 0.
- `rb test packages/net_mac_addr/tests/net_mac_addr_edge_test.rbl`: 12/12
  passing, exit 0.
- `bash ops-core/verify.sh net_mac_addr target-repo`: exit 0,
  `[PASS] Package 'net_mac_addr' passed delta verification (2 test file(s)).`
- `rb lint` on the source and both test files: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
