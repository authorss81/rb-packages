# net_arp_packet — Slice 3 Hardening Ledger

Package: `packages/net_arp_packet` (pkg-net-230)
Concept: `net_net_arp_packet`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. Every public API and every
existing test file is preserved. The package remains pure Redblue with no FFI,
native shims, external processes, placeholders, or TODOs.

## Canonical entry

- `src/net_arp_packet.rbl` is the canonical package entry; `package.json`
  `main` and `rb.toml` `main`/`entry` point at it.
- `src/net_arp_packet.rb` remains a byte-for-byte mirror for existing callers.
- The existing `modules/net_arp_packet.rb` symlink is unchanged.
- New tests use the canonical `.rbl` extension.

## Source changes

Slice 2 changes retained:

- Opcode-independent `_npa_is_arp_structure` detection.
- Structural Ethernet ARP/RARP unwrapping in `parse_arp`, with an
  outer-classic-ARP preference for ambiguous inputs.
- Opcode-independent ARP/RARP acceptance in `checksum_valid`, plus IPv4
  version-nibble validation.
- Total `is_gratuitous_arp` behaviour on malformed and non-IPv4 inputs.
- Fractional/negative padding and minimum-length rejection in
  `build_ethernet`.

Slice 3 additions:

- Added `NPA_WHITESPACE`, `NPA_MAX_RAW_TEXT`, and `NPA_MAX_TEXT` plus
  `_npa_is_whitespace` and `_npa_trim_ascii`. Text MAC and IPv4 parsing now
  trims only ASCII space, tab, carriage return, and line feed. Unicode
  whitespace (NBSP, U+2003, U+2028, U+2029, U+3000), zero-width spaces, and
  byte-order marks are no longer silently stripped and are rejected by the
  strict hexadecimal/digit scanners.
- Text MAC/IP inputs are bounded at 256 raw characters and 64 characters after
  trimming before any `split`, per-part scan, or per-character scan. Hostile
  oversized strings fail quickly.
- `_npa_hex_value` checks lowercase and uppercase ASCII hex sets explicitly
  instead of lowercasing an arbitrary character. Non-ASCII digit and hex
  lookalikes (fullwidth forms, Arabic-Indic digits, etc.) are rejected.
- `parse_arp` now unwraps complete Ethernet ARP/RARP frames from 14 payload
  bytes upward, so short non-classic frames (`hlen`/`plen` other than 6/4) are
  decoded instead of being mistaken for raw ARP headers. Classic raw ARP
  inputs retain their outer preference, and Ethernet padding is still reported
  separately.
- The two-argument `checksum_valid` rejects non-numeric, fractional, negative,
  or greater-than-65535 expected checksum values before comparison, returning
  `no` rather than performing a meaningless match.
- IPv4 checksum coverage now explicitly includes option-bearing headers
  (IHL greater than 5) in addition to the existing version/IHL/truncation
  rules.
- Added `NPA_MAX_FRAME_LENGTH` and a 65535-byte builder budget. Numeric padding,
  explicit padding bytes, and `min_length` now fail fast when they would exceed
  the budget, preventing hostile counts from causing unbounded allocation. The
  exact 65535-byte boundary remains buildable.
- No public signatures, return shapes, documented valid inputs, or existing
  tests were removed or weakened.

## Tests

- `tests/net_arp_packet_test.rb` — original 18-test suite, unchanged.
- `tests/net_arp_packet_test.rbl` — canonical 6-test nominal and edge/failure
  suite covering ARP/RARP round-trips, truncation and declared-length abuse,
  malformed containers, the 65535-byte builder budget and exact boundary,
  checksum operand forms, IPv4 options, and total gratuitous-ARP/text handling.
- `tests/net_arp_packet_hardening_test.rbl` — Slice 2 suite, 17 tests,
  unchanged.
- `tests/net_arp_packet_hardening2_test.rbl` — extra Slice 2 suite, 12 tests,
  unchanged.
- `tests/net_arp_packet_edge_hardening_test.rbl` — extra Slice 2 edge suite,
  8 tests, unchanged.
