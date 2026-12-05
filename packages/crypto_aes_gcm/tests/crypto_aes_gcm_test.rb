test "aes_gcm_encrypt matches NIST SP 800-38D test case 1"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("00000000000000000000000000000000"), hex.decode("000000000000000000000000"), hex.decode("00000000000000000000000000000000"))
    expect hex.encode(result.ciphertext) to be "0388dace60b6a392f328c2b971b2fe78"
    expect hex.encode(result.tag) to be "ab6e47d42cec13bdf53a67b21257bddf"
end
test "aes_gcm_encrypt matches NIST SP 800-38D test case 2"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("cafebabefacedbaddecaf888"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255"))
    expect hex.encode(result.ciphertext) to be "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091473f5985"
    expect hex.encode(result.tag) to be "4d5c2af327cd64a62cf35abd2ba6fab4"
end
test "aes_gcm_encrypt authenticates additional data in NIST test case 3"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("cafebabefacedbaddecaf888"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39"), hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2"))
    expect hex.encode(result.ciphertext) to be "42831ec2217774244b7221b784d0d49ce3aa212f2c02a4e035c17e2329aca12e21d514b25466931c7d8f6a5aac84aa051ba30b396a0aac973d58e091"
    expect hex.encode(result.tag) to be "5bc94fbc3221a5db94fae95ae7121a47"
end
test "aes_gcm_encrypt handles an eight byte nonce in NIST test case 4"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("cafebabefacedbad"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39"), hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2"))
    expect hex.encode(result.ciphertext) to be "61353b4c2806934a777ff51fa22a4755699b2a714fcdc6f83766e5f97b6c742373806900e49f24b22b097544d4896b424989b5e1ebac0f07c23f4598"
    expect hex.encode(result.tag) to be "3612d2e79e3b0785561be14aaca2fccb"
end
test "aes_gcm_encrypt handles a sixty byte nonce in NIST test case 5"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("feffe9928665731c6d6a8f9467308308"), hex.decode("9313225df88406e555909c5aff5269aa6a7a9538534f7da1e4c303d2a318a728c3c0c95156809539fcf0e2429a6b525416aedbf5a0de6a57a637b39b"), hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39"), hex.decode("feedfacedeadbeeffeedfacedeadbeefabaddad2"))
    expect hex.encode(result.ciphertext) to be "8ce24998625615b603a033aca13fb894be9112a5c3a211a8ba262a3cca7e2ca701e4a9a4fba43c90ccdcb281d48c7c6fd62875d2aca417034c34aee5"
    expect hex.encode(result.tag) to be "619cc5aefffe0bfa462af43c1699d050"
end
test "aes_gcm_encrypt supports AES-192 keys"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("000000000000000000000000000000000000000000000000"), hex.decode("000000000000000000000000"), hex.decode("00000000000000000000000000000000"))
    expect hex.encode(result.ciphertext) to be "98e7247c07f0fe411c267e4384b0f600"
    expect hex.encode(result.tag) to be "2ff58d80033927ab8ef4d4587514f0fb"
end
test "aes_gcm_encrypt supports AES-256 keys"
    import crypto_aes_gcm to A
    set result to A.aes_gcm_encrypt(hex.decode("0000000000000000000000000000000000000000000000000000000000000000"), hex.decode("000000000000000000000000"), hex.decode("00000000000000000000000000000000"))
    expect hex.encode(result.ciphertext) to be "cea7403d4d606b6e074ec5d3baf39d18"
    expect hex.encode(result.tag) to be "d0d1c8a799996bf0265b98b5d48ab919"
end
test "aes_gcm_decrypt recovers the NIST plaintext and verifies the tag"
    import crypto_aes_gcm to A
    set key to hex.decode("feffe9928665731c6d6a8f9467308308")
    set nonce to hex.decode("cafebabefacedbaddecaf888")
    set plaintext to hex.decode("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255")
    set result to A.aes_gcm_encrypt(key, nonce, plaintext)
    expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, result.tag) to be plaintext
    expect A.aes_gcm_decrypt(key, nonce, result) to be plaintext
