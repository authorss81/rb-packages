// Discovery regression: .rb test files with test blocks must behave the same
// as canonical .rbl files and exercise the current module implementation.
test "slice5 rb test discovery runs current module behavior"
    import cli_shell_words as W
    expect contains(W.version(), "0.1.0") to be yes
    expect W.unquote_word("\\;") to be ";"
    expect W.quote_arg(W.unquote_word("\\;")) to be "';'"
    set many to "x "
    while length(many) < 200000
        set many to many + many
    end
    set too_many to text.slice(many, 0, 200000) + "x"
    set caught to no
    try
        W.split_command(too_many)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
