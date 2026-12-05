// cli_arg_parse - pure Redblue command-line argument parsing helpers.
//
// The package exposes a small, predictable surface:
//
//   parse_argv(argv, spec)        parse tokens into flags, options, positionals
//   is_flag_token(token)          report whether a token is option-shaped
//   get_option_value(argv, index) read an option value from a token or the next
//   collect_positionals(argv)     keep non-option tokens, honouring "--"
//
// A specification is an ordinary record with optional `program`, `flags`,
// `options` and `positionals` fields. Definitions may be plain strings such as
// "-v" / "--verbose" or records with short, long, dest, default, type,
// multiple, required, action and choices fields.
module cli_arg_parse
    constant VERSION to "0.1.0"
    constant FLAG_KIND to "flag"
    constant OPTION_KIND to "option"

    to _fail(cap_fail_message)
        assert(no, "cli_arg_parse: " + cap_fail_message)
        give back nothing
    end

    to _field(cap_field_record, cap_field_key, cap_field_fallback)
        if is_record(cap_field_record) then
            if cap_field_key is in keys(cap_field_record) then
                give back collections.field(cap_field_record, cap_field_key)
            end
        end
        give back cap_field_fallback
    end

    to _has_field(cap_has_field_record, cap_has_field_key)
        if not is_record(cap_has_field_record) then
            give back no
        end
        give back cap_has_field_key is in keys(cap_has_field_record)
    end

    to _as_text(cap_as_text_value, cap_as_text_fallback)
        if cap_as_text_value is nothing then
            give back cap_as_text_fallback
        end
        if is_text(cap_as_text_value) then
            give back cap_as_text_value
        end
        give back to_text(cap_as_text_value)
    end

    to _as_list(cap_as_list_value)
        if cap_as_list_value is nothing then
            give back []
        end
        if is_list(cap_as_list_value) then
            give back cap_as_list_value
        end
        give back [cap_as_list_value]
    end

    to _is_yes(cap_is_yes_value)
        if cap_is_yes_value is yes then
            give back yes
        end
        if is_text(cap_is_yes_value) then
            set cap_is_yes_word to text.lowercase(text.trim(cap_is_yes_value))
            if cap_is_yes_word is "yes" or cap_is_yes_word is "true" or cap_is_yes_word is "1" or cap_is_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _strip_dashes(cap_strip_dashes_value)
        set cap_strip_dashes_result to cap_strip_dashes_value
        while starts_with(cap_strip_dashes_result, "-")
            set cap_strip_dashes_result to text.slice(cap_strip_dashes_result, 1, length(cap_strip_dashes_result) - 1)
        end
        give back cap_strip_dashes_result
    end

    to _normalize_name(cap_normalize_name_value)
        set cap_normalize_name_result to text.lowercase(text.trim(cap_normalize_name_value))
        set cap_normalize_name_result to text.replace(cap_normalize_name_result, "-", "_")
        set cap_normalize_name_result to text.replace(cap_normalize_name_result, ".", "_")
        set cap_normalize_name_result to text.replace(cap_normalize_name_result, " ", "_")
        if starts_with(cap_normalize_name_result, "_") then
            set cap_normalize_name_result to text.slice(cap_normalize_name_result, 1, length(cap_normalize_name_result) - 1)
        end
        give back cap_normalize_name_result
    end

    to _looks_number(cap_looks_number_token)
        set cap_looks_number_parsed to nothing
        try
            set cap_looks_number_parsed to to_number(cap_looks_number_token)
        catch cap_looks_number_problem
            set cap_looks_number_parsed to nothing
        end
        give back is_number(cap_looks_number_parsed)
    end

    to _to_boolean(cap_to_boolean_raw)
        set cap_to_boolean_word to text.lowercase(text.trim(to_text(cap_to_boolean_raw)))
        if cap_to_boolean_word is "yes" or cap_to_boolean_word is "true" or cap_to_boolean_word is "1" or cap_to_boolean_word is "on" then
            give back yes
        end
        if cap_to_boolean_word is "no" or cap_to_boolean_word is "false" or cap_to_boolean_word is "0" or cap_to_boolean_word is "off" then
            give back no
        end
        _fail("expected a boolean value, not " + to_text(cap_to_boolean_raw))
        give back no
    end

    to _entry_get(cap_entry_get_entries, cap_entry_get_name, cap_entry_get_fallback)
        for each cap_entry_get_entry in cap_entry_get_entries
            if cap_entry_get_entry.name is cap_entry_get_name then
                give back cap_entry_get_entry.value
            end
        end
        give back cap_entry_get_fallback
    end

    to _entry_set(cap_entry_set_entries, cap_entry_set_name, cap_entry_set_value)
        set cap_entry_set_result to []
        set cap_entry_set_found to no
        for each cap_entry_set_entry in cap_entry_set_entries
            if cap_entry_set_entry.name is cap_entry_set_name then
                set cap_entry_set_result to push(cap_entry_set_result, {name: cap_entry_set_name, value: cap_entry_set_value})
                set cap_entry_set_found to yes
            else
                set cap_entry_set_result to push(cap_entry_set_result, cap_entry_set_entry)
            end
        end
        if cap_entry_set_found is no then
            set cap_entry_set_result to push(cap_entry_set_result, {name: cap_entry_set_name, value: cap_entry_set_value})
        end
        give back cap_entry_set_result
    end

    to _entries_namedtuple(cap_entries_namedtuple_entries)
        set cap_entries_namedtuple_names to []
        set cap_entries_namedtuple_values to []
        for each cap_entries_namedtuple_entry in cap_entries_namedtuple_entries
            set cap_entries_namedtuple_names to push(cap_entries_namedtuple_names, cap_entries_namedtuple_entry.name)
            set cap_entries_namedtuple_values to push(cap_entries_namedtuple_values, cap_entries_namedtuple_entry.value)
        end
        give back collections.namedtuple(cap_entries_namedtuple_names, cap_entries_namedtuple_values)
    end

    to is_flag_token(cap_is_flag_token_token, cap_is_flag_token_options)
        if not is_text(cap_is_flag_token_token) then
            give back no
        end
        if cap_is_flag_token_token is "" then
            give back no
        end
        if cap_is_flag_token_token is "-" then
            give back no
        end
        if cap_is_flag_token_token is "--" then
            give back no
        end
        if not starts_with(cap_is_flag_token_token, "-") then
            give back no
        end
        if _looks_number(cap_is_flag_token_token) then
            if is_record(cap_is_flag_token_options) then
                if _is_yes(_field(cap_is_flag_token_options, "negative_numbers", no)) then
                    give back yes
                end
            end
            give back no
        end
        give back yes
    end

    to _token_option_name(cap_token_option_name_token)
        set cap_token_option_name_equals to text.index_of(cap_token_option_name_token, "=")
        if cap_token_option_name_equals is nothing then
            give back cap_token_option_name_token
        end
        give back text.slice(cap_token_option_name_token, 0, cap_token_option_name_equals)
    end

    to _token_inline_value(cap_token_inline_value_token)
        set cap_token_inline_value_equals to text.index_of(cap_token_inline_value_token, "=")
        if cap_token_inline_value_equals is nothing then
            give back nothing
        end
        give back text.slice(cap_token_inline_value_token, cap_token_inline_value_equals + 1, length(cap_token_inline_value_token) - cap_token_inline_value_equals - 1)
    end

    to _get_value_at(cap_get_value_at_argv, cap_get_value_at_index, cap_get_value_at_options)
        if cap_get_value_at_index < 0 or cap_get_value_at_index >= length(cap_get_value_at_argv) then
            _fail("option index is out of range")
        end
        set cap_get_value_at_token to _as_text(cap_get_value_at_argv[cap_get_value_at_index], "")
        set cap_get_value_at_with_index to _is_yes(_field(cap_get_value_at_options, "with_index", no))
        set cap_get_value_at_inline to _token_inline_value(cap_get_value_at_token)

        if cap_get_value_at_inline is not nothing then
            if cap_get_value_at_with_index then
                give back {value: cap_get_value_at_inline, index: cap_get_value_at_index}
            end
            give back cap_get_value_at_inline
        end

        if not is_flag_token(cap_get_value_at_token) then
            if cap_get_value_at_index > 0 then
                set cap_get_value_at_previous to _as_text(cap_get_value_at_argv[cap_get_value_at_index - 1], "")
                if is_flag_token(cap_get_value_at_previous) and _token_inline_value(cap_get_value_at_previous) is nothing then
                    if cap_get_value_at_with_index then
                        give back {value: cap_get_value_at_token, index: cap_get_value_at_index}
                    end
                    give back cap_get_value_at_token
                end
            end
            _fail("token at index " + to_text(cap_get_value_at_index) + " is not an option")
        end

        set cap_get_value_at_next_index to cap_get_value_at_index + 1
        if cap_get_value_at_next_index >= length(cap_get_value_at_argv) then
            _fail("option " + cap_get_value_at_token + " requires a value")
        end
        set cap_get_value_at_next to _as_text(cap_get_value_at_argv[cap_get_value_at_next_index], "")
        if is_flag_token(cap_get_value_at_next) then
            if not _is_yes(_field(cap_get_value_at_options, "allow_flag_values", no)) then
                _fail("option " + cap_get_value_at_token + " requires a value")
            end
        end
        if cap_get_value_at_with_index then
            give back {value: cap_get_value_at_next, index: cap_get_value_at_next_index}
        end
        give back cap_get_value_at_next
    end

    to _option_name_matches(cap_option_name_matches_token, cap_option_name_matches_name)
        if cap_option_name_matches_token is cap_option_name_matches_name then
            give back yes
        end
        if _token_option_name(cap_option_name_matches_token) is cap_option_name_matches_name then
            give back yes
        end
        give back no
    end

    to _find_option_by_name(cap_find_option_by_name_argv, cap_find_option_by_name_name, cap_find_option_by_name_options)
        set cap_find_option_by_name_candidates to [cap_find_option_by_name_name]
        if not starts_with(cap_find_option_by_name_name, "-") then
            set cap_find_option_by_name_candidates to push(cap_find_option_by_name_candidates, "--" + cap_find_option_by_name_name)
            set cap_find_option_by_name_candidates to push(cap_find_option_by_name_candidates, "-" + cap_find_option_by_name_name)
        end
        set cap_find_option_by_name_index to 0
        while cap_find_option_by_name_index < length(cap_find_option_by_name_argv)
            set cap_find_option_by_name_token to _as_text(cap_find_option_by_name_argv[cap_find_option_by_name_index], "")
            set cap_find_option_by_name_token_name to _token_option_name(cap_find_option_by_name_token)
            for each cap_find_option_by_name_candidate in cap_find_option_by_name_candidates
                if _option_name_matches(cap_find_option_by_name_token, cap_find_option_by_name_candidate) then
                    give back _get_value_at(cap_find_option_by_name_argv, cap_find_option_by_name_index, cap_find_option_by_name_options)
                end
                if _normalize_name(cap_find_option_by_name_token_name) is _normalize_name(_strip_dashes(cap_find_option_by_name_candidate)) then
                    if starts_with(cap_find_option_by_name_token, "-") then
                        give back _get_value_at(cap_find_option_by_name_argv, cap_find_option_by_name_index, cap_find_option_by_name_options)
                    end
                end
            end
            set cap_find_option_by_name_index to cap_find_option_by_name_index + 1
        end
        if _has_field(cap_find_option_by_name_options, "default") then
            give back _field(cap_find_option_by_name_options, "default", nothing)
        end
        give back nothing
    end

    to get_option_value(cap_get_option_value_argv, cap_get_option_value_index, cap_get_option_value_options)
        if not is_list(cap_get_option_value_argv) then
            _fail("get_option_value expects a list of arguments")
        end
        if is_text(cap_get_option_value_index) then
            give back _find_option_by_name(cap_get_option_value_argv, cap_get_option_value_index, cap_get_option_value_options)
        end
        if not is_number(cap_get_option_value_index) then
            _fail("get_option_value expects an index or an option name")
        end
        give back _get_value_at(cap_get_option_value_argv, cap_get_option_value_index, cap_get_option_value_options)
    end

    to _definition_tokens(cap_definition_tokens_definition)
        if is_text(cap_definition_tokens_definition) then
            give back [cap_definition_tokens_definition]
        end
        set cap_definition_tokens_result to []
        if is_record(cap_definition_tokens_definition) then
            set cap_definition_tokens_short to _field(cap_definition_tokens_definition, "short", nothing)
            set cap_definition_tokens_long to _field(cap_definition_tokens_definition, "long", nothing)
            set cap_definition_tokens_name to _field(cap_definition_tokens_definition, "name", nothing)
            if cap_definition_tokens_short is not nothing then
                set cap_definition_tokens_result to push(cap_definition_tokens_result, _as_text(cap_definition_tokens_short, ""))
            end
            if cap_definition_tokens_long is not nothing then
                set cap_definition_tokens_result to push(cap_definition_tokens_result, _as_text(cap_definition_tokens_long, ""))
            end
            if cap_definition_tokens_name is not nothing then
                set cap_definition_tokens_name_text to _as_text(cap_definition_tokens_name, "")
                if starts_with(cap_definition_tokens_name_text, "-") then
                    set cap_definition_tokens_result to push(cap_definition_tokens_result, cap_definition_tokens_name_text)
                else if cap_definition_tokens_name_text is not "" then
                    set cap_definition_tokens_result to push(cap_definition_tokens_result, "--" + cap_definition_tokens_name_text)
                end
            end
            for each cap_definition_tokens_alias in _as_list(_field(cap_definition_tokens_definition, "aliases", []))
                set cap_definition_tokens_result to push(cap_definition_tokens_result, _as_text(cap_definition_tokens_alias, ""))
            end
        end
        give back cap_definition_tokens_result
    end

    to _definition_name(cap_definition_name_definition, cap_definition_name_kind)
        if is_text(cap_definition_name_definition) then
            set cap_definition_name_source to cap_definition_name_definition
        else
            set cap_definition_name_source to _as_text(_field(cap_definition_name_definition, "long", _field(cap_definition_name_definition, "name", _field(cap_definition_name_definition, "short", ""))), "")
        end
        if cap_definition_name_source is "" then
            set cap_definition_name_source to cap_definition_name_kind
        end
        give back _normalize_name(_strip_dashes(cap_definition_name_source))
    end

    to _definition_dest(cap_definition_dest_definition, cap_definition_dest_kind)
        set cap_definition_dest_fallback to _definition_name(cap_definition_dest_definition, cap_definition_dest_kind)
        if is_record(cap_definition_dest_definition) then
            set cap_definition_dest_source to _field(cap_definition_dest_definition, "dest", _field(cap_definition_dest_definition, "name", cap_definition_dest_fallback))
            set cap_definition_dest_result to _normalize_name(_as_text(cap_definition_dest_source, cap_definition_dest_fallback))
            if cap_definition_dest_result is not "" then
                give back cap_definition_dest_result
            end
        end
        give back cap_definition_dest_fallback
    end

    to _definition_default(cap_definition_default_definition, cap_definition_default_kind)
        if is_record(cap_definition_default_definition) then
            if _has_field(cap_definition_default_definition, "default") then
                give back _field(cap_definition_default_definition, "default", nothing)
            end
            if cap_definition_default_kind is FLAG_KIND then
                if _as_text(_field(cap_definition_default_definition, "action", ""), "") is "count" then
                    give back 0
                end
                give back no
            end
            if _is_yes(_field(cap_definition_default_definition, "multiple", no)) then
                give back []
            end
            if _as_text(_field(cap_definition_default_definition, "action", ""), "") is "append" then
                give back []
            end
        else if cap_definition_default_kind is FLAG_KIND then
            give back no
        end
        give back nothing
    end

    to _find_definition(cap_find_definition_definitions, cap_find_definition_token)
        for each cap_find_definition_definition in cap_find_definition_definitions
            for each cap_find_definition_candidate in _definition_tokens(cap_find_definition_definition)
                if cap_find_definition_candidate is cap_find_definition_token then
                    give back cap_find_definition_definition
                end
            end
        end
        give back nothing
    end

    to _coerce_value(cap_coerce_value_definition, cap_coerce_value_raw)
        set cap_coerce_value_value to cap_coerce_value_raw
        set cap_coerce_value_type to "text"
        if is_record(cap_coerce_value_definition) then
            set cap_coerce_value_type to text.lowercase(_as_text(_field(cap_coerce_value_definition, "type", "text"), "text"))
        end
        if cap_coerce_value_type is "int" or cap_coerce_value_type is "integer" then
            set cap_coerce_value_value to nothing
            try
                set cap_coerce_value_value to to_number(cap_coerce_value_raw)
            catch cap_coerce_value_problem
                set cap_coerce_value_value to nothing
            end
            if cap_coerce_value_value is nothing then
                _fail("expected an integer, not " + to_text(cap_coerce_value_raw))
            end
            if not is_number(cap_coerce_value_value) or cap_coerce_value_value is not math.floor(cap_coerce_value_value) then
                _fail("expected an integer, not " + to_text(cap_coerce_value_raw))
            end
        else if cap_coerce_value_type is "number" or cap_coerce_value_type is "float" then
            set cap_coerce_value_value to nothing
            try
                set cap_coerce_value_value to to_number(cap_coerce_value_raw)
            catch cap_coerce_value_problem
                set cap_coerce_value_value to nothing
            end
            if cap_coerce_value_value is nothing then
                _fail("expected a number, not " + to_text(cap_coerce_value_raw))
            end
        else if cap_coerce_value_type is "bool" or cap_coerce_value_type is "boolean" then
            set cap_coerce_value_value to _to_boolean(cap_coerce_value_raw)
        else
            set cap_coerce_value_value to to_text(cap_coerce_value_raw)
        end

        if is_record(cap_coerce_value_definition) then
            set cap_coerce_value_choices to _field(cap_coerce_value_definition, "choices", nothing)
            if is_list(cap_coerce_value_choices) then
                if not (cap_coerce_value_value is in cap_coerce_value_choices) then
                    _fail("invalid value: " + to_text(cap_coerce_value_raw))
                end
            end
        end
        give back cap_coerce_value_value
    end

    to _apply_option(cap_apply_option_entries, cap_apply_option_definition, cap_apply_option_raw)
        set cap_apply_option_name to _definition_dest(cap_apply_option_definition, OPTION_KIND)
        set cap_apply_option_value to _coerce_value(cap_apply_option_definition, cap_apply_option_raw)
        set cap_apply_option_multiple to no
        if is_record(cap_apply_option_definition) then
            set cap_apply_option_multiple to _field(cap_apply_option_definition, "multiple", no)
            if _as_text(_field(cap_apply_option_definition, "action", ""), "") is "append" then
                set cap_apply_option_multiple to yes
            end
        end
        if _is_yes(cap_apply_option_multiple) then
            set cap_apply_option_current to _entry_get(cap_apply_option_entries, cap_apply_option_name, [])
            if not is_list(cap_apply_option_current) then
                set cap_apply_option_current to []
            end
            give back _entry_set(cap_apply_option_entries, cap_apply_option_name, push(cap_apply_option_current, cap_apply_option_value))
        end
        give back _entry_set(cap_apply_option_entries, cap_apply_option_name, cap_apply_option_value)
    end

    to _apply_flag(cap_apply_flag_entries, cap_apply_flag_definition, cap_apply_flag_value)
        set cap_apply_flag_name to _definition_dest(cap_apply_flag_definition, FLAG_KIND)
        set cap_apply_flag_next to cap_apply_flag_value
        if is_record(cap_apply_flag_definition) then
            if _as_text(_field(cap_apply_flag_definition, "action", ""), "") is "count" then
                set cap_apply_flag_current to _entry_get(cap_apply_flag_entries, cap_apply_flag_name, 0)
                if is_number(cap_apply_flag_current) then
                    set cap_apply_flag_next to cap_apply_flag_current + 1
                else
                    set cap_apply_flag_next to 1
                end
            end
        end
        give back _entry_set(cap_apply_flag_entries, cap_apply_flag_name, cap_apply_flag_next)
    end

    to _merge_entries(cap_merge_entries_first, cap_merge_entries_second)
        set cap_merge_entries_result to cap_merge_entries_first
        for each cap_merge_entries_entry in cap_merge_entries_second
            set cap_merge_entries_result to _entry_set(cap_merge_entries_result, cap_merge_entries_entry.name, cap_merge_entries_entry.value)
        end
        give back cap_merge_entries_result
    end

    to _positional_name(cap_positional_name_definition, cap_positional_name_fallback)
        if is_record(cap_positional_name_definition) then
            set cap_positional_name_raw to _field(cap_positional_name_definition, "name", _field(cap_positional_name_definition, "dest", cap_positional_name_fallback))
            give back _normalize_name(_as_text(cap_positional_name_raw, cap_positional_name_fallback))
        end
        give back _normalize_name(_as_text(cap_positional_name_definition, cap_positional_name_fallback))
    end

    to _assign_positionals(cap_assign_positionals_definitions, cap_assign_positionals_values)
        set cap_assign_positionals_names to []
        set cap_assign_positionals_assigned to []
        set cap_assign_positionals_index to 0
        set cap_assign_positionals_total to length(cap_assign_positionals_definitions)
        for each cap_assign_positionals_definition in cap_assign_positionals_definitions
            set cap_assign_positionals_name to _positional_name(cap_assign_positionals_definition, "arg" + to_text(cap_assign_positionals_index))
            set cap_assign_positionals_names to push(cap_assign_positionals_names, cap_assign_positionals_name)
            set cap_assign_positionals_required to yes
            set cap_assign_positionals_multiple to no
            set cap_assign_positionals_default to nothing
            if is_record(cap_assign_positionals_definition) then
                set cap_assign_positionals_required to _field(cap_assign_positionals_definition, "required", yes)
                set cap_assign_positionals_multiple to _field(cap_assign_positionals_definition, "multiple", _field(cap_assign_positionals_definition, "variadic", no))
                set cap_assign_positionals_default to _field(cap_assign_positionals_definition, "default", nothing)
            end
            if _is_yes(cap_assign_positionals_multiple) and cap_assign_positionals_index is cap_assign_positionals_total - 1 then
                set cap_assign_positionals_collected to []
                set cap_assign_positionals_cursor to cap_assign_positionals_index
                while cap_assign_positionals_cursor < length(cap_assign_positionals_values)
                    set cap_assign_positionals_collected to push(cap_assign_positionals_collected, cap_assign_positionals_values[cap_assign_positionals_cursor])
                    set cap_assign_positionals_cursor to cap_assign_positionals_cursor + 1
                end
                if length(cap_assign_positionals_collected) is 0 and _is_yes(cap_assign_positionals_required) then
                    _fail("missing required argument: " + cap_assign_positionals_name)
                end
                set cap_assign_positionals_assigned to push(cap_assign_positionals_assigned, cap_assign_positionals_collected)
            else if cap_assign_positionals_index < length(cap_assign_positionals_values) then
                set cap_assign_positionals_assigned to push(cap_assign_positionals_assigned, cap_assign_positionals_values[cap_assign_positionals_index])
            else
                if _is_yes(cap_assign_positionals_required) then
                    _fail("missing required argument: " + cap_assign_positionals_name)
                end
                set cap_assign_positionals_assigned to push(cap_assign_positionals_assigned, cap_assign_positionals_default)
            end
            set cap_assign_positionals_index to cap_assign_positionals_index + 1
        end
        give back collections.namedtuple(cap_assign_positionals_names, cap_assign_positionals_assigned)
    end

    to _value_option_tokens(cap_value_option_tokens_definitions)
        set cap_value_option_tokens_result to []
        for each cap_value_option_tokens_definition in cap_value_option_tokens_definitions
            for each cap_value_option_tokens_token in _definition_tokens(cap_value_option_tokens_definition)
                set cap_value_option_tokens_result to push(cap_value_option_tokens_result, cap_value_option_tokens_token)
            end
        end
        give back cap_value_option_tokens_result
    end

    to _flag_tokens(cap_flag_tokens_definitions)
        set cap_flag_tokens_result to []
        for each cap_flag_tokens_definition in cap_flag_tokens_definitions
            for each cap_flag_tokens_token in _definition_tokens(cap_flag_tokens_definition)
                set cap_flag_tokens_result to push(cap_flag_tokens_result, cap_flag_tokens_token)
            end
        end
        give back cap_flag_tokens_result
    end

    to _collect_positionals_with(cap_collect_positionals_with_argv, cap_collect_positionals_with_spec)
        set cap_collect_positionals_with_value_tokens to []
        set cap_collect_positionals_with_flag_tokens to []
        set cap_collect_positionals_with_has_spec to no
        if is_record(cap_collect_positionals_with_spec) then
            set cap_collect_positionals_with_has_spec to yes
            set cap_collect_positionals_with_value_tokens to _value_option_tokens(_as_list(_field(cap_collect_positionals_with_spec, "options", _field(cap_collect_positionals_with_spec, "value_options", []))))
            set cap_collect_positionals_with_flag_tokens to _flag_tokens(_as_list(_field(cap_collect_positionals_with_spec, "flags", [])))
        else if is_list(cap_collect_positionals_with_spec) then
            set cap_collect_positionals_with_has_spec to yes
            set cap_collect_positionals_with_value_tokens to _value_option_tokens(cap_collect_positionals_with_spec)
        end

        set cap_collect_positionals_with_result to []
        set cap_collect_positionals_with_ended to no
        set cap_collect_positionals_with_index to 0
        while cap_collect_positionals_with_index < length(cap_collect_positionals_with_argv)
            set cap_collect_positionals_with_token to _as_text(cap_collect_positionals_with_argv[cap_collect_positionals_with_index], "")
            if cap_collect_positionals_with_ended then
                set cap_collect_positionals_with_result to push(cap_collect_positionals_with_result, cap_collect_positionals_with_token)
                set cap_collect_positionals_with_index to cap_collect_positionals_with_index + 1
            else if cap_collect_positionals_with_token is "--" then
                set cap_collect_positionals_with_ended to yes
                set cap_collect_positionals_with_index to cap_collect_positionals_with_index + 1
            else if not is_flag_token(cap_collect_positionals_with_token) then
                set cap_collect_positionals_with_result to push(cap_collect_positionals_with_result, cap_collect_positionals_with_token)
                set cap_collect_positionals_with_index to cap_collect_positionals_with_index + 1
            else
                set cap_collect_positionals_with_name to _token_option_name(cap_collect_positionals_with_token)
                set cap_collect_positionals_with_inline to _token_inline_value(cap_collect_positionals_with_token)
                set cap_collect_positionals_with_takes_value to no
                if cap_collect_positionals_with_name is in cap_collect_positionals_with_value_tokens then
                    set cap_collect_positionals_with_takes_value to yes
                else if cap_collect_positionals_with_has_spec is yes and not (cap_collect_positionals_with_name is in cap_collect_positionals_with_flag_tokens) then
                    if starts_with(cap_collect_positionals_with_name, "--") then
                        set cap_collect_positionals_with_takes_value to yes
                    else if length(cap_collect_positionals_with_name) is 2 then
                        set cap_collect_positionals_with_takes_value to yes
                    end
                end
                if cap_collect_positionals_with_inline is not nothing then
                    set cap_collect_positionals_with_index to cap_collect_positionals_with_index + 1
                else if _is_yes(cap_collect_positionals_with_takes_value) and cap_collect_positionals_with_index + 1 < length(cap_collect_positionals_with_argv) then
                    set cap_collect_positionals_with_index to cap_collect_positionals_with_index + 2
                else
                    set cap_collect_positionals_with_index to cap_collect_positionals_with_index + 1
                end
            end
        end
        give back cap_collect_positionals_with_result
    end

    to collect_positionals(cap_collect_positionals_argv, cap_collect_positionals_spec)
        if not is_list(cap_collect_positionals_argv) then
            _fail("collect_positionals expects a list of arguments")
        end
        give back _collect_positionals_with(cap_collect_positionals_argv, cap_collect_positionals_spec)
    end

    to _parse_short_cluster(cap_parse_short_cluster_argv, cap_parse_short_cluster_index, cap_parse_short_cluster_token, cap_parse_short_cluster_flags, cap_parse_short_cluster_options, cap_parse_short_cluster_flag_defs, cap_parse_short_cluster_option_defs, cap_parse_short_cluster_provided_flags, cap_parse_short_cluster_provided_options, cap_parse_short_cluster_spec)
        set cap_parse_short_cluster_cluster to text.slice(cap_parse_short_cluster_token, 1, length(cap_parse_short_cluster_token) - 1)
        set cap_parse_short_cluster_pos to 0
        set cap_parse_short_cluster_next_index to cap_parse_short_cluster_index + 1
        while cap_parse_short_cluster_pos < length(cap_parse_short_cluster_cluster)
            set cap_parse_short_cluster_char to text.slice(cap_parse_short_cluster_cluster, cap_parse_short_cluster_pos, 1)
            set cap_parse_short_cluster_short to "-" + cap_parse_short_cluster_char
            set cap_parse_short_cluster_option_def to _find_definition(cap_parse_short_cluster_option_defs, cap_parse_short_cluster_short)
            if cap_parse_short_cluster_option_def is not nothing then
                set cap_parse_short_cluster_remainder to text.slice(cap_parse_short_cluster_cluster, cap_parse_short_cluster_pos + 1, length(cap_parse_short_cluster_cluster) - cap_parse_short_cluster_pos - 1)
                if starts_with(cap_parse_short_cluster_remainder, "=") then
                    set cap_parse_short_cluster_remainder to text.slice(cap_parse_short_cluster_remainder, 1, length(cap_parse_short_cluster_remainder) - 1)
                end
                if cap_parse_short_cluster_remainder is "" then
                    if cap_parse_short_cluster_next_index >= length(cap_parse_short_cluster_argv) then
                        _fail("option " + cap_parse_short_cluster_short + " requires a value")
                    end
                    set cap_parse_short_cluster_raw to _as_text(cap_parse_short_cluster_argv[cap_parse_short_cluster_next_index], "")
                    set cap_parse_short_cluster_next_index to cap_parse_short_cluster_next_index + 1
                else
                    set cap_parse_short_cluster_raw to cap_parse_short_cluster_remainder
                end
                set cap_parse_short_cluster_options to _apply_option(cap_parse_short_cluster_options, cap_parse_short_cluster_option_def, cap_parse_short_cluster_raw)
                set cap_parse_short_cluster_provided_options to push(cap_parse_short_cluster_provided_options, _definition_dest(cap_parse_short_cluster_option_def, OPTION_KIND))
                give back {flags: cap_parse_short_cluster_flags, options: cap_parse_short_cluster_options, provided_flags: cap_parse_short_cluster_provided_flags, provided_options: cap_parse_short_cluster_provided_options, index: cap_parse_short_cluster_next_index}
            end
            set cap_parse_short_cluster_flag_def to _find_definition(cap_parse_short_cluster_flag_defs, cap_parse_short_cluster_short)
            if cap_parse_short_cluster_flag_def is not nothing then
                set cap_parse_short_cluster_flags to _apply_flag(cap_parse_short_cluster_flags, cap_parse_short_cluster_flag_def, yes)
                set cap_parse_short_cluster_provided_flags to push(cap_parse_short_cluster_provided_flags, _definition_dest(cap_parse_short_cluster_flag_def, FLAG_KIND))
                set cap_parse_short_cluster_pos to cap_parse_short_cluster_pos + 1
            else
                if _is_yes(_field(cap_parse_short_cluster_spec, "allow_unknown", no)) then
                    give back {flags: cap_parse_short_cluster_flags, options: cap_parse_short_cluster_options, provided_flags: push(cap_parse_short_cluster_provided_flags, "unknown"), provided_options: cap_parse_short_cluster_provided_options, index: cap_parse_short_cluster_index + 1, unknown: cap_parse_short_cluster_token}
                end
                _fail("unknown option: " + cap_parse_short_cluster_short)
            end
        end
        give back {flags: cap_parse_short_cluster_flags, options: cap_parse_short_cluster_options, provided_flags: cap_parse_short_cluster_provided_flags, provided_options: cap_parse_short_cluster_provided_options, index: cap_parse_short_cluster_index + 1}
    end

    to _normalize_definitions(cap_normalize_definitions_definitions)
        set cap_normalize_definitions_result to []
        set cap_normalize_definitions_index to 0
        while cap_normalize_definitions_index < length(cap_normalize_definitions_definitions)
            set cap_normalize_definitions_current to cap_normalize_definitions_definitions[cap_normalize_definitions_index]
            set cap_normalize_definitions_merged to no
            if is_text(cap_normalize_definitions_current) then
                if starts_with(cap_normalize_definitions_current, "-") then
                    if not starts_with(cap_normalize_definitions_current, "--") then
                        if length(cap_normalize_definitions_current) > 1 then
                            if cap_normalize_definitions_index + 1 < length(cap_normalize_definitions_definitions) then
                                set cap_normalize_definitions_next to cap_normalize_definitions_definitions[cap_normalize_definitions_index + 1]
                                if is_text(cap_normalize_definitions_next) then
                                    if starts_with(cap_normalize_definitions_next, "--") then
                                        if length(cap_normalize_definitions_next) > 2 then
                                            set cap_normalize_definitions_result to push(cap_normalize_definitions_result, {short: cap_normalize_definitions_current, long: cap_normalize_definitions_next})
                                            set cap_normalize_definitions_index to cap_normalize_definitions_index + 2
                                            set cap_normalize_definitions_merged to yes
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if cap_normalize_definitions_merged is no then
                set cap_normalize_definitions_result to push(cap_normalize_definitions_result, cap_normalize_definitions_current)
                set cap_normalize_definitions_index to cap_normalize_definitions_index + 1
            end
        end
        give back cap_normalize_definitions_result
    end

    to _parse_generic_argv(cap_generic_argv)
        set cap_generic_flag_entries to []
        set cap_generic_option_entries to []
        set cap_generic_provided_flags to []
        set cap_generic_provided_options to []
        set cap_generic_positionals to []
        set cap_generic_ended to no
        set cap_generic_index to 0
        while cap_generic_index < length(cap_generic_argv)
            set cap_generic_token to _as_text(cap_generic_argv[cap_generic_index], "")
            if cap_generic_ended then
                set cap_generic_positionals to push(cap_generic_positionals, cap_generic_token)
                set cap_generic_index to cap_generic_index + 1
            else if cap_generic_token is "--" then
                set cap_generic_ended to yes
                set cap_generic_index to cap_generic_index + 1
            else if starts_with(cap_generic_token, "--") and length(cap_generic_token) > 2 then
                set cap_generic_name to _token_option_name(cap_generic_token)
                set cap_generic_inline to _token_inline_value(cap_generic_token)
                set cap_generic_dest to _normalize_name(_strip_dashes(cap_generic_name))
                if cap_generic_dest is "" then
                    set cap_generic_dest to "arg"
                end
                if cap_generic_inline is not nothing then
                    set cap_generic_option_entries to _entry_set(cap_generic_option_entries, cap_generic_dest, cap_generic_inline)
                    set cap_generic_provided_options to push(cap_generic_provided_options, cap_generic_dest)
                else if starts_with(cap_generic_name, "--no-") and length(cap_generic_name) > 5 then
                    set cap_generic_dest to _normalize_name(text.slice(cap_generic_name, 5, length(cap_generic_name) - 5))
                    set cap_generic_flag_entries to _entry_set(cap_generic_flag_entries, cap_generic_dest, no)
                    set cap_generic_provided_flags to push(cap_generic_provided_flags, cap_generic_dest)
                else
                    set cap_generic_flag_entries to _entry_set(cap_generic_flag_entries, cap_generic_dest, yes)
                    set cap_generic_provided_flags to push(cap_generic_provided_flags, cap_generic_dest)
                end
                set cap_generic_index to cap_generic_index + 1
            else if starts_with(cap_generic_token, "-") and length(cap_generic_token) > 1 and is_flag_token(cap_generic_token) then
                set cap_generic_equals to text.index_of(cap_generic_token, "=")
                if cap_generic_equals is not nothing then
                    set cap_generic_name to text.slice(cap_generic_token, 0, cap_generic_equals)
                    set cap_generic_dest to _normalize_name(_strip_dashes(cap_generic_name))
                    set cap_generic_value to text.slice(cap_generic_token, cap_generic_equals + 1, length(cap_generic_token) - cap_generic_equals - 1)
                    set cap_generic_option_entries to _entry_set(cap_generic_option_entries, cap_generic_dest, cap_generic_value)
                    set cap_generic_provided_options to push(cap_generic_provided_options, cap_generic_dest)
                else
                    set cap_generic_cluster to text.slice(cap_generic_token, 1, length(cap_generic_token) - 1)
                    set cap_generic_pos to 0
                    while cap_generic_pos < length(cap_generic_cluster)
                        set cap_generic_dest to _normalize_name(text.slice(cap_generic_cluster, cap_generic_pos, 1))
                        if cap_generic_dest is "" then
                            set cap_generic_dest to "arg"
                        end
                        set cap_generic_flag_entries to _entry_set(cap_generic_flag_entries, cap_generic_dest, yes)
                        set cap_generic_provided_flags to push(cap_generic_provided_flags, cap_generic_dest)
                        set cap_generic_pos to cap_generic_pos + 1
                    end
                end
                set cap_generic_index to cap_generic_index + 1
            else
                set cap_generic_positionals to push(cap_generic_positionals, cap_generic_token)
                set cap_generic_index to cap_generic_index + 1
            end
        end
        set cap_generic_flag_values to _entries_namedtuple(cap_generic_flag_entries)
        set cap_generic_option_values to _entries_namedtuple(cap_generic_option_entries)
        set cap_generic_values to _entries_namedtuple(_merge_entries(cap_generic_flag_entries, cap_generic_option_entries))
        give back {
            program: "",
            flags: cap_generic_flag_values,
            options: cap_generic_option_values,
            values: cap_generic_values,
            positionals: cap_generic_positionals,
            args: cap_generic_positionals,
            rest: cap_generic_positionals,
            command_args: cap_generic_positionals,
            positional_values: collections.namedtuple([], []),
            provided_flags: cap_generic_provided_flags,
            provided_options: cap_generic_provided_options,
            argv: cap_generic_argv
        }
    end

    to parse_argv(cap_parse_argv_argv, cap_parse_argv_spec)
        if cap_parse_argv_argv is nothing then
            set cap_parse_argv_argv to []
        end
        if not is_list(cap_parse_argv_argv) then
            _fail("parse_argv expects a list of arguments")
        end
        set cap_parse_argv_spec_record to cap_parse_argv_spec
        if not is_record(cap_parse_argv_spec_record) then
            set cap_parse_argv_spec_record to {}
        end

        set cap_parse_argv_flag_defs to _normalize_definitions(_as_list(_field(cap_parse_argv_spec_record, "flags", [])))
        set cap_parse_argv_option_defs to _normalize_definitions(_as_list(_field(cap_parse_argv_spec_record, "options", [])))
        set cap_parse_argv_positional_defs to _as_list(_field(cap_parse_argv_spec_record, "positionals", []))

        set cap_parse_argv_generic to no
        if not is_record(cap_parse_argv_spec) then
            set cap_parse_argv_generic to yes
        else if length(cap_parse_argv_flag_defs) is 0 and length(cap_parse_argv_option_defs) is 0 and length(cap_parse_argv_positional_defs) is 0 and not _has_field(cap_parse_argv_spec_record, "allow_unknown") then
            set cap_parse_argv_generic to yes
        end
        if cap_parse_argv_generic then
            give back _parse_generic_argv(cap_parse_argv_argv)
        end
        set cap_parse_argv_flag_entries to []
        set cap_parse_argv_option_entries to []
        set cap_parse_argv_provided_flags to []
        set cap_parse_argv_provided_options to []
        set cap_parse_argv_positionals to []
        set cap_parse_argv_ended to no
        set cap_parse_argv_index to 0

        for each cap_parse_argv_flag_def in cap_parse_argv_flag_defs
            set cap_parse_argv_flag_entries to _entry_set(cap_parse_argv_flag_entries, _definition_dest(cap_parse_argv_flag_def, FLAG_KIND), _definition_default(cap_parse_argv_flag_def, FLAG_KIND))
        end
        for each cap_parse_argv_option_def in cap_parse_argv_option_defs
            set cap_parse_argv_option_entries to _entry_set(cap_parse_argv_option_entries, _definition_dest(cap_parse_argv_option_def, OPTION_KIND), _definition_default(cap_parse_argv_option_def, OPTION_KIND))
        end

        while cap_parse_argv_index < length(cap_parse_argv_argv)
            set cap_parse_argv_token to _as_text(cap_parse_argv_argv[cap_parse_argv_index], "")
            if cap_parse_argv_ended then
                set cap_parse_argv_positionals to push(cap_parse_argv_positionals, cap_parse_argv_token)
                set cap_parse_argv_index to cap_parse_argv_index + 1
            else if cap_parse_argv_token is "--" then
                set cap_parse_argv_ended to yes
                set cap_parse_argv_index to cap_parse_argv_index + 1
            else if starts_with(cap_parse_argv_token, "--") and length(cap_parse_argv_token) > 2 then
                set cap_parse_argv_name to _token_option_name(cap_parse_argv_token)
                set cap_parse_argv_inline to _token_inline_value(cap_parse_argv_token)
                set cap_parse_argv_option_def to _find_definition(cap_parse_argv_option_defs, cap_parse_argv_name)
                if cap_parse_argv_option_def is not nothing then
                    if cap_parse_argv_inline is not nothing then
                        set cap_parse_argv_raw to cap_parse_argv_inline
                        set cap_parse_argv_index to cap_parse_argv_index + 1
                    else if cap_parse_argv_index + 1 < length(cap_parse_argv_argv) then
                        set cap_parse_argv_raw to _as_text(cap_parse_argv_argv[cap_parse_argv_index + 1], "")
                        set cap_parse_argv_index to cap_parse_argv_index + 2
                    else
                        _fail("option " + cap_parse_argv_name + " requires a value")
                    end
                    set cap_parse_argv_option_entries to _apply_option(cap_parse_argv_option_entries, cap_parse_argv_option_def, cap_parse_argv_raw)
                    set cap_parse_argv_provided_options to push(cap_parse_argv_provided_options, _definition_dest(cap_parse_argv_option_def, OPTION_KIND))
                else
                    set cap_parse_argv_flag_def to _find_definition(cap_parse_argv_flag_defs, cap_parse_argv_name)
                    if cap_parse_argv_flag_def is not nothing then
                        if cap_parse_argv_inline is not nothing then
                            _fail("flag " + cap_parse_argv_name + " does not take a value")
                        end
                        set cap_parse_argv_flag_entries to _apply_flag(cap_parse_argv_flag_entries, cap_parse_argv_flag_def, yes)
                        set cap_parse_argv_provided_flags to push(cap_parse_argv_provided_flags, _definition_dest(cap_parse_argv_flag_def, FLAG_KIND))
                        set cap_parse_argv_index to cap_parse_argv_index + 1
                    else if starts_with(cap_parse_argv_name, "--no-") then
                        set cap_parse_argv_positive_name to "--" + text.slice(cap_parse_argv_name, 5, length(cap_parse_argv_name) - 5)
                        set cap_parse_argv_positive_def to _find_definition(cap_parse_argv_flag_defs, cap_parse_argv_positive_name)
                        if cap_parse_argv_positive_def is not nothing then
                            if cap_parse_argv_inline is not nothing then
                                _fail("flag " + cap_parse_argv_name + " does not take a value")
                            end
                            set cap_parse_argv_flag_entries to _apply_flag(cap_parse_argv_flag_entries, cap_parse_argv_positive_def, no)
                            set cap_parse_argv_provided_flags to push(cap_parse_argv_provided_flags, _definition_dest(cap_parse_argv_positive_def, FLAG_KIND))
                            set cap_parse_argv_index to cap_parse_argv_index + 1
                        else if _is_yes(_field(cap_parse_argv_spec_record, "allow_unknown", no)) then
                            set cap_parse_argv_positionals to push(cap_parse_argv_positionals, cap_parse_argv_token)
                            set cap_parse_argv_index to cap_parse_argv_index + 1
                        else
                            _fail("unknown option: " + cap_parse_argv_name)
                        end
                    else if _is_yes(_field(cap_parse_argv_spec_record, "allow_unknown", no)) then
                        set cap_parse_argv_positionals to push(cap_parse_argv_positionals, cap_parse_argv_token)
                        set cap_parse_argv_index to cap_parse_argv_index + 1
                    else
                        _fail("unknown option: " + cap_parse_argv_name)
                    end
                end
            else if starts_with(cap_parse_argv_token, "-") and length(cap_parse_argv_token) > 1 and is_flag_token(cap_parse_argv_token) then
                set cap_parse_argv_short_result to _parse_short_cluster(cap_parse_argv_argv, cap_parse_argv_index, cap_parse_argv_token, cap_parse_argv_flag_entries, cap_parse_argv_option_entries, cap_parse_argv_flag_defs, cap_parse_argv_option_defs, cap_parse_argv_provided_flags, cap_parse_argv_provided_options, cap_parse_argv_spec_record)
                set cap_parse_argv_flag_entries to cap_parse_argv_short_result.flags
                set cap_parse_argv_option_entries to cap_parse_argv_short_result.options
                set cap_parse_argv_provided_flags to cap_parse_argv_short_result.provided_flags
                set cap_parse_argv_provided_options to cap_parse_argv_short_result.provided_options
                if _has_field(cap_parse_argv_short_result, "unknown") then
                    set cap_parse_argv_positionals to push(cap_parse_argv_positionals, cap_parse_argv_short_result.unknown)
                end
                set cap_parse_argv_index to cap_parse_argv_short_result.index
            else
                set cap_parse_argv_positionals to push(cap_parse_argv_positionals, cap_parse_argv_token)
                set cap_parse_argv_index to cap_parse_argv_index + 1
            end
        end

        for each cap_parse_argv_option_def in cap_parse_argv_option_defs
            if _is_yes(_field(cap_parse_argv_option_def, "required", no)) then
                set cap_parse_argv_required_name to _definition_dest(cap_parse_argv_option_def, OPTION_KIND)
                if not (cap_parse_argv_required_name is in cap_parse_argv_provided_options) then
                    _fail("missing required option: " + cap_parse_argv_required_name)
                end
            end
        end
        for each cap_parse_argv_flag_def in cap_parse_argv_flag_defs
            if _is_yes(_field(cap_parse_argv_flag_def, "required", no)) then
                set cap_parse_argv_required_name to _definition_dest(cap_parse_argv_flag_def, FLAG_KIND)
                if not (cap_parse_argv_required_name is in cap_parse_argv_provided_flags) then
                    _fail("missing required flag: " + cap_parse_argv_required_name)
                end
            end
        end

        set cap_parse_argv_positional_values to _assign_positionals(cap_parse_argv_positional_defs, cap_parse_argv_positionals)
        set cap_parse_argv_flag_values to _entries_namedtuple(cap_parse_argv_flag_entries)
        set cap_parse_argv_option_values to _entries_namedtuple(cap_parse_argv_option_entries)
        set cap_parse_argv_values to _entries_namedtuple(_merge_entries(cap_parse_argv_flag_entries, cap_parse_argv_option_entries))

        give back {
            program: _as_text(_field(cap_parse_argv_spec_record, "program", _field(cap_parse_argv_spec_record, "name", "")), ""),
            flags: cap_parse_argv_flag_values,
            options: cap_parse_argv_option_values,
            values: cap_parse_argv_values,
            positionals: cap_parse_argv_positionals,
            args: cap_parse_argv_positionals,
            rest: cap_parse_argv_positionals,
            command_args: cap_parse_argv_positionals,
            positional_values: cap_parse_argv_positional_values,
            provided_flags: cap_parse_argv_provided_flags,
            provided_options: cap_parse_argv_provided_options,
            argv: cap_parse_argv_argv
        }
    end

    to parse_args(cap_parse_args_argv, cap_parse_args_spec)
        give back parse_argv(cap_parse_args_argv, cap_parse_args_spec)
    end

    to parse(cap_parse_argv, cap_parse_spec)
        give back parse_argv(cap_parse_argv, cap_parse_spec)
    end

    export is_flag_token, get_option_value, collect_positionals, parse_argv, parse_args, parse, VERSION
end
