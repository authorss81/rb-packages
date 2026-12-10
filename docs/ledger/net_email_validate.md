# net_email_validate — Slice 2 Hardening Ledger

Package: `packages/net_email_validate` (pkg-net-185)
Concept: `net_net_email_validate`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All earlier public APIs
(`is_email`, `normalize_email`, `split_email`, `local_part_valid`,
`domain_part_valid`) and every earlier test are preserved unchanged. The
package remains pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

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
- `bash ops-core/verify.sh net_email_validate target-repo`: exit 0,
  `[PASS] Package 'net_email_validate' passed delta verification (5 test file(s)).`
- `rb lint src/net_email_validate.rbl`, `rb lint src/net_email_validate.rb`, and
  `rb lint tests/net_email_validate_test.rbl`,
  `rb lint tests/net_email_validate_slice2_hardening_test.rbl`,
  `rb lint tests/net_email_validate_slice2_spec_test.rbl`, and
  `rb lint tests/net_email_validate_slice2_stress_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
