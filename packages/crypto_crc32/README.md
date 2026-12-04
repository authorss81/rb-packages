# crypto_crc32

IEEE CRC-32, Adler-32, and FNV-1a 64-bit checksum and hash primitives written in pure Redblue.

## Install and import

The package publishes its module from `src/crypto_crc32.rb`; `modules/crypto_crc32.rb` is the import path used by `rb test` and `rb run`.

```redblue
import crypto_crc32 to C
```

Every function accepts either text, which is hashed as its UTF-8 bytes, or a list of whole-number byte values from `0` to `255`.

## Required API

### `crc32_bytes(data)`

Returns the IEEE CRC-32 checksum as a whole number from `0` to `4294967295`.

```redblue
expect C.crc32_bytes("abc") to be 891568578
```

The empty input hashes to `0`, matching the standard IEEE CRC-32 definition.

### `crc32_hex(data)`

Returns the IEEE CRC-32 checksum as eight lowercase hexadecimal digits, zero-padded on the left.

```redblue
expect C.crc32_hex("abc") to be "352441c2"
expect C.crc32_hex("") to be "00000000"
```

### `adler32(data)`

Returns the Adler-32 checksum as a whole number from `0` to `4294967295`. The empty input hashes to `1`.

```redblue
expect C.adler32("abc") to be 38600999
```

### `fnv1a_64(data)`

Returns the 64-bit FNV-1a hash as an exact Redblue `decimal` value. A 64-bit result is larger than an f64 can represent exactly, so the decimal type preserves every bit. Use `decimal.to_text` to print it.

```redblue
set digest to C.fnv1a_64("abc")
expect decimal.to_text(digest) to be "16654208175385433931"
```

The empty input hashes to the FNV offset basis, `14695981039346656037`.

### `fnv1a_64_hex(data)`

Returns the same 64-bit FNV-1a hash as sixteen lowercase hexadecimal digits.

```redblue
expect C.fnv1a_64_hex("abc") to be "e71fa2190541574b"
```

### `verify_checksum(data, expected, algorithm)`

Compares a checksum or hash with `expected` and answers `yes` or `no`. The algorithm may be `crc32`, `adler32`, or `fnv1a_64`; aliases `crc-32`, `ieee`, `adler`, `fnv1a`, and `fnv` are also accepted. When the third argument is omitted, `crc32` is used.

```redblue
expect C.verify_checksum("abc", 891568578) to be yes
expect C.verify_checksum("abc", "352441c2") to be yes
expect C.verify_checksum("abc", "00000000") to be no
expect C.verify_checksum("abc", 38600999, "adler32") to be yes
expect C.verify_checksum("abc", "e71fa2190541574b", "fnv1a_64") to be yes
```

For CRC-32 and Adler-32, a text expectation is read as hexadecimal when it starts with `0x` or is exactly eight hexadecimal digits; otherwise it is read as a decimal number. For FNV-1a 64, a text expectation is read as hexadecimal when it starts with `0x` or is exactly sixteen hexadecimal digits; otherwise it is read as a decimal.

## Behaviour and edge cases

- Text is converted to bytes with UTF-8, so `"café"` hashes the five bytes `[99, 97, 102, 195, 169]`.
- A byte list must contain whole numbers in `0` to `255`; a negative, fractional, or out-of-range value is refused with a runtime error.
- Data that is neither text nor a byte list is refused with a runtime error.
- An unknown algorithm name is refused with a runtime error.
- The CRC-32 lookup table is built once per process and cached in the module.
- All arithmetic is pure Redblue. The implementation uses arithmetic XOR and shifts because Redblue exposes no bitwise operators, and it keeps every intermediate value within exact integer range.
