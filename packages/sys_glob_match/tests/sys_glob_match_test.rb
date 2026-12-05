// Tests for the sys_glob_match package.
test "glob_is_match handles stars, question marks and literals"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("*.rb", "main.txt") to be no
    expect sys_glob_match.glob_is_match("file?.txt", "file1.txt") to be yes
    expect sys_glob_match.glob_is_match("file?.txt", "file10.txt") to be no
    expect sys_glob_match.glob_is_match("*", "") to be yes
    expect sys_glob_match.glob_is_match("?", "") to be no
    expect sys_glob_match.glob_is_match("literal", "literal") to be yes
    expect sys_glob_match.glob_is_match("literal", "other") to be no
    expect sys_glob_match.glob_is_match("", "") to be yes
    expect sys_glob_match.glob_is_match("", "a") to be no
end
test "glob_is_match accepts the text first when the pattern is unambiguous"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("main.rb", "*.rb") to be yes
    expect sys_glob_match.glob_is_match("main.txt", "*.rb") to be no
    expect sys_glob_match.glob_is_match("file7.txt", "file?.txt") to be yes
end
test "glob_is_match supports character classes, ranges and negation"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[abc]*", "apple") to be yes
    expect sys_glob_match.glob_is_match("[abc]*", "dog") to be no
    expect sys_glob_match.glob_is_match("[!abc]*", "dog") to be yes
    expect sys_glob_match.glob_is_match("[!abc]*", "apple") to be no
    expect sys_glob_match.glob_is_match("[^a-z]", "5") to be yes
    expect sys_glob_match.glob_is_match("[^a-z]", "a") to be no
    expect sys_glob_match.glob_is_match("[a-z][0-9]", "b7") to be yes
    expect sys_glob_match.glob_is_match("[a-z][0-9]", "B7") to be no
    expect sys_glob_match.glob_is_match("data_[0-9].csv", "data_3.csv") to be yes
    expect sys_glob_match.glob_is_match("data_[0-9].csv", "data_x.csv") to be no
end
test "glob_is_match handles bracket literals, escaped members and reversed ranges"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[]a]", "]") to be yes
    expect sys_glob_match.glob_is_match("[]a]", "a") to be yes
    expect sys_glob_match.glob_is_match("[]a]", "b") to be no
    expect sys_glob_match.glob_is_match("[a\\-z]", "-") to be yes
    expect sys_glob_match.glob_is_match("[a\\-z]", "b") to be no
    expect sys_glob_match.glob_is_match("[z-a]", "m") to be no
    expect sys_glob_match.glob_is_match("[z-a]", "z") to be yes
    expect sys_glob_match.glob_is_match("[z-a]", "-") to be yes
    expect sys_glob_match.glob_is_match("[!z-a]", "m") to be yes
    expect sys_glob_match.glob_is_match("[!z-a]", "-") to be no
end
test "glob_is_match is path aware when the pattern contains a slash"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/*.rb", "src/lib/main.rb") to be no
    expect sys_glob_match.glob_is_match("src/?ain.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/?ain.rb", "src/plain.rb") to be no
    expect sys_glob_match.glob_is_match("src/?ain.rb", "src//ain.rb") to be no
end
test "glob_is_match supports globstars across directories"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("src/**/*.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/*.rb", "src/lib/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/*.rb", "lib/main.rb") to be no
    expect sys_glob_match.glob_is_match("**/*.rb", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("**/*.rb", "a/b/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**", "src/a/b.txt") to be yes
    expect sys_glob_match.glob_is_match("src/**/main.rb", "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match("src/**/main.rb", "src/lib/main.rb") to be yes
end
test "glob_is_match supports brace alternatives and nesting"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("*.{rb,txt}", "main.rb") to be yes
    expect sys_glob_match.glob_is_match("*.{rb,txt}", "main.txt") to be yes
    expect sys_glob_match.glob_is_match("*.{rb,txt}", "main.md") to be no
    expect sys_glob_match.glob_is_match("a{b,c}d", "abd") to be yes
    expect sys_glob_match.glob_is_match("a{b,c}d", "acd") to be yes
    expect sys_glob_match.glob_is_match("a{b,c}d", "ad") to be no
    expect sys_glob_match.glob_is_match("a{b,{c,d}}e", "ace") to be yes
    expect sys_glob_match.glob_is_match("a{b,{c,d}}e", "ade") to be yes
    expect sys_glob_match.glob_is_match("a{b,{c,d}}e", "abe") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{c,d}{e,f}", "bdf") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{c,d}{e,f}", "bdg") to be no
