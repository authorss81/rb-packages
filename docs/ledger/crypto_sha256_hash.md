# crypto_sha256_hash — Slice 3 Review-Fix Ledger

Package: `packages/crypto_sha256_hash` (pkg-crypto-099)
Scope: Slice 3 review fixes. The existing public API, manifest, and all 26
original tests are preserved unchanged. Independent vectors, streaming checks,
malformed-tag coverage, state-invariant coverage, input-limit coverage,
packaging/API hardening, and the HMAC input-boundary correction were added.

## Changes

Source (`src/crypto_sha256_hash.rb`, mirrored through
`modules/crypto_sha256_hash.rb`):

- Added a documented maximum input size of 4096 bytes (`_csh_max_input`).
  `sha256_update` rejects oversized inputs before conversion when possible and
  enforces the limit on the cumulative message length after conversion. This
  keeps the pure interpreter path bounded well below the interpreter step
  budget and turns the previous CPU-DoS / step-budget failure into a clear
  package-prefixed error. `sha256_digest`, `sha256`, `sha256_bytes`, and
  `sha256_hex` inherit the guard through the update path.
- Corrected the HMAC message boundary. The 64-byte inner/outer pad states use a
  separate internal allowance (`_csh_max_hmac_input`, 4160 bytes) while the
  caller message remains capped at 4096 bytes, so messages of 4033 through 4096
  bytes are now accepted instead of raising or becoming `verify_hmac` false
  negatives.
- Prechecks HMAC keys and `constant_time_eq` inputs before list conversion, and
  caps both at 4096 bytes. Keys of 4096 bytes are accepted; keys or comparison
  inputs of 4097 bytes or more raise the package-prefixed size error.
- Replaced `export all` with an explicit export list containing only the
  documented public API. Internal `_csh_*` helpers are no longer exported.
- `_csh_state_ok()` requires the buffered byte count to be consistent with the
  total byte length (`length % 64 == length(buffer)`). Legitimate states
  produced by `sha256_init` / `sha256_update` already satisfy this invariant;
  forged records with a buffer that cannot follow from their declared length are
  rejected with a package-prefixed runtime error.
- No public signatures, return shapes, aliases, or existing behavior inside the
  valid-state and input-size limits were changed.

Packaging:

- Added `modules/crypto_sha256_hash.rb` as a symlink mirror of
  `packages/crypto_sha256_hash/src/crypto_sha256_hash.rb`, matching the other
  packages. Tests can now be run from the repository root with
  `rb test packages/crypto_sha256_hash/tests/<file>.rb`, as required by
  `AGENTS.md`, not only from the package directory.

Documentation:

- `README.md` now documents the 4096-byte input limit, the exact-limit test
  coverage, and the fact that `constant_time_eq` raises on malformed inputs
  (including `nothing`), unlike `verify_hmac`, which returns `no`.

## Tests

- `tests/crypto_sha256_hash_test.rb` — existing 26 tests (unchanged, passing).
- `tests/crypto_sha256_hash_hardening_test.rb` — existing 8 hardening tests
  with independent reference vectors generated with Python `hashlib` and `hmac`
  (used only to produce constants, not as a runtime dependency):
  - SHA-256 for deterministic binary messages of 20 lengths spanning 0, 1, 55,
    56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 255, 256, 257, 511, 512, 513,
    and 1000 bytes; each is checked against both `sha256` and `sha256_hex`.
  - Incremental SHA-256 for sizes 55, 56, 63, 64, 65, 127, 128, and 129 across
    13 split points, including empty updates and both sides of every block
    boundary.
  - HMAC-SHA256 for 13 binary key/message pairs with key lengths 0, 1, 32, 63,
    64, 65, 127, 128, 129, 131, and 200 bytes and message lengths 0, 1, 55, 56,
    63, 64, and 65 bytes.
  - RFC 2104 long-key normalization: a 131-byte key produces the same tag as
    its 32-byte SHA-256 digest, while a 64-byte key does not.
  - Streaming HMAC across irregular chunk sizes (1, 2, 7, 31, 63, 64, 65, and
    128 bytes), including empty updates, with `hmac_final_hex` and raw
    `hmac_final` parity.
  - `verify_hmac` rejects empty, short, long, malformed, wrong-case, uppercase,
    byte-list, and invalid-byte tags without raising; correct hex, raw, and
    uppercase tags are accepted.
  - `constant_time_eq` checks every length from 0 through 129 plus a 1000-byte
    sequence, with differences at the first, middle, and last byte, unequal
    lengths in both directions, text/byte equivalence, and UTF-8 text.
  - Forged SHA-256 states with impossible buffered lengths are rejected by both
    `sha256_final` and `sha256_update`; a valid state with extra fields is still
    accepted.
- `tests/crypto_sha256_hash_limits_test.rb` — 10 tests:
  - A 4096-byte message hashes to an independent Python `hashlib` vector, while
    4097-byte inputs raise for `sha256`, `sha256_digest`, `sha256_update`
    (cumulative length), and `sha256_hmac`.
  - `constant_time_eq` raises for `nothing` in either position and for a record
    input.
  - A text HMAC key longer than the 64-byte block size is normalized exactly
    like the equivalent byte-list key.
  - A 64-character multibyte tag is rejected with `no` and no exception.
  - Oversized UTF-8 text is rejected by byte length (not character count).
  - `verify_hmac` returns `no` (no exception) when key/message exceed the input
    limit.
  - HMAC rejects oversized key material and oversized cumulative message
    updates.
  - HMAC messages of 4032, 4033, and 4096 bytes match independent Python `hmac`
    vectors; 4096 bytes also verifies successfully, and 4097 bytes raise.
  - HMAC keys of exactly 4096 bytes are accepted and match an independent
    Python `hmac` vector; 4097-byte keys raise and `verify_hmac` returns `no`.
  - `constant_time_eq` accepts 4096-byte inputs and raises for 4097-byte lists
    and for text whose UTF-8 encoding exceeds 4096 bytes.

## Verification

- `rb test tests/crypto_sha256_hash_hardening_test.rb`: 8/8 passing.
- `rb test tests/crypto_sha256_hash_limits_test.rb`: 10/10 passing.
- `rb test tests/crypto_sha256_hash_test.rb`: 26/26 passing.
- `bash ops-core/verify.sh crypto_sha256_hash ./target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'crypto_sha256_hash' passed delta
  verification (3 test file(s))`.
- `rb test packages/crypto_sha256_hash/tests/crypto_sha256_hash_test.rb` from
  the repository root: 26/26 passing (module mirror resolves).
- No `[BLOCKED_BY_CORE]` items.

## Attribution

SHA-256 continues to follow FIPS PUB 180-4 and RFC 6234; HMAC continues to
follow RFC 2104 and the RFC 4231 test vectors. API and state-layout inspiration
remains Go `crypto/sha256`, `crypto/hmac`, `crypto/subtle` (BSD-3-Clause) and
Python `hmac` (PSF-2.0), as recorded in `rb.toml`. This package is an original
pure Redblue implementation with no copied upstream source and no FFI shims.
