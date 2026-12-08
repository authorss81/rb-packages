// Hardening coverage for cli_progress_bar: malformed option fields, exact
// numeric boundaries, control-character rejection, binary-float rounding,
// spinner style normalisation and format composition edges.

test "public formatters reject wrong option field types"
    import cli_progress_bar as P

    set cpbh_percent_cases to [
        {ratio: "yes"},
        {clamp: 1},
        {decimals: "2"},
        {decimals: 1.5},
        {decimals: nothing}
    ]
    for each options in cpbh_percent_cases
        set cpbh_caught to no
        try
            P.format_percent(0.5, options)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_bar_cases to [
        {width: "10"},
        {width: 10.5},
        {width: nothing},
        {ratio: "yes"},
        {fill: 1},
        {empty: no},
        {head: nothing},
        {left: 1},
        {right: []}
    ]
    for each options in cpbh_bar_cases
        set cpbh_caught to no
        try
            P.render_bar(0.5, options)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_eta_cases to [
        {compact: "yes"},
        {compact: 1},
        {unit_style: 5},
        {unit_style: []}
    ]
    for each options in cpbh_eta_cases
        set cpbh_caught to no
        try
            P.eta_label(5, options)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_progress_cases to [
        {width: "4"},
        {decimals: 2.5},
        {show_percent: "no"},
        {show_counts: 1},
        {label: 5},
        {fill: 5}
    ]
    for each options in cpbh_progress_cases
        set cpbh_caught to no
        try
            P.format_progress(1, 2, options)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end
end

test "width and decimal limits are exact and inclusive"
    import cli_progress_bar as P

    set cpbh_max_bar to P.render_bar(0.5, {width: 10000})
    expect length(cpbh_max_bar) to be 10002
    expect text.slice(cpbh_max_bar, 0, 1) to be "["
    expect text.slice(cpbh_max_bar, 10001, 1) to be "]"

    expect P.format_percent(0.5, {ratio: yes, decimals: 0}) to be "50%"
    expect P.format_percent(0.5, {ratio: yes, decimals: 20}) to be "50.00000000000000000000%"

    set cpbh_width_caught to no
    try
        P.render_bar(0.5, {width: 10001})
    catch cpbh_problem
        set cpbh_width_caught to yes
    end
    expect cpbh_width_caught to be yes

    set cpbh_decimals_caught to no
    try
        P.format_percent(0.5, {ratio: yes, decimals: 21})
    catch cpbh_problem
        set cpbh_decimals_caught to yes
    end
    expect cpbh_decimals_caught to be yes
end

test "bar glyphs, spinner frames and labels reject control characters"
    import cli_progress_bar as P

    set cpbh_glyph_cases to [
        {fill: "\n"},
        {empty: "\t"},
        {head: "\u0001"},
        {left: "\r"},
        {right: "\u007f"},
        {left: "\u2028"}
    ]
    for each options in cpbh_glyph_cases
        set cpbh_caught to no
        try
            P.render_bar(0.5, options)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_frame_cases to [
        {frames: ["a\nb"]},
        {frames: ["a\u0000b"]},
        {frames: ["\u007f"]},
        {frames: ["ok", "\u2029"]}
    ]
    for each options in cpbh_frame_cases
        set cpbh_caught to no
        try
            P.spinner_frame(0, options)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_label_caught to no
    try
        P.format_progress(1, 2, {label: "a\nb"})
    catch cpbh_problem
        set cpbh_label_caught to yes
    end
    expect cpbh_label_caught to be yes
end

test "ANSI decoration is allowed while raw line breaks are rejected"
    import cli_progress_bar as P

    expect P.render_bar(0.5, {width: 4, left: "\u001b[32m", right: "\u001b[0m"}) to be "\u001b[32m##--\u001b[0m"
    expect P.spinner_frame(0, {frames: ["\u001b[31m*\u001b[0m"]}) to be "\u001b[31m*\u001b[0m"
    expect P.format_progress(1, 2, {width: 4, label: "\u001b[1mJob\u001b[0m"}) to be "\u001b[1mJob\u001b[0m [##--] 50% 1/2"
end

test "format_percent rounds half away from zero across binary float boundaries"
    import cli_progress_bar as P

    expect P.format_percent(1.005, {decimals: 2}) to be "1.01%"
    expect P.format_percent(2.675, {decimals: 2}) to be "2.68%"
    expect P.format_percent(0 - 1.005, {decimals: 2}) to be "-1.01%"
    expect P.format_percent(0.01005, {ratio: yes, decimals: 2}) to be "1.01%"
    expect P.format_percent(0.999, {ratio: yes, decimals: 0, clamp: yes}) to be "100%"
    expect P.format_percent(0.994, {ratio: yes, decimals: 1}) to be "99.4%"
    expect P.format_percent(0 - 0.0, {ratio: yes}) to be "0%"
    expect P.format_percent(50, nothing) to be "50%"
    expect P.format_percent(1000000000000000, {decimals: 2}) to be "1000000000000000.00%"
end

test "eta_label rounds half seconds and covers large durations"
    import cli_progress_bar as P

    expect P.eta_label(0.5, {}) to be "1s"
    expect P.eta_label(59.5, {}) to be "1m 0s"
    expect P.eta_label(3599.5, {}) to be "1h 0m 0s"
    expect P.eta_label(86399, {compact: yes}) to be "23:59:59"
    expect P.eta_label(86400, {compact: yes}) to be "24:00:00"
    expect P.eta_label(90061, {unit_style: "long"}) to be "25 hours 1 minute 1 second"
    expect P.eta_label(3600, {unit_style: "long"}) to be "1 hour 0 minutes 0 seconds"
    expect P.eta_label(0, {compact: yes}) to be "0:00"
    expect P.eta_label(60, {compact: yes}) to be "1:00"
    expect P.eta_label(5, nothing) to be "5s"
    expect P.eta_label(5, {unit_style: " LONG "}) to be "5 seconds"
    expect P.eta_label(5, {extra: yes}) to be "5s"
