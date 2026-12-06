test "parse_ini reads root keys, comments and sections"
    import data_ini_config to I
    set source to "# global comment\nname = demo\n; another comment\n\n[server]\nhost = localhost\nport = 8080\n"
    set config to I.parse_ini(source)
    expect I.get_key(config, "", "name") to be "demo"
    expect I.get_key(config, "server", "host") to be "localhost"
    expect I.get_key(config, "server", "port") to be "8080"
    expect I.sections(config) to be ["server"]
    expect I.sections(config, yes) to be ["", "server"]
    expect I.section_keys(config, "") to be ["name"]
    expect I.section_keys(config, "server") to be ["host", "port"]
    expect I.has_key(config, "", "name") to be yes
    expect I.has_key(config, "server", "missing") to be no
end
test "parse_ini handles empty documents, blank lines and comment-only input"
    import data_ini_config to I
    expect I.sections(I.parse_ini("")) to be []
    expect I.stringify(I.parse_ini("")) to be ""
    expect I.sections(I.parse_ini("\n\n   \n")) to be []
    expect I.sections(I.parse_ini("# only\n; comments\n\t\n")) to be []
    expect I.section_keys(I.parse_ini(""), "") to be []
    expect I.get_key(I.parse_ini(""), "", "missing") is nothing to be yes
end
test "parse_ini normalizes BOM, CRLF, lone CR and surrounding whitespace"
    import data_ini_config to I
    set source to bytes.text([239, 187, 191]) + "a = 1\r\n[b]\r\nc = 2\rd = 3\n  [ spaced ]  \n key = value \n"
    set config to I.parse_ini(source)
    expect I.get_key(config, "", "a") to be "1"
    expect I.get_key(config, "b", "c") to be "2"
    expect I.get_key(config, "b", "d") to be "3"
    expect I.sections(config) to be ["b", "spaced"]
    expect I.get_key(config, "spaced", "key") to be "value"
end
test "parse_ini reads both equals and colon delimiters"
    import data_ini_config to I
    set config to I.parse_ini("name : value\n[server]\nhost = localhost\nport:8080\n")
    expect I.get_key(config, "", "name") to be "value"
    expect I.get_key(config, "server", "host") to be "localhost"
    expect I.get_key(config, "server", "port") to be "8080"
end
test "parse_ini treats only the first delimiter as the separator"
    import data_ini_config to I
    set config to I.parse_ini("url = http://example.com/a=b#frag\nexpr = a=b=c\n[paths]\nwin = C:\\temp\n")
    expect I.get_key(config, "", "url") to be "http://example.com/a=b#frag"
    expect I.get_key(config, "", "expr") to be "a=b=c"
    expect I.get_key(config, "paths", "win") to be "C:\\temp"
end
test "parse_ini keeps inline comment markers in values by default"
    import data_ini_config to I
    set config to I.parse_ini("color = #ff0000\na = value ; tail\nb = value # tail\n")
    expect I.get_key(config, "", "color") to be "#ff0000"
    expect I.get_key(config, "", "a") to be "value ; tail"
    expect I.get_key(config, "", "b") to be "value # tail"
end
test "parse_ini strips inline comments only when enabled and respects quotes"
    import data_ini_config to I
    set options to {inline_comment_prefixes: [";", "#"]}
    set config to I.parse_ini("a = value # comment\nb = \"x # y\" ; tail\nc = 'p ; q'\nd = # whole comment\n", options)
    expect I.get_key(config, "", "a") to be "value"
    expect I.get_key(config, "", "b") to be "\"x # y\""
    expect I.get_key(config, "", "c") to be "'p ; q'"
    expect I.get_key(config, "", "d") to be ""
