// Tests for the sys_semver_parse package.
test "semver_parse reads plain releases"
    import sys_semver_parse to S
    set release to S.semver_parse("1.2.3")
    expect release.major to be 1
    expect release.minor to be 2
    expect release.patch to be 3
    expect release.prerelease to be []
    expect release.prerelease_ids to be []
    expect release.prerelease_text to be ""
    expect release.build to be []
    expect release.build_text to be ""
    expect release.text to be "1.2.3"
    expect release.version to be "1.2.3"
    expect release.original to be "1.2.3"
    expect S.semver_parse("0.0.0").text to be "0.0.0"
    expect S.semver_parse("10.20.30").text to be "10.20.30"
    expect S.semver_parse("0.0.1").text to be "0.0.1"
end
test "semver_parse reads prerelease and build metadata"
    import sys_semver_parse to S
    set preview to S.semver_parse("1.0.0-alpha.1+build.5")
    expect preview.major to be 1
    expect preview.minor to be 0
    expect preview.patch to be 0
    expect preview.prerelease to be ["alpha", "1"]
    expect preview.prerelease_ids to be ["alpha", 1]
    expect preview.prerelease_text to be "alpha.1"
    expect preview.build to be ["build", "5"]
    expect preview.build_text to be "build.5"
    expect preview.text to be "1.0.0-alpha.1+build.5"
    expect S.semver_parse("2.0.0-rc.1").prerelease to be ["rc", "1"]
    expect S.semver_parse("2.0.0+build.007").build to be ["build", "007"]
    expect S.semver_parse("2.0.0-alpha-1").prerelease to be ["alpha-1"]
    expect S.semver_parse("2.0.0-alpha.0.3.7").prerelease_ids to be ["alpha", 0, 3, 7]
    expect S.semver_parse("1.0.0-0").prerelease_ids to be [0]
    expect S.semver_parse("1.0.0-x-y-z.--").prerelease to be ["x-y-z", "--"]
end
test "semver_parse accepts conventional prefixes and whitespace"
    import sys_semver_parse to S
    expect S.semver_parse("v1.2.3").text to be "1.2.3"
    expect S.semver_parse("V1.2.3").text to be "1.2.3"
    expect S.semver_parse("=1.2.3").text to be "1.2.3"
    expect S.semver_parse("v=1.2.3").text to be "1.2.3"
    expect S.semver_parse("=v1.2.3").text to be "1.2.3"
    expect S.semver_parse("  1.2.3  ").text to be "1.2.3"
    expect S.semver_parse(" v1.2.3-beta ").text to be "1.2.3-beta"
    expect S.semver_parse("\t2.3.4+build\n").text to be "2.3.4+build"
