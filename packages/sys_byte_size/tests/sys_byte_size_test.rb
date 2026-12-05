test "parse_size reads plain and SI byte sizes"
    import sys_byte_size
    expect sys_byte_size.parse_size(0) to be 0
    expect sys_byte_size.parse_size(1536) to be 1536
    expect sys_byte_size.parse_size("0") to be 0
    expect sys_byte_size.parse_size("512 B") to be 512
    expect sys_byte_size.parse_size("512 bytes") to be 512
    expect sys_byte_size.parse_size("1 KB") to be 1000
    expect sys_byte_size.parse_size("1 kB") to be 1000
    expect sys_byte_size.parse_size("1 kilobyte") to be 1000
    expect sys_byte_size.parse_size("1.5 MB") to be 1500000
    expect sys_byte_size.parse_size("2 GB") to be 2000000000
    expect sys_byte_size.parse_size("1e3 KB") to be 1000000
end

test "parse_size reads IEC binary byte sizes"
    import sys_byte_size
    expect sys_byte_size.parse_size("1 KiB") to be 1024
    expect sys_byte_size.parse_size("1 kibibyte") to be 1024
    expect sys_byte_size.parse_size("1.5 MiB") to be 1572864
    expect sys_byte_size.parse_size("2 GiB") to be 2147483648
    expect sys_byte_size.parse_size("2.5 TiB") to be 2748779069440
    expect sys_byte_size.parse_size(" 1 KiB ") to be 1024
end

test "parse_size reads bit units and signs"
    import sys_byte_size
    expect sys_byte_size.parse_size("8 bit") to be 1
    expect sys_byte_size.parse_size("1 Kbit") to be 125
    expect sys_byte_size.parse_size("1 megabit") to be 125000
    expect sys_byte_size.parse_size("1 Kibit") to be 128
    expect sys_byte_size.parse_size("1.5 Mibit") to be 196608
    expect sys_byte_size.parse_size("-1 KB") to be -1000
    expect sys_byte_size.parse_size("+2 KB") to be 2000
end

test "parse_size rejects malformed sizes"
    import sys_byte_size
    set rejected to no
    try
        sys_byte_size.parse_size("")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.parse_size("   ")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.parse_size("abc")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.parse_size("1 XB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.parse_size("1.2.3 KB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.parse_size(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.parse_size(yes)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end

test "to_bytes converts values and units"
    import sys_byte_size
    expect sys_byte_size.to_bytes(2) to be 2
    expect sys_byte_size.to_bytes(1, "KB") to be 1000
    expect sys_byte_size.to_bytes(1, "KiB") to be 1024
    expect sys_byte_size.to_bytes("1.5", "MiB") to be 1572864
    expect sys_byte_size.to_bytes("1 KB") to be 1000
    expect sys_byte_size.to_bytes("1 Kbit") to be 125
    expect sys_byte_size.to_bytes({ bytes: 42 }) to be 42
    expect sys_byte_size.to_bytes({ value: 2, unit: "KB" }) to be 2000
end

test "to_bits converts values and units"
    import sys_byte_size
    expect sys_byte_size.to_bits(1) to be 8
    expect sys_byte_size.to_bits(1, "KB") to be 8000
    expect sys_byte_size.to_bits("1 KB") to be 8000
    expect sys_byte_size.to_bits("1 Kbit") to be 1000
    expect sys_byte_size.to_bits("1 Kibit") to be 1024
    expect sys_byte_size.to_bits(1, "Kbit") to be 1000
    expect sys_byte_size.to_bits({ bytes: 2 }) to be 16
    expect sys_byte_size.to_bits({ bits: 100 }) to be 100
    expect sys_byte_size.to_bits({ value: 2, unit: "KB" }) to be 16000
end

test "compare_sizes orders mixed size representations"
    import sys_byte_size
    expect sys_byte_size.compare_sizes("1 KB", "1000 B") to be 0
    expect sys_byte_size.compare_sizes(1000, "1 KB") to be 0
    expect sys_byte_size.compare_sizes("1 KiB", "1 KB") to be 1
    expect sys_byte_size.compare_sizes("1 MB", "999 KB") to be 1
    expect sys_byte_size.compare_sizes("512 B", "1024 B") to be -1
    expect sys_byte_size.compare_sizes("1 Kbit", "125 B") to be 0
    expect sys_byte_size.compare_sizes({ bytes: 2048 }, "2 KiB") to be 0
end

test "format_size renders decimal sizes by default"
    import sys_byte_size
    expect sys_byte_size.format_size(0) to be "0 B"
    expect sys_byte_size.format_size(1) to be "1 B"
    expect sys_byte_size.format_size(999) to be "999 B"
    expect sys_byte_size.format_size(1000) to be "1 KB"
    expect sys_byte_size.format_size(1500) to be "1.5 KB"
    expect sys_byte_size.format_size(1536) to be "1.54 KB"
    expect sys_byte_size.format_size(1000000) to be "1 MB"
    expect sys_byte_size.format_size(999999) to be "1 MB"
    expect sys_byte_size.format_size(-1500) to be "-1.5 KB"
end

test "format_size supports binary and bit modes"
    import sys_byte_size
    expect sys_byte_size.format_size(1024, "binary") to be "1 KiB"
    expect sys_byte_size.format_size(1536, "binary") to be "1.5 KiB"
    expect sys_byte_size.format_size(1500, { binary: yes }) to be "1.46 KiB"
    expect sys_byte_size.format_size(1000, "bits") to be "8 Kbit"
    expect sys_byte_size.format_size(1024, { bits: yes, binary: yes }) to be "8 Kibit"
    expect sys_byte_size.format_size(1024, { base: 1024 }) to be "1 KiB"
end

test "format_size supports explicit units and options"
    import sys_byte_size
    expect sys_byte_size.format_size(1500, { precision: 0 }) to be "2 KB"
    expect sys_byte_size.format_size(1500, { precision: 3 }) to be "1.5 KB"
    expect sys_byte_size.format_size(1500, { space: no }) to be "1.5KB"
    expect sys_byte_size.format_size(1500, "KB") to be "1.5 KB"
    expect sys_byte_size.format_size(1536, { unit: "KiB" }) to be "1.5 KiB"
    expect sys_byte_size.format_size(1500, { unit: "B" }) to be "1500 B"
    expect sys_byte_size.format_size(1000, { unit: "bit" }) to be "8000 bit"
    expect sys_byte_size.format_size(1000, "bit") to be "8000 bit"
    expect sys_byte_size.format_size(1500, "byte") to be "1500 B"
end

test "format_size rejects invalid input and options"
    import sys_byte_size
    set rejected to no
    try
        sys_byte_size.format_size("abc")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.format_size(1, "XB")
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.format_size(1, yes)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.format_size(1, { precision: -1 })
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        sys_byte_size.format_size(1, { base: 500 })
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
