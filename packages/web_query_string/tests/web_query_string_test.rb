// Tests for the web_query_string package.

test "web_query_string: encode_component keeps unreserved bytes"
    import web_query_string as Q
    expect Q.encode_component("AZaz09-._~") to be "AZaz09-._~"
end

test "web_query_string: encode_component percent-encodes reserved bytes"
    import web_query_string as Q
    expect Q.encode_component("a b/c?d=e&f") to be "a%20b%2Fc%3Fd%3De%26f"
    expect Q.encode_component("café") to be "caf%C3%A9"
    expect Q.encode_component("a+b") to be "a%2Bb"
    expect Q.encode_component("") to be ""
end

test "web_query_string: encode_component converts non-text values"
    import web_query_string as Q
    expect Q.encode_component(42) to be "42"
end

test "web_query_string: decode_component decodes escapes and keeps plus"
    import web_query_string as Q
    expect Q.decode_component("caf%C3%A9%20a+b") to be "café a+b"
    expect Q.decode_component("AZaz09-._~") to be "AZaz09-._~"
    expect Q.decode_component("") to be ""
end

test "web_query_string: encode and decode a component round trip"
    import web_query_string as Q
    set original to "a b&c=d/é"
    expect Q.decode_component(Q.encode_component(original)) to be original
end

test "web_query_string: decode_component rejects invalid percent escapes"
    import web_query_string as Q
    set caught to no
    try
        Q.decode_component("bad%2")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.decode_component("bad%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_query_string: form component codec maps space and plus"
    import web_query_string as Q
    expect Q.encode_query_component("hello world") to be "hello+world"
    expect Q.encode_query_component("a+b") to be "a%2Bb"
    expect Q.decode_query_component("hello+world") to be "hello world"
    expect Q.decode_query_component("a%2Bb") to be "a+b"
end

test "web_query_string: parse_query decodes names and values"
    import web_query_string as Q
    set query to Q.parse_query("q=hello+world&name=caf%C3%A9")
    expect query.q to be "hello world"
    expect query.name to be "café"
end

test "web_query_string: parse_query accepts a leading question mark"
    import web_query_string as Q
    set query to Q.parse_query("?a=1&b=2")
    expect query.a to be "1"
    expect query.b to be "2"
end

test "web_query_string: parse_query handles bare keys and empty separators"
    import web_query_string as Q
    set query to Q.parse_query("&&flag&odd=&&")
    expect query.flag to be ""
    expect query.odd to be ""
    expect length(keys(query)) to be 2
end

test "web_query_string: parse_query keeps the last duplicate name"
    import web_query_string as Q
    set query to Q.parse_query("a=1&a=2&b=3")
    expect query.a to be "2"
    expect query.b to be "3"
    expect length(keys(query)) to be 2
end

test "web_query_string: parse_query handles empty and nothing input"
    import web_query_string as Q
    set empty to Q.parse_query("")
    expect length(keys(empty)) to be 0
    set missing to Q.parse_query(nothing)
    expect length(keys(missing)) to be 0
end

test "web_query_string: parse_query rejects non-text and invalid escapes"
    import web_query_string as Q
    set caught to no
    try
        set query to Q.parse_query(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set query to Q.parse_query("bad=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_query_string: parse_query_pairs preserves order and duplicates"
    import web_query_string as Q
    set pairs to Q.parse_query_pairs("tag=red&tag=blue&q=hello+world")
    expect pairs to be [["tag", "red"], ["tag", "blue"], ["q", "hello world"]]
    expect Q.parse_query_pairs("") to be []
    expect Q.parse_query_pairs(nothing) to be []
end

test "web_query_string: build_query encodes a record"
    import web_query_string as Q
    expect Q.build_query({q: "hello world"}) to be "q=hello+world"
    expect Q.build_query({text: "AZaz09-._~"}) to be "text=AZaz09-._~"
    expect Q.build_query({word: "café"}) to be "word=caf%C3%A9"
    expect Q.build_query({n: 42}) to be "n=42"
end

test "web_query_string: build_query encodes pairs and record items"
    import web_query_string as Q
    set pairs to [["a", "1 2"], {key: "b", value: "x&y"}]
    expect Q.build_query(pairs) to be "a=1+2&b=x%26y"
end

test "web_query_string: build_query expands list values"
    import web_query_string as Q
    expect Q.build_query({tag: ["red", "blue"]}) to be "tag=red&tag=blue"
end

test "web_query_string: build_query renders nothing as an empty value"
    import web_query_string as Q
    expect Q.build_query({flag: nothing}) to be "flag="
    expect Q.build_query(nothing) to be ""
    expect Q.build_query({}) to be ""
end

test "web_query_string: build_query rejects malformed input"
    import web_query_string as Q
    set caught to no
    try
        Q.build_query(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.build_query([["only-key"]])
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.build_query([42])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_query_string: build_query and parse_query round trip"
    import web_query_string as Q
    set encoded to Q.build_query([["q", "hello world"], ["tag", "a&b"], ["word", "café"]])
    expect encoded to be "q=hello+world&tag=a%26b&word=caf%C3%A9"
    set decoded to Q.parse_query(encoded)
    expect decoded.q to be "hello world"
    expect decoded.tag to be "a&b"
    expect decoded.word to be "café"
end

test "web_query_string: merge_params overlays records and keeps order"
    import web_query_string as Q
    set merged to Q.merge_params({a: "1", b: "2"}, {b: "20", c: "3"})
    expect merged.a to be "1"
    expect merged.b to be "20"
    expect merged.c to be "3"
    set names to keys(merged)
    expect names[0] to be "a"
    expect names[1] to be "b"
    expect names[2] to be "c"
end

test "web_query_string: merge_params accepts pair lists and query strings"
    import web_query_string as Q
    set from_pairs to Q.merge_params([["a", "1"], ["b", "2"]], [["b", "20"]])
    expect from_pairs.a to be "1"
    expect from_pairs.b to be "20"
    set from_text to Q.merge_params("a=1&b=2", "?b=20&c=3")
    expect Q.build_query(from_text) to be "a=1&b=20&c=3"
end

test "web_query_string: merge_params handles nothing and list values"
    import web_query_string as Q
    set only_overlay to Q.merge_params(nothing, {a: "1"})
    expect only_overlay.a to be "1"
    set only_base to Q.merge_params({a: "1"}, nothing)
    expect only_base.a to be "1"
    set with_list to Q.merge_params({tag: ["red", "blue"]}, {q: "x"})
    expect Q.build_query(with_list) to be "tag=red&tag=blue&q=x"
end

test "web_query_string: merge_params merges a list of collections"
    import web_query_string as Q
    set merged to Q.merge_params([{a: "1", b: "2"}, {b: "20"}, "?c=3&a=9"])
    expect Q.build_query(merged) to be "a=9&b=20&c=3"
    set single to Q.merge_params([{a: "1"}, {b: "2"}])
    expect Q.build_query(single) to be "a=1&b=2"
end

test "web_query_string: merge_params rejects malformed input"
    import web_query_string as Q
    set caught to no
    try
        Q.merge_params(42, {a: "1"})
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        Q.merge_params([["only-key"]], {a: "1"})
    catch error
        set caught to yes
    end
    expect caught to be yes
end