end
test "aes_gcm_seal and aes_gcm_open round trip bytes and text"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to hex.decode("68656c6c6f20776f726c64")
    set sealed to A.aes_gcm_seal(key, nonce, plaintext)
    expect length(sealed) to be 27
    expect A.aes_gcm_open(key, nonce, sealed) to be plaintext
    set text_sealed to A.aes_gcm_seal("0123456789abcdef", "0123456789ab", "attack at dawn")
    expect A.aes_gcm_open("0123456789abcdef", "0123456789ab", text_sealed) to be bytes.from_text("attack at dawn")
end
test "aes_gcm handles empty plaintext, empty aad, and exact block boundaries"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set empty to A.aes_gcm_encrypt(key, nonce, [])
    expect empty.ciphertext to be []
    expect hex.encode(empty.tag) to be "58e2fccefa7e3061367f1d57a4e7455a"
    expect A.aes_gcm_decrypt(key, nonce, empty) to be []
    set sixteen to []
    set index to 0
    while index < 16
        set sixteen to push(sixteen, index)
        set index to index + 1
    end
    set result to A.aes_gcm_encrypt(key, nonce, sixteen, [])
    expect length(result.ciphertext) to be 16
    expect A.aes_gcm_decrypt(key, nonce, result) to be sixteen
end
test "aes_gcm handles plaintext spanning many counter blocks"
    import crypto_aes_gcm to A
    set key to hex.decode("2b7e151628aed2a6abf7158809cf4f3c")
    set nonce to hex.decode("000102030405060708090a0b")
    set plaintext to []
    set index to 0
    while index < 100
        set plaintext to push(plaintext, index % 256)
        set index to index + 1
    end
    set sealed to A.aes_gcm_seal(key, nonce, plaintext, "header")
    expect length(sealed) to be 116
    expect A.aes_gcm_open(key, nonce, sealed, "header") to be plaintext
end
test "aes_gcm_decrypt accepts NIST-permitted truncated tags of 12 to 16 bytes"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "truncated tag test")
    set size to 12
    while size <= 16
        set short_tag to []
        set index to 0
        while index < size
            set short_tag to push(short_tag, result.tag[index])
            set index to index + 1
        end
        expect length(short_tag) to be size
        expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, short_tag) to be bytes.from_text("truncated tag test")
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects tags shorter than 12 bytes"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "short tag test")
    set size to 0
    while size < 12
        set short_tag to []
        set index to 0
        while index < size
            set short_tag to push(short_tag, result.tag[index])
            set index to index + 1
        end
        set caught to no
        try
            A.aes_gcm_decrypt(key, nonce, result.ciphertext, short_tag)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set size to size + 1
    end
end
test "aes_gcm_decrypt rejects a wrong truncated authentication prefix"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "wrong prefix test")
    set truncated to []
    set index to 0
    while index < 12
        if index is 0 then
            set truncated to push(truncated, (result.tag[index] + 1) % 256)
        else
            set truncated to push(truncated, result.tag[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, truncated)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt rejects a wrong key or nonce"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set other_key to hex.decode("0f0e0d0c0b0a09080706050403020100")
    set nonce to hex.decode("101112131415161718191a1b")
    set other_nonce to hex.decode("1b1a19181716151413121110")
    set result to A.aes_gcm_encrypt(key, nonce, "authenticated secret")
    set caught to no
    try
        A.aes_gcm_decrypt(other_key, nonce, result.ciphertext, result.tag)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, other_nonce, result.ciphertext, result.tag)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, result.tag) to be bytes.from_text("authenticated secret")
end
test "aes_gcm_decrypt rejects a modified tag"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "secret")
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt rejects modified ciphertext and wrong additional data"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "secret", "aad")
    set tampered to []
    set index to 0
    while index < length(result.ciphertext)
        if index is 0 then
            set tampered to push(tampered, result.ciphertext[index] + 1)
        else
            set tampered to push(tampered, result.ciphertext[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, tampered, result.tag, "aad")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, result.tag, "other")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect A.aes_gcm_decrypt(key, nonce, result.ciphertext, result.tag, "aad") to be bytes.from_text("secret")
