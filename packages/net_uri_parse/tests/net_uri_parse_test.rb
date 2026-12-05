test "net_uri_parse: parse a full absolute URI"
    import net_uri_parse as U
    set uri to U.parse_uri("HTTPS://User:pa%20ss@Example.COM:443/a/b?x=1&y=two#frag")
    expect uri.scheme to be "https"
    expect uri.authority to be "User:pa%20ss@Example.COM:443"
    expect uri.userinfo to be "User:pa%20ss"
    expect uri.username to be "User"
    expect uri.password to be "pa%20ss"
    expect uri.host to be "example.com"
    expect uri.port to be 443
    expect uri.path to be "/a/b"
    expect uri.query to be "x=1&y=two"
    expect uri.fragment to be "frag"
    expect uri.query_params.x to be "1"
    expect uri.query_params.y to be "two"
    expect uri.query_pairs to be [["x", "1"], ["y", "two"]]
    expect uri.href to be "https://User:pa%20ss@example.com:443/a/b?x=1&y=two#frag"
end

test "net_uri_parse: parse preserves present but empty components"
    import net_uri_parse as U
    set uri to U.parse_uri("https://example.com/path?#")
    expect uri.scheme to be "https"
    expect uri.host to be "example.com"
    expect uri.path to be "/path"
    expect uri.query to be ""
    expect uri.fragment to be ""
    expect length(uri.query_pairs) to be 0
    expect length(keys(uri.query_params)) to be 0
    expect uri.href to be "https://example.com/path?#"
end

test "net_uri_parse: parse a relative reference"
    import net_uri_parse as U
    set uri to U.parse_uri("../images/logo.png?size=2#top")
    expect uri.scheme is nothing to be yes
    expect uri.authority is nothing to be yes
    expect uri.host is nothing to be yes
    expect uri.port is nothing to be yes
    expect uri.path to be "../images/logo.png"
    expect uri.query to be "size=2"
    expect uri.fragment to be "top"
    expect uri.href to be "../images/logo.png?size=2#top"
end

test "net_uri_parse: parse a scheme-relative reference"
    import net_uri_parse as U
    set uri to U.parse_uri("//cdn.example.com/lib.js")
    expect uri.scheme is nothing to be yes
    expect uri.authority to be "cdn.example.com"
    expect uri.host to be "cdn.example.com"
    expect uri.path to be "/lib.js"
    expect uri.href to be "//cdn.example.com/lib.js"
end

test "net_uri_parse: parse an IPv6 authority"
    import net_uri_parse as U
    set uri to U.parse_uri("http://[2001:DB8::1]:8080/x")
    expect uri.host to be "[2001:db8::1]"
    expect uri.port to be 8080
    expect uri.path to be "/x"
    expect uri.href to be "http://[2001:db8::1]:8080/x"
end

test "net_uri_parse: parse an opaque URI"
    import net_uri_parse as U
    set uri to U.parse_uri("MAILTO:user@example.com?subject=hi")
    expect uri.scheme to be "mailto"
    expect uri.authority is nothing to be yes
    expect uri.host is nothing to be yes
    expect uri.path to be "user@example.com"
    expect uri.query to be "subject=hi"
    expect uri.href to be "mailto:user@example.com?subject=hi"
end

test "net_uri_parse: parse an empty host with an absolute path"
    import net_uri_parse as U
    set uri to U.parse_uri("file:///tmp/report.txt")
    expect uri.scheme to be "file"
    expect uri.authority to be ""
    expect uri.host to be ""
    expect uri.path to be "/tmp/report.txt"
    expect uri.href to be "file:///tmp/report.txt"
end

test "net_uri_parse: parse an authority with no path"
    import net_uri_parse as U
    set uri to U.parse_uri("http://example.com")
    expect uri.host to be "example.com"
    expect uri.path to be ""
    expect uri.href to be "http://example.com"
end

test "net_uri_parse: parse trims surrounding whitespace"
    import net_uri_parse as U
    set uri to U.parse_uri("  https://example.com/x  ")
    expect uri.href to be "https://example.com/x"
