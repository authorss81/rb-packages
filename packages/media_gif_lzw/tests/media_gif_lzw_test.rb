test "validate_min_code_size accepts every GIF minimum code size"
    import media_gif_lzw to L
    expect L.validate_min_code_size(2) to be yes
    expect L.validate_min_code_size(3) to be yes
    expect L.validate_min_code_size(4) to be yes
    expect L.validate_min_code_size(5) to be yes
    expect L.validate_min_code_size(6) to be yes
    expect L.validate_min_code_size(7) to be yes
    expect L.validate_min_code_size(8) to be yes
    expect L.validate_min_code_size(decimal.from_number(2)) to be yes
end
test "validate_min_code_size rejects values outside 2 through 8"
    import media_gif_lzw to L
    expect L.validate_min_code_size(1) to be no
    expect L.validate_min_code_size(0) to be no
    expect L.validate_min_code_size(9) to be no
    expect L.validate_min_code_size(-2) to be no
    expect L.validate_min_code_size(2.5) to be no
    expect L.validate_min_code_size("2") to be no
    expect L.validate_min_code_size(nothing) to be no
end
test "code_width reports initial and grown widths"
    import media_gif_lzw to L
    expect L.code_width(2) to be 3
    expect L.code_width(8) to be 9
    expect L.code_width(6, 2) to be 3
    expect L.code_width(7, 2) to be 3
    expect L.code_width(8, 2) to be 4
    expect L.code_width(15, 3) to be 4
    expect L.code_width(16, 3) to be 5
    expect L.code_width(4096, 8) to be 12
    set state to L.reset_dictionary(2)
    expect L.code_width(state) to be 3
end
test "reset_dictionary exposes the GIF clear and end codes"
    import media_gif_lzw to L
    set state to L.reset_dictionary(2)
    expect state.min_code_size to be 2
    expect state.clear_code to be 4
    expect state.clear to be 4
    expect state.end_code to be 5
    expect state.eoi_code to be 5
    expect state.end_of_information to be 5
    expect state.next_code to be 6
    expect state.code_size to be 3
    expect state.code_width to be 3
    expect state.width to be 3
    expect state.overflow to be 8
    expect collections.field(state, "dictionary") to be collections.field(state, "table")
    set smaller to L.reset_dictionary(3)
    expect smaller.clear_code to be 8
    expect smaller.end_code to be 9
    expect smaller.next_code to be 10
    expect smaller.code_width to be 4
end
test "lzw_encode matches the GIF LSB-first reference fixture"
    import media_gif_lzw to L
    expect L.lzw_encode([0, 1, 2, 3], 2) to be [68, 52, 5]
    expect L.lzw_encode([0, 1, 0, 1, 0, 1, 0, 1], 2) to be [68, 140, 81]
    expect L.lzw_encode([0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3], 2) to be [68, 52, 134, 58, 5]
    expect L.lzw_encode([0, 1, 1, 0, 2, 2, 3, 3, 0, 1, 2, 3], 2) to be [68, 2, 34, 51, 182, 5]
    expect L.lzw_encode([0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3], 3) to be [8, 33, 67, 101, 71, 177, 4]
    expect L.lzw_encode("abababa", 8) to be [0, 195, 136, 17, 72, 48, 32]
    expect L.lzw_encode([255, 0, 128, 64, 32, 16, 8, 4, 2, 1], 8) to be [0, 255, 1, 0, 4, 4, 4, 4, 4, 4, 4, 4, 8, 8]
end
test "the encoder emits clear first and end-of-information last"
    import media_gif_lzw to L
    expect L.lzw_encode([0], 2) to be [68, 1]
    expect L.lzw_encode([], 2) to be [44]
    expect L.lzw_encode([3, 3, 3], 2) to be [156, 11]
