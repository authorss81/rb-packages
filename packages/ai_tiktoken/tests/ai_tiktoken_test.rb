test "split_pattern uses the tiktoken pre-tokenization pattern"
    import ai_tiktoken to T
    expect T.split_pattern("hello world") to be ["hello", " world"]
    expect T.split_pattern("don't stop") to be ["don", "'t", " stop"]
    expect T.split_pattern("abc123!?") to be ["abc", "123", "!?"]
    expect T.split_pattern("日本語 test") to be ["日本語", " test"]
end

test "split_pattern supports literal and whitespace delimiters"
    import ai_tiktoken to T
    expect T.split_pattern("a,b,c", ",") to be ["a", "b", "c"]
    expect T.split_pattern("a,b,,c", ",") to be ["a", "b", "", "c"]
    expect T.split_pattern("  a  b  ", "\\s+") to be ["a", "b"]
    expect T.split_pattern(" a  b ", "[ ]+") to be ["a", "b"]
    expect T.split_pattern("", "\\s+") to be []
    expect T.split_pattern("ab", "") to be ["a", "b"]
end

test "split_pattern supports explicit match and split modes"
    import ai_tiktoken to T
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "match"}) to be ["1", "22", "333"]
    expect T.split_pattern("a1b22c333", "[0-9]+", {mode: "split"}) to be ["a", "b", "c"]
    expect T.split_pattern("a1b2", ["[0-9]+", "[a-z]+"], {mode: "match"}) to be ["a", "1", "b", "2"]
    expect T.split_pattern("hello world", {mode: "match"}) to be ["hello", " world"]
end

test "encode_bpe applies the lowest ranked merge repeatedly"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
    set merges to [["a", "b"], ["b", "c"], ["ab", "c"]]
    expect T.encode_bpe("abc", vocab, merges) to be [5]
    expect T.encode_bpe("ab", vocab, merges) to be [3]
    expect T.encode_bpe("cab", vocab, merges) to be [2, 3]
    expect T.encode_bpe("abcabc", vocab, merges) to be [5, 5]
    expect T.decode_bpe([5, 5], vocab) to be "abcabc"
    expect T.count_tokens("abcabc", vocab, merges) to be 2
end

test "encode_bpe can merge a newly formed lower ranked pair"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, c: 2, ab: 3, abc: 5}
    set merges to [["ab", "c"], ["a", "b"]]
    expect T.encode_bpe("abc", vocab, merges) to be [5]
    expect T.decode_bpe([5], vocab) to be "abc"
end

test "encode_bpe accepts merge pairs strings records and lists"
    import ai_tiktoken to T
    set vocab to ["a", "b", "c", "ab", "bc", "abc"]
    expect T.encode_bpe("abc", vocab, [["a", "b"], ["b", "c"], ["ab", "c"]]) to be [5]
    expect T.encode_bpe("abc", vocab, ["a b", "b c", "ab c"]) to be [5]
    set record_merges to collections.namedtuple(["a b", "b c", "ab c"], [0, 1, 2])
    expect T.encode_bpe("abc", vocab, record_merges) to be [5]
    expect T.encode_bpe("abc", vocab, [{first: "a", second: "b"}, {first: "b", second: "c"}, {first: "ab", second: "c"}]) to be [5]
end

