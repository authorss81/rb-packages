test "parse_semver reads plain releases"
    import sys_semver
    set release to sys_semver.parse_semver("1.2.3")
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
    expect sys_semver.parse_semver("0.0.0").text to be "0.0.0"
    expect sys_semver.parse_semver("10.20.30").text to be "10.20.30"
end

test "parse_semver reads prerelease and build metadata"
    import sys_semver
    set preview to sys_semver.parse_semver("1.0.0-alpha.1+build.5")
    expect preview.major to be 1
    expect preview.minor to be 0
    expect preview.patch to be 0
    expect preview.prerelease to be ["alpha", "1"]
    expect preview.prerelease_ids to be ["alpha", 1]
    expect preview.prerelease_text to be "alpha.1"
    expect preview.build to be ["build", "5"]
    expect preview.build_text to be "build.5"
    expect preview.text to be "1.0.0-alpha.1+build.5"
    expect sys_semver.parse_semver("2.0.0-rc.1").prerelease to be ["rc", "1"]
    expect sys_semver.parse_semver("2.0.0+build.007").build to be ["build", "007"]
    expect sys_semver.parse_semver("2.0.0-alpha-1").prerelease to be ["alpha-1"]
    expect sys_semver.parse_semver("2.0.0-alpha.0.3.7").prerelease_ids to be ["alpha", 0, 3, 7]
end

test "parse_semver accepts conventional prefixes and whitespace"
    import sys_semver
    expect sys_semver.parse_semver("v1.2.3").text to be "1.2.3"
    expect sys_semver.parse_semver("V1.2.3").text to be "1.2.3"
    expect sys_semver.parse_semver("=1.2.3").text to be "1.2.3"
    expect sys_semver.parse_semver("v=1.2.3").text to be "1.2.3"
    expect sys_semver.parse_semver("  1.2.3  ").text to be "1.2.3"
    expect sys_semver.parse_semver(" v1.2.3-beta ").text to be "1.2.3-beta"
end

