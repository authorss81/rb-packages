test "split_path splits POSIX PATH lists and preserves empty entries"
    import sys_env_path
    expect sys_env_path.split_path("/usr/bin:/bin:/usr/local/bin") to be ["/usr/bin", "/bin", "/usr/local/bin"]
    expect sys_env_path.split_path("/usr/bin") to be ["/usr/bin"]
    expect sys_env_path.split_path("") to be [""]
    expect sys_env_path.split_path(":") to be ["", ""]
    expect sys_env_path.split_path("a::b:") to be ["a", "", "b", ""]
    expect sys_env_path.split_path("::") to be ["", "", ""]
end
test "split_path supports a custom separator"
    import sys_env_path
    expect sys_env_path.split_path_with("a|b||c", "|") to be ["a", "b", "", "c"]
    expect sys_env_path.split_path_with("", "|") to be [""]
    expect sys_env_path.split_path_with("a::b", "::") to be ["a", "b"]
    expect sys_env_path.split_path_with("a|b|c", "|") to be ["a", "b", "c"]
end
test "split_path rejects malformed input"
    import sys_env_path
    set rejected to no
    try
        sys_env_path.split_path(123)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.split_path(nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.split_path("a\u0000b")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.split_path_with("a:b", 1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.split_path_with("a:b", "")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.split_path_with("a:b", "\u0000")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "join_path joins PATH lists and preserves empty entries"
    import sys_env_path
    expect sys_env_path.join_path(["/usr/bin", "/bin"]) to be "/usr/bin:/bin"
    expect sys_env_path.join_path([]) to be ""
    expect sys_env_path.join_path([""]) to be ""
    expect sys_env_path.join_path(["", ""]) to be ":"
    expect sys_env_path.join_path(["a", "", "b", ""]) to be "a::b:"
    expect sys_env_path.join_path_with(["a", "b"], "|") to be "a|b"
    expect sys_env_path.join_path_with([], "|") to be ""
    expect sys_env_path.join_path_with(["a", "", "b"], "::") to be "a::::b"
end
test "join_path rejects malformed input"
    import sys_env_path
    set rejected to no
    try
        sys_env_path.join_path("a:b")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.join_path([1])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.join_path(["a", nothing])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.join_path(["a\u0000b"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.join_path_with(["a"], "")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "split_path and join_path round trip"
    import sys_env_path
    set samples to ["", ":", "::", "/a::/b:", "a:b:c", "a::b::", "::a::b::"]
    for each sample in samples
        expect sys_env_path.join_path(sys_env_path.split_path(sample)) to be sample
    end
end
test "normalize handles relative paths"
    import sys_env_path
    expect sys_env_path.normalize("") to be "."
    expect sys_env_path.normalize(".") to be "."
    expect sys_env_path.normalize("./") to be "."
    expect sys_env_path.normalize("a") to be "a"
    expect sys_env_path.normalize("a/") to be "a"
    expect sys_env_path.normalize("a/b") to be "a/b"
    expect sys_env_path.normalize("a//b///c") to be "a/b/c"
    expect sys_env_path.normalize("./a/./b/.") to be "a/b"
    expect sys_env_path.normalize("a/./b") to be "a/b"
    expect sys_env_path.normalize("a/b/..") to be "a"
    expect sys_env_path.normalize("a/b/../..") to be "."
    expect sys_env_path.normalize("a/../../b") to be "../b"
    expect sys_env_path.normalize("../a") to be "../a"
    expect sys_env_path.normalize("../../a") to be "../../a"
    expect sys_env_path.normalize("a/../..") to be ".."
    expect sys_env_path.normalize("a/b/../../c") to be "c"
end
test "normalize handles absolute paths and repeated slashes"
    import sys_env_path
    expect sys_env_path.normalize("/") to be "/"
    expect sys_env_path.normalize("//") to be "/"
    expect sys_env_path.normalize("///a//b//") to be "/a/b"
    expect sys_env_path.normalize("/.") to be "/"
    expect sys_env_path.normalize("/..") to be "/"
    expect sys_env_path.normalize("/../../a") to be "/a"
    expect sys_env_path.normalize("/a/b/../c") to be "/a/c"
    expect sys_env_path.normalize("/a/..") to be "/"
    expect sys_env_path.normalize("//server/share") to be "/server/share"
    expect sys_env_path.normalize("/a/./b/../c/") to be "/a/c"
end
test "normalize is idempotent"
    import sys_env_path
    set samples to ["", ".", "/", "a/b", "a//b/../c", "/../a/./b/", "../../x", "a/../../b"]
    for each sample in samples
        set once to sys_env_path.normalize(sample)
        expect sys_env_path.normalize(once) to be once
    end
end
test "normalize rejects malformed input"
    import sys_env_path
    set rejected to no
    try
        sys_env_path.normalize(1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.normalize(nothing)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.normalize("/a\u0000b")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "is_absolute identifies POSIX absolute paths"
    import sys_env_path
    expect sys_env_path.is_absolute("/") to be yes
    expect sys_env_path.is_absolute("/usr/bin") to be yes
    expect sys_env_path.is_absolute("//server") to be yes
    expect sys_env_path.is_absolute("") to be no
    expect sys_env_path.is_absolute(".") to be no
    expect sys_env_path.is_absolute("usr/bin") to be no
    expect sys_env_path.is_absolute(" /usr") to be no
    expect sys_env_path.is_absolute("./a") to be no
    expect sys_env_path.is_absolute("..") to be no
    expect sys_env_path.is_absolute("~") to be no
end
test "is_absolute rejects malformed input"
    import sys_env_path
    set rejected to no
    try
        sys_env_path.is_absolute(1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.is_absolute(yes)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.is_absolute("/a\u0000b")
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "expand_vars expands plain and braced variables"
    import sys_env_path
    set environment to {HOME: "/home/u", PATH: "/usr/bin:/bin", EMPTY: "", USER: "u"}
    set d to "$"
    set o to "{"
    set c to "}"
    expect sys_env_path.expand_vars("$HOME/bin", environment) to be "/home/u/bin"
    expect sys_env_path.expand_vars(d + o + "HOME" + c + "/bin", environment) to be "/home/u/bin"
    expect sys_env_path.expand_vars("$PATH:$HOME/bin", environment) to be "/usr/bin:/bin:/home/u/bin"
    expect sys_env_path.expand_vars("$USER", environment) to be "u"
    expect sys_env_path.expand_vars(d + o + "USER" + c, environment) to be "u"
    expect sys_env_path.expand_vars("no variables here", environment) to be "no variables here"
    expect sys_env_path.expand_vars("$MISSING", environment) to be ""
    expect sys_env_path.expand_vars(d + o + "MISSING" + c, environment) to be ""
    expect sys_env_path.expand_vars("$MISSING/bin", environment) to be "/bin"
    expect sys_env_path.expand_vars("$EMPTY/x", environment) to be "/x"
end
test "expand_vars honors POSIX default and alternate operators"
    import sys_env_path
    set environment to {SET: "value", EMPTY: "", NUM: 42}
    set d to "$"
    set o to "{"
    set c to "}"
    expect sys_env_path.expand_vars(d + o + "SET:-fallback" + c, environment) to be "value"
    expect sys_env_path.expand_vars(d + o + "MISSING:-fallback" + c, environment) to be "fallback"
    expect sys_env_path.expand_vars(d + o + "EMPTY:-fallback" + c, environment) to be "fallback"
    expect sys_env_path.expand_vars(d + o + "SET-fallback" + c, environment) to be "value"
    expect sys_env_path.expand_vars(d + o + "MISSING-fallback" + c, environment) to be "fallback"
    expect sys_env_path.expand_vars(d + o + "EMPTY-fallback" + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "SET:+alt" + c, environment) to be "alt"
    expect sys_env_path.expand_vars(d + o + "EMPTY:+alt" + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "MISSING:+alt" + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "SET+alt" + c, environment) to be "alt"
    expect sys_env_path.expand_vars(d + o + "EMPTY+alt" + c, environment) to be "alt"
    expect sys_env_path.expand_vars(d + o + "MISSING+alt" + c, environment) to be ""
    expect sys_env_path.expand_vars("$NUM", environment) to be "42"
end
test "expand_vars supports assignment operators and length expansion"
    import sys_env_path
    set environment to {HOME: "/home/u", EMPTY: "", COUNT: 12345}
    set d to "$"
    set o to "{"
    set c to "}"
    expect sys_env_path.expand_vars(d + o + "NEW:=assigned" + c + "-$NEW", environment) to be "assigned-assigned"
    expect sys_env_path.expand_vars(d + o + "NEW=assigned" + c + "-$NEW", environment) to be "assigned-assigned"
    expect sys_env_path.expand_vars(d + o + "EMPTY:=assigned" + c + "-$EMPTY", environment) to be "assigned-assigned"
    expect sys_env_path.expand_vars(d + o + "EMPTY=assigned" + c + "-$EMPTY", environment) to be "-"
    expect sys_env_path.expand_vars(d + o + "#HOME" + c, environment) to be "7"
    expect sys_env_path.expand_vars(d + o + "#MISSING" + c, environment) to be "0"
    expect sys_env_path.expand_vars(d + o + "#COUNT" + c, environment) to be "5"
end
test "expand_vars handles literals escapes and nested defaults"
    import sys_env_path
    set environment to {HOME: "/home/u"}
    set d to "$"
    set o to "{"
    set c to "}"
    expect sys_env_path.expand_vars("$$", environment) to be "$"
    expect sys_env_path.expand_vars("cost $5", environment) to be "cost $5"
    expect sys_env_path.expand_vars("$", environment) to be "$"
    expect sys_env_path.expand_vars("\\$HOME", environment) to be "$HOME"
    expect sys_env_path.expand_vars("\\\\server", environment) to be "\\server"
    expect sys_env_path.expand_vars(d + o + "MISSING:-" + d + o + "HOME" + c + "/x" + c, environment) to be "/home/u/x"
    expect sys_env_path.expand_vars(d + o + "MISSING:-a" + d + o + "MISSING2:-b" + c + "c" + c, environment) to be "abc"
    expect sys_env_path.expand_vars(d + o + "MISSING:-" + d + o + "MISSING2:-" + d + o + "HOME" + c + c + c, environment) to be "/home/u"
end
test "expand_vars accepts list environments"
    import sys_env_path
    set environment to ["HOME=/home/u", "EMPTY=", "NUM=42", "DUP=one", "DUP=two"]
    set d to "$"
    set o to "{"
    set c to "}"
    expect sys_env_path.expand_vars("$HOME/$DUP", environment) to be "/home/u/two"
    expect sys_env_path.expand_vars(d + o + "EMPTY:-fallback" + c, environment) to be "fallback"
    expect sys_env_path.expand_vars("$NUM", environment) to be "42"
    expect sys_env_path.expand_vars("$MISSING", environment) to be ""
    expect sys_env_path.expand_vars("$HOME", nothing) to be ""
end
test "expand_vars rejects malformed expansions and environments"
    import sys_env_path
    set d to "$"
    set o to "{"
    set c to "}"
    set rejected to no
    try
        sys_env_path.expand_vars(1, {})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$HOME", 1)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$HOME", {HOME: ["bad"]})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$HOME", [1])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$HOME", ["BAD"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$HOME", ["=bad"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$HOME", ["1BAD=bad"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars(d + o + "HOME", {HOME: "/home/u"})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars(d + o + c, {})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars(d + o + "1BAD" + c, {})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars(d + o + "HOME:" + c, {HOME: "/home/u"})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars(d + o + "HOME:?boom" + c, {HOME: ""})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars(d + o + "MISSING?boom" + c, {})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "expand_vars rejects NUL characters"
    import sys_env_path
    set rejected to no
    try
        sys_env_path.expand_vars("/a\u0000b", {})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "expand_vars rejects NUL characters in environments"
    import sys_env_path
    set rejected to no
    try
        sys_env_path.expand_vars("$X", {X: "a\u0000b"})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_env_path.expand_vars("$X", ["X=a\u0000b"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set nul_key to "A\u0000B"
    set nul_key_environment to collections.namedtuple([nul_key], ["value"])
    set rejected to no
    try
        sys_env_path.expand_vars("$X", nul_key_environment)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set invalid_key_environment to collections.namedtuple(["BAD KEY"], ["value"])
    set rejected to no
    try
        sys_env_path.expand_vars("$X", invalid_key_environment)
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "expand_vars treats literal braces inside expansion words"
    import sys_env_path
    set environment to {SET: "value", EMPTY: "", HOME: "/home/u"}
    set d to "$"
    set o to "{"
    set c to "}"
    set open_word to "a" + o + "b"
    expect sys_env_path.expand_vars(d + o + "SET:-" + open_word + c, environment) to be "value"
    expect sys_env_path.expand_vars(d + o + "EMPTY:-" + open_word + c, environment) to be open_word
    expect sys_env_path.expand_vars(d + o + "MISSING:-" + open_word + c, environment) to be open_word
    expect sys_env_path.expand_vars(d + o + "SET:+" + open_word + c, environment) to be open_word
    expect sys_env_path.expand_vars(d + o + "EMPTY:+" + open_word + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "MISSING:=" + open_word + c, environment) to be open_word
    expect sys_env_path.expand_vars(d + o + "SET:?" + open_word + c, environment) to be "value"
    expect sys_env_path.expand_vars(d + o + "X:-\\" + d + o + "Y" + c, environment) to be d + o + "Y"
    expect sys_env_path.expand_vars(d + o + "MISSING:-" + d + o + "HOME" + c + open_word + c, environment) to be "/home/u" + open_word
end
test "expand_vars assignment operators do not mutate environments"
    import sys_env_path
    set environment to {SET: "value"}
    set d to "$"
    set o to "{"
    set c to "}"
    expect sys_env_path.expand_vars(d + o + "NEW:=x" + c + "-$NEW", environment) to be "x-x"
    expect contains(keys(environment), "NEW") to be no
    set list_environment to ["SET=value"]
    expect sys_env_path.expand_vars(d + o + "NEW:=x" + c + "-$NEW", list_environment) to be "x-x"
    expect contains(list_environment, "NEW=x") to be no
    expect length(list_environment) to be 1
    expect sys_env_path.expand_vars(d + o + "NEW:=" + c + "-$NEW", environment) to be "-"
    expect contains(keys(environment), "NEW") to be no
    expect sys_env_path.expand_vars(d + o + "NEW=" + c + "-$NEW", environment) to be "-"
    expect contains(keys(environment), "NEW") to be no
    expect sys_env_path.expand_vars(d + o + "NEW:=" + c + "-$NEW", list_environment) to be "-"
    expect contains(list_environment, "NEW=") to be no
    expect sys_env_path.expand_vars(d + o + "SET:+" + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "SET+" + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "MISSING:+" + c, environment) to be ""
    expect sys_env_path.expand_vars(d + o + "MISSING+" + c, environment) to be ""
    expect contains(keys(environment), "MISSING") to be no
end
test "PATH workflow combines split normalize and join"
    import sys_env_path
    set path_text to "/usr/local/bin:/usr/bin:/bin:"
    set entries to sys_env_path.split_path(path_text)
    expect entries to be ["/usr/local/bin", "/usr/bin", "/bin", ""]
    expect sys_env_path.join_path(entries) to be path_text
    set normalized to []
    for each entry in entries
        if entry is "" then
            set normalized to push(normalized, ".")
        else
            set normalized to push(normalized, sys_env_path.normalize(entry))
        end
    end
    expect sys_env_path.join_path(normalized) to be "/usr/local/bin:/usr/bin:/bin:."
end
test "stress split and join handle large PATH lists"
    import sys_env_path
    set entries to []
    for each index from 0 to 999
        set entries to push(entries, "/dir/" + to_text(index))
    end
    set joined to sys_env_path.join_path(entries)
    expect sys_env_path.split_path(joined) to be entries
    expect length(sys_env_path.split_path(joined)) to be 1000
end
test "stress normalize collapses deep dot and dot-dot chains"
    import sys_env_path
    set parts to []
    for each index from 0 to 199
        set parts to push(parts, "d" + to_text(index))
        set parts to push(parts, ".")
        set parts to push(parts, "..")
    end
    set path_text to "/" + text.join(parts, "/") + "/tail"
    expect sys_env_path.normalize(path_text) to be "/tail"
    set relative_text to text.join(parts, "/") + "/tail"
    expect sys_env_path.normalize(relative_text) to be "tail"
end
test "stress expand_vars handles many substitutions"
    import sys_env_path
    set environment to {BASE: "/opt/app", EMPTY: ""}
    set d to "$"
    set o to "{"
    set c to "}"
    set template to ""
    for each index from 0 to 199
        set template to template + d + o + "BASE" + c + "/v" + to_text(index) + ":"
    end
    set expanded to sys_env_path.expand_vars(template, environment)
    expect text.starts_with(expanded, "/opt/app/v0:/opt/app/v1:") to be yes
    expect length(text.split(expanded, ":")) to be 201
    expect sys_env_path.expand_vars(d + o + "EMPTY:-" + d + o + "BASE" + c + c, environment) to be "/opt/app"
end