end
test "semver_parse normalizes and validates version records"
    import sys_semver_parse to S
    set source to S.semver_parse("1.2.3-alpha.1+build.5")
    set copy to S.semver_parse(source)
    expect copy.text to be "1.2.3-alpha.1+build.5"
    expect copy.prerelease to be ["alpha", "1"]
    set loose to {major: 1, minor: 2, patch: 3, prerelease: ["beta", 2], build: ["x", "1"]}
    expect S.semver_parse(loose).text to be "1.2.3-beta.2+x.1"
    set text_fields to {major: 2, minor: 0, patch: 0, prerelease_text: "rc.1", build_text: "sha.abc"}
    expect S.semver_parse(text_fields).text to be "2.0.0-rc.1+sha.abc"
    set rejected to no
    try
        S.semver_parse({major: 1, minor: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_parse rejects malformed versions"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_parse("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("   ")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3.4")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("01.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.02.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.03")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-01")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-alpha..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+build..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+build+2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3-alpha_beta")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse("1.2.3+bad_thing")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse(123)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_parse(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_compare orders core components"
    import sys_semver_parse to S
    expect S.semver_compare("1.0.0", "2.0.0") to be -1
    expect S.semver_compare("2.0.0", "1.0.0") to be 1
    expect S.semver_compare("1.0.0", "1.1.0") to be -1
    expect S.semver_compare("1.1.0", "1.0.9") to be 1
    expect S.semver_compare("1.0.0", "1.0.1") to be -1
    expect S.semver_compare("1.10.0", "1.9.9") to be 1
    expect S.semver_compare("1.2.3", "1.2.3") to be 0
    expect S.semver_compare("v1.2.3", "1.2.3") to be 0
    expect S.semver_compare("1.2.3+build.1", "1.2.3+build.2") to be 0
end
test "semver_compare follows prerelease precedence"
    import sys_semver_parse to S
    expect S.semver_compare("1.0.0-alpha", "1.0.0") to be -1
    expect S.semver_compare("1.0.0", "1.0.0-alpha") to be 1
    expect S.semver_compare("1.0.0-alpha", "1.0.0-alpha.1") to be -1
    expect S.semver_compare("1.0.0-alpha.1", "1.0.0-alpha.beta") to be -1
    expect S.semver_compare("1.0.0-alpha.beta", "1.0.0-beta") to be -1
    expect S.semver_compare("1.0.0-beta", "1.0.0-beta.2") to be -1
    expect S.semver_compare("1.0.0-beta.2", "1.0.0-beta.11") to be -1
    expect S.semver_compare("1.0.0-beta.11", "1.0.0-rc.1") to be -1
    expect S.semver_compare("1.0.0-rc.1", "1.0.0") to be -1
    expect S.semver_compare("1.0.0-1", "1.0.0-alpha") to be -1
    expect S.semver_compare("1.0.0-2", "1.0.0-10") to be -1
    expect S.semver_compare("1.0.0-Alpha", "1.0.0-beta") to be -1
    expect S.semver_compare("1.0.0-alpha.2", "1.0.0-alpha.2") to be 0
end
test "semver_compare accepts parsed records"
    import sys_semver_parse to S
    set lower to S.semver_parse("1.2.3")
    set higher to S.semver_parse("1.2.4")
    expect S.semver_compare(lower, higher) to be -1
    expect S.semver_compare(higher, lower) to be 1
    expect S.semver_compare(lower, lower) to be 0
    set preview to S.semver_parse("1.2.4-rc.1")
    expect S.semver_compare(preview, higher) to be -1
end
test "semver_satisfies matches exact versions and comparisons"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "1.2.3") to be yes
    expect S.semver_satisfies("1.2.4", "1.2.3") to be no
    expect S.semver_satisfies("1.2.3", "=1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "==1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "=1.2.4") to be no
    expect S.semver_satisfies("1.2.3", ">=1.2.3") to be yes
    expect S.semver_satisfies("1.2.2", ">=1.2.3") to be no
    expect S.semver_satisfies("1.2.3", ">1.2.3") to be no
    expect S.semver_satisfies("1.2.4", ">1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "<=1.2.3") to be yes
    expect S.semver_satisfies("1.2.4", "<=1.2.3") to be no
    expect S.semver_satisfies("1.2.3", "<1.2.4") to be yes
    expect S.semver_satisfies("1.2.4", "<1.2.4") to be no
    expect S.semver_satisfies("1.5.0", ">=1.0.0 <2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", ">=1.0.0 <2.0.0") to be no
    expect S.semver_satisfies("1.5.0", ">= 1.0.0 < 2.0.0") to be yes
end
test "semver_satisfies applies caret ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "^1.2.3") to be yes
    expect S.semver_satisfies("1.9.0", "^1.2.3") to be yes
    expect S.semver_satisfies("1.2.2", "^1.2.3") to be no
    expect S.semver_satisfies("2.0.0", "^1.2.3") to be no
    expect S.semver_satisfies("0.2.9", "^0.2.3") to be yes
    expect S.semver_satisfies("0.3.0", "^0.2.3") to be no
    expect S.semver_satisfies("0.0.3", "^0.0.3") to be yes
    expect S.semver_satisfies("0.0.4", "^0.0.3") to be no
    expect S.semver_satisfies("0.9.9", "^0") to be yes
    expect S.semver_satisfies("1.0.0", "^0") to be no
    expect S.semver_satisfies("0.0.9", "^0.0") to be yes
    expect S.semver_satisfies("0.1.0", "^0.0") to be no
    expect S.semver_satisfies("1.5.0", "^1.2") to be yes
    expect S.semver_satisfies("2.0.0", "^1.2") to be no
end
test "semver_satisfies applies tilde wildcard and partial ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.9", "~1.2.3") to be yes
    expect S.semver_satisfies("1.3.0", "~1.2.3") to be no
    expect S.semver_satisfies("1.2.2", "~1.2.3") to be no
    expect S.semver_satisfies("1.2.9", "~1.2") to be yes
    expect S.semver_satisfies("1.3.0", "~1.2") to be no
    expect S.semver_satisfies("1.9.9", "~1") to be yes
    expect S.semver_satisfies("2.0.0", "~1") to be no
    expect S.semver_satisfies("0.2.9", "~0.2.3") to be yes
    expect S.semver_satisfies("0.3.0", "~0.2.3") to be no
    expect S.semver_satisfies("1.2.9", "~>1.2.3") to be yes
    expect S.semver_satisfies("1.9.9", "1") to be yes
    expect S.semver_satisfies("2.0.0", "1") to be no
    expect S.semver_satisfies("1.2.9", "1.2") to be yes
    expect S.semver_satisfies("1.3.0", "1.2") to be no
    expect S.semver_satisfies("1.9.9", "1.x") to be yes
    expect S.semver_satisfies("2.0.0", "1.x") to be no
    expect S.semver_satisfies("1.2.9", "1.2.x") to be yes
    expect S.semver_satisfies("1.3.0", "1.2.x") to be no
    expect S.semver_satisfies("9.9.9", "*") to be yes
    expect S.semver_satisfies("0.0.1", "x") to be yes
    expect S.semver_satisfies("0.0.1", "X") to be yes
    expect S.semver_satisfies("9.9.9", "") to be yes