end
test "glob_is_match treats escaped metacharacters literally"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("\\*.rb", "*.rb") to be yes
    expect sys_glob_match.glob_is_match("\\*.rb", "x.rb") to be no
    expect sys_glob_match.glob_is_match("\\?.txt", "?.txt") to be yes
    expect sys_glob_match.glob_is_match("\\?.txt", "a.txt") to be no
    expect sys_glob_match.glob_is_match("\\[abc\\]", "[abc]") to be yes
    expect sys_glob_match.glob_is_match("\\{a,b\\}", "{a,b}") to be yes
    expect sys_glob_match.glob_is_match("\\a", "a") to be yes
    expect sys_glob_match.glob_is_match("a\\ b", "a b") to be yes
    expect sys_glob_match.glob_is_match("\\/", "/") to be yes
    expect sys_glob_match.glob_is_match("\\a", "b") to be no
end
test "glob_is_match treats malformed syntax as literal text"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("[", "[") to be yes
    expect sys_glob_match.glob_is_match("[abc", "[abc") to be yes
    expect sys_glob_match.glob_is_match("[]", "[]") to be yes
    expect sys_glob_match.glob_is_match("a{b", "a{b") to be yes
    expect sys_glob_match.glob_is_match("a}b", "a}b") to be yes
    expect sys_glob_match.glob_is_match("abc\\", "abc\\") to be yes
end
test "glob_compile returns a reusable compiled record"
    import sys_glob_match
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect compiled.pattern to be "*.rb"
    expect compiled.regex to be "^[\\s\\S]*\\.rb$"
    expect compiled.path_mode to be no
    expect compiled.alternatives to be ["*.rb"]
    expect sys_glob_match.glob_is_match(compiled, "main.rb") to be yes
    expect sys_glob_match.glob_is_match(compiled, "main.txt") to be no
    expect sys_glob_match.glob_to_regex(compiled) to be "^[\\s\\S]*\\.rb$"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_compile(compiled), "main.rb") to be yes
end
test "glob_compile records brace alternatives and path mode"
    import sys_glob_match
    set compiled to sys_glob_match.glob_compile("src/*.{rb,txt}")
    expect compiled.pattern to be "src/*.{rb,txt}"
    expect compiled.regex to be "^(?:src/[^/]*\\.rb|src/[^/]*\\.txt)$"
    expect compiled.path_mode to be yes
    expect compiled.alternatives to be ["src/*.rb", "src/*.txt"]
    expect sys_glob_match.glob_is_match(compiled, "src/main.rb") to be yes
    expect sys_glob_match.glob_is_match(compiled, "src/lib/main.rb") to be no
end
test "glob_to_regex produces anchored regular expressions"
    import sys_glob_match
    expect sys_glob_match.glob_to_regex("*.txt") to be "^[\\s\\S]*\\.txt$"
    expect sys_glob_match.glob_to_regex("a.b+c") to be "^a\\.b\\+c$"
    expect sys_glob_match.glob_to_regex("file?.txt") to be "^file[\\s\\S]\\.txt$"
    expect sys_glob_match.glob_to_regex("[!a-z]*.txt") to be "^[^a-z][\\s\\S]*\\.txt$"
    expect sys_glob_match.glob_to_regex("\\*.txt") to be "^\\*\\.txt$"
    expect sys_glob_match.glob_to_regex("src/*.rb") to be "^src/[^/]*\\.rb$"
    expect sys_glob_match.glob_to_regex("src/**/*.rb") to be "^src/(?:[\\s\\S]*/)?[^/]*\\.rb$"
    expect sys_glob_match.glob_to_regex("*.{rb,txt}") to be "^(?:[\\s\\S]*\\.rb|[\\s\\S]*\\.txt)$"
    expect sys_glob_match.glob_to_regex("[z-a]") to be "^[z\\-a]$"
