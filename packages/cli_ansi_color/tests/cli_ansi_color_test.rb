// Tests for the cli_ansi_color package.

test "colorize applies basic named foreground colours"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "black") to be esc + "[30mx" + reset
    expect A.colorize("x", "red") to be esc + "[31mx" + reset
    expect A.colorize("x", "green") to be esc + "[32mx" + reset
    expect A.colorize("x", "yellow") to be esc + "[33mx" + reset
    expect A.colorize("x", "blue") to be esc + "[34mx" + reset
    expect A.colorize("x", "magenta") to be esc + "[35mx" + reset
    expect A.colorize("x", "cyan") to be esc + "[36mx" + reset
    expect A.colorize("x", "white") to be esc + "[37mx" + reset
    expect A.colorize("x", "default") to be esc + "[39mx" + reset
end

test "colorize normalises case, spaces, hyphens and aliases"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", " BRIGHT-RED ") to be esc + "[91mx" + reset
    expect A.colorize("x", "bright_red") to be esc + "[91mx" + reset
    expect A.colorize("x", "Bright Green") to be esc + "[92mx" + reset
    expect A.colorize("x", "grey") to be esc + "[90mx" + reset
    expect A.colorize("x", "gray") to be esc + "[90mx" + reset
    expect A.colorize("x", "purple") to be esc + "[35mx" + reset
    expect A.colorize("x", "aqua") to be esc + "[36mx" + reset
    expect A.colorize("x", "bright-white") to be esc + "[97mx" + reset
end

test "colorize accepts 256-colour indexes and truecolor values"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", 0) to be esc + "[38;5;0mx" + reset
    expect A.colorize("x", 196) to be esc + "[38;5;196mx" + reset
    expect A.colorize("x", 255) to be esc + "[38;5;255mx" + reset
    expect A.colorize("x", "#f00") to be esc + "[38;2;255;0;0mx" + reset
    expect A.colorize("x", "#00ff80") to be esc + "[38;2;0;255;128mx" + reset
    expect A.colorize("x", [1, 2, 3]) to be esc + "[38;2;1;2;3mx" + reset
    expect A.colorize("x", {r: 4, g: 5, b: 6}) to be esc + "[38;2;4;5;6mx" + reset
    expect A.colorize("x", {red: 7, green: 8, blue: 9}) to be esc + "[38;2;7;8;9mx" + reset
    expect A.colorize("x", {hex: "#0a0b0c"}) to be esc + "[38;2;10;11;12mx" + reset
end

test "colorize preserves empty and Unicode text"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("", "red") to be esc + "[31m" + reset
    expect A.colorize("café 世界", "cyan") to be esc + "[36mcafé 世界" + reset
end

test "style_bold wraps text in SGR code 1 and resets"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.style_bold("hello") to be esc + "[1mhello" + esc + "[0m"
    expect A.style_bold("") to be esc + "[1m" + esc + "[0m"
    expect A.bold("alias") to be A.style_bold("alias")
end

test "dim, reset and fg_rgb provide the companion styling surface"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.dim("quiet") to be esc + "[2mquiet" + reset
    expect A.reset() to be reset
    expect A.fg_rgb("x", 255, 128, 0) to be esc + "[38;2;255;128;0mx" + reset
    expect A.fg_rgb("x", [1, 2, 3]) to be esc + "[38;2;1;2;3mx" + reset
    expect A.fg_rgb("x", {r: 9, g: 8, b: 7}) to be esc + "[38;2;9;8;7mx" + reset
    expect A.fg_rgb("x", {red: 6, green: 5, blue: 4}) to be esc + "[38;2;6;5;4mx" + reset
    expect A.fg_rgb("x", "#010203") to be esc + "[38;2;1;2;3mx" + reset
end

test "hex_to_ansi converts shorthand and full hexadecimal colours"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#f00") to be esc + "[38;2;255;0;0m"
    expect A.hex_to_ansi("f00") to be esc + "[38;2;255;0;0m"
    expect A.hex_to_ansi("#00FF80") to be esc + "[38;2;0;255;128m"
    expect A.hex_to_ansi("0x0a0b0c") to be esc + "[38;2;10;11;12m"
    expect A.hex_to_ansi("#ffffff") to be esc + "[38;2;255;255;255m"
end

test "hex_to_ansi can emit a background SGR prefix"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#102030", yes) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "bg") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", "background") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: yes}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: no}) to be esc + "[38;2;16;32;48m"
end

test "hex_to_ansi composes with reset and strip_ansi"
    import cli_ansi_color as A
    set reset to "\u001b[0m"
    set coloured to A.hex_to_ansi("#123456") + "body" + reset
    expect A.strip_ansi(coloured) to be "body"
end

test "strip_ansi removes SGR sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "[31mred" + esc + "[0m") to be "red"
    expect A.strip_ansi(esc + "[1;4;31mbold" + esc + "[0m") to be "bold"
    expect A.strip_ansi(A.style_bold(A.colorize("nested", "blue"))) to be "nested"
end

test "strip_ansi leaves plain text unchanged"
    import cli_ansi_color as A
    expect A.strip_ansi("") to be ""
    expect A.strip_ansi("plain text") to be "plain text"
    expect A.strip_ansi("café 世界") to be "café 世界"
    expect A.strip_ansi("tab\tnewline\n") to be "tab\tnewline\n"
end

test "strip_ansi removes CSI cursor and erase sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    set text to esc + "[2J" + esc + "[H" + "screen" + esc + "[10;20H" + esc + "[K"
    expect A.strip_ansi(text) to be "screen"
end

test "strip_ansi removes OSC hyperlinks terminated by ST or BEL"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set st_link to esc + "]8;;https://example.com" + esc + "\\" + "link" + esc + "]8;;" + esc + "\\"
    set bel_link to esc + "]0;window title" + bel + "body"
    expect A.strip_ansi(st_link) to be "link"
    expect A.strip_ansi(bel_link) to be "body"
    expect A.strip_ansi("\u009dtitle" + bel + "body") to be "body"
end

test "strip_ansi removes SS3 escape sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "OPtext") to be "text"
    expect A.strip_ansi(esc + "OAtext") to be "text"
    expect A.strip_ansi("before" + esc + "O") to be "before"
    expect A.strip_ansi("\u008fPtext") to be "text"
    expect A.visible_len(esc + "OPtext") to be 4
end

test "strip_ansi ends non-OSC string controls only on ST"
    import cli_ansi_color as A
    set esc to "\u001b"
    set bel to "\u0007"
    set st to esc + "\\"
    expect A.strip_ansi(esc + "Ppayload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi(esc + "Xpayload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi(esc + "^payload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi(esc + "_payload" + bel + "leak" + st + "visible") to be "visible"
    expect A.strip_ansi("\u0090payload" + bel + "leak\u009cvisible") to be "visible"
    expect A.strip_ansi("\u0098payload" + bel + "leak\u009cvisible") to be "visible"
    expect A.strip_ansi("\u009epayload" + bel + "leak\u009cvisible") to be "visible"
    expect A.strip_ansi("\u009fpayload" + bel + "leak\u009cvisible") to be "visible"
end

test "strip_ansi removes character-set and C1 escape sequences"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "(Btext") to be "text"
    expect A.strip_ansi("\u009b31mred\u009b0m") to be "red"
    expect A.strip_ansi("\u009dtitle\u009cbottom") to be "bottom"
end

test "strip_ansi tolerates malformed and trailing escapes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi("before" + esc) to be "before"
    expect A.strip_ansi("before" + esc + "[") to be "before"
    expect A.strip_ansi("before" + esc + "[31") to be "before"
    expect A.strip_ansi(esc + "]unterminated") to be ""
end

test "visible_len counts characters rather than escape bytes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.visible_len("hello") to be 5
    expect A.visible_len(esc + "[31mhello" + esc + "[0m") to be 5
    expect A.visible_len("café") to be 4
    expect A.visible_len(A.style_bold("世界")) to be 2
    expect A.visible_len(A.colorize("", "red")) to be 0
end

test "supports_color honours FORCE_COLOR and NO_COLOR precedence"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: "1"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: ""}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: "0"}}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "false"}}) to be no
    expect A.supports_color({env: {NO_COLOR: "1"}}) to be no
    expect A.supports_color({env: {NO_COLOR: "anything"}}) to be no
    expect A.supports_color({env: {NO_COLOR: ""}}) to be no
    expect A.supports_color({env: {NO_COLOR: ""}, is_tty: yes}) to be yes
    expect A.supports_color({env: {NO_COLOR: "", TERM: "xterm-256color"}}) to be yes
    expect A.supports_color({env: {NO_COLOR: "0"}, is_tty: yes}) to be no
    expect A.supports_color({env: {FORCE_COLOR: "1", NO_COLOR: "1"}}) to be yes
end

test "supports_color honours terminal environment hints"
    import cli_ansi_color as A
    expect A.supports_color({env: {TERM: "xterm-256color"}}) to be yes
    expect A.supports_color({env: {TERM: "screen"}}) to be yes
    expect A.supports_color({env: {TERM: "dumb"}}) to be no
    expect A.supports_color({env: {COLORTERM: "truecolor"}}) to be yes
    expect A.supports_color({env: {TERM_PROGRAM: "iTerm.app"}}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: "1"}}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: "0"}}) to be no
    expect A.supports_color({env: {CLICOLOR: "0"}}) to be no
