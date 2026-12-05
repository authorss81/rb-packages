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
    expect type_of(A.supports_color()) to be "yes/no"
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