end
test "semver_satisfies applies partial comparison bounds"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.3.0", ">1.2") to be yes
    expect S.semver_satisfies("1.2.9", ">1.2") to be no
    expect S.semver_satisfies("2.0.0", ">1") to be yes
    expect S.semver_satisfies("1.9.9", ">1") to be no
    expect S.semver_satisfies("1.2.9", "<=1.2") to be yes
    expect S.semver_satisfies("1.3.0", "<=1.2") to be no
    expect S.semver_satisfies("1.9.9", "<=1") to be yes
    expect S.semver_satisfies("2.0.0", "<=1") to be no
    expect S.semver_satisfies("1.1.9", "<1.2") to be yes
    expect S.semver_satisfies("1.2.0", "<1.2") to be no
    expect S.semver_satisfies("0.9.9", "<1") to be yes
    expect S.semver_satisfies("1.0.0", "<1") to be no
    expect S.semver_satisfies("1.0.0", ">=1") to be yes
    expect S.semver_satisfies("0.9.9", ">=1") to be no
end
test "semver_satisfies applies hyphen and union ranges"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "1.2.3 - 2.3.4") to be yes
    expect S.semver_satisfies("2.3.4", "1.2.3 - 2.3.4") to be yes
    expect S.semver_satisfies("2.3.5", "1.2.3 - 2.3.4") to be no
    expect S.semver_satisfies("1.2.2", "1.2.3 - 2.3.4") to be no
    expect S.semver_satisfies("2.3.9", "1.2 - 2.3") to be yes
    expect S.semver_satisfies("2.4.0", "1.2 - 2.3") to be no
    expect S.semver_satisfies("2.9.9", "1.2.3 - 2") to be yes
    expect S.semver_satisfies("3.0.0", "1.2.3 - 2") to be no
    expect S.semver_satisfies("1.0.0", "1.0.0 || 2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", "1.0.0 || 2.0.0") to be yes
    expect S.semver_satisfies("1.5.0", "1.0.0 || 2.0.0") to be no
    expect S.semver_satisfies("3.1.0", ">=1.0.0 <2.0.0 || >=3.0.0") to be yes
    expect S.semver_satisfies("2.5.0", ">=1.0.0 <2.0.0 || >=3.0.0") to be no
end
test "semver_satisfies enforces prerelease admission rules"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3-alpha", ">=1.2.3-alpha") to be yes
    expect S.semver_satisfies("1.2.3-beta", ">=1.2.3-alpha <2.0.0") to be yes
    expect S.semver_satisfies("1.2.3-alpha", "1.2.3-alpha") to be yes
    expect S.semver_satisfies("1.2.3-beta", "1.2.3-alpha - 2.0.0") to be yes
    expect S.semver_satisfies("1.2.3-alpha", ">=1.0.0") to be no
    expect S.semver_satisfies("1.3.0-alpha", ">=1.2.3-alpha") to be no
    expect S.semver_satisfies("1.2.3-alpha", "*") to be no
    expect S.semver_satisfies("1.2.3-alpha", "") to be no
    expect S.semver_satisfies("1.2.3+build.9", "=1.2.3") to be yes
    set candidate to S.semver_parse("1.2.3-rc.1")
    expect S.semver_satisfies(candidate, "^1.2.3-rc.0") to be yes
