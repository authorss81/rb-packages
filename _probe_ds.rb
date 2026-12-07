import data_stable_stringify as S

say("to_text probes:")
set nums to [0.0, -0.0, 1.0, 1.5, 0.1 + 0.2, 1e-6, 9.999999e-7, 1e-7, 2.5e-7, 1e20, 1e21, 1.23e22, 1e30, 5e-324, 1.7976931348623157e308, 9007199254740993, 12345678901234567890]
set i to 0
while i < length(nums)
    set n to nums[i]
    set out to "ERR"
    try
        set out to S.stable_stringify(n)
    catch e
        set out to "ERR:" + e
    end
    say(to_text(i) + " raw=" + to_text(n) + " => " + out)
    set i to i + 1
end

say("escape probes:")
set chars to ["", "\u0000", "\u001f", "\u007f", "\u2028", "\u2029", "é", "😀"]
set i to 0
while i < length(chars)
    set out to "ERR"
    try
        set out to S.escape_json_string(chars[i])
    catch e
        set out to "ERR:" + e
    end
    say(to_text(i) + " rawlen=" + to_text(length(chars[i])) + " bytes=" + to_text(length(bytes_from_text(chars[i]))) + " => " + out)
    set i to i + 1
end

say("unicode key order:")
set k1 to collections.namedtuple(["😀", "", "a", "￿"], [1, 2, 3, 4])
set k2 to collections.namedtuple(["", "😀", "a", "￿"], [2, 1, 3, 4])
say(S.stable_stringify(k1))
say(S.stable_stringify(k2))

say("quoted arg probes:")
say(S.escape_json_string("x", nothing))
say(S.escape_json_string("x", 0))
say(S.escape_json_string("x", "FALSE"))

say("done")
