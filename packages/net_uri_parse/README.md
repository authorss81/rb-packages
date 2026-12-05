# net_uri_parse

Pure Redblue RFC 3986 URI parsing, normalization, reference joining, and query decoding.

## Install

```toml
[dependencies]
net_uri_parse = "0.1.0"
```

## Usage

```redblue
import net_uri_parse as URI

set parsed to URI.parse_uri("HTTPS://user:pw@Example.COM:443/a/./b/../c?x=1&y=two#top")
expect parsed.scheme to be "https"
expect parsed.host to be "example.com"
expect parsed.path to be "/a/./b/../c"

expect URI.normalize_uri("HTTPS://Example.COM:443/a/./b/../c?x=%41") to be "https://example.com/a/c?x=A"
expect URI.join_uri("http://a/b/c/d;p?q", "../g?x=1") to be "http://a/b/g?x=1"
expect URI.query_pairs("?tag=red&tag=blue&q=hello+world") to be [["tag", "red"], ["tag", "blue"], ["q", "hello world"]]
```

## API

### `parse_uri(uri)`

Parses a URI reference into a record with these fields:

| Field | Meaning |
| --- | --- |
| `scheme` | Lowercase scheme, or `nothing` |
| `authority` | Raw authority, or `nothing` when no `//` was present |
| `userinfo` | Raw user-info component, or `nothing` |
| `username` | User name portion of user-info, or `nothing` |
| `password` | Password portion of user-info, or `nothing` |
| `host` | Lowercase host, with IPv6 brackets preserved, or `nothing` |
| `port` | Numeric port in `0..65535`, or `nothing` |
| `path` | Path component (may be empty) |
| `query` | Query without the leading `?`, or `nothing` |
| `fragment` | Fragment without the leading `#`, or `nothing` |
| `query_params` | Record of decoded query names to their last value |
| `query_pairs` | Ordered list of decoded `[name, value]` pairs |
| `href` | Re-serialized URI |

Malformed ports, out-of-range ports, malformed IP literals (IPv6, embedded IPv4, zone identifiers, and IPvFuture), unclosed IPv6 brackets, and non-text input are rejected with a catchable runtime failure. IPv6 zone identifiers require the RFC 6874 `%25` separator followed by one or more unreserved characters or percent-encoded octets, and incomplete or non-hex percent escapes in user-info, path, query, or fragment are rejected.

### `normalize_uri(uri_or_record)`

Applies RFC 3986 syntax-based normalization to a text URI or to a record returned by `parse_uri`:

- lowercases the scheme and host;
- removes the default port for `http`, `https`, `ftp`, `ws`, and `wss`;
- decodes percent-encoded unreserved characters and uppercases remaining escapes;
- removes `.` and `..` path segments while preserving leading `../` and trailing separators in relative paths;

### `join_uri(base, reference)`

Resolves a URI reference against a base URI using RFC 3986 section 5.2, including authority replacement, query inheritance, fragment replacement, and dot-segment removal. When the base is itself relative (no scheme or authority), excess `..` segments are clamped at the root while the resolved path stays relative.

### `query_pairs(query)`

Decodes an `application/x-www-form-urlencoded` query into an ordered list of `[name, value]` pairs. A leading `?` is accepted, `+` becomes a space, duplicate names are preserved, bare names become empty values, and invalid percent escapes are rejected.

### `format_uri(record)`

Serializes a record with the component fields used by `parse_uri`.

## License

MIT. See `rb.toml` for upstream attribution.
