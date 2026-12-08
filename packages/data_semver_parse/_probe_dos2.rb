import data_semver_parse to S
say("start")
say("sanity: " + to_text(S.semver_satisfies("1.2.3", "||")))
say("max: " + to_text(S.semver_max_satisfying(["1.2.3","5.0.0"], "||")))
say("end")