test "encode_bpe and decode_bpe accept several vocabulary shapes"
    import ai_tiktoken to T
    set merges to [["a", "b"], ["b", "c"], ["ab", "c"]]
    set text_vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
    set id_vocab to collections.namedtuple(["0", "1", "2", "3", "4", "5"], ["a", "b", "c", "ab", "bc", "abc"])
    set list_vocab to ["a", "b", "c", "ab", "bc", "abc"]
    set entry_vocab to [{token: "a", id: 0}, {token: "b", id: 1}, {token: "c", id: 2}, {token: "ab", id: 3}, {token: "bc", id: 4}, {token: "abc", id: 5}]
    set pair_vocab to [["a", 0], ["b", 1], ["c", 2], ["ab", 3], ["bc", 4], ["abc", 5]]
    set text_id_vocab to collections.namedtuple(["a", "b", "c", "ab", "bc", "abc"], ["0", "1", "2", "3", "4", "5"])
    expect T.encode_bpe("abc", text_vocab, merges) to be [5]
    expect T.encode_bpe("abc", id_vocab, merges) to be [5]
    expect T.encode_bpe("abc", list_vocab, merges) to be [5]
    expect T.encode_bpe("abc", entry_vocab, merges) to be [5]
    expect T.encode_bpe("abc", pair_vocab, merges) to be [5]
    expect T.encode_bpe("abc", text_id_vocab, merges) to be [5]
    expect T.decode_bpe([5], id_vocab) to be "abc"
    expect T.decode_bpe([5], list_vocab) to be "abc"
    expect T.decode_bpe([5], entry_vocab) to be "abc"
    expect T.decode_bpe([5], pair_vocab) to be "abc"
    expect T.decode_bpe([5], text_id_vocab) to be "abc"
end

test "decode_bpe accepts token text as well as token ids"
    import ai_tiktoken to T
    set vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
    expect T.decode_bpe(["abc"], vocab) to be "abc"
    expect T.decode_bpe(["a", "bc"], vocab) to be "abc"
    expect T.decode_bpe([5, "abc"], vocab) to be "abcabc"
end

test "the default vocabulary is byte level and reversible"
    import ai_tiktoken to T
    expect T.encode_bpe("hello") to be [104, 101, 108, 108, 111]
    expect T.decode_bpe([104, 101, 108, 108, 111]) to be "hello"
    expect T.count_tokens("hello") to be 5
    expect T.encode_bpe("") to be []
    expect T.decode_bpe([]) to be ""
    expect T.decode_bpe(["hello"]) to be "hello"
end

test "byte level round trips preserve Unicode and whitespace"
    import ai_tiktoken to T
    expect T.decode_bpe(T.encode_bpe("héllo")) to be "héllo"
    expect T.decode_bpe(T.encode_bpe("日本語")) to be "日本語"
    expect T.decode_bpe(T.encode_bpe("line\nbreak")) to be "line\nbreak"
    expect T.decode_bpe(T.encode_bpe("emoji 😀")) to be "emoji 😀"
    expect T.count_tokens("日本語") to be length(bytes.from_text("日本語"))
end

test "encode_bpe honors split and pattern options"
    import ai_tiktoken to T
    set vocab to collections.namedtuple(["a", "b", " ", "a ", "a b"], [0, 1, 2, 3, 4])
    set merges to [["a", " "], ["a ", "b"]]
    expect T.encode_bpe("a b", vocab, merges, {split: no}) to be [4]
    expect T.encode_bpe("a b", vocab, merges) to be [0, 2, 1]
    expect T.split_pattern("a b", "\\s+") to be ["a", "b"]
end

test "count_tokens accepts an existing token list"
    import ai_tiktoken to T
    expect T.count_tokens([1, 2, 3, 4]) to be 4
    expect T.count_tokens([]) to be 0
end

test "invalid vocabularies merges and tokens raise catchable errors"
    import ai_tiktoken to T
    set unknown_token to no
    set unknown_id to no
    set bad_vocab to no
    set bad_merges to no
    set bad_pair to no
    set bad_pattern to no
    set bad_text to no
    set bad_token to no
    try
        T.encode_bpe("b", {a: 0}, [])
    catch problem
        set unknown_token to yes
    end
    try
        T.decode_bpe([9], {a: 0})
    catch problem
        set unknown_id to yes
    end
    try
        T.encode_bpe("a", 5, [])
    catch problem
        set bad_vocab to yes
    end
    try
        T.encode_bpe("a", {a: 0}, 5)
    catch problem
        set bad_merges to yes
    end
    try
        T.encode_bpe("a", {a: 0}, [["a"]])
    catch problem
        set bad_pair to yes
    end
    try
        T.split_pattern("abc", "[")
    catch problem
        set bad_pattern to yes
    end
    try
        T.split_pattern(5)
    catch problem
        set bad_text to yes
    end
    try
        T.decode_bpe([yes], {a: 0})
    catch problem
        set bad_token to yes
    end
    expect unknown_token to be yes
    expect unknown_id to be yes
    expect bad_vocab to be yes
    expect bad_merges to be yes
    expect bad_pair to be yes
    expect bad_pattern to be yes
    expect bad_text to be yes
    expect bad_token to be yes