end
test "parse_ini preserves quotes by default and can strip them on request"
    import data_ini_config to I
    set kept to I.parse_ini("a = \"hello\"\nb = 'world'\nc = \"\"\n")
    expect I.get_key(kept, "", "a") to be "\"hello\""
    expect I.get_key(kept, "", "b") to be "'world'"
    expect I.get_key(kept, "", "c") to be "\"\""
    set stripped to I.parse_ini("a = \"hello\"\nb = 'world'\nc = \"\"\nd = \"unterminated\n", {strip_quotes: yes})
    expect I.get_key(stripped, "", "a") to be "hello"
    expect I.get_key(stripped, "", "b") to be "world"
    expect I.get_key(stripped, "", "c") to be ""
    expect I.get_key(stripped, "", "d") to be "\"unterminated"
end
test "parse_ini reads unicode keys, values and sections"
    import data_ini_config to I
    set config to I.parse_ini("café = über\n[sección]\nключ = значение 😀\n")
    expect I.get_key(config, "", "café") to be "über"
    expect I.sections(config) to be ["sección"]
    expect I.get_key(config, "sección", "ключ") to be "значение 😀"
    set again to I.parse_ini(I.stringify(config))
    expect I.get_key(again, "", "café") to be "über"
    expect I.get_key(again, "sección", "ключ") to be "значение 😀"
end
test "parse_ini accepts section names with spaces and dots"
    import data_ini_config to I
    set config to I.parse_ini("[my section.v1]\nkey = 1\n[a.b.c]\nkey = 2\n")
    expect I.sections(config) to be ["my section.v1", "a.b.c"]
    expect I.get_key(config, "my section.v1", "key") to be "1"
    expect I.get_key(config, "a.b.c", "key") to be "2"
end
test "parse_ini allows trailing comments after a section header"
    import data_ini_config to I
    set config to I.parse_ini("[a] ; trailing\nkey = 1\n[b]\t# trailing\nkey = 2\n")
    expect I.sections(config) to be ["a", "b"]
    expect I.get_key(config, "a", "key") to be "1"
    expect I.get_key(config, "b", "key") to be "2"
end
test "parse_ini accepts a list of lines"
    import data_ini_config to I
    set config to I.parse_ini(["root = top", "[server]", "host = localhost"])
    expect I.get_key(config, "", "root") to be "top"
    expect I.get_key(config, "server", "host") to be "localhost"
