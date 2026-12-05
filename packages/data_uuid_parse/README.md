# data_uuid_parse

Pure-Redblue UUID parsing, formatting, version detection, and nil checks. The
package follows the 128-bit layout standardized by RFC 9562 (which obsoletes
RFC 4122) and has no native dependencies, FFI shims, or external processes.

A UUID is represented as a list of sixteen byte values from `0` to `255`, in
network byte order. Text is accepted in several battle-tested forms:

- canonical 8-4-4-4-12 text: `00112233-4455-6677-8899-aabbccddeeff`
- compact 32-digit hex: `00112233445566778899aabbccddeeff`
- braced form: `{00112233-4455-6677-8899-aabbccddeeff}`
- RFC 8141 URN form: `urn:uuid:00112233-4455-6677-8899-aabbccddeeff`

Hex digits are case-insensitive, and surrounding whitespace is trimmed.
Output is always lowercase canonical text.

## API

### `uuid_parse(text)`

Parses UUID text into a list of sixteen integer bytes. Malformed text and
non-text input return `nothing`.

```redblue
say data_uuid_parse.uuid_parse("00112233-4455-6677-8899-aabbccddeeff")
// [0, 17, 34, 51, 68, 85, 102, 119, 136, 153, 170, 187, 204, 221, 238, 255]

say data_uuid_parse.uuid_parse("{550e8400-e29b-41d4-a716-446655440000}")
// [85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]

say data_uuid_parse.uuid_parse("not-a-uuid")
// nothing
```

### `uuid_format(value)`

Formats text or a sixteen-byte list as lowercase canonical text. Every form
accepted by `uuid_parse` is also accepted here. Invalid input returns `nothing`.

```redblue
say data_uuid_parse.uuid_format("00112233445566778899AABBCCDDEEFF")
// 00112233-4455-6677-8899-aabbccddeeff

say data_uuid_parse.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
// 00000000-0000-0000-0000-000000000000
```

### `uuid_version(value)`

Returns the four-bit version number stored in the high nibble of byte 6. The
nil UUID and reserved layouts therefore return `0`; modern versions return
`1` through `8`. Invalid input returns `nothing`.

```redblue
say data_uuid_parse.uuid_version("f81d4fae-7dec-11d0-a765-00a0c91e6bf6") // 1
say data_uuid_parse.uuid_version("550e8400-e29b-41d4-a716-446655440000") // 4
say data_uuid_parse.uuid_version("886313e1-3b8a-5372-9b90-0c9aee199e5d") // 5
say data_uuid_parse.uuid_version("01890a5d-ac96-774b-bcce-b302099a8057") // 7
say data_uuid_parse.uuid_version("00000000-0000-0000-0000-000000000000") // 0
```

### `uuid_is_nil(value)`

Returns `yes` only when all 128 bits are zero. Any other valid UUID returns
`no`, and invalid input also returns `no`.

```redblue
say data_uuid_parse.uuid_is_nil("00000000-0000-0000-0000-000000000000") // yes
say data_uuid_parse.uuid_is_nil("550e8400-e29b-41d4-a716-446655440000") // no
say data_uuid_parse.uuid_is_nil("not-a-uuid") // no
```

## Behaviour and edge cases

- Exactly sixteen bytes are required; short and long lists are rejected.
- Byte values must be whole numbers from `0` to `255`.
- Hyphens are allowed only at positions 8, 13, 18, and 23 of canonical text.
- Compact text must contain exactly 32 hex digits.
- Unmatched braces, unknown prefixes, embedded spaces, and stray separators are
  rejected.
- An empty value, `nothing`, or a non-text/non-list value is rejected.
- `uuid_parse` and `uuid_version` return `nothing` for invalid input, while
  `uuid_is_nil` returns `no`.

## Tests

Run from the package directory:

```bash
rb test tests/data_uuid_parse_test.rb
```

## Attribution

The layout follows RFC 9562 and RFC 4122. Parsing behaviour is informed by
Python's `uuid` module (PSF-2.0), Go's `github.com/google/uuid` package
(BSD-3-Clause), and the Rust `uuid` crate (Apache-2.0 OR MIT). This package is
an independent pure-Redblue reimplementation and contains no upstream source
code, FFI, or native shim.

## License

MIT