end

test "spinner_frame normalises styles and honours record precedence"
    import cli_progress_bar as P

    expect P.spinner_frame(0, " CLASSIC ") to be "|"
    expect P.spinner_frame(0, "Ascii") to be "|"
    expect P.spinner_frame(0, "BRAILLE") to be "⠋"
    expect P.spinner_frame(1, "Slash") to be "\\"
    expect P.spinner_frame(0, "arrow") to be "←"
    expect P.spinner_frame(1000000, "classic") to be "|"
    expect P.spinner_frame(0, {style: " CLASSIC "}) to be "|"
    expect P.spinner_frame(0, {style: "bogus", frames: ["x"]}) to be "x"
    expect P.spinner_frame(0, {frames: ["a", "b"]}) to be "a"
    expect P.spinner_frame(-1, {frames: ["a", "b"]}) to be "b"
end

test "spinner_frame caps custom frame lists at ten thousand entries"
    import cli_progress_bar as P

    set cpbh_frames to []
    set cpbh_index to 0
    while cpbh_index < 10000
        append("cpbh_frames", "x")
        set cpbh_index to cpbh_index + 1
    end
    expect length(cpbh_frames) to be 10000
    expect P.spinner_frame(0, {frames: cpbh_frames}) to be "x"
    expect P.spinner_frame(9999, {frames: cpbh_frames}) to be "x"

    append("cpbh_frames", "y")
    expect length(cpbh_frames) to be 10001
    set cpbh_caught to no
    try
        P.spinner_frame(0, {frames: cpbh_frames})
    catch cpbh_problem
        set cpbh_caught to yes
    end
    expect cpbh_caught to be yes
end

test "format_progress handles toggle and label edge cases"
    import cli_progress_bar as P

    expect P.format_progress(0, 1, {width: 1}) to be "[-] 0% 0/1"
    expect P.format_progress(1, 1, {width: 1}) to be "[#] 100% 1/1"
    expect P.format_progress(1, 2, {width: 4, label: "", show_percent: no, show_counts: no}) to be "[##--]"
    expect P.format_progress(0, 1, {width: 4, show_percent: no, show_counts: no}) to be "[----]"
    expect P.format_progress(1, 1, {width: 4, show_percent: no, show_counts: no}) to be "[####]"
    expect P.format_progress(5, 10, {width: 10, label: "Build", show_counts: no}) to be "Build [#####-----] 50%"
    expect P.format_progress(1.0, 2.0, {width: 4}) to be "[##--] 50% 1/2"
    expect P.format_progress(1, 2, {width: 4, extra: no}) to be "[##--] 50% 1/2"
end

test "format_progress rejects malformed counts, labels and glyphs"
    import cli_progress_bar as P

    set cpbh_bad_totals to ["10", yes, nothing, {}, 0.0, 2.5]
    for each total in cpbh_bad_totals
        set cpbh_caught to no
        try
            P.format_progress(1, total, {width: 4})
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_bad_current to ["1", yes, nothing, {}, 1.5]
    for each current in cpbh_bad_current
        set cpbh_caught to no
        try
            P.format_progress(current, 2, {width: 4})
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end

    set cpbh_bad_labels to [5, yes, [], {}]
    for each label in cpbh_bad_labels
        set cpbh_caught to no
        try
            P.format_progress(1, 2, {label: label})
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end
end

test "clamp_ratio handles extreme and floating-point boundary values"
    import cli_progress_bar as P

    expect P.clamp_ratio(0 - 0.0) to be 0.0
    expect P.clamp_ratio(1.0000000001) to be 1.0
    expect P.clamp_ratio(0 - 0.0000000001) to be 0.0
    expect P.clamp_ratio(1e308) to be 1.0
    expect P.clamp_ratio(0 - 1e308) to be 0.0
    expect P.clamp_ratio(0.9999999999) to be 0.9999999999

    set cpbh_bad_values to ["text", yes, no, [], {}, nothing]
    for each value in cpbh_bad_values
        set cpbh_caught to no
        try
            P.clamp_ratio(value)
        catch cpbh_problem
            set cpbh_caught to yes
        end
        expect cpbh_caught to be yes
    end
end

test "unknown option fields are ignored by every formatter"
    import cli_progress_bar as P

    expect P.format_percent(50, {extra: 1}) to be "50%"
    expect P.render_bar(0.5, {width: 4, extra: "x"}) to be "[##--]"
    expect P.eta_label(5, {extra: yes}) to be "5s"
    expect P.format_progress(1, 2, {width: 4, extra: no}) to be "[##--] 50% 1/2"
end

test "validation failures are catchable and package-prefixed"
    import cli_progress_bar as P

    set cpbh_message to ""
    try
        P.render_bar(0.5, {width: 0})
    catch error of Runtime failure
        set cpbh_message to failure.message
    end
    expect contains(cpbh_message, "cli_progress_bar:") to be yes
    expect contains(cpbh_message, "width must be at least 1") to be yes

    set cpbh_message to ""
    try
        P.render_bar(0.5, {fill: "\n"})
    catch error of Runtime failure
        set cpbh_message to failure.message
    end
    expect contains(cpbh_message, "line breaks or control characters") to be yes
end
