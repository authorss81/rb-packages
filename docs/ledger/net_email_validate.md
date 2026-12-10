# net_email_validate — Slice 2 Hardening Ledger

Package: `packages/net_email_validate` (pkg-net-185)
Concept: `net_net_email_validate`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All earlier public APIs
(`is_email`, `normalize_email`, `split_email`, `local_part_valid`,
`domain_part_valid`) and every earlier test are preserved unchanged. The
package remains pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Slice 2 residual hardening record

Residual run: `ops-core/verify.sh net_email_validate` already passed before
this slice, so every existing API, source path, and test suite was preserved.
This slice adds defense-in-depth work boundaries, synchronizes the bundled
module copy, and pins additional boundary behavior. Version bumped to `0.2.1`.

`src/net_email_validate.rbl` (mirrored into `src/net_email_validate.rb` and
`modules/net_email_validate.rb`):

- `domain_part_valid` now checks the 253-octet domain limit before walking the
  ASCII scan. Any longer domain was already invalid, so accepted inputs are
  unchanged; this keeps a pathological multi-megabyte domain from forcing an
  unnecessary full scan.
- The bundled `modules/net_email_validate.rb` was stale relative to the
  canonical Slice 2 source. It is now byte-identical to both canonical source
  files, so `import net_email_validate` sees the same hardened behavior whether
  `.rbl` or `.rb` is resolved.

`tests/net_email_validate_slice2_residual_test.rbl` (7 tests) adds:

- Every RFC 5322 `atext` character accepted as a one-character dot-atom and at
  both local-part boundaries, including the corresponding full addresses.
- Exact 63/64-octet DNS label edges with leading/trailing hyphen rejection,
  legal interior hyphens, and an exhaustive single-character/trailing-character
  ASCII sweep.
- A quoted-pair of every printable ASCII byte (`0x20..0x7E`) accepted inside a
  quoted local part, including escaped quote and escaped backslash.
- Escaped C0 controls (`0x00..0x1F`) and DEL rejected inside quoted pairs.
- Oversized local and domain helper inputs (70,000 characters) rejected without
  deep scanning, including quoted and hyphen-prefixed variants.
- The inclusive 65,536-character raw-input bound for `is_email`,
  `normalize_email`, and `split_email`, with the 65,537-character case rejected.
- Local-part case preservation during normalization for dot-atom, quoted, and
  space-padded forms.

Residual verification:

- `rb test tests/net_email_validate_slice2_residual_test.rbl`: 7/7 passing,
  exit 0.
- Full package via `bash ops-core/verify.sh net_email_validate`: 14/14
  hardening, 7/7 residual, 9/9 specification, 5/5 stress, 3/3 smoke, and 19/19
  original tests passing, exit 0.
- `rb lint` on both source files, the synced module copy, and the residual test
  file: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Layout changes

- Added canonical `src/net_email_validate.rbl`. The original
  `src/net_email_validate.rb` remains in place and is kept byte-compatible with
  the canonical module.
