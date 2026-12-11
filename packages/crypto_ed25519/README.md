# crypto_ed25519

Pure-Redblue Ed25519 (RFC 8032) signatures.

## Status

Blocked by core runtime limits for exact big-integer arithmetic (see `docs/ledger/crypto_ed25519.md`).
The implementation in `src/crypto_ed25519.rbl` is preserved; required package metadata/layout is present.

## API

- `ed25519_keypair_from_seed(seed)` -> record `{seed, public_key, secret_key, private_key, expanded_secret_key}`
- `ed25519_public_key(seed)` -> 32-byte public key
- `ed25519_sign(secret, message)` -> 64-byte signature
- `ed25519_verify(public_key, message, signature)` -> bool (strict)
- `ed25519_verify_strict(public_key, message, signature)` -> bool (strict)

`seed` is 32 bytes (byte list or hex/text). `message` accepts text or byte list.
Strict verification rejects non-canonical S, malformed/decompressed-invalid points, and small-order public keys.

## Attribution

Algorithm per RFC 8032. Implementation structure references SUPERCOP ref10 (public domain)
and Go `crypto/ed25519` (BSD-3-Clause) concepts; code is pure Redblue.