end
test "parse_ini rejects malformed input"
    import data_ini_config to I
    set invalid_sources to ["[a\n", "[]\n", "[a] trailing\n", "[a]]\n", "[[a]]\n", "= 1\n", "   = 1\n", "novalue\n", "a = 1\n[a\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            I.parse_ini(source)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "parse_ini rejects NUL bytes and invalid option records"
    import data_ini_config to I
    set nul_source to "a = 1" + bytes.text([0]) + "\n"
    set rejected_nul to no
    try
        I.parse_ini(nul_source)
    catch problem
        set rejected_nul to yes
    end
    expect rejected_nul to be yes
    set rejected_non_text to no
    try
        I.parse_ini(42)
    catch problem
        set rejected_non_text to yes
    end
    expect rejected_non_text to be yes
    set bad_options to ["not a record", {delimiters: ""}, {delimiters: ["=="]}, {comment_prefixes: [""]}]
    set all_rejected to yes
    for each options in bad_options
        set rejected to no
        try
            I.parse_ini("a = 1\n", options)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "parse_ini refuses duplicate keys and sections in strict mode"
    import data_ini_config to I
    set invalid_sources to ["a = 1\na = 2\n", "[s]\na = 1\na = 2\n", "[s]\na = 1\n[s]\nb = 2\n"]
    set all_rejected to yes
    for each source in invalid_sources
        set rejected to no
        try
            I.parse_ini(source)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "parse_ini merges duplicates and keeps first insertion order when not strict"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\nb = 2\na = 9\n[s]\nx = 1\ny = 2\n[s]\nx = 8\nz = 3\n", {strict: no})
    expect I.section_keys(config, "") to be ["a", "b"]
    expect I.get_key(config, "", "a") to be "9"
    expect I.section_keys(config, "s") to be ["x", "y", "z"]
    expect I.get_key(config, "s", "x") to be "8"
    expect I.sections(config) to be ["s"]
end
test "parse_ini allows duplicate keys in different sections"
    import data_ini_config to I
    set config to I.parse_ini("[a]\nkey = 1\n[b]\nkey = 2\n")
    expect I.get_key(config, "a", "key") to be "1"
    expect I.get_key(config, "b", "key") to be "2"
end
test "parse_ini is case sensitive by default"
    import data_ini_config to I
    set config to I.parse_ini("Name = 1\nname = 2\n[Server]\nHost = x\n")
    expect I.section_keys(config, "") to be ["Name", "name"]
    expect I.get_key(config, "", "Name") to be "1"
    expect I.get_key(config, "", "name") to be "2"
    expect I.sections(config) to be ["Server"]
    expect I.get_key(config, "Server", "Host") to be "x"
end
test "parse_ini can fold keys and sections case-insensitively"
    import data_ini_config to I
    set config to I.parse_ini("Name = Demo\n[Server]\nHost = x\n", {case_sensitive: no, strict: no})
    expect I.sections(config) to be ["server"]
    expect I.section_keys(config, "") to be ["name"]
    expect I.get_key(config, "SERVER", "HOST") to be "x"
    expect I.get_key(config, "", "NAME") to be "Demo"
    set rejected to no
    try
        I.parse_ini("Name = 1\nname = 2\n", {case_sensitive: no})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse_ini supports allow_no_value"
    import data_ini_config to I
    set rejected to no
    try
        I.parse_ini("flag\n")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set config to I.parse_ini("flag\n[s]\nother\n", {allow_no_value: yes})
    expect I.has_key(config, "", "flag") to be yes
    expect I.get_key(config, "", "flag") is nothing to be yes
    expect I.has_key(config, "s", "other") to be yes
    expect I.stringify(config) to be "flag\n\n[s]\nother\n"
end
test "parse_ini supports custom delimiters and comment prefixes"
    import data_ini_config to I
    set config to I.parse_ini("a | 1\n[s]\nb | 2\n// comment\n", {delimiters: "|", comment_prefixes: ["//"]})
    expect I.get_key(config, "", "a") to be "1"
    expect I.get_key(config, "s", "b") to be "2"
    expect I.stringify(config) to be "a | 1\n\n[s]\nb | 2\n"
    set rejected to no
    try
        I.parse_ini("a : 1\n", {delimiters: "="})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "get_key supports root, section, dotted, fallback and missing lookups"
    import data_ini_config to I
    set config to I.parse_ini("name = demo\n[server]\nhost = localhost\nport = 8080\n")
    expect I.get_key(config, "", "name") to be "demo"
    expect I.get_key(config, "server", "host") to be "localhost"
    expect I.get_key(config, "server.host") to be "localhost"
    expect I.get_key(config, "server", "missing") is nothing to be yes
    expect I.get_key(config, "server", "missing", 7) to be 7
    expect I.get_key(config, "missing") is nothing to be yes
    expect I.get_key(config, "missing", 0) to be 0
    expect I.get_key(config, "", "missing", "fallback") to be "fallback"
    expect I.get_key(config, "missing", "key", "fallback") to be "fallback"
    expect I.get_key("not a record", "", "key", "fallback") to be "fallback"
    expect I.get_key(config, "server", "host") to be "localhost"
end
test "get_key returns a stored no-value key as nothing"
    import data_ini_config to I
    set config to I.parse_ini("flag\n", {allow_no_value: yes})
    expect I.get_key(config, "", "flag") is nothing to be yes
    expect I.has_key(config, "", "flag") to be yes
end
test "set_key creates and overwrites keys without mutating the original"
    import data_ini_config to I
    set base to I.parse_ini("a = 1\n[s]\nb = 2\n")
    set config to I.set_key(base, "", "root", "yes")
    set config to I.set_key(config, "s", "c", "3")
    set config to I.set_key(config, "new", "x", "9")
    set config to I.set_key(config, "s", "b", "20")
    expect I.get_key(base, "", "root") is nothing to be yes
    expect I.get_key(config, "", "root") to be "yes"
    expect I.section_keys(config, "") to be ["a", "root"]
    expect I.section_keys(config, "s") to be ["b", "c"]
    expect I.get_key(config, "s", "b") to be "20"
    expect I.get_key(config, "s", "c") to be "3"
    expect I.get_key(config, "new", "x") to be "9"
    expect I.sections(config) to be ["s", "new"]
end
test "set_key supports the three argument root convenience form"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set config to I.set_key(config, "global", "value")
    expect I.get_key(config, "", "global") to be "value"
    expect I.section_keys(config, "") to be ["a", "global"]
end
test "set_key honors case-insensitive configuration"
    import data_ini_config to I
    set config to I.parse_ini("[S]\nA = 1\n", {case_sensitive: no})
    set config to I.set_key(config, "s", "a", "2")
    set config to I.set_key(config, "T", "B", "3")
    expect I.sections(config) to be ["s", "t"]
    expect I.get_key(config, "S", "A") to be "2"
    expect I.get_key(config, "t", "b") to be "3"
end
test "set_key rejects invalid input"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set bad_calls to [{kind: "non_record"}, {kind: "empty_key", section: "", key: ""}, {kind: "spaced_key", section: "", key: " a"}, {kind: "delimiter_key", section: "", key: "a=b"}, {kind: "comment_key", section: "", key: "#a"}, {kind: "bracket_key", section: "", key: "[a"}, {kind: "bad_section", section: "a]", key: "b"}, {kind: "newline_value", section: "", key: "b", value: "x\ny"}]
    set all_rejected to yes
    for each call in bad_calls
        set rejected to no
        try
            if call.kind is "non_record" then
                I.set_key("not a record", "k", "v")
            else if call.kind is "newline_value" then
                I.set_key(config, call.section, call.key, call.value)
            else
                I.set_key(config, call.section, call.key, "v")
            end
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "sections and section_keys tolerate missing and non-record inputs"
    import data_ini_config to I
    set config to I.parse_ini("[a]\nx = 1\n[b]\ny = 2\n")
    expect I.sections(config) to be ["a", "b"]
    expect I.sections(config, no) to be ["a", "b"]
    expect I.sections(config, yes) to be ["", "a", "b"]
    expect I.sections("not a record") to be []
    expect I.section_keys(config, "missing") to be []
    expect I.section_keys(config, 42) to be []
    expect I.section_keys("not a record", "") to be []
end
test "stringify writes stable canonical output and round-trips"
    import data_ini_config to I
    set config to I.parse_ini("name = demo\n[server]\nhost = localhost\nport = 8080\n")
    expect I.stringify(config) to be "name = demo\n\n[server]\nhost = localhost\nport = 8080\n"
    set again to I.parse_ini(I.stringify(config))
    expect I.get_key(again, "", "name") to be "demo"
    expect I.get_key(again, "server", "host") to be "localhost"
    expect I.get_key(again, "server", "port") to be "8080"
    expect I.stringify(again) to be I.stringify(config)
end
test "stringify writes sections without a leading blank line when there are no root keys"
    import data_ini_config to I
    set config to I.parse_ini("[a]\nx = 1\n[b]\ny = 2\n")
    expect I.stringify(config) to be "[a]\nx = 1\n\n[b]\ny = 2\n"
    set config to I.parse_ini("only = 1\n")
    expect I.stringify(config) to be "only = 1\n"
end
test "stringify writes non-text values deterministically"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set config to I.set_key(config, "", "number", 42)
    set config to I.set_key(config, "", "flag", yes)
    set config to I.set_key(config, "", "off", no)
    set config to I.set_key(config, "", "items", [1, 2, 3])
    set rendered to I.stringify(config)
    expect text.index_of(rendered, "number = 42") is not nothing to be yes
    expect text.index_of(rendered, "flag = true") is not nothing to be yes
    expect text.index_of(rendered, "off = false") is not nothing to be yes
    expect text.index_of(rendered, "items = [1, 2, 3]") is not nothing to be yes
    set again to I.parse_ini(rendered)
    expect I.get_key(again, "", "number") to be "42"
    expect I.get_key(again, "", "flag") to be "true"
    expect I.get_key(again, "", "off") to be "false"
    expect I.get_key(again, "", "items") to be "[1, 2, 3]"
end
test "stringify accepts a plain nested record"
    import data_ini_config to I
    expect I.stringify({a: "1", s: {b: "2"}}) to be "a = 1\n\n[s]\nb = 2\n"
    expect I.stringify({}) to be ""
    expect I.stringify({root: "x"}) to be "root = x\n"
end
test "stringify rejects invalid configs and unsafe text"
    import data_ini_config to I
    set bad_values to [{kind: "non_record"}, {kind: "empty_key", record: collections.namedtuple([""], ["x"])}, {kind: "delimiter_key", record: collections.namedtuple(["a=b"], ["x"])}, {kind: "bracket_key", record: collections.namedtuple(["[a"], ["x"])}, {kind: "comment_key", record: collections.namedtuple(["#a"], ["x"])}, {kind: "bad_section", record: collections.namedtuple(["a]"], [{b: "1"}])}, {kind: "newline_value", record: {a: "x\ny"}}, {kind: "carriage_value", record: {a: "x\ry"}}, {kind: "space_value", record: {a: " x"}}, {kind: "nul_value", record: {a: "x" + bytes.text([0])}}]
    set all_rejected to yes
    for each item in bad_values
        set rejected to no
        try
            if item.kind is "non_record" then
                I.stringify([1, 2])
            else
                I.stringify(item.record)
            end
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "stringify can reuse a custom delimiter"
    import data_ini_config to I
    set config to I.parse_ini("a | 1\n[s]\nb | 2\n", {delimiters: "|"})
    expect I.stringify(config) to be "a | 1\n\n[s]\nb | 2\n"
    set again to I.parse_ini(I.stringify(config), {delimiters: "|"})
    expect I.get_key(again, "", "a") to be "1"
    expect I.get_key(again, "s", "b") to be "2"
end
test "parse_ini handles a large deterministic document"
    import data_ini_config to I
    set lines to ["root = top"]
    set expected_sections to []
    set index to 0
    while index < 200
        set name to "section_" + to_text(index)
        set expected_sections to push(expected_sections, name)
        set lines to push(lines, "[" + name + "]")
        set lines to push(lines, "key = value_" + to_text(index))
        set index to index + 1
    end
    set config to I.parse_ini(text.join(lines, "\n") + "\n")
    expect length(I.sections(config)) to be 200
    expect I.get_key(config, "", "root") to be "top"
    expect I.get_key(config, "section_0", "key") to be "value_0"
    expect I.get_key(config, "section_199", "key") to be "value_199"
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered)
    expect I.get_key(again, "section_150", "key") to be "value_150"
    expect I.stringify(again) to be rendered
