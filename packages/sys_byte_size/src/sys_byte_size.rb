// sys_byte_size — human-readable byte size parsing and formatting.
//
// Values are represented in bytes. Both SI decimal units (KB = 1000) and
// IEC binary units (KiB = 1024) are understood, along with explicit bit
// units such as Kbit and Kibit. The implementation is original pure Redblue;
// its unit semantics are modelled on the `bytes`/`humanfriendly`/`humansize`
// family of MIT-licensed size helpers.
module sys_byte_size
    constant SI_BYTE_UNITS to ["B", "KB", "MB", "GB", "TB", "PB", "EB", "ZB", "YB"]
    constant IEC_BYTE_UNITS to ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB", "ZiB", "YiB"]
    constant SI_BIT_UNITS to ["bit", "Kbit", "Mbit", "Gbit", "Tbit", "Pbit", "Ebit", "Zbit", "Ybit"]
    constant IEC_BIT_UNITS to ["bit", "Kibit", "Mibit", "Gibit", "Tibit", "Pibit", "Eibit", "Zibit", "Yibit"]
    to _sbs_fail(reason)
        assert(no, "sys_byte_size: " + reason)
        give back nothing
    end
    to _sbs_is_digit(character)
        if is_text(character) then
            if length(character) is 1 then
                give back text.index_of("0123456789", character) is not nothing
            end
        end
        give back no
    end
    to _sbs_info(kind, factor, symbol)
        give back {kind: kind, bytes: factor, bits: factor * 8, symbol: symbol}
    end
    to _sbs_unit_info(unit)
        if not is_text(unit) then
            _sbs_fail("unit must be text")
        end
        set sbs_u to lowercase(trim(unit))
        set sbs_u to text.replace(sbs_u, " ", "")
        set sbs_u to text.replace(sbs_u, "_", "")
        set sbs_u to text.replace(sbs_u, "-", "")
        if length(sbs_u) > 1 then
            if ends_with(sbs_u, "s") then
                set sbs_u to text.slice(sbs_u, 0, length(sbs_u) - 1)
            end
        end
        if sbs_u is "" or sbs_u is "b" or sbs_u is "byte" then
            give back _sbs_info("byte", 1, "B")
        end
        if sbs_u is "k" or sbs_u is "kb" or sbs_u is "kilobyte" then
            give back _sbs_info("byte", 1000, "KB")
        end
        if sbs_u is "m" or sbs_u is "mb" or sbs_u is "megabyte" then
            give back _sbs_info("byte", 1000000, "MB")
        end
        if sbs_u is "g" or sbs_u is "gb" or sbs_u is "gigabyte" then
            give back _sbs_info("byte", 1000000000, "GB")
        end
        if sbs_u is "t" or sbs_u is "tb" or sbs_u is "terabyte" then
            give back _sbs_info("byte", 1000000000000, "TB")
        end
        if sbs_u is "p" or sbs_u is "pb" or sbs_u is "petabyte" then
            give back _sbs_info("byte", 1000000000000000, "PB")
        end
        if sbs_u is "e" or sbs_u is "eb" or sbs_u is "exabyte" then
            give back _sbs_info("byte", math.pow(1000, 6), "EB")
        end
        if sbs_u is "z" or sbs_u is "zb" or sbs_u is "zettabyte" then
            give back _sbs_info("byte", math.pow(1000, 7), "ZB")
        end
        if sbs_u is "y" or sbs_u is "yb" or sbs_u is "yottabyte" then
            give back _sbs_info("byte", math.pow(1000, 8), "YB")
        end
        if sbs_u is "ki" or sbs_u is "kib" or sbs_u is "kibibyte" then
            give back _sbs_info("byte", 1024, "KiB")
        end
        if sbs_u is "mi" or sbs_u is "mib" or sbs_u is "mebibyte" then
            give back _sbs_info("byte", 1048576, "MiB")
        end
        if sbs_u is "gi" or sbs_u is "gib" or sbs_u is "gibibyte" then
            give back _sbs_info("byte", 1073741824, "GiB")
        end
        if sbs_u is "ti" or sbs_u is "tib" or sbs_u is "tebibyte" then
            give back _sbs_info("byte", 1099511627776, "TiB")
        end
        if sbs_u is "pi" or sbs_u is "pib" or sbs_u is "pebibyte" then
            give back _sbs_info("byte", 1125899906842624, "PiB")
        end
        if sbs_u is "ei" or sbs_u is "eib" or sbs_u is "exbibyte" then
            give back _sbs_info("byte", math.pow(1024, 6), "EiB")
        end
        if sbs_u is "zi" or sbs_u is "zib" or sbs_u is "zebibyte" then
            give back _sbs_info("byte", math.pow(1024, 7), "ZiB")
        end
        if sbs_u is "yi" or sbs_u is "yib" or sbs_u is "yobibyte" then
            give back _sbs_info("byte", math.pow(1024, 8), "YiB")
        end
        if sbs_u is "bit" then
            give back _sbs_info("bit", 0.125, "bit")
        end
        if sbs_u is "kbit" or sbs_u is "kilobit" then
            give back _sbs_info("bit", 125, "Kbit")
        end
        if sbs_u is "mbit" or sbs_u is "megabit" then
            give back _sbs_info("bit", 125000, "Mbit")
        end
        if sbs_u is "gbit" or sbs_u is "gigabit" then
            give back _sbs_info("bit", 125000000, "Gbit")
        end
        if sbs_u is "tbit" or sbs_u is "terabit" then
            give back _sbs_info("bit", 125000000000, "Tbit")
        end
        if sbs_u is "pbit" or sbs_u is "petabit" then
            give back _sbs_info("bit", 125000000000000, "Pbit")
        end
        if sbs_u is "ebit" or sbs_u is "exabit" then
            give back _sbs_info("bit", math.pow(1000, 6) / 8, "Ebit")
        end
        if sbs_u is "zbit" or sbs_u is "zettabit" then
            give back _sbs_info("bit", math.pow(1000, 7) / 8, "Zbit")
        end
        if sbs_u is "ybit" or sbs_u is "yottabit" then
            give back _sbs_info("bit", math.pow(1000, 8) / 8, "Ybit")
        end
        if sbs_u is "kibit" or sbs_u is "kibibit" then
            give back _sbs_info("bit", 128, "Kibit")
        end
        if sbs_u is "mibit" or sbs_u is "mebibit" then
            give back _sbs_info("bit", 131072, "Mibit")
        end
        if sbs_u is "gibit" or sbs_u is "gibibit" then
            give back _sbs_info("bit", 134217728, "Gibit")
        end
        if sbs_u is "tibit" or sbs_u is "tebibit" then
            give back _sbs_info("bit", 137438953472, "Tibit")
        end
        if sbs_u is "pibit" or sbs_u is "pebibit" then
            give back _sbs_info("bit", 140737488355328, "Pibit")
        end
        if sbs_u is "eibit" or sbs_u is "exbibit" then
            give back _sbs_info("bit", math.pow(1024, 6) / 8, "Eibit")
        end
        if sbs_u is "zibit" or sbs_u is "zebibit" then
            give back _sbs_info("bit", math.pow(1024, 7) / 8, "Zibit")
        end
        if sbs_u is "yibit" or sbs_u is "yobibit" then
            give back _sbs_info("bit", math.pow(1024, 8) / 8, "Yibit")
        end
        _sbs_fail("unknown size unit '" + trim(unit) + "'")
        give back _sbs_info("byte", 1, "B")
    end
    to _sbs_parse_parts(source)
        if is_number(source) then
            give back {value: source, unit: ""}
        end
        if not is_text(source) then
            _sbs_fail("size must be text or a number")
        end
        set sbs_source to trim(source)
        if length(sbs_source) is 0 then
            _sbs_fail("size must not be empty")
        end
        set sbs_total to length(sbs_source)
        set sbs_index to 0
        set sbs_first to text.slice(sbs_source, 0, 1)
        if sbs_first is "+" or sbs_first is "-" then
            set sbs_index to 1
        end
        set sbs_seen_digit to no
        while sbs_index < sbs_total
            set sbs_character to text.slice(sbs_source, sbs_index, 1)
            if _sbs_is_digit(sbs_character) then
                set sbs_seen_digit to yes
                set sbs_index to sbs_index + 1
            else if sbs_character is "." then
                set sbs_index to sbs_index + 1
            else if sbs_character is "e" or sbs_character is "E" then
                set sbs_lookahead to sbs_index + 1
                if sbs_lookahead < sbs_total then
                    set sbs_sign_character to text.slice(sbs_source, sbs_lookahead, 1)
                    if sbs_sign_character is "+" or sbs_sign_character is "-" then
                        set sbs_lookahead to sbs_lookahead + 1
                    end
                end
                if sbs_lookahead < sbs_total then
                    if _sbs_is_digit(text.slice(sbs_source, sbs_lookahead, 1)) then
                        set sbs_index to sbs_lookahead + 1
                        while sbs_index < sbs_total
                            if _sbs_is_digit(text.slice(sbs_source, sbs_index, 1)) then
                                set sbs_index to sbs_index + 1
                            else
                                break
                            end
                        end
                    else
                        break
                    end
                else
                    break
                end
            else
                break
            end
        end
        if not sbs_seen_digit then
            _sbs_fail("size must start with a number")
        end
        set sbs_number_text to text.slice(sbs_source, 0, sbs_index)
        if sbs_first is "+" then
            set sbs_number_text to text.slice(sbs_source, 1, sbs_index - 1)
        end
        if length(sbs_number_text) is 0 then
            _sbs_fail("size must start with a number")
        end
        set sbs_number_value to to_number(sbs_number_text)
        if not is_number(sbs_number_value) then
            _sbs_fail("size must contain a valid number")
        end
        set sbs_unit_text to trim(text.slice(sbs_source, sbs_index, sbs_total - sbs_index))
        give back {value: sbs_number_value, unit: sbs_unit_text}
    end
    to parse_size(source)
        set sbs_parts to _sbs_parse_parts(source)
        set sbs_unit to _sbs_unit_info(sbs_parts.unit)
        give back sbs_parts.value * sbs_unit.bytes
    end
    to _sbs_has_unit(unit)
        if unit is nothing then
            give back no
        end
        if is_text(unit) then
            if trim(unit) is "" then
                give back no
            end
        end
        give back yes
    end
    to to_bytes(value, unit)
        if is_text(value) then
            set sbs_parts to _sbs_parse_parts(value)
            if _sbs_has_unit(unit) then
                if sbs_parts.unit is "" then
                    set sbs_target_unit to _sbs_unit_info(unit)
                    give back sbs_parts.value * sbs_target_unit.bytes
                end
            end
            give back parse_size(value)
        end
        if is_record(value) then
            if "bytes" is in keys(value) then
                if not is_number(value.bytes) then
                    _sbs_fail("bytes field must be a number")
                end
                give back value.bytes
            end
            if "value" is in keys(value) then
                set sbs_record_unit to ""
                if "unit" is in keys(value) then
                    set sbs_record_unit to value.unit
                end
                if _sbs_has_unit(sbs_record_unit) then
                    set sbs_record_info to _sbs_unit_info(sbs_record_unit)
                    give back value.value * sbs_record_info.bytes
                end
                if not is_number(value.value) then
                    _sbs_fail("value field must be a number when no unit is given")
                end
                give back value.value
            end
            _sbs_fail("size record needs a bytes or value field")
        end
        if not is_number(value) then
            _sbs_fail("size must be text, a number, or a size record")
        end
        if _sbs_has_unit(unit) then
            set sbs_target_unit to _sbs_unit_info(unit)
            give back value * sbs_target_unit.bytes
        end
        give back value
    end
    to to_bits(value, unit)
        if is_text(value) then
            set sbs_parts to _sbs_parse_parts(value)
            if _sbs_has_unit(unit) then
                if sbs_parts.unit is "" then
                    set sbs_target_unit to _sbs_unit_info(unit)
                    give back sbs_parts.value * sbs_target_unit.bits
                end
            end
            give back parse_size(value) * 8
        end
        if is_record(value) then
            if "bits" is in keys(value) then
                if not is_number(value.bits) then
                    _sbs_fail("bits field must be a number")
                end
                give back value.bits
            end
            if "bytes" is in keys(value) then
                if not is_number(value.bytes) then
                    _sbs_fail("bytes field must be a number")
                end
                give back value.bytes * 8
            end
            if "value" is in keys(value) then
                set sbs_record_unit to ""
                if "unit" is in keys(value) then
                    set sbs_record_unit to value.unit
                end
                if _sbs_has_unit(sbs_record_unit) then
                    set sbs_record_info to _sbs_unit_info(sbs_record_unit)
                    give back value.value * sbs_record_info.bits
                end
                if not is_number(value.value) then
                    _sbs_fail("value field must be a number when no unit is given")
                end
                give back value.value * 8
            end
            _sbs_fail("size record needs a bits, bytes, or value field")
        end
        if not is_number(value) then
            _sbs_fail("size must be text, a number, or a size record")
        end
        if _sbs_has_unit(unit) then
            set sbs_target_unit to _sbs_unit_info(unit)
            give back value * sbs_target_unit.bits
        end
        give back value * 8
    end
    to compare_sizes(left, right)
        set sbs_left_bytes to to_bytes(left, nothing)
        set sbs_right_bytes to to_bytes(right, nothing)
        if sbs_left_bytes < sbs_right_bytes then
            give back -1
        end
        if sbs_left_bytes > sbs_right_bytes then
            give back 1
        end
        give back 0
    end
    to _sbs_field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end
    to _sbs_flag(value)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        if is_text(value) then
            set sbs_flag_text to lowercase(trim(value))
            if sbs_flag_text is "yes" or sbs_flag_text is "true" or sbs_flag_text is "1" then
                give back yes
            end
            give back no
        end
        if is_number(value) then
            give back value is not 0
        end
        give back no
    end
    to _sbs_precision(options)
        set sbs_precision_value to _sbs_field(options, "precision", _sbs_field(options, "decimals", 2))
        if is_text(sbs_precision_value) then
            set sbs_precision_value to to_number(sbs_precision_value)
        end
        if not is_number(sbs_precision_value) then
            _sbs_fail("precision must be a number")
        end
        if sbs_precision_value is not math.floor(sbs_precision_value) then
            _sbs_fail("precision must be a whole number")
        end
        if sbs_precision_value < 0 then
            _sbs_fail("precision must not be negative")
        end
        if sbs_precision_value > 12 then
            set sbs_precision_value to 12
        end
        give back sbs_precision_value
    end
    to _sbs_format_number(value, precision)
        if not is_number(value) then
            give back to_text(value)
        end
        if value is 0 then
            give back "0"
        end
        set sbs_fn_negative to no
        set sbs_fn_absolute to value
        if value < 0 then
            set sbs_fn_negative to yes
            set sbs_fn_absolute to 0 - value
        end
        set sbs_fn_factor to math.pow(10, precision)
        set sbs_fn_rounded to math.round(sbs_fn_absolute * sbs_fn_factor) / sbs_fn_factor
        if sbs_fn_rounded is 0 then
            give back "0"
        end
        set sbs_fn_text to to_text(sbs_fn_rounded)
        if contains(sbs_fn_text, "e") or contains(sbs_fn_text, "E") then
            if sbs_fn_negative then
                give back "-" + sbs_fn_text
            end
            give back sbs_fn_text
        end
        while contains(sbs_fn_text, ".") and ends_with(sbs_fn_text, "0")
            set sbs_fn_text to text.slice(sbs_fn_text, 0, length(sbs_fn_text) - 1)
        end
        if ends_with(sbs_fn_text, ".") then
            set sbs_fn_text to text.slice(sbs_fn_text, 0, length(sbs_fn_text) - 1)
        end
        if sbs_fn_negative then
            give back "-" + sbs_fn_text
        end
        give back sbs_fn_text
    end
    to _sbs_format_in_unit(bytes_value, unit, precision, use_space)
        set sbs_info to _sbs_unit_info(unit)
        set sbs_amount to bytes_value / sbs_info.bytes
        set sbs_number_text to _sbs_format_number(sbs_amount, precision)
        if use_space then
            give back sbs_number_text + " " + sbs_info.symbol
        end
        give back sbs_number_text + sbs_info.symbol
    end
    to format_size(value, options)
        set sbs_bytes to to_bytes(value, nothing)
        set sbs_binary to no
        set sbs_bits_mode to no
        set sbs_precision_value to 2
        set sbs_use_space to yes
        set sbs_explicit_unit to nothing
        if options is nothing then
            set sbs_options_kind to "none"
        else if is_text(options) then
            set sbs_options_kind to "text"
        else if is_record(options) then
            set sbs_options_kind to "record"
        else
            _sbs_fail("format options must be text, a record, or nothing")
        end
        if sbs_options_kind is "text" then
            set sbs_mode to lowercase(trim(options))
            if sbs_mode is "" then
                set sbs_options_kind to "none"
            else if sbs_mode is "binary" or sbs_mode is "iec" or sbs_mode is "base2" then
                set sbs_binary to yes
            else if sbs_mode is "decimal" or sbs_mode is "si" or sbs_mode is "base10" then
                set sbs_binary to no
            else if sbs_mode is "bits" then
                set sbs_bits_mode to yes
            else if sbs_mode is "bytes" then
                set sbs_bits_mode to no
            else
                set sbs_explicit_unit to options
            end
        end
        if sbs_options_kind is "record" then
            set sbs_binary to _sbs_flag(_sbs_field(options, "binary", no))
            set sbs_bits_mode to _sbs_flag(_sbs_field(options, "bits", no))
            set sbs_precision_value to _sbs_precision(options)
            set sbs_use_space to _sbs_flag(_sbs_field(options, "space", yes))
            if "base" is in keys(options) then
                set sbs_base_option to _sbs_field(options, "base", 1000)
                if not is_number(sbs_base_option) then
                    _sbs_fail("base must be a number")
                end
                if sbs_base_option is 1024 then
                    set sbs_binary to yes
                else if sbs_base_option is 1000 then
                    set sbs_binary to no
                else
                    _sbs_fail("base must be 1000 or 1024")
                end
            end
            if "units" is in keys(options) then
                set sbs_units_option to lowercase(trim(to_text(_sbs_field(options, "units", "si"))))
                if sbs_units_option is "binary" or sbs_units_option is "iec" or sbs_units_option is "base2" then
                    set sbs_binary to yes
                else if sbs_units_option is "decimal" or sbs_units_option is "si" or sbs_units_option is "base10" then
                    set sbs_binary to no
                else if sbs_units_option is "bits" or sbs_units_option is "bit" then
                    set sbs_bits_mode to yes
                end
            end
            if "unit" is in keys(options) then
                set sbs_explicit_unit to _sbs_field(options, "unit", nothing)
            end
        end
        if sbs_explicit_unit is not nothing then
            give back _sbs_format_in_unit(sbs_bytes, sbs_explicit_unit, sbs_precision_value, sbs_use_space)
        end
        set sbs_amount to sbs_bytes
        if sbs_bits_mode then
            set sbs_amount to sbs_amount * 8
        end
        set sbs_negative to no
        if sbs_amount < 0 then
            set sbs_negative to yes
            set sbs_amount to 0 - sbs_amount
        end
        if sbs_binary then
            set sbs_base to 1024
            if sbs_bits_mode then
                set sbs_units to IEC_BIT_UNITS
            else
                set sbs_units to IEC_BYTE_UNITS
            end
        else
            set sbs_base to 1000
            if sbs_bits_mode then
                set sbs_units to SI_BIT_UNITS
            else
                set sbs_units to SI_BYTE_UNITS
            end
        end
        set sbs_exponent to 0
        set sbs_last_index to length(sbs_units) - 1
        while sbs_amount >= sbs_base and sbs_exponent < sbs_last_index
            set sbs_amount to sbs_amount / sbs_base
            set sbs_exponent to sbs_exponent + 1
        end
        set sbs_factor to math.pow(10, sbs_precision_value)
        set sbs_rounded to math.round(sbs_amount * sbs_factor) / sbs_factor
        while sbs_rounded >= sbs_base and sbs_exponent < sbs_last_index
            set sbs_amount to sbs_amount / sbs_base
            set sbs_exponent to sbs_exponent + 1
            set sbs_rounded to math.round(sbs_amount * sbs_factor) / sbs_factor
        end
        set sbs_number_text to _sbs_format_number(sbs_amount, sbs_precision_value)
        set sbs_unit_text to sbs_units[sbs_exponent]
        if sbs_use_space then
            set sbs_result to sbs_number_text + " " + sbs_unit_text
        else
            set sbs_result to sbs_number_text + sbs_unit_text
        end
        if sbs_negative then
            give back "-" + sbs_result
        end
        give back sbs_result
    end
    export parse_size
    export format_size
    export to_bytes
    export to_bits
    export compare_sizes
end