end
test "semver_satisfies rejects malformed ranges and versions"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "1.2.3 -")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "1.2.3 - 2 - 3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "1.2.3.4")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "01.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", "~1.2.3-alpha..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", ">=1.2.3 garbage")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("bad", "*")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_satisfies("1.2.3", 5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_bump increments requested components"
    import sys_semver_parse to S
    expect S.semver_bump("1.2.3", "major") to be "2.0.0"
    expect S.semver_bump("1.2.3", "minor") to be "1.3.0"
    expect S.semver_bump("1.2.3", "patch") to be "1.2.4"
    expect S.semver_bump("0.0.0", "patch") to be "0.0.1"
    expect S.semver_bump("0.9.9", "minor") to be "0.10.0"
    expect S.semver_bump("9.9.9", "major") to be "10.0.0"
    expect S.semver_bump("1.2.3", "breaking") to be "2.0.0"
    expect S.semver_bump("1.2.3", "break") to be "2.0.0"
    expect S.semver_bump("1.2.3", "FEATURE") to be "1.3.0"
    expect S.semver_bump("1.2.3", "feat") to be "1.3.0"
    expect S.semver_bump(" 1.2.3 ", " Fix ") to be "1.2.4"
    expect S.semver_bump("1.2.3", "bugfix") to be "1.2.4"
end
test "semver_bump clears prerelease and build metadata"
    import sys_semver_parse to S
    expect S.semver_bump("1.2.3-alpha.1+build.5", "patch") to be "1.2.4"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "minor") to be "1.3.0"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "major") to be "2.0.0"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "release") to be "1.2.3"
    expect S.semver_bump("1.2.3-alpha.1+build.5", "none") to be "1.2.3"
    set parsed to S.semver_parse("2.3.4+meta")
    expect S.semver_bump(parsed, "patch") to be "2.3.5"
    set preview to S.semver_parse("0.0.0-rc.1")
    expect S.semver_bump(preview, "major") to be "1.0.0"
end
test "semver_bump rejects invalid input"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_bump("1.2.3", "nonsense")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_bump("1.2.3", 4)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_bump("bad", "patch")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_bump({major: 1, minor: 2, patch: -1}, "patch")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "parse and render round trip across known versions"
    import sys_semver_parse to S
    set versions to ["0.0.0", "1.2.3", "10.20.30", "1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0+build.5", "1.2.3-alpha.1+build.007", "999999.0.1"]
    for each version in versions
        set parsed to S.semver_parse(version)
        expect parsed.text to be version
        expect S.semver_parse(parsed.text).text to be version
        expect S.semver_compare(version, version) to be 0
    end
end
test "satisfaction agrees with direct precedence checks"
    import sys_semver_parse to S
    set versions to ["0.0.1", "0.1.0", "1.0.0", "1.2.3", "1.9.9", "2.0.0", "2.0.1", "3.0.0"]
    for each version in versions
        expect S.semver_satisfies(version, ">=1.0.0 <3.0.0") to be S.semver_compare(version, "1.0.0") >= 0 and S.semver_compare(version, "3.0.0") < 0
        expect S.semver_satisfies(version, "^1.2.3") to be S.semver_compare(version, "1.2.3") >= 0 and S.semver_compare(version, "2.0.0") < 0
        expect S.semver_satisfies(version, "~1.2.3") to be S.semver_compare(version, "1.2.3") >= 0 and S.semver_compare(version, "1.3.0") < 0
    end