end
test "parse_ini handles a large value and many keys in one section"
    import data_ini_config to I
    set pieces to []
    set index to 0
    while index < 2000
        set pieces to push(pieces, "x")
        set index to index + 1
    end
    set big to text.join(pieces, "")
    set source to "big = " + big + "\n[s]\n"
    set keys to []
    set index to 0
    while index < 300
        set key to "k" + to_text(index)
        set keys to push(keys, key)
        set source to source + key + " = " + to_text(index) + "\n"
        set index to index + 1
    end
    set config to I.parse_ini(source)
    expect length(I.get_key(config, "", "big")) to be 2000
    expect I.get_key(config, "", "big") to be big
    expect I.section_keys(config, "s") to be keys
    expect I.get_key(config, "s", "k299") to be "299"
    expect I.stringify(I.parse_ini(I.stringify(config))) to be I.stringify(config)
end
test "stringify round-trips strip_quotes values with surrounding spaces and tabs"
    import data_ini_config to I
    set options to {strip_quotes: yes}
    set config to I.parse_ini("a = \" x \"\nb = \"\ty\t\"\nc = '  z  '\n", options)
    set config to I.set_key(config, "", "d", "  set  ")
    expect I.get_key(config, "", "a") to be " x "
    expect I.get_key(config, "", "b") to be "\ty\t"
    expect I.get_key(config, "", "c") to be "  z  "
    expect I.get_key(config, "", "d") to be "  set  "
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.get_key(again, "", "a") to be " x "
    expect I.get_key(again, "", "b") to be "\ty\t"
    expect I.get_key(again, "", "c") to be "  z  "
    expect I.get_key(again, "", "d") to be "  set  "
    expect I.stringify(again) to be rendered