end

test "net_uri_parse: parse user information and empty port"
    import net_uri_parse as U
    set uri to U.parse_uri("http://user:pw@example.com:/x")
    expect uri.userinfo to be "user:pw"
    expect uri.username to be "user"
    expect uri.password to be "pw"
    expect uri.host to be "example.com"
    expect uri.port is nothing to be yes
    expect uri.href to be "http://user:pw@example.com/x"
end

test "net_uri_parse: parse user information containing an at sign"
    import net_uri_parse as U
    set uri to U.parse_uri("http://a@b:pw@example.com/x")
    expect uri.userinfo to be "a@b:pw"
    expect uri.username to be "a@b"
    expect uri.password to be "pw"
    expect uri.host to be "example.com"
end

test "net_uri_parse: parse decodes query parameters"
    import net_uri_parse as U
    set uri to U.parse_uri("https://example.com/?a=1&b=two+words&c=%26")
    expect uri.query_params.a to be "1"
    expect uri.query_params.b to be "two words"
    expect uri.query_params.c to be "&"
    expect uri.query_pairs to be [["a", "1"], ["b", "two words"], ["c", "&"]]
end

test "net_uri_parse: parse rejects non-text input"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects a non-numeric port"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://example.com:http/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects an out-of-range port"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://example.com:65536/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects an unclosed IPv6 host"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://[2001:db8::1/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse rejects trailing text after an IPv6 host"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("http://[::1]x/")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: normalize lowercases and removes default ports"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://Example.COM:80/") to be "http://example.com/"
    expect U.normalize_uri("HTTPS://Example.COM:443/x") to be "https://example.com/x"
    expect U.normalize_uri("ftp://Example.COM:21/x") to be "ftp://example.com/x"
    expect U.normalize_uri("ws://Example.COM:80/x") to be "ws://example.com/x"
    expect U.normalize_uri("wss://Example.COM:443/x") to be "wss://example.com/x"
    expect U.normalize_uri("https://Example.COM:8443/x") to be "https://example.com:8443/x"
end

test "net_uri_parse: normalize removes dot segments"
    import net_uri_parse as U
    expect U.normalize_uri("http://example.com/a/./b/../c") to be "http://example.com/a/c"
    expect U.normalize_uri("http://example.com/a/b/../../c") to be "http://example.com/c"
    expect U.normalize_uri("a/./b/../c") to be "a/c"
    expect U.normalize_uri("../a/./b/../c") to be "../a/c"
end

test "net_uri_parse: normalize canonicalizes percent escapes"
    import net_uri_parse as U
    expect U.normalize_uri("http://example.com/%7euser/%2f") to be "http://example.com/~user/%2F"
    expect U.normalize_uri("http://example.com/?q=%41%2f&x=%7e") to be "http://example.com/?q=A%2F&x=~"
    expect U.normalize_uri("http://example.com/#%7e") to be "http://example.com/#~"
end

test "net_uri_parse: normalize combines all syntax normalizations"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://User:pa%20ss@Example.COM:80/a/./b/../c/%7euser?q=%41%2f#%7e") to be "http://User:pa%20ss@example.com/a/c/~user?q=A%2F#~"
end

test "net_uri_parse: normalize accepts a parsed record"
    import net_uri_parse as U
    set parsed to U.parse_uri("HTTP://Example.COM:80/a/./b")
    expect U.normalize_uri(parsed) to be "http://example.com/a/b"
end

test "net_uri_parse: normalize rejects non-text non-record input"
    import net_uri_parse as U
    set caught to no
    try
        U.normalize_uri(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: join resolves relative paths"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "g") to be "http://a/b/c/g"
    expect U.join_uri(base, "./g") to be "http://a/b/c/g"
    expect U.join_uri(base, "g/") to be "http://a/b/c/g/"
    expect U.join_uri(base, "../g?x=1") to be "http://a/b/g?x=1"
    expect U.join_uri(base, "../../g") to be "http://a/g"
    expect U.join_uri(base, "/g") to be "http://a/g"
end

test "net_uri_parse: join resolves authorities and empty references"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "//other/x") to be "http://other/x"
    expect U.join_uri(base, "#s") to be "http://a/b/c/d;p?q#s"
    expect U.join_uri(base, "?y=2") to be "http://a/b/c/d;p?y=2"
    expect U.join_uri(base, "") to be "http://a/b/c/d;p?q"
