# web_url_parse

A pure Redblue URL parser and codec. It splits absolute, relative, and
scheme-relative references into their components, percent-encodes and decodes
URL components, and builds `application/x-www-form-urlencoded` query strings.

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

```redblue
import web_url_parse
```

## API

### `parse_url(raw)`

Parses a URL and returns a record with these fields:

| Field | Meaning |
| --- | --- |
| `scheme` | Lowercase scheme, or `nothing` when absent |
| `username` | Userinfo name, or `nothing` when absent |
| `password` | Userinfo password, or `nothing` when absent |
| `host` | Lowercase host, `""` for an empty authority, or `nothing` when absent |
| `port` | Numeric port in `0..65535`, or `nothing` when absent |
| `path` | Path text, possibly empty |
| `query` | Query text without `?`, or `nothing` when absent |
| `fragment` | Fragment text without `#`, or `nothing` when absent |
| `query_params` | Decoded query names and values as a record |
| `href` | The URL rebuilt by `format_url` |

Parsing distinguishes a missing component from a present-but-empty one:
`https://example.com/path?#` has `query` and `fragment` both set to `""`.
Surrounding whitespace is trimmed. The scheme and host are lowercased; the
userinfo, path, query, and fragment text is otherwise preserved. IPv6 hosts keep
their enclosing brackets. A numeric port is stored as a number.

```redblue
set url to web_url_parse.parse_url("HTTPS://User:pw@Example.COM:8443/a/b?x=1#top")
// url.scheme       -> "https"
// url.host         -> "example.com"
// url.port         -> 8443
// url.query        -> "x=1"
// url.query_params.x -> "1"
// url.href         -> "https://User:pw@example.com:8443/a/b?x=1#top"
```

### `encode_url_component(value)`

Percent-encodes a text component. Unreserved bytes
`A-Z a-z 0-9 - . _ ~` are kept, a space becomes `%20`, and every other byte is
written as uppercase hexadecimal. Non-text values are converted with `to_text`.

```redblue
web_url_parse.encode_url_component("a b/c")
// "a%20b%2Fc"
```

### `decode_url_component(value)`

Decodes percent escapes into text. A `+` is preserved because it is a literal
plus in a URL component; use `parse_query_string` for form-style decoding.

```redblue
web_url_parse.decode_url_component("caf%C3%A9%20a+b")
// "café a+b"
```

### `build_query_string(input)`

Encodes a record, a list of `[key, value]` pairs, or a list of
`{key: ..., value: ...}` records. The result is `key=value` pairs joined by `&`.
Spaces become `+`; unreserved bytes are kept; every other byte is percent-encoded
as uppercase hexadecimal. A list value is expanded into one pair per item, and a
`nothing` value becomes an empty value.

```redblue
web_url_parse.build_query_string({q: "hello world", tag: ["red", "blue"]})
// "q=hello+world&tag=red&tag=blue"
```

### `parse_query_string(query)`

Decodes a query string into a record whose fields are the decoded names.
Missing `=` means an empty value, `+` becomes a space, and duplicate names keep
the last value. Empty separators are ignored.

```redblue
set query to web_url_parse.parse_query_string("q=hello+world&name=caf%C3%A9")
// query.q    -> "hello world"
// query.name -> "café"
```

### `format_url(parts)`

Builds a URL from a record in the shape `parse_url` returns. Missing fields are
omitted; empty fields are kept. A query supplied as a record or list of pairs is
encoded with `build_query_string`.

```redblue
web_url_parse.format_url({scheme: "https", host: "example.com", path: "/search", query: {q: "a b"}})
// "https://example.com/search?q=a+b"
```

### `resolve_url(base, reference)`

Resolves `reference` against an absolute `base` and returns the absolute URL as
text. It handles absolute references, scheme-relative references, query-only and
fragment-only references, path merging, and `.`/`..` segment removal.

```redblue
web_url_parse.resolve_url("http://a/b/c/d;p?q", "../g?x=1")
// "http://a/b/g?x=1"
```

## Errors

Invalid input raises a catchable Redblue runtime error: non-text URLs, malformed
or out-of-range ports, unclosed IPv6 brackets, invalid percent escapes, and query
values that are neither records nor pair lists. Use `try`/`catch` when the input
is untrusted.

## Scope

The package does not perform IDNA/punycode conversion, default-port removal, or
automatic percent-encoding of the path and userinfo. `parse_url` keeps those
components as text; the component and query functions handle encoding
explicitly.

## Attribution

RFC 3986 URI generic syntax; codec semantics modeled on Python `urllib.parse`
(PSF-2.0), Go `net/url` (BSD-3-Clause), and the WHATWG URL Standard. The
implementation is original pure Redblue.

## Tests

```sh
rb test packages/web_url_parse/tests/web_url_parse_test.rb
```