end
test "semver_parse preserves safe integer boundaries and rejects larger values"
    import sys_semver_parse to S
    set max_text to "9007199254740991"
    set max_release to S.semver_parse(max_text + ".2.3")
    expect max_release.text to be max_text + ".2.3"
    expect max_release.major to be 9007199254740991
    expect S.semver_parse("1.2.3-" + max_text).text to be "1.2.3-" + max_text
    expect S.semver_compare(max_text + ".2.3", "9007199254740990.2.3") to be 1
    expect S.semver_compare("1.2.3-" + max_text, "1.2.3-9007199254740990") to be 1
    for each unsafe in ["9007199254740992", "9007199254740993", "99999999999999999999"]
        set rejected to no
        try
            S.semver_parse(unsafe + ".2.3")
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse("1.2.3-" + unsafe)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_compare("1.2.3-" + unsafe, "1.2.3")
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set rejected to no
    try
        S.semver_bump(max_text + ".0.0", "major")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_parse rejects malformed prerelease and build record fields"
    import sys_semver_parse to S
    for each bad_prerelease in [5, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in [5, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: nothing, build: nothing}).text to be "1.2.3"
end
test "semver_compare rejects malformed versions and records"
    import sys_semver_parse to S
    set rejected to no
    try
        S.semver_compare("bad", "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare("1.2.3", {major: 1, minor: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare({major: 1, minor: 2, patch: 3, prerelease: 5}, "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare("1.2.3", {major: 1, minor: 2, patch: 3, build: yes})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        S.semver_compare(nothing, "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "semver_satisfies normalizes tabs newlines and mixed whitespace"
    import sys_semver_parse to S
    expect S.semver_satisfies("1.2.3", "1.2.3\t-\t2.3.4") to be yes
    expect S.semver_satisfies("2.3.4", "1.2.3\n-\r\n2.3.4") to be yes
    expect S.semver_satisfies("2.3.5", "1.2.3 \t -\n 2.3.4") to be no
    expect S.semver_satisfies("1.5.0", ">=1.0.0\t<2.0.0") to be yes
    expect S.semver_satisfies("2.0.0", ">=1.0.0\r\n<2.0.0") to be no
    expect S.semver_satisfies("1.5.0", "  >=1.0.0 \r\n\t <2.0.0  ") to be yes
    expect S.semver_satisfies("2.5.0", "~1.2.3\t||\t>=2.0.0") to be yes
    expect S.semver_satisfies("1.2.3", ">\t1.2.2") to be yes
end
test "semver_satisfies rejects non-trailing wildcards"
    import sys_semver_parse to S
    for each wildcard_range in ["x.2.3", "*.2.3", "1.x.3", "1.*.3", "1.X.3", "x.0", "x.x.0", "^1.x.3", "~1.x.3", "1.x.3 - 2.3.4", "1.2.3 - 2.x.3"]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", wildcard_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_satisfies accepts trailing wildcards"
    import sys_semver_parse to S
    for each wildcard_range in ["x", "x.x", "x.x.x", "1", "1.x", "1.x.x", "1.2", "1.2.x"]
        expect S.semver_satisfies("1.2.3", wildcard_range) to be yes
    end
end
test "semver_satisfies rejects bare equality comparators"
    import sys_semver_parse to S
    for each bare_range in ["=", "=="]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", bare_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each all_range in ["", "*", "x", "X"]
        expect S.semver_satisfies("9.9.9", all_range) to be yes
    end
end
test "semver_parse rejects empty identifiers in record lists"
    import sys_semver_parse to S
    for each bad_prerelease in [[""], ["alpha", ""], ["", "alpha"]]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in [[""], ["sha", ""], ["", "sha"]]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "semver_parse falls back to record lists when text fields are empty"
    import sys_semver_parse to S
    set prerelease_fallback to {major: 1, minor: 2, patch: 3, prerelease_text: "", prerelease: ["beta", 2]}
    expect S.semver_parse(prerelease_fallback).text to be "1.2.3-beta.2"
    set build_fallback to {major: 1, minor: 2, patch: 3, build_text: "", build: ["sha", "abc"]}
    expect S.semver_parse(build_fallback).text to be "1.2.3+sha.abc"
    set both_fallback to {major: 1, minor: 2, patch: 3, prerelease_text: "", prerelease: ["rc", 1], build_text: "", build: ["build", 5]}
    expect S.semver_parse(both_fallback).text to be "1.2.3-rc.1+build.5"
    set text_wins to {major: 1, minor: 2, patch: 3, prerelease_text: "alpha", prerelease: ["beta"], build_text: "sha.1", build: ["build.2"]}
    expect S.semver_parse(text_wins).text to be "1.2.3-alpha+sha.1"
end
test "semver_parse rejects non-text and non-number record list elements"
    import sys_semver_parse to S
    for each bad_prerelease_item in [nothing, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [bad_prerelease_item]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build_item in [nothing, yes, no, {label: "bad"}]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: [bad_build_item]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set null_text_fallback to {major: 1, minor: 2, patch: 3, prerelease_text: nothing, prerelease: ["beta"], build_text: nothing, build: ["sha"]}
    expect S.semver_parse(null_text_fallback).text to be "1.2.3-beta+sha"
end
test "semver_satisfies rejects prefix-only range versions"
    import sys_semver_parse to S
    for each prefix_range in ["v", "V", "=v", "v=", "^v", "~v", "~>v", ">=v", ">v", "<v", "<=v", "1.2.3 - v", "v - 2.0.0", "v v"]
        set rejected to no
        try
            S.semver_satisfies("1.2.3", prefix_range)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse("v1.2.3").text to be "1.2.3"
    expect S.semver_satisfies("1.2.3", ">=v1.2.3") to be yes
    expect S.semver_satisfies("1.2.3", "v1") to be yes
    expect S.semver_satisfies("1.2.3", "v*") to be yes
end
test "semver_parse rejects record metadata separator smuggling"
    import sys_semver_parse to S
    for each bad_prerelease in ["alpha+build", "alpha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: bad_prerelease})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_prerelease_text in ["alpha+build", "alpha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease_text: bad_prerelease_text})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    for each bad_build in ["sha+build", "sha+build.5"]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build_text: bad_build})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: "alpha-beta", build: "sha-abc"}).text to be "1.2.3-alpha-beta+sha-abc"