end
test "lzw_decode reads the reference fixture back to identical indices"
    import media_gif_lzw to L
    expect L.lzw_decode([68, 52, 5], 2) to be [0, 1, 2, 3]
    expect L.lzw_decode([68, 140, 81], 2) to be [0, 1, 0, 1, 0, 1, 0, 1]
    expect L.lzw_decode([68, 52, 134, 58, 5], 2) to be [0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3]
    expect L.lzw_decode([68, 2, 34, 51, 182, 5], 2) to be [0, 1, 1, 0, 2, 2, 3, 3, 0, 1, 2, 3]
    expect L.lzw_decode([8, 33, 67, 101, 71, 177, 4], 3) to be [0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3]
    expect L.lzw_decode([0, 195, 136, 17, 72, 48, 32], 8) to be [97, 98, 97, 98, 97, 98, 97]
    expect L.lzw_decode([44], 2) to be []
end
test "decode then encode round-trips the reference fixture exactly"
    import media_gif_lzw to L
    set fixture to [68, 52, 134, 58, 5]
    set indices to L.lzw_decode(fixture, 2)
    expect L.lzw_encode(indices, 2) to be fixture
end
test "round-trips every minimum code size from 2 through 8"
    import media_gif_lzw to L
    set min_size to 2
    while min_size <= 8
        set limit to math.pow(2, min_size)
        set data to []
        set index to 0
        while index < 400
            append("data", math.floor((index * 37 + math.floor(index / 7)) % limit))
            set index to index + 1
        end
        set packed to L.lzw_encode(data, min_size)
        expect L.lzw_decode(packed, min_size) to be data
        set min_size to min_size + 1
    end
end
test "a stream that fills the dictionary clears and continues"
    import media_gif_lzw to L
    set data to []
    set state to 12345
    set index to 0
    while index < 4500
        set state to (state * 25173 + 13849) % 65536
        append("data", math.floor(state / 256) % 256)
        set index to index + 1
    end
    set packed to L.lzw_encode(data, 8)
    expect length(packed) > 1000 to be yes
    expect L.lzw_decode(packed, 8) to be data
    set repeat_data to []
    set index to 0
    while index < 9000
        append("repeat_data", index % 4)
        set index to index + 1
    end
    set repeat_packed to L.lzw_encode(repeat_data, 2)
    expect L.lzw_decode(repeat_packed, 2) to be repeat_data
end
test "decoder handles clear codes in the middle of a stream"
    import media_gif_lzw to L
    expect L.lzw_decode_codes([4, 0, 1, 4, 2, 3, 5], 2) to be [0, 1, 2, 3]
    expect L.lzw_decode_codes([4, 4, 0, 5], 2) to be [0]
    expect L.lzw_decode([68, 52, 5], 2, {unpacked: no}) to be [0, 1, 2, 3]
    expect L.lzw_decode({codes: [4, 0, 1, 5], min_code_size: 2}) to be [0, 1]
