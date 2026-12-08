# media_ogg_page

Pure Redblue codec for Ogg transport-stream pages. It parses and serializes the
`OggS` capture pattern, version 0 headers, header-type flags, granule position,
stream serial number, page sequence number, the lacing segment table, and the
body sized by that table. It also verifies the Ogg CRC-32 over the complete page
with the checksum field zeroed. There are no host FFI shims and no external
dependencies.

Concept id: `media_media_ogg_page`

The wire format follows RFC 3533 and the Xiph.Org libogg reference
implementation (BSD-3-Clause).

## Installation and imports

```redblue
import media_ogg_page to P

set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 12345, sequence: 7})
set header to P.parse_page_header(page)
expect header.ok to be yes
expect header.body_length to be 3
expect header.crc_ok to be yes
```

Every function accepts either a text value (encoded as UTF-8 bytes) or a list of
byte values from `0` to `255`. Inputs are limited to `262,144` bytes (four times the maximum Ogg page size). Larger
inputs are rejected before conversion; the parser returns a structured
`too_large` record, `validate_crc` returns `no`, and builder or checksum
functions raise a catchable `media_ogg_page:` error.

## Page layout

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | `OggS` capture pattern |
| 4 | 1 | stream structure version (0) |
| 5 | 1 | header type: bit 0 continued, bit 1 BOS, bit 2 EOS |
| 6 | 8 | absolute granule position, little endian |
| 14 | 4 | stream serial number, little endian |
| 18 | 4 | page sequence number, little endian |
| 22 | 4 | Ogg CRC-32, little endian |
| 26 | 1 | number of lacing values (0 to 255) |
| 27 | N | lacing segment table |
| 27+N | sum(lacing) | body |

The checksum is CRC-32 with polynomial `0x04C11DB7`, initial value `0`, no input
or output reflection, and no final XOR. It is computed over the full page after
the four checksum bytes are replaced with zero.

## API

### `parse_page_header(data, verify_crc)`

Parses one page from the start of `data` and returns a record. By default the
CRC is verified; pass `no` to inspect a page with a damaged checksum.

On success the record contains `ok: yes` and fields including:

- `version`, `header_type`, `header_flags`, `continued`, `bos`, `eos`
- `granule_position`, `serial`, `sequence`
- `granule_position_unsigned` (also `granule_unsigned` and
  `granulepos_unsigned`) for the raw two's-complement bit pattern
- `checksum`, `crc`, `computed_crc`, `crc_ok`, `crc_verified`
- `segment_count`, `segments` (also `lacing` and `segment_table`)
- `body_length`, `body` (also `data` and `payload`)
- `header_size`, `body_offset`, `next`, `page_size`, `total_size`
- `has_continuation`, `continuation_count`, `continued_segments`,
  `packet_count`, `ends_packet`

On failure it returns a structured error instead of raising:

```redblue
set bad to P.parse_page_header([88, 103, 103, 83])
expect bad.ok to be no
expect bad.error_code to be "bad_capture"
```

Error codes are `bad_type`, `too_large`, `truncated_header`, `bad_capture`,
`bad_version`, `bad_header_type`, `segment_count`, `truncated_segment_table`,
`truncated_body`, and `bad_checksum`.

The granule position is decoded as a signed 64-bit two's-complement value, so a
continuation page with the conventional `-1` ("no packet finishes on this page")
is returned as `-1`. Values outside the exact JavaScript-safe integer range are
returned as `decimal` values. The raw unsigned bit pattern remains available in
`granule_position_unsigned`.

When `verify_crc` is `no`, the CRC is not computed: `computed_crc` is `0`,
`crc_ok` is `no`, and `crc_verified` is `no`.

### `parse_page(data, offset, verify_crc)`

Parses a page that begins at `offset` in a larger buffer. The returned `offset`,
`next`, and `remaining_size` fields make it easy to walk a concatenated stream.

### `compute_crc32(data, zero_checksum)`

Computes the Ogg CRC-32. When `data` starts with `OggS`, is at least 26 bytes
long, and `zero_checksum` is omitted, the four bytes at offset 22 are
automatically zeroed before hashing, so `compute_crc32(page)` reproduces the
stored page checksum. Pass `yes` or `no` to force the behaviour.

The catalogue check value for the ASCII input `123456789` is `2309065087`
(`0x89A1897F`).

### `validate_crc(page)`

Returns `yes` only when every complete page in the input has a little-endian
checksum at offset 22 matching the Ogg CRC-32 computed over that page with the
checksum field zeroed. Concatenated pages are all validated, and trailing bytes
that do not form a complete valid page make the function return `no`. Malformed,
too-short, or over-cap input returns `no` without raising.

### `lacing_segments(segment_table)`

Analyses a list of lacing values and returns `count`, `body_length`,
`has_continuation`, `cont_count`, `continued_segments`, `packet_count`,
`ends_packet`, and `last`. A lacing value of `255` marks a packet that continues
into the next segment; any value below `255` ends the current packet. Tables
larger than 255 entries are rejected. By convention an empty lacing table reports
`ends_packet: yes` because it leaves no packet open, even though it contains no
packet itself.

### `build_page(options)`

Serializes a page and returns a list of bytes with the checksum filled in. The
options record accepts:

- `body` (also `data` or `payload`)
- `segments` (also `lacing` or `segment_table`); when omitted they are derived
  from the body in 255-byte chunks with a terminating zero lacing when a lacing
  slot remains. A 65,025-byte body therefore derives 255 continuation lacing
  values and leaves the packet open rather than adding an impossible 256th value.
- `header_type` (`0` to `7`), or the booleans `continued`, `bos`, and `eos`
- `granule_position` (signed `-1` through `2^63-1`, or an unsigned
  `0` through `2^64-1` bit pattern), `serial`, and `sequence`
- `version` (default `0`) and `end_packet` (default `yes`)

Lacing tables with more than 255 entries, lacing sums that disagree with the
body length, reserved header-type bits, and out-of-range field values raise a
catchable `media_ogg_page:` `Runtime` error.
