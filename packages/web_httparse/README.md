# web_httparse

A pure Redblue HTTP/1.x message parser ported from the battle-tested
[`httparse`](https://github.com/seanmonstar/httparse) Rust crate. It parses
request lines, status lines, and header blocks while returning byte spans into
the original input. No capabilities, filesystem access, network access, FFI, or
native shims are used.

## Import

```redblue
import web_httparse
```

The package ships `modules/web_httparse.rbl`, which resolves
`import web_httparse` when tests or programs run from the package root.

## Result shape

Every public parse function returns a record rather than raising:

- `status` is `"complete"`, `"partial"`, or `"error"`.
- `ok`, `complete`, and `partial` are boolean convenience fields.
- `consumed` is the number of input bytes consumed.
- `error` is `nothing` on success or partial input, and a structured record
  `{code, message, reason, position, detail}` on a hard error.
- `error_code` repeats the error code for convenient branching.

A `partial` result means the buffer ended before the message could be completed;
it is never reported as an error. Callers can feed more bytes and retry.

## API

### `parse_request_line(input, options?)`

Parses `METHOD SP request-target SP HTTP-version`. `method`, `target`, `path`,
`uri`, `version`, `version_major`, and `version_minor` are returned together with
`method_span` and `target_span` byte offsets. The method must be a valid RFC 9110
token. HTTP/1.x versions are accepted.

Line framing is strict CRLF by default: a bare LF returns `error_code:
"bare_lf"`. Pass `{allow_lf: yes}` (or `{strict_crlf: no}`) to opt into legacy
LF-only framing. `input` may be text or a byte list; byte lists accept only
finite integers `0..255` and reject other elements with `invalid_byte` rather
than coercing them. Oversized inputs return `input_too_large`.

```redblue
set line to web_httparse.parse_request_line("GET / HTTP/1.1\r\n")
line.method            // "GET"
line.target            // "/"
line.version           // "HTTP/1.1"
line.consumed          // 16
```

### `parse_status_line(input, options?)`

Parses `HTTP-version SP status-code SP reason-phrase`. It returns `code`,
`status_code`, `reason`, `reason_phrase`, version fields, spans, and `consumed`.
It follows the same strict CRLF default and opt-in `{allow_lf: yes}` option as
`parse_request_line`.

```redblue
set line to web_httparse.parse_status_line("HTTP/1.1 404 Not Found\r\n")
line.code              // 404
line.reason            // "Not Found"
```

### `parse_headers(input, options?)`

Parses a bare header block up to and including the terminating empty line. It
returns `headers`, `count`, `header_count`, and `consumed`. Each header record
contains `name`, `value`, `name_span`, `value_span`, `value_span_kind`,
`value_segments`, `name_start`, `name_end`, `value_start`, `value_end`, `index`,
and `folded`.

All spans and `consumed` are offsets into the decoded byte stream, not text
character indexes. For ASCII inputs they are identical to text indexes; for
non-ASCII text, slice `bytes.from_text(input)` (or pass a byte list) using the
returned spans. `name_bytes`/`value_bytes` always expose the raw bytes.

For a folded header, `value` and `value_bytes` are the normalized value with a
single space between continuation segments (invalid UTF-8 values are exposed
only through raw bytes with `value_utf8_valid: no` and `value: ""`), while `value_span` (and
`value_start`/`value_end`) covers the contiguous raw source range including
CRLF and fold whitespace. In that case `value_span_kind` is `"raw_folded"` and
`value_segments` lists the contiguous spans of each non-whitespace segment that
contributed to the normalized value. Unfolded headers have
`value_span_kind: "exact"` and `value_span` matches `value_bytes` directly.

Strict headers-only parsing is the default: start lines are not sniffed or
silently skipped, so a forged `GET ...` or `HTTP/1.x ...` first line is rejected
as a malformed header. For complete messages, pass an explicit mode or offset:

- `{skip_start_line: yes}` (or `{start_line: "skip"}`, `{mode: "message"}`) skips
  only a syntactically complete request-line or status-line prefix.
- `{offset: byte_offset}` starts at an already-parsed byte offset that must be
  `0` or the start of a header line (immediately after CRLF, or after LF when
  `allow_lf` is enabled); offsets inside a line or between CR and LF return
  `invalid_offset`.
- `{headers_only: yes}` forces headers-only even if `skip_start_line` is set.
- `{allow_lf: yes}` opts into LF-only framing; otherwise a bare LF returns
  `bare_lf`.

`parse_headers_only` / `parse_headers_strict` and `parse_message_headers` are
explicit aliases for the two modes. The options record may also contain a header
limit: `max_headers` or `limit` (a number or record field), defaulting to
`MAX_HEADERS` (1024) and capped at `MAX_HEADER_COUNT` (65536). Invalid limits
fall back safely without raising.

- CRLF is required by default; a bare CR returns `bare_cr` and a bare LF returns
  `bare_lf`.
- A bare CR, NUL in a name or value, C0 controls other than HTAB, and DEL are
  rejected with structured errors.
- Header names must match the RFC 9110 token grammar; spaces, colons used as
  name characters, and NUL are rejected.
- Duplicate headers are preserved in input order.
- Obs-fold continuation lines are appended to the previous header value with a
  single space in linear time. A continuation without a previous header is an
  error.
- Start-line skipping fails closed: a line that is not a valid request-line or
  status-line returns an error (`missing_colon`) instead of being reinterpreted
  as a header; partial lines return `partial` and malformed line endings return
  `bare_lf`/`bare_cr`.
- Text input is converted to UTF-8 in bounded chunks and rejected with
  `input_too_large` as soon as the byte budget is exceeded, preventing hostile
  multi-byte text from expanding into an oversized temporary allocation.
- Oversized header lists return `error_code: "too_many_headers"` for framing
  validators and the parser; lookup helpers inspect the full list.
- Partial and error results expose only committed headers, never an uncommitted
  pending header whose value could still change with more input.
- Non-list/non-text input and invalid byte elements return `invalid_input` or
  `invalid_byte`; malformed offsets return `invalid_offset`.

```redblue
set parsed to web_httparse.parse_headers("Host: x\r\n\r\n")
parsed.count           // 1
parsed.consumed        // 11
parsed.headers[0].name // "Host"
parsed.headers[0].value // "x"
set message to web_httparse.parse_headers("GET / HTTP/1.1\r\nHost: x\r\n\r\n", {skip_start_line: yes})
message.consumed       // 27
```

### `find_header(headers, name)`

Returns the first matching header record, comparing names case-insensitively.
`headers` may be a header list or a parse result record. Records whose `name` or
`value` is not text are skipped without raising. Returns `nothing` when there is
no match.

### `header_values(headers, name)`

Returns every text value for a header name in input order. Duplicate headers are
not collapsed. Records whose `name` or `value` is not text are skipped without
raising.

### `validate_token(value)`

Returns `yes` when the text or byte list is a non-empty RFC 9110 token and `no`
otherwise. Spaces, tabs, colons, separators, NUL, DEL, and non-token control
bytes are rejected. Byte lists with fractional, out-of-range, or non-byte
elements are rejected with `no`. The function never raises.

### Framing and smuggling helpers

- `parse_content_length(value)` parses a single decimal Content-Length value
  (text or byte list, optional surrounding OWS). Non-digits, commas, signs, and
  malformed containers return `invalid_content_length`; values above
  `9007199254740991` return `content_length_overflow`.
- `content_length(headers)` resolves duplicate headers and comma-separated lists,
  accepts a parse-result record, decodes byte-list values consistently, and
  reports `conflicting_content_length` when values disagree. Any present but
  malformed `Content-Length` record fails closed with `invalid_content_length`.
- `content_length(headers)` and `has_transfer_encoding(headers)` inspect raw
  `value_bytes` when present (falling back to text `value` or byte-list `value`),
  so accepted invalid-UTF-8/obs-text fields are never silently treated as empty.
  `has_transfer_encoding` returns `yes` for any non-OWS raw value byte, including
  invalid UTF-8, and fails closed (`yes`) for malformed or oversized TE records.
- `find_header` and `header_values` inspect every list entry without truncation,
  skip malformed records, and refuse records with invalid-UTF-8 values rather
  than returning a truncated text value.
- Direct helper calls are bounded: header lists are capped at
  `MAX_HEADER_COUNT`, values at `MAX_HEADER_VALUE_LENGTH`, comma-separated parts
  at `MAX_CONTENT_LENGTH_PARTS`/`MAX_TRANSFER_ENCODING_PARTS`, names at
  `MAX_HEADER_NAME_LENGTH`, and case-insensitive name comparisons never convert
  an unbounded string. Oversized framing values return `header_value_too_long`;
  excessive comma lists return `too_many_content_lengths` or
  `too_many_transfer_encodings`.
- `smuggling_conflicts(headers)` reports framing ambiguities:
  `transfer_encoding_and_content_length`, `conflicting_content_length`,
  `invalid_content_length`, `content_length_overflow`,
  `invalid_transfer_encoding`, `duplicate_chunked`, and `chunked_not_final`.
  Transfer-Encoding framing fails closed unless the final transfer coding is
  `chunked` (non-chunked forms such as `gzip` return `chunked_not_final`).
- `validate_framing_headers(headers)` and its alias `validate_framing(headers)`
  summarize `content_length`, `has_content_length`, `has_transfer_encoding`,
  `chunked`, `transfer_encoding`, and `conflicts` with an `ok`/`status` result.

`parse_headers` can enforce these rules with `{reject_smuggling: yes}`,
`{strict_framing: yes}`, `{reject_framing_conflicts: yes}`, or `{strict: yes}`,
and can reject obs-fold with `{reject_obs_fold: yes}`,
`{strict_obs_fold: yes}`, `{allow_obs_fold: no}`, `{obs_fold: no}`, or
`{obs_fold: "reject"}` (returning `obs_fold_rejected`).

## Limits

- `MAX_HEADERS`: default header count limit, 1024.
- `MAX_HEADER_COUNT`: hard header count limit, 65536.
- `MAX_INPUT_LENGTH`: header-block input limit, 16 MiB.
- `MAX_LINE_LENGTH`: per-line limit, 65536 bytes (`line_too_large`).
- `MAX_HEADER_NAME_LENGTH`: header name limit, 16384 bytes
  (`header_name_too_long`).
- `MAX_HEADER_VALUE_LENGTH`: folded header value limit, 262144 bytes
  (`header_value_too_long`).
- `MAX_CONTINUATION_COUNT`: obs-fold continuations per header, 1024
  (`too_many_continuations`).
- `MAX_CONTENT_LENGTH_PARTS`: comma-separated Content-Length list parts per
  header, 1024 (`too_many_content_lengths`).
- `MAX_TRANSFER_ENCODING_PARTS`: comma-separated Transfer-Encoding list parts
  per header, 1024 (`too_many_transfer_encodings`).

## Attribution

The parser behaviour is modelled on `httparse` (MIT OR Apache-2.0), with
compatibility notes from `picohttpparser` (MIT), Go `net/http`
(BSD-3-Clause), `llhttp` (MIT), Python `h11` (MIT), and RFC 9110/RFC 9112.
The implementation is original pure Redblue.
