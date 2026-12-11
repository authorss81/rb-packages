# net_arp_packet — Slice 2 Hardening Ledger

Package: `packages/net_arp_packet` (pkg-net-228)
Concept: `net_net_arp_packet`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All original public APIs and all
18 original tests are preserved unchanged. The package remains pure Redblue
with no FFI, native shims, external processes, placeholders, or TODOs.

## Canonical `.rbl` entry

- `src/net_arp_packet.rbl` is now the canonical package entry; `package.json`
  `main` and `rb.toml` `main`/`entry` point at it.
- `src/net_arp_packet.rb` is preserved as a byte-for-byte mirror for existing
  callers.
- `modules/net_arp_packet.rbl` resolves to the canonical source, and the
  existing `modules/net_arp_packet.rb` symlink is unchanged.

## Source changes

`src/net_arp_packet.rb` (mirrored to `src/net_arp_packet.rbl`):

- Added `_npa_is_arp_structure`, an opcode-independent structural check for a
  fixed 8-byte ARP header plus declared hardware/protocol address fields.
  `_npa_looks_like_arp_packet` now layers its classic `1..4` opcode heuristic on
  top of that check.
- `parse_arp` now prefers unwrapping a complete Ethernet frame when the
  EtherType at bytes 12..13 is ARP (`0x0806`) or RARP (`0x8035`) and the inner
  payload is structurally ARP. This fixes frames whose ARP opcode is outside
  the classic range (for example `5` or `65535`) being parsed as Ethernet
  header fields, and keeps padded-frame detection and `padding_length`
  reporting correct. To avoid a rare ambiguity regression, an input that is
  itself a classic Ethernet/IPv4 ARP packet (`htype` 1, `ptype` 2048) is still
  parsed as a raw ARP packet even when its trailing bytes would also form a
  frame-shaped view.
- `checksum_valid` now accepts structurally valid ARP/RARP packets even when
  the opcode is outside `1..4`, matching the documented rule that ARP has no
  checksum field. IPv4 payload validation additionally requires the header
  version nibble to be `4` before checking IHL and the Internet checksum.
- `is_gratuitous_arp` wraps Ethernet frame parsing in `try`/`catch` and returns
  `no` for malformed frames instead of propagating a package error. Both the
  record/list path and the two-argument path require real 4-octet IPv4 values
  before comparing sender and target addresses, so short or non-IPv4 lists no
  longer compare equal by accident.
- `build_ethernet` now rejects fractional or negative numeric `padding` counts
  and fractional or negative `min_length`/`pad_to` values. Previously a
  fractional pad count silently produced `ceil` zero bytes and negative values
  were accepted without effect.
- The opcode-independent structure helpers validate list types and byte ranges
  before indexing, so hostile direct calls fail cleanly rather than reaching
  arithmetic with non-byte values.

No public signatures, return shapes, or documented valid inputs were removed.

## Tests

- `tests/net_arp_packet_test.rb` — original 18-test suite, unchanged.
- `tests/net_arp_packet_hardening_test.rbl` — 17 new tests covering:
  - non-classic ARP hardware/protocol address lengths (8/4 and 6/16);
  - trailing ARP padding and padded known/unknown-opcode Ethernet frames;
  - every truncated prefix of a 28-byte ARP packet and a 14-byte Ethernet
    header;
  - short ARP payloads and non-Ethernet `hlen`/`plen` inside frames;
  - builder validation for opcodes, field types, MAC/IP ranges, and missing
    addresses;
  - fractional/negative padding and minimum-length rejection, explicit pad
    bytes, `pad: yes`, numeric `pad`, and record aliases;
  - MAC separator variants and malformed MAC/IP text;
  - ARP opcode-independent checksum validity, IPv4 version/IHL/truncation
    checks, and two-argument checksum forms;
  - malformed and non-IPv4 gratuitous-ARP inputs returning `no`;
  - ARP/RARP/IPv4/IPv6/unknown EtherType dispatch;
  - zero and maximum big-endian field round-trips;
  - 200 deterministic pseudo-random ARP and padded Ethernet round-trips across
    frame lengths 42, 60, 64, 100, 200, 500, and 1518 bytes.

`ops-core/verify.sh net_arp_packet` passes with both test files.

## Core blockers

None. No `[BLOCKED_BY_CORE]` entries are required for this package.
