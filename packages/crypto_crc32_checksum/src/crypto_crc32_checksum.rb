module crypto_crc32_checksum
    set _ccs_crc_table_cache to []
    to _ccs_fail(reason)
        assert(no, "crypto_crc32_checksum: " + reason)
    end
    to _ccs_xor8(left, right)
        set ccs_x8_left to left
        set ccs_x8_right to right
        set ccs_x8_result to 0
        set ccs_x8_place to 1
        set ccs_x8_step to 0
        while ccs_x8_step < 8
            if ccs_x8_left % 2 is not ccs_x8_right % 2 then
                set ccs_x8_result to ccs_x8_result + ccs_x8_place
            end
            set ccs_x8_left to math.floor(ccs_x8_left / 2)
            set ccs_x8_right to math.floor(ccs_x8_right / 2)
            set ccs_x8_place to ccs_x8_place * 2
            set ccs_x8_step to ccs_x8_step + 1
        end
        give back ccs_x8_result
    end
    to _ccs_xor32(left, right)
        set ccs_x32_left to left
        set ccs_x32_right to right
        set ccs_x32_result to 0
        set ccs_x32_place to 1
        set ccs_x32_step to 0
        while ccs_x32_step < 4
            set ccs_x32_result to ccs_x32_result + _ccs_xor8(ccs_x32_left % 256, ccs_x32_right % 256) * ccs_x32_place
            set ccs_x32_left to math.floor(ccs_x32_left / 256)
            set ccs_x32_right to math.floor(ccs_x32_right / 256)
            set ccs_x32_place to ccs_x32_place * 256
            set ccs_x32_step to ccs_x32_step + 1
        end
        give back ccs_x32_result
    end
    to _ccs_bytes_of(value)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _ccs_fail("data must be text or a list of bytes")
        end
        set ccs_bo_bytes to []
        set ccs_bo_index to 0
        for each ccs_bo_item in value
            if not is_number(ccs_bo_item) then
                _ccs_fail("byte at index " + to_text(ccs_bo_index) + " must be a number")
            end
            if ccs_bo_item is not math.floor(ccs_bo_item) then
                _ccs_fail("byte at index " + to_text(ccs_bo_index) + " must be a whole number")
            end
            if ccs_bo_item < 0 or ccs_bo_item > 255 then
                _ccs_fail("byte at index " + to_text(ccs_bo_index) + " must be between 0 and 255")
            end
            set ccs_bo_bytes to push(ccs_bo_bytes, ccs_bo_item)
            set ccs_bo_index to ccs_bo_index + 1
        end
        give back ccs_bo_bytes
    end
    to _ccs_crc_table()
        if length(_ccs_crc_table_cache) is 0 then
            set ccs_ct_table to []
            set ccs_ct_entry to 0
            while ccs_ct_entry < 256
                set ccs_ct_value to ccs_ct_entry
                set ccs_ct_bit to 0
                while ccs_ct_bit < 8
                    if ccs_ct_value % 2 is 1 then
                        set ccs_ct_value to _ccs_xor32(math.floor(ccs_ct_value / 2), 3988292384)
                    else
                        set ccs_ct_value to math.floor(ccs_ct_value / 2)
                    end
                    set ccs_ct_bit to ccs_ct_bit + 1
                end
                set ccs_ct_table to push(ccs_ct_table, ccs_ct_value)
                set ccs_ct_entry to ccs_ct_entry + 1
            end
            set _ccs_crc_table_cache to ccs_ct_table
        end
        give back _ccs_crc_table_cache
    end
    to _ccs_hex32(value)
        set ccs_h32_digits to "0123456789abcdef"
        set ccs_h32_hex to ""
        set ccs_h32_divisor to 268435456
        while ccs_h32_divisor >= 1
            set ccs_h32_nibble to math.floor(value / ccs_h32_divisor) % 16
            set ccs_h32_hex to ccs_h32_hex + text.slice(ccs_h32_digits, ccs_h32_nibble, 1)
            set ccs_h32_divisor to ccs_h32_divisor / 16
        end
        give back ccs_h32_hex
    end
    to _ccs_is_decimal_text(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        set ccs_idt_index to 0
        while ccs_idt_index < length(value)
            if text.index_of("0123456789", text.slice(value, ccs_idt_index, 1)) is nothing then
                give back no
            end
            set ccs_idt_index to ccs_idt_index + 1
        end
        give back yes
    end
    to _ccs_hex_to_number(value)
        set ccs_hn_text to text.lowercase(text.trim(value))
        if starts_with(ccs_hn_text, "0x") then
            set ccs_hn_text to text.slice(ccs_hn_text, 2, length(ccs_hn_text) - 2)
        end
        if length(ccs_hn_text) is 0 then
            _ccs_fail("checksum hex must not be empty")
        end
        if length(ccs_hn_text) > 8 then
            _ccs_fail("checksum hex is longer than eight digits")
        end
        set ccs_hn_value to 0
        set ccs_hn_index to 0
        while ccs_hn_index < length(ccs_hn_text)
            set ccs_hn_char to text.slice(ccs_hn_text, ccs_hn_index, 1)
            set ccs_hn_digit to text.index_of("0123456789abcdef", ccs_hn_char)
            if ccs_hn_digit is nothing then
                _ccs_fail("checksum is not hexadecimal")
            end
            set ccs_hn_value to ccs_hn_value * 16 + ccs_hn_digit
            set ccs_hn_index to ccs_hn_index + 1
        end
        give back ccs_hn_value
    end
    to _ccs_require_crc(value, label)
        if not is_number(value) then
            _ccs_fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _ccs_fail(label + " must be a whole number")
        end
        if value < 0 or value > 4294967295 then
            _ccs_fail(label + " must be between 0 and 4294967295")
        end
        give back value
    end
    to _ccs_expected_crc(expected)
        if is_number(expected) then
            give back _ccs_require_crc(expected, "expected checksum")
        end
        if is_text(expected) then
            set ccs_ec_text to text.lowercase(text.trim(expected))
            if ccs_ec_text is "" then
                _ccs_fail("expected checksum text must not be empty")
            end
            if starts_with(ccs_ec_text, "0x") then
                give back _ccs_hex_to_number(ccs_ec_text)
            end
            if not _ccs_is_decimal_text(ccs_ec_text) then
                _ccs_fail("expected checksum text must be decimal digits or start with 0x for hexadecimal")
            end
            give back _ccs_require_crc(to_number(ccs_ec_text), "expected checksum")
        end
        _ccs_fail("expected checksum must be a number or text")
    end
    to _ccs_expected_crc_hex(expected)
        if is_number(expected) then
            give back _ccs_require_crc(expected, "expected checksum")
        end
        if is_text(expected) then
            set ccs_ech_text to text.lowercase(text.trim(expected))
            if ccs_ech_text is "" then
                _ccs_fail("expected checksum hex must not be empty")
            end
            give back _ccs_hex_to_number(ccs_ech_text)
        end
        _ccs_fail("expected checksum must be a number or hexadecimal text")
    end
    to crc32_update(previous, data)
        set ccs_u_previous to 0
        if previous is not nothing then
            set ccs_u_previous to _ccs_require_crc(previous, "previous checksum")
        end
        set ccs_u_data to _ccs_bytes_of(data)
        set ccs_u_table to _ccs_crc_table()
        set ccs_u_value to _ccs_xor32(ccs_u_previous, 4294967295)
        for each ccs_u_byte in ccs_u_data
            set ccs_u_index to _ccs_xor8(ccs_u_value % 256, ccs_u_byte)
            set ccs_u_value to _ccs_xor32(math.floor(ccs_u_value / 256), ccs_u_table[ccs_u_index])
        end
        give back _ccs_xor32(ccs_u_value, 4294967295)
    end
    to crc32_checksum(data, previous)
        if previous is nothing then
            give back crc32_update(0, data)
        end
        give back crc32_update(previous, data)
    end
    to crc32_hex(data)
        give back _ccs_hex32(crc32_checksum(data))
    end
    to crc32_verify(data, expected)
        give back crc32_checksum(data) is _ccs_expected_crc(expected)
    end
    to crc32_verify_hex(data, expected)
        give back crc32_checksum(data) is _ccs_expected_crc_hex(expected)
    end
    export all
end
