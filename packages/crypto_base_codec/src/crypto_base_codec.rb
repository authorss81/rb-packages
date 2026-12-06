// crypto_base_codec - pure Redblue RFC 4648 base codecs.
//
// Public functions:
//   encode_b64url / decode_b64url   URL-safe base64, unpadded by default
//   encode_b64 / decode_b64         standard base64
//   encode_b32 / decode_b32         standard base32
//   encode_b32hex / decode_b32hex   base32hex
//   encode_hex / decode_hex         lowercase hexadecimal
//   is_valid_hex and matching validators for the base codecs
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Decoders accept padded and unpadded input where the RFC allows it and return
// text when the bytes are valid UTF-8, otherwise the byte list is returned.
// A decoder can be asked for an exact output kind with the optional mode
// argument, "text" or "bytes". Invalid input raises a catchable runtime error.
//
// The alphabets, padding rules, and canonical test vectors follow RFC 4648.
// The encoder and decoder shapes are modeled on Go encoding/base64 and
// encoding/base32 (BSD-3-Clause), Python base64 (PSF-2.0), and the Rust
// base64 crate (MIT/Apache-2.0). The implementation is original pure Redblue.
module crypto_base_codec
    set _cbc_hex_digits to "0123456789abcdef"
    set _cbc_b64url_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    set _cbc_b64_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    set _cbc_b32_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
    set _cbc_b32_lower to "abcdefghijklmnopqrstuvwxyz234567"
    set _cbc_b32hex_alphabet to "0123456789ABCDEFGHIJKLMNOPQRSTUV"
    set _cbc_b32hex_lower to "0123456789abcdefghijklmnopqrstuv"
    set _cbc_pow2_table to [1, 2, 4, 8, 16, 32, 64, 128, 256]
    to _cbc_fail(reason)
        assert(no, "crypto_base_codec: " + reason)
        give back nothing
    end
    to _cbc_pow2(exponent)
        give back _cbc_pow2_table[exponent]
    end
    to _cbc_is_byte(value)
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
    to _cbc_bytes(data, label)
        if is_text(data) then
            give back bytes.from_text(data)
        end
        if not is_list(data) then
            _cbc_fail(label + " must be text or a list of byte values")
        end
        set cbc_b_index to 0
        while cbc_b_index < length(data)
            if not _cbc_is_byte(data[cbc_b_index]) then
                _cbc_fail("byte at index " + to_text(cbc_b_index) + " must be a whole number from 0 to 255")
            end
            set cbc_b_index to cbc_b_index + 1
        end
        give back data
    end
    to _cbc_text(value, label)
        if not is_text(value) then
            _cbc_fail(label + " must be text")
        end
        give back value
    end
    to _cbc_output(data, mode)
        if mode is not nothing then
            if not is_text(mode) then
                _cbc_fail("output mode must be text or bytes")
            end
            set cbc_o_mode to text.lowercase(text.trim(mode))
            if cbc_o_mode is "bytes" or cbc_o_mode is "byte" or cbc_o_mode is "list" then
                give back data
            end
            if cbc_o_mode is not "text" and cbc_o_mode is not "string" then
                _cbc_fail("output mode must be text or bytes")
            end
            set cbc_o_text to ""
            set cbc_o_ok to yes
            try
                set cbc_o_text to bytes.text(data)
            catch cbc_o_problem
                set cbc_o_ok to no
            end
            if cbc_o_ok is no then
                _cbc_fail("decoded bytes are not valid UTF-8 text")
            end
            give back cbc_o_text
        end
        set cbc_o_text to ""
        set cbc_o_ok to yes
        try
            set cbc_o_text to bytes.text(data)
        catch cbc_o_problem
            set cbc_o_ok to no
        end
        if cbc_o_ok is yes then
            give back cbc_o_text
        end
        give back data
    end
    to _cbc_pad_flag(pad, default)
        if pad is nothing then
            give back default
        end
        if pad is yes or pad is no then
            give back pad
        end
        if not is_text(pad) then
            _cbc_fail("padding option must be yes, no, or a padding name")
        end
        set cbc_pf_text to text.lowercase(text.trim(pad))
        if cbc_pf_text is "yes" or cbc_pf_text is "true" or cbc_pf_text is "pad" or cbc_pf_text is "padded" or cbc_pf_text is "standard" then
            give back yes
        end
        if cbc_pf_text is "no" or cbc_pf_text is "false" or cbc_pf_text is "raw" or cbc_pf_text is "unpadded" or cbc_pf_text is "nopad" then
            give back no
        end
        _cbc_fail("unknown padding option '" + pad + "'")
    end
    to _cbc_hex_char(value)
        set cbc_hc_high to math.floor(value / 16)
        set cbc_hc_low to value % 16
        give back text.slice(_cbc_hex_digits, cbc_hc_high, 1) + text.slice(_cbc_hex_digits, cbc_hc_low, 1)
    end
    to _cbc_hex_value(character)
        give back text.index_of(_cbc_hex_digits, text.lowercase(character))
    end
    to _cbc_encode_bits(data, alphabet, bits_per_symbol, symbols_per_group, pad)
        set cbc_eb_data to _cbc_bytes(data, "data")
        set cbc_eb_parts to []
        set cbc_eb_chunk to ""
        set cbc_eb_symbols to 0
        set cbc_eb_buffer to 0
        set cbc_eb_bits to 0
        for each cbc_eb_byte in cbc_eb_data
            set cbc_eb_buffer to cbc_eb_buffer * 256 + cbc_eb_byte
            set cbc_eb_bits to cbc_eb_bits + 8
            while cbc_eb_bits >= bits_per_symbol
                set cbc_eb_bits to cbc_eb_bits - bits_per_symbol
                set cbc_eb_divisor to _cbc_pow2(cbc_eb_bits)
                set cbc_eb_symbol to math.floor(cbc_eb_buffer / cbc_eb_divisor) % length(alphabet)
                set cbc_eb_chunk to cbc_eb_chunk + text.slice(alphabet, cbc_eb_symbol, 1)
                set cbc_eb_symbols to cbc_eb_symbols + 1
                if length(cbc_eb_chunk) >= 64 then
                    append("cbc_eb_parts", cbc_eb_chunk)
                    set cbc_eb_chunk to ""
                end
                if cbc_eb_bits is 0 then
                    set cbc_eb_buffer to 0
                else
                    set cbc_eb_buffer to cbc_eb_buffer % cbc_eb_divisor
                end
            end
        end
        if cbc_eb_bits > 0 then
            set cbc_eb_symbol to cbc_eb_buffer * _cbc_pow2(bits_per_symbol - cbc_eb_bits) % length(alphabet)
            set cbc_eb_chunk to cbc_eb_chunk + text.slice(alphabet, cbc_eb_symbol, 1)
            set cbc_eb_symbols to cbc_eb_symbols + 1
        end
        if pad is yes then
            while cbc_eb_symbols % symbols_per_group is not 0
                set cbc_eb_chunk to cbc_eb_chunk + "="
                set cbc_eb_symbols to cbc_eb_symbols + 1
            end
        end
        if cbc_eb_chunk is not "" then
            append("cbc_eb_parts", cbc_eb_chunk)
        end
        give back text.join(cbc_eb_parts, "")
    end
    to _cbc_decode_bits(value, alphabet, bits_per_symbol, symbols_per_group, mode, fold_case, label)
        set cbc_db_text to _cbc_text(value, label)
        set cbc_db_total to length(cbc_db_text)
        set cbc_db_body to cbc_db_text
        set cbc_db_pad to 0
        set cbc_db_equals to text.index_of(cbc_db_text, "=")
        if cbc_db_equals is not nothing then
            set cbc_db_index to cbc_db_equals
            while cbc_db_index < cbc_db_total
                if text.slice(cbc_db_text, cbc_db_index, 1) is not "=" then
                    _cbc_fail(label + " padding must be at the end")
                end
                set cbc_db_index to cbc_db_index + 1
            end
            set cbc_db_body to text.slice(cbc_db_text, 0, cbc_db_equals)
            set cbc_db_pad to cbc_db_total - cbc_db_equals
        end
        set cbc_db_length to length(cbc_db_body)
        set cbc_db_remainder to cbc_db_length % symbols_per_group
        set cbc_db_required to 0
        if cbc_db_remainder is not 0 then
            set cbc_db_required to symbols_per_group - cbc_db_remainder
        end
        if cbc_db_pad is not 0 and cbc_db_pad is not cbc_db_required then
            _cbc_fail(label + " has incorrect padding")
        end
        set cbc_db_leftover to cbc_db_length * bits_per_symbol % 8
        if cbc_db_leftover >= bits_per_symbol then
            _cbc_fail(label + " has an invalid length")
        end
        set cbc_db_output to []
        set cbc_db_buffer to 0
        set cbc_db_bits to 0
        set cbc_db_index to 0
        while cbc_db_index < cbc_db_length
            set cbc_db_character to text.slice(cbc_db_body, cbc_db_index, 1)
            if fold_case is yes then
                set cbc_db_character to text.lowercase(cbc_db_character)
            end
            set cbc_db_digit to text.index_of(alphabet, cbc_db_character)
            if cbc_db_digit is nothing then
                _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_index))
            end
            set cbc_db_buffer to cbc_db_buffer * _cbc_pow2(bits_per_symbol) + cbc_db_digit
            set cbc_db_bits to cbc_db_bits + bits_per_symbol
            if cbc_db_bits >= 8 then
                set cbc_db_bits to cbc_db_bits - 8
                set cbc_db_divisor to _cbc_pow2(cbc_db_bits)
                set cbc_db_byte to math.floor(cbc_db_buffer / cbc_db_divisor) % 256
                append("cbc_db_output", cbc_db_byte)
                if cbc_db_bits is 0 then
                    set cbc_db_buffer to 0
                else
                    set cbc_db_buffer to cbc_db_buffer % cbc_db_divisor
                end
            end
            set cbc_db_index to cbc_db_index + 1
        end
        if cbc_db_bits > 0 and cbc_db_buffer is not 0 then
            _cbc_fail(label + " has non-zero trailing bits")
        end
        give back _cbc_output(cbc_db_output, mode)
    end
    to encode_hex(data, style)
        set cbc_eh_data to _cbc_bytes(data, "data")
        set cbc_eh_upper to no
        if style is not nothing then
            if style is yes then
                set cbc_eh_upper to yes
            else if is_text(style) then
                set cbc_eh_style to text.lowercase(text.trim(style))
                if cbc_eh_style is "upper" or cbc_eh_style is "uppercase" or cbc_eh_style is "yes" then
                    set cbc_eh_upper to yes
                else if cbc_eh_style is not "lower" and cbc_eh_style is not "lowercase" and cbc_eh_style is not "no" then
                    _cbc_fail("hex style must be lower or upper")
                end
            else
                _cbc_fail("hex style must be lower or upper")
            end
        end
        set cbc_eh_parts to []
        set cbc_eh_chunk to ""
        for each cbc_eh_byte in cbc_eh_data
            set cbc_eh_pair to _cbc_hex_char(cbc_eh_byte)
            if cbc_eh_upper is yes then
                set cbc_eh_pair to uppercase(cbc_eh_pair)
            end
            set cbc_eh_chunk to cbc_eh_chunk + cbc_eh_pair
            if length(cbc_eh_chunk) >= 64 then
                append("cbc_eh_parts", cbc_eh_chunk)
                set cbc_eh_chunk to ""
            end
        end
        if cbc_eh_chunk is not "" then
            append("cbc_eh_parts", cbc_eh_chunk)
        end
        give back text.join(cbc_eh_parts, "")
    end
    to decode_hex(value, mode)
        set cbc_dh_text to _cbc_text(value, "hex text")
        if length(cbc_dh_text) % 2 is not 0 then
            _cbc_fail("hex text must have an even number of digits")
        end
        set cbc_dh_output to []
        set cbc_dh_index to 0
        while cbc_dh_index < length(cbc_dh_text)
            set cbc_dh_high to _cbc_hex_value(text.slice(cbc_dh_text, cbc_dh_index, 1))
            set cbc_dh_low to _cbc_hex_value(text.slice(cbc_dh_text, cbc_dh_index + 1, 1))
            if cbc_dh_high is nothing or cbc_dh_low is nothing then
                _cbc_fail("hex text has an invalid digit at position " + to_text(cbc_dh_index))
            end
            append("cbc_dh_output", cbc_dh_high * 16 + cbc_dh_low)
            set cbc_dh_index to cbc_dh_index + 2
        end
        give back _cbc_output(cbc_dh_output, mode)
    end
    to is_valid_hex(value)
        if not is_text(value) then
            give back no
        end
        if length(value) % 2 is not 0 then
            give back no
        end
        set cbc_ivh_index to 0
        while cbc_ivh_index < length(value)
            if _cbc_hex_value(text.slice(value, cbc_ivh_index, 1)) is nothing then
                give back no
            end
            set cbc_ivh_index to cbc_ivh_index + 1
        end
        give back yes
    end
    to encode_b64url(data, pad)
        give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, _cbc_pad_flag(pad, no))
    end
    to decode_b64url(value, mode)
        give back _cbc_decode_bits(value, _cbc_b64url_alphabet, 6, 4, mode, no, "base64url text")
    end
    to encode_b64url_padded(data)
        give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, yes)
    end
    to decode_b64url_bytes(value)
        give back _cbc_decode_bits(value, _cbc_b64url_alphabet, 6, 4, "bytes", no, "base64url text")
    end
    to encode_b64(data, pad)
        give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, _cbc_pad_flag(pad, yes))
    end
    to decode_b64(value, mode)
        give back _cbc_decode_bits(value, _cbc_b64_alphabet, 6, 4, mode, no, "base64 text")
    end
    to decode_b64_bytes(value)
        give back _cbc_decode_bits(value, _cbc_b64_alphabet, 6, 4, "bytes", no, "base64 text")
    end
    to encode_b32(data, pad)
        give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, _cbc_pad_flag(pad, yes))
    end
    to decode_b32(value, mode)
        give back _cbc_decode_bits(value, _cbc_b32_lower, 5, 8, mode, yes, "base32 text")
    end
    to decode_b32_bytes(value)
        give back _cbc_decode_bits(value, _cbc_b32_lower, 5, 8, "bytes", yes, "base32 text")
    end
    to encode_b32hex(data, pad)
        give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, _cbc_pad_flag(pad, yes))
    end
    to decode_b32hex(value, mode)
        give back _cbc_decode_bits(value, _cbc_b32hex_lower, 5, 8, mode, yes, "base32hex text")
    end
    to decode_b32hex_bytes(value)
        give back _cbc_decode_bits(value, _cbc_b32hex_lower, 5, 8, "bytes", yes, "base32hex text")
    end
    to _cbc_valid_bits(value, alphabet, bits_per_symbol, symbols_per_group, fold_case, label)
        if not is_text(value) then
            give back no
        end
        set cbc_vb_ok to yes
        try
            if _cbc_decode_bits(value, alphabet, bits_per_symbol, symbols_per_group, "bytes", fold_case, label) is not nothing then
                set cbc_vb_ok to yes
            end
        catch cbc_vb_problem
            set cbc_vb_ok to no
        end
        give back cbc_vb_ok
    end
    to is_valid_b64url(value)
        give back _cbc_valid_bits(value, _cbc_b64url_alphabet, 6, 4, no, "base64url text")
    end
    to is_valid_b64(value)
        give back _cbc_valid_bits(value, _cbc_b64_alphabet, 6, 4, no, "base64 text")
    end
    to is_valid_b32(value)
        give back _cbc_valid_bits(value, _cbc_b32_lower, 5, 8, yes, "base32 text")
    end
    to is_valid_b32hex(value)
        give back _cbc_valid_bits(value, _cbc_b32hex_lower, 5, 8, yes, "base32hex text")
    end
    to encode_base64url(data, pad)
        give back encode_b64url(data, pad)
    end
    to decode_base64url(value, mode)
        give back decode_b64url(value, mode)
    end
    to encode_base64(data, pad)
        give back encode_b64(data, pad)
    end
    to decode_base64(value, mode)
        give back decode_b64(value, mode)
    end
    to encode_base32(data, pad)
        give back encode_b32(data, pad)
    end
    to decode_base32(value, mode)
        give back decode_b32(value, mode)
    end
    to encode_base32hex(data, pad)
        give back encode_b32hex(data, pad)
    end
    to decode_base32hex(value, mode)
        give back decode_b32hex(value, mode)
    end
    export all
end
