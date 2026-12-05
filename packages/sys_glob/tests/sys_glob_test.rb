test "glob_match handles stars and question marks"
    import sys_glob
    expect sys_glob.glob_match("*.rb", "main.rb") to be yes
    expect sys_glob.glob_match("*.rb", "main.txt") to be no
    expect sys_glob.glob_match("file?.txt", "file1.txt") to be yes
    expect sys_glob.glob_match("file?.txt", "file10.txt") to be no
    expect sys_glob.glob_match("*", "") to be yes
    expect sys_glob.glob_match("?", "") to be no
end
test "glob_match accepts the text first when the pattern is unambiguous"
    import sys_glob
    expect sys_glob.glob_match("main.rb", "*.rb") to be yes
    expect sys_glob.glob_match("main.txt", "*.rb") to be no
    expect sys_glob.glob_match("file7.txt", "file?.txt") to be yes
end
test "glob_match supports character classes and ranges"
    import sys_glob
    expect sys_glob.glob_match("[abc]*", "apple") to be yes
    expect sys_glob.glob_match("[abc]*", "dog") to be no
    expect sys_glob.glob_match("[!abc]*", "dog") to be yes
    expect sys_glob.glob_match("[!abc]*", "apple") to be no
    expect sys_glob.glob_match("[a-z][0-9]", "b7") to be yes
    expect sys_glob.glob_match("[a-z][0-9]", "B7") to be no
    expect sys_glob.glob_match("data_[0-9].csv", "data_3.csv") to be yes
    expect sys_glob.glob_match("data_[0-9].csv", "data_x.csv") to be no
end
test "glob_match supports bracket literals and escaped class members"
    import sys_glob
    expect sys_glob.glob_match("[]a]", "]") to be yes
    expect sys_glob.glob_match("[]a]", "a") to be yes
    expect sys_glob.glob_match("[]a]", "b") to be no
    expect sys_glob.glob_match("[a\\-z]", "-") to be yes
    expect sys_glob.glob_match("[a\\-z]", "b") to be no
    expect sys_glob.glob_match("[^a-z]", "5") to be yes
    expect sys_glob.glob_match("[^a-z]", "a") to be no
end
test "glob_match separates path segments for patterns containing a slash"
    import sys_glob
    expect sys_glob.glob_match("*.rb", "src/main.rb") to be yes
    expect sys_glob.glob_match("src/*.rb", "src/main.rb") to be yes
    expect sys_glob.glob_match("src/*.rb", "src/lib/main.rb") to be no
    expect sys_glob.glob_match("src/?ain.rb", "src/main.rb") to be yes
    expect sys_glob.glob_match("src/?ain.rb", "src/plain.rb") to be no
end
test "glob_match supports globstars across directories"
    import sys_glob
    expect sys_glob.glob_match("src/**/*.rb", "src/main.rb") to be yes
    expect sys_glob.glob_match("src/**/*.rb", "src/lib/main.rb") to be yes
    expect sys_glob.glob_match("src/**/*.rb", "lib/main.rb") to be no
    expect sys_glob.glob_match("**/*.rb", "main.rb") to be yes
    expect sys_glob.glob_match("**/*.rb", "a/b/main.rb") to be yes
    expect sys_glob.glob_match("src/**", "src/a/b.txt") to be yes
end
test "glob_match supports brace alternatives"
    import sys_glob
    expect sys_glob.glob_match("*.{rb,txt}", "main.rb") to be yes
    expect sys_glob.glob_match("*.{rb,txt}", "main.txt") to be yes
    expect sys_glob.glob_match("*.{rb,txt}", "main.md") to be no
    expect sys_glob.glob_match("a{b,c}d", "abd") to be yes
    expect sys_glob.glob_match("a{b,c}d", "acd") to be yes
    expect sys_glob.glob_match("a{b,c}d", "ad") to be no
    expect sys_glob.glob_match("a{b,{c,d}}e", "ace") to be yes
    expect sys_glob.glob_match("a{b,{c,d}}e", "ade") to be yes
    expect sys_glob.glob_match("a{b,{c,d}}e", "abe") to be yes
