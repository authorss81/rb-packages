test "crc32_bytes hashes the empty input to zero"
    import crypto_crc32 to C
    expect C.crc32_bytes("") to be 0
    expect C.crc32_bytes([]) to be 0
end
test "crc32_bytes matches the IEEE reference for abc"
    import crypto_crc32 to C
    expect C.crc32_bytes("abc") to be 891568578
    expect C.crc32_bytes([97, 98, 99]) to be 891568578
end
test "crc32_bytes matches the standard check value for 123456789"
    import crypto_crc32 to C
    expect C.crc32_bytes("123456789") to be 3421780262
end
test "crc32_bytes hashes UTF-8 text as its encoded bytes"
    import crypto_crc32 to C
    expect C.crc32_bytes("café") to be 2561491637
    expect C.crc32_bytes([99, 97, 102, 195, 169]) to be 2561491637
end
test "crc32_hex returns eight lowercase hexadecimal digits"
    import crypto_crc32 to C
    expect C.crc32_hex("") to be "00000000"
    expect C.crc32_hex("abc") to be "352441c2"
    expect C.crc32_hex("123456789") to be "cbf43926"
    expect C.crc32_hex("hello world") to be "0d4a1185"
end
test "crc32_hex and crc32_bytes agree for a long sentence"
    import crypto_crc32 to C
    set phrase to "The quick brown fox jumps over the lazy dog"
    expect C.crc32_bytes(phrase) to be 1095738169
    expect C.crc32_hex(phrase) to be "414fa339"
end
test "adler32 hashes the empty input to one"
    import crypto_crc32 to C
    expect C.adler32("") to be 1
    expect C.adler32([]) to be 1
end
test "adler32 matches the reference values"
    import crypto_crc32 to C
    expect C.adler32("abc") to be 38600999
    expect C.adler32([97, 98, 99]) to be 38600999
    expect C.adler32("123456789") to be 152961502
    expect C.adler32("hello world") to be 436929629
end
test "fnv1a_64 returns the offset basis for empty input"
    import crypto_crc32 to C
    expect decimal.to_text(C.fnv1a_64("")) to be "14695981039346656037"
    expect C.fnv1a_64_hex("") to be "cbf29ce484222325"
end
test "fnv1a_64 matches the reference values exactly"
    import crypto_crc32 to C
    expect decimal.to_text(C.fnv1a_64("abc")) to be "16654208175385433931"
    expect decimal.to_text(C.fnv1a_64("123456789")) to be "492395637191921148"
    expect decimal.to_text(C.fnv1a_64("hello world")) to be "8618312879776256743"
    expect C.fnv1a_64_hex("abc") to be "e71fa2190541574b"
    expect C.fnv1a_64_hex("123456789") to be "06d5573923c6cdfc"
end
test "fnv1a_64 hashes byte lists and UTF-8 text identically"
    import crypto_crc32 to C
    expect decimal.to_text(C.fnv1a_64([97, 98, 99])) to be decimal.to_text(C.fnv1a_64("abc"))
    expect C.fnv1a_64_hex("café") to be "48e8823acfa40d89"
    expect C.fnv1a_64_hex([99, 97, 102, 195, 169]) to be "48e8823acfa40d89"
end
test "fnv1a_64_hex is always sixteen lowercase digits"
    import crypto_crc32 to C
    set digest to C.fnv1a_64_hex("a")
    expect length(digest) to be 16
    expect digest to be "af63dc4c8601ec8c"
end
test "verify_checksum defaults to crc32"
    import crypto_crc32 to C
    expect C.verify_checksum("abc", 891568578) to be yes
    expect C.verify_checksum("abc", "352441c2") to be yes
    expect C.verify_checksum("abc", "0x352441C2") to be yes
    expect C.verify_checksum("abc", 0) to be no
    expect C.verify_checksum("abc", "00000000") to be no
end
test "verify_checksum accepts decimal text for crc32"
    import crypto_crc32 to C
    expect C.verify_checksum("abc", "891568578") to be yes
    expect C.verify_checksum("abc", "891568579") to be no
end
test "verify_checksum verifies adler32"
    import crypto_crc32 to C
    expect C.verify_checksum("abc", 38600999, "adler32") to be yes
    expect C.verify_checksum("abc", "024d0127", "adler") to be yes
    expect C.verify_checksum("abc", 1, "adler32") to be no
    expect C.verify_checksum("", 1, "adler32") to be yes
end
test "verify_checksum verifies fnv1a_64 from decimal and hexadecimal"
    import crypto_crc32 to C
    expect C.verify_checksum("abc", "16654208175385433931", "fnv1a_64") to be yes
    expect C.verify_checksum("abc", "e71fa2190541574b", "fnv1a_64") to be yes
    expect C.verify_checksum("abc", "0xE71FA2190541574B", "fnv") to be yes
    expect C.verify_checksum("abc", "16654208175385433932", "fnv1a") to be no
end
test "verify_checksum accepts a decimal expectation for fnv1a_64"
    import crypto_crc32 to C
    expect C.verify_checksum("abc", C.fnv1a_64("abc"), "fnv1a_64") to be yes
end
test "verify_checksum rejects an unknown algorithm"
    import crypto_crc32 to C
    set caught to no
    try
        C.verify_checksum("abc", 0, "sha999")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "checksum functions reject data that is neither text nor a byte list"
    import crypto_crc32 to C
    set caught to no
    try
        C.crc32_bytes(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.adler32({value: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.fnv1a_64(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "byte lists reject negative, fractional, and out-of-range values"
    import crypto_crc32 to C
    set caught to no
    try
        C.crc32_bytes([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.adler32([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.fnv1a_64([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_bytes(["a"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "checksum functions accept boundary byte values"
    import crypto_crc32 to C
    expect C.crc32_hex([0, 255]) to be "6cdbfd72"
    expect C.adler32([0, 255]) to be 16843008
    expect C.fnv1a_64_hex([0, 255]) to be "0831c907b4ea2b60"
end
test "verify_checksum rejects an out-of-range numeric expectation"
    import crypto_crc32 to C
    set caught to no
    try
        C.verify_checksum("abc", 4294967296)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
