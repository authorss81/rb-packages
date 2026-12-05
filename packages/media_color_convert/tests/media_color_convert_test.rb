test "media_color_convert: hex_to_rgb expands shorthand and parses long form"
    import media_color_convert to C
    set short to C.hex_to_rgb("#abc")
    expect short.r to be 170
    expect short.g to be 187
    expect short.b to be 204

    set long to C.hex_to_rgb("#A1B2C3")
    expect long.r to be 161
    expect long.g to be 178
    expect long.b to be 195

    set bare to C.hex_to_rgb(" 00ff7f ")
    expect bare.r to be 0
    expect bare.g to be 255
    expect bare.b to be 127
end

test "media_color_convert: hex_to_rgb accepts the 0x prefix and mixed case"
    import media_color_convert to C
    set result to C.hex_to_rgb("0x0F0")
    expect result.r to be 0
    expect result.g to be 255
    expect result.b to be 0

    set mixed to C.hex_to_rgb("0XaBcDeF")
    expect mixed.r to be 171
    expect mixed.g to be 205
    expect mixed.b to be 239
end

test "media_color_convert: hex_to_rgb rejects malformed values"
    import media_color_convert to C
    set rejected to no
    try
        C.hex_to_rgb("#12")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#12345")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#ggg")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("1234zz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb(123456)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#abcd")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("   ")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("0x")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("0X")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("#11223344")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: rgb_to_hex formats lowercase six-digit colors"
    import media_color_convert to C
    expect C.rgb_to_hex(0, 0, 0) to be "#000000"
    expect C.rgb_to_hex(255, 255, 255) to be "#ffffff"
    expect C.rgb_to_hex(10, 11, 12) to be "#0a0b0c"
    expect C.rgb_to_hex({r: 171, g: 205, b: 239}) to be "#abcdef"
    expect C.rgb_to_hex([0, 128, 255]) to be "#0080ff"
    expect C.rgb_to_hex("#ABC") to be "#aabbcc"
    expect C.rgb_to_hex({h: 0, s: 100, l: 50}) to be "#ff0000"
end