- `tests/net_arp_packet_slice4_hardening_test.rbl` — extra integral-float and
  malformed-frame suite, 8 tests, unchanged.
- `tests/net_arp_packet_slice3_hardening_test.rbl` — 18 new tests covering:
  - ASCII-only text trimming and rejection of Unicode whitespace, zero-width,
    BOM, embedded control, and non-ASCII digit/hex lookalikes;
  - raw/trimmed text bounds, empty and separator-only MAC text, and all MAC
    presentation forms;
  - IPv4 leading-zero normalization and range/format boundaries;
  - integral-float scalar builder fields and address-length boundaries of 1 and
    64 octets;
  - short non-classic ARP frames, including padded frames, unwrapped by
    `parse_arp`;
  - Ethernet size classification at 42, 43, 59, 60, 61, and 64 bytes;
  - empty/zero padding and minimum-length no-ops, explicit text padding, and
    non-truncation of already-long frames;
  - expected-checksum operand validation, trailing internet-checksum blocks,
    IPv4 option headers, corruption, and truncation;
  - gratuitous-ARP probes, zero/broadcast addresses, leading-zero text, and
    malformed records;
  - malformed byte containers for both parsers;
  - 300 deterministic single-byte mutation stress cases checking parser
    invariants, and 100 deterministic text/list build round-trips across all
    MAC presentation forms.
- `tests/net_arp_packet_spec_compliance_test.rbl` — 8 new specification and
  edge tests covering:
  - every documented `checksum_valid` record wrapper (`bytes`, `raw`, `wire`,
    `data`, `payload`), record-with-expected operands, and unclassifiable
    records returning `no`;
  - equivalence of the 4-, 5-, and 9-argument `build_arp` forms, including
    text-only positional input;
  - zero-payload 14-byte Ethernet frames, `undersized` classification, and a
    `nothing` ARP record;
  - the three-argument record-payload `build_ethernet` form;
  - explicit padding lists containing integral floats composed with
    `min_length`, and text padding bytes;
  - acceptance of ASCII space/tab/CR/LF trimming and rejection of vertical
    tab, form feed, and U+0085;
  - gratuitous-ARP alias records (`psrc`/`pdst`, long protocol-address names,
    partial records, invalid IP text, and byte-only records);
  - the exact 65535-byte padding budget boundary and one-byte-over failure for
    both `padding` and `min_length`.

## Verification

- `bash ops-core/verify.sh net_arp_packet target-repo`: exit 0 with eight test
  files passing (18 + 6 + 17 + 12 + 8 + 8 + 18 + 8 tests).
- `rb lint` on the source and new canonical test files: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## pkg-fix-331 — Nightly checksum-wrapper repairs

The nightly sweep flagged two `slice3 extra` assertions around
`checksum_valid`. Both are fixed in `src/net_arp_packet.rbl` and the mirrored
`src/net_arp_packet.rb`.

- Record byte wrappers are now detected by key presence (`_npa_has_key`), not
  by whether the value is `nothing`. A record that actually carries a
  `bytes`/`raw`/`wire`/`data`/`payload` key therefore rejects a non-byte
  container by raising, including an explicit `nothing`, `yes`, `{}`, or a
  number. Records with no wrapper key (for example `{other: good}`) still
  return `no`.
- An explicit `nothing` expected-checksum operand is total: after the normal
  ARP/IPv4/IPv6 and checksum-block checks, a short valid byte container is
  accepted because there is no expected value to compare. Fractional,
  negative, out-of-range, boolean, list, and record expected operands continue
  to return `no`.
- The specification-compliance suite previously asserted
  `{bytes: nothing}` returned `no`, which directly contradicted the extra
  hardening suite's requirement that the same record raise. The assertion was
  made stricter (a `try`/`catch` that requires the raise), not weakened, so the
  two suites now describe one consistent contract.

Verification after the repair:

- `bash ops-core/verify.sh net_arp_packet target-repo` — exit 0, 9 test files
  passing.
- `rb lint packages/net_arp_packet/src/net_arp_packet.rbl` — exit 0.