end

test "a failed call leaves the module usable"
    import ai_tiktoken to T
    set caught to no
    try
        T.encode_bpe("b", {a: 0}, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect T.encode_bpe("hello") to be [104, 101, 108, 108, 111]
    expect T.split_pattern("hello world") to be ["hello", " world"]
    set vocab to {a: 0, b: 1, ab: 2}
    expect T.encode_bpe("ab", vocab, [["a", "b"]]) to be [2]
end

test "split_pattern follows GPT-2 whitespace splitting"
    import ai_tiktoken to T
    expect T.split_pattern("a   b") to be ["a", "  ", " b"]
    expect T.split_pattern("a\n\nb") to be ["a", "\n", "\n", "b"]
    expect T.split_pattern("  leading") to be [" ", " leading"]
    expect T.split_pattern("trailing   ") to be ["trailing", "   "]
    expect T.split_pattern("   ") to be ["   "]
    expect T.split_pattern("a \n\t b") to be ["a", " \n\t", " b"]
    expect T.split_pattern("a  \tb") to be ["a", "  ", "\t", "b"]
    expect T.split_pattern("a  's") to be ["a", " ", " '", "s"]
    expect T.split_pattern("a   't") to be ["a", "  ", " '", "t"]
    set vocab to collections.namedtuple(["a", " ", "b", "  ", " b"], [0, 1, 2, 3, 4])
    set merges to [[" ", " "], [" ", "b"]]
    expect T.encode_bpe("a   b", vocab, merges) to be [0, 3, 4]
end

test "decode_bpe replaces incomplete and invalid UTF-8"
    import ai_tiktoken to T
    expect T.decode_bpe([195]) to be "\uFFFD"
    expect T.decode_bpe([240, 159, 152]) to be "\uFFFD"
    expect T.decode_bpe([226, 130]) to be "\uFFFD"
    expect T.decode_bpe([195, 169]) to be "é"
    expect T.decode_bpe([226, 130, 172]) to be "€"
    expect T.decode_bpe([240, 159, 152, 128]) to be "😀"
    expect T.decode_bpe([195, 169, 128]) to be "é\uFFFD"
    expect T.decode_bpe([195, 195, 169]) to be "\uFFFDé"
    expect T.decode_bpe([255]) to be "\uFFFD"
    expect T.decode_bpe([128]) to be "\uFFFD"
end

test "duplicate and empty tokens keep the last mapping"
    import ai_tiktoken to T
    set vocab to ["", "a", "a", "b"]
    expect T.encode_bpe("a", vocab, [], {split: no, byte_level: no}) to be [2]
    expect T.decode_bpe([2], vocab) to be "a"
    expect T.decode_bpe([0], vocab) to be ""
    set merge_vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4}
    set duplicate_merges to [["a", "b"], ["b", "c"], ["a", "b"]]
    expect T.encode_bpe("abc", merge_vocab, duplicate_merges, {split: no}) to be [3, 2]
end

test "large vocabularies and merge tables build without quadratic maps"
    import ai_tiktoken to T
    set size to 10000
    set vocab to []
    set merges to []
    set i to 0
    while i < size
        append("vocab", "token" + to_text(i))
        if i > 0 then
            append("merges", ["token" + to_text(i - 1), "token" + to_text(i)])
        end
        set i to i + 1
    end
    expect T.encode_bpe("", vocab, merges) to be []
    expect T.count_tokens("", vocab, merges) to be 0
    expect T.decode_bpe([size - 1], vocab) to be "token" + to_text(size - 1)
end
