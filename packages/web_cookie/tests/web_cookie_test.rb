// Tests for the web_cookie package.
test "web_cookie: parses a Cookie header into named fields"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("Cookie: session=abc123; theme=dark")
    expect cookies.session to be "abc123"
    expect cookies.theme to be "dark"
    expect keys(cookies) to be ["session", "theme"]
end
test "web_cookie: trims whitespace and unquotes values"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("  a = 1 ; b = \"two words\" ; c= 3  ")
    expect cookies.a to be "1"
    expect cookies.b to be "two words"
    expect cookies.c to be "3"
end
test "web_cookie: keeps an equals sign inside the value"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("token=abc=def==")
    expect cookies.token to be "abc=def=="
end
test "web_cookie: the last duplicate cookie name wins"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("id=first; id=second; id=third")
    expect cookies.id to be "third"
    expect length(keys(cookies)) to be 1
end
test "web_cookie: skips empty, nameless and reserved entries"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("; noequals; =blank; ok=yes; $Version=1; ;")
    expect keys(cookies) to be ["ok"]
    expect cookies.ok to be "yes"
end
test "web_cookie: accepts a Set-Cookie line and ignores its attributes"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("Set-Cookie: sid=xyz; Path=/; HttpOnly; Secure")
    expect keys(cookies) to be ["sid"]
    expect cookies.sid to be "xyz"
end
test "web_cookie: empty and non-text headers produce an empty record"
    import web_cookie
    set empty to web_cookie.parse_cookie_header("")
    expect length(keys(empty)) to be 0
    set wrong to web_cookie.parse_cookie_header(42)
    expect length(keys(wrong)) to be 0
    set missing to web_cookie.parse_cookie_header(nothing)
    expect length(keys(missing)) to be 0
end
test "web_cookie: get_cookie_value reads from a raw header"
    import web_cookie
    expect web_cookie.get_cookie_value("a=1; b=2", "b") to be "2"
    expect web_cookie.get_cookie_value("Cookie: a=1; b=2", "a") to be "1"
    expect web_cookie.get_cookie_value("a=1; b=2", "missing") is nothing to be yes
end
test "web_cookie: get_cookie_value reads parsed and list forms"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("a=1; b=2")
    expect web_cookie.get_cookie_value(cookies, "a") to be "1"
    set pairs to [{name: "a", value: "1"}, ["b", "2"]]
    expect web_cookie.get_cookie_value(pairs, "a") to be "1"
    expect web_cookie.get_cookie_value(pairs, "b") to be "2"
    expect web_cookie.get_cookie_value(pairs, "c") is nothing to be yes
end
test "web_cookie: get_cookie_value handles unusual cookie names"
    import web_cookie
    set cookies to web_cookie.parse_cookie_header("my-cookie=v1; spaced name=v2")
    expect web_cookie.get_cookie_value(cookies, "my-cookie") to be "v1"
    expect web_cookie.get_cookie_value(cookies, "spaced name") to be "v2"
    expect web_cookie.get_cookie_value(cookies, 42) is nothing to be yes
end
test "web_cookie: formats a minimal Set-Cookie value"
    import web_cookie
    expect web_cookie.format_set_cookie("session", "abc", {}) to be "session=abc"
    expect web_cookie.format_set_cookie("session", "abc", nothing) to be "session=abc"
end
test "web_cookie: formats all standard Set-Cookie attributes in order"
    import web_cookie
    set header to web_cookie.format_set_cookie("session", "abc", {path: "/app", domain: "example.com", expires: "Wed, 21 Oct 2015 07:28:00 GMT", max_age: 3600, same_site: "lax", secure: yes, http_only: yes, partitioned: yes, priority: "high"})
    expect header to be "session=abc; Path=/app; Domain=example.com; Expires=Wed, 21 Oct 2015 07:28:00 GMT; Max-Age=3600; SameSite=Lax; Secure; HttpOnly; Partitioned; Priority=High"
end
test "web_cookie: formats aliases, text booleans and canonical SameSite"
    import web_cookie
    set header to web_cookie.format_set_cookie("a", "b", {maxAge: 60, sameSite: "STRICT", secure: "true", httponly: "on"})
    expect header to be "a=b; Max-Age=60; SameSite=Strict; Secure; HttpOnly"
end
test "web_cookie: omits disabled and empty attributes"
    import web_cookie
    set header to web_cookie.format_set_cookie("a", "b", {path: "", domain: nothing, max_age: nothing, secure: no, http_only: no, partitioned: no, priority: ""})
    expect header to be "a=b"
end
test "web_cookie: appends explicit extra attributes"
    import web_cookie
    set header to web_cookie.format_set_cookie("a", "b", {path: "/", attributes: ["SameSite=None", "X-Trace=1", ""]})
    expect header to be "a=b; Path=/; SameSite=None; X-Trace=1"
end
test "web_cookie: formats an empty value"
    import web_cookie
    expect web_cookie.format_set_cookie("cleared", "", {}) to be "cleared="
end
