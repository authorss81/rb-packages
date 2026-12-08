# crypto_otp_frame — Slice 3 Hardening Ledger

Package: `packages/crypto_otp_frame` (pkg-crypto.primitives.totp-143)
Concept: `crypto.primitives.totp_hotp`
Scope: Slice 3 hardening (edge cases, malformed inputs, spec compliance, and
stress coverage). The existing public API, manifest, README contract, and all 43
original tests are preserved unchanged. The source was extended in
backwards-compatible ways and a separate hardening test file was added.

## Changes

Source (`src/crypto_otp_frame.rb`, mirrored through the
`modules/crypto_otp_frame.rb` symlink):

- Added a shared ignorable-separator helper that treats space, hyphen, tab,
  carriage return, and line feed as presentation separators while keeping `=`
  reserved for base32 padding. It is used by base32 decoding, numeric code
  formatting, verification-code normalization, and the verification code-list
  branch. This makes copied/pasted secrets and codes containing tabs or line
  breaks work instead of failing or silently mismatching.
- Hex secrets (`hex:` / `HEX:` prefix, case-insensitive) are now validated
  before `hex.decode`: empty payloads, odd digit counts, embedded separators,
  and non-hexadecimal characters raise a package-prefixed failure instead of a
  lower-level decode error. Valid upper- and lower-case hex is unchanged.
- Counter safe-integer enforcement moved into `_of_require_counter`. Every
  public path that accepts a counter, step, or `t0` now rejects values above
  `9007199254740991`, and `counter_steps` validates its computed result before
  returning it. This removes the previous inconsistency where `hotp` rejected
  unsafe counters while verification silently treated them as an out-of-range
  miss. The redundant check in `_of_counter_bytes` was removed.
- `otpauth_uri` validates that `type`/`kind` options are text before trimming
  and lowercasing, producing an explicit `otpauth type must be text` failure.
- `parse_period` validates that a `{query: ...}` record field is text before
  splitting it, producing an explicit `period query must be text` failure.

No public function names, signatures, aliases, return shapes, URI layout, or
valid-input behavior were changed.

## Tests

Existing `tests/crypto_otp_frame_test.rb` (43 tests) is untouched and still
passes.

New `tests/crypto_otp_frame_hardening_test.rb` (15 tests):

- SHA-1 independent block-boundary vectors for 18 message lengths spanning 0,
  1, 3, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 255, 256, and 257
  bytes (reference constants generated with Python `hashlib`; not a runtime
  dependency).
- HMAC-SHA1 RFC 2202 known answers plus ten binary key-boundary cases at 0, 1,
  20, 63, 64, 65, 80, 127, 128, and 129 bytes, exercising short keys, block-size
  keys, and keys longer than the SHA-1 block.
- Base32 round-trip for every single byte value 0–255 and a mixed 256-byte
  sequence, including lowercase, spaces, hyphens, tabs, CR, LF, and canonical
  padding.
- Base32 rejection for invalid alphabet characters, invalid length remainders,
  internal/incorrect/overlong padding, padding-only inputs, and non-zero
  trailing bits.
- Separator tolerance for `format_code`, `verify_window`, base32 secrets, and
  `otpauth_uri` secrets.
- Strict hex secret validation for empty, odd-length, separated, and non-hex
  payloads, with valid upper/lower-case hex still accepted.
- HOTP sequence stress over counters 0–20: every exact counter verifies with
  offset 0 and both adjacent counters are rejected.
- TOTP stress across 6 timestamps and 4 periods (15, 30, 60, 3600), checking
  generated codes against the computed counter and rejecting off-step codes.
- `verify_window_detail` offset detection for every offset from -5 through +5
  around a base counter, plus rejection just outside the window.
- `otpauth_uri` round-trip across 6 special-character accounts, 4 issuers
  (including an empty issuer), and 7 periods, plus HOTP URI canonical output.
- Malformed `otpauth_uri`, `parse_period`, and argument-type failures.
- `format_code` coverage for every supported digit count 1–10 and the 10-digit
  maximum value.
- `dynamic_truncate` digit-count bounds for 1–10 plus minimal-digest edge cases.
- Safe-integer boundaries: maximum counter generation/verification, rejection of
  maximum + 1, and the `format_code` safe-integer limit.
- Malformed argument types and empty values (`yes` as counter/digits/algorithm,
  `nothing` secrets, empty digests, invalid periods) raise catchable failures.

## Verification

```sh
ops-core/verify.sh crypto_otp_frame "$PWD/target-repo"
```

Result: `[PASS] Package 'crypto_otp_frame' passed delta verification (2 test
file(s))`, 58 tests total (43 existing + 15 hardening), exit 0.

No `[BLOCKED_BY_CORE]` items were encountered.
