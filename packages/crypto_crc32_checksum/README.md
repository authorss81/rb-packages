# crypto_crc32_checksum

IEEE CRC-32 checksum, incremental update, hexadecimal, and verification helpers
written in pure Redblue.

## Install and import

The package publishes its module from `src/crypto_crc32_checksum.rb`;
`modules/crypto_crc32_checksum.rb` is the import path used by `rb test` and
`rb run`.

```redblue
import crypto_crc32_checksum to C
```

Every function accepts either text, which is hashed as its UTF-8 bytes, or a
list of whole-number byte values from `0` to `255`.

## Required API

### `crc32_checksum(data)`

Returns the IEEE CRC-32 checksum as a whole number from `0` to `4294967295`.

```redblue
expect C.crc32_checksum("abc") to be 891568578
expect C.crc32_checksum([97, 98, 99]) to be 891568578
```

The empty input hashes to `0`, matching the standard IEEE CRC-32 definition.
An optional second argument continues from a previous finalized checksum, so
`crc32_checksum(data, previous)` is equivalent to
`crc32_update(previous, data)`.

### `crc32_update(previous, data)`

Continues a checksum from `previous`, the finalized CRC-32 of the data seen so
far, and returns the finalized CRC-32 of `previous`'s data followed by `data`.
Start a new checksum with `0`, exactly like `zlib.crc32(data, value)`.

```redblue
set value to C.crc32_update(0, "hello ")
set value to C.crc32_update(value, "world")
expect value to be 222957957
expect value to be C.crc32_checksum("hello world")
```

`previous` must be a whole number from `0` to `4294967295`; any other value is
refused with a runtime error. A `nothing` seed is treated as `0`. Empty chunks
leave the checksum unchanged.

### `crc32_hex(data)`

Returns the IEEE CRC-32 checksum as eight lowercase hexadecimal digits,
zero-padded on the left.

```redblue
expect C.crc32_hex("abc") to be "352441c2"
expect C.crc32_hex("") to be "00000000"
```

### `crc32_verify(data, expected)`

Compares the CRC-32 of `data` with `expected` and answers `yes` or `no`. A
numeric expectation must be a whole number from `0` to `4294967295`. A text
expectation is read as hexadecimal only when it starts with `0x`; every other
text expectation must contain decimal digits only. This keeps eight-digit
decimal checksums unambiguous. Empty, whitespace-only, and non-decimal text is
refused with a runtime error.

```redblue
expect C.crc32_verify("abc", 891568578) to be yes
expect C.crc32_verify("abc", "0x352441c2") to be yes
expect C.crc32_verify("abc", "0x352441C2") to be yes
expect C.crc32_verify("abc", "891568578") to be yes
expect C.crc32_verify("abc", "00000000") to be no
```

### `crc32_verify_hex(data, expected)`

Compares the CRC-32 of `data` with an explicitly hexadecimal expectation. Text
may be bare hexadecimal or prefixed with `0x`, in either letter case, and must
contain at most eight hexadecimal digits. A numeric expectation is treated as a
whole-number CRC value.

```redblue
expect C.crc32_verify_hex("abc", "352441c2") to be yes
expect C.crc32_verify_hex("abc", "352441C2") to be yes
expect C.crc32_verify_hex("abc", "0x352441C2") to be yes
```

## Behaviour and edge cases

- Text is converted to bytes with UTF-8, so `"café"` hashes the five bytes
  `[99, 97, 102, 195, 169]`.
- A byte list must contain whole numbers in `0` to `255`; a negative,
  fractional, or out-of-range value is refused with a runtime error.
- Data that is neither text nor a byte list is refused with a runtime error.
- An out-of-range or non-numeric `previous` or `expected` value is refused with
  a runtime error. For `crc32_verify`, bare hexadecimal text such as
  `"352441C2"` is refused because hexadecimal expectations require the `0x`
  prefix; use `crc32_verify_hex` for bare hexadecimal text.
- Empty, whitespace-only, and non-decimal text expectations are refused with a
  runtime error instead of leaking a generic number-conversion error.
- The CRC-32 lookup table is built once per process and cached in the module.
- All arithmetic is pure Redblue. The implementation uses arithmetic XOR and
  shifts because Redblue exposes no bitwise operators, and it keeps every
  intermediate value within exact integer range.

## Attribution

The CRC-32 parameters (polynomial `0xEDB88320`, initial and final XOR
`0xFFFFFFFF`) follow the IEEE 802.3 / zlib definition by Jean-loup Gailly and
Mark Adler. The incremental API is modeled on zlib `crc32()` and Python
`zlib.crc32(data, value)`.