end

test "net_uri_parse: join replaces everything for an absolute reference"
    import net_uri_parse as U
    expect U.join_uri("http://a/b/c/d;p?q", "https://x/y/../z?k=1#f") to be "https://x/z?k=1#f"
end

test "net_uri_parse: join supports relative bases"
    import net_uri_parse as U
    expect U.join_uri("a/b/c", "d") to be "a/b/d"
    expect U.join_uri("a/b/c", "../d") to be "a/d"
end

test "net_uri_parse: join rejects non-text arguments"
    import net_uri_parse as U
    set caught to no
    try
        U.join_uri(42, "b")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.join_uri("http://a/b", 42)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: query_pairs decodes names and values"
    import net_uri_parse as U
    expect U.query_pairs("?tag=red&tag=blue&q=hello+world") to be [["tag", "red"], ["tag", "blue"], ["q", "hello world"]]
    expect U.query_pairs("a=%26&b=caf%C3%A9") to be [["a", "&"], ["b", "café"]]
    expect U.query_pairs("a=1=2") to be [["a", "1=2"]]
end

test "net_uri_parse: query_pairs handles bare names and empty separators"
    import net_uri_parse as U
    expect U.query_pairs("&&flag&odd=&&") to be [["flag", ""], ["odd", ""]]
end

test "net_uri_parse: query_pairs handles empty and nothing input"
    import net_uri_parse as U
    expect U.query_pairs("") to be []
    expect U.query_pairs("?") to be []
    expect U.query_pairs(nothing) to be []
end