end
test "truncated bitstreams return errors instead of panicking"
    import media_gif_lzw to L
    set inputs to [[], [68], [68, 52], [68, 52, 134], [8, 33]]
    for each input in inputs
        set caught to no
        try
            L.lzw_decode(input, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        L.lzw_decode_codes([4, 0, 1], 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "codes wider than the current width are rejected"
    import media_gif_lzw to L
    set bad_streams to [[4, 8, 5], [4, 0, 9, 5], [4, 0, 1, 16, 5]]
    for each bad in bad_streams
        set caught to no
        try
            L.lzw_decode_codes(bad, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        L.lzw_decode([0, 1, 2, 3], 2, {unpacked: yes})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "data before the initial clear code is rejected"
    import media_gif_lzw to L
    set bad_streams to [[0, 5], [1, 4, 0, 5], [5], [4, 0, 5]]
    for each bad in bad_streams
        set caught to no
        try
            L.lzw_decode_codes(bad, 2)
        catch problem
            set caught to yes
        end
        if bad is [4, 0, 5] then
            expect caught to be no
        else
            expect caught to be yes
        end
    end
    set caught to no
    try
        L.lzw_decode([68], 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "invalid minimum code sizes are rejected by the codec"
    import media_gif_lzw to L
    set bad_sizes to [1, 0, 9, -1, 2.5]
    for each bad in bad_sizes
        set caught to no
        try
            L.lzw_encode([0], bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set caught to no
        try
            L.lzw_decode([44], bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set caught to no
        try
            L.reset_dictionary(bad)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "an explicit nothing minimum code size is rejected"
    import media_gif_lzw to L
    set caught to no
    try
        L.lzw_encode([0], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode([44], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode_codes([4, 5], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "encoder rejects pixel indices outside the literal alphabet"
    import media_gif_lzw to L
    set bad_inputs to [[4], [0, 1, 4], [255]]
    for each bad in bad_inputs
        set caught to no
        try
            L.lzw_encode(bad, 2)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        L.lzw_encode([256], 8)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "malformed packets and codes are rejected explicitly"
    import media_gif_lzw to L
    set caught to no
    try
        L.lzw_decode([256], 8)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode_codes([4, -1, 5], 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode_codes([4, 4096, 5], 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "dictionary code beyond the next available entry is rejected"
    import media_gif_lzw to L
    set caught to no
    try
        L.lzw_decode_codes([4, 0, 7, 5], 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
// Independent oracle fixture: an 8x8 palette GIF written by Pillow 13.0.0
// with optimize=False and interlace=False. The image data uses the four-colour
// pattern (x*3+y*5)%4 for x,y in 0..7; the bytes below are the raw LZW stream
// from the image descriptor, and the indices are Pillow's getdata() output.
test "decodes and re-encodes an independently generated Pillow GIF stream"
    import media_gif_lzw to L
    set packed to [0, 1, 12, 16, 16, 64, 32, 193, 130, 3, 17, 10, 32, 104, 16, 97, 194, 134, 0, 32, 38, 84, 168, 144, 225, 195, 1, 23, 25, 6, 4]
    set indices to [0, 3, 2, 1, 0, 3, 2, 1, 1, 0, 3, 2, 1, 0, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 2, 1, 0, 3, 2, 1, 1, 0, 3, 2, 1, 0, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 3, 2, 1, 0, 3, 2, 1, 0]
    expect L.lzw_decode(packed, 8) to be indices
    expect L.lzw_encode(indices, 8) to be packed
end
test "max_output stops an expanding KwKwK stream before it exhausts resources"
    import media_gif_lzw to L
    set codes to [256, 0]
    set next_code to 258
    while next_code < 358
        append("codes", next_code)
        set next_code to next_code + 1
    end
    append("codes", 257)
    set caught to no
    try
        L.lzw_decode_codes(codes, 8, {max_output: 1000})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set expanded to L.lzw_decode_codes(codes, 8, {max_output: 6000})
    expect length(expanded) to be 5151
    expect expanded[0] to be 0
    expect expanded[5150] to be 0
end
test "max_input and max_codes are enforced for both directions"
    import media_gif_lzw to L
    set caught to no
    try
        L.lzw_encode([0, 1, 2, 3], 2, {max_input: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_encode([0, 1, 2, 3], 2, {max_output: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode([68, 52, 5], 2, {max_input: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode_codes([4, 0, 5], 2, {max_codes: 2})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        L.lzw_decode_codes([4, 0, 5], 2, {max_output: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "max_output applies to record-form decode options"
    import media_gif_lzw to L
    set caught to no
    try
        L.lzw_decode({codes: [4, 0, 1, 5], min_code_size: 2, max_output: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect L.lzw_decode({codes: [4, 0, 1, 5], min_code_size: 2, max_output: 2}) to be [0, 1]
end
test "strict mode rejects trailing bytes and codes"
    import media_gif_lzw to L
    expect L.lzw_decode([68, 52, 5], 2, {strict: yes}) to be [0, 1, 2, 3]
    expect L.lzw_decode([68, 52, 5, 0], 2, {strict: yes}) to be [0, 1, 2, 3]
    set caught to no
    try
        L.lzw_decode([68, 52, 5, 1], 2, {strict: yes})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect L.lzw_decode_codes([4, 0, 5], 2, {strict: yes}) to be [0]
    set caught to no
    try
        L.lzw_decode_codes([4, 0, 5, 0], 2, {strict: yes})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect L.lzw_decode([68, 52, 5, 1], 2) to be [0, 1, 2, 3]
end
test "code_width rejects ambiguous arguments"
    import media_gif_lzw to L
    set ambiguous to [[2, 8], [3, 5], [2, 7]]
    for each pair in ambiguous
        set caught to no
        try
            L.code_width(pair[0], pair[1])
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    expect L.code_width(5, 3) to be 4
    expect L.code_width(8, 2) to be 4
end
