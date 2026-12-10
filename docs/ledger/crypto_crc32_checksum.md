# crypto_crc32_checksum — Slice 2 Hardening Ledger

Package: `packages/crypto_crc32_checksum` (pkg-crypto-129)
Concept: `crypto_crypto_crc32_checksum`
Scope: Slice 2 hardening of the pure-Redblue CRC-32 checksum package. All
existing public APIs and test files are preserved; the source extends
algorithm-alias matching, and this slice adds a new canonical `.rbl`
edge/failure/stress suite on top of the nominal and hardening coverage. No FFI
shims, placeholders, or external processes are used.

## Public API

Canonical source: `src/crypto_crc32_checksum.rbl` (the original
`src/crypto_crc32_checksum.rb` is preserved unchanged for compatibility). Both
the package-local and repository-root `modules/` trees expose the module
through `.rbl` and `.rb` symlinks.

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
- CRC parameters and catalogue aliases are matched case-insensitively. Slice 2
  broadened the accepted spellings for IEEE (`crc-32/ieee`, `ieee-8023`,
  `ieee802.3`, `hdlc`, `crc-32-iso-hdlc`, `crc32_iso_hdlc`, ...), Castagnoli
  (`crc_32_c`, `castagnoli32`, `crc-32c-castagnoli`, `crc32c-iscsi`, ...),
  Adler-32 (`adler-32`, `adler_32`), and FNV-1a 64 (`fnv-1a-64`, `fnv_1a_64`,
  `fnv1a-64`, `fnv-1a`, `fnv_1a`, `fnv64`).
- All arithmetic stays in exact integer range below 2^32; XOR is implemented
  arithmetically because Redblue exposes no bitwise operators.

## Tests

- `tests/crypto_crc32_checksum_test.rb` — 33 tests: IEEE and Castagnoli check
  values, empty input, UTF-8 and byte-list input, every streaming split
  boundary, explicit state, verification forms, Adler-32, FNV-1a 64, RFC 3720
  and standard 32-byte block vectors, catalogue aliases, malformed data, and
  unsigned-range boundaries.
- `tests/crypto_crc32_checksum_hardening_test.rb` — 21 tests: ambiguous
  expected-text parsing, explicit `0x` hexadecimal, leading-zero widths,
  malformed expected values, malformed state records and lengths, decimal byte
  values, state algorithm overrides, safe-integer length cap, `crc32_hex`
  argument order, sanitized errors, over-long algorithm names, and malformed
  FNV expectations.
- `tests/crypto_crc32_checksum_stress_test.rb` — 7 tests: in-limit list and
  text inputs within the step budget plus catchable over-limit list, text,
  multibyte-after-conversion, Adler-32, and FNV rejections.
- `tests/crypto_crc32_checksum_slice2_hardening_test.rbl` — 20 tests (Slice 2
  delta): broader zlib/Python, RFC 1950 Adler-32, and FNV-1a vectors including
  NUL and UTF-8 bytes; Adler-32 modulus boundary over 5,552 `0xff` bytes;
  `crc32_hex` running-checksum composition with style and algorithm in either
  position; decimal and whitespace/case-normalized verification; malformed
  expectations across every dispatch algorithm; exact-decimal state metadata
  and damaged-record rejection; 64-character algorithm-name boundary; and a
  streamed 32,769-byte payload that crosses the one-shot input cap. Additional
  hardening covers expanded algorithm aliases, all 256 table entries exercised
  through every byte value, per-character UTF-8 streaming, cache independence
  across interleaved algorithms, optional-argument type/position permutations,
  value-only and length-only state overrides, extra/missing advisory state
  fields, catchable `crc32_final` value validation, malformed expected text
  (internal spaces, signs, binary/octal prefixes, underscores, non-ASCII
  digits), and over-long expectation text that returns `no` without raising.
- `tests/crypto_crc32_checksum_edge_cases_test.rbl` — 13 tests (additional
  Slice 2 edge suite): NUL/escape/Latin-1/emoji text vectors, descending and
  alternating byte-list vectors, four-way multi-byte UTF-8 streaming, decimal
  initial and byte-value composition, alias/style/initial permutations, default
  CRC-32 dispatch, zero-padded FNV decimal/hex expectations, extended malformed
  expectation text, sanitized error messages that never echo caller payloads or
  untrusted algorithm names, immutability of caller data and prior state,
  uneven 1,024-byte streaming chunks, empty-input verification across every
  algorithm, and alias-family separation.

## Verification

- `rb test` for each test file: 33 + 21 + 7 + 20 + 13 = 94/94 passing, exit 0.
- `rb lint` passes for the source and all test files.
- `bash ops-core/verify.sh crypto_crc32_checksum ./target-repo` (run from the
  ops root) exits 0 for all five test files.

## Known limitation (non-blocking)

The fixed 32,000,000-step VM budget remains a core limit for heavy linear
hashing; see `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` OOS-002. The package fails
catchably at its explicit input cap rather than aborting mid-scan, and streaming
updates can process larger payloads in bounded chunks.
