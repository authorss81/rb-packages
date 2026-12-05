test "lookup_type resolves common extensions"
    import web_mime_type
    expect web_mime_type.lookup_type("html") to be "text/html"
    expect web_mime_type.lookup_type(".css") to be "text/css"
    expect web_mime_type.lookup_type("JSON") to be "application/json"
    expect web_mime_type.lookup_type("photo.jpeg") to be "image/jpeg"
    expect web_mime_type.lookup_type("archive.tar.gz") to be "application/gzip"
    expect web_mime_type.lookup_type("/tmp/report.PDF") to be "application/pdf"
end

test "lookup_type handles aliases, paths, and headers"
    import web_mime_type
    expect web_mime_type.lookup_type("htm") to be "text/html"
    expect web_mime_type.lookup_type("jpeg") to be "image/jpeg"
    expect web_mime_type.lookup_type("jpe") to be "image/jpeg"
    expect web_mime_type.lookup_type("tif") to be "image/tiff"
    expect web_mime_type.lookup_type("yml") to be "application/yaml"
    expect web_mime_type.lookup_type("mjs") to be "text/javascript"
    expect web_mime_type.lookup_type("webmanifest") to be "application/manifest+json"
    expect web_mime_type.lookup_type("file.name.html#fragment") to be "text/html"
    expect web_mime_type.lookup_type("file.html?raw=1") to be "text/html"
    expect web_mime_type.lookup_type("text/html; charset=utf-8") to be "text/html"
    expect web_mime_type.lookup_type("image/svg+xml") to be "image/svg+xml"
end

test "lookup_type returns nothing for unknown or invalid input"
    import web_mime_type
    expect web_mime_type.lookup_type("nope") to be nothing
    expect web_mime_type.lookup_type("") to be nothing
    expect web_mime_type.lookup_type("file.") to be nothing
    expect web_mime_type.lookup_type("text/") to be nothing
    expect web_mime_type.lookup_type(nothing) to be nothing
    expect web_mime_type.lookup_type(42) to be nothing
end

test "extensions_for returns canonical and alias extensions"
    import web_mime_type
    set jpeg_exts to web_mime_type.extensions_for("image/jpeg")
    expect length(jpeg_exts) to be 3
    expect jpeg_exts[0] to be "jpg"
    expect jpeg_exts[1] to be "jpeg"
    expect jpeg_exts[2] to be "jpe"

    set html_exts to web_mime_type.extensions_for("TEXT/HTML; charset=utf-8")
    expect length(html_exts) to be 2
    expect html_exts[0] to be "html"
    expect html_exts[1] to be "htm"

    set json_exts to web_mime_type.extensions_for("application/json")
    expect json_exts[0] to be "json"
    expect json_exts[1] to be "map"

    set js_exts to web_mime_type.extensions_for("text/javascript")
    expect length(js_exts) to be 3
    expect js_exts[0] to be "js"
    expect js_exts[1] to be "mjs"
    expect js_exts[2] to be "cjs"
end

test "extensions_for returns empty lists for unknown or invalid input"
    import web_mime_type
    expect length(web_mime_type.extensions_for("application/x-unknown")) to be 0
    expect length(web_mime_type.extensions_for("garbage")) to be 0
    expect length(web_mime_type.extensions_for("")) to be 0
    expect length(web_mime_type.extensions_for(nothing)) to be 0
    expect length(web_mime_type.extensions_for(42)) to be 0
end

test "charset_for returns explicit and default charsets"
    import web_mime_type
    expect web_mime_type.charset_for("text/html") to be "utf-8"
    expect web_mime_type.charset_for("text/plain; charset=ISO-8859-1") to be "iso-8859-1"
    expect web_mime_type.charset_for("application/json") to be "utf-8"
    expect web_mime_type.charset_for("application/xml; charset=\"UTF-16\"") to be "utf-16"
    expect web_mime_type.charset_for("application/problem+json") to be "utf-8"
    expect web_mime_type.charset_for("image/svg+xml") to be "utf-8"
end

test "charset_for handles whitespace, case, and repeated parameters"
    import web_mime_type
    expect web_mime_type.charset_for("  Text/HTML ; Charset = \"UTF-8\" ") to be "utf-8"
    expect web_mime_type.charset_for("text/plain; charset=utf-8; charset=ascii") to be "utf-8"
    expect web_mime_type.charset_for("text/html; charset=") to be "utf-8"
    expect web_mime_type.charset_for("text/html; charset=\"\"") to be "utf-8"
