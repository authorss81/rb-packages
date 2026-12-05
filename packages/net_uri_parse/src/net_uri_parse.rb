module net_uri_parse
    to refuse(reason)
        set nup_refuse_ignored to to_number("net_uri_parse: " + reason)
        give back nup_refuse_ignored
    end

    to is_letter(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_hex_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefABCDEF", character) is nothing then
            give back no
        end
        give back yes
    end

    to hex_value(character)
        set nup_hexv_at to text.index_of("0123456789abcdef", lowercase(character))
        if nup_hexv_at is nothing then
            give back nothing
        end
        give back nup_hexv_at
    end

    to is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        set nup_digits_index to 0
        while nup_digits_index is less than length(value)
            if not is_digit(text.slice(value, nup_digits_index, 1)) then
                give back no
            end
            set nup_digits_index to nup_digits_index + 1
        end
        give back yes
    end

    to is_scheme(value)
        if not is_text(value) then
            give back no
        end
        if value is "" then
            give back no
        end
        if not is_letter(text.slice(value, 0, 1)) then
            give back no
        end
        set nup_scheme_index to 1
        while nup_scheme_index is less than length(value)
            set nup_scheme_character to text.slice(value, nup_scheme_index, 1)
            if not (is_letter(nup_scheme_character) or is_digit(nup_scheme_character) or nup_scheme_character is "+" or nup_scheme_character is "-" or nup_scheme_character is ".") then
                give back no
            end
            set nup_scheme_index to nup_scheme_index + 1
        end
        give back yes
    end

    to is_unreserved_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        give back no
    end

    to is_unreserved_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~", character) is nothing then
            give back no
        end
        give back yes
    end

    to validate_percent_encoding(value, component)
        if not is_text(value) then
            give back value
        end
        set nup_vpe_index to 0
        set nup_vpe_total to length(value)
        while nup_vpe_index is less than nup_vpe_total
            if text.slice(value, nup_vpe_index, 1) is "%" then
                if nup_vpe_index + 2 is greater than or equal to nup_vpe_total then
                    refuse("invalid percent-encoding in " + component)
                end
                if not (is_hex_digit(text.slice(value, nup_vpe_index + 1, 1)) and is_hex_digit(text.slice(value, nup_vpe_index + 2, 1))) then
                    refuse("invalid percent-encoding in " + component)
                end
                set nup_vpe_index to nup_vpe_index + 3
            else
                set nup_vpe_index to nup_vpe_index + 1
            end
        end
        give back value
    end

    to percent_normalize(value)
        if not is_text(value) then
            give back value
        end
        validate_percent_encoding(value, "component")
        set nup_pn_output to ""
        set nup_pn_index to 0
        set nup_pn_total to length(value)
        while nup_pn_index is less than nup_pn_total
            set nup_pn_character to text.slice(value, nup_pn_index, 1)
            if nup_pn_character is "%" and nup_pn_index + 2 is less than nup_pn_total then
                set nup_pn_high_text to text.slice(value, nup_pn_index + 1, 1)
                set nup_pn_low_text to text.slice(value, nup_pn_index + 2, 1)
                if is_hex_digit(nup_pn_high_text) and is_hex_digit(nup_pn_low_text) then
                    set nup_pn_byte to hex_value(nup_pn_high_text) * 16 + hex_value(nup_pn_low_text)
                    if is_unreserved_byte(nup_pn_byte) then
                        set nup_pn_output to nup_pn_output + bytes.text([nup_pn_byte])
                    else
                        set nup_pn_output to nup_pn_output + "%" + uppercase(hex.encode([nup_pn_byte]))
                    end
                    set nup_pn_index to nup_pn_index + 3
                else
                    set nup_pn_output to nup_pn_output + nup_pn_character
                    set nup_pn_index to nup_pn_index + 1
                end
            else
                set nup_pn_output to nup_pn_output + nup_pn_character
                set nup_pn_index to nup_pn_index + 1
            end
        end
        give back nup_pn_output
    end

    to normalize_host(value)
        if not is_text(value) then
            give back value
        end
        if starts_with(value, "[") then
            give back lowercase(value)
        end
        set nup_nh_output to ""
        set nup_nh_index to 0
        set nup_nh_total to length(value)
        while nup_nh_index is less than nup_nh_total
            set nup_nh_character to text.slice(value, nup_nh_index, 1)
            if nup_nh_character is "%" and nup_nh_index + 2 is less than nup_nh_total then
                set nup_nh_high_text to text.slice(value, nup_nh_index + 1, 1)
                set nup_nh_low_text to text.slice(value, nup_nh_index + 2, 1)
                if is_hex_digit(nup_nh_high_text) and is_hex_digit(nup_nh_low_text) then
                    set nup_nh_byte to hex_value(nup_nh_high_text) * 16 + hex_value(nup_nh_low_text)
                    if is_unreserved_byte(nup_nh_byte) then
                        set nup_nh_output to nup_nh_output + lowercase(bytes.text([nup_nh_byte]))
                    else
                        set nup_nh_output to nup_nh_output + "%" + uppercase(hex.encode([nup_nh_byte]))
                    end
                    set nup_nh_index to nup_nh_index + 3
                else
                    set nup_nh_output to nup_nh_output + lowercase(nup_nh_character)
                    set nup_nh_index to nup_nh_index + 1
                end
            else
                set nup_nh_output to nup_nh_output + lowercase(nup_nh_character)
                set nup_nh_index to nup_nh_index + 1
            end
        end
        give back nup_nh_output
    end

    to is_reg_name_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_control_or_space(character)
        for each nup_cs_byte in bytes.from_text(character)
            if nup_cs_byte is less than 32 or nup_cs_byte is 32 or nup_cs_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to is_hextet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 4 then
            give back no
        end
        set nup_hex_index to 0
        while nup_hex_index is less than length(value)
            if not is_hex_digit(text.slice(value, nup_hex_index, 1)) then
                give back no
            end
            set nup_hex_index to nup_hex_index + 1
        end
        give back yes
    end

    to is_ipv4_octet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 3 then
            give back no
        end
        if length(value) is greater than 1 and starts_with(value, "0") then
            give back no
        end
        if not is_all_digits(value) then
            give back no
        end
        if to_number(value) is greater than 255 then
            give back no
        end
        give back yes
    end

    to is_ipv4_tail(value)
        set nup_ipv4_parts to text.split(value, ".")
        if length(nup_ipv4_parts) is not 4 then
            give back no
        end
        for each nup_ipv4_part in nup_ipv4_parts
            if not is_ipv4_octet(nup_ipv4_part) then
                give back no
            end
        end
        give back yes
    end

    to is_ipv6_groups(value)
        set nup_groups_double_at to text.index_of(value, "::")
        if nup_groups_double_at is nothing then
            set nup_groups_parts to text.split(value, ":")
            if length(nup_groups_parts) is not 8 then
                give back no
            end
            for each nup_groups_part in nup_groups_parts
                if not is_hextet(nup_groups_part) then
                    give back no
                end
            end
            give back yes
        end

        set nup_groups_after to text.slice(value, nup_groups_double_at + 2, length(value) - nup_groups_double_at - 2)
        if text.index_of(nup_groups_after, "::") is not nothing then
            give back no
        end
        set nup_groups_left to text.slice(value, 0, nup_groups_double_at)
        set nup_groups_explicit to 0
        if nup_groups_left is not "" then
            for each nup_groups_left_part in text.split(nup_groups_left, ":")
                if not is_hextet(nup_groups_left_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_after is not "" then
            for each nup_groups_right_part in text.split(nup_groups_after, ":")
                if not is_hextet(nup_groups_right_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_explicit is greater than or equal to 8 then
            give back no
        end
        give back yes
    end

    to is_zone_id(value)
        if value is "" then
            give back no
        end
        set nup_zone_index to 0
        set nup_zone_total to length(value)
        while nup_zone_index is less than nup_zone_total
            set nup_zone_character to text.slice(value, nup_zone_index, 1)
            if nup_zone_character is "%" then
                if nup_zone_index + 2 is greater than or equal to nup_zone_total then
                    give back no
                end
                if not (is_hex_digit(text.slice(value, nup_zone_index + 1, 1)) and is_hex_digit(text.slice(value, nup_zone_index + 2, 1))) then
                    give back no
                end
                set nup_zone_index to nup_zone_index + 3
            else if is_unreserved_character(nup_zone_character) then
                set nup_zone_index to nup_zone_index + 1
            else
                give back no
            end
        end
        give back yes
    end

    to is_ipv6_literal(value)
        if value is "" then
            give back no
        end
        if text.index_of(value, "/") is not nothing then
            give back no
        end
        set nup_ipv6_body to value
        set nup_ipv6_percent_at to text.index_of(nup_ipv6_body, "%")
        if nup_ipv6_percent_at is not nothing then
            if nup_ipv6_percent_at + 2 is greater than or equal to length(nup_ipv6_body) then
                give back no
            end
            if text.slice(nup_ipv6_body, nup_ipv6_percent_at, 3) is not "%25" then
                give back no
            end
            set nup_ipv6_zone to text.slice(nup_ipv6_body, nup_ipv6_percent_at + 3, length(nup_ipv6_body) - nup_ipv6_percent_at - 3)
            if not is_zone_id(nup_ipv6_zone) then
                give back no
            end
            set nup_ipv6_body to text.slice(nup_ipv6_body, 0, nup_ipv6_percent_at)
        end
        if nup_ipv6_body is "" then
            give back no
        end
        if text.index_of(nup_ipv6_body, ".") is not nothing then
            set nup_ipv6_last_colon to text.last_index_of(nup_ipv6_body, ":")
            if nup_ipv6_last_colon is nothing then
                give back no
            end
            set nup_ipv6_tail to text.slice(nup_ipv6_body, nup_ipv6_last_colon + 1, length(nup_ipv6_body) - nup_ipv6_last_colon - 1)
            if not is_ipv4_tail(nup_ipv6_tail) then
                give back no
            end
            set nup_ipv6_body to text.slice(nup_ipv6_body, 0, nup_ipv6_last_colon + 1) + "0:0"
        end
        give back is_ipv6_groups(nup_ipv6_body)
    end

    to is_ipvfuture_literal(value)
        if length(value) is less than 4 then
            give back no
        end
        if lowercase(text.slice(value, 0, 1)) is not "v" then
            give back no
        end
        set nup_future_dot_at to text.index_of(value, ".")
        if nup_future_dot_at is nothing then
            give back no
        end
        if nup_future_dot_at is less than 2 then
            give back no
        end
        set nup_future_index to 1
        while nup_future_index is less than nup_future_dot_at
            if not is_hex_digit(text.slice(value, nup_future_index, 1)) then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        if nup_future_dot_at is length(value) - 1 then
            give back no
        end
        set nup_future_index to nup_future_dot_at + 1
        while nup_future_index is less than length(value)
            set nup_future_character to text.slice(value, nup_future_index, 1)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=:", nup_future_character) is nothing then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        give back yes
    end

    to validate_host(host)
        if host is "" then
            give back ""
        end
        if starts_with(host, "[") then
            set nup_vh_close to text.index_of(host, "]")
            if nup_vh_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_vh_interior to text.slice(host, 1, nup_vh_close - 1)
            if nup_vh_interior is "" then
                refuse("an IPv6 host literal cannot be empty")
            end
            set nup_vh_index to 0
            while nup_vh_index is less than length(nup_vh_interior)
                set nup_vh_character to text.slice(nup_vh_interior, nup_vh_index, 1)
                if nup_vh_character is "[" or nup_vh_character is "]" or is_control_or_space(nup_vh_character) then
                    refuse("invalid character in an IPv6 host")
                end
                set nup_vh_index to nup_vh_index + 1
            end
            if not (is_ipv6_literal(nup_vh_interior) or is_ipvfuture_literal(nup_vh_interior)) then
                refuse("invalid IP literal in host")
            end
            give back lowercase(host)
        end
        if text.index_of(host, ":") is not nothing then
            refuse("an unbracketed host cannot contain ':'")
        end
        set nup_vh_index to 0
        while nup_vh_index is less than length(host)
            set nup_vh_character to text.slice(host, nup_vh_index, 1)
            if nup_vh_character is "%" then
                if nup_vh_index + 2 is greater than or equal to length(host) then
                    refuse("invalid percent-encoding in host")
                end
                if not (is_hex_digit(text.slice(host, nup_vh_index + 1, 1)) and is_hex_digit(text.slice(host, nup_vh_index + 2, 1))) then
                    refuse("invalid percent-encoding in host")
                end
                set nup_vh_index to nup_vh_index + 3
            else if is_reg_name_character(nup_vh_character) then
                set nup_vh_index to nup_vh_index + 1
            else
                refuse("invalid character in host")
            end
        end
        give back lowercase(host)
    end

    to remove_last_segment(value)
        set nup_rls_slash to text.last_index_of(value, "/")
        if nup_rls_slash is nothing then
            give back ""
        end
        give back text.slice(value, 0, nup_rls_slash)
    end

    to remove_dot_segments(path)
        set nup_dots_input to path
        set nup_dots_output to ""
        while length(nup_dots_input) is greater than 0
            if starts_with(nup_dots_input, "../") then
                set nup_dots_input to text.slice(nup_dots_input, 3, length(nup_dots_input) - 3)
            else if starts_with(nup_dots_input, "./") then
                set nup_dots_input to text.slice(nup_dots_input, 2, length(nup_dots_input) - 2)
            else if starts_with(nup_dots_input, "/./") then
                set nup_dots_input to "/" + text.slice(nup_dots_input, 3, length(nup_dots_input) - 3)
            else if nup_dots_input is "/." then
                set nup_dots_input to "/"
            else if starts_with(nup_dots_input, "/../") then
                set nup_dots_input to "/" + text.slice(nup_dots_input, 4, length(nup_dots_input) - 4)
                set nup_dots_output to remove_last_segment(nup_dots_output)
            else if nup_dots_input is "/.." then
                set nup_dots_input to "/"
                set nup_dots_output to remove_last_segment(nup_dots_output)
            else if nup_dots_input is "." or nup_dots_input is ".." then
                set nup_dots_input to ""
            else
                set nup_dots_first to ""
                if starts_with(nup_dots_input, "/") then
                    set nup_dots_rest to text.slice(nup_dots_input, 1, length(nup_dots_input) - 1)
                    set nup_dots_slash to text.index_of(nup_dots_rest, "/")
                    if nup_dots_slash is nothing then
                        set nup_dots_first to nup_dots_input
                        set nup_dots_input to ""
                    else
                        set nup_dots_first to text.slice(nup_dots_input, 0, nup_dots_slash + 1)
                        set nup_dots_input to text.slice(nup_dots_input, nup_dots_slash + 1, length(nup_dots_input) - nup_dots_slash - 1)
                    end
                else
                    set nup_dots_slash to text.index_of(nup_dots_input, "/")
                    if nup_dots_slash is nothing then
                        set nup_dots_first to nup_dots_input
                        set nup_dots_input to ""
                    else
                        set nup_dots_first to text.slice(nup_dots_input, 0, nup_dots_slash)
                        set nup_dots_input to text.slice(nup_dots_input, nup_dots_slash, length(nup_dots_input) - nup_dots_slash)
                    end
                end
                set nup_dots_output to nup_dots_output + nup_dots_first
            end
        end
        give back nup_dots_output
    end

    to drop_last_item(items)
        set nup_dli_result to []
        set nup_dli_index to 0
        set nup_dli_limit to length(items) - 1
        while nup_dli_index is less than nup_dli_limit
            set nup_dli_result to push(nup_dli_result, items[nup_dli_index])
            set nup_dli_index to nup_dli_index + 1
        end
        give back nup_dli_result
    end

    to normalize_relative_path(path)
        if path is "" then
            give back ""
        end
        set nup_nrp_parts to text.split(path, "/")
        set nup_nrp_output to []
        set nup_nrp_index to 0
        set nup_nrp_total to length(nup_nrp_parts)
        while nup_nrp_index is less than nup_nrp_total
            set nup_nrp_segment to nup_nrp_parts[nup_nrp_index]
            set nup_nrp_is_last to nup_nrp_index is nup_nrp_total - 1
            if nup_nrp_segment is "." then
                if nup_nrp_is_last then
                    set nup_nrp_output to push(nup_nrp_output, "")
                end
            else if nup_nrp_segment is ".." then
                set nup_nrp_can_cancel to no
                if length(nup_nrp_output) is greater than 0 then
                    if nup_nrp_output[length(nup_nrp_output) - 1] is not ".." then
                        set nup_nrp_can_cancel to yes
                    end
                end
                if nup_nrp_can_cancel is yes then
                    if nup_nrp_is_last is no or nup_nrp_output[length(nup_nrp_output) - 1] is not "" then
                        set nup_nrp_output to drop_last_item(nup_nrp_output)
                    end
                else
                    set nup_nrp_output to push(nup_nrp_output, "..")
                end
            else
                set nup_nrp_output to push(nup_nrp_output, nup_nrp_segment)
            end
            set nup_nrp_index to nup_nrp_index + 1
        end
        give back join(nup_nrp_output, "/")
    end

    to normalize_path(path)
        if starts_with(path, "/") then
            give back remove_dot_segments(path)
        end
        give back normalize_relative_path(path)
    end

    to parse_port(value)
        if value is "" then
            give back nothing
        end
        if not is_all_digits(value) then
            refuse("invalid port '" + value + "'")
        end
        set nup_port_number to to_number(value)
        if nup_port_number is less than 0 or nup_port_number is greater than 65535 then
            refuse("port " + value + " is outside 0 to 65535")
        end
        give back nup_port_number
    end

    to parse_authority(authority)
        set nup_auth_userinfo to nothing
        set nup_auth_hostport to authority
        set nup_auth_at to text.last_index_of(authority, "@")
        if nup_auth_at is not nothing then
            set nup_auth_userinfo to text.slice(authority, 0, nup_auth_at)
            set nup_auth_hostport to text.slice(authority, nup_auth_at + 1, length(authority) - nup_auth_at - 1)
        end

        set nup_auth_username to nothing
        set nup_auth_password to nothing
        if nup_auth_userinfo is not nothing then
            set nup_auth_colon to text.index_of(nup_auth_userinfo, ":")
            if nup_auth_colon is nothing then
                set nup_auth_username to nup_auth_userinfo
            else
                set nup_auth_username to text.slice(nup_auth_userinfo, 0, nup_auth_colon)
                set nup_auth_password to text.slice(nup_auth_userinfo, nup_auth_colon + 1, length(nup_auth_userinfo) - nup_auth_colon - 1)
            end
        end

        set nup_auth_host to ""
        set nup_auth_port to nothing
        if starts_with(nup_auth_hostport, "[") then
            set nup_auth_close to text.index_of(nup_auth_hostport, "]")
            if nup_auth_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_auth_host to text.slice(nup_auth_hostport, 0, nup_auth_close + 1)
            set nup_auth_rest to text.slice(nup_auth_hostport, nup_auth_close + 1, length(nup_auth_hostport) - nup_auth_close - 1)
            if nup_auth_rest is not "" then
                if not starts_with(nup_auth_rest, ":") then
                    refuse("unexpected text after an IPv6 host")
                end
                set nup_auth_port to parse_port(text.slice(nup_auth_rest, 1, length(nup_auth_rest) - 1))
            end
        else
            set nup_auth_colon to text.last_index_of(nup_auth_hostport, ":")
            if nup_auth_colon is nothing then
                set nup_auth_host to nup_auth_hostport
            else
                set nup_auth_maybe_host to text.slice(nup_auth_hostport, 0, nup_auth_colon)
                set nup_auth_maybe_port to text.slice(nup_auth_hostport, nup_auth_colon + 1, length(nup_auth_hostport) - nup_auth_colon - 1)
                if nup_auth_maybe_port is "" then
                    set nup_auth_host to nup_auth_maybe_host
                else if is_all_digits(nup_auth_maybe_port) then
                    set nup_auth_host to nup_auth_maybe_host
                    set nup_auth_port to parse_port(nup_auth_maybe_port)
                else
                    refuse("invalid port '" + nup_auth_maybe_port + "'")
                end
            end
        end

        give back {
            userinfo: nup_auth_userinfo,
            username: nup_auth_username,
            password: nup_auth_password,
            host: validate_host(nup_auth_host),
            port: nup_auth_port
        }
    end

    to format_uri(parts)
        if not is_record(parts) then
            refuse("format_uri expects a URI record")
        end

        set nup_fmt_scheme to parts.scheme
        set nup_fmt_authority to parts.authority
        set nup_fmt_userinfo to parts.userinfo
        set nup_fmt_username to parts.username
        set nup_fmt_password to parts.password
        set nup_fmt_host to parts.host
        set nup_fmt_port to parts.port
        set nup_fmt_path to parts.path
        set nup_fmt_query to parts.query
        set nup_fmt_fragment to parts.fragment

        set nup_fmt_output to ""

        if nup_fmt_scheme is not nothing and to_text(nup_fmt_scheme) is not "" then
            set nup_fmt_output to nup_fmt_output + lowercase(to_text(nup_fmt_scheme)) + ":"
        end

        if nup_fmt_authority is not nothing then
            set nup_fmt_output to nup_fmt_output + "//"
            if nup_fmt_username is not nothing then
                set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_username)
                if nup_fmt_password is not nothing then
                    set nup_fmt_output to nup_fmt_output + ":" + to_text(nup_fmt_password)
                end
                set nup_fmt_output to nup_fmt_output + "@"
            else if nup_fmt_userinfo is not nothing then
                set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_userinfo) + "@"
            end
            if nup_fmt_host is not nothing then
                set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_host)
            end
            if nup_fmt_port is not nothing then
                set nup_fmt_output to nup_fmt_output + ":" + to_text(nup_fmt_port)
            end
        end

        if nup_fmt_path is not nothing then
            set nup_fmt_output to nup_fmt_output + to_text(nup_fmt_path)
        end

        if nup_fmt_query is not nothing then
            set nup_fmt_output to nup_fmt_output + "?" + to_text(nup_fmt_query)
        end

        if nup_fmt_fragment is not nothing then
            set nup_fmt_output to nup_fmt_output + "#" + to_text(nup_fmt_fragment)
        end

        give back nup_fmt_output
    end

    to percent_decode(value)
        if not is_text(value) then
            set nup_pd_text to to_text(value)
        else
            set nup_pd_text to value
        end
        set nup_pd_output to []
        set nup_pd_index to 0
        set nup_pd_total to length(nup_pd_text)
        while nup_pd_index is less than nup_pd_total
            set nup_pd_character to text.slice(nup_pd_text, nup_pd_index, 1)
            if nup_pd_character is "+" then
                set nup_pd_output to push(nup_pd_output, 32)
                set nup_pd_index to nup_pd_index + 1
            else if nup_pd_character is "%" then
                if nup_pd_index + 2 is greater than or equal to nup_pd_total then
                    refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                end
                set nup_pd_high to hex_value(text.slice(nup_pd_text, nup_pd_index + 1, 1))
                set nup_pd_low to hex_value(text.slice(nup_pd_text, nup_pd_index + 2, 1))
                if nup_pd_high is nothing or nup_pd_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                end
                set nup_pd_output to push(nup_pd_output, nup_pd_high * 16 + nup_pd_low)
                set nup_pd_index to nup_pd_index + 3
            else
                for each nup_pd_byte in bytes.from_text(nup_pd_character)
                    set nup_pd_output to push(nup_pd_output, nup_pd_byte)
                end
                set nup_pd_index to nup_pd_index + 1
            end
        end
        give back bytes.text(nup_pd_output)
    end

    to put_entry(entries, key, value)
        set nup_put_result to []
        set nup_put_found to no
        for each nup_put_entry in entries
            if nup_put_entry.key is key then
                set nup_put_result to push(nup_put_result, {key: key, value: value})
                set nup_put_found to yes
            else
                set nup_put_result to push(nup_put_result, nup_put_entry)
            end
        end
        if nup_put_found is no then
            set nup_put_result to push(nup_put_result, {key: key, value: value})
        end
        give back nup_put_result
    end

    to entries_to_record(entries)
        set nup_record_names to []
        set nup_record_values to []
        for each nup_record_entry in entries
            set nup_record_names to push(nup_record_names, nup_record_entry.key)
            set nup_record_values to push(nup_record_values, nup_record_entry.value)
        end
        give back collections.namedtuple(nup_record_names, nup_record_values)
    end

    to query_pairs(query)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("query_pairs expects a text query string")
        end

        set nup_qp_text to query
        if starts_with(nup_qp_text, "?") then
            set nup_qp_text to text.slice(nup_qp_text, 1, length(nup_qp_text) - 1)
        end
        if nup_qp_text is "" then
            give back []
        end

        set nup_qp_result to []
        for each nup_qp_part in text.split(nup_qp_text, "&")
            if nup_qp_part is not "" then
                set nup_qp_equals to text.index_of(nup_qp_part, "=")
                if nup_qp_equals is nothing then
                    set nup_qp_key to percent_decode(nup_qp_part)
                    set nup_qp_value to ""
                else
                    set nup_qp_key to percent_decode(text.slice(nup_qp_part, 0, nup_qp_equals))
                    set nup_qp_value to percent_decode(text.slice(nup_qp_part, nup_qp_equals + 1, length(nup_qp_part) - nup_qp_equals - 1))
                end
                set nup_qp_result to push(nup_qp_result, [nup_qp_key, nup_qp_value])
            end
        end
        give back nup_qp_result
    end

    to query_record(query)
        set nup_qr_entries to []
        for each nup_qr_pair in query_pairs(query)
            set nup_qr_entries to put_entry(nup_qr_entries, nup_qr_pair[0], nup_qr_pair[1])
        end
        give back entries_to_record(nup_qr_entries)
    end

    to parse_uri(raw)
        if not is_text(raw) then
            refuse("parse_uri expects a text URI")
        end

        set nup_parse_text to trim(raw)

        set nup_parse_fragment to nothing
        set nup_parse_hash_at to text.index_of(nup_parse_text, "#")
        if nup_parse_hash_at is not nothing then
            set nup_parse_fragment to text.slice(nup_parse_text, nup_parse_hash_at + 1, length(nup_parse_text) - nup_parse_hash_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_hash_at)
        end
        if nup_parse_fragment is not nothing then
            validate_percent_encoding(nup_parse_fragment, "fragment")
        end

        set nup_parse_query to nothing
        set nup_parse_question_at to text.index_of(nup_parse_text, "?")
        if nup_parse_question_at is not nothing then
            set nup_parse_query to text.slice(nup_parse_text, nup_parse_question_at + 1, length(nup_parse_text) - nup_parse_question_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_question_at)
        end

        set nup_parse_scheme to nothing
        set nup_parse_colon_at to text.index_of(nup_parse_text, ":")
        if nup_parse_colon_at is not nothing then
            set nup_parse_possible_scheme to text.slice(nup_parse_text, 0, nup_parse_colon_at)
            if is_scheme(nup_parse_possible_scheme) then
                set nup_parse_scheme to lowercase(nup_parse_possible_scheme)
                set nup_parse_text to text.slice(nup_parse_text, nup_parse_colon_at + 1, length(nup_parse_text) - nup_parse_colon_at - 1)
            end
        end

        set nup_parse_authority to nothing
        set nup_parse_userinfo to nothing
        set nup_parse_username to nothing
        set nup_parse_password to nothing
        set nup_parse_host to nothing
        set nup_parse_port to nothing

        if starts_with(nup_parse_text, "//") then
            set nup_parse_after to text.slice(nup_parse_text, 2, length(nup_parse_text) - 2)
            set nup_parse_slash_at to text.index_of(nup_parse_after, "/")
            if nup_parse_slash_at is nothing then
                set nup_parse_authority to nup_parse_after
                set nup_parse_text to ""
            else
                set nup_parse_authority to text.slice(nup_parse_after, 0, nup_parse_slash_at)
                set nup_parse_text to text.slice(nup_parse_after, nup_parse_slash_at, length(nup_parse_after) - nup_parse_slash_at)
            end
            set nup_parse_authority_parts to parse_authority(nup_parse_authority)
            set nup_parse_userinfo to nup_parse_authority_parts.userinfo
            set nup_parse_username to nup_parse_authority_parts.username
            set nup_parse_password to nup_parse_authority_parts.password
            set nup_parse_host to nup_parse_authority_parts.host
            set nup_parse_port to nup_parse_authority_parts.port
        end
        if nup_parse_userinfo is not nothing then
            validate_percent_encoding(nup_parse_userinfo, "userinfo")
        end

        validate_percent_encoding(nup_parse_text, "path")
        set nup_parse_path to nup_parse_text
        if nup_parse_query is nothing then
            set nup_parse_pairs to []
            set nup_parse_params to entries_to_record([])
        else
            set nup_parse_pairs to query_pairs(nup_parse_query)
            set nup_parse_params to query_record(nup_parse_query)
        end

        set nup_parse_result to {
            scheme: nup_parse_scheme,
            authority: nup_parse_authority,
            userinfo: nup_parse_userinfo,
            username: nup_parse_username,
            password: nup_parse_password,
            host: nup_parse_host,
            port: nup_parse_port,
            path: nup_parse_path,
            query: nup_parse_query,
            fragment: nup_parse_fragment,
            query_params: nup_parse_params,
            query_pairs: nup_parse_pairs,
            href: ""
        }
        set nup_parse_result.href to format_uri(nup_parse_result)
        give back nup_parse_result
    end

    to default_port(scheme)
        if scheme is "http" or scheme is "ws" then
            give back 80
        end
        if scheme is "https" or scheme is "wss" then
            give back 443
        end
        if scheme is "ftp" then
            give back 21
        end
        give back nothing
    end

    to normalize_uri(value)
        if is_record(value) then
            set nup_norm_input to format_uri(value)
        else if is_text(value) then
            set nup_norm_input to value
        else
            refuse("normalize_uri expects a text URI or a parsed URI record")
        end

        set nup_norm_parsed to parse_uri(nup_norm_input)

        set nup_norm_username to nup_norm_parsed.username
        set nup_norm_password to nup_norm_parsed.password
        set nup_norm_userinfo to nup_norm_parsed.userinfo
        if nup_norm_username is not nothing then
            set nup_norm_username to percent_normalize(nup_norm_username)
        end
        if nup_norm_password is not nothing then
            set nup_norm_password to percent_normalize(nup_norm_password)
        end
        if nup_norm_userinfo is not nothing then
            if nup_norm_password is not nothing then
                set nup_norm_userinfo to nup_norm_username + ":" + nup_norm_password
            else
                set nup_norm_userinfo to nup_norm_username
            end
        end

        set nup_norm_host to nup_norm_parsed.host
        if nup_norm_host is not nothing then
            set nup_norm_host to normalize_host(nup_norm_host)
        end

        set nup_norm_port to nup_norm_parsed.port
        set nup_norm_default to default_port(nup_norm_parsed.scheme)
        if nup_norm_port is not nothing and nup_norm_default is not nothing and nup_norm_port is nup_norm_default then
            set nup_norm_port to nothing
        end

        set nup_norm_path to nup_norm_parsed.path
        if nup_norm_path is not nothing then
            set nup_norm_path to percent_normalize(nup_norm_path)
            set nup_norm_path to normalize_path(nup_norm_path)
        end

        set nup_norm_query to nup_norm_parsed.query
        if nup_norm_query is not nothing then
            set nup_norm_query to percent_normalize(nup_norm_query)
        end

        set nup_norm_fragment to nup_norm_parsed.fragment
        if nup_norm_fragment is not nothing then
            set nup_norm_fragment to percent_normalize(nup_norm_fragment)
        end

        set nup_norm_result to {
            scheme: nup_norm_parsed.scheme,
            authority: nup_norm_parsed.authority,
            userinfo: nup_norm_userinfo,
            username: nup_norm_username,
            password: nup_norm_password,
            host: nup_norm_host,
            port: nup_norm_port,
            path: nup_norm_path,
            query: nup_norm_query,
            fragment: nup_norm_fragment
        }
        give back format_uri(nup_norm_result)
    end

    to filter_empty_middle(items)
        set nup_fem_result to []
        set nup_fem_index to 0
        set nup_fem_total to length(items)
        while nup_fem_index is less than nup_fem_total
            set nup_fem_item to items[nup_fem_index]
            if nup_fem_index is 0 or nup_fem_index is nup_fem_total - 1 or nup_fem_item is not "" then
                set nup_fem_result to push(nup_fem_result, nup_fem_item)
            end
            set nup_fem_index to nup_fem_index + 1
        end
        give back nup_fem_result
    end

    to resolve_relative_base_path(base_path, reference_path)
        set nup_rrp_base_parts to text.split(base_path, "/")
        set nup_rrp_base_total to length(nup_rrp_base_parts)
        if nup_rrp_base_total is greater than 0 then
            if nup_rrp_base_parts[nup_rrp_base_total - 1] is not "" then
                set nup_rrp_base_parts to drop_last_item(nup_rrp_base_parts)
            end
        end

        set nup_rrp_segments to []
        if starts_with(reference_path, "/") then
            set nup_rrp_segments to text.split(reference_path, "/")
        else
            for each nup_rrp_base_part in nup_rrp_base_parts
                set nup_rrp_segments to push(nup_rrp_segments, nup_rrp_base_part)
            end
            for each nup_rrp_reference_part in text.split(reference_path, "/")
                set nup_rrp_segments to push(nup_rrp_segments, nup_rrp_reference_part)
            end
            set nup_rrp_segments to filter_empty_middle(nup_rrp_segments)
        end

        set nup_rrp_output to []
        for each nup_rrp_segment in nup_rrp_segments
            if nup_rrp_segment is ".." then
                if length(nup_rrp_output) is greater than 0 then
                    set nup_rrp_output to drop_last_item(nup_rrp_output)
                end
            else if nup_rrp_segment is not "." then
                set nup_rrp_output to push(nup_rrp_output, nup_rrp_segment)
            end
        end

        set nup_rrp_segment_total to length(nup_rrp_segments)
        if nup_rrp_segment_total is greater than 0 then
            set nup_rrp_last to nup_rrp_segments[nup_rrp_segment_total - 1]
            if nup_rrp_last is "." or nup_rrp_last is ".." then
                set nup_rrp_output to push(nup_rrp_output, "")
            end
        end

        set nup_rrp_joined to join(nup_rrp_output, "/")
        if nup_rrp_joined is "" then
            give back "/"
        end
        give back nup_rrp_joined
    end

    to merge_path(base, reference_path)
        if base.authority is not nothing and base.path is "" then
            give back "/" + reference_path
        end
        set nup_merge_slash to text.last_index_of(base.path, "/")
        if nup_merge_slash is nothing then
            give back reference_path
        end
        give back text.slice(base.path, 0, nup_merge_slash + 1) + reference_path
    end

    to join_uri(base_text, reference_text)
        if not is_text(base_text) then
            refuse("join_uri expects a text base URI")
        end
        if not is_text(reference_text) then
            refuse("join_uri expects a text reference URI")
        end
        if base_text is "" then
            give back reference_text
        end

        set nup_join_base to parse_uri(base_text)
        set nup_join_ref to parse_uri(reference_text)

        if nup_join_ref.scheme is not nothing then
            set nup_join_absolute to {
                scheme: nup_join_ref.scheme,
                authority: nup_join_ref.authority,
                userinfo: nup_join_ref.userinfo,
                username: nup_join_ref.username,
                password: nup_join_ref.password,
                host: nup_join_ref.host,
                port: nup_join_ref.port,
                path: remove_dot_segments(nup_join_ref.path),
                query: nup_join_ref.query,
                fragment: nup_join_ref.fragment
            }
            give back format_uri(nup_join_absolute)
        end

        set nup_join_target to {
            scheme: nup_join_base.scheme,
            authority: nup_join_base.authority,
            userinfo: nup_join_base.userinfo,
            username: nup_join_base.username,
            password: nup_join_base.password,
            host: nup_join_base.host,
            port: nup_join_base.port,
            path: nup_join_base.path,
            query: nup_join_base.query,
            fragment: nup_join_ref.fragment
        }

        if nup_join_ref.authority is not nothing then
            set nup_join_target.authority to nup_join_ref.authority
            set nup_join_target.userinfo to nup_join_ref.userinfo
            set nup_join_target.username to nup_join_ref.username
            set nup_join_target.password to nup_join_ref.password
            set nup_join_target.host to nup_join_ref.host
            set nup_join_target.port to nup_join_ref.port
            set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
            set nup_join_target.query to nup_join_ref.query
        else
            if nup_join_ref.path is "" then
                if nup_join_ref.query is not nothing then
                    set nup_join_target.query to nup_join_ref.query
                end
            else
                if nup_join_base.scheme is nothing and nup_join_base.authority is nothing then
                    set nup_join_target.path to resolve_relative_base_path(nup_join_base.path, nup_join_ref.path)
                else if starts_with(nup_join_ref.path, "/") then
                    set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
                else
                    set nup_join_target.path to remove_dot_segments(merge_path(nup_join_base, nup_join_ref.path))
                end
                set nup_join_target.query to nup_join_ref.query
            end
        end

        give back format_uri(nup_join_target)
    end

    export parse_uri, normalize_uri, join_uri, query_pairs, format_uri
end
