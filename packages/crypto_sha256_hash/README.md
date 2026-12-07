# crypto_sha256_hash

FIPS 180-4 SHA-256, HMAC-SHA256, and constant-time tag verification written in
pure Redblue. There are no native extensions, FFI bindings, subprocesses, or
placeholder code paths.

The SHA-256 padding and compression follow FIPS PUB 180-4 and RFC 6234. HMAC
follows RFC 2104 and is checked against the RFC 4231 test vectors. The
incremental state layout is modeled on Go `crypto/sha256` and `crypto/hmac`
(BSD-3-Clause); constant-time comparison is modeled on Go `crypto/subtle` and
Python `hmac.compare_digest`.

## Install and import

```redblue
import crypto_sha256_hash to D
```

`modules/crypto_sha256_hash.rb` mirrors `src/crypto_sha256_hash.rb` for `rb test`
and `rb run` from the package directory.

## Data inputs

Functions that accept data take either:

- text, which is processed as its UTF-8 bytes; or
- a list of whole-number byte values from `0` to `255`.

Invalid byte lists and other value types raise a runtime error instead of being
silently coerced.

## SHA-256

### `sha256(data)`

Returns the SHA-256 digest as 64 lowercase hexadecimal digits. This is the
primary convenience API and is equivalent to the Redblue built-in
`hash.sha256`.

```redblue
expect D.sha256("") to be "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
expect D.sha256("abc") to be "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
expect D.sha256([97, 98, 99]) to be D.sha256("abc")
```

### `sha256_hex(data)`

Alias of `sha256(data)`; returns 64 lowercase hexadecimal digits.

### `sha256_bytes(data)` and `sha256_digest(data)`

Return the 32-byte digest as a list of whole numbers from `0` to `255`.
`sha256_bytes` and `sha256_digest` are equivalent.

```redblue
set digest to D.sha256_bytes("abc")
expect length(digest) to be 32
expect hex.encode(digest) to be D.sha256("abc")
```

### Incremental SHA-256: `sha256_init`, `sha256_update`, `sha256_final`

`sha256_init()` starts a hash. `sha256_update(state, data)` appends data and
returns a new immutable state record. Complete 64-byte blocks are compressed as
they arrive. `sha256_final(state)` returns the 32-byte digest and leaves the
state unchanged. A `nothing` state may be passed to `sha256_update` and
`sha256_final` to mean the empty message.

```redblue
set state to D.sha256_update(nothing, "The quick brown ")
set state to D.sha256_update(state, [102, 111, 120, 32])
set state to D.sha256_update(state, "jumps over the lazy dog")
expect hex.encode(D.sha256_final(state)) to be "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592"
```

## HMAC-SHA256

### `sha256_hmac(key, message)`

Returns the 32-byte HMAC-SHA256 tag as 64 lowercase hexadecimal digits. Keys
longer than the 64-byte SHA-256 block size are hashed first, as required by
RFC 2104. Keys shorter than 64 bytes are zero-padded.

```redblue
expect D.sha256_hmac("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
```

### `sha256_hmac_bytes(key, message)` and `hmac_sha256(key, message)`

Return the raw 32-byte HMAC tag as a byte list.

### Incremental HMAC: `hmac_init`, `hmac_update`, `hmac_final`, `hmac_final_hex`

`hmac_init(key)` prepares the inner and outer pad states. `hmac_update(state,
message)` appends message bytes. `hmac_final(state)` returns the raw 32-byte tag
and `hmac_final_hex(state)` returns the hexadecimal form.

```redblue
set state to D.hmac_init("Jefe")
set state to D.hmac_update(state, "what do ya want ")
set state to D.hmac_update(state, "for nothing?")
expect D.hmac_final_hex(state) to be D.sha256_hmac("Jefe", "what do ya want for nothing?")
```

State records are ordinary data structures, not authenticated values. The library
validates their shape (hash words, buffered bytes, and lengths), but a state
record is still forgeable by its creator. Do not accept or deserialize SHA or
HMAC state records from untrusted sources.

## Verification and constant-time comparison

### `verify_hmac(key, message, tag)`

Returns `yes` when `tag` is the HMAC-SHA256 tag of `message` under `key`, and
`no` otherwise. The argument order is always key, message, tag; the verifier does
not search for or reorder tag-shaped arguments. This prevents a malformed value
in another position from being mistaken for the tag.

`tag` may be either:

- a text value of exactly 64 hexadecimal digits; or
- a byte list of exactly 32 values.

Wrong-length, malformed, or non-tag arguments return `no` rather than raising.
The tag comparison does not return early when two same-length values differ at
an early byte.

```redblue
set tag to D.sha256_hmac("Jefe", "what do ya want for nothing?")
expect D.verify_hmac("Jefe", "what do ya want for nothing?", tag) to be yes
expect D.verify_hmac("Jefe", "what do ya want for nothing?", D.sha256_hmac_bytes("Jefe", "what do ya want for nothing?")) to be yes
expect D.verify_hmac("Jefe", "what do ya want for nothing?", "00" + text.slice(tag, 2, 62)) to be no
expect D.verify_hmac("Jefe", "what do ya want for nothing?", "abcd") to be no
```

### `constant_time_eq(first, second)`

Compares two text or byte-list values without an early return on byte content.
Unequal lengths produce `no`. The loop always runs over the longer of the two
inputs and folds every byte difference into one accumulator.

```redblue
expect D.constant_time_eq([1, 2, 3], [1, 2, 3]) to be yes
expect D.constant_time_eq([1, 2, 3], [1, 2, 4]) to be no
expect D.constant_time_eq([1, 2], [1, 2, 3]) to be no
expect D.constant_time_eq("abc", [97, 98, 99]) to be yes
expect D.constant_time_eq("", "") to be yes
```

## Padding boundaries

The tests cover the empty message, the NIST one-block `"abc"` vector, the
two-block NIST sentence, and inputs of 55, 56, 63, 64, 65, 127, 128, 129, and
1000 bytes. These exercise the `0x80` marker, zero fill, and the 64-bit
big-endian bit length on both sides of the 56-byte and 64-byte boundaries.

## References

- FIPS PUB 180-4, Secure Hash Standard (SHS)
- RFC 6234, US Secure Hash Algorithms
- RFC 2104, HMAC: Keyed-Hashing for Message Authentication
- RFC 4231, Identifiers and Test Vectors for HMAC-SHA-224/256/384/512