end

test "supports_color honours explicit tty state and environment lists"
    import cli_ansi_color as A
    expect A.supports_color({env: {}, is_tty: no}) to be no
    expect A.supports_color({env: {}, is_tty: yes}) to be yes
    expect A.supports_color({env: {}, is_tty: "no"}) to be no
    expect A.supports_color({env: [{name: "TERM", value: "xterm"}], is_tty: no}) to be no
    expect A.supports_color({env: ["TERM=xterm"], is_tty: no}) to be no
    expect A.supports_color({env: {NO_COLOR: "1"}, is_tty: yes}) to be no
    expect A.supports_color({env: {TERM: "xterm"}, is_tty: yes}) to be yes
end

test "styling rejects non-text input"
    import cli_ansi_color as A
    set caught to no
    try
A.style_bold(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize(["x"], "red")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.strip_ansi(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.visible_len(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize rejects unknown, empty and out-of-range colours"
    import cli_ansi_color as A
    set caught to no
    try
A.colorize("x", "chartreuse")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", "")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", 256)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", 1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {r: 1, g: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize and hex_to_ansi reject malformed hexadecimal colours"
    import cli_ansi_color as A
    set caught to no
    try
A.colorize("x", "#12")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", "#gggggg")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#12345")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(123)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "hexadecimal colours reject combined # and 0x prefixes"
    import cli_ansi_color as A
    set caught to no
    try
A.hex_to_ansi("#0x123")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#0x123456")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", "#0x123")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", "#0x123")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "fg_rgb rejects missing, fractional and out-of-range channels"
    import cli_ansi_color as A
    set caught to no
    try
A.fg_rgb("x", 1, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", -1, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0, 0, 256)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0.5, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb(12, 0, 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "supports_color rejects invalid option types"
    import cli_ansi_color as A
    set caught to no
    try
A.supports_color("yes")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.supports_color({env: 42})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize supports 0x hexadecimal text and extended aliases"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", "0xabc") to be esc + "[38;2;170;187;204mx" + reset
    expect A.colorize("x", "0XFF8000") to be esc + "[38;2;255;128;0mx" + reset
    expect A.colorize("x", " light-red ") to be esc + "[91mx" + reset
    expect A.colorize("x", "LIGHT GREEN") to be esc + "[92mx" + reset
    expect A.colorize("x", "light_black") to be esc + "[90mx" + reset
    expect A.colorize("x", "light-cyan") to be esc + "[96mx" + reset
    expect A.colorize("x", "dark-grey") to be esc + "[90mx" + reset
end

test "colorize accepts palette and truecolor boundary values"
    import cli_ansi_color as A
    set esc to "\u001b"
    set reset to esc + "[0m"
    expect A.colorize("x", 0) to be esc + "[38;5;0mx" + reset
    expect A.colorize("x", 255) to be esc + "[38;5;255mx" + reset
    expect A.colorize("x", [0, 0, 0]) to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", [255, 255, 255]) to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", {r: 0, g: 0, b: 0}) to be esc + "[38;2;0;0;0mx" + reset
    expect A.colorize("x", {red: 255, green: 255, blue: 255}) to be esc + "[38;2;255;255;255mx" + reset
    expect A.colorize("x", {hex: "#AbCdEf"}) to be esc + "[38;2;171;205;239mx" + reset
end

test "hex_to_ansi normalises prefixes whitespace and background options"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.hex_to_ansi("#AbC") to be esc + "[38;2;170;187;204m"
    expect A.hex_to_ansi("0XFF8000") to be esc + "[38;2;255;128;0m"
    expect A.hex_to_ansi(" #0a0B0c ") to be esc + "[38;2;10;11;12m"
    expect A.hex_to_ansi("#102030", " BACK ") to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "bg"}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: 1}) to be esc + "[48;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: 0}) to be esc + "[38;2;16;32;48m"
    expect A.hex_to_ansi("#102030", {background: "no"}) to be esc + "[38;2;16;32;48m"
end

test "hex_to_ansi rejects a wide range of malformed values"
    import cli_ansi_color as A
    set caught to no
    try
A.hex_to_ansi("")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("0x")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("ff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#ffff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("#ggg")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("##fff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(" 0x12345 ")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("-fff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("+fff")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("0x12.3")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi("0xABCG")
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(12.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(yes)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.hex_to_ansi(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "colorize rejects malformed composite colour values"
    import cli_ansi_color as A
    set caught to no
    try
A.colorize("x", [1, 2, 3, 4])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", [])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {r: "1", g: 2, b: 3})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {red: 1, green: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {hex: "#ggg"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", {hex: 42})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", 1.2)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.colorize("x", yes)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "fg_rgb rejects malformed channel and record forms"
    import cli_ansi_color as A
    set caught to no
    try
A.fg_rgb("x", [0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", [0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", {r: 1, g: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", {red: 1, green: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", {hex: "nope"})
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", 0, 0, 255.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
A.fg_rgb("x", nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "strip_ansi removes adjacent nested and repeated escapes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi(esc + "[1m" + esc + "[31m" + esc + "[4mx" + esc + "[0m") to be "x"
    expect A.strip_ansi(esc + "[31m" + esc + "[0m") to be ""
    expect A.strip_ansi("a" + esc + "[31m" + esc + "[0m" + "b") to be "ab"
    expect A.strip_ansi("a" + esc + esc + "[31mb") to be "ab"
    expect A.strip_ansi(esc + "[31m" + A.style_bold("x") + esc + "[0m") to be "x"
end

test "strip_ansi aborts malformed CSI at control bytes and keeps text"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.strip_ansi("a" + esc + "[\u0001b") to be "a\u0001b"
    expect A.strip_ansi("a" + esc + "[12\nb") to be "a\nb"
    expect A.strip_ansi("a" + esc + "[31;") to be "a"
    expect A.strip_ansi("a" + esc + "[!p" + "b") to be "ab"
    expect A.strip_ansi("a" + esc + "O\u0001b") to be "a\u0001b"
end

test "strip_ansi removes C1 controls and standalone terminators"
    import cli_ansi_color as A
    expect A.strip_ansi("a\u009cb") to be "ab"
    expect A.strip_ansi("a\u0085b") to be "ab"
    expect A.strip_ansi("a\u0080b") to be "ab"
    expect A.strip_ansi("a\u008eb") to be "ab"
    expect A.strip_ansi("\u008fPtext") to be "text"
    expect A.strip_ansi("a\u009b1mred\u009b0m\u009cb") to be "aredb"
    expect A.strip_ansi("\u009dtitle\u009cbody") to be "body"
    expect A.strip_ansi("\u0090payload\u009cbody") to be "body"
end

test "strip_ansi removes every residual C1 control"
    import cli_ansi_color as A
    set c1_codes to [128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 145, 146, 147, 148, 149, 150, 151, 153, 154, 156]
    for each code in c1_codes
        set control to bytes_text([194, code])
        expect A.strip_ansi("a" + control + "b") to be "ab"
        expect A.visible_len("a" + control + "b") to be 2
    end
end

test "strip_ansi removes every CSI final byte form"
    import cli_ansi_color as A
    set esc to "\u001b"
    set finals to "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    set combined to ""
    set index to 0
    while index < length(finals)
        set combined to combined + esc + "[0" + text.slice(finals, index, 1)
        set index to index + 1
    end
    expect A.strip_ansi(combined) to be ""
    expect A.visible_len(combined) to be 0
end

test "strip_ansi removes legacy Linux-console double-bracket CSI forms"
    import cli_ansi_color as A
    expect A.strip_ansi("\u001b[[A") to be ""
    expect A.strip_ansi("\u001b[[E") to be ""
    expect A.strip_ansi("\u001b[[K") to be ""
    expect A.visible_len("\u001b[[A") to be 0
    expect A.strip_ansi("before\u001b[[Abetween\u001b[[Eafter") to be "beforebetweenafter"
    expect A.strip_ansi("\u009b[A") to be ""
    expect A.visible_len("\u009b[A") to be 0
    expect A.strip_ansi("before\u009b[Kafter") to be "beforeafter"
end

test "strip_ansi preserves controls unicode and is idempotent"
    import cli_ansi_color as A
    set esc to "\u001b"
    set sample to "line\ttab\r\nnul\u0000café 世界🙂"
    expect A.strip_ansi(sample) to be sample
    set decorated to A.style_bold(A.colorize("café 世界🙂", "bright-cyan"))
    set stripped to A.strip_ansi(decorated)
    expect stripped to be "café 世界🙂"
    expect A.strip_ansi(stripped) to be stripped
    expect A.visible_len(decorated) to be A.visible_len(stripped)
    set link to esc + "]8;;https://例え.example/路径" + esc + "\\" + "链接" + esc + "]8;;" + esc + "\\"
    expect A.strip_ansi(link) to be "链接"
end

test "visible_len counts code points and ignores only escape bytes"
    import cli_ansi_color as A
    set esc to "\u001b"
    expect A.visible_len("") to be 0
    expect A.visible_len("\n\t") to be 2
    expect A.visible_len("e\u0301") to be 2
    expect A.visible_len("🙂🙂") to be 2
    expect A.visible_len(esc + "[31m🙂" + esc + "[0m") to be 1
end

test "supports_color normalises whitespace and safe force switches"
    import cli_ansi_color as A
    expect A.supports_color({env: {TERM: " DUMB "}}) to be no
    expect A.supports_color({env: {TERM: " xterm-256color "}}) to be yes
    expect A.supports_color({env: {COLORTERM: " "}}) to be no
    expect A.supports_color({env: {TERM_PROGRAM: " "}}) to be no
    expect A.supports_color({env: {CLICOLOR_FORCE: " false "}}) to be no
    expect A.supports_color({env: {CLICOLOR_FORCE: " true "}}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: " no "}}) to be no
    expect A.supports_color({env: {CLICOLOR: " 0 "}}) to be no
    expect A.supports_color({env: {CLICOLOR: " false "}}) to be no
    expect A.supports_color({env: {CLICOLOR: " yes ", TERM: "xterm"}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: " "}, is_tty: no}) to be no
    expect A.supports_color({env: {NO_COLOR: " "}, is_tty: yes}) to be yes
    expect A.supports_color({env: {CLICOLOR_FORCE: " "}, is_tty: no}) to be no
    expect A.supports_color({env: {FORCE_COLOR: " ", NO_COLOR: "1"}, is_tty: yes}) to be no
end

test "supports_color accepts numeric switches and environment forms"
    import cli_ansi_color as A
    expect A.supports_color({env: {FORCE_COLOR: 1}}) to be yes
    expect A.supports_color({env: {FORCE_COLOR: 0}}) to be no
    expect A.supports_color({env: {}, is_tty: 1}) to be yes
    expect A.supports_color({env: {}, is_tty: 0}) to be no
    expect A.supports_color({env: [{name: "FORCE_COLOR", value: "1"}, {name: "NO_COLOR", value: "1"}]}) to be yes
    expect A.supports_color({env: ["NO_COLOR=1", "FORCE_COLOR=1"]}) to be yes
    expect A.supports_color({env: [{name: "TERM", value: "dumb"}], is_tty: yes}) to be no
    expect A.supports_color({env: ["=bad", "TERM=xterm"]}) to be yes
    expect A.supports_color({env: [42, "TERM=xterm"]}) to be yes
end

test "styling round-trips through strip_ansi for varied inputs"
    import cli_ansi_color as A
    set samples to ["", "plain", "café", "世界", "🙂", "line\nbreak", "\u001b[31minside\u001b[0m"]
    for each sample in samples
        set decorated to A.colorize(sample, "bright-magenta")
        expect A.strip_ansi(decorated) to be A.strip_ansi(sample)
    end
end

test "palette styling stress round-trips all indexes"
    import cli_ansi_color as A
    set all_ok to yes
    set index to 0
    while index < 256
        set decorated to A.colorize("x", index)
        if A.strip_ansi(decorated) is not "x" then
            set all_ok to no
        end
        set index to index + 1
    end
    expect all_ok to be yes
end

test "megabyte inputs strip in linear time without quadratic blowup"
    import cli_ansi_color as A
    set esc to "\u001b"
    set unit to "The quick brown fox jumps over the lazy dog. "
    set parts to []
    set index to 0
    while index < 24000
        set parts to push(parts, unit)
        set index to index + 1
    end
    set big to text.join(parts, "")
    set started to time.now()
    set stripped to A.strip_ansi(big)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect length(big) >= 1000000 to be yes
    expect stripped to be big
    expect A.visible_len(big) to be length(big)
    expect elapsed < 15 to be yes

    set osc_parts to []
    set index to 0
    while index < 24000
        set osc_parts to push(osc_parts, unit)
        set index to index + 1
    end
    set unterminated to esc + "]" + text.join(osc_parts, "")
    set started to time.now()
    set removed to A.strip_ansi(unterminated)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect removed to be ""
    expect elapsed < 15 to be yes
end

test "large repeated styled and malformed inputs strip cleanly"
    import cli_ansi_color as A
    set esc to "\u001b"
    set piece to A.colorize("世界", "bright-green") + " "
    set expected to "世界 "
    set big to ""
    set expected_big to ""
    set index to 0
    while index < 300
        set big to big + piece
        set expected_big to expected_big + expected
        set index to index + 1
    end
    expect A.strip_ansi(big) to be expected_big
    expect A.visible_len(big) to be length(expected_big)

    set junk to ""
    set index to 0
    while index < 200
        set junk to junk + esc + "[" + to_text(index) + "m" + esc + "[?25l" + esc + "]8;;https://example.com" + esc + "\\"
        set index to index + 1
    end
    set junk to junk + A.style_bold("done")
    expect A.strip_ansi(junk) to be "done"
end
