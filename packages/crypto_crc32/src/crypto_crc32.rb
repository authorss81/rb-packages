module crypto_crc32
    set _cc_crc_table_cache to []
    to _cc_require_whole(value, label)
        if not is_number(value) then
            assert(no, label + " must be a number")
        end
        if value is not math.floor(value) then
            assert(no, label + " must be a whole number")
        end
        give back value
    end
    to _cc_xor8(left, right)
        set cc_x8_left to left
        set cc_x8_right to right
        set cc_x8_result to 0
        set cc_x8_place to 1
        set cc_x8_step to 0
        while cc_x8_step < 8
            set cc_x8_a to cc_x8_left % 2
            set cc_x8_b to cc_x8_right % 2
            if cc_x8_a is not cc_x8_b then
                set cc_x8_result to cc_x8_result + cc_x8_place
            end
            set cc_x8_left to math.floor(cc_x8_left / 2)
            set cc_x8_right to math.floor(cc_x8_right / 2)
            set cc_x8_place to cc_x8_place * 2
            set cc_x8_step to cc_x8_step + 1
        end
        give back cc_x8_result
    end
    to _cc_xor32(left, right)
        set cc_x32_left to left
        set cc_x32_right to right
        set cc_x32_result to 0
        set cc_x32_place to 1
        set cc_x32_step to 0
        while cc_x32_step < 4
            set cc_x32_result to cc_x32_result + _cc_xor8(cc_x32_left % 256, cc_x32_right % 256) * cc_x32_place
            set cc_x32_left to math.floor(cc_x32_left / 256)
            set cc_x32_right to math.floor(cc_x32_right / 256)
            set cc_x32_place to cc_x32_place * 256
            set cc_x32_step to cc_x32_step + 1
        end
        give back cc_x32_result
    end
    to _cc_bytes_of(value)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            assert(no, "data must be text or a list of bytes")
        end
        set cc_bo_bytes to []
        set cc_bo_index to 0
        for each cc_bo_item in value
            if not is_number(cc_bo_item) then
                assert(no, "byte at index " + to_text(cc_bo_index) + " must be a number")
            end
            if cc_bo_item is not math.floor(cc_bo_item) then
                assert(no, "byte at index " + to_text(cc_bo_index) + " must be a whole number")
            end
            if cc_bo_item < 0 or cc_bo_item > 255 then
                assert(no, "byte at index " + to_text(cc_bo_index) + " must be between 0 and 255")
            end
            set cc_bo_bytes to push(cc_bo_bytes, cc_bo_item)
            set cc_bo_index to cc_bo_index + 1
        end
        give back cc_bo_bytes
    end
    to _cc_crc_table()
        if length(_cc_crc_table_cache) is 0 then
            set cc_ct_table to []
            set cc_ct_entry to 0
            while cc_ct_entry < 256
                set cc_ct_value to cc_ct_entry
                set cc_ct_bit to 0
                while cc_ct_bit < 8
                    if cc_ct_value % 2 is 1 then
                        set cc_ct_value to _cc_xor32(math.floor(cc_ct_value / 2), 3988292384)
                    else
                        set cc_ct_value to math.floor(cc_ct_value / 2)
                    end
                    set cc_ct_bit to cc_ct_bit + 1
                end
                set cc_ct_table to push(cc_ct_table, cc_ct_value)
                set cc_ct_entry to cc_ct_entry + 1
            end
            set _cc_crc_table_cache to cc_ct_table
        end
        give back _cc_crc_table_cache
    end
    to _cc_hex32(value)
        set cc_h32_digits to "0123456789abcdef"
        set cc_h32_hex to ""
        set cc_h32_divisor to 268435456
        while cc_h32_divisor >= 1
            set cc_h32_nibble to math.floor(value / cc_h32_divisor) % 16
            set cc_h32_hex to cc_h32_hex + text.slice(cc_h32_digits, cc_h32_nibble, 1)
            set cc_h32_divisor to cc_h32_divisor / 16
        end
        give back cc_h32_hex
    end
    to _cc_is_hex_text(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        set cc_iht_index to 0
        while cc_iht_index < length(value)
            if text.index_of("0123456789abcdef", text.slice(value, cc_iht_index, 1)) is nothing then
                give back no
            end
            set cc_iht_index to cc_iht_index + 1
        end
        give back yes
    end
    to _cc_hex_to_number(value)
        set cc_hn_text to text.lowercase(text.trim(value))
        if starts_with(cc_hn_text, "0x") then
            set cc_hn_text to text.slice(cc_hn_text, 2, length(cc_hn_text) - 2)
        end
        if length(cc_hn_text) is 0 then
            assert(no, "checksum hex must not be empty")
        end
        if length(cc_hn_text) > 8 then
            assert(no, "checksum hex is longer than eight digits")
        end
        set cc_hn_value to 0
        set cc_hn_index to 0
        while cc_hn_index < length(cc_hn_text)
            set cc_hn_char to text.slice(cc_hn_text, cc_hn_index, 1)
            set cc_hn_digit to text.index_of("0123456789abcdef", cc_hn_char)
            if cc_hn_digit is nothing then
                assert(no, "checksum is not hexadecimal")
            end
            set cc_hn_value to cc_hn_value * 16 + cc_hn_digit
            set cc_hn_index to cc_hn_index + 1
        end
        give back cc_hn_value
    end
    to _cc_hex_to_decimal(value)
        set cc_hd_text to text.lowercase(text.trim(value))
        if starts_with(cc_hd_text, "0x") then
            set cc_hd_text to text.slice(cc_hd_text, 2, length(cc_hd_text) - 2)
        end
        if length(cc_hd_text) is 0 then
            assert(no, "hash hex must not be empty")
        end
        if length(cc_hd_text) > 16 then
            assert(no, "hash hex is longer than sixteen digits")
        end
        set cc_hd_value to decimal.from_text("0")
        set cc_hd_sixteen to decimal.from_text("16")
        set cc_hd_index to 0
        while cc_hd_index < length(cc_hd_text)
            set cc_hd_char to text.slice(cc_hd_text, cc_hd_index, 1)
            set cc_hd_digit to text.index_of("0123456789abcdef", cc_hd_char)
            if cc_hd_digit is nothing then
                assert(no, "hash is not hexadecimal")
            end
            set cc_hd_value to cc_hd_value * cc_hd_sixteen + decimal.from_number(cc_hd_digit)
            set cc_hd_index to cc_hd_index + 1
        end
        give back cc_hd_value
    end
    to _cc_expected_crc(expected)
        if is_number(expected) then
            set cc_ec_value to _cc_require_whole(expected, "expected checksum")
            if cc_ec_value < 0 or cc_ec_value > 4294967295 then
                assert(no, "expected checksum must be between 0 and 4294967295")
            end
            give back cc_ec_value
        end
        if is_text(expected) then
            set cc_ec_text to text.lowercase(text.trim(expected))
            if starts_with(cc_ec_text, "0x") then
                give back _cc_hex_to_number(cc_ec_text)
            end
            if length(cc_ec_text) is 8 and _cc_is_hex_text(cc_ec_text) then
                give back _cc_hex_to_number(cc_ec_text)
            end
            set cc_ec_value to _cc_require_whole(to_number(cc_ec_text), "expected checksum")
            if cc_ec_value < 0 or cc_ec_value > 4294967295 then
                assert(no, "expected checksum must be between 0 and 4294967295")
            end
            give back cc_ec_value
        end
        assert(no, "expected checksum must be a number or text")
    end
    to _cc_expected_fnv(expected)
        if type_of(expected) is "decimal" then
            give back expected
        end
        if is_number(expected) then
            give back decimal.from_number(expected)
        end
        if is_text(expected) then
            set cc_ef_text to text.lowercase(text.trim(expected))
            if starts_with(cc_ef_text, "0x") then
                give back _cc_hex_to_decimal(cc_ef_text)
            end
            if length(cc_ef_text) is 16 and _cc_is_hex_text(cc_ef_text) then
                give back _cc_hex_to_decimal(cc_ef_text)
            end
            give back decimal.from_text(cc_ef_text)
        end
        assert(no, "expected hash must be a decimal, number, or text")
    end
    to _cc_fnv1a_parts(value)
        set cc_fp_data to _cc_bytes_of(value)
        set cc_fp_high to 3421674724
        set cc_fp_low to 2216829733
        for each cc_fp_byte in cc_fp_data
            set cc_fp_low to cc_fp_low - cc_fp_low % 256 + _cc_xor8(cc_fp_low % 256, cc_fp_byte)
            set cc_fp_product to cc_fp_low * 435
            set cc_fp_new_low to cc_fp_product % 4294967296
            set cc_fp_carry to math.floor(cc_fp_product / 4294967296)
            set cc_fp_new_high to (cc_fp_low % 16777216 * 256 + cc_fp_high * 435 + cc_fp_carry) % 4294967296
            set cc_fp_low to cc_fp_new_low
            set cc_fp_high to cc_fp_new_high
        end
        give back {high: cc_fp_high, low: cc_fp_low}
    end
    to _cc_decimal64(high, low)
        give back decimal.from_number(high) * decimal.from_text("4294967296") + decimal.from_number(low)
    end
    to crc32_bytes(data)
        set cc_crc_data to _cc_bytes_of(data)
        set cc_crc_table to _cc_crc_table()
        set cc_crc_value to 4294967295
        for each cc_crc_byte in cc_crc_data
            set cc_crc_index to _cc_xor8(cc_crc_value % 256, cc_crc_byte)
            set cc_crc_value to _cc_xor32(math.floor(cc_crc_value / 256), cc_crc_table[cc_crc_index])
        end
        give back _cc_xor32(cc_crc_value, 4294967295)
    end
    to crc32_hex(data)
        give back _cc_hex32(crc32_bytes(data))
    end
    to adler32(data)
        set cc_ad_data to _cc_bytes_of(data)
        set cc_ad_a to 1
        set cc_ad_b to 0
        for each cc_ad_byte in cc_ad_data
            set cc_ad_a to (cc_ad_a + cc_ad_byte) % 65521
            set cc_ad_b to (cc_ad_b + cc_ad_a) % 65521
        end
        give back cc_ad_b * 65536 + cc_ad_a
    end
    to fnv1a_64(data)
        set cc_fn_parts to _cc_fnv1a_parts(data)
        give back _cc_decimal64(cc_fn_parts.high, cc_fn_parts.low)
    end
    to fnv1a_64_hex(data)
        set cc_fnh_parts to _cc_fnv1a_parts(data)
        give back _cc_hex32(cc_fnh_parts.high) + _cc_hex32(cc_fnh_parts.low)
    end
    to verify_checksum(data, expected, algorithm)
        set cc_vc_algorithm to "crc32"
        if algorithm is not nothing then
            if not is_text(algorithm) then
                assert(no, "algorithm must be text")
            end
            set cc_vc_algorithm to text.lowercase(text.trim(algorithm))
        end
        if cc_vc_algorithm is "crc32" or cc_vc_algorithm is "crc-32" or cc_vc_algorithm is "ieee" then
            give back crc32_bytes(data) is _cc_expected_crc(expected)
        end
        if cc_vc_algorithm is "adler32" or cc_vc_algorithm is "adler" then
            give back adler32(data) is _cc_expected_crc(expected)
        end
        if cc_vc_algorithm is "fnv1a_64" or cc_vc_algorithm is "fnv1a" or cc_vc_algorithm is "fnv" then
            give back fnv1a_64(data) is _cc_expected_fnv(expected)
        end
        assert(no, "unknown checksum algorithm '" + cc_vc_algorithm + "'")
    end
    export all
end
