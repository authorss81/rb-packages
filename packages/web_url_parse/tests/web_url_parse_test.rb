// Tests for the web_url_parse package.

test "web_url_parse: parse a full absolute URL"
    import web_url_parse as U
    set url to U.parse_url("HTTPS://User:pa%20ss@Example.COM:443/a/b?x=1&y=two#frag")
    expect url.scheme to be "https"
    expect url.username to be "User"
    expect url.password to be "pa%20ss"
    expect url.host to be "example.com"
    expect url.port to be 443
    expect url.path to be "/a/b"
    expect url.query to be "x=1&y=two"
    expect url.fragment to be "frag"
    expect url.query_params.x to be "1"
    expect url.query_params.y to be "two"
    expect url.href to be "https://User:pa%20ss@example.com:443/a/b?x=1&y=two#frag"
end

test "web_url_parse: parse preserves present-but-empty components"
    import web_url_parse as U
    set url to U.parse_url("https://example.com/path?#")
    expect url.scheme to be "https"
    expect url.host to be "example.com"
    expect url.path to be "/path"
    expect url.query to be ""
    expect url.fragment to be ""
    expect url.href to be "https://example.com/path?#"
end

test "web_url_parse: parse a relative reference"
    import web_url_parse as U
    set url to U.parse_url("../images/logo.png?size=2#top")
    expect url.scheme is nothing to be yes
    expect url.host is nothing to be yes
    expect url.port is nothing to be yes
    expect url.path to be "../images/logo.png"
    expect url.query to be "size=2"
    expect url.fragment to be "top"
    expect url.href to be "../images/logo.png?size=2#top"
end

test "web_url_parse: parse a scheme-relative URL"
    import web_url_parse as U
    set url to U.parse_url("//cdn.example.com/lib.js")
    expect url.scheme is nothing to be yes
    expect url.host to be "cdn.example.com"
    expect url.path to be "/lib.js"
    expect url.href to be "//cdn.example.com/lib.js"
end

test "web_url_parse: parse an IPv6 authority"
    import web_url_parse as U
    set url to U.parse_url("http://[2001:DB8::1]:8080/x")
    expect url.host to be "[2001:db8::1]"
    expect url.port to be 8080
    expect url.path to be "/x"
    expect url.href to be "http://[2001:db8::1]:8080/x"
end

test "web_url_parse: parse an opaque URL"
    import web_url_parse as U
    set url to U.parse_url("MAILTO:user@example.com?subject=hi")
    expect url.scheme to be "mailto"
    expect url.host is nothing to be yes
    expect url.path to be "user@example.com"
    expect url.query to be "subject=hi"
    expect url.href to be "mailto:user@example.com?subject=hi"
end

test "web_url_parse: parse an empty host and path"
    import web_url_parse as U
    set url to U.parse_url("file:///tmp/report.txt")
    expect url.scheme to be "file"
    expect url.host to be ""
    expect url.path to be "/tmp/report.txt"
    expect url.href to be "file:///tmp/report.txt"
end

test "web_url_parse: parse authority with no path"
    import web_url_parse as U
    set url to U.parse_url("http://example.com")
    expect url.host to be "example.com"
    expect url.path to be ""
    expect url.href to be "http://example.com"
end

test "web_url_parse: parse trims surrounding whitespace"
    import web_url_parse as U
    set url to U.parse_url("  https://example.com/x  ")
    expect url.href to be "https://example.com/x"
end

test "web_url_parse: parse decodes query parameters"
    import web_url_parse as U
    set url to U.parse_url("https://example.com/?a=1&b=two+words&c=%26")
    expect url.query_params.a to be "1"
    expect url.query_params.b to be "two words"
    expect url.query_params.c to be "&"
end