end
test "semver_parse rejects unsafe numeric record list identifiers"
    import sys_semver_parse to S
    for each bad_number in [-1, 1.5, 9007199254740992]
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [bad_number]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            S.semver_parse({major: 1, minor: 2, patch: 3, build: [bad_number]})
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set max_text to "9007199254740991"
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [1, 0], build: [2, 3]}).text to be "1.2.3-1.0+2.3"
    expect S.semver_parse({major: 1, minor: 2, patch: 3, prerelease: [9007199254740991], build: [9007199254740991]}).text to be "1.2.3-" + max_text + "+" + max_text
end
test "semver_satisfies handles safe integer range ceilings"
    import sys_semver_parse to S
    set max_text to "9007199254740991"
    expect S.semver_satisfies(max_text + ".0.0", "^" + max_text + ".0.0") to be yes
    expect S.semver_satisfies(max_text + "." + max_text + ".0", "^" + max_text + ".0.0") to be yes
    expect S.semver_satisfies(max_text + ".5.0", "<=" + max_text) to be yes
    expect S.semver_satisfies(max_text + ".5.0", "~" + max_text) to be yes
    expect S.semver_satisfies("1.0.0", "<=" + max_text) to be yes
    expect S.semver_satisfies(max_text + ".0.0", ">" + max_text) to be no
    expect S.semver_satisfies(max_text + ".0.0", ">" + max_text + "." + max_text) to be no
    expect S.semver_satisfies(max_text + "." + max_text + ".5", "<=" + max_text + "." + max_text) to be yes
    expect S.semver_satisfies("2.0.0", "<=" + max_text + "." + max_text) to be yes
    expect S.semver_satisfies("1." + max_text + ".5", "~1." + max_text) to be yes
    expect S.semver_satisfies("2.0.0", "~1." + max_text) to be no
    expect S.semver_satisfies("1.0.0", "<=1." + max_text) to be yes
    expect S.semver_satisfies("2.0.0", "<=1." + max_text) to be no
    expect S.semver_satisfies("0.0." + max_text, "^0.0." + max_text) to be yes
    expect S.semver_satisfies("0.1.0", "^0.0." + max_text) to be no
    expect S.semver_satisfies("1.0.0", "^0.0." + max_text) to be no
    expect S.semver_satisfies(max_text + "." + max_text + ".0", "1.0.0 - " + max_text) to be yes
    expect S.semver_satisfies("0.9.0", "1.0.0 - " + max_text) to be no
end
