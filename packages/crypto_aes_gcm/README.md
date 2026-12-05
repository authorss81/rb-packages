# crypto_aes_gcm

AES-GCM authenticated encryption written in pure Redblue.

The package implements AES-128, AES-192, and AES-256 block encryption from
FIPS-197 together with GHASH and GCTR from NIST SP 800-38D. It uses only
Redblue integer arithmetic and text/list primitives: no native extensions,
FFI bindings, or external processes are involved.

## Install and import

The package publishes its module from `src/crypto_aes_gcm.rb`;
`modules/crypto_aes_gcm.rb` is the import path used by `rb test` and `rb run`.

```redblue
import crypto_aes_gcm to A
```

Keys, nonces, plaintexts, ciphertexts, tags, and additional authenticated data
accept either text, which is converted with UTF-8, or a list of whole-number
byte values from `0` to `255`.

## API

### `aes_gcm_encrypt(key, nonce, plaintext, aad)`

Encrypts `plaintext` and returns a record with `ciphertext` and `tag`, both byte
lists. `aad` is optional; omit it or pass `nothing` for no additional data.

```redblue
set key to hex.decode("00000000000000000000000000000000")
set nonce to hex.decode("000000000000000000000000")
set result to A.aes_gcm_encrypt(key, nonce, hex.decode("00000000000000000000000000000000"))
expect hex.encode(result.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78"
expect hex.encode(result.tag) to be "ab6e47d42cec13bdf53a67b21257bddf"
```

### `aes_gcm_decrypt(key, nonce, ciphertext, tag, aad)`

Verifies the authentication tag and returns the plaintext as a byte list.
`ciphertext` may also be the record returned by `aes_gcm_encrypt`, in which case
`tag` may be omitted. Tags must be 12 to 16 bytes, the sizes permitted by NIST
SP 800-38D. A tag shorter than 16 bytes is accepted as a truncated GCM tag and is
compared against the corresponding prefix of the full tag; tags shorter than 12
bytes are refused.

```redblue
expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, result.tag) to be hex.decode("00000000000000000000000000000000")
expect A.aes_gcm_decrypt(key, nonce, result) to be hex.decode("00000000000000000000000000000000")
```

Authentication failure, including a modified ciphertext, tag, nonce, key, or
additional data, raises a runtime error rather than returning unauthenticated
plaintext.

### `aes_gcm_seal(key, nonce, plaintext, aad)`

Convenience wrapper that returns `ciphertext || tag` as one byte list, following
the combined-output shape used by Go's `AEAD.Seal`. `aad` is optional.

```redblue
set sealed to A.aes_gcm_seal(key, nonce, "attack at dawn")
set plaintext to A.aes_gcm_open(key, nonce, sealed)
expect plaintext to be bytes.from_text("attack at dawn")
```

### `aes_gcm_open(key, nonce, sealed, aad)`

Splits the final 16 bytes of `sealed` as the tag, verifies them, and returns the
plaintext as a byte list. It raises a runtime error for short or tampered input.

## Behaviour and edge cases

- Keys must be exactly 16, 24, or 32 bytes for AES-128, AES-192, and AES-256.
- Nonces must not be empty. The standard 96-bit nonce is handled directly; any
  other nonce length uses the SP 800-38D GHASH derivation of `J0`.
- Empty plaintext, empty additional data, and messages spanning many counter
  blocks are supported. Empty additional data is the default.
- Plaintext and ciphertext are limited to `2^32 - 2` blocks (about 64 GiB), the
  maximum GCM length; larger inputs are refused.
- Tags shorter than 12 bytes, over-long tags, and non-byte tags are refused.
  Truncated tags from 12 to 16 bytes are accepted for decryption.
- Byte lists are validated eagerly; negative, fractional, or out-of-range
  values raise a runtime error.
- All arithmetic is pure Redblue. Redblue has no bitwise operators, so byte XOR
  uses a nibble lookup table and GF(2^128) multiplication uses exact integer
  shifts and XORs over 16-byte values.
- This package never generates nonces. Callers must use a fresh, unpredictable
  nonce for every encryption under the same key; reusing a nonce with GCM is
  catastrophic for confidentiality and authenticity.
- Authentication tag comparison is performed without an early exit so that the
  comparison work does not depend on where a mismatch occurs.

## Attribution

The algorithms follow FIPS-197 (AES) and NIST SP 800-38D (GCM). The API shapes
are modeled on Go `crypto/cipher` AEAD (BSD-3-Clause) and OpenSSL EVP AEAD
(Apache-2.0). Test vectors are the NIST SP 800-38D and McGrew-Viega GCM vectors.