Follow-up hardening: a record's first present wrapper key (`bytes`, `raw`,
`wire`, `data`, `payload`) now determines the checksum byte container even when
its value is `nothing`. An invalid primary wrapper therefore raises instead of
silently falling through to a later valid alias; the totality regression suite
covers this precedence and `ops-core/verify.sh net_arp_packet` remains exit 0
with 10 test files passing.

The builder and byte-copy helpers now grow output lists with `append` instead
of functional `push`. This removes quadratic list copying for the exact
65535-byte frame-budget boundary cases, which otherwise stalled the edge and
spec verification suites. No public behaviour changed; the `.rbl` source and
its `.rb` mirror stay byte-for-byte identical.

## pkg-fix-331 — Regression pin and wrapper helper

The nightly `slice3 extra` checksum assertions are pinned by
`tests/net_arp_packet_checksum_nightly_regression_test.rbl`. It exercises every
wrapper alias (`bytes`, `raw`, `wire`, `data`, `payload`) with non-byte
containers that must raise, the full expected-operand type matrix, wrapper
precedence over ARP-shaped shortcuts, and expected-operand totality for every
alias.

The record-wrapper scan is factored into `_npa_checksum_wrapper`, which returns
an explicit key-presence marker so a wrapper value of `nothing` is still
rejected by raising instead of falling through to a later alias or returning
`no`. Behaviour is otherwise unchanged, and `src/net_arp_packet.rb` remains a
byte-for-byte mirror of the canonical `.rbl` source.

Verification:

- `bash ops-core/verify.sh net_arp_packet .` — exit 0, 13 test files passing.
- `rb lint packages/net_arp_packet/src/net_arp_packet.rbl` and the new test
  file — exit 0, no warnings.

## pkg-fix-331 — Finite whole-number guard

`_npa_whole` now rejects non-finite numeric operands by checking `value is not
value` and `value - value is not 0` before applying `math.floor`. This keeps
checksum expected operands, padding counts, and minimum lengths total even if a
hostile caller supplies an infinity or NaN through a supported numeric path.
Finite integers and integral floats behave exactly as before.

The new `tests/net_arp_packet_pkg_fix_331_test.rbl` pins invalid wrapper
containers for every alias, expected-operand totals at numeric boundaries, and
primary-alias precedence. The `.rbl` source and `.rb` mirror remain
byte-for-byte identical.

Verification:

- `bash ops-core/verify.sh net_arp_packet target-repo` — exit 0, 15 test files
  passing.
- `rb lint` on the source and new test file — exit 0, no warnings.

## pkg-fix-331 — Byte-element finiteness and container edges

`_npa_is_byte` now mirrors `_npa_whole` and rejects non-finite numeric byte
elements (NaN and infinities) before `math.floor`. Finite whole numbers in
0..255 behave exactly as before, and invalid record wrappers still raise
through `_npa_bytes`.

`tests/net_arp_packet_checksum_container_edges_test.rbl` adds six tests for
text and list containers across all aliases, out-of-range element rejection,
empty containers, wrapper precedence over ARP-shaped shortcuts, expected
operand boundaries, and bare ARP records without a wrapper key. The `.rbl`
source and `.rb` mirror remain byte-for-byte identical.

Verification:

- `bash ops-core/verify.sh net_arp_packet target-repo` — exit 0, 16 test files
  passing.
- `rb lint` on the source and new test file — exit 0, no warnings.

## pkg-fix-331 — Numeric expected-checksum identity

`_npa_checksum_matches` now compares the computed checksum with the validated
expected operand by numeric subtraction (`actual - expected is 0`), so integral
float expected values match whole-data and trailing stored-checksum checks
without relying on cross-type identity. Invalid expected operands are still
rejected by `_npa_checksum_expected_ok` before any comparison.

`tests/net_arp_packet_pkg_fix_331_checksum_identity_test.rbl` pins integral
float expected operands across every wrapper alias for both checksum paths and
confirms an invalid primary wrapper still raises before a later valid alias or
the expected operand is considered. The `.rbl` source and `.rb` mirror remain
byte-for-byte identical.

Verification:

- `bash ops-core/verify.sh net_arp_packet target-repo` — exit 0, 17 test files
  passing.
- `rb lint` on the source and new test file — exit 0, no warnings.