end
test "stringify round-trips strip_quotes values that start and end with quotes"
    import data_ini_config to I
    set options to {strip_quotes: yes}
    set config to I.parse_ini("a = 1\n", options)
    set config to I.set_key(config, "", "double", "\"hello\"")
    set config to I.set_key(config, "", "single", "'hello'")
    set config to I.set_key(config, "", "mixed", "'a\"b'")
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.get_key(again, "", "double") to be "\"hello\""
    expect I.get_key(again, "", "single") to be "'hello'"
    expect I.get_key(again, "", "mixed") to be "'a\"b'"
    expect I.stringify(again) to be rendered
end
test "stringify quotes inline-marker values when strip_quotes is enabled"
    import data_ini_config to I
    set options to {inline_comment_prefixes: [";", "#"], strip_quotes: yes}
    set config to I.parse_ini("a = x\n", options)
    set config to I.set_key(config, "", "a", "left ; right")
    set config to I.set_key(config, "", "b", "#x")
    set config to I.set_key(config, "", "c", "said \"left ; right\"")
    set config to I.set_key(config, "", "d", "'left ; right'")
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.get_key(again, "", "a") to be "left ; right"
    expect I.get_key(again, "", "b") to be "#x"
    expect I.get_key(again, "", "c") to be "said \"left ; right\""
    expect I.get_key(again, "", "d") to be "'left ; right'"
    expect I.stringify(again) to be rendered
