# media_mp4_box — Delivery Ledger

Package: `packages/media_mp4_box` (pkg-media-123)
Scope: implement a pure Redblue ISO base media file format (ISO BMFF) box
parser with 32-bit sizes, 64-bit largesize, size-zero boxes, uuid extended
types, full-box version/flags, boundary-safe nested child iteration, and strict
rejection of malformed or overrunning input.

## Implementation

Source (`src/media_mp4_box.rbl`, exposed through the package
`modules/media_mp4_box.rb` symlink and the repository root
`modules/media_mp4_box.rb` symlink):

- `parse_box_header(data, offset, parent_end)` reads the big-endian 32-bit size
  and four-byte type. A size of `1` selects the 64-bit `largesize` header; a
  size of `0` resolves to the end of the supplied parent or file. A `uuid`
  type consumes a 16-byte extended type after the size/type/largesize fields.
  The returned record reports `size`, `declared_size`, `largesize`,
  `header_size`, `header_end`, `payload_offset`, `payload_size`,
  `end_offset`/`next`, `total_size`, `type`, `type_hex`, `uuid`,
  `uuid_text`, `uses_largesize`, `extends_to_end`, and the payload bytes.
  Four-character codes are decoded as UTF-8 when possible and otherwise
  exposed as a stable `0x`-prefixed hex spelling (for example the QuickTime
  copyright type `0xA9 6E 61 6D` becomes `0xa96e616d`), so non-UTF-8 types do
  not abort parsing.
- `try_parse_box_header` returns a structured `ok: no` record instead of
  raising.
- `read_full_box(data, offset, parent_end)` parses the envelope and then reads
  the full-box `version` (1 byte) and `flags` (24-bit big-endian). It exposes
  `body`/`body_data`/`full_box_payload` for the bytes after the version/flags
  fields.
- `iter_boxes(data, offset, parent_end)` walks every sibling box in the range
  and stops at the parent boundary. It also accepts a parsed parent box record,
  in which case iteration is constrained to that parent's payload start and end
  offset. A child whose declared size overruns the parent raises an error.
- `box_type(value, offset)` reads a four-character type from text, a byte list,
  a raw box, or a parsed box record. Records describing a uuid box return
  `"uuid"`.
- `validate_box_size(size, header_size, parent_end, offset, strict)` returns
  `yes` or `no`. It rejects sizes below the header (except size 0), sizes above
  the unsigned 64-bit maximum, offset-plus-size overflow, and sizes that exceed
  the parent. `strict = yes` raises instead of returning `no`;
  `try_validate_box_size` returns a structured record.

All size arithmetic uses the Redblue arbitrary-precision `decimal` type so
64-bit values are compared exactly. Every byte read is checked against the
supplied buffer length and the effective parent limit, so malformed input can
never read past the buffer.

## Tests

`tests/media_mp4_box_test.rbl` — 31 tests covering:

- Standard 32-bit size box with exact header, payload, and end offsets.
- 64-bit largesize box with the 16-byte header.
- Size-zero box resolved against the file end and an explicit parent end.
- uuid box with all 16 extended type bytes and the canonical uuid text.
- Text buffers and options records as input.
- Full-box version/flags and body extraction, including empty bodies.
- Sibling and nested child iteration, sibling iteration from a parsed parent
  record, and an empty parent range.
- Rejection of sizes smaller than the standard, largesize, or uuid header.
- Rejection of truncated size/type, largesize, uuid, payload, and full-box
  version/flags fields.
- Rejection of boxes exceeding the file or an explicit parent boundary.
- Rejection of 64-bit offset-plus-size overflow.
- Rejection of a child overrunning its parent during `iter_boxes`.
- `box_type` for text, byte lists, raw boxes, offsets, and records, plus
  malformed input rejection.
- `validate_box_size` acceptance and rejection across standard, largesize,
  size-zero, parent-boundary, negative, fractional, string, missing, decimal
  u64 maximum, and u64-overflow cases.
- Record form, strict mode, and `try_validate_box_size`.
- Malformed offsets, out-of-range offsets, non-byte inputs, and non-integer
  byte values.
- Non-UTF-8 QuickTime four-character types decoded through the `0x` hex
  fallback with `type_hex` and `type_bytes` preserved.
- Combined 64-bit largesize plus uuid header, size-zero uuid boxes, uuid
  full boxes, nested iteration from a child record, whole-buffer iteration,
  trailing size-zero siblings, empty payload boxes, and exact unsigned 64-bit
  end-offset boundaries.

## Verification

- `rb test tests/media_mp4_box_test.rbl` from the package directory: 31/31
  passing, exit 0.
- `bash ops-core/verify.sh media_mp4_box target-repo` from the ops repository
  root: `[PASS]`, exit 0.
- `rb lint` on both the source and test files: exit 0.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Wire-format behavior follows ISO/IEC 14496-12 and was cross-checked against
abema/go-mp4 (MIT), GPAC mp4box.js (BSD-3-Clause), and the Rust mp4 crate
(MIT). The implementation is original pure Redblue with no upstream source
code, FFI shims, or external processes.