end

test "charset_for returns nothing for binary or invalid input"
    import web_mime_type
    expect web_mime_type.charset_for("image/png") to be nothing
    expect web_mime_type.charset_for("application/pdf") to be nothing
    expect web_mime_type.charset_for("video/mp4") to be nothing
    expect web_mime_type.charset_for("nope") to be nothing
    expect web_mime_type.charset_for("") to be nothing
    expect web_mime_type.charset_for(nothing) to be nothing
    expect web_mime_type.charset_for(42) to be nothing
end

test "is_text recognises textual media types"
    import web_mime_type
    expect web_mime_type.is_text("text/html") to be yes
    expect web_mime_type.is_text("text/whatever") to be yes
    expect web_mime_type.is_text("application/json") to be yes
    expect web_mime_type.is_text("application/problem+json") to be yes
    expect web_mime_type.is_text("application/geo+json") to be yes
    expect web_mime_type.is_text("application/xhtml+xml") to be yes
    expect web_mime_type.is_text("image/svg+xml") to be yes
    expect web_mime_type.is_text("application/x-www-form-urlencoded") to be yes
    expect web_mime_type.is_text("application/x-ndjson") to be yes
end

test "is_text rejects binary and invalid media types"
    import web_mime_type
    expect web_mime_type.is_text("application/octet-stream") to be no
    expect web_mime_type.is_text("image/png") to be no
    expect web_mime_type.is_text("video/mp4") to be no
    expect web_mime_type.is_text("application/pdf") to be no
    expect web_mime_type.is_text("garbage") to be no
    expect web_mime_type.is_text("html") to be no
    expect web_mime_type.is_text("") to be no
    expect web_mime_type.is_text(nothing) to be no
    expect web_mime_type.is_text(42) to be no
end

test "normalize_type lower-cases and drops parameters"
    import web_mime_type
    expect web_mime_type.normalize_type("  Text/HTML ; charset=utf-8 ") to be "text/html"
    expect web_mime_type.normalize_type("Application/JSON") to be "application/json"
    expect web_mime_type.normalize_type("image/svg+xml") to be "image/svg+xml"
    expect web_mime_type.normalize_type("text/html; charset=") to be "text/html"
end

test "normalize_type rejects malformed values"
    import web_mime_type
    expect web_mime_type.normalize_type("") to be nothing
    expect web_mime_type.normalize_type("garbage") to be nothing
    expect web_mime_type.normalize_type("text/") to be nothing
    expect web_mime_type.normalize_type("/html") to be nothing
    expect web_mime_type.normalize_type("text/html/extra") to be nothing
    expect web_mime_type.normalize_type("text/plain text") to be nothing
    expect web_mime_type.normalize_type(nothing) to be nothing
    expect web_mime_type.normalize_type(42) to be nothing
end

test "extension and media type round trips"
    import web_mime_type
    expect web_mime_type.lookup_type(web_mime_type.extensions_for("image/webp")[0]) to be "image/webp"
    expect web_mime_type.lookup_type(web_mime_type.extensions_for("text/csv")[0]) to be "text/csv"
    expect web_mime_type.lookup_type(web_mime_type.extensions_for("application/pdf")[0]) to be "application/pdf"
    expect web_mime_type.lookup_type(web_mime_type.extensions_for("video/mp4")[0]) to be "video/mp4"
end

test "registry covers archives, fonts, media, and documents"
    import web_mime_type
    expect web_mime_type.lookup_type("zip") to be "application/zip"
    expect web_mime_type.lookup_type("7z") to be "application/x-7z-compressed"
    expect web_mime_type.lookup_type("epub") to be "application/epub+zip"
    expect web_mime_type.lookup_type("woff2") to be "font/woff2"
    expect web_mime_type.lookup_type("wasm") to be "application/wasm"
    expect web_mime_type.lookup_type("avif") to be "image/avif"
    expect web_mime_type.lookup_type("flac") to be "audio/flac"
    expect web_mime_type.lookup_type("mkv") to be "video/x-matroska"
    expect web_mime_type.lookup_type("docx") to be "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
end
