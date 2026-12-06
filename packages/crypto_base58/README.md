# crypto_base58

Bitcoin Base58 and Base58Check codecs written in pure Redblue. The package
encodes and decodes with the standard Bitcoin alphabet and verifies the
double-SHA-256 checksum used by Bitcoin addresses and wallet import format
(WIF) keys. It uses only byte-array arithmetic, with no big integers, FFI
bindings, native extensions, or external processes.

## Install and import

The package publishes its module from `src/crypto_base58.rb`;
`modules/crypto_base58.rb` is the import path used by `rb test` and
`rb run` from the package directory.

```redblue
import crypto_base58 to B
```

Encoders accept either text, which is encoded as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Decoders take text.

## Required API

### `base58_encode(data)`

Returns the Bitcoin Base58 encoding of `data`. Each leading zero byte becomes a
leading `1`, and the alphabet is
`123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz`.

```redblue
expect B.base58_encode("") to be ""
expect B.base58_encode([0]) to be "1"
expect B.base58_encode([0, 0, 0, 1]) to be "1112"
expect B.base58_encode("Hello World!") to be "2NEpo7TZRRrLZSi2U"
expect B.base58_encode([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) to be "4HUtbHhN2TkpR"
```

### `base58_decode(value, mode)`

Decodes Base58 text. The result is text when the decoded bytes are valid
UTF-8, otherwise a list of byte values. Pass `"text"` or `"bytes"` as the
optional second argument to require one exact output kind.

```redblue
expect B.base58_decode("2NEpo7TZRRrLZSi2U") to be "Hello World!"
expect B.base58_decode("1112", "bytes") to be [0, 0, 0, 1]
expect B.base58_decode("LUu", "bytes") to be [255, 254]
```

`base58_decode_bytes(value)` always returns a byte list.

### `base58check_encode(data)`

Appends the first four bytes of `SHA-256(SHA-256(data))` and Base58-encodes the
result. This is the format used by Bitcoin addresses and WIF keys.

```redblue
set address to hex.decode("00010966776006953D5567439E5E39F86A0D273BEE")
expect B.base58check_encode(address) to be "16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM"
expect B.base58check_encode("Hello World") to be "32UWxgjUJDXeRwy6c6Fxf"
expect B.base58check_encode([0]) to be "1Wh4bh"
```

### `base58check_decode(value, mode)`

Decodes a Base58Check value, verifies its four-byte checksum, and returns the
payload without the checksum. As with `base58_decode`, the result is text when
the payload is valid UTF-8, otherwise a byte list; pass `"text"` or `"bytes"`
to require one exact output kind. A malformed value, a payload shorter than
four bytes, or a checksum mismatch raises a catchable error.

```redblue
expect B.base58check_decode("32UWxgjUJDXeRwy6c6Fxf") to be "Hello World"
expect B.base58check_decode("1Wh4bh", "bytes") to be [0]
set address to "16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM"
expect B.base58check_decode(address, "bytes") to be hex.decode("00010966776006953D5567439E5E39F86A0D273BEE")
```

`base58check_decode_bytes(value)` always returns a byte list.

## Validators

`is_valid_base58(value)` and `is_valid_base58check(value)` answer `yes` or
`no` without raising for bad input. The Base58Check validator also verifies the
embedded checksum.

`is_valid_base58` checks alphabet membership only; it does not decode the value
and therefore stays linear in the input length. An empty string is a valid
Base58 string. `is_valid_base58check` requires a decodable value of at least
four bytes whose checksum matches. A checksum-only value with an empty payload
(such as `3QJmnh`) is accepted at the codec layer; an application that requires
a non-empty payload, address, or key should reject it at the call site.

```redblue
expect B.is_valid_base58("2NEpo7TZRRrLZSi2U") to be yes
expect B.is_valid_base58("0OIl") to be no
expect B.is_valid_base58check("3QJmnh") to be yes
expect B.is_valid_base58check("32UWxgjUJDXeRwy6c6Fx1") to be no
```

## Limits and performance

To keep attacker-controlled values from exhausting CPU, the codec enforces
documented size limits:

- Encoders accept at most **3,000 bytes** of input. A Base58Check checksum may
  add four internal bytes before encoding.
- Decoders and validators accept at most **4,160 characters** of Base58 text.

Oversized encoder input, decoder input, and validator input are rejected before
any large list or big-integer work begins. Decoding and encoding use bounded
chunked base conversion rather than per-byte list rebuilding, so valid input at
the limit completes quickly instead of consuming the VM step budget.


## Behaviour and edge cases

- The alphabet excludes the visually ambiguous characters `0`, `O`, `I`, and
  `l`, matching Bitcoin Base58.
- Leading zero bytes are preserved as leading `1` characters; decoding leading
  `1` characters restores the zero bytes.
- The empty string encodes to the empty string and decodes to no bytes.
- Decoding rejects whitespace, punctuation, and characters outside the
  alphabet at any position.
- Base58Check always uses a four-byte checksum. Values with fewer than four
  decoded bytes and values whose checksum does not match are refused.
- Encoders reject byte lists containing negative, fractional, out-of-range, or
  non-number values, as well as non-text and non-list data.
- Unknown output modes and non-text decoder input raise a catchable Redblue
  runtime error.
- Binary output is preserved: decoders return a byte list when the bytes are
  not valid UTF-8, and the `bytes` mode always does.
- All arithmetic and base conversion are pure Redblue. No bitwise operators
  are required; division, modulo, and byte arrays are used instead.

## Attribution

The alphabet, leading-zero rules, and checksum construction are the Bitcoin
Base58 / Base58Check conventions. Behaviour is modeled on Bitcoin Core
`base58.cpp` (MIT), the Python `base58` package (MIT), the Rust `bs58` crate
(MIT/Apache-2.0), and Go `btcutil/base58` (ISC). The implementation is original
pure Redblue.

## Tests

```sh
rb test packages/crypto_base58/tests/crypto_base58_test.rb
```
