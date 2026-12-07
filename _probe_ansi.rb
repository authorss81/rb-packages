import cli_ansi_color as A
set esc to bytes_text([27])
to rep(unit, n)
    set parts to []
    set i to 0
    while i < n
        set parts to push(parts, unit)
        set i to i + 1
    end
    give back text.join(parts, "")
end
to bench(label, unit, n)
    set s to rep(unit, n)
    say(label + " built=" + to_text(length(s)))
    set started to time.now()
    set out to A.strip_ansi(s)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    say(label + " out=" + to_text(length(out)) + " t=" + to_text(elapsed))
end
bench("unterminated", esc + "[", 300000)
bench("osc", esc + "]" + esc + "\\", 200000)
bench("plain", "a", 1200000)
say("done")