- Added `modules/net_email_validate.rbl` and repository-level
  `modules/net_email_validate.rbl` / `modules/net_email_validate.rb` links so
  `import net_email_validate` resolves from both the package root and the
  workspace root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/net_email_validate.rbl`, concept id `net_net_email_validate`, and
  upstream attribution metadata.

## Slice 2 source changes

`src/net_email_validate.rbl` (mirrored into `src/net_email_validate.rb`):

- Added named limit constants `NE_MAX_LOCAL_OCTETS` (64),
  `NE_MAX_DOMAIN_OCTETS` (253), `NE_MAX_LABEL_OCTETS` (63),
  `NE_MAX_ADDRESS_OCTETS` (254), and `NE_MAX_RAW_INPUT_CHARS` (65536). The
  local, label, domain, and address checks now route through these constants,
  replacing duplicated magic numbers without changing accepted valid inputs.
- `is_email` and `split_email` reject raw text longer than
  `NE_MAX_RAW_INPUT_CHARS` before repeated scanning. This bounds work on
  multi-megabyte inputs while leaving any legal address and ordinary ASCII
  padding accepted. `split_email` remains the documented permissive structural
  helper; only the pathological raw-size guard changed.
- No public signatures, return shapes, or documented valid inputs were removed
  or altered.

## Slice 2 tests

Original `tests/net_email_validate_test.rb` (19 tests) is untouched and still
passes.

New canonical `tests/net_email_validate_test.rbl` (3 tests) provides a compact
nominal + edge/failure smoke suite in `.rbl` form.

New `tests/net_email_validate_slice2_hardening_test.rbl` (14 tests) adds:

- Uniform non-text rejection (`0`, `1`, `-1`, `3.5`, booleans, `nothing`,
  lists, and records) across every public API.
- Empty and whitespace-only rejection across ASCII whitespace, NBSP, OGHAM
  space, Mongolian vowel separator, EN/EM spaces, line/paragraph separators,
  NNBSP, medium mathematical space, ideographic space, BOM, zero-width, joiner,
  and word-joiner characters.
- A complete C0 (`U+0000..U+001F`) sweep at the local start/middle, domain
  middle, and address edges; DEL; and a complete C1 (`U+0080..U+009F`) sweep
  constructed from explicit UTF-8 2-byte encodings.
- Unicode separator and format characters rejected at both edges and inside the
  local and domain parts, including normalization rejection.
- Exhaustive printable ASCII sweeps: every byte `0x21..0x7E` is checked as a
  dot-atom local character and as a DNS label character, pinning exact
  atext/LDH acceptance; every byte `0x20..0x7E` is checked inside a quoted
  local part.
- Quoted-pair boundary cases: escaped quote, escaped backslash, doubled
  backslash, trailing escaped quote, lone trailing backslash, and an unclosed
  quoted string.
- Exact quoted-local and domain-total limits, including a 64-octet quoted local
  and 253/254-octet domain totals.
- Unbalanced quotes, doubled separators, multiple `@` outside quotes, and
  quoted `@` separator ambiguity, plus structural `split_email` equality for
  escaped quoted separators.
- Normalization idempotence and local-part case preservation across ASCII,
  quoted, subdomain, and single-label addresses.
- Display names, angle brackets, comments, comma lists, `mailto:`, address
  literals, IPv6 literals, statements, path suffixes, percent signs, and
  underscores rejected.

New `tests/net_email_validate_slice2_spec_test.rbl` (9 tests) adds:

- The full RFC 5322 `atext` alphabet accepted one character at a time in a
  dot-atom, with leading/trailing/consecutive dots and reserved separators
  rejected.
- Exact RFC 5321 local-part and mailbox path boundaries (64/65 octets and
  254/255 octets), including normalization of the accepted boundary.
- Exact RFC 1035 label and domain boundaries (63/64 and 253/254 octets).
- LDH hostname rules: single-label names, numeric labels, uppercase labels,
  A-labels, interior hyphens, and rejection of empty labels, edge hyphens,
  underscores, spaces, brackets, and leading/trailing/doubled dots.
- Quoted-string escaping rules and rejection of empty, unclosed, bare-quote,
  incomplete-pair, and non-ASCII quoted content.
- `split_email` selecting the last `@` outside a quoted local part across
  plain, doubled, quoted, escaped, and multi-`@` forms.
- Normalization trimming ASCII padding and lowercasing only the domain.
- Out-of-scope forms (display names, comments, address literals, IDNs) and
  non-space padding rejected.

New `tests/net_email_validate_slice2_stress_test.rbl` (5 tests) adds:

- A 70,000-character address rejected before deep scanning by `is_email`,
  `split_email`, and `normalize_email`, plus oversized local/domain helper
  rejection.
- 1,000 spaces of padding on each side of a valid address still accepted and
  normalized, while 70,000 spaces on either side are rejected by the raw bound.
- A 127-label, exactly 253-octet domain accepted; 255-octet and 1,000-label
  domains rejected by every relevant API.
- 1,000-character local parts, labels, and quoted locals rejected.
- 1,000 consecutive dots and 1,000 consecutive `@` characters rejected by
  validation while `split_email` still returns the last structural separator.

## Slice 2 verification

- `rb test tests/net_email_validate_test.rb`: 19/19 passing, exit 0 (original
  suite unchanged).
- `rb test tests/net_email_validate_test.rbl`: 3/3 passing, exit 0.
- `rb test tests/net_email_validate_slice2_hardening_test.rbl`: 14/14 passing,
  exit 0.
- `rb test tests/net_email_validate_slice2_spec_test.rbl`: 9/9 passing, exit 0.
- `rb test tests/net_email_validate_slice2_stress_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/net_email_validate_slice2_residual_test.rbl`: 7/7 passing, exit 0.

## Current run (2026-12-10)
- Ran each `packages/net_email_validate/tests/*.(rb|rbl)` via `rb test ...`: all passed (57 tests total across the 6 files). No source/tests deleted; all existing APIs preserved.
- Attempted `bash ops-core/verify.sh net_email_validate` (and variants): `ops-core/verify.sh` not found in this repo/workspace. `[BLOCKED_BY_CORE]` cannot run the required `ops-core/verify.sh net_email_validate` gate here; logged per instructions (did not edit shared OUT_OF_SCOPE_FINDINGS_LEDGER.md).

No `[BLOCKED_BY_CORE]` from compiler/stdlib encountered; only missing `ops-core/verify.sh` blocks the exact acceptance command.
