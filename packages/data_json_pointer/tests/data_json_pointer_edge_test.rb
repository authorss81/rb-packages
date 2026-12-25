test "parse_json_pointer preserves empty tokens and unicode"
    import data_json_pointer as pointer
    expect pointer.parse_json_pointer("/foo/") to be ["foo", ""]
    expect pointer.parse_json_pointer("///") to be ["", "", ""]
    expect pointer.parse_json_pointer("/é/~0ü") to be ["é", "~ü"]
    expect pointer.parse_json_pointer("/~01/~10/~00") to be ["~1", "/0", "~0"]
end

test "parse_json_pointer and resolver handle astral, combining and control scalars"
    import data_json_pointer as pointer
    set emoji to "😀"
    set combining to "e\u0301"
    set standalone_mark to "\u0301"
    set family to "👨‍👩‍👧‍👦"
    set controls to "a\u0000b\tc\nd\u007fe"
    expect length(emoji) to be 1
    expect length(combining) to be 2
    expect length(standalone_mark) to be 1
    expect pointer.parse_json_pointer("/" + emoji + "/" + family) to be [emoji, family]
    expect pointer.parse_json_pointer("/" + combining + "/" + standalone_mark) to be [combining, standalone_mark]
    expect pointer.parse_json_pointer("/" + controls) to be [controls]
    expect pointer.parse_json_pointer("/~0" + emoji + "~1" + combining) to be ["~" + emoji + "/" + combining]
    set document to json.parse("{\"😀\": {\"👨‍👩‍👧‍👦\": [\"e\\u0301\", {\"a\\u0000b\\tc\\nd\": \"ok\"}]}, \"e\\u0301\": 5, \"\\u0301\": 6}")
    expect pointer.resolve_json_pointer(document, "/" + emoji + "/" + family + "/0") to be combining
    expect pointer.resolve_json_pointer(document, "/" + emoji + "/" + family + "/1/a\u0000b\tc\nd") to be "ok"
    expect pointer.resolve_json_pointer(document, "/" + combining) to be 5
    expect pointer.resolve_json_pointer(document, "/" + standalone_mark) to be 6
    expect pointer.resolve_json_pointer(document, ["😀", family, "1", "a\u0000b\tc\nd"]) to be "ok"
end

test "array indexes reject non-ASCII and multi-character tokens without byte slicing"
    import data_json_pointer as pointer
    set document to ["zero", "one"]
    set bad_tokens to ["😀", "e\u0301", "\u0301", "１", "١", "²", "0\u0000", "\u00000", "-0", "+1", "1 ", " 1", "1.0", "1e0", "0x1", "1_0"]
    set position to 0
    while position is less than length(bad_tokens)
        set caught_index to no
        try
            pointer.resolve_json_pointer(document, [bad_tokens[position]])
        catch problem
            set caught_index to yes
        end
        expect caught_index to be yes
        set position to position + 1
    end
    expect pointer.resolve_json_pointer(document, "/0") to be "zero"
    expect pointer.resolve_json_pointer(document, "/1") to be "one"
end

test "escape_pointer_token round-trips every combined escape"
    import data_json_pointer as pointer
    set tokens to ["", "~", "/", "~0", "~1", "a/b~c", "~/~0~1", "é/~", "😀/~\u0000e\u0301", "👨‍👩‍👧‍👦/a\u007fb\tc\nd"]
    set position to 0
    while position is less than length(tokens)
        set token to tokens[position]
        expect pointer.parse_json_pointer("/" + pointer.escape_pointer_token(token)) to be [token]
        set position to position + 1
    end
    expect pointer.escape_pointer_token("~1") to be "~01"
    expect pointer.escape_pointer_token("a/b~c") to be "a~1b~0c"
    expect pointer.escape_pointer_token("😀/~\u0000e\u0301") to be "😀~1~0\u0000e\u0301"
end

test "resolve_json_pointer handles trailing empty keys and root scalars"
    import data_json_pointer as pointer
    set document to json.parse("{\"a\": {\"\": 9}, \"\": {\"\": [7]}, \"-\": 3}")
    expect pointer.resolve_json_pointer(document, "/a/") to be 9
    expect pointer.resolve_json_pointer(document, "///0") to be 7
    expect pointer.resolve_json_pointer(document, "/-") to be 3
    expect pointer.resolve_json_pointer("scalar", "") to be "scalar"
    expect pointer.resolve_json_pointer(42, []) to be 42
    expect pointer.resolve_json_pointer(document, ["a", ""]) to be 9
end