end
test "stringify rejects inline-marker values that cannot round-trip without strip_quotes"
    import data_ini_config to I
    set options to {inline_comment_prefixes: [";", "#"]}
    set config to I.parse_ini("a = x\n", options)
    set config to I.set_key(config, "", "a", "left ; right")
    set rejected to no
    try
        I.stringify(config)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set config to I.set_key(config, "", "a", "#x")
    set rejected to no
    try
        I.stringify(config)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set config to I.set_key(config, "", "a", "said \"left ; right\"")
    set again to I.parse_ini(I.stringify(config), options)
    expect I.get_key(again, "", "a") to be "said \"left ; right\""
end
test "set_key rejects no-value writes unless allow_no_value is enabled"
    import data_ini_config to I
    set config to I.parse_ini("a = 1\n")
    set rejected to no
    try
        I.set_key(config, "", "flag", nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        I.stringify({flag: nothing})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set options to {allow_no_value: yes}
    set config to I.parse_ini("a = 1\n", options)
    set config to I.set_key(config, "", "flag", nothing)
    expect I.has_key(config, "", "flag") to be yes
    expect I.get_key(config, "", "flag") is nothing to be yes
    set rendered to I.stringify(config)
    set again to I.parse_ini(rendered, options)
    expect I.has_key(again, "", "flag") to be yes
    expect I.get_key(again, "", "flag") is nothing to be yes
    expect I.stringify(again) to be rendered
end
test "stringify rejects empty section names instead of dropping them"
    import data_ini_config to I
    set rejected to no
    try
        I.stringify(collections.namedtuple([""], [{a: "1"}]))
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse_ini rejects configparser-style continuation lines explicitly"
    import data_ini_config to I
    set rejected to no
    try
        I.parse_ini("description = first line\n    second line\n")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