test "parse_semver normalizes and validates version records"
    import sys_semver
    set source to sys_semver.parse_semver("1.2.3-alpha.1+build.5")
    set copy to sys_semver.parse_semver(source)
    expect copy.text to be "1.2.3-alpha.1+build.5"
    expect copy.prerelease to be ["alpha", "1"]
    set loose to {major: 1, minor: 2, patch: 3, prerelease: ["beta", 2], build: ["x", "1"]}
    expect sys_semver.parse_semver(loose).text to be "1.2.3-beta.2+x.1"
    set malformed to {major: 1, minor: 2}
    set rejected to no
    try
        sys_semver.parse_semver(malformed)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "parse_semver rejects malformed versions"
    import sys_semver
    set rejected to no
    try
        sys_semver.parse_semver("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3.4")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("01.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.02.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.03")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3-01")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3-alpha..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3-")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3+")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3+build..1")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3+build+2")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3-alpha_beta")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver("1.2.3+bad_thing")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver(123)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.parse_semver(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "compare_semver orders core components"
    import sys_semver
    expect sys_semver.compare_semver("1.0.0", "2.0.0") to be -1
    expect sys_semver.compare_semver("2.0.0", "1.0.0") to be 1
    expect sys_semver.compare_semver("1.0.0", "1.1.0") to be -1
    expect sys_semver.compare_semver("1.1.0", "1.0.9") to be 1
    expect sys_semver.compare_semver("1.0.0", "1.0.1") to be -1
    expect sys_semver.compare_semver("1.10.0", "1.9.9") to be 1
    expect sys_semver.compare_semver("1.2.3", "1.2.3") to be 0
    expect sys_semver.compare_semver("v1.2.3", "1.2.3") to be 0
    expect sys_semver.compare_semver("1.2.3+build.1", "1.2.3+build.2") to be 0
end

test "compare_semver follows prerelease precedence"
    import sys_semver
    expect sys_semver.compare_semver("1.0.0-alpha", "1.0.0") to be -1
    expect sys_semver.compare_semver("1.0.0", "1.0.0-alpha") to be 1
    expect sys_semver.compare_semver("1.0.0-alpha", "1.0.0-alpha.1") to be -1
    expect sys_semver.compare_semver("1.0.0-alpha.1", "1.0.0-alpha.beta") to be -1
    expect sys_semver.compare_semver("1.0.0-alpha.beta", "1.0.0-beta") to be -1
    expect sys_semver.compare_semver("1.0.0-beta", "1.0.0-beta.2") to be -1
    expect sys_semver.compare_semver("1.0.0-beta.2", "1.0.0-beta.11") to be -1
    expect sys_semver.compare_semver("1.0.0-beta.11", "1.0.0-rc.1") to be -1
    expect sys_semver.compare_semver("1.0.0-rc.1", "1.0.0") to be -1
    expect sys_semver.compare_semver("1.0.0-1", "1.0.0-alpha") to be -1
    expect sys_semver.compare_semver("1.0.0-2", "1.0.0-10") to be -1
    expect sys_semver.compare_semver("1.0.0-Alpha", "1.0.0-beta") to be -1
    expect sys_semver.compare_semver("1.0.0-alpha.2", "1.0.0-alpha.2") to be 0
end

test "compare_semver accepts parsed records"
    import sys_semver
    set lower to sys_semver.parse_semver("1.2.3")
    set higher to sys_semver.parse_semver("1.2.4")
    expect sys_semver.compare_semver(lower, higher) to be -1
    expect sys_semver.compare_semver(higher, lower) to be 1
    expect sys_semver.compare_semver(lower, lower) to be 0
end

test "is_semver_compatible applies caret ranges"
    import sys_semver
    expect sys_semver.is_semver_compatible("1.2.3", "1.2.3") to be yes
    expect sys_semver.is_semver_compatible("1.2.3", "1.9.0") to be yes
    expect sys_semver.is_semver_compatible("1.2.3", "1.2.2") to be no
    expect sys_semver.is_semver_compatible("1.2.3", "2.0.0") to be no
    expect sys_semver.is_semver_compatible("^1.2.3", "1.5.0") to be yes
    expect sys_semver.is_semver_compatible("^1.2.3", "2.0.0") to be no
    expect sys_semver.is_semver_compatible("0.2.3", "0.2.9") to be yes
    expect sys_semver.is_semver_compatible("0.2.3", "0.3.0") to be no
    expect sys_semver.is_semver_compatible("0.0.3", "0.0.3") to be yes
    expect sys_semver.is_semver_compatible("0.0.3", "0.0.4") to be no
    expect sys_semver.is_semver_compatible("1.2.3-alpha", "1.2.3-beta") to be yes
end

test "is_semver_compatible supports tilde exact major and wildcard modes"
    import sys_semver
    expect sys_semver.is_semver_compatible("~1.2.3", "1.2.9") to be yes
    expect sys_semver.is_semver_compatible("~1.2.3", "1.3.0") to be no
    expect sys_semver.is_semver_compatible("~1.2.3", "1.2.2") to be no
    expect sys_semver.is_semver_compatible("=1.2.3", "1.2.3") to be yes
    expect sys_semver.is_semver_compatible("=1.2.3", "1.2.4") to be no
    expect sys_semver.is_semver_compatible("1.2.3", "1.2.0", "exact") to be no
    expect sys_semver.is_semver_compatible("1.2.3", "1.0.0", "major") to be yes
    expect sys_semver.is_semver_compatible("1.2.3", "2.0.0", "major") to be no
    expect sys_semver.is_semver_compatible("1.2.3", "1.2.0", "minor") to be yes
    expect sys_semver.is_semver_compatible("1.2.3", "1.3.0", "minor") to be no
    expect sys_semver.is_semver_compatible("*", "9.9.9") to be yes
    expect sys_semver.is_semver_compatible("x", "0.0.1") to be yes
end

test "is_semver_compatible rejects bad input"
    import sys_semver
    set rejected to no
    try
        sys_semver.is_semver_compatible("1.2.3", "1.2.4", "nonsense")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.is_semver_compatible("not-a-version", "1.2.3")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.is_semver_compatible("1.2.3", "not-a-version")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.is_semver_compatible("*", "bad")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.is_semver_compatible("1.2.3", "1.2.4", 3)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "bump_semver increments requested components"
    import sys_semver
    expect sys_semver.bump_semver("1.2.3", "major") to be "2.0.0"
    expect sys_semver.bump_semver("1.2.3", "minor") to be "1.3.0"
    expect sys_semver.bump_semver("1.2.3", "patch") to be "1.2.4"
    expect sys_semver.bump_semver("0.0.0", "patch") to be "0.0.1"
    expect sys_semver.bump_semver("0.9.9", "minor") to be "0.10.0"
    expect sys_semver.bump_semver("9.9.9", "major") to be "10.0.0"
    expect sys_semver.bump_semver("1.2.3", "breaking") to be "2.0.0"
    expect sys_semver.bump_semver("1.2.3", "FEATURE") to be "1.3.0"
    expect sys_semver.bump_semver(" 1.2.3 ", " Fix ") to be "1.2.4"
end

test "bump_semver clears prerelease and build metadata"
    import sys_semver
    expect sys_semver.bump_semver("1.2.3-alpha.1+build.5", "patch") to be "1.2.4"
    expect sys_semver.bump_semver("1.2.3-alpha.1+build.5", "minor") to be "1.3.0"
    expect sys_semver.bump_semver("1.2.3-alpha.1+build.5", "major") to be "2.0.0"
    expect sys_semver.bump_semver("1.2.3-alpha.1+build.5", "release") to be "1.2.3"
    set parsed to sys_semver.parse_semver("2.3.4+meta")
    expect sys_semver.bump_semver(parsed, "patch") to be "2.3.5"
end

test "bump_semver rejects invalid input"
    import sys_semver
    set rejected to no
    try
        sys_semver.bump_semver("1.2.3", "nonsense")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.bump_semver("1.2.3", 4)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.bump_semver("bad", "patch")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_semver.bump_semver({major: 1, minor: 2, patch: -1}, "patch")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