test "resolve_json_pointer handles JSON null values and refuses descent past null"
    import data_json_pointer as pointer
    set document to json.parse("{\"a\": null, \"nested\": {\"b\": null}, \"arr\": [null, 1], \"\": null}")
    expect "a" is in keys(document) to be yes
    expect pointer.resolve_json_pointer(document, "") to be document
    expect pointer.resolve_json_pointer(document, "/a") to be nothing
    expect pointer.resolve_json_pointer(document, "/nested/b") to be nothing
    expect pointer.resolve_json_pointer(document, "/arr/0") to be nothing
    expect pointer.resolve_json_pointer(document, "/arr/1") to be 1
    expect pointer.resolve_json_pointer(document, "/") to be nothing
    expect pointer.resolve_json_pointer(nothing, "") to be nothing
    expect pointer.resolve_json_pointer(nothing, []) to be nothing
    set cases to ["/a/x", "/a/0", "/nested/b/x", "/missing", "/arr/0/x", "/arr/2"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
    set token_caught to no
    try
        pointer.resolve_json_pointer(document, ["a", "x"])
    catch problem
        set token_caught to yes
    end
    expect token_caught to be yes
end

test "resolve_json_pointer treats builtin-like and escaped record keys as data"
    import data_json_pointer as pointer
    set document to json.parse("{\"keys\": 1, \"constructor\": 2, \"__proto__\": 3, \"~\": 4, \"/\": 5, \"\": 6, \"-\": 7, \"0\": 8, \"01\": 9, \"a\\u0000b\": 10}")
    expect pointer.resolve_json_pointer(document, "/keys") to be 1
    expect pointer.resolve_json_pointer(document, "/constructor") to be 2
    expect pointer.resolve_json_pointer(document, "/__proto__") to be 3
    expect pointer.resolve_json_pointer(document, "/~0") to be 4
    expect pointer.resolve_json_pointer(document, "/~1") to be 5
    expect pointer.resolve_json_pointer(document, "/") to be 6
    expect pointer.resolve_json_pointer(document, "/-") to be 7
    expect pointer.resolve_json_pointer(document, "/0") to be 8
    expect pointer.resolve_json_pointer(document, "/01") to be 9
    expect pointer.resolve_json_pointer(document, "/a\u0000b") to be 10
    expect pointer.resolve_json_pointer(document, ["__proto__"]) to be 3
    expect pointer.resolve_json_pointer(document, ["~"]) to be 4
    expect pointer.resolve_json_pointer(document, ["/"]) to be 5
    expect "keys" is in keys(document) to be yes
    expect "__proto__" is in keys(document) to be yes
end

test "resolve_json_pointer handles escaped unicode document keys"
    import data_json_pointer as pointer
    set document to json.parse("{\"é\": {\"~/\": [\"ü\", {\"a/b\": 11}]}}")
    expect pointer.resolve_json_pointer(document, "/é/~0~1/1/a~1b") to be 11
    expect pointer.resolve_json_pointer(document, "/é/~0~1/0") to be "ü"
end

test "resolve_json_pointer refuses malformed and oversized array indexes"
    import data_json_pointer as pointer
    set document to json.parse("{\"a\": [], \"b\": [\"x\"]}")
    set huge to "999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999"

    set cases to ["/b/", "/b/+0", "/b/-1", "/b/ 0", "/b/0 ", "/b/1", "/b/" + huge, "/a/0", "/a/00"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
end

test "array index bounds compare digits before any overflow-prone arithmetic"
    import data_json_pointer as pointer
    set document to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    expect pointer.resolve_json_pointer(document, "/9") to be 9
    set cases to ["/10", "/11", "/99", "/100", "/999999999999999999999999999999999999999999999999999999999999999999", "/" + "1" + "0"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
    set empty_document to []
    set empty_caught to no
    try
        pointer.resolve_json_pointer(empty_document, "/0")
    catch problem
        set empty_caught to yes
    end
    expect empty_caught to be yes
end

test "array indexes resolve valid multi-digit in-range positions"
    import data_json_pointer as pointer
    set document to []
    set index to 0
    while index is less than 25
        set document to push(document, index)
        set index to index + 1
    end
    expect pointer.resolve_json_pointer(document, "/0") to be 0
    expect pointer.resolve_json_pointer(document, "/10") to be 10
    expect pointer.resolve_json_pointer(document, "/19") to be 19
    expect pointer.resolve_json_pointer(document, "/24") to be 24
    expect pointer.resolve_json_pointer(document, ["24"]) to be 24
    expect pointer.resolve_json_pointer(document, "/" + "1" + "0") to be 10
    set cases to ["/25", "/26", "/99", "/024", "/025"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set position to position + 1
    end
    // A multi-digit token numerically below a two-digit bound must succeed,
    // not merely be rejected by the same-length digit comparison.
    set small to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
    expect pointer.resolve_json_pointer(small, "/10") to be 10
    expect pointer.resolve_json_pointer(small, "/11") to be 11
end

test "resolve_json_pointer rejects non-text tokens and does not mutate inputs"
    import data_json_pointer as pointer
    set document to {a: ["x", "y"]}
    set tokens to ["a", "1"]
    expect pointer.resolve_json_pointer(document, tokens) to be "y"
    expect tokens to be ["a", "1"]
    expect document to be {a: ["x", "y"]}

    set bad_tokens to [["a"], "0"]
    set caught to no
    try
        pointer.resolve_json_pointer(document, bad_tokens)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "refusal messages bound and sanitize attacker-controlled tokens"
    import data_json_pointer as pointer
    set huge to "x"
    set index to 0
    while index is less than 512
        set huge to huge + "x"
        set index to index + 1
    end
    set huge_control to "😀\u0000\n\t" + huge
    set document to {a: 1, list: [1]}
    set probes to ["/missing" + huge, "/list/" + huge, "/list/" + huge_control, "/a/" + huge, "/a\u0000\n\t~2" + huge]
    set position to 0
    while position is less than length(probes)
        set message to ""
        try
            pointer.resolve_json_pointer(document, probes[position])
        catch error of Runtime problem
            set message to to_text(problem.message)
        end
        expect message is not "" to be yes
        expect length(message) < 220 to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, "\u0000") to be no
        expect contains(message, "\n") to be no
        expect contains(message, "\t") to be no
        set position to position + 1
    end
    set control_message to ""
    try
        pointer.parse_json_pointer("/a\u0000\n\t~2" + huge)
    catch error of Runtime problem
        set control_message to to_text(problem.message)
    end
    expect control_message is not "" to be yes
    expect length(control_message) < 220 to be yes
    expect contains(control_message, "data_json_pointer:") to be yes
    expect contains(control_message, "\u0000") to be no
    expect contains(control_message, "\n") to be no
    expect contains(control_message, "\t") to be no
    expect contains(control_message, "?") to be yes
    expect contains(control_message, "...") to be yes

    // Oversized attacker token mixing controls and astral Unicode: the preview
    // truncates, replaces control scalars, and never splits a multi-byte char.
    set huge_control_message to ""
    try
        pointer.resolve_json_pointer(document, "/list/" + huge_control)
    catch error of Runtime problem
        set huge_control_message to to_text(problem.message)
    end
    expect huge_control_message is not "" to be yes
    expect length(huge_control_message) < 220 to be yes
    expect contains(huge_control_message, "data_json_pointer:") to be yes
    expect contains(huge_control_message, "?") to be yes
    expect contains(huge_control_message, "...") to be yes
    expect contains(huge_control_message, "\u0000") to be no
    expect contains(huge_control_message, "\n") to be no
    expect contains(huge_control_message, "\t") to be no
    expect contains(huge_control_message, "\ufffd") to be no

    set emoji_boundary to ""
    set emoji_index to 0
    while emoji_index is less than 60
        set emoji_boundary to emoji_boundary + "😀"
        set emoji_index to emoji_index + 1
    end
    set expected_prefix to text.slice(emoji_boundary, 0, 48) + "..."
    set boundary_message to ""
    try
        pointer.resolve_json_pointer(document, "/list/" + emoji_boundary)
    catch error of Runtime problem
        set boundary_message to to_text(problem.message)
    end
    expect boundary_message is not "" to be yes
    expect length(boundary_message) < 220 to be yes
    expect contains(boundary_message, expected_prefix) to be yes
    expect contains(boundary_message, "\ufffd") to be no
end

test "malformed UTF-8 tokens fail closed at construction or parsing"
    import data_json_pointer as pointer
    set raws to [[192, 128], [237, 160, 128], [255], [226, 130]]
    set index to 0
    set constructed_count to 0
    set unconstructible_count to 0
    while index is less than length(raws)
        set constructed to no
        set bad to ""
        try
            set bad to bytes.text(raws[index])
            set constructed to yes
        catch problem
            set constructed to no
        end
        if constructed then
            set constructed_count to constructed_count + 1
            set refused to no
            try
                pointer.parse_json_pointer("/" + bad)
            catch problem
                set refused to yes
            end
            expect refused to be yes
        else
            set unconstructible_count to unconstructible_count + 1
        end
        set index to index + 1
    end
    // Every malformed fixture is either passed to the parser and refused or
    // explicitly rejected by the host text constructor; the loop cannot pass
    // vacuously if both counters remain zero.
    expect constructed_count + unconstructible_count to be length(raws)
    expect unconstructible_count + constructed_count is greater than 0 to be yes
    if constructed_count is 0 then
        expect unconstructible_count to be length(raws)
    else
        expect constructed_count is greater than 0 to be yes
    end
end

test "export list is explicit and direct helper seams validate arguments"
    import data_json_pointer as pointer
    expect pointer.parse_json_pointer("/a") to be ["a"]
    expect pointer.resolve_json_pointer({a: 1}, "/a") to be 1
    expect pointer.escape_pointer_token("a/b~c") to be "a~1b~0c"
    // Constants remain private even though Redblue function export lists are
    // declarative. Reachable underscore helpers must validate their own input.
    set constant_hidden to no
    try
        set leaked to pointer.DJP_MAX_TOKEN_PREVIEW
    catch problem
        set constant_hidden to yes
    end
    expect constant_hidden to be yes
    expect pointer._djp_is_digit("1") to be yes
    expect pointer._djp_is_digit("12") to be no
    expect pointer._djp_is_digit("") to be no
    expect pointer._djp_is_digit(7) to be no
    expect pointer._djp_is_array_index("0") to be yes
    expect pointer._djp_is_array_index("01") to be no
    expect pointer._djp_is_array_index(0) to be no
    expect pointer._djp_is_array_index("😀") to be no
    expect pointer._djp_parse_array_index("9", 10) to be 9
    set rejected to 0
    try
        pointer._djp_parse_array_index("10", 10)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("0", 0)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("01", 10)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("one", 10)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("1", -1)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("1", 1.5)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("1", "2")
    catch problem
        set rejected to rejected + 1
    end
    expect pointer._djp_parse_array_index("9", 10.0) to be 9
    expect pointer._djp_parse_array_index("24", 25.0) to be 24
    try
        pointer._djp_parse_array_index("25", 25.0)
    catch problem
        set rejected to rejected + 1
    end
    expect pointer._djp_parse_array_index("0", 1.0) to be 0
    // Whole-float bounds with negative zero are normalized before validation.
    try
        pointer._djp_parse_array_index("0", 0.0)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_parse_array_index("1", 2.5)
    catch problem
        set rejected to rejected + 1
    end
    // Non-finite bounds must be rejected both when constructible and when the
    // runtime refuses to construct them before the helper can be called.
    set nonfinite_checked to 0
    set nonfinite_unconstructible to 0
    set nonfinite_values to ["nan", "pos_inf", "neg_inf"]
    set nf_index to 0
    while nf_index is less than length(nonfinite_values)
        set bad_bound to 0
        set built to no
        try
            if nonfinite_values[nf_index] is "nan" then
                set bad_bound to 0.0 / 0.0
            else if nonfinite_values[nf_index] is "pos_inf" then
                set bad_bound to 1.0 / 0.0
            else
                set bad_bound to (0 - 1.0) / 0.0
            end
            set built to yes
        catch problem
            set built to no
        end
        if built then
            set nf_refused to no
            try
                pointer._djp_parse_array_index("0", bad_bound)
            catch problem
                set nf_refused to yes
            end
            expect nf_refused to be yes
            set nonfinite_checked to nonfinite_checked + 1
        else
            set nonfinite_unconstructible to nonfinite_unconstructible + 1
        end
        set nf_index to nf_index + 1
    end
    expect nonfinite_checked + nonfinite_unconstructible to be 3
    try
        pointer._djp_resolve_tokens({}, 42)
    catch problem
        set rejected to rejected + 1
    end
    try
        pointer._djp_decode_token(7)
    catch problem
        set rejected to rejected + 1
    end
    expect pointer._djp_valid_escape(7) to be no
    expect rejected to be 12
end

test "all refusal paths raise without returning sentinel values"
    import data_json_pointer as pointer
    set attempts to 0
    set thrown to 0
    set probes to [
        to pointer.parse_json_pointer(nothing) end,
        to pointer.parse_json_pointer("no-leading-slash") end,
        to pointer.parse_json_pointer("/bad~x") end,
        to pointer.parse_json_pointer("/trailing~") end,
        to pointer.escape_pointer_token(nothing) end,
        to pointer.resolve_json_pointer({a: 1}, nothing) end,
        to pointer.resolve_json_pointer({a: 1}, "/missing") end,
        to pointer.resolve_json_pointer([1], "/2") end,
        to pointer.resolve_json_pointer([1], "/one") end,
        to pointer.resolve_json_pointer([1], "/-") end,
        to pointer.resolve_json_pointer(nothing, "/a") end,
        to pointer.resolve_json_pointer({a: 1}, [1]) end
    ]
    set position to 0
    while position is less than length(probes)
        set attempts to attempts + 1
        set probe to probes[position]
        try
            probe()
        catch problem
            set thrown to thrown + 1
        end
        set position to position + 1
    end
    expect attempts to be length(probes)
    expect thrown to be attempts
end