end
test "glob_match_list filters a list in order"
    import sys_glob_match
    set names to ["main.rb", "main.txt", "lib/util.rb", "lib/util.txt", "README.md"]
    expect sys_glob_match.glob_match_list("*.rb", names) to be ["main.rb", "lib/util.rb"]
    expect sys_glob_match.glob_match_list("*.txt", names) to be ["main.txt", "lib/util.txt"]
    expect sys_glob_match.glob_match_list("lib/*.rb", names) to be ["lib/util.rb"]
    expect sys_glob_match.glob_match_list("*.md", names) to be ["README.md"]
    expect sys_glob_match.glob_match_list("*.{rb,md}", names) to be ["main.rb", "lib/util.rb", "README.md"]
    expect sys_glob_match.glob_match_list("*.c", names) to be []
    expect sys_glob_match.glob_match_list("*.rb", []) to be []
end
test "glob_match_list accepts reversed arguments, pattern lists and compiled patterns"
    import sys_glob_match
    set names to ["a.rb", "b.txt", "c.md", "d.rb"]
    expect sys_glob_match.glob_match_list(names, "*.rb") to be ["a.rb", "d.rb"]
    expect sys_glob_match.glob_match_list(["*.txt", "*.md"], names) to be ["b.txt", "c.md"]
    set compiled to sys_glob_match.glob_compile("*.rb")
    expect sys_glob_match.glob_match_list(compiled, names) to be ["a.rb", "d.rb"]
    expect sys_glob_match.glob_match_list([], names) to be []
    expect sys_glob_match.glob_match_list("*.rb", ["a.rb", "a.rb", "b.txt"]) to be ["a.rb", "a.rb"]
end
test "glob_escape escapes glob metacharacters and round trips"
    import sys_glob_match
    expect sys_glob_match.glob_escape("") to be ""
    expect sys_glob_match.glob_escape("plain/path.txt") to be "plain/path.txt"
    expect sys_glob_match.glob_escape("*.rb") to be "\\*.rb"
    expect sys_glob_match.glob_escape("a?b[cd]{e,f}") to be "a\\?b\\[cd\\]\\{e,f\\}"
    expect sys_glob_match.glob_escape("a\\b") to be "a\\\\b"
    set literal to "some/path?/**file**{}.txt"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(literal), literal) to be yes
    set tricky to "a*b?c[d]{e,f}\\g"
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(tricky), tricky) to be yes
    expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape("*.rb"), "x.rb") to be no
    expect sys_glob_match.glob_match_list(sys_glob_match.glob_escape("*.rb"), ["*.rb", "x.rb"]) to be ["*.rb"]
end
test "glob_is_pattern identifies unescaped glob syntax"
    import sys_glob_match
    expect sys_glob_match.glob_is_pattern("*.rb") to be yes
    expect sys_glob_match.glob_is_pattern("file?.txt") to be yes
    expect sys_glob_match.glob_is_pattern("[abc]") to be yes
    expect sys_glob_match.glob_is_pattern("{a,b}") to be yes
    expect sys_glob_match.glob_is_pattern("plain.txt") to be no
    expect sys_glob_match.glob_is_pattern("") to be no
    expect sys_glob_match.glob_is_pattern("\\*") to be no
    expect sys_glob_match.glob_is_pattern("\\?") to be no
    expect sys_glob_match.glob_is_pattern("\\[abc\\]") to be no
    expect sys_glob_match.glob_is_pattern("a[b") to be yes
    expect sys_glob_match.glob_is_pattern(sys_glob_match.glob_compile("*.rb")) to be yes
