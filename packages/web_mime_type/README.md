# web_mime_type

Pure-Redblue MIME type lookup and extension resolution.

## Installation

The package lives at `packages/web_mime_type` and is imported by module name:

```redblue
import web_mime_type
```

## API

### `lookup_type(value)`

Resolves an extension, filename, path, URL path, or media type to a canonical
media type. A leading dot, surrounding whitespace, query string, fragment, path,
parameters, and letter case are ignored. Unknown values return `nothing`.

```redblue
lookup_type("html")                        // "text/html"
lookup_type(".CSS")                        // "text/css"
lookup_type("/srv/site/data.json")         // "application/json"
lookup_type("photo.jpeg")                  // "image/jpeg"
lookup_type("archive.tar.gz")              // "application/gzip"
lookup_type("image/svg+xml")               // "image/svg+xml"
lookup_type("text/html; charset=utf-8")    // "text/html"
lookup_type("nope")                        // nothing
```

### `extensions_for(value)`

Returns every known extension for a media type, without dots and in registry
order. Parameters and letter case are ignored. Unknown media types return an
empty list.

```redblue
extensions_for("image/jpeg")               // ["jpg", "jpeg", "jpe"]
extensions_for("text/html")                // ["html", "htm"]
extensions_for("TEXT/HTML; charset=utf-8") // ["html", "htm"]
extensions_for("application/x-unknown")    // []
```

### `charset_for(value)`

Returns the effective charset for a media type or full `Content-Type` header.
An explicit `charset` parameter wins (quoted values are unquoted and lower-cased);
otherwise textual media types default to `utf-8`. Binary and invalid media types
return `nothing`.

```redblue
charset_for("text/html")                       // "utf-8"
charset_for("text/plain; charset=ISO-8859-1")  // "iso-8859-1"
charset_for("application/xml; charset=\"UTF-16\"") // "utf-16"
charset_for("application/json")                // "utf-8"
charset_for("image/png")                       // nothing
```

### `is_text(value)`

Returns `yes` for textual media types and `no` otherwise. It recognises every
`text/*` type, JSON/XML/YAML/TOML families (including `+json` and `+xml` suffixes),
JavaScript, GraphQL, SQL, RTF, URL-encoded forms, NDJSON, and SVG.

```redblue
is_text("text/plain")                 // yes
is_text("application/problem+json")   // yes
is_text("image/svg+xml")              // yes
is_text("image/png")                  // no
is_text("garbage")                    // no
```

### `normalize_type(value)`

Normalises a media type or `Content-Type` header to lower-case `type/subtype`,
dropping parameters and whitespace. Malformed values return `nothing`.

```redblue
normalize_type("  Text/HTML ; charset=utf-8 ") // "text/html"
normalize_type("Application/JSON")             // "application/json"
normalize_type("text/")                        // nothing
normalize_type("not a media type")             // nothing
```

## Registry coverage

The built-in table covers common IANA media types for text, applications,
archives, office documents, fonts, images, audio, and video, with common
extension aliases such as `htm`, `jpeg`, `tif`, `yml`, `mjs`, and `cjs`.

## Attribution

Registry data is derived from the public `mime-db` dataset (MIT). Behaviour is
modelled on Python's `mimetypes` module (PSF-2.0) and Go's `net/http/mime`
package (BSD-3-Clause). The implementation is original pure Redblue.

## Tests

```sh
rb test tests/web_mime_type_test.rb
```
