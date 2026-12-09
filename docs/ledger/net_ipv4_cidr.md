# net_ipv4_cidr — Slice 3 Hardening Ledger

Package: `packages/net_ipv4_cidr` (pkg-net.protocols.ipv4-152)
Concept: `net.protocols.ipv4_cidr`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 27 original tests and every public
API are preserved unchanged. The package remains pure Redblue with no FFI,
native shims, external processes, or placeholder markers.

## Source changes

`src/net_ipv4_cidr.rb` (mirrored through the `modules/net_ipv4_cidr.rb`
symlink):

- Added `NCID_WHITESPACE`, `NCID_MAX_RAW_TEXT`, `NCID_MAX_TEXT`, and
  `NCID_MAX_PREFIX_TEXT` constants plus `ncid_is_whitespace` and
  `ncid_trim_ascii` helpers.
- Text boundaries now trim only ASCII space, tab, carriage return, and line
  feed. Unicode whitespace such as NBSP, U+2028, and U+3000 is no longer
  silently stripped; it reaches the strict dotted-quad and prefix parsers and
  is rejected. Existing acceptance of ASCII-padded input is unchanged.
- Added early input bounds: 256 raw characters before trimming and 64
  characters after trimming for address/CIDR text, and 64 raw characters for
  prefix text. Oversized input is rejected before `split`, per-character
  scanning, or record-field resolution, preventing pathological core step-budget
  consumption.
- Explicit prefixes must now agree with embedded CIDR suffixes for text
  inputs. `parse_ip("1.2.3.4/24", 24)` succeeds, while
  `parse_ip("1.2.3.4/24", 8)` returns `nothing`. `parse_cidr` follows the same
  rule and accepts matching embedded text, including netmask and hostmask
  forms, instead of rejecting the value outright.
- Fixed a record inconsistency: when a record supplies both an `ip`/`address`
  field containing CIDR text and an explicit `prefix`, the value is now
  resolved with the same embedded-prefix agreement rule. Previously the CIDR
  text in the address field was rejected even when the prefixes matched.
- `parse_ip` now unwraps record forms (including nested records) before applying
  the explicit-prefix agreement rule. `parse_ip({ip: "1.2.3.4/24"}, 16)` returns
  `nothing` instead of silently ignoring the mismatch, while matching prefixes,
  netmask/hostmask suffixes, and plain records behave as before.
- `parse_cidr` (through `ncid_resolve_cidr`) now applies the same rule when a
  record and a separate explicit prefix argument are supplied. A record whose
  `ip`/`address` field carries CIDR text, including nested record forms and
  netmask/hostmask suffixes, must agree with the argument. For example,
  `parse_cidr({ip: "1.2.3.4/24"}, 24)` returns a `/24` block while
  `parse_cidr({ip: "1.2.3.4/24"}, 16)` returns `nothing`. Records with a plain
  address and an explicit argument still build using that argument, so the
  `network_addr`, `broadcast_addr`, `cidr_to_text`, `is_valid_cidr`, and
  `contains` helpers gain the same consistency without changing their shapes.
- Extended the explicit-prefix agreement rule to every prefix-carrying input
  shape: record `prefix`/`prefix_len`/`prefix_length`/`bits` fields, nested
  records, and two-element `[address, prefix]` list forms. A mismatched or
  malformed embedded prefix now returns `nothing` instead of being silently
  overridden by the argument. `parse_ip` applies the same record-prefix check.
- Records that expose only a `cidr` text field (for example
  `{cidr: "192.0.2.5/30"}`) are now accepted by `parse_cidr`, `parse_ip`, and
  the helpers derived from them, so block records without a separate `ip`
  field round-trip cleanly.

No public signatures, return shapes, or documented valid inputs were removed.

## Tests

`tests/net_ipv4_cidr_test.rb`:

- Existing tests are unchanged and passing.
- 13 new tests:
  - ASCII-only boundary trimming with Unicode whitespace rejection;
  - explicit prefix versus embedded CIDR/netmask/hostmask agreement;
  - record forms (including nested records) honoring explicit-prefix agreement;
  - oversized raw, trimmed, and prefix text rejection with a padded in-budget
    acceptance case;
  - malformed dotted-quad, sign, exponent, hex, separator, repeated-slash,
    leading-zero, non-contiguous-mask, and spaced-prefix forms;
  - record and container field validation, nested records, list arity, and
    record CIDR agreement;
  - extreme low/high addresses across all 32 prefix lengths, including the
    `/1`, `/8`, and `/16` split points and netmask/hostmask arithmetic;
  - a malformed-value matrix exercising every public helper, including both
    containment arguments;
  - universal, nested, boundary, explicit-prefix, list-form, and universal
    `/0` containment cases;
  - 800 deterministic generated address/prefix round trips checking network,
    broadcast, mask, hostmask, CIDR text, integer/octet variants, and membership
    invariants;
  - 400 deterministic adversarial-text fuzz cases over digits, dots, slashes,
    signs, spaces, letters, and colons, asserting that helpers return
    `nothing`/`no` or well-formed results without raising;
  - record plus explicit-prefix agreement for `parse_cidr` and its derived
    helpers, covering matching and mismatched CIDR/netmask/hostmask suffixes,
    nested records, plain addresses, octet lists, invalid prefixes, and
    missing address fields;
  - explicit-prefix agreement for record prefix fields, nested records,
    two-element list forms, `cidr`-only records, and the derived `parse_ip`,
    `network_addr`, `cidr_to_text`, and `contains` helpers.

## Verification

- `rb test packages/net_ipv4_cidr/tests/net_ipv4_cidr_test.rb`: 40/40 passing,
  exit 0.
- `bash ops-core/verify.sh net_ipv4_cidr target-repo`: exit 0,
  `[PASS] Package 'net_ipv4_cidr' passed delta verification (1 test file(s)).`
- `rb lint src/net_ipv4_cidr.rb` and `rb lint tests/net_ipv4_cidr_test.rb`:
  exit 0 with no warnings.
- `rb format --check` reports that the file would be reformatted both before
  and after this slice because this checkout's formatter removes blank lines
  from the pre-existing files; formatting was intentionally not swept through
  the package to keep the historical diff minimal.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Documented ambiguity (non-blocking)

`mask_to_prefix` accepts either a netmask or a hostmask. The all-ones hostmask
`255.255.255.255` is also the `/32` netmask, and `0.0.0.0` is both the `/0`
netmask and the `/32` hostmask. Netmask interpretation wins: the former returns
`32` and the latter returns `0`. Hostmask round trips therefore hold for
prefixes `1` through `31`; the `/0` and `/32` endpoints are covered explicitly
in the new tests.
