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

### `aes_gcm_decrypt(key, nonce, ciphertext, tag, aad, tag_length)`

Verifies the authentication tag and returns the plaintext as a byte list.
`ciphertext` may also be the record returned by `aes_gcm_encrypt`, in which case
`tag` must be omitted or `nothing`. A record whose `tag` field holds a real tag
cannot be combined with a separate `tag` argument; that ambiguous call is
rejected. A record with `{tag: nothing}` may be completed with an explicit tag
argument, which is useful when the caller strips and re-supplies the tag.

The tag length is fixed by the caller, never inferred from the untrusted tag.
By default exactly 16 bytes are required. To verify a legacy truncated GCM tag,
pass an explicit `tag_length` from 12 to 15 (or 16) as the sixth argument; the
supplied tag must be exactly that length. This opt-in prevents an attacker from
downgrading a 128-bit tag protocol to a shorter tag. Tags shorter than 12 bytes,
longer than 16 bytes, or not matching the requested `tag_length` are refused.

When passing `aad` with a record, the `tag` position must be filled with
`nothing`: `aes_gcm_decrypt(key, nonce, record, nothing, aad)`. Passing `aad`
in the `tag` position is a caller error and fails closed regardless of the AAD
length, so a full 16-byte AAD is never silently reinterpreted as the tag.

```redblue
expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, result.tag) to be hex.decode("00000000000000000000000000000000")
expect A.aes_gcm_decrypt(key, nonce, result) to be hex.decode("00000000000000000000000000000000")
expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, truncated_tag, nothing, 12) to be hex.decode("00000000000000000000000000000000")
```

Authentication failure, including a modified ciphertext, tag, nonce, key, or
additional data, raises a runtime error rather than returning unauthenticated
plaintext.

### `aes_gcm_seal(key, nonce, plaintext, aad, tag_length)`

Convenience wrapper that returns `ciphertext || tag` as one byte list, following
the combined-output shape used by Go's `AEAD.Seal`. `aad` is optional. By
default the full 16-byte tag is appended. Pass an explicit `tag_length` from 12
to 16 to emit a matching truncated tag for legacy combined-output protocols.

```redblue
set sealed to A.aes_gcm_seal(key, nonce, "attack at dawn")
set plaintext to A.aes_gcm_open(key, nonce, sealed)
expect plaintext to be bytes.from_text("attack at dawn")
set legacy to A.aes_gcm_seal(key, nonce, "attack at dawn", nothing, 12)
expect A.aes_gcm_open(key, nonce, legacy, nothing, 12) to be bytes.from_text("attack at dawn")
```

### `aes_gcm_open(key, nonce, sealed, aad, tag_length)`

Splits the final tag as the tag, verifies it, and returns the plaintext as a
byte list. The tag is 16 bytes by default; pass the same explicit `tag_length`
(from 12 to 16) that was used with `aes_gcm_seal`. A truncated combined payload
is never opened accidentally by the default 16-byte path. It raises a runtime
error for short or tampered input.

## Behaviour and edge cases

- Keys must be exactly 16, 24, or 32 bytes for AES-128, AES-192, and AES-256.
- Nonces must not be empty and are capped at 4096 bytes; over-limit values are
  refused before byte conversion. The standard 96-bit nonce is handled directly;
  any other nonce length uses the SP 800-38D GHASH derivation of `J0`.
  Real-world nonces are far below this cap.
- Resource caps are practical and configurable as source-level constants near
  the top of `src/crypto_aes_gcm.rbl`: plaintext/ciphertext 4096 bytes,
  combined sealed data 4112 bytes, additional authenticated data 4096 bytes,
  nonce 4096 bytes, key 32 bytes, and tag 16 bytes. Pure Redblue interprets
  AES and GHASH per block/bit, so these caps keep worst-case CPU and memory
  bounded under the runtime step budget and reject untrusted input before any
  hashing or encryption starts. Hosts with a larger execution budget can raise
  the constants in source.
- Byte caps are enforced on encoded byte length, not character count. For text
  inputs the character count is checked first (a lower bound on byte length),
  which bounds UTF-8 conversion allocation to at most 4x the cap, and the
  encoded byte length is checked immediately after conversion before any
  byte-list copy, hashing, or encryption. Multi-byte text cannot bypass a cap.
- Empty plaintext, empty additional data, and messages spanning counter blocks
  within the 4096-byte cap are supported. Empty additional data is the default.
- Tags are exactly 16 bytes by default. Truncated tags from 12 to 15 bytes are
  accepted only when the caller passes an explicit matching `tag_length`; the
  same opt-in applies to `aes_gcm_seal` and `aes_gcm_open`. Shorter tags,
  over-long tags, mismatched tag lengths, and non-byte tags are refused before
  any plaintext is returned. The requested `tag_length` is validated before key
  expansion, nonce processing, or data conversion, so malformed tag lengths fail
  fast even when other arguments are also invalid.
- Ciphertext records may carry the tag inline, omit the `tag` field and supply
  the tag separately, or set `tag: nothing` and supply it separately. An inline
  tag combined with a separate non-`nothing` tag is rejected as ambiguous, and a
  record with neither an inline tag nor a separate tag fails closed.
- Byte lists and numeric arguments are validated eagerly with explicit
  always-on errors: negative, fractional, out-of-range, non-finite (NaN or
  Infinity), and oversized values raise a runtime error before crypto work.
- All arithmetic is pure Redblue. Redblue has no bitwise operators, so byte XOR
  uses a nibble lookup table and GF(2^128) multiplication uses exact integer
  shifts and XORs over 16-byte values.
- This package never generates nonces. Callers must use a fresh, unpredictable
  nonce for every encryption under the same key; reusing a nonce with GCM is
  catastrophic for confidentiality and authenticity.
- Only the four public functions (`aes_gcm_encrypt`, `aes_gcm_decrypt`,
  `aes_gcm_seal`, `aes_gcm_open`) are exported; all helpers are internal.
  Mutable shared-table caches were removed in favour of immutable module
  constants.
- Authentication tag comparison is a private exact-length primitive: callers
  truncate the computed tag to the caller-selected `tag_length`, then compare
  equal-length 12-16 byte tags in a fixed-iteration loop with no early exit or
  data-dependent branch on tag contents. Supplied prefixes, extensions, and
  mismatched lengths are rejected.

## Side-channel limitations

This package is not hardened against local cache/timing side channels. The AES
S-box and the nibble XOR table are indexed by secret-dependent values (key
material, round state, and plaintext/ciphertext bytes), so a co-resident
attacker that can observe cache behaviour could in principle mount a
cache-timing attack. The tag comparison itself uses a fixed-iteration loop
without an early exit (constant-time in interpreter operation count), but the
interpreter does not guarantee constant-time arithmetic or memory access, and
that does not make the block cipher or GHASH constant-time. If your
threat model includes local side-channel attackers, use a platform-provided
constant-time AES-GCM implementation instead; do not rely on this pure-Redblue
port for that property.

## Attribution

The algorithms follow FIPS-197 (AES) and NIST SP 800-38D (GCM). The API shapes
are modeled on Go `crypto/cipher` AEAD (BSD-3-Clause) and OpenSSL EVP AEAD
(Apache-2.0). Test vectors are the NIST SP 800-38D and McGrew-Viega GCM vectors,
plus independently generated reference-GCM known answers covering key, nonce,
message, and AAD boundaries.
