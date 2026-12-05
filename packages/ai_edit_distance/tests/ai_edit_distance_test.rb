test "levenshtein returns the classic kitten and sitting distance"
    import ai_edit_distance to D
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.levenshtein("flaw", "lawn") to be 2
    expect D.levenshtein("gumbo", "gambol") to be 2
end

test "levenshtein is zero for identical text"
    import ai_edit_distance to D
    expect D.levenshtein("", "") to be 0
    expect D.levenshtein("same", "same") to be 0
    expect D.levenshtein("日本語", "日本語") to be 0
end

test "levenshtein handles empty and one-sided text"
    import ai_edit_distance to D
    expect D.levenshtein("", "abc") to be 3
    expect D.levenshtein("abc", "") to be 3
    expect D.levenshtein("", "日本語") to be 3
end

test "levenshtein counts insertions, deletions and substitutions"
    import ai_edit_distance to D
    expect D.levenshtein("abc", "ab") to be 1
    expect D.levenshtein("ab", "abc") to be 1
    expect D.levenshtein("abc", "axc") to be 1
    expect D.levenshtein("abc", "xyz") to be 3
end

test "levenshtein is symmetric and does not transpose for free"
    import ai_edit_distance to D
    expect D.levenshtein("ca", "ac") to be 2
    expect D.levenshtein("ca", "ac") to be D.levenshtein("ac", "ca")
    expect D.levenshtein("abcdef", "badcfe") to be 4
end

test "levenshtein supports Unicode code points"
    import ai_edit_distance to D
    expect D.levenshtein("日本", "日本語") to be 1
    expect D.levenshtein("café", "cafe") to be 1
end

test "damerau_levenshtein counts adjacent transpositions as one edit"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("ca", "ac") to be 1
    expect D.damerau_levenshtein("ab", "ba") to be 1
    expect D.damerau_levenshtein("abcd", "acbd") to be 1
end

test "damerau_levenshtein is unrestricted rather than OSA"
    import ai_edit_distance to D
    expect D.levenshtein("CA", "ABC") to be 3
    expect D.damerau_levenshtein("CA", "ABC") to be 2
end

test "damerau_levenshtein matches levenshtein without transpositions"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("kitten", "sitting") to be 3
    expect D.damerau_levenshtein("flaw", "lawn") to be 2
    expect D.damerau_levenshtein("", "abc") to be 3
    expect D.damerau_levenshtein("abc", "") to be 3
    expect D.damerau_levenshtein("same", "same") to be 0
end

test "damerau_levenshtein is symmetric"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("abcdef", "abcfde") to be D.damerau_levenshtein("abcfde", "abcdef")
    expect D.damerau_levenshtein("ca", "abc") to be D.damerau_levenshtein("abc", "ca")
end

test "damerau_levenshtein handles Unicode transpositions"
    import ai_edit_distance to D
    expect D.damerau_levenshtein("日本", "本日") to be 1
end

test "damerau_levenshtein handles long input within the step budget"
    import ai_edit_distance to D
    set aed_long_a to ""
    set aed_long_i to 0
    while aed_long_i < 30
        set aed_long_a to aed_long_a + "abcdefghij"
        set aed_long_i to aed_long_i + 1
    end
    set aed_long_b to ""
    set aed_long_i to 0
    while aed_long_i < 30
        set aed_long_b to aed_long_b + "badcfehgji"
        set aed_long_i to aed_long_i + 1
    end
    expect length(aed_long_a) to be 300
    expect D.damerau_levenshtein(aed_long_a, aed_long_b) to be 150
end

test "jaro_winkler scores identical text as one"
    import ai_edit_distance to D
    expect D.jaro_winkler("DIXON", "DIXON") to be 1
    expect D.jaro_winkler("", "") to be 1
    expect D.jaro_winkler("日本語", "日本語") to be 1
end

test "jaro_winkler scores classic reference pairs"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("DWAYNE", "DUANE") - 0.84) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("CRATE", "TRACE") - 0.7333333333333334) < 0.000000001 to be yes
end

test "jaro_winkler is zero for unrelated or one-sided text"
    import ai_edit_distance to D
    expect D.jaro_winkler("", "abc") to be 0
    expect D.jaro_winkler("abc", "") to be 0
    expect D.jaro_winkler("a", "b") to be 0
    expect D.jaro_winkler("CA", "ABC") to be 0
end

test "jaro_winkler is symmetric"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - D.jaro_winkler("MARHTA", "MARTHA")) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("DWAYNE", "DUANE") - D.jaro_winkler("DUANE", "DWAYNE")) < 0.000000001 to be yes
end

test "jaro_winkler caps the shared prefix at four characters"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("abcdefgh", "abcdefgX") - 0.95) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("prefixlong", "prefixXXXX") - 0.84) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("prefixlong", "prefixlong") - 1) < 0.000000001 to be yes
end

test "jaro_winkler skips the prefix boost at or below 0.7"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("ab", "ac") - 0.6666666666666666) < 0.000000001 to be yes
    expect math.abs(D.jaro_winkler("Friedrich Nietzsche", "Fran-Paul Sartre") - 0.45248538011695905) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("ab", "ac", "jaro_winkler") - 0.3333333333333333) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("Friedrich Nietzsche", "Fran-Paul Sartre", "jaro_winkler") - 0.547514619883041) < 0.000000001 to be yes
end

test "jaro_winkler floors odd transposition counts"
    import ai_edit_distance to D
    expect math.abs(D.jaro_winkler("abcdef", "abcfde") - 0.9611111111111111) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("abcdef", "abcfde", "jaro_winkler") - 0.0388888888888889) < 0.000000001 to be yes
