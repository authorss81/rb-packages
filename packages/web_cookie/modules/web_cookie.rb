// web_cookie - a pure Redblue HTTP cookie header parser and Set-Cookie formatter.
//
// The public surface is parse_cookie_header, format_set_cookie and
// get_cookie_value. Parsed Cookie headers become named records whose fields are
// the cookie names, so both field access and get_cookie_value work.
//
// Redblue assignment searches the live scopes for a binding before it writes
// one, so every non-parameter local below carries a function-specific prefix.
module web_cookie
    export parse_cookie_header, format_set_cookie, get_cookie_value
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
        for each wc_option_name in names
            if _has_field(options, wc_option_name) then
                give back _field(options, wc_option_name, fallback)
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
        if is_text(value) then
            set wc_yes_word to lowercase(trim(value))
            if wc_yes_word is "yes" or wc_yes_word is "true" or wc_yes_word is "1" or wc_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end
    to _header_label(header)
        set wc_label_text to trim(header)
        set wc_label_colon to text.index_of(wc_label_text, ":")
        if wc_label_colon is nothing then
            give back ""
        end
        give back lowercase(trim(text.slice(wc_label_text, 0, wc_label_colon)))
    end
    // Remove the optional "Cookie:" or "Set-Cookie:" label from a header line.
    to _header_value(header)
        set wc_header_text to trim(header)
        set wc_header_colon to text.index_of(wc_header_text, ":")
        if wc_header_colon is not nothing then
            set wc_header_label to lowercase(trim(text.slice(wc_header_text, 0, wc_header_colon)))
            if wc_header_label is "cookie" or wc_header_label is "set-cookie" then
                give back trim(text.slice(wc_header_text, wc_header_colon + 1, length(wc_header_text) - wc_header_colon - 1))
            end
        end
        give back wc_header_text
    end
    // A quoted cookie value loses its enclosing quotes and backslash escapes.
    to _unquote(value)
        set wc_quote_length to length(value)
        if wc_quote_length < 2 then
            give back value
        end
        if not (starts_with(value, "\"") and ends_with(value, "\"")) then
            give back value
        end
        set wc_quote_inner to text.slice(value, 1, wc_quote_length - 2)
        set wc_quote_output to ""
        set wc_quote_index to 0
        while wc_quote_index < length(wc_quote_inner)
            set wc_quote_character to text.slice(wc_quote_inner, wc_quote_index, 1)
            if wc_quote_character is "\\" and wc_quote_index + 1 < length(wc_quote_inner) then
                set wc_quote_index to wc_quote_index + 1
                set wc_quote_character to text.slice(wc_quote_inner, wc_quote_index, 1)
            end
            set wc_quote_output to wc_quote_output + wc_quote_character
            set wc_quote_index to wc_quote_index + 1
        end
        give back wc_quote_output
    end
    // Return the raw [{name, value}] entries in header order.
    to _cookie_pairs(header)
        set wc_pairs to []
        if not is_text(header) then
            give back wc_pairs
        end
        set wc_pairs_header to _header_value(header)
        if wc_pairs_header is "" then
            give back wc_pairs
        end
        if _header_label(header) is "set-cookie" then
            set wc_pairs_semicolon to text.index_of(wc_pairs_header, ";")
            if wc_pairs_semicolon is not nothing then
                set wc_pairs_header to trim(text.slice(wc_pairs_header, 0, wc_pairs_semicolon))
            end
        end
        for each wc_pairs_segment in text.split(wc_pairs_header, ";")
            set wc_pairs_part to trim(wc_pairs_segment)
            if wc_pairs_part is not "" then
                set wc_pairs_equals to text.index_of(wc_pairs_part, "=")
                if wc_pairs_equals is not nothing then
                    set wc_pairs_name to trim(text.slice(wc_pairs_part, 0, wc_pairs_equals))
                    set wc_pairs_value to trim(text.slice(wc_pairs_part, wc_pairs_equals + 1, length(wc_pairs_part) - wc_pairs_equals - 1))
                    if wc_pairs_name is not "" and not starts_with(wc_pairs_name, "$") then
                        set wc_pairs to push(wc_pairs, {name: wc_pairs_name, value: _unquote(wc_pairs_value)})
                    end
                end
            end
        end
        give back wc_pairs
    end
    to _has_name(names, wanted)
        for each wc_has_name_item in names
            if wc_has_name_item is wanted then
                give back yes
            end
        end
        give back no
    end
    to _replace_pair(names, values, wanted, value)
        set wc_replace_names to []
        set wc_replace_values to []
        set wc_replace_index to 0
        while wc_replace_index < length(names)
            if names[wc_replace_index] is wanted then
                set wc_replace_names to push(wc_replace_names, wanted)
                set wc_replace_values to push(wc_replace_values, value)
            else
                set wc_replace_names to push(wc_replace_names, names[wc_replace_index])
                set wc_replace_values to push(wc_replace_values, values[wc_replace_index])
            end
            set wc_replace_index to wc_replace_index + 1
        end
        give back [wc_replace_names, wc_replace_values]
    end
    // Parse a Cookie header into a record keyed by cookie name. Later duplicates
    // replace earlier values, matching the query-string decoder in this family.
    to parse_cookie_header(header)
        set wc_parse_names to []
        set wc_parse_values to []
        for each wc_parse_pair in _cookie_pairs(header)
            if _has_name(wc_parse_names, wc_parse_pair.name) then
                set wc_parse_replaced to _replace_pair(wc_parse_names, wc_parse_values, wc_parse_pair.name, wc_parse_pair.value)
                set wc_parse_names to wc_parse_replaced[0]
                set wc_parse_values to wc_parse_replaced[1]
            else
                set wc_parse_names to push(wc_parse_names, wc_parse_pair.name)
                set wc_parse_values to push(wc_parse_values, wc_parse_pair.value)
            end
        end
        give back collections.namedtuple(wc_parse_names, wc_parse_values)
    end
    to get_cookie_value(source, name)
        if not is_text(name) then
            give back nothing
        end
        if is_text(source) then
            set wc_get_cookies to parse_cookie_header(source)
            if _has_field(wc_get_cookies, name) then
                give back _field(wc_get_cookies, name, nothing)
            end
            give back nothing
        end
        if is_record(source) then
            if _has_field(source, name) then
                give back _field(source, name, nothing)
            end
            set wc_get_nested to _field(source, "cookies", nothing)
            if is_record(wc_get_nested) and _has_field(wc_get_nested, name) then
                give back _field(wc_get_nested, name, nothing)
            end
            set wc_get_pairs to _field(source, "pairs", nothing)
            if is_list(wc_get_pairs) then
                return get_cookie_value(wc_get_pairs, name)
            end
            give back nothing
        end
        if is_list(source) then
            for each wc_get_item in source
                if is_record(wc_get_item) then
                    if _field(wc_get_item, "name", nothing) is name then
                        give back _field(wc_get_item, "value", nothing)
                    end
                else if is_list(wc_get_item) then
                    if length(wc_get_item) >= 2 then
                        if wc_get_item[0] is name then
                            give back wc_get_item[1]
                        end
                    end
                end
            end
        end
        give back nothing
    end
    to _same_site(value)
        if is_text(value) then
            set wc_same_site_word to lowercase(trim(value))
            if wc_same_site_word is "strict" then
                give back "Strict"
            end
            if wc_same_site_word is "lax" then
                give back "Lax"
            end
            if wc_same_site_word is "none" then
                give back "None"
            end
        end
        give back _as_text(value, "")
    end
    to _priority(value)
        if is_text(value) then
            set wc_priority_word to lowercase(trim(value))
            if wc_priority_word is "low" then
                give back "Low"
            end
            if wc_priority_word is "medium" then
                give back "Medium"
            end
            if wc_priority_word is "high" then
                give back "High"
            end
        end
        give back _as_text(value, "")
    end
    // Build a Set-Cookie value. Options may use snake_case or common camelCase
    // spellings. Attribute order is Path, Domain, Expires, Max-Age, SameSite,
    // Secure, HttpOnly, Partitioned, Priority, then any explicit attributes.
    to format_set_cookie(name, value, options)
        if not is_record(options) then
            set wc_format_options to {}
        else
            set wc_format_options to options
        end
        set wc_format_output to _as_text(name, "") + "=" + _as_text(value, "")
        set wc_format_path to _first_option(wc_format_options, ["path", "Path"], nothing)
        if wc_format_path is not nothing and _as_text(wc_format_path, "") is not "" then
            set wc_format_output to wc_format_output + "; Path=" + _as_text(wc_format_path, "")
        end
        set wc_format_domain to _first_option(wc_format_options, ["domain", "Domain"], nothing)
        if wc_format_domain is not nothing and _as_text(wc_format_domain, "") is not "" then
            set wc_format_output to wc_format_output + "; Domain=" + _as_text(wc_format_domain, "")
        end
        set wc_format_expires to _first_option(wc_format_options, ["expires", "Expires"], nothing)
        if wc_format_expires is not nothing and _as_text(wc_format_expires, "") is not "" then
            set wc_format_output to wc_format_output + "; Expires=" + _as_text(wc_format_expires, "")
        end
        set wc_format_max_age to _first_option(wc_format_options, ["max_age", "max-age", "maxAge", "maxage", "Max-Age"], nothing)
        if wc_format_max_age is not nothing and _as_text(wc_format_max_age, "") is not "" then
            set wc_format_output to wc_format_output + "; Max-Age=" + _as_text(wc_format_max_age, "")
        end
        set wc_format_same_site to _first_option(wc_format_options, ["same_site", "same-site", "sameSite", "samesite", "SameSite"], nothing)
        if wc_format_same_site is not nothing and _as_text(wc_format_same_site, "") is not "" then
            set wc_format_output to wc_format_output + "; SameSite=" + _same_site(wc_format_same_site)
        end
        if _is_yes(_first_option(wc_format_options, ["secure", "Secure"], no)) then
            set wc_format_output to wc_format_output + "; Secure"
        end
        if _is_yes(_first_option(wc_format_options, ["http_only", "http-only", "httponly", "httpOnly", "HttpOnly"], no)) then
            set wc_format_output to wc_format_output + "; HttpOnly"
        end
        if _is_yes(_first_option(wc_format_options, ["partitioned", "Partitioned"], no)) then
            set wc_format_output to wc_format_output + "; Partitioned"
        end
        set wc_format_priority to _first_option(wc_format_options, ["priority", "Priority"], nothing)
        if wc_format_priority is not nothing and _as_text(wc_format_priority, "") is not "" then
            set wc_format_output to wc_format_output + "; Priority=" + _priority(wc_format_priority)
        end
        set wc_format_extra to _first_option(wc_format_options, ["attributes", "extra"], [])
        if is_list(wc_format_extra) then
            for each wc_format_attribute in wc_format_extra
                set wc_format_attribute_text to trim(_as_text(wc_format_attribute, ""))
                if wc_format_attribute_text is not "" then
                    set wc_format_output to wc_format_output + "; " + wc_format_attribute_text
                end
            end
        else if _as_text(wc_format_extra, "") is not "" then
            set wc_format_output to wc_format_output + "; " + trim(_as_text(wc_format_extra, ""))
        end
        give back wc_format_output
    end
end
