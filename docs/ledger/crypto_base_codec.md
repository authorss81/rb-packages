# crypto_base_codec — Slice 3 Hardening Ledger

Package: `packages/crypto_base_codec` (pkg-crypto.primitives.base-142)
Concept: `crypto.primitives.base_codec`
Scope: Slice 3 hardening (edge cases, malformed inputs, spec compliance, and
stress coverage). The existing public API, manifest, README contract, and all 37
original tests are preserved unchanged. The source was extended in
backwards-compatible ways and separate hardening/stress test files were added.

## Changes

Source (`src/crypto_base_codec.rb`, mirrored through the existing
`modules/crypto_base_codec.rb` symlink):

- `encode_hex` now accepts `no` and the string aliases `"true"`, `"false"`,
  `"on"`, and `"off"` in addition to the existing `yes`/`no` and
  `"upper"`/`"lower"` spellings. Previously a boolean `no` style raised even
  though `yes` selected uppercase. All existing style behavior is unchanged.
- The padding option accepts the additional aliases `"on"` for padded output
  and `"off"`, `"none"`, `"nopadding"`, and `"without"` for unpadded output.
  Existing aliases and the default padding per codec are unchanged.
- Decoder padding validation now also requires the padded body length to be a
  whole number of symbol groups and the padding count to be smaller than a
  group. This is redundant with the existing exact-padding and trailing-bit
  checks for well-formed input, but it makes overlong and structurally
  impossible padding fail earlier with the package-prefixed error instead of
  relying on a later length check.
- Added `is_valid_base64url`, `is_valid_base64`, `is_valid_base32`, and
  `is_valid_base32hex` aliases for the existing short validators. No existing
  function names, signatures, return shapes, alphabets, or valid-input
  behavior were changed.

## Tests

Existing `tests/crypto_base_codec_test.rb` (37 tests) is untouched and still
passes.

New canonical `tests/crypto_base_codec_test.rbl` (7 tests) gives the nominal
RFC 4648 surface plus compact empty-input, malformed-padding, foreign-alphabet,
non-text, malformed-byte-list, output-mode, alias, and validator assertions.

New `tests/crypto_base_codec_hardening_test.rbl` (22 tests):

- Full RFC 4648 Base64, Base64url, Base32, and Base32hex vectors, with both
  padded and unpadded output, and padded/unpadded decoding.
- Exact and terminal padding for every codec: short, overlong, misplaced,
  padding-only, and padding-followed-by-data inputs.
- Non-canonical trailing bits for Base64, Base64url, Base32, and Base32hex.
- Whitespace, tab, CR, LF, NUL, and control-character rejection across all
  decoders and validators.
- Non-text decoder inputs and malformed encoder containers/byte lists,
  including negative, fractional, out-of-range, string, boolean, `nothing`,
  list, and record values, plus valid `0` and `255` boundaries.
- Hex style aliases and rejection; padding-option aliases and rejection;
  output-mode aliases and rejection.
- All 256 single-byte values through every codec and padding mode, plus a
  256-byte hex fixture checked at both ends.
- UTF-8 text round trips (`café`, `€`, `😀`) and invalid UTF-8 byte sequences
  classified as byte lists, including lone continuation bytes, overlong forms,
  surrogate encodings, and values above `U+10FFFF`.
- Validator totality for non-text values and foreign-alphabet rejection.
- Empty input across every codec and output mode.
- Base64 and Base64url distinct-alphabet checks (`+`/`/` versus `-`/`_`).

New `tests/crypto_base_codec_stress_test.rbl` (4 tests):

- An 8 KiB deterministic payload through hex, Base64, Base64url, Base32, and
  Base32hex in padded and unpadded modes, including validator checks and
  padding/length invariants.
- Long zero runs (1200 symbols) decoded to the expected 900/750/750/1200 byte
  counts with zero first and last bytes.
- 3000-byte all-zero and all-`0xFF` payloads checked against their canonical
  long-run encodings for every codec.
- Long malformed inputs (extra padding, extra data, foreign characters,
  leading whitespace, trailing newline) rejected by both decoders and
  validators.

## Verification

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_test.rb
rb test packages/crypto_base_codec/tests/crypto_base_codec_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_hardening_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_stress_test.rbl
ops-core/verify.sh crypto_base_codec "$PWD/target-repo"
```

Result: 70 tests total (37 existing + 7 canonical `.rbl` + 22 hardening + 4
stress), all passing; delta verification exits 0. No `[BLOCKED_BY_CORE]` items
were encountered.

## Attribution

RFC 4648 alphabets, padding rules, and vectors remain the specification source.
API shape continues to follow Go `encoding/base64` and `encoding/base32`
(BSD-3-Clause), Python `base64` (PSF-2.0), and the Rust `base64` crate
(MIT/Apache-2.0) as recorded in `rb.toml`. The implementation remains original
pure Redblue with no FFI shims and no placeholders.