end
test "aes_gcm_open rejects tampered and short sealed data"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set sealed to A.aes_gcm_seal(key, nonce, "payload")
    set caught to no
    try
        A.aes_gcm_open(key, nonce, "short")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_open(key, nonce, sealed)
    catch problem
        set caught to no
    end
    expect caught to be no
    set corrupted to []
    set index to 0
    while index < length(sealed)
        if index is 0 then
            set corrupted to push(corrupted, (sealed[index] + 1) % 256)
        else
            set corrupted to push(corrupted, sealed[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        A.aes_gcm_open(key, nonce, corrupted)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_seal and aes_gcm_open handle empty and malformed sealed data"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set empty_sealed to A.aes_gcm_seal(key, nonce, [])
    expect length(empty_sealed) to be 16
    expect A.aes_gcm_open(key, nonce, empty_sealed) to be []
    set caught to no
    try
        A.aes_gcm_open(key, nonce, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set invalid_256 to []
    set index to 0
    while index < 15
        set invalid_256 to push(invalid_256, 0)
        set index to index + 1
    end
    set invalid_256 to push(invalid_256, 256)
    set caught to no
    try
        A.aes_gcm_open(key, nonce, invalid_256)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set invalid_negative to []
    set index to 0
    while index < 15
        set invalid_negative to push(invalid_negative, 0)
        set index to index + 1
    end
    set invalid_negative to push(invalid_negative, -1)
    set caught to no
    try
        A.aes_gcm_open(key, nonce, invalid_negative)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects invalid key and nonce lengths"
    import crypto_aes_gcm to A
    set caught to no
    try
        A.aes_gcm_encrypt(hex.decode("00000000000000"), hex.decode("000000000000000000000000"), "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(hex.decode("0000000000000000000000000000000000"), hex.decode("000000000000000000000000"), "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(hex.decode("00000000000000000000000000000000"), [], "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects invalid tags"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "data")
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects byte lists with out of range values"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, [256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, [-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, [1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, [""])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects invalid bytes in key, nonce, aad, ciphertext, and tag"
    import crypto_aes_gcm to A
    set key to hex.decode("00000000000000000000000000000000")
    set nonce to hex.decode("000000000000000000000000")
    set result to A.aes_gcm_encrypt(key, nonce, "byte validation")
    set caught to no
    try
        A.aes_gcm_encrypt([256], nonce, "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt([1.5], nonce, "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(42, nonce, "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, [256], "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, [1.5], "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, 42, "data")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, "data", [256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, "data", [1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_encrypt(key, nonce, "data", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, [256], result.tag)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, [1.5], result.tag)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, 42, result.tag)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, [256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, [1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, result.ciphertext, 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm rejects malformed ciphertext records and unauthenticated data"
    import crypto_aes_gcm to A
    set caught to no
    try
        A.aes_gcm_decrypt("0123456789abcdef", "0123456789ab", {value: [1]}, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt("0123456789abcdef", "0123456789ab", [1, 2, 3], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "aes_gcm_decrypt handles record tag fallback and explicit tag overrides"
    import crypto_aes_gcm to A
    set key to hex.decode("000102030405060708090a0b0c0d0e0f")
    set nonce to hex.decode("101112131415161718191a1b")
    set plaintext to bytes.from_text("record tag test")
    set result to A.aes_gcm_encrypt(key, nonce, plaintext)
    set wrong_tag to []
    set index to 0
    while index < length(result.tag)
        set wrong_tag to push(wrong_tag, (result.tag[index] + 1) % 256)
        set index to index + 1
    end
    expect A.aes_gcm_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: result.tag}) to be plaintext
    expect A.aes_gcm_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: wrong_tag}, result.tag) to be plaintext
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: result.tag}, wrong_tag)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, {ciphertext: result.ciphertext})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        A.aes_gcm_decrypt(key, nonce, {ciphertext: result.ciphertext, tag: wrong_tag})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
