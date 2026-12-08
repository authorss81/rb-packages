module sys_env_path
    constant DEFAULT_SEPARATOR to ":"
    constant MAX_TEXT_LENGTH to 8388608
    constant MAX_ENVIRONMENT_ENTRIES to 100000
    constant MAX_PATH_ENTRIES to 1000000
    constant MAX_EXPANSION_OPERATIONS to 100000
    constant ENVIRONMENT_OVERLAY_LIMIT to 256

    to _sep_fail(sep_fail_reason)
        assert(no, "sys_env_path: " + sep_fail_reason)
        give back nothing
    end

    to _require_text(sep_rt_value, sep_rt_label)
        if not is_text(sep_rt_value) then
            _sep_fail(sep_rt_label + " must be text")
        end
        if length(sep_rt_value) > MAX_TEXT_LENGTH then
            _sep_fail(sep_rt_label + " must be at most " + to_text(MAX_TEXT_LENGTH) + " characters")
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
        if length(sep_rs_separator) > MAX_TEXT_LENGTH then
            _sep_fail("separator must be at most " + to_text(MAX_TEXT_LENGTH) + " characters")
        end
        if text.index_of(sep_rs_separator, "\u0000") is not nothing then
            _sep_fail("separator must not contain NUL")
        end
        give back sep_rs_separator
    end

    to _require_text_length(sep_rtl_value, sep_rtl_label)
        if length(sep_rtl_value) > MAX_TEXT_LENGTH then
            _sep_fail(sep_rtl_label + " must be at most " + to_text(MAX_TEXT_LENGTH) + " characters")
        end
        give back sep_rtl_value
    end

    to _char_at(sep_ca_source, sep_ca_index, sep_ca_total)
        if sep_ca_index >= 0 and sep_ca_index < sep_ca_total then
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

    to _name_end_at(sep_nea_source, sep_nea_start, sep_nea_stop)
        if sep_nea_start >= sep_nea_stop then
            give back sep_nea_start
        end
        if not _is_name_start(_char_at(sep_nea_source, sep_nea_start, sep_nea_stop)) then
            give back sep_nea_start
        end
        set sep_nea_index to sep_nea_start + 1
        while sep_nea_index < sep_nea_stop
            if not _is_name_character(_char_at(sep_nea_source, sep_nea_index, sep_nea_stop)) then
                break
            end
            set sep_nea_index to sep_nea_index + 1
        end
        give back sep_nea_index
    end

    to _valid_name_range(sep_vnr_source, sep_vnr_start, sep_vnr_stop)
        if sep_vnr_start >= sep_vnr_stop then
            give back no
        end
        if not _is_name_start(_char_at(sep_vnr_source, sep_vnr_start, sep_vnr_stop)) then
            give back no
        end
        set sep_vnr_index to sep_vnr_start + 1
        while sep_vnr_index < sep_vnr_stop
            if not _is_name_character(_char_at(sep_vnr_source, sep_vnr_index, sep_vnr_stop)) then
                give back no
            end
            set sep_vnr_index to sep_vnr_index + 1
        end
        give back yes
    end

    to _dedupe_pairs(sep_dp_names, sep_dp_values)
        if length(sep_dp_names) is 0 then
            give back {names: [], values: []}
        end
        set sep_dp_entries to []
        set sep_dp_index to 0
        while sep_dp_index < length(sep_dp_names)
            append("sep_dp_entries", {name: sep_dp_names[sep_dp_index], value: sep_dp_values[sep_dp_index]})
            set sep_dp_index to sep_dp_index + 1
        end
        set sep_dp_sorted to sort(sep_dp_entries, "name")
        set sep_dp_result_names to []
        set sep_dp_result_values to []
        set sep_dp_index to 0
        while sep_dp_index < length(sep_dp_sorted)
            set sep_dp_last to yes
            if sep_dp_index + 1 < length(sep_dp_sorted) then
                if sep_dp_sorted[sep_dp_index + 1].name is sep_dp_sorted[sep_dp_index].name then
                    set sep_dp_last to no
                end
            end
            if sep_dp_last then
                append("sep_dp_result_names", sep_dp_sorted[sep_dp_index].name)
                append("sep_dp_result_values", sep_dp_sorted[sep_dp_index].value)
            end
            set sep_dp_index to sep_dp_index + 1
        end
        give back {names: sep_dp_result_names, values: sep_dp_result_values}
    end

    to _environment_from_parts(sep_efp_names, sep_efp_values)
        give back {base: collections.namedtuple(sep_efp_names, sep_efp_values), names: sep_efp_names, values: sep_efp_values}
    end

    to _normalize_environment(sep_nenv_environment)
        if sep_nenv_environment is nothing then
            give back _environment_from_parts([], [])
        end
        if is_record(sep_nenv_environment) then
            set sep_nenv_names to keys(sep_nenv_environment)
            if length(sep_nenv_names) > MAX_ENVIRONMENT_ENTRIES then
                _sep_fail("environment must have at most " + to_text(MAX_ENVIRONMENT_ENTRIES) + " entries")
            end
            set sep_nenv_values to []
            for each sep_nenv_name in sep_nenv_names
                if not is_text(sep_nenv_name) then
                    _sep_fail("environment keys must be text")
                end
                _require_text_length(sep_nenv_name, "environment key")
                if text.index_of(sep_nenv_name, "\u0000") is not nothing then
                    _sep_fail("environment keys must not contain NUL")
                end
                if not _is_valid_name(sep_nenv_name) then
                    _sep_fail("invalid environment variable name '" + sep_nenv_name + "'")
                end
                set sep_nenv_raw to collections.field(sep_nenv_environment, sep_nenv_name)
                if is_text(sep_nenv_raw) then
                    _require_text_length(sep_nenv_raw, "environment value for '" + sep_nenv_name + "'")
                    if text.index_of(sep_nenv_raw, "\u0000") is not nothing then
                        _sep_fail("environment value for '" + sep_nenv_name + "' must not contain NUL")
                    end
                    append("sep_nenv_values", sep_nenv_raw)
                else if is_number(sep_nenv_raw) then
                    append("sep_nenv_values", to_text(sep_nenv_raw))
                else
                    _sep_fail("environment value for '" + sep_nenv_name + "' must be text or a number")
                end
            end
            give back _environment_from_parts(sep_nenv_names, sep_nenv_values)
        end
        if is_list(sep_nenv_environment) then
            if length(sep_nenv_environment) > MAX_ENVIRONMENT_ENTRIES then
                _sep_fail("environment must have at most " + to_text(MAX_ENVIRONMENT_ENTRIES) + " entries")
            end
            set sep_nenv_names to []
            set sep_nenv_values to []
            for each sep_nenv_item in sep_nenv_environment
                if not is_text(sep_nenv_item) then
                    _sep_fail("environment list entries must be text")
                end
                _require_text_length(sep_nenv_item, "environment list entry")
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
                append("sep_nenv_names", sep_nenv_name)
                append("sep_nenv_values", sep_nenv_raw)
            end
            set sep_nenv_unique to _dedupe_pairs(sep_nenv_names, sep_nenv_values)
            give back _environment_from_parts(sep_nenv_unique.names, sep_nenv_unique.values)
        end
        _sep_fail("environment must be a record or a list")
        give back _environment_from_parts([], [])
    end

    to _environment_lookup(sep_el_base, sep_el_overlay_names, sep_el_overlay_values, sep_el_name)
        set sep_el_index to length(sep_el_overlay_names) - 1
        while sep_el_index >= 0
            if sep_el_overlay_names[sep_el_index] is sep_el_name then
                give back {found: yes, value: sep_el_overlay_values[sep_el_index]}
            end
            set sep_el_index to sep_el_index - 1
        end
        set sep_el_value to might fail collections.field(sep_el_base, sep_el_name)
        if sep_el_value is nothing then
            give back {found: no, value: ""}
        end
        give back {found: yes, value: sep_el_value}
    end

    to _environment_fold(sep_ef_base, sep_ef_base_names, sep_ef_base_values, sep_ef_overlay_names, sep_ef_overlay_values)
        if length(sep_ef_overlay_names) is 0 then
            give back {base: sep_ef_base, names: sep_ef_base_names, values: sep_ef_base_values}
        end
        set sep_ef_unique to _dedupe_pairs(sep_ef_overlay_names, sep_ef_overlay_values)
        set sep_ef_overlay_base to collections.namedtuple(sep_ef_unique.names, sep_ef_unique.values)
        set sep_ef_names to []
        set sep_ef_values to []
        set sep_ef_index to 0
        while sep_ef_index < length(sep_ef_base_names)
            set sep_ef_name to sep_ef_base_names[sep_ef_index]
            set sep_ef_override to might fail collections.field(sep_ef_overlay_base, sep_ef_name)
            append("sep_ef_names", sep_ef_name)
            if sep_ef_override is nothing then
                append("sep_ef_values", sep_ef_base_values[sep_ef_index])
            else
                append("sep_ef_values", sep_ef_override)
            end
            set sep_ef_index to sep_ef_index + 1
        end
        set sep_ef_index to 0
        while sep_ef_index < length(sep_ef_unique.names)
            set sep_ef_name to sep_ef_unique.names[sep_ef_index]
            set sep_ef_existing to might fail collections.field(sep_ef_base, sep_ef_name)
            if sep_ef_existing is nothing then
                append("sep_ef_names", sep_ef_name)
                append("sep_ef_values", sep_ef_unique.values[sep_ef_index])
            end
            set sep_ef_index to sep_ef_index + 1
        end
        give back _environment_from_parts(sep_ef_names, sep_ef_values)
    end

    to _brace_map(sep_bm_source)
        set sep_bm_names to []
        set sep_bm_values to []
        if not text.contains(sep_bm_source, "$" + "{") then
            give back collections.namedtuple(sep_bm_names, sep_bm_values)
        end
        set sep_bm_stack to collections.deque([])
        set sep_bm_index to 0
        set sep_bm_total to length(sep_bm_source)
        while sep_bm_index < sep_bm_total
            set sep_bm_character to text.slice(sep_bm_source, sep_bm_index, 1)
            if sep_bm_character is "\\" then
                set sep_bm_index to sep_bm_index + 2
            else if sep_bm_character is "$" then
                if sep_bm_index + 1 < sep_bm_total then
                    set sep_bm_next_character to text.slice(sep_bm_source, sep_bm_index + 1, 1)
                    if sep_bm_next_character is "$" then
                        set sep_bm_index to sep_bm_index + 2
                    else if sep_bm_next_character is "{" then
                        set sep_bm_stack to collections.push_right(sep_bm_stack, sep_bm_index + 1)
                        set sep_bm_index to sep_bm_index + 2
                    else
                        set sep_bm_index to sep_bm_index + 1
                    end
                else
                    set sep_bm_index to sep_bm_index + 1
                end
            else if sep_bm_character is "}" then
                if length(sep_bm_stack) > 0 then
                    set sep_bm_popped to collections.pop_right(sep_bm_stack)
                    set sep_bm_stack to sep_bm_popped.deque
                    append("sep_bm_names", to_text(sep_bm_popped.value))
                    append("sep_bm_values", sep_bm_index)
                end
                set sep_bm_index to sep_bm_index + 1
            else
                set sep_bm_index to sep_bm_index + 1
            end
        end
        give back collections.namedtuple(sep_bm_names, sep_bm_values)
    end

    to _brace_close(sep_bc_map, sep_bc_open)
        give back might fail collections.field(sep_bc_map, to_text(sep_bc_open))
    end

    to _braced_outcome(sep_bo_base, sep_bo_overlay_names, sep_bo_overlay_values, sep_bo_source, sep_bo_expression_start, sep_bo_expression_stop)
        if sep_bo_expression_start >= sep_bo_expression_stop then
            _sep_fail("empty variable expansion")
        end
        if _char_at(sep_bo_source, sep_bo_expression_start, sep_bo_expression_stop) is "#" then
            set sep_bo_length_start to sep_bo_expression_start + 1
            if not _valid_name_range(sep_bo_source, sep_bo_length_start, sep_bo_expression_stop) then
                set sep_bo_expression to text.slice(sep_bo_source, sep_bo_expression_start, sep_bo_expression_stop - sep_bo_expression_start)
                _sep_fail("invalid variable name in $" + "{" + sep_bo_expression + "}")
            end
            set sep_bo_length_name to text.slice(sep_bo_source, sep_bo_length_start, sep_bo_expression_stop - sep_bo_length_start)
            set sep_bo_length_entry to _environment_lookup(sep_bo_base, sep_bo_overlay_names, sep_bo_overlay_values, sep_bo_length_name)
            give back {kind: "literal", text: to_text(length(sep_bo_length_entry.value))}
        end
        set sep_bo_name_end to _name_end_at(sep_bo_source, sep_bo_expression_start, sep_bo_expression_stop)
        if sep_bo_name_end is sep_bo_expression_start then
            set sep_bo_expression to text.slice(sep_bo_source, sep_bo_expression_start, sep_bo_expression_stop - sep_bo_expression_start)
            _sep_fail("invalid variable name in $" + "{" + sep_bo_expression + "}")
        end
        set sep_bo_name to text.slice(sep_bo_source, sep_bo_expression_start, sep_bo_name_end - sep_bo_expression_start)
        set sep_bo_entry to _environment_lookup(sep_bo_base, sep_bo_overlay_names, sep_bo_overlay_values, sep_bo_name)
        set sep_bo_value to sep_bo_entry.value
        set sep_bo_found to sep_bo_entry.found
        set sep_bo_nonempty to no
        if sep_bo_found then
            if sep_bo_value is not "" then
                set sep_bo_nonempty to yes
            end
        end
        if sep_bo_name_end >= sep_bo_expression_stop then
            give back {kind: "literal", text: sep_bo_value}
        end
        set sep_bo_first to _char_at(sep_bo_source, sep_bo_name_end, sep_bo_expression_stop)
        set sep_bo_second to _char_at(sep_bo_source, sep_bo_name_end + 1, sep_bo_expression_stop)
        if sep_bo_first is ":" then
            if sep_bo_second is "-" then
                if sep_bo_nonempty then
                    give back {kind: "literal", text: sep_bo_value}
                end
                give back {kind: "word", start: sep_bo_name_end + 2, stop: sep_bo_expression_stop}
            end
            if sep_bo_second is "+" then
                if sep_bo_nonempty then
                    give back {kind: "word", start: sep_bo_name_end + 2, stop: sep_bo_expression_stop}
                end
                give back {kind: "literal", text: ""}
            end
            if sep_bo_second is "=" then
                if sep_bo_nonempty then
                    give back {kind: "literal", text: sep_bo_value}
                end
                give back {kind: "assign", name: sep_bo_name, start: sep_bo_name_end + 2, stop: sep_bo_expression_stop}
            end
            if sep_bo_second is "?" then
                if sep_bo_nonempty then
                    give back {kind: "literal", text: sep_bo_value}
                end
                set sep_bo_message to text.slice(sep_bo_source, sep_bo_name_end + 2, sep_bo_expression_stop - sep_bo_name_end - 2)
                if sep_bo_message is "" then
                    set sep_bo_message to sep_bo_name + " is unset or empty"
                end
                _sep_fail(sep_bo_message)
            end
        else if sep_bo_first is "-" then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value}
            end
            give back {kind: "word", start: sep_bo_name_end + 1, stop: sep_bo_expression_stop}
        else if sep_bo_first is "+" then
            if sep_bo_found then
                give back {kind: "word", start: sep_bo_name_end + 1, stop: sep_bo_expression_stop}
            end
            give back {kind: "literal", text: ""}
        else if sep_bo_first is "=" then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value}
            end
            give back {kind: "assign", name: sep_bo_name, start: sep_bo_name_end + 1, stop: sep_bo_expression_stop}
        else if sep_bo_first is "?" then
            if sep_bo_found then
                give back {kind: "literal", text: sep_bo_value}
            end
            set sep_bo_message to text.slice(sep_bo_source, sep_bo_name_end + 1, sep_bo_expression_stop - sep_bo_name_end - 1)
            if sep_bo_message is "" then
                set sep_bo_message to sep_bo_name + " is unset"
            end
            _sep_fail(sep_bo_message)
        end
        set sep_bo_expression to text.slice(sep_bo_source, sep_bo_expression_start, sep_bo_expression_stop - sep_bo_expression_start)
        _sep_fail("malformed variable expansion $" + "{" + sep_bo_expression + "}")
        give back {kind: "literal", text: ""}
    end

    to _checked_output_length(sep_col_current, sep_col_addition)
        set sep_col_total to sep_col_current + length(sep_col_addition)
        if sep_col_total > MAX_TEXT_LENGTH then
            _sep_fail("expanded text must be at most " + to_text(MAX_TEXT_LENGTH) + " characters")
        end
        give back sep_col_total
    end

    to _join_chunks_from(sep_jcf_chunks, sep_jcf_start)
        set sep_jcf_parts to []
        set sep_jcf_index to sep_jcf_start
        while sep_jcf_index < length(sep_jcf_chunks)
            append("sep_jcf_parts", sep_jcf_chunks[sep_jcf_index])
            set sep_jcf_index to sep_jcf_index + 1
        end
        give back text.join(sep_jcf_parts, "")
    end

    to _expand_text(sep_et_source, sep_et_base, sep_et_base_names, sep_et_base_values)
        set sep_et_brace_map to _brace_map(sep_et_source)
        set sep_et_pending to collections.deque([{kind: "text", start: 0, stop: length(sep_et_source)}])
        set sep_et_chunks to []
        set sep_et_length to 0
        set sep_et_base to sep_et_base
        set sep_et_base_names to sep_et_base_names
        set sep_et_base_values to sep_et_base_values
        set sep_et_overlay_names to []
        set sep_et_overlay_values to []
        set sep_et_operations to 0
        while length(sep_et_pending) > 0
            set sep_et_operations to sep_et_operations + 1
            if sep_et_operations > MAX_EXPANSION_OPERATIONS then
                _sep_fail("variable expansion is too complex")
            end
            set sep_et_popped to collections.pop_right(sep_et_pending)
            set sep_et_pending to sep_et_popped.deque
            set sep_et_frame to sep_et_popped.value
            if sep_et_frame.kind is "assign" then
                set sep_et_assigned to _join_chunks_from(sep_et_chunks, sep_et_frame.start)
                append("sep_et_overlay_names", sep_et_frame.name)
                append("sep_et_overlay_values", sep_et_assigned)
                if length(sep_et_overlay_names) >= ENVIRONMENT_OVERLAY_LIMIT then
                    set sep_et_folded to _environment_fold(sep_et_base, sep_et_base_names, sep_et_base_values, sep_et_overlay_names, sep_et_overlay_values)
                    set sep_et_base to sep_et_folded.base
                    set sep_et_base_names to sep_et_folded.names
                    set sep_et_base_values to sep_et_folded.values
                    set sep_et_overlay_names to []
                    set sep_et_overlay_values to []
                end
            else
                set sep_et_index to sep_et_frame.start
                set sep_et_stop to sep_et_frame.stop
                while sep_et_index < sep_et_stop
                    set sep_et_character to text.slice(sep_et_source, sep_et_index, 1)
                    if sep_et_character is "\\" then
                        if sep_et_index + 1 < sep_et_stop then
                            set sep_et_next_character to text.slice(sep_et_source, sep_et_index + 1, 1)
                            if sep_et_next_character is "$" or sep_et_next_character is "\\" or sep_et_next_character is "{" or sep_et_next_character is "}" then
                                set sep_et_length to _checked_output_length(sep_et_length, sep_et_next_character)
                                append("sep_et_chunks", sep_et_next_character)
                                set sep_et_index to sep_et_index + 2
                            else
                                set sep_et_length to _checked_output_length(sep_et_length, "\\")
                                append("sep_et_chunks", "\\")
                                set sep_et_index to sep_et_index + 1
                            end
                        else
                            set sep_et_length to _checked_output_length(sep_et_length, "\\")
                            append("sep_et_chunks", "\\")
                            set sep_et_index to sep_et_index + 1
                        end
                    else if sep_et_character is not "$" then
                        set sep_et_run_start to sep_et_index
                        while sep_et_index < sep_et_stop
                            set sep_et_run_character to text.slice(sep_et_source, sep_et_index, 1)
                            if sep_et_run_character is "$" or sep_et_run_character is "\\" then
                                break
                            end
                            set sep_et_index to sep_et_index + 1
                        end
                        set sep_et_run to text.slice(sep_et_source, sep_et_run_start, sep_et_index - sep_et_run_start)
                        set sep_et_length to _checked_output_length(sep_et_length, sep_et_run)
                        append("sep_et_chunks", sep_et_run)
                    else
                        if sep_et_index + 1 >= sep_et_stop then
                            set sep_et_length to _checked_output_length(sep_et_length, "$")
                            append("sep_et_chunks", "$")
                            set sep_et_index to sep_et_index + 1
                        else
                            set sep_et_next_character to text.slice(sep_et_source, sep_et_index + 1, 1)
                            if sep_et_next_character is "$" then
                                set sep_et_length to _checked_output_length(sep_et_length, "$")
                                append("sep_et_chunks", "$")
                                set sep_et_index to sep_et_index + 2
                            else if sep_et_next_character is "{" then
                                set sep_et_open to sep_et_index + 1
                                set sep_et_close to _brace_close(sep_et_brace_map, sep_et_open)
                                if sep_et_close is nothing then
                                    _sep_fail("unterminated variable expansion")
                                end
                                set sep_et_outcome to _braced_outcome(sep_et_base, sep_et_overlay_names, sep_et_overlay_values, sep_et_source, sep_et_index + 2, sep_et_close)
                                if sep_et_outcome.kind is "word" then
                                    set sep_et_remainder_start to sep_et_close + 1
                                    if sep_et_remainder_start < sep_et_stop then
                                        set sep_et_pending to collections.push_right(sep_et_pending, {kind: "text", start: sep_et_remainder_start, stop: sep_et_stop})
                                    end
                                    set sep_et_pending to collections.push_right(sep_et_pending, {kind: "text", start: sep_et_outcome.start, stop: sep_et_outcome.stop})
                                    set sep_et_index to sep_et_stop
                                    break
                                else if sep_et_outcome.kind is "assign" then
                                    set sep_et_remainder_start to sep_et_close + 1
                                    if sep_et_remainder_start < sep_et_stop then
                                        set sep_et_pending to collections.push_right(sep_et_pending, {kind: "text", start: sep_et_remainder_start, stop: sep_et_stop})
                                    end
                                    set sep_et_pending to collections.push_right(sep_et_pending, {kind: "assign", name: sep_et_outcome.name, start: length(sep_et_chunks)})
                                    set sep_et_pending to collections.push_right(sep_et_pending, {kind: "text", start: sep_et_outcome.start, stop: sep_et_outcome.stop})
                                    set sep_et_index to sep_et_stop
                                    break
                                else
                                    set sep_et_length to _checked_output_length(sep_et_length, sep_et_outcome.text)
                                    append("sep_et_chunks", sep_et_outcome.text)
                                    set sep_et_index to sep_et_close + 1
                                end
                            else if _is_name_start(sep_et_next_character) then
                                set sep_et_name_end to sep_et_index + 1
                                while sep_et_name_end < sep_et_stop
                                    if not _is_name_character(text.slice(sep_et_source, sep_et_name_end, 1)) then
                                        break
                                    end
                                    set sep_et_name_end to sep_et_name_end + 1
                                end
                                set sep_et_name to text.slice(sep_et_source, sep_et_index + 1, sep_et_name_end - sep_et_index - 1)
                                set sep_et_entry to _environment_lookup(sep_et_base, sep_et_overlay_names, sep_et_overlay_values, sep_et_name)
                                set sep_et_length to _checked_output_length(sep_et_length, sep_et_entry.value)
                                append("sep_et_chunks", sep_et_entry.value)
                                set sep_et_index to sep_et_name_end
                            else
                                set sep_et_length to _checked_output_length(sep_et_length, "$")
                                append("sep_et_chunks", "$")
                                set sep_et_index to sep_et_index + 1
                            end
                        end
                    end
                end
            end
        end
        give back text.join(sep_et_chunks, "")
    end

    to _checked_split(sep_cs_source, sep_cs_separator)
        set sep_cs_entries to text.count(sep_cs_source, sep_cs_separator) + 1
        if sep_cs_entries > MAX_PATH_ENTRIES then
            _sep_fail("path list must have at most " + to_text(MAX_PATH_ENTRIES) + " entries")
        end
        set sep_cs_result to text.split(sep_cs_source, sep_cs_separator)
        if length(sep_cs_result) > MAX_PATH_ENTRIES then
            _sep_fail("path list must have at most " + to_text(MAX_PATH_ENTRIES) + " entries")
        end
        give back sep_cs_result
    end

    to split_path_with(sep_spw_value, sep_spw_separator)
        set sep_spw_source to _require_text(sep_spw_value, "path list")
        set sep_spw_chosen to _require_separator(sep_spw_separator)
        give back _checked_split(sep_spw_source, sep_spw_chosen)
    end

    to split_path(sep_sp_value)
        set sep_sp_source to _require_text(sep_sp_value, "path list")
        give back _checked_split(sep_sp_source, DEFAULT_SEPARATOR)
    end

    to join_path_with(sep_jpw_entries, sep_jpw_separator)
        if not is_list(sep_jpw_entries) then
            _sep_fail("path entries must be a list")
        end
        if length(sep_jpw_entries) > MAX_PATH_ENTRIES then
            _sep_fail("path entries must have at most " + to_text(MAX_PATH_ENTRIES) + " entries")
        end
        set sep_jpw_chosen to _require_separator(sep_jpw_separator)
        set sep_jpw_checked to []
        set sep_jpw_total to 0
        set sep_jpw_position to 0
        for each sep_jpw_entry in sep_jpw_entries
            if not is_text(sep_jpw_entry) then
                _sep_fail("path entry must be text")
            end
            _require_text_length(sep_jpw_entry, "path entry")
            if text.index_of(sep_jpw_entry, "\u0000") is not nothing then
                _sep_fail("path entry must not contain NUL")
            end
            if sep_jpw_position > 0 then
                set sep_jpw_total to sep_jpw_total + length(sep_jpw_chosen)
            end
            set sep_jpw_total to sep_jpw_total + length(sep_jpw_entry)
            if sep_jpw_total > MAX_TEXT_LENGTH then
                _sep_fail("joined path must be at most " + to_text(MAX_TEXT_LENGTH) + " characters")
            end
            append("sep_jpw_checked", sep_jpw_entry)
            set sep_jpw_position to sep_jpw_position + 1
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
        set sep_n_stack to collections.deque([])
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
                if length(sep_n_stack) > 0 then
                    set sep_n_peeked to collections.pop_right(sep_n_stack)
                    set sep_n_stack to sep_n_peeked.deque
                    if sep_n_peeked.value is not ".." then
                        set sep_n_segment to ""
                    else
                        set sep_n_stack to collections.push_right(sep_n_stack, sep_n_peeked.value)
                        if sep_n_absolute then
                            set sep_n_segment to ""
                        end
                    end
                else if sep_n_absolute then
                    set sep_n_segment to ""
                end
            end
            if sep_n_segment is not "" then
                if length(sep_n_stack) >= MAX_PATH_ENTRIES then
                    _sep_fail("path must have at most " + to_text(MAX_PATH_ENTRIES) + " components")
                end
                set sep_n_stack to collections.push_right(sep_n_stack, sep_n_segment)
            end
        end
        set sep_n_components to []
        while length(sep_n_stack) > 0
            set sep_n_popped to collections.pop_left(sep_n_stack)
            set sep_n_stack to sep_n_popped.deque
            append("sep_n_components", sep_n_popped.value)
        end
        if length(sep_n_components) is 0 then
            if sep_n_absolute then
                give back "/"
            end
            give back "."
        end
        set sep_n_result to text.join(sep_n_components, "/")
        if sep_n_absolute then
            set sep_n_result to "/" + sep_n_result
        end
        _require_text_length(sep_n_result, "normalized path")
        give back sep_n_result
    end

    to expand_vars(sep_ev_value, sep_ev_environment)
        set sep_ev_source to _require_text(sep_ev_value, "path")
        set sep_ev_state to _normalize_environment(sep_ev_environment)
        give back _expand_text(sep_ev_source, sep_ev_state.base, sep_ev_state.names, sep_ev_state.values)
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
