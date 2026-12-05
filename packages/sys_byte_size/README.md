# sys_byte_size

Pure Redblue helpers for parsing, formatting, converting, and comparing
human-readable byte sizes. No host FFI or external runtime dependencies are
used.

Concept id: `sys_sys_byte_size`

## Install

```toml
[dependencies]
sys_byte_size = "0.1.0"
```

```redblue
import sys_byte_size
```

## Units

Sizes are stored as bytes. Both common unit systems are accepted:

| System | Base | Examples |
| :--- | :--- | :--- |
| SI decimal | 1000 | `KB`, `MB`, `GB`, `TB`, `PB`, `EB`, `ZB`, `YB` |
| IEC binary | 1024 | `KiB`, `MiB`, `GiB`, `TiB`, `PiB`, `EiB`, `ZiB`, `YiB` |
| SI bits | 1000 | `bit`, `Kbit`, `Mbit`, `Gbit`, `Tbit`, `Pbit`, `Ebit`, `Zbit`, `Ybit` |
| IEC bits | 1024 | `bit`, `Kibit`, `Mibit`, `Gibit`, `Tibit`, `Pibit`, `Eibit`, `Zibit`, `Yibit` |

Unit matching is case-insensitive, ignores spaces, underscores, and hyphens,
and accepts singular or plural long names such as `kilobyte`, `kilobytes`, and
`kibibytes`. Plain numbers are always interpreted as bytes.

## API

### `parse_size(size)`

Returns the number of bytes represented by `size`. `size` may be a number
(bytes) or text such as `"1.5 MB"`, `"2 GiB"`, `"8 bit"`, or `"1 Kibit"`.
Whitespace between the number and unit is optional, signs are accepted, and
scientific notation works.

```redblue
expect sys_byte_size.parse_size("1 KB") to be 1000
expect sys_byte_size.parse_size("1 KiB") to be 1024
expect sys_byte_size.parse_size("1.5 MB") to be 1500000
expect sys_byte_size.parse_size("1 Kbit") to be 125
expect sys_byte_size.parse_size(4096) to be 4096
```

Malformed text, unknown units, and non-text/non-number values raise a
catchable runtime error.

### `format_size(size, options)`

Formats a size as human-readable text. The default is SI decimal output with
up to two fractional digits and a space before the unit.

```redblue
expect sys_byte_size.format_size(0) to be "0 B"
expect sys_byte_size.format_size(1500) to be "1.5 KB"
expect sys_byte_size.format_size(1000000) to be "1 MB"
expect sys_byte_size.format_size(1536) to be "1.54 KB"
```

`options` may be a mode name, an explicit unit name, or a record:

- `"decimal"` / `"si"`: 1000-based units (default).
- `"binary"` / `"iec"`: 1024-based units displayed as `KiB`, `MiB`, and so on.
- `"bits"`: format the value as bits.
- A unit name such as `"KB"`, `"KiB"`, `"MB"`, or `"bit"`: force that unit.
- A record with optional fields:
  - `binary`: `yes` or `no`.
  - `base`: `1000` or `1024`.
  - `bits`: `yes` to format as bits.
  - `precision` / `decimals`: number of fractional digits (default `2`).
  - `space`: `yes` or `no` for the separator before the unit.
  - `unit`: explicit unit name.
  - `units`: `"si"`, `"iec"`, `"decimal"`, `"binary"`, or `"bits"`.

```redblue
expect sys_byte_size.format_size(1536, "binary") to be "1.5 KiB"
expect sys_byte_size.format_size(1000, "bits") to be "8 Kbit"
expect sys_byte_size.format_size(1500, { precision: 0 }) to be "2 KB"
expect sys_byte_size.format_size(1500, { space: no }) to be "1.5KB"
expect sys_byte_size.format_size(1536, { unit: "KiB" }) to be "1.5 KiB"
```

Negative values keep their sign. Values that round up across a unit boundary
are promoted, so `999999` bytes formats as `1 MB` rather than `1000 KB`.

### `to_bytes(value, unit)`

Converts a value to bytes. With a text value the unit may be embedded in the
text; with a number the optional second argument supplies the unit.

```redblue
expect sys_byte_size.to_bytes(1, "KB") to be 1000
expect sys_byte_size.to_bytes(1, "KiB") to be 1024
expect sys_byte_size.to_bytes("1.5 MiB") to be 1572864
expect sys_byte_size.to_bytes({ value: 2, unit: "KB" }) to be 2000
expect sys_byte_size.to_bytes({ bytes: 42 }) to be 42
```

### `to_bits(value, unit)`

Converts a value to bits. Byte units are multiplied by eight; explicit bit
units are converted directly.

```redblue
expect sys_byte_size.to_bits(1) to be 8
expect sys_byte_size.to_bits(1, "KB") to be 8000
expect sys_byte_size.to_bits("1 Kbit") to be 1000
expect sys_byte_size.to_bits("1 Kibit") to be 1024
expect sys_byte_size.to_bits({ bits: 100 }) to be 100
```

### `compare_sizes(left, right)`

Compares two sizes after converting both to bytes. Returns `-1` when `left` is
smaller, `0` when they are equal, and `1` when `left` is larger. Arguments may
use any representation accepted by `to_bytes`.

```redblue
expect sys_byte_size.compare_sizes("1 KB", "1000 B") to be 0
expect sys_byte_size.compare_sizes("1 KiB", "1 KB") to be 1
expect sys_byte_size.compare_sizes("512 B", "1 KB") to be -1
expect sys_byte_size.compare_sizes("1 Kbit", "125 B") to be 0
```

## Attribution

API conventions and unit semantics are modelled on the MIT-licensed JavaScript
`bytes` package, Python `humanfriendly`, and Rust `humansize` projects.
The implementation is original pure Redblue.
