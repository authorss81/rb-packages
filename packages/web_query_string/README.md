# web_query_string

A pure Redblue URL query string parser and encoder. It decodes and encodes
`application/x-www-form-urlencoded` query strings, percent-encodes individual
URL components, and merges parameter collections without any host-language
calls, filesystem access, or network access.

## Import

```redblue
import web_query_string
```

## API

### `encode_component(value)`

Percent-encodes a URL component using RFC 3986 rules. Unreserved bytes
`A-Z a-z 0-9 - . _ ~` are kept, every other byte is written as uppercase
hexadecimal, and a space becomes `%20`. Non-text values are converted with
`to_text`. A literal `+` is encoded as `%2B`.

```redblue
web_query_string.encode_component("a b/c?d=e&f")
// "a%20b%2Fc%3Fd%3De%26f"
```

### `decode_component(value)`

Decodes percent escapes into text. A `+` is preserved because it is a literal
plus in a generic URL component; use `parse_query` or `decode_query_component`
for form-style decoding.

```redblue
web_query_string.decode_component("caf%C3%A9%20a+b")
// "café a+b"
```

### `encode_query_component(value)` / `decode_query_component(value)`

Form-style codec for a single query key or value. A space becomes `+` when
encoding, and `+` becomes a space when decoding. Other bytes follow the same
percent-encoding rules as `encode_component`.

```redblue
web_query_string.encode_query_component("hello world")
// "hello+world"
web_query_string.decode_query_component("hello+world")
// "hello world"
```

### `parse_query(query)`

Decodes a query string into a record whose fields are the decoded names. A
leading `?` is optional, a missing `=` means an empty value, `+` becomes a
space, empty `&` segments are ignored, and duplicate names keep the last value.
Empty or `nothing` input returns an empty record.

```redblue
set query to web_query_string.parse_query("?q=hello+world&name=caf%C3%A9")
// query.q    -> "hello world"
// query.name -> "café"
```

### `parse_query_pairs(query)`

Like `parse_query`, but returns an ordered list of `[key, value]` pairs and
preserves duplicate names. This is useful when the order or repeated keys
matter.

```redblue
web_query_string.parse_query_pairs("tag=red&tag=blue")
// [["tag", "red"], ["tag", "blue"]]
```

### `build_query(input)`

Encodes a record, a list of `[key, value]` pairs, or a list of
`{key: ..., value: ...}` records. The result is `key=value` pairs joined by
`&`. Spaces become `+`, unreserved bytes are kept, every other byte is
percent-encoded as uppercase hexadecimal, a list value expands into one pair
per item, and a `nothing` value becomes an empty value. `nothing` input returns
an empty string.

```redblue
web_query_string.build_query({q: "hello world", tag: ["red", "blue"]})
// "q=hello+world&tag=red&tag=blue"
```

### `merge_params(base, overlay)`

Merges two parameter collections and returns a record. Each argument may be a
record, an ordered pair list, a query string, a list of records/query strings,
or `nothing`. Values in `overlay` replace values with the same name in `base`;
keys from `base` keep their order and new keys are appended in `overlay` order.
When the first argument is a list of records/query strings, they are merged
from left to right, so later collections win. List values are preserved and are
expanded later by `build_query`.

```redblue
set merged to web_query_string.merge_params({a: "1", b: "2"}, "?b=20&c=3")
// merged.a -> "1"
// merged.b -> "20"
// merged.c -> "3"
web_query_string.build_query(merged)
// "a=1&b=20&c=3"
```

## Errors

Invalid input raises a catchable Redblue runtime error: non-text query strings,
invalid percent escapes, malformed `build_query`/`merge_params` input, and pair
items without both a key and a value. Use `try`/`catch` when the input is
untrusted.

## Attribution

RFC 3986 URI generic syntax; `application/x-www-form-urlencoded` semantics
modeled on Python `urllib.parse` (PSF-2.0), Go `net/url` (BSD-3-Clause), and the
WHATWG URL Standard. The implementation is original pure Redblue.

## Tests

```sh
rb test packages/web_query_string/tests/web_query_string_test.rb
```