end
test "glob_match treats escaped metacharacters literally"
    import sys_glob
    expect sys_glob.glob_match("\\*.rb", "*.rb") to be yes
    expect sys_glob.glob_match("\\*.rb", "x.rb") to be no
    expect sys_glob.glob_match("\\?.txt", "?.txt") to be yes
    expect sys_glob.glob_match("\\?.txt", "a.txt") to be no
    expect sys_glob.glob_match("\\[abc\\]", "[abc]") to be yes
end
test "glob_match handles literals and empty patterns"
    import sys_glob
    expect sys_glob.glob_match("literal", "literal") to be yes
    expect sys_glob.glob_match("literal", "other") to be no
    expect sys_glob.glob_match("", "") to be yes
    expect sys_glob.glob_match("", "a") to be no
end
test "glob_to_regex escapes regular expression metacharacters"
    import sys_glob
    expect sys_glob.glob_to_regex("*.txt") to be "^.*\\.txt$"
    expect sys_glob.glob_to_regex("a.b+c") to be "^a\\.b\\+c$"
    expect sys_glob.glob_to_regex("file?.txt") to be "^file.\\.txt$"
    expect sys_glob.glob_to_regex("[!a-z]*.txt") to be "^[^a-z].*\\.txt$"
    expect sys_glob.glob_to_regex("\\*.txt") to be "^\\*\\.txt$"
end
test "glob_to_regex uses path aware wildcards when a slash is present"
    import sys_glob
    expect sys_glob.glob_to_regex("src/*.rb") to be "^src/[^/]*\\.rb$"
    expect sys_glob.glob_to_regex("src/?ain.rb") to be "^src/[^/]ain\\.rb$"
    expect sys_glob.glob_to_regex("src/**/*.rb") to be "^src/(?:.*/)?[^/]*\\.rb$"
    expect sys_glob.glob_to_regex("src/[!a]*.rb") to be "^src/[^/a][^/]*\\.rb$"
end
test "glob_to_regex supports brace alternatives"
    import sys_glob
    expect sys_glob.glob_to_regex("*.{rb,txt}") to be "^(?:.*\\.rb|.*\\.txt)$"
    expect sys_glob.glob_to_regex("a{b,{c,d}}e") to be "^(?:abe|ace|ade)$"
end
test "glob_to_regex output is accepted by the regex module"
    import sys_glob
    expect regex.is_match("main.rb", sys_glob.glob_to_regex("*.rb")) to be yes
    expect regex.is_match("main.rb.bak", sys_glob.glob_to_regex("*.rb")) to be no
    expect regex.is_match("src/lib/main.rb", sys_glob.glob_to_regex("src/**/*.rb")) to be yes
end
test "is_glob_pattern identifies unescaped glob syntax"
    import sys_glob
    expect sys_glob.is_glob_pattern("*.rb") to be yes
    expect sys_glob.is_glob_pattern("file?.txt") to be yes
    expect sys_glob.is_glob_pattern("[abc]") to be yes
    expect sys_glob.is_glob_pattern("{a,b}") to be yes
    expect sys_glob.is_glob_pattern("plain.txt") to be no
    expect sys_glob.is_glob_pattern("") to be no
    expect sys_glob.is_glob_pattern("\\*") to be no
    expect sys_glob.is_glob_pattern("\\?") to be no
    expect sys_glob.is_glob_pattern("\\[abc\\]") to be no
    expect sys_glob.is_glob_pattern("a[b") to be yes
end
test "public functions reject non-text arguments"
    import sys_glob
    set rejected to no
    try
        sys_glob.glob_match(1, "*")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob.glob_match("*", nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob.glob_to_regex(42)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_glob.is_glob_pattern(yes)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