end

test "hamming counts differing positions"
    import ai_edit_distance to D
    expect D.hamming("karolin", "kathrin") to be 3
    expect D.hamming("1011101", "1001001") to be 2
    expect D.hamming("abc", "abc") to be 0
    expect D.hamming("", "") to be 0
end

test "hamming supports Unicode text of equal length"
    import ai_edit_distance to D
    expect D.hamming("日本語", "日本人") to be 1
    expect D.hamming("café", "cafe") to be 1
end

test "hamming rejects text of different lengths"
    import ai_edit_distance to D
    set caught to no
    try
        D.hamming("abc", "ab")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalized_distance defaults to normalized levenshtein"
    import ai_edit_distance to D
    expect D.normalized_distance("same", "same") to be 0
    expect D.normalized_distance("", "") to be 0
    expect D.normalized_distance("", "abc") to be 1
    expect math.abs(D.normalized_distance("kitten", "sitting") - (3 / 7)) < 0.000000001 to be yes
end

test "normalized_distance accepts metric names"
    import ai_edit_distance to D
    expect D.normalized_distance("ca", "ac") to be 1
    expect math.abs(D.normalized_distance("ca", "ac", "levenshtein") - 1) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("ca", "ac", "damerau") - 0.5) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("karolin", "kathrin", "hamming") - (3 / 7)) < 0.000000001 to be yes
    expect math.abs(D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler") - 0.0388888888888889) < 0.000000001 to be yes
end

test "normalized_distance accepts documented metric aliases"
    import ai_edit_distance to D
    expect D.normalized_distance("ca", "ac", "edit") to be D.normalized_distance("ca", "ac", "levenshtein")
    expect D.normalized_distance("ca", "ac", "damerau_levenshtein") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("ca", "ac", "damerau-levenshtein") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("ca", "ac", "dl") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("MARTHA", "MARHTA", "jaro-winkler") to be D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler")
    expect D.normalized_distance("MARTHA", "MARHTA", "jaro") to be D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler")
end

test "normalized_distance aliases are case-insensitive"
    import ai_edit_distance to D
    expect D.normalized_distance("ca", "ac", "DAMERAU") to be D.normalized_distance("ca", "ac", "damerau")
    expect D.normalized_distance("ca", "ac", "Levenshtein") to be D.normalized_distance("ca", "ac", "levenshtein")
    expect D.normalized_distance("MARTHA", "MARHTA", "Jaro-Winkler") to be D.normalized_distance("MARTHA", "MARHTA", "jaro_winkler")
end

test "normalized_distance treats an explicit nothing metric as the default"
    import ai_edit_distance to D
    expect D.normalized_distance("kitten", "sitting", nothing) to be D.normalized_distance("kitten", "sitting")
    expect D.normalized_distance("", "", nothing) to be 0
    expect D.normalized_distance("", "abc", nothing) to be 1
end

test "normalized_distance handles empty text for every metric"
    import ai_edit_distance to D
    expect D.normalized_distance("", "", "levenshtein") to be 0
    expect D.normalized_distance("", "", "hamming") to be 0
    expect D.normalized_distance("", "", "damerau") to be 0
    expect D.normalized_distance("", "abc", "damerau") to be 1
    expect D.normalized_distance("abc", "", "damerau") to be 1
    expect D.normalized_distance("", "abc", "jaro_winkler") to be 1
    expect D.normalized_distance("abc", "", "jaro_winkler") to be 1
    expect D.normalized_distance("", "", "jaro_winkler") to be 0
end

test "normalized_distance rejects non-text text arguments"
    import ai_edit_distance to D
    set first_caught to no
    set second_caught to no
    try
        D.normalized_distance(1, "b")
    catch problem
        set first_caught to yes
    end
    try
        D.normalized_distance("a", nothing)
    catch problem
        set second_caught to yes
    end
    expect first_caught to be yes
    expect second_caught to be yes
end

test "normalized_distance rejects an unknown metric"
    import ai_edit_distance to D
    set caught to no
    try
        D.normalized_distance("a", "b", "soundex")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalized_distance rejects hamming on unequal lengths"
    import ai_edit_distance to D
    set caught to no
    try
        D.normalized_distance("abc", "ab", "hamming")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "all metrics reject non-text arguments"
    import ai_edit_distance to D
    set lev_caught to no
    set dl_caught to no
    set jw_caught to no
    set ham_caught to no
    set norm_caught to no
    try
        D.levenshtein(1, "a")
    catch problem
        set lev_caught to yes
    end
    try
        D.damerau_levenshtein("a", nothing)
    catch problem
        set dl_caught to yes
    end
    try
        D.jaro_winkler([], "a")
    catch problem
        set jw_caught to yes
    end
    try
        D.hamming("a", {x: 1})
    catch problem
        set ham_caught to yes
    end
    try
        D.normalized_distance("a", "b", 5)
    catch problem
        set norm_caught to yes
    end
    expect lev_caught to be yes
    expect dl_caught to be yes
    expect jw_caught to be yes
    expect ham_caught to be yes
    expect norm_caught to be yes
end

test "a failed call leaves the module usable"
    import ai_edit_distance to D
    set caught to no
    try
        D.hamming("abc", "ab")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect D.levenshtein("kitten", "sitting") to be 3
    expect D.damerau_levenshtein("ca", "ac") to be 1
    expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
    expect D.hamming("abc", "abd") to be 1
    expect D.normalized_distance("", "abc") to be 1
end
