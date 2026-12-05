test "crc32_checksum hashes the empty input to zero"
    import crypto_crc32_checksum to C
    expect C.crc32_checksum("") to be 0
    expect C.crc32_checksum([]) to be 0
end
test "crc32_checksum matches the IEEE reference for abc"
    import crypto_crc32_checksum to C
    expect C.crc32_checksum("abc") to be 891568578
    expect C.crc32_checksum([97, 98, 99]) to be 891568578
end
test "crc32_checksum matches the standard check value for 123456789"
    import crypto_crc32_checksum to C
    expect C.crc32_checksum("123456789") to be 3421780262
    expect C.crc32_hex("123456789") to be "cbf43926"
end
test "crc32_checksum hashes UTF-8 text as its encoded bytes"
    import crypto_crc32_checksum to C
    expect C.crc32_checksum("café") to be 2561491637
    expect C.crc32_checksum([99, 97, 102, 195, 169]) to be 2561491637
    expect C.crc32_hex("café") to be "98ad42b5"
end
test "crc32_hex returns eight lowercase hexadecimal digits"
    import crypto_crc32_checksum to C
    expect C.crc32_hex("") to be "00000000"
    expect C.crc32_hex("abc") to be "352441c2"
    expect C.crc32_hex("hello world") to be "0d4a1185"
    expect length(C.crc32_hex("a")) to be 8
end
test "crc32_hex matches the reference sentence vector"
    import crypto_crc32_checksum to C
    set phrase to "The quick brown fox jumps over the lazy dog"
    expect C.crc32_checksum(phrase) to be 1095738169
    expect C.crc32_hex(phrase) to be "414fa339"
end
test "crc32_checksum handles boundary byte values"
    import crypto_crc32_checksum to C
    expect C.crc32_hex([0]) to be "d202ef8d"
    expect C.crc32_hex([255]) to be "ff000000"
    expect C.crc32_hex([0, 0, 0, 0]) to be "2144df1c"
    expect C.crc32_hex([255, 255, 255, 255]) to be "ffffffff"
    expect C.crc32_hex([0, 255]) to be "6cdbfd72"
end
test "crc32_update with a zero seed equals a full checksum"
    import crypto_crc32_checksum to C
    expect C.crc32_update(0, "") to be 0
    expect C.crc32_update(0, "abc") to be C.crc32_checksum("abc")
    expect C.crc32_update(0, [97, 98, 99]) to be 891568578
end
test "crc32_update chains split chunks to the same checksum"
    import crypto_crc32_checksum to C
    set expected to C.crc32_checksum("hello world")
    set value to C.crc32_update(0, "hello ")
    set value to C.crc32_update(value, "world")
    expect value to be expected
    expect value to be 222957957
end
test "crc32_update matches one byte at a time"
    import crypto_crc32_checksum to C
    set message to "abcdefghij"
    set value to 0
    set index to 0
    while index < length(message)
        set value to C.crc32_update(value, text.slice(message, index, 1))
        set index to index + 1
    end
    expect value to be C.crc32_checksum(message)
end
test "crc32_update tolerates empty updates"
    import crypto_crc32_checksum to C
    set value to C.crc32_checksum("abc")
    expect C.crc32_update(value, "") to be value
    expect C.crc32_update(value, []) to be value
end
test "crc32_update accepts a nothing seed"
    import crypto_crc32_checksum to C
    expect C.crc32_update(nothing, "abc") to be C.crc32_checksum("abc")
    expect C.crc32_update(nothing, []) to be 0
end
test "crc32_checksum accepts an optional previous checksum"
    import crypto_crc32_checksum to C
    expect C.crc32_checksum("abc", 0) to be C.crc32_checksum("abc")
    expect C.crc32_checksum("world", C.crc32_checksum("hello ")) to be C.crc32_checksum("hello world")
end
test "crc32_update accepts a prior checksum from crc32_checksum"
    import crypto_crc32_checksum to C
    set prefix to C.crc32_checksum("The quick brown ")
    expect C.crc32_update(prefix, "fox") to be C.crc32_checksum("The quick brown fox")
end
test "crc32_verify accepts numbers, 0x hex, and decimal text"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("abc", 891568578) to be yes
    expect C.crc32_verify("abc", "0x352441c2") to be yes
    expect C.crc32_verify("abc", "0x352441C2") to be yes
    expect C.crc32_verify("abc", "891568578") to be yes
    expect C.crc32_verify("abc", " 891568578 ") to be yes
    expect C.crc32_verify("", "00000000") to be yes
end
test "crc32_verify treats eight-digit decimal text as decimal"
    import crypto_crc32_checksum to C
    expect C.crc32_checksum("g") to be 30677878
    expect C.crc32_verify("g", "30677878") to be yes
    expect C.crc32_verify("g", 30677878) to be yes
    expect C.crc32_verify("g", "0x01d41b76") to be yes
end
test "crc32_verify_hex accepts bare and prefixed hexadecimal"
    import crypto_crc32_checksum to C
    expect C.crc32_verify_hex("abc", "352441c2") to be yes
    expect C.crc32_verify_hex("abc", "352441C2") to be yes
    expect C.crc32_verify_hex("abc", "0x352441C2") to be yes
    expect C.crc32_verify_hex("abc", "0X352441c2") to be yes
    expect C.crc32_verify_hex("abc", 891568578) to be yes
    expect C.crc32_verify_hex("abc", "00000000") to be no
end
test "crc32_verify rejects empty, whitespace, and non-decimal text"
    import crypto_crc32_checksum to C
    for each bad in ["", "   ", "abc", "352441C2", "352441c2", "-1", "+1"]
        set caught to no
        try
            C.crc32_verify("abc", bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "crc32_verify_hex rejects malformed hexadecimal text"
    import crypto_crc32_checksum to C
    for each bad in ["", "   ", "0x", "0xzz", "gg", "123456789", {value: 1}]
        set caught to no
        try
            C.crc32_verify_hex("abc", bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "crc32_verify answers no for mismatches"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("abc", 891568579) to be no
    expect C.crc32_verify("abc", "00000000") to be no
    expect C.crc32_verify("abc", "891568579") to be no
    expect C.crc32_verify("abcd", "0x352441c2") to be no
end
test "crc32_verify checks boundary checksums"
    import crypto_crc32_checksum to C
    expect C.crc32_verify([255, 255, 255, 255], 4294967295) to be yes
    expect C.crc32_verify([255, 255, 255, 255], "0xffffffff") to be yes
    expect C.crc32_verify([], 0) to be yes
end
test "checksum functions reject data that is neither text nor a byte list"
    import crypto_crc32_checksum to C
    set caught to no
    try
        C.crc32_checksum(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_hex({value: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(0, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "byte lists reject negative, fractional, out-of-range, and non-number values"
    import crypto_crc32_checksum to C
    set caught to no
    try
        C.crc32_checksum([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_checksum([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_checksum([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_checksum(["a"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crc32_update rejects an invalid previous checksum"
    import crypto_crc32_checksum to C
    set caught to no
    try
        C.crc32_update(-1, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(4294967296, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(1.5, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update("0", "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crc32_verify rejects an invalid expected checksum"
    import crypto_crc32_checksum to C
    set caught to no
    try
        C.crc32_verify("abc", 4294967296)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_verify("abc", {value: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_verify("abc", "0xzz")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.crc32_verify("abc", "0x1") to be no
end