end
test "public functions reject non-text arguments"
    import sys_glob_match
    set rejected to no
    try
        sys_glob_match.glob_compile(1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile(nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match(1, "*")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match("*", nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list("*.rb", "not a list")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list("*.rb", [1])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([1], "*.rb")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_escape(42)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_to_regex(42)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern(yes)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "public functions reject NUL characters and malformed compiled records"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_is_match("a" + nul, "a")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match("a", "a" + nul)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_escape("a" + nul)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({foo: "bar"})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match({foo: "bar"}, "a")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "stress: large match lists and long patterns remain stable"
    import sys_glob_match
    set names to []
    for each i from 0 to 599
        set names to push(names, "dir" + to_text(i % 20) + "/file" + to_text(i) + ".rb")
        set names to push(names, "dir" + to_text(i % 20) + "/file" + to_text(i) + ".txt")
    end
    expect length(sys_glob_match.glob_match_list("**/*.rb", names)) to be 600
    expect length(sys_glob_match.glob_match_list("**/*.txt", names)) to be 600
    expect length(sys_glob_match.glob_match_list("**/*.md", names)) to be 0
    set long_name to ""
    for each i from 0 to 199
        set long_name to long_name + "x"
    end
    set long_pattern to ""
    for each i from 0 to 60
        set long_pattern to long_pattern + "*"
    end
    expect sys_glob_match.glob_is_match(long_pattern + ".ruby", long_name + ".ruby") to be yes
    expect sys_glob_match.glob_is_match(long_pattern + ".ruby", long_name + ".python") to be no
end
test "stress: brace expansion and malformed globs terminate"
    import sys_glob_match
    set pattern to "{a,b,c,d,e,f,g,h,i,j}"
    for each i from 0 to 1
        set pattern to pattern + "{a,b,c,d,e,f,g,h,i,j}"
    end
    expect sys_glob_match.glob_is_match(pattern, "abc") to be yes
    expect sys_glob_match.glob_is_match(pattern, "zzz") to be no
    set malformed to "["
    for each i from 0 to 100
        set malformed to malformed + "{[("
    end
    expect sys_glob_match.glob_is_pattern(malformed) to be yes
    expect sys_glob_match.glob_is_match(malformed, malformed) to be yes
end
test "glob wildcards and globstars match embedded newlines"
    import sys_glob_match
    set newline to bytes.text([10])
    set embedded to "a" + newline + "b"
    expect sys_glob_match.glob_is_match("*", embedded) to be yes
    expect sys_glob_match.glob_is_match("?", newline) to be yes
    expect sys_glob_match.glob_is_match("a?b", embedded) to be yes
    expect sys_glob_match.glob_is_match("a*b", embedded) to be yes
    expect sys_glob_match.glob_is_match("**", embedded) to be yes
    expect sys_glob_match.glob_is_match("a**b", embedded) to be yes
    expect sys_glob_match.glob_is_match("src/**", "src/a" + newline + "b") to be yes
    expect sys_glob_match.glob_is_match("**/x", "a" + newline + "b/x") to be yes
    expect sys_glob_match.glob_is_match("**/x", "x") to be yes
    expect sys_glob_match.glob_is_match("**/**/x", "a" + newline + "b/c" + newline + "d/x") to be yes
    expect sys_glob_match.glob_is_match("**/*", embedded) to be yes
    expect sys_glob_match.glob_is_match("src/*", "src/a" + newline + "b") to be yes
    expect sys_glob_match.glob_is_match("src/?", "src/" + newline) to be yes
end
test "unbalanced brace groups remain literal text"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("{a,{b,c}", "{a,{b,c}") to be yes
    expect sys_glob_match.glob_is_match("{a,{b,c}", "b") to be no
    expect sys_glob_match.glob_is_match("x{a{b,c}d", "x{a{b,c}d") to be yes
    expect sys_glob_match.glob_is_match("x{a{b,c}d", "xbd") to be no
    set later to "{a,{b,c}x{d,e}"
    expect sys_glob_match.glob_is_match(later, later) to be yes
    expect sys_glob_match.glob_is_match(later, "{axd") to be no
    expect sys_glob_match.glob_is_match(later, "axd") to be no
    set mixed to "a" + "{" + "b}" + "c{d,e"
    expect sys_glob_match.glob_is_match(mixed, mixed) to be yes
    expect sys_glob_match.glob_is_match(mixed, "abc{d,e") to be no
end
test "brace alternatives support empty parts and escaped commas"
    import sys_glob_match
    expect sys_glob_match.glob_is_match("{,x}", "") to be yes
    expect sys_glob_match.glob_is_match("{,x}", "x") to be yes
    expect sys_glob_match.glob_is_match("{,x}", "y") to be no
    expect sys_glob_match.glob_is_match("{x,}", "") to be yes
    expect sys_glob_match.glob_is_match("{x,}", "x") to be yes
    expect sys_glob_match.glob_is_match("{x,}", "y") to be no
    expect sys_glob_match.glob_is_match("{a\\,b,c}", "a,b") to be yes
    expect sys_glob_match.glob_is_match("{a\\,b,c}", "c") to be yes
    expect sys_glob_match.glob_is_match("{a\\,b,c}", "a") to be no
    expect sys_glob_match.glob_to_regex("{,x}") to be "^(?:|x)$"
    expect sys_glob_match.glob_to_regex("{x,}") to be "^(?:x|)$"
end
test "balanced single-part braces do not hide later alternatives"
    import sys_glob_match
    set single to "a" + "{" + "b}" + "c{d,e}"
    expect sys_glob_match.glob_is_match(single, "abcd") to be yes
    expect sys_glob_match.glob_is_match(single, "abce") to be yes
    expect sys_glob_match.glob_is_match(single, "a" + "{" + "b}cd") to be no
    expect sys_glob_match.glob_is_match("{" + "b}" + "{c,d}", "bc") to be yes
    expect sys_glob_match.glob_is_match("{" + "b}" + "{c,d}", "bd") to be yes
    expect sys_glob_match.glob_is_match("{" + "b}", "b") to be yes
    expect sys_glob_match.glob_is_match("{a,{" + "b}}" + "{c,d}", "bd") to be yes
    expect sys_glob_match.glob_is_match("{a,{" + "b}}" + "{c,d}", "ad") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{}c{d,e}", "bce") to be yes
    expect sys_glob_match.glob_is_match("{a,b}{}c{d,e}", "ace") to be yes
    expect sys_glob_match.glob_is_pattern(single) to be yes
    expect sys_glob_match.glob_is_pattern("{" + "b}") to be no
    expect sys_glob_match.glob_is_pattern("{a,b}{}c{d,e}") to be yes
end
test "glob_compile and glob_is_pattern reject malformed compiled records"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: 123})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: nothing})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: "x" + nul})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern({regex: 123})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern({regex: "x" + nul})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern({foo: "bar"})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_to_regex({regex: 123})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_match({regex: 123}, "x")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    expect sys_glob_match.glob_is_pattern({regex: "^x$"}) to be yes
    expect sys_glob_match.glob_compile({regex: "^x$"}).regex to be "^x$"
