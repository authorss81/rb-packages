// web_cookie_parse - pure Redblue HTTP Cookie and Set-Cookie parsing.
//
// The public surface covers both directions of the HTTP cookie wire format:
// parse_cookie_header reads a request Cookie header into a name/value record,
// serialize_cookie builds a response Set-Cookie value, parse_set_cookie reads a
// response header into a cookie record with its attributes, and
// cookie_attributes extracts only the attribute record.
//
// Redblue assignment searches the live scopes for a binding before it writes
// one, so every non-parameter local below carries a function-specific prefix.
module web_cookie_parse
    export parse_cookie_header, serialize_cookie, parse_set_cookie, cookie_attributes, format_set_cookie, get_cookie_value

    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end

    to _has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end

    to _first_option(options, names, fallback)
        if not is_record(options) then
            give back fallback
        end
        for each wcp_option_name in names
            if _has_field(options, wcp_option_name) then
                give back _field(options, wcp_option_name, fallback)
            end
        end
        give back fallback
    end

    to _as_text(value, fallback)
        if value is nothing then
            give back fallback
        end
        if is_text(value) then
            give back value
        end
        give back to_text(value)
    end

    to _is_yes(value)
        if value is yes then
            give back yes
        end
        if value is no or value is nothing then
            give back no
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            set wcp_yes_word to lowercase(trim(value))
            if wcp_yes_word is "yes" or wcp_yes_word is "true" or wcp_yes_word is "1" or wcp_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _has_name(names, wanted)
        for each wcp_has_name_item in names
            if wcp_has_name_item is wanted then
                give back yes
            end
        end
        give back no
    end

    to _put_entry(entries, key, value)
        set wcp_put_result to []
        set wcp_put_found to no
        for each wcp_put_entry in entries
            if wcp_put_entry.key is key then
                set wcp_put_result to push(wcp_put_result, {key: key, value: value})
                set wcp_put_found to yes
            else
                set wcp_put_result to push(wcp_put_result, wcp_put_entry)
            end
        end
        if wcp_put_found is no then
            set wcp_put_result to push(wcp_put_result, {key: key, value: value})
        end
        give back wcp_put_result
    end

    to _entries_to_record(entries)
        set wcp_record_names to []
        set wcp_record_values to []
        for each wcp_record_entry in entries
            set wcp_record_names to push(wcp_record_names, wcp_record_entry.key)
            set wcp_record_values to push(wcp_record_values, wcp_record_entry.value)
        end
        give back collections.namedtuple(wcp_record_names, wcp_record_values)
    end

    to _header_label(header)
        set wcp_label_text to trim(header)
        set wcp_label_colon to text.index_of(wcp_label_text, ":")
        if wcp_label_colon is nothing then
            give back ""
        end
        give back lowercase(trim(text.slice(wcp_label_text, 0, wcp_label_colon)))
    end

    // Remove the optional "Cookie:" or "Set-Cookie:" label from a header line.
    to _header_value(header)
        set wcp_header_text to trim(header)
        set wcp_header_colon to text.index_of(wcp_header_text, ":")
        if wcp_header_colon is not nothing then
            set wcp_header_label to lowercase(trim(text.slice(wcp_header_text, 0, wcp_header_colon)))
            if wcp_header_label is "cookie" or wcp_header_label is "set-cookie" then
                give back trim(text.slice(wcp_header_text, wcp_header_colon + 1, length(wcp_header_text) - wcp_header_colon - 1))
            end
        end
        give back wcp_header_text
    end

    // Multiple Cookie header lines are equivalent to one semicolon-joined line.
    to _header_text(header)
        if is_text(header) then
            give back header
        end
        if header is nothing then
            give back ""
        end
        if is_list(header) then
            set wcp_header_parts to []
            for each wcp_header_item in header
                if is_text(wcp_header_item) then
                    set wcp_header_parts to push(wcp_header_parts, wcp_header_item)
                else if is_record(wcp_header_item) then
                    set wcp_header_parts to push(wcp_header_parts, _as_text(_field(wcp_header_item, "name", ""), "") + "=" + _as_text(_field(wcp_header_item, "value", ""), ""))
                end
            end
            give back text.join(wcp_header_parts, "; ")
        end
        give back ""
    end

    to _split_plain(text_value, separator)
        set wcp_plain_parts to []
        set wcp_plain_current to ""
        set wcp_plain_index to 0
        while wcp_plain_index < length(text_value)
            set wcp_plain_character to text.slice(text_value, wcp_plain_index, 1)
            if wcp_plain_character is separator then
                set wcp_plain_parts to push(wcp_plain_parts, wcp_plain_current)
                set wcp_plain_current to ""
            else
                set wcp_plain_current to wcp_plain_current + wcp_plain_character
            end
            set wcp_plain_index to wcp_plain_index + 1
        end
        give back push(wcp_plain_parts, wcp_plain_current)
    end

    // Split on a separator while respecting double quotes and backslash escapes.
    // An unmatched quote is treated as a literal so later cookies are not lost.
    to _split_quoted(text_value, separator)
        set wcp_split_parts to []
        set wcp_split_current to ""
        set wcp_split_quoted to no
        set wcp_split_escaped to no
        set wcp_split_index to 0
        while wcp_split_index < length(text_value)
            set wcp_split_character to text.slice(text_value, wcp_split_index, 1)
            if wcp_split_escaped then
                set wcp_split_current to wcp_split_current + wcp_split_character
                set wcp_split_escaped to no
            else if wcp_split_character is "\\" and wcp_split_quoted then
                set wcp_split_current to wcp_split_current + wcp_split_character
                set wcp_split_escaped to yes
            else if wcp_split_character is "\"" then
                if wcp_split_quoted then
                    set wcp_split_quoted to no
                else
                    set wcp_split_quoted to yes
                end
                set wcp_split_current to wcp_split_current + wcp_split_character
            else if wcp_split_character is separator and not wcp_split_quoted then
                set wcp_split_parts to push(wcp_split_parts, wcp_split_current)
                set wcp_split_current to ""
            else
                set wcp_split_current to wcp_split_current + wcp_split_character
            end
            set wcp_split_index to wcp_split_index + 1
        end
        if wcp_split_quoted then
            give back _split_plain(text_value, separator)
        end
        give back push(wcp_split_parts, wcp_split_current)
    end

    // A quoted cookie value loses its enclosing quotes and backslash escapes.
    to _unquote(value)
        set wcp_quote_length to length(value)
        if wcp_quote_length < 2 then
            give back value
        end
        if not (starts_with(value, "\"") and ends_with(value, "\"")) then
            give back value
        end
        set wcp_quote_inner to text.slice(value, 1, wcp_quote_length - 2)
        set wcp_quote_output to ""
        set wcp_quote_index to 0
        while wcp_quote_index < length(wcp_quote_inner)
            set wcp_quote_character to text.slice(wcp_quote_inner, wcp_quote_index, 1)
            if wcp_quote_character is "\\" and wcp_quote_index + 1 < length(wcp_quote_inner) then
                set wcp_quote_index to wcp_quote_index + 1
                set wcp_quote_character to text.slice(wcp_quote_inner, wcp_quote_index, 1)
            end
            set wcp_quote_output to wcp_quote_output + wcp_quote_character
            set wcp_quote_index to wcp_quote_index + 1
        end
        give back wcp_quote_output
    end

    // Return the raw [{name, value}] entries for one header line.
    to _single_header_pairs(header)
        set wcp_single_pairs to []
        set wcp_single_header to _header_value(_header_text(header))
        if wcp_single_header is "" then
            give back wcp_single_pairs
        end
        if _header_label(_header_text(header)) is "set-cookie" then
            set wcp_single_segments to _split_quoted(wcp_single_header, ";")
            if length(wcp_single_segments) is greater than 0 then
                set wcp_single_header to trim(wcp_single_segments[0])
            end
        end
        for each wcp_single_segment in _split_quoted(wcp_single_header, ";")
            set wcp_single_part to trim(wcp_single_segment)
            if wcp_single_part is not "" then
                set wcp_single_equals to text.index_of(wcp_single_part, "=")
                if wcp_single_equals is not nothing then
                    set wcp_single_name to trim(text.slice(wcp_single_part, 0, wcp_single_equals))
                    set wcp_single_value to trim(text.slice(wcp_single_part, wcp_single_equals + 1, length(wcp_single_part) - wcp_single_equals - 1))
                    if wcp_single_name is not "" and not starts_with(wcp_single_name, "$") then
                        set wcp_single_pairs to push(wcp_single_pairs, {name: wcp_single_name, value: _unquote(wcp_single_value)})
                    end
                end
            end
        end
        give back wcp_single_pairs
    end

    // Return the raw [{name, value}] entries in header order.
    to _cookie_pairs(header)
        set wcp_pairs to []
        if not is_text(header) and not is_list(header) then
            give back wcp_pairs
        end
        if is_list(header) then
            for each wcp_pairs_header_item in header
                if is_text(wcp_pairs_header_item) then
                    for each wcp_pairs_header_pair in _single_header_pairs(wcp_pairs_header_item)
                        set wcp_pairs to push(wcp_pairs, wcp_pairs_header_pair)
                    end
                end
            end
            give back wcp_pairs
        end
        give back _single_header_pairs(header)
    end

    to _replace_pair(names, values, wanted, value)
        set wcp_replace_names to []
        set wcp_replace_values to []
        set wcp_replace_index to 0
        while wcp_replace_index < length(names)
            if names[wcp_replace_index] is wanted then
                set wcp_replace_names to push(wcp_replace_names, wanted)
                set wcp_replace_values to push(wcp_replace_values, value)
            else
                set wcp_replace_names to push(wcp_replace_names, names[wcp_replace_index])
                set wcp_replace_values to push(wcp_replace_values, values[wcp_replace_index])
            end
            set wcp_replace_index to wcp_replace_index + 1
        end
        give back [wcp_replace_names, wcp_replace_values]
    end

    // Parse a Cookie header into a record keyed by cookie name. Later duplicates
    // replace earlier values, matching browser and Go net/http behaviour.
    to parse_cookie_header(header)
        if is_record(header) then
            give back header
        end
        set wcp_parse_names to []
        set wcp_parse_values to []
        for each wcp_parse_pair in _cookie_pairs(header)
            if _has_name(wcp_parse_names, wcp_parse_pair.name) then
                set wcp_parse_replaced to _replace_pair(wcp_parse_names, wcp_parse_values, wcp_parse_pair.name, wcp_parse_pair.value)
                set wcp_parse_names to wcp_parse_replaced[0]
                set wcp_parse_values to wcp_parse_replaced[1]
            else
                set wcp_parse_names to push(wcp_parse_names, wcp_parse_pair.name)
                set wcp_parse_values to push(wcp_parse_values, wcp_parse_pair.value)
            end
        end
        give back collections.namedtuple(wcp_parse_names, wcp_parse_values)
    end

    to _pair_list_value(items, name)
        for each wcp_pair_list_item in items
            if is_record(wcp_pair_list_item) then
                if _field(wcp_pair_list_item, "name", nothing) is name then
                    give back _field(wcp_pair_list_item, "value", nothing)
                end
            else if is_list(wcp_pair_list_item) then
                if length(wcp_pair_list_item) >= 2 and wcp_pair_list_item[0] is name then
                    give back wcp_pair_list_item[1]
                end
            end
        end
        give back nothing
    end

    to get_cookie_value(source, name)
        if not is_text(name) then
            give back nothing
        end
        if is_text(source) then
            set wcp_get_cookies to parse_cookie_header(source)
            if _has_field(wcp_get_cookies, name) then
                give back _field(wcp_get_cookies, name, nothing)
            end
            give back nothing
        end
        if is_list(source) then
            set wcp_get_cookies to parse_cookie_header(source)
            if _has_field(wcp_get_cookies, name) then
                give back _field(wcp_get_cookies, name, nothing)
            end
            set wcp_get_pair_value to _pair_list_value(source, name)
            if wcp_get_pair_value is not nothing then
                give back wcp_get_pair_value
            end
            give back nothing
        end
        if is_record(source) then
            if _has_field(source, name) then
                give back _field(source, name, nothing)
            end
            set wcp_get_nested to _field(source, "cookies", nothing)
            if is_record(wcp_get_nested) and _has_field(wcp_get_nested, name) then
                give back _field(wcp_get_nested, name, nothing)
            end
            set wcp_get_pairs to _field(source, "pairs", nothing)
            if is_list(wcp_get_pairs) then
                set wcp_get_pair_value to _pair_list_value(wcp_get_pairs, name)
                if wcp_get_pair_value is not nothing then
                    give back wcp_get_pair_value
                end
            end
            give back nothing
        end
        give back nothing
    end

    to _is_token_byte(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is 33 or byte is 35 or byte is 36 or byte is 37 or byte is 38 or byte is 39 then
            give back yes
        end
        if byte is 42 or byte is 43 or byte is 45 or byte is 46 then
            give back yes
        end
        if byte is 94 or byte is 95 or byte is 96 or byte is 124 or byte is 126 then
            give back yes
        end
        give back no
    end

    to _percent_byte(byte)
        give back "%" + uppercase(hex.encode([byte]))
    end

    to _is_unsafe_byte(byte)
        if byte < 32 or byte is 127 or byte > 126 then
            give back yes
        end
        give back no
    end

    // Normalise a cookie name (or unknown attribute name) to an RFC 6265 token.
    to _encode_token(value)
        set wcp_enc_token_output to ""
        for each wcp_enc_token_byte in bytes.from_text(value)
            if _is_token_byte(wcp_enc_token_byte) then
                set wcp_enc_token_output to wcp_enc_token_output + bytes.text([wcp_enc_token_byte])
            else
                set wcp_enc_token_output to wcp_enc_token_output + _percent_byte(wcp_enc_token_byte)
            end
        end
        give back wcp_enc_token_output
    end

    to _is_cookie_octet(byte)
        if byte is 33 then
            give back yes
        end
        if byte is greater than or equal to 35 and byte is less than or equal to 43 then
            give back yes
        end
        if byte is greater than or equal to 45 and byte is less than or equal to 58 then
            give back yes
        end
        if byte is greater than or equal to 60 and byte is less than or equal to 91 then
            give back yes
        end
        if byte is greater than or equal to 93 and byte is less than or equal to 126 then
            give back yes
        end
        give back no
    end

    // A literal space is safe because _needs_quotes wraps such values. Every
    // other byte outside the RFC 6265 cookie-octet set is percent-encoded, so
    // ';', '"', '\' and commas can never act as delimiters or escapes.
    to _is_value_byte(byte)
        if byte is 32 then
            give back yes
        end
        give back _is_cookie_octet(byte)
    end

    // Percent-encode every byte that a Set-Cookie value cannot carry literally.
    to _encode_value(value)
        set wcp_enc_value_output to ""
        for each wcp_enc_value_byte in bytes.from_text(value)
            if _is_value_byte(wcp_enc_value_byte) then
                set wcp_enc_value_output to wcp_enc_value_output + bytes.text([wcp_enc_value_byte])
            else
                set wcp_enc_value_output to wcp_enc_value_output + _percent_byte(wcp_enc_value_byte)
            end
        end
        give back wcp_enc_value_output
    end

    to _encode_raw_value(value)
        give back _encode_value(value)
    end

    // Attribute values may not contain semicolons, quotes, backslashes,
    // control bytes, or non-ASCII.
    to _encode_attribute(value)
        set wcp_enc_attr_output to ""
        for each wcp_enc_attr_byte in bytes.from_text(value)
            if _is_unsafe_byte(wcp_enc_attr_byte) or wcp_enc_attr_byte is 34 or wcp_enc_attr_byte is 59 or wcp_enc_attr_byte is 92 then
                set wcp_enc_attr_output to wcp_enc_attr_output + _percent_byte(wcp_enc_attr_byte)
            else
                set wcp_enc_attr_output to wcp_enc_attr_output + bytes.text([wcp_enc_attr_byte])
            end
        end
        give back wcp_enc_attr_output
    end

    to _max_age_text(value)
        if value is nothing then
            give back ""
        end
        set wcp_age_text to trim(_as_text(value, ""))
        if wcp_age_text is "" then
            give back ""
        end
        set wcp_age_index to 0
        if starts_with(wcp_age_text, "-") then
            if length(wcp_age_text) is 1 then
                give back ""
            end
            set wcp_age_index to 1
        end
        while wcp_age_index < length(wcp_age_text)
            set wcp_age_character to text.slice(wcp_age_text, wcp_age_index, 1)
            if text.index_of("0123456789", wcp_age_character) is nothing then
                give back ""
            end
            set wcp_age_index to wcp_age_index + 1
        end
        give back wcp_age_text
    end

    // Serialise a value only when RFC 6265 cookie-octets require quoting.
    to _needs_quotes(value)
        for each wcp_quote_byte in bytes.from_text(value)
            if wcp_quote_byte < 33 or wcp_quote_byte > 126 then
                give back yes
            end
            if wcp_quote_byte is 34 or wcp_quote_byte is 44 or wcp_quote_byte is 59 or wcp_quote_byte is 92 then
                give back yes
            end
        end
        give back no
    end

    to _quote_value(value)
        set wcp_escape_output to ""
        set wcp_escape_index to 0
        while wcp_escape_index < length(value)
            set wcp_escape_character to text.slice(value, wcp_escape_index, 1)
            if wcp_escape_character is "\\" or wcp_escape_character is "\"" then
                set wcp_escape_output to wcp_escape_output + "\\"
            end
            set wcp_escape_output to wcp_escape_output + wcp_escape_character
            set wcp_escape_index to wcp_escape_index + 1
        end
        give back "\"" + wcp_escape_output + "\""
    end

    to _serialize_value(value, options)
        if _is_yes(_first_option(options, ["raw", "unquoted", "no_quote", "noQuotes"], no)) then
            give back _encode_raw_value(value)
        end
        set wcp_serialize_safe_value to _encode_value(value)
        if _needs_quotes(wcp_serialize_safe_value) then
            give back _quote_value(wcp_serialize_safe_value)
        end
        give back wcp_serialize_safe_value
    end

    to _same_site(value)
        if value is yes then
            give back "Strict"
        end
        if is_text(value) then
            set wcp_same_site_word to lowercase(trim(value))
            if wcp_same_site_word is "strict" then
                give back "Strict"
            end
            if wcp_same_site_word is "lax" then
                give back "Lax"
            end
            if wcp_same_site_word is "none" then
                give back "None"
            end
        end
        give back ""
    end

    to _priority(value)
        if is_text(value) then
            set wcp_priority_word to lowercase(trim(value))
            if wcp_priority_word is "low" then
                give back "Low"
            end
            if wcp_priority_word is "medium" then
                give back "Medium"
            end
            if wcp_priority_word is "high" then
                give back "High"
            end
        end
        give back ""
    end

    to _attribute_key(raw_name)
        set wcp_attribute_word to lowercase(trim(raw_name))
        if wcp_attribute_word is "max-age" or wcp_attribute_word is "max_age" or wcp_attribute_word is "maxage" then
            give back "max_age"
        end
        if wcp_attribute_word is "http-only" or wcp_attribute_word is "http_only" or wcp_attribute_word is "httponly" then
            give back "http_only"
        end
        if wcp_attribute_word is "same-site" or wcp_attribute_word is "same_site" or wcp_attribute_word is "samesite" then
            give back "same_site"
        end
        set wcp_attribute_clean to ""
        set wcp_attribute_index to 0
        while wcp_attribute_index < length(wcp_attribute_word)
            set wcp_attribute_character to text.slice(wcp_attribute_word, wcp_attribute_index, 1)
            if wcp_attribute_character is "-" or wcp_attribute_character is " " then
                set wcp_attribute_clean to wcp_attribute_clean + "_"
            else
                set wcp_attribute_clean to wcp_attribute_clean + wcp_attribute_character
            end
            set wcp_attribute_index to wcp_attribute_index + 1
        end
        give back wcp_attribute_clean
    end

    to _is_flag_attribute(key)
        if key is "secure" or key is "http_only" or key is "partitioned" then
            give back yes
        end
        give back no
    end

    to _is_known_attribute(key)
        if key is "path" or key is "domain" or key is "expires" or key is "max_age" then
            give back yes
        end
        if key is "same_site" or key is "priority" then
            give back yes
        end
        give back _is_flag_attribute(key)
    end

    to _attribute_entries_from_segments(segments, start)
        set wcp_attr_entries to []
        set wcp_attr_index to start
        while wcp_attr_index < length(segments)
            set wcp_attr_part to trim(segments[wcp_attr_index])
            if wcp_attr_part is not "" then
                set wcp_attr_equals to text.index_of(wcp_attr_part, "=")
                if wcp_attr_equals is nothing then
                    set wcp_attr_name to trim(wcp_attr_part)
                    set wcp_attr_value to yes
                else
                    set wcp_attr_name to trim(text.slice(wcp_attr_part, 0, wcp_attr_equals))
                    set wcp_attr_value to trim(text.slice(wcp_attr_part, wcp_attr_equals + 1, length(wcp_attr_part) - wcp_attr_equals - 1))
                    set wcp_attr_value to _unquote(wcp_attr_value)
                end
                set wcp_attr_key to _attribute_key(wcp_attr_name)
                if wcp_attr_key is not "" then
                    if _is_flag_attribute(wcp_attr_key) then
                        set wcp_attr_value to yes
                    end
                    set wcp_attr_entries to _put_entry(wcp_attr_entries, wcp_attr_key, wcp_attr_value)
                end
            end
            set wcp_attr_index to wcp_attr_index + 1
        end
        give back wcp_attr_entries
    end

    to _attributes_record(entries)
        give back _entries_to_record(entries)
    end

    to _parse_set_cookie_record(name, value, attr_entries)
        set wcp_set_attributes to _attributes_record(attr_entries)
        set wcp_set_names to ["name", "value", "path", "domain", "expires", "max_age", "same_site", "secure", "http_only", "partitioned", "priority", "attributes"]
        set wcp_set_values to [
            name,
            value,
            _field(wcp_set_attributes, "path", nothing),
            _field(wcp_set_attributes, "domain", nothing),
            _field(wcp_set_attributes, "expires", nothing),
            _field(wcp_set_attributes, "max_age", nothing),
            _field(wcp_set_attributes, "same_site", nothing),
            _is_yes(_field(wcp_set_attributes, "secure", no)),
            _is_yes(_field(wcp_set_attributes, "http_only", no)),
            _is_yes(_field(wcp_set_attributes, "partitioned", no)),
            _field(wcp_set_attributes, "priority", nothing),
            wcp_set_attributes
        ]
        give back collections.namedtuple(wcp_set_names, wcp_set_values)
    end

    to _parse_set_cookie_text(header)
        set wcp_set_text to _header_text(header)
        if wcp_set_text is "" then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_segments to _split_quoted(_header_value(wcp_set_text), ";")
        if length(wcp_set_segments) is 0 then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_first to trim(wcp_set_segments[0])
        set wcp_set_equals to text.index_of(wcp_set_first, "=")
        if wcp_set_equals is nothing then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_name to trim(text.slice(wcp_set_first, 0, wcp_set_equals))
        if wcp_set_name is "" then
            give back _parse_set_cookie_record("", "", [])
        end
        set wcp_set_value to _unquote(trim(text.slice(wcp_set_first, wcp_set_equals + 1, length(wcp_set_first) - wcp_set_equals - 1)))
        set wcp_set_attr_entries to _attribute_entries_from_segments(wcp_set_segments, 1)
        give back _parse_set_cookie_record(wcp_set_name, wcp_set_value, wcp_set_attr_entries)
    end

    // Parse one Set-Cookie value, or a list of them, into cookie records.
    to parse_set_cookie(header)
        if is_record(header) then
            if _has_field(header, "name") or _has_field(header, "value") or _has_field(header, "attributes") then
                give back header
            end
            set wcp_set_record_entries to []
            for each wcp_set_record_key in keys(header)
                set wcp_set_record_entries to _put_entry(wcp_set_record_entries, _attribute_key(wcp_set_record_key), _field(header, wcp_set_record_key, nothing))
            end
            give back _parse_set_cookie_record("", "", wcp_set_record_entries)
        end
        if is_list(header) then
            set wcp_set_list_result to []
            for each wcp_set_list_item in header
                if is_record(wcp_set_list_item) then
                    set wcp_set_list_result to push(wcp_set_list_result, wcp_set_list_item)
                else
                    set wcp_set_list_result to push(wcp_set_list_result, _parse_set_cookie_text(wcp_set_list_item))
                end
            end
            give back wcp_set_list_result
        end
        give back _parse_set_cookie_text(header)
    end

    to _looks_like_cookie_pair(header)
        set wcp_looks_text to _header_text(header)
        if wcp_looks_text is "" then
            give back no
        end
        set wcp_looks_segments to _split_quoted(_header_value(wcp_looks_text), ";")
        if length(wcp_looks_segments) is 0 then
            give back no
        end
        set wcp_looks_first to trim(wcp_looks_segments[0])
        set wcp_looks_equals to text.index_of(wcp_looks_first, "=")
        if wcp_looks_equals is nothing then
            give back no
        end
        set wcp_looks_name to trim(text.slice(wcp_looks_first, 0, wcp_looks_equals))
        give back not _is_known_attribute(_attribute_key(wcp_looks_name))
    end

    to _attribute_entries_from_list(items)
        set wcp_attr_list_entries to []
        for each wcp_attr_list_item in items
            if is_record(wcp_attr_list_item) then
                if _has_field(wcp_attr_list_item, "name") then
                    set wcp_attr_list_key to _attribute_key(_as_text(_field(wcp_attr_list_item, "name", ""), ""))
                    if wcp_attr_list_key is not "" then
                        set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_key, _field(wcp_attr_list_item, "value", yes))
                    end
                else if _has_field(wcp_attr_list_item, "key") then
                    set wcp_attr_list_key to _attribute_key(_as_text(_field(wcp_attr_list_item, "key", ""), ""))
                    if wcp_attr_list_key is not "" then
                        set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_key, _field(wcp_attr_list_item, "value", yes))
                    end
                end
            else if is_list(wcp_attr_list_item) then
                if length(wcp_attr_list_item) >= 2 then
                    set wcp_attr_list_key to _attribute_key(_as_text(wcp_attr_list_item[0], ""))
                    if wcp_attr_list_key is not "" then
                        set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_key, wcp_attr_list_item[1])
                    end
                end
            else if is_text(wcp_attr_list_item) then
                if _header_label(wcp_attr_list_item) is not "cookie" then
                    set wcp_attr_list_text to _header_value(wcp_attr_list_item)
                    if wcp_attr_list_text is not "" then
                        set wcp_attr_list_start to 0
                        if _header_label(wcp_attr_list_item) is "set-cookie" or _looks_like_cookie_pair(wcp_attr_list_item) then
                            set wcp_attr_list_start to 1
                        end
                        set wcp_attr_list_segments to _split_quoted(wcp_attr_list_text, ";")
                        for each wcp_attr_list_entry in _attribute_entries_from_segments(wcp_attr_list_segments, wcp_attr_list_start)
                            set wcp_attr_list_entries to _put_entry(wcp_attr_list_entries, wcp_attr_list_entry.key, wcp_attr_list_entry.value)
                        end
                    end
                end
            end
        end
        give back wcp_attr_list_entries
    end

    // Return only the attributes of a Set-Cookie value, or of an attribute list.
    to cookie_attributes(source)
        if source is nothing then
            give back collections.namedtuple([], [])
        end
        if is_text(source) then
            if _header_label(source) is "cookie" then
                give back collections.namedtuple([], [])
            end
            if _header_label(source) is "set-cookie" then
                set wcp_attrs_segments to _split_quoted(_header_value(source), ";")
                give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_segments, 1))
            end
            if _looks_like_cookie_pair(source) then
                set wcp_attrs_segments to _split_quoted(_header_value(source), ";")
                give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_segments, 1))
            end
            set wcp_attrs_segments to _split_quoted(_header_value(source), ";")
            give back _attributes_record(_attribute_entries_from_segments(wcp_attrs_segments, 0))
        end
        if is_list(source) then
            give back _attributes_record(_attribute_entries_from_list(source))
        end
        if is_record(source) then
            if _has_field(source, "attributes") then
                set wcp_attrs_nested to _field(source, "attributes", nothing)
                if is_record(wcp_attrs_nested) then
                    give back wcp_attrs_nested
                end
            end
            set wcp_attrs_entries to []
            for each wcp_attrs_key in keys(source)
                if wcp_attrs_key is not "name" and wcp_attrs_key is not "value" and wcp_attrs_key is not "raw" then
                    set wcp_attrs_entries to _put_entry(wcp_attrs_entries, _attribute_key(wcp_attrs_key), _field(source, wcp_attrs_key, nothing))
                end
            end
            give back _attributes_record(wcp_attrs_entries)
        end
        give back collections.namedtuple([], [])
    end

    to _attribute_output_name(key)
        if key is "path" then
            give back "Path"
        end
        if key is "domain" then
            give back "Domain"
        end
        if key is "expires" then
            give back "Expires"
        end
        if key is "max_age" then
            give back "Max-Age"
        end
        if key is "same_site" then
            give back "SameSite"
        end
        if key is "secure" then
            give back "Secure"
        end
        if key is "http_only" then
            give back "HttpOnly"
        end
        if key is "partitioned" then
            give back "Partitioned"
        end
        if key is "priority" then
            give back "Priority"
        end
        give back key
    end

    to _render_attribute(key, value)
        set wcp_render_key to _attribute_key(key)
        if _is_known_attribute(wcp_render_key) then
            set wcp_render_name to _attribute_output_name(wcp_render_key)
        else
            set wcp_render_name to _encode_token(trim(_as_text(key, wcp_render_key)))
        end
        if wcp_render_name is "" then
            give back ""
        end
        if _is_flag_attribute(wcp_render_key) then
            if _is_yes(value) then
                give back wcp_render_name
            end
            give back ""
        end
        if wcp_render_key is "same_site" then
            if value is nothing then
                give back ""
            end
            set wcp_render_same_site to _same_site(value)
            if wcp_render_same_site is "" then
                give back ""
            end
            give back wcp_render_name + "=" + wcp_render_same_site
        end
        if wcp_render_key is "priority" then
            if value is nothing then
                give back ""
            end
            set wcp_render_priority to _priority(value)
            if wcp_render_priority is "" then
                give back ""
            end
            give back wcp_render_name + "=" + wcp_render_priority
        end
        if value is nothing then
            give back ""
        end
        if wcp_render_key is "max_age" then
            set wcp_render_text to _max_age_text(value)
        else
            set wcp_render_text to _encode_attribute(_as_text(value, ""))
        end
        if wcp_render_text is "" then
            give back ""
        end
        give back wcp_render_name + "=" + wcp_render_text
    end

    to _append_extra_attributes(output, extra, emitted)
        if is_list(extra) then
            for each wcp_extra_item in extra
                if is_record(wcp_extra_item) then
                    if _has_field(wcp_extra_item, "name") then
                        set wcp_extra_raw_name to _as_text(_field(wcp_extra_item, "name", ""), "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _field(wcp_extra_item, "value", yes))
                            if wcp_extra_rendered is not "" then
                                set output to output + "; " + wcp_extra_rendered
                            end
                        end
                    else if _has_field(wcp_extra_item, "key") then
                        set wcp_extra_raw_name to _as_text(_field(wcp_extra_item, "key", ""), "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, _field(wcp_extra_item, "value", yes))
                            if wcp_extra_rendered is not "" then
                                set output to output + "; " + wcp_extra_rendered
                            end
                        end
                    end
                else if is_list(wcp_extra_item) then
                    if length(wcp_extra_item) >= 2 then
                        set wcp_extra_raw_name to _as_text(wcp_extra_item[0], "")
                        set wcp_extra_key to _attribute_key(wcp_extra_raw_name)
                        if not _has_name(emitted, wcp_extra_key) then
                            set wcp_extra_rendered to _render_attribute(wcp_extra_raw_name, wcp_extra_item[1])
                            if wcp_extra_rendered is not "" then
                                set output to output + "; " + wcp_extra_rendered
                            end
                        end
                    end
                else if is_text(wcp_extra_item) then
                    set wcp_extra_text to trim(wcp_extra_item)
                    if wcp_extra_text is not "" and not starts_with(wcp_extra_text, "=") then
                        set output to output + "; " + _encode_attribute(wcp_extra_text)
                    end
                end
            end
        else if is_record(extra) then
            for each wcp_extra_key_raw in keys(extra)
                set wcp_extra_key to _attribute_key(wcp_extra_key_raw)
                if not _has_name(emitted, wcp_extra_key) then
                    set wcp_extra_rendered to _render_attribute(wcp_extra_key_raw, _field(extra, wcp_extra_key_raw, nothing))
                    if wcp_extra_rendered is not "" then
                        set output to output + "; " + wcp_extra_rendered
                    end
                end
            end
        else if is_text(extra) then
            set wcp_extra_text to trim(extra)
            if wcp_extra_text is not "" and not starts_with(wcp_extra_text, "=") then
                set output to output + "; " + _encode_attribute(wcp_extra_text)
            end
        end
        give back output
    end

    // Build a Set-Cookie value. It accepts either (name, value, options) or a
    // single cookie record containing name, value, and attribute fields.
    to serialize_cookie(name, value, options)
        set wcp_serialize_options to options
        if is_record(name) then
            set wcp_serialize_options to name
            set wcp_serialize_name to _as_text(_first_option(name, ["name", "key"], ""), "")
            set wcp_serialize_value to _as_text(_first_option(name, ["value"], ""), "")
        else if is_record(value) and options is nothing then
            set wcp_serialize_options to value
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(_first_option(value, ["value"], ""), "")
        else
            set wcp_serialize_name to _as_text(name, "")
            set wcp_serialize_value to _as_text(value, "")
        end
        if not is_record(wcp_serialize_options) then
            set wcp_serialize_options to {}
        end

        set wcp_serialize_token to _encode_token(wcp_serialize_name)
        if wcp_serialize_token is "" then
            give back ""
        end
        set wcp_serialize_output to wcp_serialize_token + "=" + _serialize_value(wcp_serialize_value, wcp_serialize_options)
        set wcp_serialize_emitted to []

        set wcp_serialize_path to _first_option(wcp_serialize_options, ["path", "Path"], nothing)
        if wcp_serialize_path is not nothing and _as_text(wcp_serialize_path, "") is not "" then
            set wcp_serialize_output to wcp_serialize_output + "; Path=" + _encode_attribute(_as_text(wcp_serialize_path, ""))
            set wcp_serialize_emitted to push(wcp_serialize_emitted, "path")
        end
        set wcp_serialize_domain to _first_option(wcp_serialize_options, ["domain", "Domain"], nothing)
        if wcp_serialize_domain is not nothing and _as_text(wcp_serialize_domain, "") is not "" then
            set wcp_serialize_output to wcp_serialize_output + "; Domain=" + _encode_attribute(_as_text(wcp_serialize_domain, ""))
            set wcp_serialize_emitted to push(wcp_serialize_emitted, "domain")
        end
        set wcp_serialize_expires to _first_option(wcp_serialize_options, ["expires", "Expires"], nothing)
        if wcp_serialize_expires is not nothing and _as_text(wcp_serialize_expires, "") is not "" then
            set wcp_serialize_output to wcp_serialize_output + "; Expires=" + _encode_attribute(_as_text(wcp_serialize_expires, ""))
            set wcp_serialize_emitted to push(wcp_serialize_emitted, "expires")
        end
        set wcp_serialize_max_age to _first_option(wcp_serialize_options, ["max_age", "max-age", "maxAge", "maxage", "Max-Age"], nothing)
        if wcp_serialize_max_age is not nothing then
            set wcp_serialize_max_age_text to _max_age_text(wcp_serialize_max_age)
            if wcp_serialize_max_age_text is not "" then
                set wcp_serialize_output to wcp_serialize_output + "; Max-Age=" + wcp_serialize_max_age_text
                set wcp_serialize_emitted to push(wcp_serialize_emitted, "max_age")
            end
        end
        set wcp_serialize_same_site to _first_option(wcp_serialize_options, ["same_site", "same-site", "sameSite", "samesite", "SameSite"], nothing)
        if wcp_serialize_same_site is not nothing and wcp_serialize_same_site is not no then
            set wcp_serialize_same_site_text to _same_site(wcp_serialize_same_site)
            if wcp_serialize_same_site_text is not "" then
                set wcp_serialize_output to wcp_serialize_output + "; SameSite=" + wcp_serialize_same_site_text
                set wcp_serialize_emitted to push(wcp_serialize_emitted, "same_site")
            end
        end
        if _is_yes(_first_option(wcp_serialize_options, ["secure", "Secure"], no)) then
            set wcp_serialize_output to wcp_serialize_output + "; Secure"
            set wcp_serialize_emitted to push(wcp_serialize_emitted, "secure")
        end
        if _is_yes(_first_option(wcp_serialize_options, ["http_only", "http-only", "httponly", "httpOnly", "HttpOnly"], no)) then
            set wcp_serialize_output to wcp_serialize_output + "; HttpOnly"
            set wcp_serialize_emitted to push(wcp_serialize_emitted, "http_only")
        end
        if _is_yes(_first_option(wcp_serialize_options, ["partitioned", "Partitioned"], no)) then
            set wcp_serialize_output to wcp_serialize_output + "; Partitioned"
            set wcp_serialize_emitted to push(wcp_serialize_emitted, "partitioned")
        end
        set wcp_serialize_priority to _first_option(wcp_serialize_options, ["priority", "Priority"], nothing)
        if wcp_serialize_priority is not nothing then
            set wcp_serialize_priority_text to _priority(wcp_serialize_priority)
            if wcp_serialize_priority_text is not "" then
                set wcp_serialize_output to wcp_serialize_output + "; Priority=" + wcp_serialize_priority_text
                set wcp_serialize_emitted to push(wcp_serialize_emitted, "priority")
            end
        end
        set wcp_serialize_extra to _first_option(wcp_serialize_options, ["attributes", "extra", "extensions"], [])
        set wcp_serialize_output to _append_extra_attributes(wcp_serialize_output, wcp_serialize_extra, wcp_serialize_emitted)
        give back wcp_serialize_output
    end

    to format_set_cookie(name, value, options)
        give back serialize_cookie(name, value, options)
    end
end
