// crypto_base58 - pure Redblue Base58 and Base58Check codecs.
//
// Public functions:
//   base58_encode / base58_decode              Bitcoin Base58 alphabet
//   base58check_encode / base58check_decode    Base58 with a 4-byte checksum
//   base58_decode_bytes / base58check_decode_bytes
//   is_valid_base58 / is_valid_base58check
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Decoders return text when the decoded bytes are valid UTF-8, otherwise the
// byte list is returned. Pass "text" or "bytes" as the optional mode argument
// to require one exact output kind. Invalid input raises a catchable error.
//
// The alphabet and leading-zero rules are the Bitcoin Base58 convention used
// by Bitcoin Core (MIT), the Python base58 package (MIT), the Rust bs58 crate
// (MIT/Apache-2.0), and the Go btcutil/base58 package (ISC). Base58Check adds
// the first four bytes of SHA-256(SHA-256(payload)) as a checksum. The
// implementation is original pure Redblue and uses only byte-array arithmetic.
module crypto_base58
    set _b58_alphabet to "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
    set _b58_max_text to 4160
    set _b58_max_bytes to 3000
    set _b58_chunk_size to 7
    set _b58_chunk_divisor to 2207984167552
    to _b58_fail(reason)
        assert(no, "crypto_base58: " + reason)
        give back nothing
    end
    to _b58_is_byte(value)
        if not is_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _b58_bytes(data, label)
        if is_text(data) then
            if length(data) > _b58_max_bytes then
                _b58_fail(label + " must be at most " + to_text(_b58_max_bytes) + " bytes")
            end
            set b58_b_text to bytes.from_text(data)
            if length(b58_b_text) > _b58_max_bytes then
                _b58_fail(label + " must be at most " + to_text(_b58_max_bytes) + " bytes")
            end
            give back b58_b_text
        end
        if not is_list(data) then
            _b58_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _b58_max_bytes then
            _b58_fail(label + " must be at most " + to_text(_b58_max_bytes) + " bytes")
        end
        set b58_b_result to []
        set b58_b_index to 0
        while b58_b_index < length(data)
            if not _b58_is_byte(data[b58_b_index]) then
                _b58_fail("byte at index " + to_text(b58_b_index) + " must be a whole number from 0 to 255")
            end
            append("b58_b_result", data[b58_b_index])
            set b58_b_index to b58_b_index + 1
        end
        give back b58_b_result
    end
    to _b58_text(value, label)
        if not is_text(value) then
            _b58_fail(label + " must be text")
        end
        give back value
    end
    to _b58_output(data, mode)
        if mode is not nothing then
            if not is_text(mode) then
                _b58_fail("output mode must be text or bytes")
            end
            set b58_o_mode to text.lowercase(text.trim(mode))
            if b58_o_mode is "bytes" or b58_o_mode is "byte" or b58_o_mode is "list" then
                give back data
            end
            if b58_o_mode is not "text" and b58_o_mode is not "string" then
                _b58_fail("output mode must be text or bytes")
            end
            set b58_o_text to ""
            set b58_o_ok to yes
            try
                set b58_o_text to bytes.text(data)
            catch b58_o_problem
                set b58_o_ok to no
            end
            if b58_o_ok is no then
                _b58_fail("decoded bytes are not valid UTF-8 text")
            end
            give back b58_o_text
        end
        set b58_o_text to ""
        set b58_o_ok to yes
        try
            set b58_o_text to bytes.text(data)
        catch b58_o_problem
            set b58_o_ok to no
        end
        if b58_o_ok is yes then
            give back b58_o_text
        end
        give back data
    end
    to _b58_encode_bytes(data)
        set b58_e_zeros to 0
        while b58_e_zeros < length(data)
            if data[b58_e_zeros] is not 0 then
                break
            end
            set b58_e_zeros to b58_e_zeros + 1
        end
        set b58_e_body to []
        set b58_e_start to b58_e_zeros
        while b58_e_start < length(data)
            append("b58_e_body", data[b58_e_start])
            set b58_e_start to b58_e_start + 1
        end
        set b58_e_digits to []
        while length(b58_e_body) > 0
            set b58_e_quotient to []
            set b58_e_remainder to 0
            set b58_e_index to 0
            while b58_e_index < length(b58_e_body)
                set b58_e_accumulator to b58_e_remainder * 256 + b58_e_body[b58_e_index]
                set b58_e_quotient_digit to math.floor(b58_e_accumulator / _b58_chunk_divisor)
                set b58_e_remainder to b58_e_accumulator % _b58_chunk_divisor
                if length(b58_e_quotient) > 0 or b58_e_quotient_digit is not 0 then
                    append("b58_e_quotient", b58_e_quotient_digit)
                end
                set b58_e_index to b58_e_index + 1
            end
            if length(b58_e_quotient) is 0 then
                while b58_e_remainder > 0
                    append("b58_e_digits", b58_e_remainder % 58)
                    set b58_e_remainder to math.floor(b58_e_remainder / 58)
                end
            else
                set b58_e_digit_count to 0
                while b58_e_digit_count < _b58_chunk_size
                    append("b58_e_digits", b58_e_remainder % 58)
                    set b58_e_remainder to math.floor(b58_e_remainder / 58)
                    set b58_e_digit_count to b58_e_digit_count + 1
                end
            end
            set b58_e_body to b58_e_quotient
        end
        set b58_e_parts to []
        set b58_e_chunk to ""
        set b58_e_prefix to 0
        while b58_e_prefix < b58_e_zeros
            set b58_e_chunk to b58_e_chunk + "1"
            if length(b58_e_chunk) >= 64 then
                append("b58_e_parts", b58_e_chunk)
                set b58_e_chunk to ""
            end
            set b58_e_prefix to b58_e_prefix + 1
        end
        set b58_e_digit_index to length(b58_e_digits) - 1
        while b58_e_digit_index >= 0
            set b58_e_symbol to text.slice(_b58_alphabet, b58_e_digits[b58_e_digit_index], 1)
            set b58_e_chunk to b58_e_chunk + b58_e_symbol
            if length(b58_e_chunk) >= 64 then
                append("b58_e_parts", b58_e_chunk)
                set b58_e_chunk to ""
            end
            set b58_e_digit_index to b58_e_digit_index - 1
        end
        if b58_e_chunk is not "" then
            append("b58_e_parts", b58_e_chunk)
        end
        give back text.join(b58_e_parts, "")
    end
    to _b58_decode_bytes(value, label)
        set b58_d_text to _b58_text(value, label)
        set b58_d_length to length(b58_d_text)
        if b58_d_length > _b58_max_text then
            _b58_fail(label + " must be at most " + to_text(_b58_max_text) + " characters")
        end
        set b58_d_zeros to 0
        while b58_d_zeros < b58_d_length
            if text.slice(b58_d_text, b58_d_zeros, 1) is not "1" then
                break
            end
            set b58_d_zeros to b58_d_zeros + 1
        end
        set b58_d_little to []
        set b58_d_index to b58_d_zeros
        while b58_d_index < b58_d_length
            set b58_d_chunk_length to _b58_chunk_size
            if b58_d_length - b58_d_index < b58_d_chunk_length then
                set b58_d_chunk_length to b58_d_length - b58_d_index
            end
            set b58_d_chunk_value to 0
            set b58_d_chunk_index to 0
            while b58_d_chunk_index < b58_d_chunk_length
                set b58_d_character to text.slice(b58_d_text, b58_d_index + b58_d_chunk_index, 1)
                set b58_d_digit to text.index_of(_b58_alphabet, b58_d_character)
                if b58_d_digit is nothing then
                    _b58_fail(label + " has an invalid character at position " + to_text(b58_d_index + b58_d_chunk_index))
                end
                set b58_d_chunk_value to b58_d_chunk_value * 58 + b58_d_digit
                set b58_d_chunk_index to b58_d_chunk_index + 1
            end
            set b58_d_multiplier to 1
            set b58_d_multiplier_index to 0
            while b58_d_multiplier_index < b58_d_chunk_length
                set b58_d_multiplier to b58_d_multiplier * 58
                set b58_d_multiplier_index to b58_d_multiplier_index + 1
            end
            set b58_d_carry to b58_d_chunk_value
            set b58_d_updated to []
            set b58_d_inner to 0
            while b58_d_inner < length(b58_d_little)
                set b58_d_accumulator to b58_d_little[b58_d_inner] * b58_d_multiplier + b58_d_carry
                append("b58_d_updated", b58_d_accumulator % 256)
                set b58_d_carry to math.floor(b58_d_accumulator / 256)
                set b58_d_inner to b58_d_inner + 1
            end
            while b58_d_carry > 0
                append("b58_d_updated", b58_d_carry % 256)
                set b58_d_carry to math.floor(b58_d_carry / 256)
            end
            set b58_d_little to b58_d_updated
            set b58_d_index to b58_d_index + b58_d_chunk_length
        end
        set b58_d_result to []
        set b58_d_prefix to 0
        while b58_d_prefix < b58_d_zeros
            append("b58_d_result", 0)
            set b58_d_prefix to b58_d_prefix + 1
        end
        set b58_d_byte_index to length(b58_d_little) - 1
        while b58_d_byte_index >= 0
            append("b58_d_result", b58_d_little[b58_d_byte_index])
            set b58_d_byte_index to b58_d_byte_index - 1
        end
        give back b58_d_result
    end
    to _b58_sha256(data)
        give back hex.decode(hash.sha256(data))
    end
    to _b58_checksum(data)
        set b58_c_first to _b58_sha256(data)
        set b58_c_second to _b58_sha256(b58_c_first)
        set b58_c_result to []
        set b58_c_index to 0
        while b58_c_index < 4
            set b58_c_result to push(b58_c_result, b58_c_second[b58_c_index])
            set b58_c_index to b58_c_index + 1
        end
        give back b58_c_result
    end
    to _b58_checksum_matches(expected, actual)
        set b58_cm_difference to 0
        set b58_cm_index to 0
        while b58_cm_index < 4
            set b58_cm_delta to expected[b58_cm_index] - actual[b58_cm_index]
            set b58_cm_difference to b58_cm_difference + b58_cm_delta * b58_cm_delta
            set b58_cm_index to b58_cm_index + 1
        end
        if b58_cm_difference is 0 then
            give back yes
        end
        give back no
    end
    to base58_encode(data)
        give back _b58_encode_bytes(_b58_bytes(data, "data"))
    end
    to base58_decode(value, mode)
        give back _b58_output(_b58_decode_bytes(value, "base58 text"), mode)
    end
    to base58_decode_bytes(value)
        give back _b58_decode_bytes(value, "base58 text")
    end
    to base58check_encode(data)
        set b58_ce_payload to _b58_bytes(data, "data")
        set b58_ce_checksum to _b58_checksum(b58_ce_payload)
        set b58_ce_full to chain(b58_ce_payload, b58_ce_checksum)
        give back _b58_encode_bytes(b58_ce_full)
    end
    to base58check_decode(value, mode)
        set b58_cd_raw to _b58_decode_bytes(value, "Base58Check text")
        if length(b58_cd_raw) < 4 then
            _b58_fail("Base58Check value must contain a payload and a 4-byte checksum")
        end
        set b58_cd_payload_end to length(b58_cd_raw) - 4
        set b58_cd_payload to take(b58_cd_raw, b58_cd_payload_end)
        set b58_cd_actual to skip(b58_cd_raw, b58_cd_payload_end)
        set b58_cd_expected to _b58_checksum(b58_cd_payload)
        if not _b58_checksum_matches(b58_cd_expected, b58_cd_actual) then
            _b58_fail("Base58Check checksum mismatch")
        end
        give back _b58_output(b58_cd_payload, mode)
    end
    to base58check_decode_bytes(value)
        give back base58check_decode(value, "bytes")
    end
    to is_valid_base58(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > _b58_max_text then
            give back no
        end
        set b58_vb_index to 0
        while b58_vb_index < length(value)
            set b58_vb_character to text.slice(value, b58_vb_index, 1)
            if text.index_of(_b58_alphabet, b58_vb_character) is nothing then
                give back no
            end
            set b58_vb_index to b58_vb_index + 1
        end
        give back yes
    end
    to is_valid_base58check(value)
        if not is_text(value) then
            give back no
        end
        if length(value) > _b58_max_text then
            give back no
        end
        set b58_vc_ok to yes
        try
            base58check_decode(value, "bytes")
        catch b58_vc_problem
            set b58_vc_ok to no
        end
        give back b58_vc_ok
    end
    export all
end
