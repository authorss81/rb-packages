// Tests for the cli_arg_parse package.

test "is_flag_token recognises short and long options, not values or terminators"
    import cli_arg_parse as A
    expect A.is_flag_token("-v") to be yes
    expect A.is_flag_token("-vq") to be yes
    expect A.is_flag_token("--verbose") to be yes
    expect A.is_flag_token("--output=file.txt") to be yes
    expect A.is_flag_token("--") to be no
    expect A.is_flag_token("-") to be no
    expect A.is_flag_token("") to be no
    expect A.is_flag_token("file.txt") to be no
    expect A.is_flag_token("-5") to be no
    expect A.is_flag_token("-1.5") to be no
    expect A.is_flag_token(nothing) to be no
    expect A.is_flag_token("-5", {negative_numbers: yes}) to be yes
end

test "get_option_value reads inline, separate and attached values"
    import cli_arg_parse as A
    set argv to ["--name", "alice", "--count=3", "-o", "out.txt", "input.txt"]
    expect A.get_option_value(argv, 0) to be "alice"
    expect A.get_option_value(argv, 2) to be "3"
    expect A.get_option_value(argv, 3) to be "out.txt"
    expect A.get_option_value(argv, "--name") to be "alice"
    expect A.get_option_value(argv, "--count") to be "3"
    expect A.get_option_value(argv, "name") to be "alice"
    expect A.get_option_value(argv, 1) to be "alice"
    expect A.get_option_value(argv, "--missing") to be nothing
end

test "get_option_value returns the consumed index when requested"
    import cli_arg_parse as A
    set argv to ["--name", "alice"]
    set inline to A.get_option_value(["--name=alice"], 0, {with_index: yes})
    set separate to A.get_option_value(argv, 0, {with_index: yes})
    expect inline.value to be "alice"
    expect inline.index to be 0
    expect separate.value to be "alice"
    expect separate.index to be 1
end

