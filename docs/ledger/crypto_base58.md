# crypto_base58 — Slice 2 Hardening Ledger

Package: `packages/crypto_base58` (pkg-crypto-211)
Concept: `crypto_crypto_base58`
Scope: Slice 2 hardening (edge cases, malformed inputs, specification
compliance, and stress coverage). The original public API, manifest, README
contract, and the original 31-test regression suite are preserved unchanged.
All work is additive: the existing pure-Redblue implementation remains the
single source of behavior, and new test files exercise it against hostile and
boundary inputs.

## Source and API

`src/crypto_base58.rbl` (mirrored through the existing
`modules/crypto_base58.rbl` symlink) keeps the documented surface:

- `base58_encode` / `base58_decode` / `base58_decode_bytes`
- `base58check_encode` / `base58check_decode` / `base58check_decode_bytes`
- `is_valid_base58` / `is_valid_base58check`

The implementation already enforces the following behavior, which the new
suites pin in place rather than reimplement:

- Canonical Bitcoin alphabet with the ambiguous `0`, `O`, `I`, and `l`
  characters excluded.
- Leading zero bytes preserved as leading `1` characters, with exact widths.
- Text encoder input measured in UTF-8 bytes after conversion, capped at 3,000
  bytes, in addition to the 3,000-byte cap on byte-list input.
- Decoder text capped at 4,160 characters, plain decoded output capped at
  3,000 bytes, and Base58Check decoded output (including checksum) capped at
  3,004 bytes.
- Base58Check uses the first four bytes of `SHA-256(SHA-256(payload))` and
  rejects short values and every checksum mismatch.
- Decoders require text input and reject negative, fractional, out-of-range,
  non-number, and wrong-container encoder values.
- Output modes are trimmed and case-insensitive, accept `bytes`/`byte`/`list`
  and `text`/`string`, and reject empty, unknown, overlong, or non-text modes.
- Automatically classified output is text only when the decoded bytes are
  valid UTF-8; otherwise the byte list is returned.

No FFI shims, native extensions, external processes, placeholders, or TODOs are
present.

## Tests

The original `tests/crypto_base58_test.rb` (31 tests) is untouched and still
passes.

Canonical `.rbl` suites:

- `tests/crypto_base58_test.rbl` (7 tests): nominal encoding, decoding,
  Base58Check, validators, malformed inputs, and output-mode aliases.
- `tests/crypto_base58_spec_compliance_test.rbl` (5 tests): the Bitcoin Core
  `base58_encode_decode.json` corpus, independent Python-generated vectors at
  chunk/limb boundaries, independent Base58Check vectors, Bitcoin P2PKH/P2SH
  and compressed/uncompressed WIF vectors, and raw double-SHA-256 checksum
  vectors.
- `tests/crypto_base58_hardening_test.rbl` (14 tests): non-text decoder
  containers, malformed byte lists, output-mode normalisation and hostile
  modes, every-position invalid characters, all 58 alphabet symbols, leading
  and trailing zero widths, every single-symbol checksum substitution,
  short/malformed Base58Check values, checksum-only payload behavior, UTF-8
  versus binary output classification, UTF-8 byte-length limits, decoded
  byte/character limits, all 256 single-byte values plus mirrored pairs, and
  validator totality.
- `tests/crypto_base58_stress_test.rbl` (5 tests): 3,000-byte non-degenerate
  payloads through both codecs, all-zero and all-`0xFF` maximum payloads,
  leading-`1` and character-length boundaries, chunk/limb boundary payload
  lengths, and the exact Base58Check payload ceiling with one-over rejection.
- `tests/crypto_base58_edge_test.rbl` (4 tests): maximum zero and `0xFF`
  payloads through Base58Check, canonical re-encoding across a dense 0–150 byte
  sweep with leading-zero patterns, validator/decode agreement on structural
  inputs, and alphabet rejection at both ends of a valid value.

One malformed hardening vector (`[0OIl]`) was corrected to the quoted string
`["0OIl"]` so the file parses and the intended hostile-container assertion
actually executes.

## Verification

```sh
rb test packages/crypto_base58/tests/crypto_base58_test.rb
rb test packages/crypto_base58/tests/crypto_base58_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_hardening_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_spec_compliance_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_stress_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_edge_test.rbl
ops-core/verify.sh crypto_base58 "$PWD/target-repo"
```

Result: 66 tests total (31 existing + 7 canonical + 14 hardening + 5 spec + 5
stress + 4 edge), all passing; delta verification exits 0 over 6 test files.
No `[BLOCKED_BY_CORE]` items were encountered.

## Attribution

The alphabet, leading-zero rules, and checksum construction are the Bitcoin
Base58 / Base58Check conventions. Behavior is modeled on Bitcoin Core
`base58.cpp` (MIT), the Python `base58` package (MIT), the Rust `bs58` crate
(MIT/Apache-2.0), and Go `btcutil/base58` (ISC), as recorded in `rb.toml`. The
implementation is original pure Redblue.
