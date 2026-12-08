import data_semver_parse to S

to rep1(ch, n)
    set parts to []
    set i to 0
    while i < n
        set parts to push(parts, ch)
        set i to i + 1
    end
    give back text.join(parts, "")
end

to probe(label)
    set t0 to time.now()
    say("START " + label)
end

to done(label, t0)
    set t1 to time.now()
    set secs to (t1.seconds - t0.seconds) + (t1.nanoseconds - t0.nanoseconds) / 1000000000
    say("DONE " + label + " t=" + to_text(secs))
end

set eqs to rep1("=", 4096)
set t0 to time.now()
set res to "ok"
try
    S.semver_parse(eqs)
catch e
    set res to "err"
end
done("version 4096 eqs " + res, t0)

set t0 to time.now()
set res to "ok"
try
    S.semver_satisfies("1.2.3", eqs)
catch e
    set res to "err"
end
done("range 4096 eqs " + res, t0)

set eqs16 to rep1("=", 16384)
set t0 to time.now()
set res to "ok"
try
    S.semver_satisfies("1.2.3", eqs16)
catch e
    set res to "err"
end
done("range 16384 eqs " + res, t0)

say("all done")