test "media_color_convert: rgb_to_hex rejects invalid colors and channels"
    import media_color_convert to C
    set rejected to no
    try
        C.rgb_to_hex({r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(0, 256, 0)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex(0, 0, 1.5)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hex([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: rgb_to_hsl converts primary colors"
    import media_color_convert to C
    set red to C.rgb_to_hsl("#ff0000")
    expect red.h to be 0
    expect math.abs(red.s - 100) is less than 0.000001 to be yes
    expect math.abs(red.l - 50) is less than 0.000001 to be yes

    set green to C.rgb_to_hsl([0, 255, 0])
    expect math.abs(green.h - 120) is less than 0.000001 to be yes
    expect math.abs(green.s - 100) is less than 0.000001 to be yes
    expect math.abs(green.l - 50) is less than 0.000001 to be yes

    set blue to C.rgb_to_hsl({r: 0, g: 0, b: 255})
    expect math.abs(blue.h - 240) is less than 0.000001 to be yes
    expect math.abs(blue.s - 100) is less than 0.000001 to be yes
    expect math.abs(blue.l - 50) is less than 0.000001 to be yes

    set named to C.rgb_to_hsl({red: 255, green: 0, blue: 0})
    expect named.h to be 0
    expect math.abs(named.s - 100) is less than 0.000001 to be yes
end

test "media_color_convert: rgb_to_hsl handles neutrals and mixed colors"
    import media_color_convert to C
    set white to C.rgb_to_hsl(255, 255, 255)
    expect white.h to be 0
    expect white.s to be 0
    expect white.l to be 100

    set black to C.rgb_to_hsl(0, 0, 0)
    expect black.h to be 0
    expect black.s to be 0
    expect black.l to be 0

    set gray to C.rgb_to_hsl("#808080")
    expect gray.h to be 0
    expect gray.s to be 0
    expect math.abs(gray.l - 50.19607843137255) is less than 0.000001 to be yes

    set crimson to C.rgb_to_hsl("#be1e2d")
    expect math.abs(crimson.h - 354.375) is less than 0.000001 to be yes
    expect math.abs(crimson.s - 72.72727272727272) is less than 0.000001 to be yes
    expect math.abs(crimson.l - 43.13725490196079) is less than 0.000001 to be yes
end

test "media_color_convert: rgb_to_hsl rejects invalid values"
    import media_color_convert to C
    set rejected to no
    try
        C.rgb_to_hsl(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl([1, 2])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl("#12")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl({r: 300, g: 0, b: 0})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: hsl_to_rgb converts primary and neutral colors"
    import media_color_convert to C
    set red to C.hsl_to_rgb({h: 0, s: 100, l: 50})
    expect red.r to be 255
    expect red.g to be 0
    expect red.b to be 0

    set green to C.hsl_to_rgb([120, 100, 50])
    expect green.r to be 0
    expect green.g to be 255
    expect green.b to be 0

    set blue to C.hsl_to_rgb({hue: 240, saturation: 100, lightness: 50})
    expect blue.r to be 0
    expect blue.g to be 0
    expect blue.b to be 255

    set white to C.hsl_to_rgb(0, 0, 100)
    expect white.r to be 255
    expect white.g to be 255
    expect white.b to be 255

    set black to C.hsl_to_rgb(0, 0, 0)
    expect black.r to be 0
    expect black.g to be 0
    expect black.b to be 0
end

test "media_color_convert: hsl_to_rgb handles fractional and wrapped hues"
    import media_color_convert to C
    set mixed to C.hsl_to_rgb({h: 30, s: 50, l: 50})
    expect mixed.r to be 191
    expect mixed.g to be 128
    expect mixed.b to be 64

    set wrapped to C.hsl_to_rgb({h: 390, s: 100, l: 50})
    expect wrapped.r to be 255
    expect wrapped.g to be 128
    expect wrapped.b to be 0

    set full_turn to C.hsl_to_rgb({h: 420, s: 100, l: 50})
    expect full_turn.r to be 255
    expect full_turn.g to be 255
    expect full_turn.b to be 0

    set negative to C.hsl_to_rgb({h: -30, s: 100, l: 50})
    expect negative.r to be 255
    expect negative.g to be 0
    expect negative.b to be 128
end

test "media_color_convert: hsl_to_rgb wraps very large and fractional multi-turn hues"
    import media_color_convert to C
    set huge to C.hsl_to_rgb({h: 1000000000, s: 100, l: 50})
    set expected_huge to C.hsl_to_rgb({h: 280, s: 100, l: 50})
    expect huge.r to be expected_huge.r
    expect huge.g to be expected_huge.g
    expect huge.b to be expected_huge.b

    set fractional to C.hsl_to_rgb({h: 1000000000.5, s: 100, l: 50})
    set expected_fractional to C.hsl_to_rgb({h: 280.5, s: 100, l: 50})
    expect fractional.r to be expected_fractional.r
    expect fractional.g to be expected_fractional.g
    expect fractional.b to be expected_fractional.b

    set plus_turn to C.hsl_to_rgb({h: 360, s: 100, l: 50})
    expect plus_turn.r to be 255
    expect plus_turn.g to be 0
    expect plus_turn.b to be 0

    set double_turn to C.hsl_to_rgb({h: 720, s: 100, l: 50})
    expect double_turn.r to be 255
    expect double_turn.g to be 0
    expect double_turn.b to be 0

    set minus_turn to C.hsl_to_rgb({h: -360, s: 100, l: 50})
    expect minus_turn.r to be 255
    expect minus_turn.g to be 0
    expect minus_turn.b to be 0

    set minus_wrapped to C.hsl_to_rgb({h: -390, s: 100, l: 50})
    expect minus_wrapped.r to be 255
    expect minus_wrapped.g to be 0
    expect minus_wrapped.b to be 128
end

test "media_color_convert: hsl_to_rgb handles sector boundaries and zero saturation"
    import media_color_convert to C
    set yellow to C.hsl_to_rgb({h: 60, s: 100, l: 50})
    expect yellow.r to be 255
    expect yellow.g to be 255
    expect yellow.b to be 0

    set cyan to C.hsl_to_rgb({h: 180, s: 100, l: 50})
    expect cyan.r to be 0
    expect cyan.g to be 255
    expect cyan.b to be 255

    set magenta to C.hsl_to_rgb({h: 300, s: 100, l: 50})
    expect magenta.r to be 255
    expect magenta.g to be 0
    expect magenta.b to be 255

    set full_circle to C.hsl_to_rgb({h: 360, s: 100, l: 50})
    expect full_circle.r to be 255
    expect full_circle.g to be 0
    expect full_circle.b to be 0

    set desaturated to C.hsl_to_rgb({h: 123, s: 0, l: 50})
    expect desaturated.r to be 128
    expect desaturated.g to be 128
    expect desaturated.b to be 128
end

test "media_color_convert: HSL and RGB round trip through canonical values"
    import media_color_convert to C
    set colors to [[18, 52, 86], [190, 30, 45], [64, 128, 192], [250, 128, 7], [13, 14, 15]]
    for each color in colors
        set round_trip to C.hsl_to_rgb(C.rgb_to_hsl(color))
        expect round_trip.r to be color[0]
        expect round_trip.g to be color[1]
        expect round_trip.b to be color[2]
    end
end

test "media_color_convert: hsl_to_rgb rejects invalid values"
    import media_color_convert to C
    set rejected to no
    try
        C.hsl_to_rgb({h: 0, s: 101, l: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb({h: 0, s: 50, l: -1})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb("red")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb([0, 50])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb({h: 0, s: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: relative_luminance matches WCAG primaries"
    import media_color_convert to C
    expect C.relative_luminance("#000000") to be 0
    expect C.relative_luminance("#ffffff") to be 1
    expect math.abs(C.relative_luminance("#ff0000") - 0.2126) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#00ff00") - 0.7152) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#0000ff") - 0.0722) is less than 0.000001 to be yes
end

test "media_color_convert: relative_luminance handles neutral and mixed colors"
    import media_color_convert to C
    expect math.abs(C.relative_luminance("#808080") - 0.21586050011389923) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#777777") - 0.184474994500441) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance("#be1e2d") - 0.12065157661097876) is less than 0.000001 to be yes

    expect C.relative_luminance({r: 255, g: 255, b: 255}) to be 1
    expect C.relative_luminance([0, 0, 0]) to be 0
    expect math.abs(C.relative_luminance({h: 0, s: 100, l: 50}) - 0.2126) is less than 0.000001 to be yes
    expect math.abs(C.relative_luminance(255, 255, 255) - 1) is less than 0.000001 to be yes
end

test "media_color_convert: relative_luminance rejects invalid colors"
    import media_color_convert to C
    set rejected to no
    try
        C.relative_luminance("not a color")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance({r: 300, g: 0, b: 0})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.relative_luminance({r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "media_color_convert: contrast_ratio matches WCAG extremes and symmetry"
    import media_color_convert to C
    expect C.contrast_ratio("#000000", "#ffffff") to be 21
    expect C.contrast_ratio("#ffffff", "#000000") to be 21
    expect C.contrast_ratio("#abcdef", "#abcdef") to be 1
    expect C.contrast_ratio({r: 0, g: 0, b: 0}, [255, 255, 255]) to be 21
end

test "media_color_convert: contrast_ratio matches known WCAG pairs"
    import media_color_convert to C
    expect math.abs(C.contrast_ratio("#777777", "#ffffff") - 4.478089453577214) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio("#be1e2d", "#ffffff") - 6.152887777846929) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio("#123456", "#ffffff") - 12.717304079982272) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio({h: 0, s: 100, l: 50}, {h: 0, s: 0, l: 100}) - 3.9984767707539985) is less than 0.000001 to be yes
    expect math.abs(C.contrast_ratio({hue: 0, saturation: 100, lightness: 50}, {hue: 0, saturation: 0, lightness: 100}) - 3.9984767707539985) is less than 0.000001 to be yes
end

test "media_color_convert: contrast_ratio rejects invalid colors in either argument"
    import media_color_convert to C
    set bad_colors to ["#ggg", "", 42, {r: 1, g: 2}, nothing, {r: 300, g: 0, b: 0}]
    for each bad in bad_colors
        set rejected to no
        try
            C.contrast_ratio(bad, "#ffffff")
        catch error
            set rejected to yes
        end
        expect rejected to be yes

        set rejected to no
        try
            C.contrast_ratio("#ffffff", bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end

test "media_color_convert: extended real-world color forms and grayscale sweep"
    import media_color_convert to C
    expect C.rgb_to_hex({red: 18, green: 52, blue: 86}) to be "#123456"
    expect C.rgb_to_hex("0XABCDEF") to be "#abcdef"
    expect C.hex_to_rgb(" 0xAbCdEf ").g to be 205

    set wrapped to C.rgb_to_hsl({hue: 750, saturation: 100, lightness: 50})
    set direct to C.rgb_to_hsl(C.hsl_to_rgb({h: 30, s: 100, l: 50}))
    expect math.abs(wrapped.h - direct.h) is less than 0.000001 to be yes
    expect math.abs(wrapped.s - direct.s) is less than 0.000001 to be yes
    expect math.abs(wrapped.l - direct.l) is less than 0.000001 to be yes

    set grays to [0, 1, 2, 15, 16, 17, 50, 127, 128, 129, 200, 254, 255]
    for each value in grays
        set gray_hsl to C.rgb_to_hsl({r: value, g: value, b: value})
        expect gray_hsl.h to be 0
        expect gray_hsl.s to be 0
        set gray_rgb to C.hsl_to_rgb(gray_hsl)
        expect gray_rgb.r to be value
        expect gray_rgb.g to be value
        expect gray_rgb.b to be value
    end
end

test "media_color_convert: extended malformed hex and component rejection"
    import media_color_convert to C
    set rejected to no
    try
        C.hex_to_rgb("0xabcde")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hex_to_rgb("0xz")
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb({h: "0", s: 50, l: 50})
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.hsl_to_rgb([0, 50, 50, 10])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.rgb_to_hsl([255, 255, 255, 0])
    catch error
        set rejected to yes
    end
    expect rejected to be yes

    set rejected to no
    try
        C.contrast_ratio({h: 0, s: 50, l: 50}, {r: 1, g: 2})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
