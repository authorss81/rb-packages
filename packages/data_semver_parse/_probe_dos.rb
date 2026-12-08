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

to mkl(n)
    set parts to []
    set i to 0
    while i < n
        set parts to push(parts, "0.0.0")
        set i to i + 1
    end
    give back parts
end

say("sanity ||: " + to_text(S.semver_satisfies("1.2.3", "||")))
say("max on ||: " + to_text(S.semver_max_satisfying(["1.2.3","5.0.0"], "||")))

set branches to 900
set rang to rep1("||", branches)
set versions to mkl(900)
say("range len=" + to_text(length(rang)) + " versions=" + to_text(length(versions)))
set t0 to time.now()
set out to S.semver_max_satisfying(versions, rang)
set t1 to time.now()
set secs to (t1.seconds - t0.seconds) + (t1.nanoseconds - t0.nanoseconds) / 1000000000
say("small done out=" + to_text(out) + " t=" + to_text(secs))

set branches2 to 8000
set rang2 to rep1("||", branches2)
set versions2 to mkl(26000)
say("range2 len=" + to_text(length(rang2)) + " versions2=" + to_text(length(versions2)))
set t0 to time.now()
set out2 to S.semver_max_satisfying(versions2, rang2)
set t1 to time.now()
set secs to (t1.seconds - t0.seconds) + (t1.nanoseconds - t0.nanoseconds) / 1000000000
say("big done out=" + to_text(out2) + " t=" + to_text(secs))
say("all done")