test "get_option_value rejects missing values and malformed input"
    import cli_arg_parse as A
    set caught to no
    try
        set value to A.get_option_value(["--name"], 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set value to A.get_option_value(["--name", "--other"], 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set value to A.get_option_value(["--name"], 9)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set value to A.get_option_value("not a list", 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "collect_positionals keeps non-option tokens and honours double dash"
    import cli_arg_parse as A
    expect A.collect_positionals(["one", "-v", "two"]) to be ["one", "two"]
    expect A.collect_positionals(["-v", "-q", "file.txt"]) to be ["file.txt"]
    expect A.collect_positionals(["one", "--", "-v", "two"]) to be ["one", "-v", "two"]
    expect A.collect_positionals(["-5", "10"]) to be ["-5", "10"]
end

test "collect_positionals skips values for declared options"
    import cli_arg_parse as A
    set spec to {flags: ["-v", "--verbose"], options: [{short: "-o", long: "--output"}, {long: "--count"}]}
    expect A.collect_positionals(["-v", "--output", "file.txt", "--count=2", "a.txt"], spec) to be ["a.txt"]
    expect A.collect_positionals(["-o", "file.txt", "a.txt"], spec) to be ["a.txt"]
    expect A.collect_positionals(["--verbose", "x", "y"], spec) to be ["x", "y"]
end

test "collect_positionals rejects malformed input"
    import cli_arg_parse as A
    set caught to no
    try
        set result to A.collect_positionals("not a list")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "parse_argv without a specification handles generic flags and positionals"
    import cli_arg_parse as A
    set result to A.parse_argv(["-vq", "--verbose", "--name=alice", "file.txt", "--", "-literal"])
    expect result.flags.v to be yes
    expect result.flags.q to be yes
    expect result.flags.verbose to be yes
    expect result.options.name to be "alice"
    expect result.positionals to be ["file.txt", "-literal"]
    expect result.args to be ["file.txt", "-literal"]
end

test "parse_argv without a specification keeps negative numbers positional"
    import cli_arg_parse as A
    set result to A.parse_argv(["-5", "10"])
    expect result.positionals to be ["-5", "10"]
    expect length(keys(result.flags)) to be 0
end

test "parse_argv parses short clusters, long options, defaults and types"
    import cli_arg_parse as A
    set spec to {
        program: "tool",
        flags: [
            "-v",
            "--verbose",
            {short: "-q", long: "--quiet", default: yes},
            {short: "-d", long: "--debug", action: "count"}
        ],
        options: [
            {short: "-o", long: "--output", default: "out.txt"},
            {short: "-n", long: "--count", type: "int"},
            {long: "--tag", multiple: yes},
            {long: "--ratio", type: "number"},
            {long: "--mode", choices: ["fast", "slow"]}
        ],
        positionals: [
            {name: "input", required: no},
            {name: "rest", multiple: yes, required: no}
        ]
    }
    set result to A.parse_argv(["-vq", "-n5", "--output=report.txt", "--tag", "red", "--tag=blue", "--ratio", "1.5", "--mode", "fast", "a.txt", "b", "c"], spec)
    expect result.program to be "tool"
    expect result.flags.verbose to be yes
    expect result.flags.quiet to be yes
    expect result.flags.debug to be 0
    expect result.options.output to be "report.txt"
    expect result.options.count to be 5
    expect result.options.tag to be ["red", "blue"]
    expect result.options.ratio to be 1.5
    expect result.options.mode to be "fast"
    expect result.positionals to be ["a.txt", "b", "c"]
    expect result.positional_values.input to be "a.txt"
    expect result.positional_values.rest to be ["b", "c"]
end

test "parse_argv fills defaults for absent flags and options"
    import cli_arg_parse as A
    set spec to {
        flags: [{short: "-v", long: "--verbose"}, {short: "-q", long: "--quiet", default: yes}, {short: "-d", long: "--debug", action: "count"}],
        options: [{short: "-o", long: "--output", default: "out.txt"}, {long: "--tag", multiple: yes}, {short: "-n", long: "--count", type: "int"}],
        positionals: [{name: "input", required: no}]
    }
    set result to A.parse_argv([], spec)
    expect result.flags.verbose to be no
    expect result.flags.quiet to be yes
    expect result.flags.debug to be 0
    expect result.options.output to be "out.txt"
    expect result.options.tag to be []
    expect result.options.count to be nothing
    expect result.positionals to be []
    expect result.positional_values.input to be nothing
end

test "parse_argv counts repeated flags, honours negation and attached short values"
    import cli_arg_parse as A
    set spec to {
        flags: [
            {short: "-d", long: "--debug", action: "count"},
            {short: "-c", long: "--color", default: yes}
        ],
        options: [
            {short: "-n", long: "--count", type: "int"},
            {short: "-o", long: "--output"}
        ]
    }
    set counted to A.parse_argv(["-ddd"], spec)
    set negated to A.parse_argv(["--no-color"], spec)
    set attached to A.parse_argv(["-n7", "-o=report.txt"], spec)
    expect counted.flags.debug to be 3
    expect negated.flags.color to be no
    expect attached.options.count to be 7
    expect attached.options.output to be "report.txt"
end

test "parse_argv honours the double dash terminator"
    import cli_arg_parse as A
    set spec to {flags: [{short: "-v", long: "--verbose"}]}
    set result to A.parse_argv(["--", "--verbose", "-5"], spec)
    expect result.flags.verbose to be no
    expect result.positionals to be ["--verbose", "-5"]
end

test "parse_argv enforces required flags and options"
    import cli_arg_parse as A
    set spec to {
        flags: [{long: "--force", required: yes}],
        options: [{short: "-o", long: "--output", required: yes}]
    }
    set caught to no
    try
        set result to A.parse_argv([], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set result to A.parse_argv(["--output", "x", "--force"], spec)
    expect result.options.output to be "x"
    expect result.flags.force to be yes
end

test "parse_argv rejects unknown options, missing values and invalid values"
    import cli_arg_parse as A
    set spec to {
        flags: [{short: "-v", long: "--verbose"}],
        options: [{short: "-o", long: "--output"}, {long: "--count", type: "int"}, {long: "--mode", choices: ["fast", "slow"]}]
    }

    set caught to no
    try
        set result to A.parse_argv(["--bogus"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to A.parse_argv(["-z"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to A.parse_argv(["--output"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to A.parse_argv(["-o"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to A.parse_argv(["--verbose=yes"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to A.parse_argv(["--count", "many"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set result to A.parse_argv(["--mode", "bogus"], spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "parse_argv enforces required and variadic positionals"
    import cli_arg_parse as A
    set required_spec to {positionals: [{name: "input"}]}
    set caught to no
    try
        set result to A.parse_argv([], required_spec)
    catch problem
        set caught to yes
    end
    expect caught to be yes

    set result to A.parse_argv(["a.txt"], required_spec)
    expect result.positional_values.input to be "a.txt"

    set variadic_spec to {positionals: [{name: "first"}, {name: "rest", multiple: yes, required: no}]}
    set variadic to A.parse_argv(["a", "b", "c"], variadic_spec)
    expect variadic.positional_values.first to be "a"
    expect variadic.positional_values.rest to be ["b", "c"]
end

test "parse_argv accepts allow_unknown and keeps unknowns positional"
    import cli_arg_parse as A
    set spec to {allow_unknown: yes, flags: [{short: "-v", long: "--verbose"}]}
    set result to A.parse_argv(["-v", "--mystery", "value"], spec)
    expect result.flags.verbose to be yes
    expect result.positionals to be ["--mystery", "value"]
end

test "parse_args and parse are aliases for parse_argv"
    import cli_arg_parse as A
    set spec to {flags: [{short: "-v", long: "--verbose"}]}
    set first to A.parse_args(["-v"], spec)
    set second to A.parse(["-v"], spec)
    expect first.flags.verbose to be yes
    expect second.flags.verbose to be yes
end

test "parse_argv rejects malformed argument input"
    import cli_arg_parse as A
    set caught to no
    try
        set result to A.parse_argv("not a list")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
