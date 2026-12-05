module sys_env_path
    constant DEFAULT_SEPARATOR to ":"

    to _sep_fail(sep_fail_reason)
        assert(no, "sys_env_path: " + sep_fail_reason)
        give back nothing
    end

    to _require_text(sep_rt_value, sep_rt_label)
        if not is_text(sep_rt_value) then
            _sep_fail(sep_rt_label + " must be text")
        end
        if text.index_of(sep_rt_value, "\u0000") is not nothing then
            _sep_fail(sep_rt_label + " must not contain NUL")
        end
        give back sep_rt_value
    end

    to _require_separator(sep_rs_separator)
        if not is_text(sep_rs_separator) then
            _sep_fail("separator must be text")
        end
        if length(sep_rs_separator) is 0 then
            _sep_fail("separator must not be empty")
        end
        if text.index_of(sep_rs_separator, "\u0000") is not nothing then
            _sep_fail("separator must not contain NUL")
        end
        give back sep_rs_separator
    end

    to _char_at(sep_ca_source, sep_ca_index, sep_ca_total)
        if sep_ca_index < sep_ca_total then
            give back text.slice(sep_ca_source, sep_ca_index, 1)
        end
        give back ""
    end

    to _is_name_start(sep_ns_character)
        if sep_ns_character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_", sep_ns_character) is nothing then
            give back no
        end
        give back yes
    end

    to _is_name_character(sep_nc_character)
        if sep_nc_character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789", sep_nc_character) is nothing then
            give back no
        end
        give back yes
    end

    to _is_valid_name(sep_vn_name)
        if not is_text(sep_vn_name) then
            give back no
        end
        if length(sep_vn_name) is 0 then
            give back no
        end
        if not _is_name_start(text.slice(sep_vn_name, 0, 1)) then
            give back no
        end
        set sep_vn_index to 1
        while sep_vn_index < length(sep_vn_name)
            if not _is_name_character(text.slice(sep_vn_name, sep_vn_index, 1)) then
                give back no
            end
            set sep_vn_index to sep_vn_index + 1
        end
        give back yes
    end

    to _name_end(sep_ne_expression)
        if length(sep_ne_expression) is 0 then
            give back 0
        end
        if not _is_name_start(text.slice(sep_ne_expression, 0, 1)) then
            give back 0
        end
        set sep_ne_index to 1
        while sep_ne_index < length(sep_ne_expression)
            if not _is_name_character(_char_at(sep_ne_expression, sep_ne_index, length(sep_ne_expression))) then
                break
            end
            set sep_ne_index to sep_ne_index + 1
        end
        give back sep_ne_index
    end

    to _record_set(sep_rs_record, sep_rs_key, sep_rs_value)
        if not is_record(sep_rs_record) then
            set sep_rs_record to collections.namedtuple([], [])
        end
        set sep_rs_names to keys(sep_rs_record)
        set sep_rs_values to []
        set sep_rs_found to no
        for each sep_rs_name in sep_rs_names
            if sep_rs_name is sep_rs_key then
                set sep_rs_values to push(sep_rs_values, sep_rs_value)
                set sep_rs_found to yes
            else
                set sep_rs_values to push(sep_rs_values, collections.field(sep_rs_record, sep_rs_name))
            end
        end
        if sep_rs_found is no then
            set sep_rs_names to push(sep_rs_names, sep_rs_key)
            set sep_rs_values to push(sep_rs_values, sep_rs_value)
        end
        give back collections.namedtuple(sep_rs_names, sep_rs_values)
    end

    to _normalize_environment(sep_nenv_environment)
        if sep_nenv_environment is nothing then
            give back collections.namedtuple([], [])
        end
        if is_record(sep_nenv_environment) then
            set sep_nenv_result to collections.namedtuple([], [])
            for each sep_nenv_name in keys(sep_nenv_environment)
                if not is_text(sep_nenv_name) then
                    _sep_fail("environment keys must be text")
                end
                if text.index_of(sep_nenv_name, "\u0000") is not nothing then
                    _sep_fail("environment keys must not contain NUL")
                end
                if not _is_valid_name(sep_nenv_name) then
                    _sep_fail("invalid environment variable name '" + sep_nenv_name + "'")
                end
                set sep_nenv_raw to collections.field(sep_nenv_environment, sep_nenv_name)
                if is_text(sep_nenv_raw) then
                    if text.index_of(sep_nenv_raw, "\u0000") is not nothing then
                        _sep_fail("environment value for '" + sep_nenv_name + "' must not contain NUL")
                    end
                    set sep_nenv_result to _record_set(sep_nenv_result, sep_nenv_name, sep_nenv_raw)
                else if is_number(sep_nenv_raw) then
                    set sep_nenv_result to _record_set(sep_nenv_result, sep_nenv_name, to_text(sep_nenv_raw))
                else
                    _sep_fail("environment value for '" + sep_nenv_name + "' must be text or a number")
                end
            end
            give back sep_nenv_result
        end
        if is_list(sep_nenv_environment) then
            set sep_nenv_result to collections.namedtuple([], [])
            for each sep_nenv_item in sep_nenv_environment
                if not is_text(sep_nenv_item) then
                    _sep_fail("environment list entries must be text")
                end
                set sep_nenv_equals_at to text.index_of(sep_nenv_item, "=")
                if sep_nenv_equals_at is nothing then
                    _sep_fail("environment entry must contain '='")
                end
                if sep_nenv_equals_at is 0 then
                    _sep_fail("environment entry must have a non-empty name")
                end
                set sep_nenv_name to text.slice(sep_nenv_item, 0, sep_nenv_equals_at)
                if not _is_valid_name(sep_nenv_name) then
                    _sep_fail("invalid environment variable name '" + sep_nenv_name + "'")
                end
                set sep_nenv_raw to text.slice(sep_nenv_item, sep_nenv_equals_at + 1, length(sep_nenv_item) - sep_nenv_equals_at - 1)
                if text.index_of(sep_nenv_raw, "\u0000") is not nothing then
                    _sep_fail("environment value for '" + sep_nenv_name + "' must not contain NUL")
                end
                set sep_nenv_result to _record_set(sep_nenv_result, sep_nenv_name, sep_nenv_raw)
            end
            give back sep_nenv_result
        end
        _sep_fail("environment must be a record or a list")
        give back collections.namedtuple([], [])
    end

    to _environment_lookup(sep_el_environment, sep_el_name)
        if contains(keys(sep_el_environment), sep_el_name) then
            give back {found: yes, value: collections.field(sep_el_environment, sep_el_name)}
        end
        give back {found: no, value: ""}
    end

    to _find_brace_end(sep_fb_source, sep_fb_start)
        set sep_fb_depth to 1
        set sep_fb_index to sep_fb_start
        set sep_fb_total to length(sep_fb_source)
        while sep_fb_index < sep_fb_total
            set sep_fb_character to text.slice(sep_fb_source, sep_fb_index, 1)
            if sep_fb_character is "\\" then
                set sep_fb_index to sep_fb_index + 2
            else if sep_fb_character is "$" then
                if sep_fb_index + 1 < sep_fb_total then
                    set sep_fb_next_character to text.slice(sep_fb_source, sep_fb_index + 1, 1)
                    if sep_fb_next_character is "$" then
                        set sep_fb_index to sep_fb_index + 2
                    else if sep_fb_next_character is "{" then
                        set sep_fb_depth to sep_fb_depth + 1
                        set sep_fb_index to sep_fb_index + 2
                    else
                        set sep_fb_index to sep_fb_index + 1
                    end
                else
                    set sep_fb_index to sep_fb_index + 1
                end
            else if sep_fb_character is "}" then
                set sep_fb_depth to sep_fb_depth - 1
                if sep_fb_depth is 0 then
                    give back sep_fb_index
                end
                set sep_fb_index to sep_fb_index + 1
            else
                set sep_fb_index to sep_fb_index + 1
            end
        end
        give back nothing
    end

    to _braced_outcome(sep_bo_environment, sep_bo_expression)
        if length(sep_bo_expression) is 0 then
            _sep_fail("empty variable expansion")
        end
        if _char_at(sep_bo_expression, 0, length(sep_bo_expression)) is "#" then
            set sep_bo_length_name to text.slice(sep_bo_expression, 1, length(sep_bo_expression) - 1)
            if not _is_valid_name(sep_bo_length_name) then
                _sep_fail("invalid variable name in $" + "{" + sep_bo_expression + "}")
            end
            set sep_bo_length_entry to _environment_lookup(sep_bo_environment, sep_bo_length_name)
            give back {kind: "literal", text: to_text(length(sep_bo_length_entry.value)), env: sep_bo_environment}
        end
        set sep_bo_name_end to _name_end(sep_bo_expression)
        if sep_bo_name_end is 0 then
            _sep_fail("invalid variable name in $" + "{" + sep_bo_expression + "}")
        end
        set sep_bo_name to text.slice(sep_bo_expression, 0, sep_bo_name_end)
        set sep_bo_rest to text.slice(sep_bo_expression, sep_bo_name_end, length(sep_bo_expression) - sep_bo_name_end)
        set sep_bo_entry to _environment_lookup(sep_bo_environment, sep_bo_name)
        set sep_bo_value to sep_bo_entry.value
        set sep_bo_found to sep_bo_entry.found
        set sep_bo_nonempty to no
        if sep_bo_found then
            if sep_bo_value is not "" then
                set sep_bo_nonempty to yes
            end
        end
        if sep_bo_rest is "" then
            give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, ":-") then
            if sep_bo_nonempty then
                give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
            end
            give back {kind: "word", text: text.slice(sep_bo_rest, 2, length(sep_bo_rest) - 2), env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, "-") then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
            end
            give back {kind: "word", text: text.slice(sep_bo_rest, 1, length(sep_bo_rest) - 1), env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, ":+") then
            if sep_bo_nonempty then
                give back {kind: "word", text: text.slice(sep_bo_rest, 2, length(sep_bo_rest) - 2), env: sep_bo_environment}
            end
            give back {kind: "literal", text: "", env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, "+") then
            if sep_bo_found then
                give back {kind: "word", text: text.slice(sep_bo_rest, 1, length(sep_bo_rest) - 1), env: sep_bo_environment}
            end
            give back {kind: "literal", text: "", env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, ":=") then
            if sep_bo_nonempty then
                give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
            end
            give back {kind: "assign", text: text.slice(sep_bo_rest, 2, length(sep_bo_rest) - 2), name: sep_bo_name, env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, "=") then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
            end
            give back {kind: "assign", text: text.slice(sep_bo_rest, 1, length(sep_bo_rest) - 1), name: sep_bo_name, env: sep_bo_environment}
        end
        if text.starts_with(sep_bo_rest, ":?") then
            if sep_bo_nonempty then
                give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
            end
            set sep_bo_message to text.slice(sep_bo_rest, 2, length(sep_bo_rest) - 2)
            if sep_bo_message is "" then
                set sep_bo_message to sep_bo_name + " is unset or empty"
            end
            _sep_fail(sep_bo_message)
        end
        if text.starts_with(sep_bo_rest, "?") then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value, env: sep_bo_environment}
            end
            set sep_bo_message to text.slice(sep_bo_rest, 1, length(sep_bo_rest) - 1)
            if sep_bo_message is "" then
                set sep_bo_message to sep_bo_name + " is unset"
            end
            _sep_fail(sep_bo_message)
        end
        _sep_fail("malformed variable expansion $" + "{" + sep_bo_expression + "}")
        give back {kind: "literal", text: "", env: sep_bo_environment}
    end

    to _drop_last(sep_dl_items)
        set sep_dl_result to []
        set sep_dl_index to 0
        set sep_dl_limit to length(sep_dl_items) - 1
        while sep_dl_index < sep_dl_limit
            set sep_dl_result to push(sep_dl_result, sep_dl_items[sep_dl_index])
            set sep_dl_index to sep_dl_index + 1
        end
        give back sep_dl_result
    end

    to _expand_text(sep_et_source, sep_et_environment)
        set sep_et_pending to [sep_et_source]
        set sep_et_result to ""
        set sep_et_env to sep_et_environment
        set sep_et_operations to 0
        while length(sep_et_pending) > 0
            set sep_et_operations to sep_et_operations + 1
            if sep_et_operations > 100000 then
                _sep_fail("variable expansion is too complex")
            end
            set sep_et_frame to sep_et_pending[length(sep_et_pending) - 1]
            set sep_et_pending to _drop_last(sep_et_pending)
            if is_record(sep_et_frame) then
                if sep_et_frame.kind is "assign" then
                    set sep_et_assigned to text.slice(sep_et_result, sep_et_frame.start, length(sep_et_result) - sep_et_frame.start)
                    set sep_et_env to _record_set(sep_et_env, sep_et_frame.name, sep_et_assigned)
                end
            else
                set sep_et_current to sep_et_frame
                set sep_et_index to 0
                set sep_et_total to length(sep_et_current)
                while sep_et_index < sep_et_total
                    set sep_et_character to _char_at(sep_et_current, sep_et_index, sep_et_total)
                    if sep_et_character is "\\" then
                        if sep_et_index + 1 < sep_et_total then
                            set sep_et_next_character to text.slice(sep_et_current, sep_et_index + 1, 1)
                            if sep_et_next_character is "$" or sep_et_next_character is "\\" or sep_et_next_character is "{" or sep_et_next_character is "}" then
                                set sep_et_result to sep_et_result + sep_et_next_character
                                set sep_et_index to sep_et_index + 2
                            else
                                set sep_et_result to sep_et_result + "\\"
                                set sep_et_index to sep_et_index + 1
                            end
                        else
                            set sep_et_result to sep_et_result + "\\"
                            set sep_et_index to sep_et_index + 1
                        end
                    else if sep_et_character is not "$" then
                        set sep_et_result to sep_et_result + sep_et_character
                        set sep_et_index to sep_et_index + 1
                    else
                        if sep_et_index + 1 >= sep_et_total then
                            set sep_et_result to sep_et_result + "$"
                            set sep_et_index to sep_et_index + 1
                        else
                            set sep_et_next_character to text.slice(sep_et_current, sep_et_index + 1, 1)
                            if sep_et_next_character is "$" then
                                set sep_et_result to sep_et_result + "$"
                                set sep_et_index to sep_et_index + 2
                            else if sep_et_next_character is "{" then
                                set sep_et_close_index to _find_brace_end(sep_et_current, sep_et_index + 2)
                                if sep_et_close_index is nothing then
                                    _sep_fail("unterminated variable expansion")
                                end
                                set sep_et_expression to text.slice(sep_et_current, sep_et_index + 2, sep_et_close_index - sep_et_index - 2)
                                set sep_et_outcome to _braced_outcome(sep_et_env, sep_et_expression)
                                if sep_et_outcome.kind is "word" then
                                    set sep_et_remainder to text.slice(sep_et_current, sep_et_close_index + 1, sep_et_total - sep_et_close_index - 1)
                                    if sep_et_remainder is not "" then
                                        set sep_et_pending to push(sep_et_pending, sep_et_remainder)
                                    end
                                    set sep_et_pending to push(sep_et_pending, sep_et_outcome.text)
                                    set sep_et_index to sep_et_total
                                    break
                                else if sep_et_outcome.kind is "assign" then
                                    set sep_et_remainder to text.slice(sep_et_current, sep_et_close_index + 1, sep_et_total - sep_et_close_index - 1)
                                    if sep_et_remainder is not "" then
                                        set sep_et_pending to push(sep_et_pending, sep_et_remainder)
                                    end
                                    set sep_et_pending to push(sep_et_pending, {kind: "assign", name: sep_et_outcome.name, start: length(sep_et_result)})
                                    set sep_et_pending to push(sep_et_pending, sep_et_outcome.text)
                                    set sep_et_index to sep_et_total
                                    break
                                else
                                    set sep_et_result to sep_et_result + sep_et_outcome.text
                                    set sep_et_env to sep_et_outcome.env
                                    set sep_et_index to sep_et_close_index + 1
                                end
                            else if _is_name_start(sep_et_next_character) then
                                set sep_et_name_end to sep_et_index + 1
                                while sep_et_name_end < sep_et_total
                                    if not _is_name_character(_char_at(sep_et_current, sep_et_name_end, sep_et_total)) then
                                        break
                                    end
                                    set sep_et_name_end to sep_et_name_end + 1
                                end
                                set sep_et_name to text.slice(sep_et_current, sep_et_index + 1, sep_et_name_end - sep_et_index - 1)
                                set sep_et_entry to _environment_lookup(sep_et_env, sep_et_name)
                                set sep_et_result to sep_et_result + sep_et_entry.value
                                set sep_et_index to sep_et_name_end
                            else
                                set sep_et_result to sep_et_result + "$"
                                set sep_et_index to sep_et_index + 1
                            end
                        end
                    end
                end
            end
        end
        give back {text: sep_et_result, env: sep_et_env}
    end

    to split_path_with(sep_spw_value, sep_spw_separator)
        set sep_spw_source to _require_text(sep_spw_value, "path list")
        set sep_spw_chosen to _require_separator(sep_spw_separator)
        give back text.split(sep_spw_source, sep_spw_chosen)
    end

    to split_path(sep_sp_value)
        set sep_sp_source to _require_text(sep_sp_value, "path list")
        give back text.split(sep_sp_source, DEFAULT_SEPARATOR)
    end

    to join_path_with(sep_jpw_entries, sep_jpw_separator)
        if not is_list(sep_jpw_entries) then
            _sep_fail("path entries must be a list")
        end
        set sep_jpw_chosen to _require_separator(sep_jpw_separator)
        set sep_jpw_checked to []
        for each sep_jpw_entry in sep_jpw_entries
            if not is_text(sep_jpw_entry) then
                _sep_fail("path entry must be text")
            end
            if text.index_of(sep_jpw_entry, "\u0000") is not nothing then
                _sep_fail("path entry must not contain NUL")
            end
            set sep_jpw_checked to push(sep_jpw_checked, sep_jpw_entry)
        end
        give back text.join(sep_jpw_checked, sep_jpw_chosen)
    end

    to join_path(sep_jp_entries)
        give back join_path_with(sep_jp_entries, DEFAULT_SEPARATOR)
    end

    to normalize(sep_n_path)
        set sep_n_source to _require_text(sep_n_path, "path")
        if sep_n_source is "" then
            give back "."
        end
        set sep_n_absolute to no
        if _char_at(sep_n_source, 0, length(sep_n_source)) is "/" then
            set sep_n_absolute to yes
        end
        set sep_n_components to []
        set sep_n_index to 0
        set sep_n_total to length(sep_n_source)
        while sep_n_index < sep_n_total
            while sep_n_index < sep_n_total
                if _char_at(sep_n_source, sep_n_index, sep_n_total) is not "/" then
                    break
                end
                set sep_n_index to sep_n_index + 1
            end
            if sep_n_index >= sep_n_total then
                break
            end
            set sep_n_start to sep_n_index
            while sep_n_index < sep_n_total
                if _char_at(sep_n_source, sep_n_index, sep_n_total) is "/" then
                    break
                end
                set sep_n_index to sep_n_index + 1
            end
            set sep_n_segment to text.slice(sep_n_source, sep_n_start, sep_n_index - sep_n_start)
            if sep_n_segment is "." then
                set sep_n_segment to ""
            else if sep_n_segment is ".." then
                if length(sep_n_components) > 0 then
                    if sep_n_components[length(sep_n_components) - 1] is not ".." then
                        set sep_n_components to _drop_last(sep_n_components)
                        set sep_n_segment to ""
                    else if sep_n_absolute then
                        set sep_n_segment to ""
                    end
                else if sep_n_absolute then
                    set sep_n_segment to ""
                end
            end
            if sep_n_segment is not "" then
                set sep_n_components to push(sep_n_components, sep_n_segment)
            end
        end
        if length(sep_n_components) is 0 then
            if sep_n_absolute then
                give back "/"
            end
            give back "."
        end
        set sep_n_result to text.join(sep_n_components, "/")
        if sep_n_absolute then
            give back "/" + sep_n_result
        end
        give back sep_n_result
    end

    to expand_vars(sep_ev_value, sep_ev_environment)
        set sep_ev_source to _require_text(sep_ev_value, "path")
        set sep_ev_normalized_environment to _normalize_environment(sep_ev_environment)
        set sep_ev_expanded to _expand_text(sep_ev_source, sep_ev_normalized_environment)
        give back sep_ev_expanded.text
    end

    to is_absolute(sep_ia_path)
        set sep_ia_source to _require_text(sep_ia_path, "path")
        if _char_at(sep_ia_source, 0, length(sep_ia_source)) is "/" then
            give back yes
        end
        give back no
    end

    export split_path, split_path_with, join_path, join_path_with, normalize, expand_vars, is_absolute
end
