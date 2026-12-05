// data_uuid_parse - pure Redblue UUID parsing and formatting.
//
// A UUID is represented as a list of sixteen byte values from 0 to 255.
// uuid_parse accepts canonical 8-4-4-4-12 text, compact 32-digit hex, a
// braced form, and the RFC 8141 urn:uuid form. uuid_format accepts either
// text or a byte list and always returns lowercase canonical text.
// uuid_version reads the 4-bit version field, and uuid_is_nil reports
// whether every one of the 128 bits is zero.
//
// The layout follows RFC 9562 (which obsoletes RFC 4122) and the parsing
// behaviour is informed by Python's uuid module, Go's google/uuid package,
// and the Rust uuid crate.

module data_uuid_parse
    constant DUP_HEX to "0123456789abcdef"

    to _dup_hex_value(character)
        give back text.index_of(DUP_HEX, character)
    end

    to _dup_hex_text(value)
        if not is_text(value) then
            give back nothing
        end
        set dup_body to text.trim(value)
        if length(dup_body) is 0 then
            give back nothing
        end
        set dup_lower to lowercase(dup_body)
        if length(dup_lower) >= 9 then
            if text.slice(dup_lower, 0, 9) is "urn:uuid:" then
                set dup_lower to text.slice(dup_lower, 9, length(dup_lower) - 9)
            end
        end
        set dup_length to length(dup_lower)
        if dup_length >= 2 then
            if text.slice(dup_lower, 0, 1) is "{" and text.slice(dup_lower, dup_length - 1, 1) is "}" then
                set dup_lower to text.slice(dup_lower, 1, dup_length - 2)
                set dup_length to length(dup_lower)
            end
        end
        if dup_length is 32 then
            set dup_hex to ""
            set dup_index to 0
            while dup_index < 32
                if _dup_hex_value(text.slice(dup_lower, dup_index, 1)) is nothing then
                    give back nothing
                end
                set dup_hex to dup_hex + text.slice(dup_lower, dup_index, 1)
                set dup_index to dup_index + 1
            end
            give back dup_hex
        end
        if dup_length is not 36 then
            give back nothing
        end
        set dup_hex to ""
        set dup_index to 0
        while dup_index < 36
            if dup_index is 8 or dup_index is 13 or dup_index is 18 or dup_index is 23 then
                if text.slice(dup_lower, dup_index, 1) is not "-" then
                    give back nothing
                end
            else
                if _dup_hex_value(text.slice(dup_lower, dup_index, 1)) is nothing then
                    give back nothing
                end
                set dup_hex to dup_hex + text.slice(dup_lower, dup_index, 1)
            end
            set dup_index to dup_index + 1
        end
        give back dup_hex
    end

    to _dup_bytes_from_hex(hex_text)
        set dup_bytes to []
        set dup_index to 0
        while dup_index < 32
            set dup_high to _dup_hex_value(text.slice(hex_text, dup_index, 1))
            set dup_low to _dup_hex_value(text.slice(hex_text, dup_index + 1, 1))
            if dup_high is nothing or dup_low is nothing then
                give back nothing
            end
            set dup_bytes to push(dup_bytes, dup_high * 16 + dup_low)
            set dup_index to dup_index + 2
        end
        give back dup_bytes
    end

    to _dup_parse_text(value)
        set dup_parse_hex to _dup_hex_text(value)
        if dup_parse_hex is nothing then
            give back nothing
        end
        give back _dup_bytes_from_hex(dup_parse_hex)
    end

    to _dup_normalize_bytes(value)
        if is_text(value) then
            give back _dup_parse_text(value)
        end
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 16 then
            give back nothing
        end
        set dup_normalized to []
        for each dup_item in value
            if not is_number(dup_item) then
                give back nothing
            end
            if dup_item is not math.floor(dup_item) then
                give back nothing
            end
            if dup_item < 0 or dup_item > 255 then
                give back nothing
            end
            set dup_normalized to push(dup_normalized, dup_item)
        end
        give back dup_normalized
    end

    to _dup_byte_to_hex(value)
        set dup_high to math.floor(value / 16)
        set dup_low to value % 16
        give back text.slice(DUP_HEX, dup_high, 1) + text.slice(DUP_HEX, dup_low, 1)
    end

    to uuid_parse(value)
        give back _dup_parse_text(value)
    end

    to uuid_format(value)
        set dup_format_bytes to _dup_normalize_bytes(value)
        if dup_format_bytes is nothing then
            give back nothing
        end
        set dup_format_hex to ""
        for each dup_format_byte in dup_format_bytes
            set dup_format_hex to dup_format_hex + _dup_byte_to_hex(dup_format_byte)
        end
        give back text.slice(dup_format_hex, 0, 8) + "-" + text.slice(dup_format_hex, 8, 4) + "-" + text.slice(dup_format_hex, 12, 4) + "-" + text.slice(dup_format_hex, 16, 4) + "-" + text.slice(dup_format_hex, 20, 12)
    end

    to uuid_version(value)
        set dup_version_bytes to _dup_normalize_bytes(value)
        if dup_version_bytes is nothing then
            give back nothing
        end
        give back math.floor(dup_version_bytes[6] / 16)
    end

    to uuid_is_nil(value)
        set dup_nil_bytes to _dup_normalize_bytes(value)
        if dup_nil_bytes is nothing then
            give back no
        end
        for each dup_nil_byte in dup_nil_bytes
            if dup_nil_byte is not 0 then
                give back no
            end
        end
        give back yes
    end

    export uuid_parse, uuid_format, uuid_version, uuid_is_nil
end