test "net_uri_parse: query_pairs rejects non-text and invalid escapes"
    import net_uri_parse as U
    set caught to no
    try
        U.query_pairs(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.query_pairs("a=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        U.query_pairs("a=%2")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: format_uri round trips a parsed record"
    import net_uri_parse as U
    set uri to U.parse_uri("HTTP://User:Pw@Example.COM:8080/a/./b/../c?x=1#f")
    expect U.format_uri(uri) to be uri.href
end

test "net_uri_parse: format_uri rejects a non-record"
    import net_uri_parse as U
    set caught to no
    try
        U.format_uri("https://example.com")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: normalize keeps unresolved relative dot segments"
    import net_uri_parse as U
    expect U.normalize_uri(".") to be ""
    expect U.normalize_uri("..") to be ".."
    expect U.normalize_uri("../..") to be "../.."
    expect U.normalize_uri("../../") to be "../../"
    expect U.normalize_uri("a/../..") to be ".."
    expect U.normalize_uri("a/../../b") to be "../b"
    expect U.normalize_uri("a/b/../../../c") to be "../c"
end

test "net_uri_parse: normalize is idempotent"
    import net_uri_parse as U
    set cases to ["", ".", "..", "../..", "../../", "../", "./", "a/.", "a/..", "a//..", "a//../b", "a//b", "/a/.", "/a/..", "/a//../b", "a/./", "a/../..", "a/../../b", "../a/./b/../c", "a/b/../../c", "a/b/../../../c", "HTTP://Ex%41mple.COM:80/a/./b/../c?q=%41#%7e", "http://[2001:DB8::1]:80/x", "mailto:%7e@example.com"]
    for each c in cases
        set once to U.normalize_uri(c)
        expect U.normalize_uri(once) to be once
    end
end

test "net_uri_parse: normalize decodes host percent escapes"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://Ex%41mple.COM:80/x") to be "http://example.com/x"
    expect U.normalize_uri("http://ex%7eample.com/x") to be "http://ex~ample.com/x"
    expect U.normalize_uri("http://EX%41MPLE.com/x") to be "http://example.com/x"
    expect U.normalize_uri("http://ex%2Fample.com/x") to be "http://ex%2Fample.com/x"
    expect U.normalize_uri("http://%45XAMPLE.com/x") to be "http://example.com/x"
end

test "net_uri_parse: normalize handles IPv6 and opaque hosts"
    import net_uri_parse as U
    expect U.normalize_uri("HTTP://[2001:DB8::1]:80/x") to be "http://[2001:db8::1]/x"
    expect U.normalize_uri("MAILTO:user@example.com?subject=%7e") to be "mailto:user@example.com?subject=~"
    expect U.normalize_uri("URN:example:%7e?q=%41#%7e") to be "urn:example:~?q=A#~"
end

test "net_uri_parse: parse empty and component-only references"
    import net_uri_parse as U
    set empty to U.parse_uri("")
    expect empty.scheme is nothing to be yes
    expect empty.authority is nothing to be yes
    expect empty.path to be ""
    expect empty.query is nothing to be yes
    expect empty.fragment is nothing to be yes
    expect empty.href to be ""

    set query_only to U.parse_uri("?q=1")
    expect query_only.path to be ""
    expect query_only.query to be "q=1"
    expect query_only.href to be "?q=1"

    set fragment_only to U.parse_uri("#f")
    expect fragment_only.path to be ""
    expect fragment_only.fragment to be "f"
    expect fragment_only.href to be "#f"
end

test "net_uri_parse: parse keeps all duplicate query keys and last value"
    import net_uri_parse as U
    set uri to U.parse_uri("/x?a=1&a=2&b=3")
    expect uri.query_params.a to be "2"
    expect uri.query_params.b to be "3"
    expect uri.query_pairs to be [["a", "1"], ["a", "2"], ["b", "3"]]
end

test "net_uri_parse: parse rejects an invalid query escape"
    import net_uri_parse as U
    set caught to no
    try
        set uri to U.parse_uri("/x?a=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "net_uri_parse: parse accepts an empty IPv6 port"
    import net_uri_parse as U
    set uri to U.parse_uri("http://[::1]:/x")
    expect uri.host to be "[::1]"
    expect uri.port is nothing to be yes
    expect uri.href to be "http://[::1]/x"
end

test "net_uri_parse: parse rejects malformed authorities and hosts"
    import net_uri_parse as U
    set bads to ["http://example.com:80:90/x", "http://[]/x", "http://[ ]/x", "http://exa mple.com/x", "http://exa\tmple.com/x", "http://ho]st/x", "http://ex%zzample.com/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: join resolves RFC 3986 normal reference examples"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "g:h") to be "g:h"
    expect U.join_uri(base, "g") to be "http://a/b/c/g"
    expect U.join_uri(base, "./g") to be "http://a/b/c/g"
    expect U.join_uri(base, "g/") to be "http://a/b/c/g/"
    expect U.join_uri(base, "/g") to be "http://a/g"
    expect U.join_uri(base, "//g") to be "http://g"
    expect U.join_uri(base, "?y") to be "http://a/b/c/d;p?y"
    expect U.join_uri(base, "g?y") to be "http://a/b/c/g?y"
    expect U.join_uri(base, "#s") to be "http://a/b/c/d;p?q#s"
    expect U.join_uri(base, "g#s") to be "http://a/b/c/g#s"
    expect U.join_uri(base, "g?y#s") to be "http://a/b/c/g?y#s"
    expect U.join_uri(base, ";x") to be "http://a/b/c/;x"
    expect U.join_uri(base, "g;x") to be "http://a/b/c/g;x"
    expect U.join_uri(base, "g;x?y#s") to be "http://a/b/c/g;x?y#s"
    expect U.join_uri(base, "") to be "http://a/b/c/d;p?q"
    expect U.join_uri(base, ".") to be "http://a/b/c/"
    expect U.join_uri(base, "./") to be "http://a/b/c/"
    expect U.join_uri(base, "..") to be "http://a/b/"
    expect U.join_uri(base, "../") to be "http://a/b/"
    expect U.join_uri(base, "../g") to be "http://a/b/g"
    expect U.join_uri(base, "../..") to be "http://a/"
    expect U.join_uri(base, "../../") to be "http://a/"
    expect U.join_uri(base, "../../g") to be "http://a/g"
end

test "net_uri_parse: join resolves RFC 3986 abnormal reference examples"
    import net_uri_parse as U
    set base to "http://a/b/c/d;p?q"
    expect U.join_uri(base, "../../../g") to be "http://a/g"
    expect U.join_uri(base, "../../../../g") to be "http://a/g"
    expect U.join_uri(base, "/./g") to be "http://a/g"
    expect U.join_uri(base, "/../g") to be "http://a/g"
    expect U.join_uri(base, "g.") to be "http://a/b/c/g."
    expect U.join_uri(base, ".g") to be "http://a/b/c/.g"
    expect U.join_uri(base, "g..") to be "http://a/b/c/g.."
    expect U.join_uri(base, "..g") to be "http://a/b/c/..g"
    expect U.join_uri(base, "./../g") to be "http://a/b/g"
    expect U.join_uri(base, "./g/.") to be "http://a/b/c/g/"
    expect U.join_uri(base, "g/./h") to be "http://a/b/c/g/h"
    expect U.join_uri(base, "g/../h") to be "http://a/b/c/h"
    expect U.join_uri(base, "g;x=1/./y") to be "http://a/b/c/g;x=1/y"
    expect U.join_uri(base, "g;x=1/../y") to be "http://a/b/c/y"
    expect U.join_uri(base, "g?y/./x") to be "http://a/b/c/g?y/./x"
    expect U.join_uri(base, "g?y/../x") to be "http://a/b/c/g?y/../x"
    expect U.join_uri(base, "g#s/./x") to be "http://a/b/c/g#s/./x"
    expect U.join_uri(base, "g#s/../x") to be "http://a/b/c/g#s/../x"
    expect U.join_uri(base, "http:g") to be "http:g"
end

test "net_uri_parse: join clamps excess parent segments for relative bases"
    import net_uri_parse as U
    expect U.join_uri("a/b/c", "..") to be "a/"
    expect U.join_uri("a/b/c", "../..") to be "/"
    expect U.join_uri("a/b/c", "../../..") to be "/"
    expect U.join_uri("a/b/c", "../../g") to be "g"
    expect U.join_uri("a/b/c", ".") to be "a/b/"
    expect U.join_uri("a/b/c", "./") to be "a/b/"
    expect U.join_uri("a/b", "..") to be "/"
    expect U.join_uri("a/b", "../..") to be "/"
    expect U.join_uri("a", "..") to be "/"
    expect U.join_uri("a/b/c", "../../../g") to be "g"
    expect U.join_uri("a/b/c", "../d") to be "a/d"
    expect U.join_uri("a/b/c", "g/..") to be "a/b/"
end

test "net_uri_parse: join resolves relative bases with absolute references"
    import net_uri_parse as U
    expect U.join_uri("a/b/c", "/./g") to be "/g"
    expect U.join_uri("a/b/c", "/../g") to be "g"
    expect U.join_uri("a/b/", "../c") to be "a/c"
    expect U.join_uri("a//b/c", "../d") to be "a/d"
    expect U.join_uri("a/b/c", "../../g?x=1#f") to be "g?x=1#f"
    expect U.join_uri("", "..") to be ".."
    expect U.join_uri("", "a/../b") to be "a/../b"
end

test "net_uri_parse: parse accepts valid IP literals"
    import net_uri_parse as U
    set goods to ["http://[2001:DB8::1]/x", "http://[::1]/x", "http://[::]/x", "http://[1:2:3:4:5:6:7:8]/x", "http://[::ffff:192.168.1.1]/x", "http://[2001:db8::192.0.2.1]/x", "http://[1:2:3:4:5:6:192.0.2.1]/x", "http://[fe80::1%25eth0]/x"]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end
    expect U.parse_uri("http://[v1.a]/x").host to be "[v1.a]"
    expect U.parse_uri("http://[vF.foo:bar]/x").host to be "[vf.foo:bar]"
    expect U.parse_uri("http://[fe80::1%25eth0]/x").host to be "[fe80::1%25eth0]"
    expect U.parse_uri("http://[fe80::1%25en%30]/x").host to be "[fe80::1%25en%30]"
end

test "net_uri_parse: parse rejects malformed IP literals"
    import net_uri_parse as U
    set bads to ["http://[not-an-ipv6]/x", "http://[gggg::zzzz]/x", "http://[1:2:3:4:5:6:7:8:9]/x", "http://[::1::]/x", "http://[1:::2]/x", "http://[12345::]/x", "http://[::ffff:192.168.1.256]/x", "http://[::ffff:01.2.3.4]/x", "http://[v1.]/x", "http://[v.a]/x", "http://[::1%25]/x", "http://[::1%eth%zz]/x", "http://[::1%eth0<]/x", "http://[::1%eth0\"]/x", "http://[::1%eth:0]/x", "http://[::1%eth0]/x", "http://[::1%]/x", "http://[::1%25eth%zz]/x", "http://[::1%25eth0%4]/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse rejects invalid percent escapes in path fragment and userinfo"
    import net_uri_parse as U
    set bads to ["http://example.com/%zz", "http://example.com/%4", "http://example.com/%", "http://example.com/#%zz", "http://example.com/#%4", "http://example.com/#%", "http://us%zzer@example.com/x", "http://us%4@example.com/x", "http://us%@example.com/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize rejects invalid percent escapes in path fragment and userinfo"
    import net_uri_parse as U
    set bads to ["http://example.com/%zz", "http://example.com/%4", "http://example.com/%", "http://example.com/#%zz", "http://example.com/#%4", "http://example.com/#%", "http://us%zzer@example.com/x", "http://us%4@example.com/x", "http://us%@example.com/x"]
    for each bad in bads
        set caught to no
        try
            U.normalize_uri(bad)
        catch error
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: normalize preserves trailing separators after dot segments"
    import net_uri_parse as U
    expect U.normalize_uri("a//..") to be "a/"
    expect U.normalize_uri("a/b//..") to be "a/b/"
    expect U.normalize_uri("a///..") to be "a//"
    expect U.normalize_uri("a//../b") to be "a/b"
end

test "net_uri_parse: parse accepts port boundaries"
    import net_uri_parse as U
    expect U.parse_uri("http://example.com:0/x").port to be 0
    expect U.parse_uri("http://example.com:65535/x").port to be 65535
    expect U.parse_uri("http://[::1]:0/x").port to be 0
    expect U.parse_uri("http://[::1]:65535/x").port to be 65535
end

test "net_uri_parse: parse rejects out-of-range and negative ports"
    import net_uri_parse as U
    set bads to ["http://example.com:65536/x", "http://example.com:-1/x", "http://example.com:999999999999999999999/x", "http://[::1]:65536/x", "http://[::1]:-1/x", "http://[::1]:999999999999999999999/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error
            set caught to yes
        end
        expect caught to be yes
    end
end

test "net_uri_parse: parse accepts IPv4-in-IPv6 boundary octets"
    import net_uri_parse as U
    set goods to ["http://[::ffff:0.0.0.0]/x", "http://[::ffff:255.255.255.255]/x", "http://[2001:db8::0.0.0.0]/x", "http://[2001:db8::255.255.255.255]/x"]
    for each good in goods
        set uri to U.parse_uri(good)
        expect uri.host is nothing to be no
    end
end

test "net_uri_parse: parse rejects IPv4-in-IPv6 octets above the boundary"
    import net_uri_parse as U
    set bads to ["http://[::ffff:256.0.0.0]/x", "http://[::ffff:255.255.255.256]/x", "http://[::ffff:999.1.1.1]/x"]
    for each bad in bads
        set caught to no
        try
            set uri to U.parse_uri(bad)
        catch error
            set caught to yes
        end
        expect caught to be yes
    end
end