end
test "glob helpers reject NUL in patterns, list candidates and records"
    import sys_glob_match
    set nul to bytes.text([0])
    set rejected to no
    try
        sys_glob_match.glob_to_regex("a" + nul)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_is_pattern("a" + nul)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list(["*.rb", "a" + nul], ["a.rb"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list(["a" + nul], [])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list({regex: "a" + nul}, [])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile({regex: "a" + nul})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "generated regular expressions are valid for tricky classes and syntax"
    import sys_glob_match
    import regex
    expect regex.is_match("]", sys_glob_match.glob_to_regex("[]a]")) to be yes
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[]a]")) to be yes
    expect regex.is_match("b", sys_glob_match.glob_to_regex("[]a]")) to be no
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[!]]")) to be yes
    expect regex.is_match("]", sys_glob_match.glob_to_regex("[!]]")) to be no
    expect regex.is_match("]", sys_glob_match.glob_to_regex("[\\]-a]")) to be yes
    expect regex.is_match("_", sys_glob_match.glob_to_regex("[\\]-a]")) to be yes
    expect regex.is_match("m", sys_glob_match.glob_to_regex("[\\]-a]")) to be no
    expect regex.is_match("\\", sys_glob_match.glob_to_regex("[\\\\]")) to be yes
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[\\\\]")) to be no
    expect regex.is_match("-", sys_glob_match.glob_to_regex("[a\\-z]")) to be yes
    expect regex.is_match("b", sys_glob_match.glob_to_regex("[a\\-z]")) to be no
    expect regex.is_match("&", sys_glob_match.glob_to_regex("[&~]")) to be yes
    expect regex.is_match("~", sys_glob_match.glob_to_regex("[&~]")) to be yes
    expect regex.is_match("a", sys_glob_match.glob_to_regex("[&~]")) to be no
    expect regex.is_match("z", sys_glob_match.glob_to_regex("[z-a]")) to be yes
    expect regex.is_match("-", sys_glob_match.glob_to_regex("[z-a]")) to be yes
    expect regex.is_match("m", sys_glob_match.glob_to_regex("[z-a]")) to be no
    set newline to bytes.text([10])
    expect regex.is_match("a" + newline + "b", sys_glob_match.glob_to_regex("**")) to be yes
    expect regex.is_match("src/a" + newline + "b", sys_glob_match.glob_to_regex("src/**")) to be yes
    expect regex.is_match("a" + newline + "b/x", sys_glob_match.glob_to_regex("**/x")) to be yes
    expect regex.is_match("ace", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be yes
    expect regex.is_match("ade", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be yes
    expect regex.is_match("abe", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be yes
    expect regex.is_match("afe", sys_glob_match.glob_to_regex("a{b,{c,d}}e")) to be no
    expect regex.is_match("{a,{b,c}", sys_glob_match.glob_to_regex("{a,{b,c}")) to be yes
    expect regex.is_match("x{a{b,c}d", sys_glob_match.glob_to_regex("x{a{b,c}d")) to be yes
    expect regex.is_match("abc\\", sys_glob_match.glob_to_regex("abc\\")) to be yes
    expect regex.is_match("café", sys_glob_match.glob_to_regex("caf?")) to be yes
    expect regex.is_match("café/über.txt", sys_glob_match.glob_to_regex("caf?/über.txt")) to be yes
    expect regex.is_match("café", sys_glob_match.glob_to_regex("caf*")) to be yes
    expect regex.is_match("src/b", sys_glob_match.glob_to_regex("src/[!a]*")) to be yes
    expect regex.is_match("src/a", sys_glob_match.glob_to_regex("src/[!a]*")) to be no
    expect regex.is_match("src//b", sys_glob_match.glob_to_regex("src/[!a]*")) to be no
end
test "brace expansion accepts bounded patterns and rejects over-limit patterns"
    import sys_glob_match
    set bounded to ""
    for each i from 0 to 9
        set bounded to bounded + "{a,b}"
    end
    expect sys_glob_match.glob_is_match(bounded, "aaaaaaaaaa") to be yes
    expect sys_glob_match.glob_is_match(bounded, "bbbbbbbbbb") to be yes
    expect sys_glob_match.glob_is_match(bounded, "aaaaaaaaac") to be no
    set within to ""
    for each i from 0 to 12
        set within to within + "{a,b}"
    end
    set compiled_within to sys_glob_match.glob_compile(within)
    expect length(compiled_within.alternatives) to be 8192
    expect sys_glob_match.glob_is_match(compiled_within, "aaaaaaaaaaaaa") to be yes
    expect sys_glob_match.glob_is_match(compiled_within, "bbbbbbbbbbbbb") to be yes
    expect sys_glob_match.glob_is_match(compiled_within, "aaaaaaaaaaaac") to be no
    set over to ""
    for each i from 0 to 13
        set over to over + "{a,b}"
    end
    set rejected to no
    try
        sys_glob_match.glob_is_match(over, "aaaaaaaaaaaaaa")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_compile(over)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "glob_match_list keeps pattern-first semantics for literal and glob-looking values"
    import sys_glob_match
    expect sys_glob_match.glob_match_list("", ["*", ""]) to be [""]
    expect sys_glob_match.glob_match_list("README.md", ["*.md"]) to be []
    expect sys_glob_match.glob_match_list("abc", ["*", "a?c", "abc", "[abc]"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(["abc"], ["a?c", "abc"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(["abc", "README.md"], ["*", "abc", "a?c", "*.md"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(sys_glob_match.glob_compile("abc"), ["a?c", "abc"]) to be ["abc"]
    expect sys_glob_match.glob_match_list(sys_glob_match.glob_compile("abc"), ["a?c"]) to be []
end
test "glob_match_list rejects over-limit brace patterns even with no items"
    import sys_glob_match
    set within to ""
    for each i from 0 to 12
        set within to within + "{a,b}"
    end
    expect sys_glob_match.glob_match_list(within, []) to be []
    expect length(sys_glob_match.glob_match_list(within, ["aaaaaaaaaaaaa"])) to be 1
    set over to ""
    for each i from 0 to 13
        set over to over + "{a,b}"
    end
    set rejected to no
    try
        sys_glob_match.glob_match_list(over, [])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob_match.glob_match_list([within, over], [])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "edge cases: empty patterns, invalid record regexes and escaped class brackets"
    import sys_glob_match
    expect sys_glob_match.glob_to_regex("") to be "^$"
    expect sys_glob_match.glob_compile("").regex to be "^$"
    expect sys_glob_match.glob_is_match("", "") to be yes
    expect sys_glob_match.glob_match_list("", []) to be []
    expect sys_glob_match.glob_is_match({regex: "["}, "x") to be no
    expect sys_glob_match.glob_is_match("[a\\]b]", "]") to be yes
    expect sys_glob_match.glob_is_match("[a\\]b]", "a") to be yes
    expect sys_glob_match.glob_is_match("[a\\]b]", "b") to be yes
    expect sys_glob_match.glob_is_match("[a\\]b]", "c") to be no
    expect sys_glob_match.glob_to_regex("[a\\]b]") to be "^[a\\]b]$"
end
