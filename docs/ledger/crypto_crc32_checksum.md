# crypto_crc32_checksum — Slice 2 Hardening Ledger

Package: `packages/crypto_crc32_checksum` (pkg-crypto-129)
Concept: `crypto_crypto_crc32_checksum`
Scope: create the pure-Redblue CRC-32 checksum package and harden it with
edge-case handling, malformed-input rejection, spec vectors, and bounded stress
tests. No pre-existing package source or tests were present to preserve; the
dangling `modules/crypto_crc32_checksum.rb` symlink now resolves to the new
source file.

## Public API

Source: `src/crypto_crc32_checksum.rb` (mirrored through
`modules/crypto_crc32_checksum.rb` and
`packages/crypto_crc32_checksum/modules/crypto_crc32_checksum.rb`).

- `crc32_ieee(data, initial)` / `crc32_bytes(data, initial)` — CRC-32 IEEE
  802.3 one-shot, optional finalized running checksum.
- `crc32_castagnoli(data, initial)` — CRC-32C Castagnoli one-shot.
- `crc32_update(...)` — streaming update accepting `(checksum, data)`,
  `(data, checksum)`, `(data)`, `(nothing, data)`, or an explicit state record,
  with an optional algorithm argument.
- `crc32_init(algorithm)` / `crc32_final(state)` — explicit streaming state.
- `crc32_hex(data, option, extra)` — eight lowercase hex digits; accepts
  algorithm and uppercase style in either optional text position.
- `crc32_verify(data, expected, algorithm)` — CRC verifier with numeric,
  decimal-text, hexadecimal, and `0x` expectations and argument-order
  normalization.
- `verify_checksum(data, expected, algorithm)` — dispatches across CRC-32,
  CRC-32C, Adler-32, and FNV-1a 64.
- `adler32(data)` — Adler-32.
- `fnv1a_64(data)` / `fnv1a_64_hex(data)` — exact 64-bit FNV-1a.

## Hardening

- Explicit public export list; all helpers remain module-private.
- 32,768-byte per-call input cap checked before text conversion and before list
  scanning. Over-limit inputs raise the package-prefixed catchable error
  instead of reaching the VM step budget. Character length is checked before
  conversion; UTF-8 text is converted before the encoded byte length is
  checked.
- Byte lists accept whole numbers and whole `decimal` values in `0..255`;
  negative, fractional, non-numeric, and out-of-range values are refused.
- Unknown-algorithm errors never echo caller-supplied text, and over-long
  algorithm names are rejected before matching.
- Bare all-digit expected text is parsed as decimal only; text containing
  `a`-`f` is hexadecimal; `0x` forces hexadecimal. Leading zeros are stripped
  before numeric range and width caps.
- Streaming state `length` values are capped at `9007199254740991` (2^53 - 1).
- An algorithm override that changes the algorithm on a non-empty state is
  rejected, preventing finalized values from being relabelled or mixed.
- CRC parameters and catalogue aliases are matched case-insensitively.
- All arithmetic stays in exact integer range below 2^32; XOR is implemented
  arithmetically because Redblue exposes no bitwise operators.

## Tests

- `tests/crypto_crc32_checksum_test.rb` — 33 tests: IEEE and Castagnoli check
  values, empty input, UTF-8 and byte-list input, every streaming split
  boundary, explicit state, verification forms, Adler-32, FNV-1a 64, RFC 3720
  and standard 32-byte block vectors, catalogue aliases, malformed data, and
  unsigned-range boundaries.
- `tests/crypto_crc32_checksum_hardening_test.rb` — 16 tests: ambiguous
  expected-text parsing, explicit `0x` hexadecimal, leading-zero widths,
  malformed expected values, malformed state records and lengths, decimal byte
  values, state algorithm overrides, safe-integer length cap, `crc32_hex`
  argument order, sanitized errors, over-long algorithm names, and malformed
  FNV expectations.
- `tests/crypto_crc32_checksum_stress_test.rb` — 5 tests: in-limit list and
  text inputs within the step budget plus catchable over-limit list, text,
  multibyte-after-conversion, Adler-32, and FNV rejections.

## Verification

- `rb test` for each test file: 33 + 16 + 5 = 54/54 passing, exit 0.
- `rb lint` passes for the source and all test files.
- `ops-core/verify.sh crypto_crc32_checksum` is not present in this checkout;
  the equivalent `rb test` invocation for every package test file exits 0.

## Known limitation (non-blocking)

The fixed 32,000,000-step VM budget remains a core limit for heavy linear
hashing; see `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-002. The package fails
catchably at its explicit input cap rather than aborting mid-scan, and streaming
updates can process larger payloads in bounded chunks.
