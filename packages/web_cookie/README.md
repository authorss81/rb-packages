# web_cookie

A pure Redblue HTTP cookie parser and `Set-Cookie` formatter. It parses the
semicolon-separated `Cookie` request header, reads individual cookie values, and
builds response headers with the standard attributes.

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

```redblue
import web_cookie
```

The package ships `modules/web_cookie.rb`, which resolves `import web_cookie`
when tests or programs run from the package root.

## API

### `parse_cookie_header(header)`

Parses a `Cookie` header into a record whose fields are the cookie names. An
optional `Cookie:` label is removed, surrounding whitespace is trimmed, and a
value wrapped in double quotes loses its quotes and backslash escapes. Entries
without `=` or without a name are ignored, as are `$`-prefixed reserved entries.
A `Set-Cookie:` line is accepted and only its first `name=value` pair is read, so
its attributes are not mistaken for cookies.

When a name occurs more than once, the last value wins. Non-text and empty
headers produce an empty record.

```redblue
set cookies to web_cookie.parse_cookie_header("Cookie: session=abc123; theme=dark")
cookies.session   // "abc123"
cookies.theme     // "dark"
keys(cookies)     // ["session", "theme"]
```

### `get_cookie_value(source, name)`

Returns the value for `name`, or `nothing` when it is absent. `source` may be a
raw header text, the record returned by `parse_cookie_header`, or a list of
`{name, value}` records or `[name, value]` pairs.

```redblue
web_cookie.get_cookie_value("session=abc123; theme=dark", "theme") // "dark"

set cookies to web_cookie.parse_cookie_header("session=abc123")
web_cookie.get_cookie_value(cookies, "session") // "abc123"
web_cookie.get_cookie_value(cookies, "missing") // nothing
```

### `format_set_cookie(name, value, options)`

Builds a `Set-Cookie` value from a name, a value, and an options record. Pass an
empty record or `nothing` when there are no attributes. Attribute names accept
snake_case and common camelCase spellings.

Supported options:

| Option | Output |
| --- | --- |
| `path` | `Path=...` |
| `domain` | `Domain=...` |
| `expires` | `Expires=...` (already-formatted date text) |
| `max_age` | `Max-Age=...` |
| `same_site` | `SameSite=Strict`, `Lax`, or `None` |
| `secure` | `Secure` when truthy |
| `http_only` | `HttpOnly` when truthy |
| `partitioned` | `Partitioned` when truthy |
| `priority` | `Priority=Low`, `Medium`, or `High` |
| `attributes` | Extra raw attribute strings appended in order |

A truthy flag is `yes`, `"yes"`, `"true"`, `"1"`, or `"on"`. A `SameSite` or
`priority` value is matched case-insensitively and written in canonical case.
Empty, `nothing`, and disabled attributes are omitted.

Attributes are emitted in this order: `Path`, `Domain`, `Expires`, `Max-Age`,
`SameSite`, `Secure`, `HttpOnly`, `Partitioned`, `Priority`, then any explicit
`attributes`.

```redblue
web_cookie.format_set_cookie("session", "abc", {
    path: "/app",
    max_age: 3600,
    same_site: "lax",
    secure: yes,
    http_only: yes
})
// "session=abc; Path=/app; Max-Age=3600; SameSite=Lax; Secure; HttpOnly"
```

The formatter writes the name and value as supplied; it does not percent-encode
or validate them.

## Tests

Run from the package directory so the module search path finds
`modules/web_cookie.rb`:

```sh
rb test tests/web_cookie_test.rb
```

## License

MIT