test "web_url_parse: parse rejects a non-text input"
    import web_url_parse as U
    set caught to no
    try
        set url to U.parse_url(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: parse rejects a non-numeric port"
    import web_url_parse as U
    set caught to no
    try
        set url to U.parse_url("http://example.com:http/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: parse rejects an out-of-range port"
    import web_url_parse as U
    set caught to no
    try
        set url to U.parse_url("http://example.com:65536/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: parse rejects an unclosed IPv6 host"
    import web_url_parse as U
    set caught to no
    try
        set url to U.parse_url("http://[2001:db8::1/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: encode_url_component keeps unreserved bytes"
    import web_url_parse as U
    expect U.encode_url_component("AZaz09-._~") to be "AZaz09-._~"
end

test "web_url_parse: encode_url_component percent-encodes reserved bytes"
    import web_url_parse as U
    expect U.encode_url_component("a b/c?d=e&f") to be "a%20b%2Fc%3Fd%3De%26f"
    expect U.encode_url_component("café") to be "caf%C3%A9"
    expect U.encode_url_component("") to be ""
end

test "web_url_parse: encode_url_component converts non-text values"
    import web_url_parse as U
    expect U.encode_url_component(42) to be "42"
end

test "web_url_parse: decode_url_component decodes escapes and keeps plus"
    import web_url_parse as U
    expect U.decode_url_component("caf%C3%A9%20a+b") to be "café a+b"
    expect U.decode_url_component("AZaz09-._~") to be "AZaz09-._~"
    expect U.decode_url_component("") to be ""
end

test "web_url_parse: encode and decode a component round trip"
    import web_url_parse as U
    set original to "a b&c=d/é"
    expect U.decode_url_component(U.encode_url_component(original)) to be original
end

test "web_url_parse: decode_url_component rejects invalid percent escapes"
    import web_url_parse as U
    set caught to no
    try
        U.decode_url_component("bad%2")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.decode_url_component("bad%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: build_query_string encodes a record"
    import web_url_parse as U
    expect U.build_query_string({q: "hello world"}) to be "q=hello+world"
    expect U.build_query_string({text: "AZaz09-._~"}) to be "text=AZaz09-._~"
    expect U.build_query_string({word: "café"}) to be "word=caf%C3%A9"
    expect U.build_query_string({n: 42}) to be "n=42"
end

test "web_url_parse: build_query_string encodes pairs and record items"
    import web_url_parse as U
    set pairs to [["a", "1 2"], {key: "b", value: "x&y"}]
    expect U.build_query_string(pairs) to be "a=1+2&b=x%26y"
end

test "web_url_parse: build_query_string expands list values"
    import web_url_parse as U
    expect U.build_query_string({tag: ["red", "blue"]}) to be "tag=red&tag=blue"
end

test "web_url_parse: build_query_string renders nothing as an empty value"
    import web_url_parse as U
    expect U.build_query_string({flag: nothing}) to be "flag="
    expect U.build_query_string(nothing) to be ""
end

test "web_url_parse: build_query_string rejects malformed input"
    import web_url_parse as U
    set caught to no
    try
        U.build_query_string(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.build_query_string([["only-key"]])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: build_query_string and parse_query_string round trip"
    import web_url_parse as U
    set encoded to U.build_query_string([["q", "hello world"], ["tag", "a&b"], ["word", "café"]])
    expect encoded to be "q=hello+world&tag=a%26b&word=caf%C3%A9"
    set decoded to U.parse_query_string(encoded)
    expect decoded.q to be "hello world"
    expect decoded.tag to be "a&b"
    expect decoded.word to be "café"
end

test "web_url_parse: parse_query_string keeps the last duplicate name"
    import web_url_parse as U
    set query to U.parse_query_string("a=1&a=2&b=3")
    expect query.a to be "2"
    expect query.b to be "3"
end

test "web_url_parse: parse_query_string handles bare keys and empty separators"
    import web_url_parse as U
    set query to U.parse_query_string("&&flag&odd=&&")
    expect query.flag to be ""
    expect query.odd to be ""
    expect length(keys(query)) to be 2
end

test "web_url_parse: parse_query_string handles empty and nothing input"
    import web_url_parse as U
    set empty to U.parse_query_string("")
    expect length(keys(empty)) to be 0
    set missing to U.parse_query_string(nothing)
    expect length(keys(missing)) to be 0
end

test "web_url_parse: parse_query_string rejects invalid escapes"
    import web_url_parse as U
    set caught to no
    try
        set query to U.parse_query_string("bad=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: format_url builds and round trips a URL"
    import web_url_parse as U
    set url to {scheme: "https", username: "user", password: "pw", host: "example.com", port: 8443, path: "/a/b", query: "x=1", fragment: "frag"}
    expect U.format_url(url) to be "https://user:pw@example.com:8443/a/b?x=1#frag"
    set parsed to U.parse_url("HTTP://User:Pw@Example.COM:8080/a/./b/../c?x=1#f")
    expect U.format_url(parsed) to be parsed.href
    set record_query to U.format_url({scheme: "https", host: "example.com", path: "/search", query: {q: "a b"}})
    expect record_query to be "https://example.com/search?q=a+b"
end

test "web_url_parse: format_url rejects a non-record"
    import web_url_parse as U
    set caught to no
    try
        U.format_url("https://example.com")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_parse: resolve_url resolves relative references"
    import web_url_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.resolve_url(base, "g") to be "http://a/b/c/g"
    expect U.resolve_url(base, "../g?x=1") to be "http://a/b/g?x=1"
    expect U.resolve_url(base, "/g") to be "http://a/g"
    expect U.resolve_url(base, "//other/x") to be "http://other/x"
    expect U.resolve_url(base, "#s") to be "http://a/b/c/d;p?q#s"
end

test "web_url_parse: resolve_url rejects a relative base"
    import web_url_parse as U
    set caught to no
    try
        U.resolve_url("../a", "b")
    catch error
        set caught to yes
    end
    expect caught to be yes
end
