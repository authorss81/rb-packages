// sys_glob_match - pure Redblue glob pattern matching.
//
// The matcher supports shell wildcards, character classes, path aware
// wildcards, globstars, brace alternatives, and escaping. Patterns are
// translated into anchored regular expressions and evaluated with the Redblue
// regex module, so no host FFI or external process is involved.
//
// Semantics follow the POSIX shell globbing rules and the conventions used by
// Go path.Match (BSD-3-Clause), Rust globset (MIT/Apache-2.0), Python fnmatch
// (PSF-2.0), and the MIT licensed sys_glob package in this repository. See
// rb.toml for attribution.
module sys_glob_match
    constant SGM_REGEX_SPECIAL to "\\.^$|?*+()[]{}"
    constant SGM_GLOB_SPECIAL to "\\*?[]{}"
    constant SGM_NUL to bytes.text([0])
    to _sgm_fail(reason)
        assert(no, "sys_glob_match: " + reason)
        give back nothing
    end
    to _sgm_require_text(value, label)
        if not is_text(value) then
            _sgm_fail(label + " must be text")
        end
        if text.contains(value, SGM_NUL) then
            _sgm_fail(label + " must not contain a NUL character")
        end
        give back value
    end
    to _sgm_require_list(value, label)
        if not is_list(value) then
            _sgm_fail(label + " must be a list")
        end
        give back value
    end
    to _sgm_char_at(pattern, index, total)
        if index >= 0 and index < total then
            give back text.slice(pattern, index, 1)
        end
        give back ""
    end
    to _sgm_regex_escape(character)
        if text.contains(SGM_REGEX_SPECIAL, character) then
            give back "\\" + character
        end
        give back character
    end
    to _sgm_class_member(character)
        if character is "\\" then
            give back "\\\\"
        end
        if character is "]" then
            give back "\\]"
        end
        if character is "[" then
            give back "\\["
        end
        if character is "^" then
            give back "\\^"
        end
        if character is "&" then
            give back "\\&"
        end
        if character is "~" then
            give back "\\~"
        end
        give back character
    end
    to _sgm_class_escape(character)
        if character is "-" then
            give back "\\-"
        end
        give back _sgm_class_member(character)
    end
    to _sgm_class_is_endpoint(token)
        if token.character is "-" then
            give back no
        end
        give back yes
    end
    to _sgm_class_ascending(first, second)
        set sgm_ca_sorted to sort([first.character, second.character])
        if sgm_ca_sorted[0] is first.character then
            give back yes
        end
        give back no
    end
    to _sgm_parse_class(pattern, start, path_mode)
        set sgm_pc_total to length(pattern)
        set sgm_pc_position to start + 1
        if sgm_pc_position >= sgm_pc_total then
            give back nothing
        end
        set sgm_pc_negated to no
        set sgm_pc_first to text.slice(pattern, sgm_pc_position, 1)
        if sgm_pc_first is "!" or sgm_pc_first is "^" then
            set sgm_pc_negated to yes
            set sgm_pc_position to sgm_pc_position + 1
        end
        set sgm_pc_tokens to []
        set sgm_pc_closed to no
        while sgm_pc_position < sgm_pc_total
            set sgm_pc_character to text.slice(pattern, sgm_pc_position, 1)
            if sgm_pc_character is "]" and length(sgm_pc_tokens) > 0 then
                set sgm_pc_closed to yes
                set sgm_pc_position to sgm_pc_position + 1
                break
            end
            if sgm_pc_character is "\\" then
                if sgm_pc_position + 1 < sgm_pc_total then
                    set sgm_pc_tokens to push(sgm_pc_tokens, {character: text.slice(pattern, sgm_pc_position + 1, 1), escaped: yes})
                    set sgm_pc_position to sgm_pc_position + 2
                else
                    set sgm_pc_tokens to push(sgm_pc_tokens, {character: "\\", escaped: no})
                    set sgm_pc_position to sgm_pc_position + 1
                end
            else
                set sgm_pc_tokens to push(sgm_pc_tokens, {character: sgm_pc_character, escaped: no})
                set sgm_pc_position to sgm_pc_position + 1
            end
        end
        if not sgm_pc_closed then
            give back nothing
        end
        if length(sgm_pc_tokens) is 0 then
            give back nothing
        end
        set sgm_pc_body to ""
        set sgm_pc_index to 0
        set sgm_pc_count to length(sgm_pc_tokens)
        while sgm_pc_index < sgm_pc_count
            set sgm_pc_token to sgm_pc_tokens[sgm_pc_index]
            set sgm_pc_is_range to no
            if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                if sgm_pc_index > 0 and sgm_pc_index + 1 < sgm_pc_count then
                    set sgm_pc_previous to sgm_pc_tokens[sgm_pc_index - 1]
                    set sgm_pc_next to sgm_pc_tokens[sgm_pc_index + 1]
                    if _sgm_class_is_endpoint(sgm_pc_previous) is yes and _sgm_class_is_endpoint(sgm_pc_next) is yes then
                        if _sgm_class_ascending(sgm_pc_previous, sgm_pc_next) is yes then
                            set sgm_pc_is_range to yes
                        end
                    end
                end
            end
            if sgm_pc_is_range is yes then
                set sgm_pc_body to sgm_pc_body + "-"
            else if sgm_pc_token.character is "-" and sgm_pc_token.escaped is no then
                set sgm_pc_body to sgm_pc_body + "\\-"
            else if sgm_pc_token.escaped is yes then
                set sgm_pc_body to sgm_pc_body + _sgm_class_escape(sgm_pc_token.character)
            else
                set sgm_pc_body to sgm_pc_body + _sgm_class_member(sgm_pc_token.character)
            end
            set sgm_pc_index to sgm_pc_index + 1
        end
        set sgm_pc_prefix to ""
        if sgm_pc_negated then
            set sgm_pc_prefix to "^"
            if path_mode then
                set sgm_pc_prefix to "^/"
            end
        end
        give back {regex: "[" + sgm_pc_prefix + sgm_pc_body + "]", next_index: sgm_pc_position}
    end
    to _sgm_parse_brace(pattern, start)
        set sgm_pb_total to length(pattern)
        set sgm_pb_position to start + 1
        set sgm_pb_depth to 1
        set sgm_pb_part_start to start + 1
        set sgm_pb_parts to []
        set sgm_pb_found to no
        while sgm_pb_position < sgm_pb_total
            set sgm_pb_character to text.slice(pattern, sgm_pb_position, 1)
            if sgm_pb_character is "\\" then
                set sgm_pb_position to sgm_pb_position + 2
            else
                if sgm_pb_character is "{" then
                    set sgm_pb_depth to sgm_pb_depth + 1
                    set sgm_pb_position to sgm_pb_position + 1
                else
                    if sgm_pb_character is "}" then
                        set sgm_pb_depth to sgm_pb_depth - 1
                        if sgm_pb_depth is 0 then
                            set sgm_pb_parts to push(sgm_pb_parts, text.slice(pattern, sgm_pb_part_start, sgm_pb_position - sgm_pb_part_start))
                            set sgm_pb_found to yes
                            break
                        end
                        set sgm_pb_position to sgm_pb_position + 1
                    else
                        if sgm_pb_character is "," and sgm_pb_depth is 1 then
                            set sgm_pb_parts to push(sgm_pb_parts, text.slice(pattern, sgm_pb_part_start, sgm_pb_position - sgm_pb_part_start))
                            set sgm_pb_part_start to sgm_pb_position + 1
                        end
                        set sgm_pb_position to sgm_pb_position + 1
                    end
                end
            end
        end
        if not sgm_pb_found then
            give back nothing
        end
        give back {parts: sgm_pb_parts, next_index: sgm_pb_position + 1, alternative: length(sgm_pb_parts) >= 2}
    end
    to _sgm_first_brace(pattern)
        set sgm_fb_total to length(pattern)
        set sgm_fb_index to 0
        set sgm_fb_candidate to nothing
        set sgm_fb_has_candidate to no
        while sgm_fb_index < sgm_fb_total
            set sgm_fb_character to text.slice(pattern, sgm_fb_index, 1)
            if sgm_fb_character is "\\" then
                set sgm_fb_index to sgm_fb_index + 2
            else
                if sgm_fb_character is "{" then
                    set sgm_fb_parsed to _sgm_parse_brace(pattern, sgm_fb_index)
                    if sgm_fb_parsed is nothing then
                        give back nothing
                    end
                    if length(sgm_fb_parsed.parts) >= 2 then
                        if sgm_fb_has_candidate then
                            give back sgm_fb_candidate
                        end
                        give back {start: sgm_fb_index, parts: sgm_fb_parsed.parts, next_index: sgm_fb_parsed.next_index}
                    end
                    if sgm_fb_has_candidate is no then
                        set sgm_fb_candidate to {start: sgm_fb_index, parts: sgm_fb_parsed.parts, next_index: sgm_fb_parsed.next_index}
                        set sgm_fb_has_candidate to yes
                    end
                    set sgm_fb_index to sgm_fb_parsed.next_index
                else
                    set sgm_fb_index to sgm_fb_index + 1
                end
            end
        end
        if sgm_fb_has_candidate then
            give back sgm_fb_candidate
        end
        give back nothing
    end
    to _sgm_drop_last(items)
        set sgm_dl_result to []
        set sgm_dl_index to 0
        set sgm_dl_limit to length(items) - 1
        while sgm_dl_index < sgm_dl_limit
            set sgm_dl_result to push(sgm_dl_result, items[sgm_dl_index])
            set sgm_dl_index to sgm_dl_index + 1
        end
        give back sgm_dl_result
    end
    to _sgm_expand_braces(pattern)
        set sgm_eb_pending to [pattern]
        set sgm_eb_result to []
        while length(sgm_eb_pending) > 0
            set sgm_eb_current to sgm_eb_pending[length(sgm_eb_pending) - 1]
            set sgm_eb_pending to _sgm_drop_last(sgm_eb_pending)
            set sgm_eb_parsed to _sgm_first_brace(sgm_eb_current)
            if sgm_eb_parsed is nothing then
                set sgm_eb_result to push(sgm_eb_result, sgm_eb_current)
                if length(sgm_eb_result) > 10000 then
                    _sgm_fail("glob brace expansion exceeds the 10000 alternative limit")
                end
            else
                set sgm_eb_prefix to text.slice(sgm_eb_current, 0, sgm_eb_parsed.start)
                set sgm_eb_suffix to text.slice(sgm_eb_current, sgm_eb_parsed.next_index, length(sgm_eb_current) - sgm_eb_parsed.next_index)
                set sgm_eb_parts to sgm_eb_parsed.parts
                set sgm_eb_alt_index to length(sgm_eb_parts) - 1
                while sgm_eb_alt_index >= 0
                    set sgm_eb_pending to push(sgm_eb_pending, sgm_eb_prefix + sgm_eb_parts[sgm_eb_alt_index] + sgm_eb_suffix)
                    set sgm_eb_alt_index to sgm_eb_alt_index - 1
                end
            end
        end
        give back sgm_eb_result
    end
    to _sgm_glob_body(pattern, path_mode)
        set sgm_gb_total to length(pattern)
        set sgm_gb_result to ""
        set sgm_gb_index to 0
        while sgm_gb_index < sgm_gb_total
            set sgm_gb_character to text.slice(pattern, sgm_gb_index, 1)
            if sgm_gb_character is "\\" then
                if sgm_gb_index + 1 < sgm_gb_total then
                    set sgm_gb_result to sgm_gb_result + _sgm_regex_escape(text.slice(pattern, sgm_gb_index + 1, 1))
                    set sgm_gb_index to sgm_gb_index + 2
                else
                    set sgm_gb_result to sgm_gb_result + "\\\\"
                    set sgm_gb_index to sgm_gb_index + 1
                end
            else
                if sgm_gb_character is "*" then
                    set sgm_gb_stars to 0
                    while sgm_gb_index < sgm_gb_total and _sgm_char_at(pattern, sgm_gb_index, sgm_gb_total) is "*"
                        set sgm_gb_stars to sgm_gb_stars + 1
                        set sgm_gb_index to sgm_gb_index + 1
                    end
                    if sgm_gb_stars >= 2 then
                        if _sgm_char_at(pattern, sgm_gb_index, sgm_gb_total) is "/" then
                            set sgm_gb_result to sgm_gb_result + "(?:[\\s\\S]*/)?"
                            set sgm_gb_index to sgm_gb_index + 1
                        else
                            set sgm_gb_result to sgm_gb_result + "[\\s\\S]*"
                        end
                    else
                        if path_mode then
                            set sgm_gb_result to sgm_gb_result + "[^/]*"
                        else
                            set sgm_gb_result to sgm_gb_result + "[\\s\\S]*"
                        end
                    end
                else
                    if sgm_gb_character is "?" then
                        if path_mode then
                            set sgm_gb_result to sgm_gb_result + "[^/]"
                        else
                            set sgm_gb_result to sgm_gb_result + "[\\s\\S]"
                        end
                        set sgm_gb_index to sgm_gb_index + 1
                    else
                        if sgm_gb_character is "[" then
                            set sgm_gb_parsed to _sgm_parse_class(pattern, sgm_gb_index, path_mode)
                            if sgm_gb_parsed is nothing then
                                set sgm_gb_result to sgm_gb_result + "\\["
                                set sgm_gb_index to sgm_gb_index + 1
                            else
                                set sgm_gb_result to sgm_gb_result + sgm_gb_parsed.regex
                                set sgm_gb_index to sgm_gb_parsed.next_index
                            end
                        else
                            set sgm_gb_result to sgm_gb_result + _sgm_regex_escape(sgm_gb_character)
                            set sgm_gb_index to sgm_gb_index + 1
                        end
                    end
                end
            end
        end
        give back sgm_gb_result
    end
    to _sgm_compile_expanded(expanded)
        set sgm_cx_parts to []
        for each sgm_cx_item in expanded
            set sgm_cx_path_mode to text.contains(sgm_cx_item, "/")
            set sgm_cx_parts to push(sgm_cx_parts, _sgm_glob_body(sgm_cx_item, sgm_cx_path_mode))
        end
        if length(sgm_cx_parts) is 1 then
            give back "^" + sgm_cx_parts[0] + "$"
        end
        give back "^(?:" + join(sgm_cx_parts, "|") + ")$"
    end
    to _sgm_compile_expression(pattern)
        _sgm_require_text(pattern, "glob pattern")
        give back _sgm_compile_expanded(_sgm_expand_braces(pattern))
    end
    to _sgm_is_pattern(pattern)
        _sgm_require_text(pattern, "glob pattern")
        set sgm_ip_total to length(pattern)
        set sgm_ip_index to 0
        while sgm_ip_index < sgm_ip_total
            set sgm_ip_character to text.slice(pattern, sgm_ip_index, 1)
            if sgm_ip_character is "\\" then
                set sgm_ip_index to sgm_ip_index + 2
            else
                if sgm_ip_character is "*" or sgm_ip_character is "?" or sgm_ip_character is "[" then
                    give back yes
                end
                if sgm_ip_character is "{" then
                    set sgm_ip_parsed to _sgm_parse_brace(pattern, sgm_ip_index)
                    if sgm_ip_parsed is not nothing then
                        if length(sgm_ip_parsed.parts) >= 2 then
                            give back yes
                        end
                    end
                end
                set sgm_ip_index to sgm_ip_index + 1
            end
        end
        give back no
    end
    to _sgm_looks_like_pattern(value)
        if _sgm_is_pattern(value) is yes then
            give back yes
        end
        set sgm_lp_total to length(value)
        set sgm_lp_index to 0
        while sgm_lp_index < sgm_lp_total
            set sgm_lp_character to text.slice(value, sgm_lp_index, 1)
            if sgm_lp_character is "\\" and sgm_lp_index + 1 < sgm_lp_total then
                set sgm_lp_next to text.slice(value, sgm_lp_index + 1, 1)
                if sgm_lp_next is "*" or sgm_lp_next is "?" or sgm_lp_next is "[" or sgm_lp_next is "]" or sgm_lp_next is "{" or sgm_lp_next is "}" or sgm_lp_next is "\\" then
                    give back yes
                end
                set sgm_lp_index to sgm_lp_index + 2
            else
                set sgm_lp_index to sgm_lp_index + 1
            end
        end
        give back no
    end
    to _sgm_expression_from(value, label)
        if is_record(value) then
            if "regex" is in keys(value) then
                set sgm_ef_regex to collections.field(value, "regex")
                _sgm_require_text(sgm_ef_regex, label + " regex")
                give back sgm_ef_regex
            end
            _sgm_fail(label + " must contain a regex field")
        end
        _sgm_require_text(value, label)
        give back _sgm_compile_expression(value)
    end
    to _sgm_regex_matches(expression, subject)
        try
            if regex.is_match(subject, expression) then
                give back yes
            end
        catch sgm_rm_problem
            give back no
        end
        give back no
    end
    to glob_compile(pattern)
        if is_record(pattern) then
            _sgm_expression_from(pattern, "glob_compile record")
            give back pattern
        end
        _sgm_require_text(pattern, "glob pattern")
        set sgm_gc_expanded to _sgm_expand_braces(pattern)
        set sgm_gc_expression to _sgm_compile_expanded(sgm_gc_expanded)
        give back {pattern: pattern, regex: sgm_gc_expression, path_mode: text.contains(pattern, "/"), alternatives: sgm_gc_expanded}
    end
    to glob_to_regex(pattern)
        if is_record(pattern) then
            give back _sgm_expression_from(pattern, "compiled glob")
        end
        _sgm_require_text(pattern, "glob pattern")
        give back _sgm_compile_expression(pattern)
    end
    to glob_is_pattern(pattern)
        if is_record(pattern) then
            _sgm_expression_from(pattern, "compiled glob")
            give back yes
        end
        _sgm_require_text(pattern, "glob pattern")
        give back _sgm_is_pattern(pattern)
    end
    to glob_is_match(first, second)
        if is_record(first) then
            _sgm_require_text(second, "glob subject")
            give back _sgm_regex_matches(_sgm_expression_from(first, "compiled glob"), second)
        end
        if is_record(second) then
            _sgm_require_text(first, "glob subject")
            give back _sgm_regex_matches(_sgm_expression_from(second, "compiled glob"), first)
        end
        _sgm_require_text(first, "glob_is_match first argument")
        _sgm_require_text(second, "glob_is_match second argument")
        if _sgm_looks_like_pattern(first) is no and _sgm_looks_like_pattern(second) is yes then
            give back _sgm_regex_matches(_sgm_compile_expression(second), first)
        end
        give back _sgm_regex_matches(_sgm_compile_expression(first), second)
    end
    to glob_match_list(first, second)
        set sgm_ml_pattern to first
        set sgm_ml_items to second
        if is_list(first) and not is_list(second) then
            set sgm_ml_pattern to second
            set sgm_ml_items to first
        end
        _sgm_require_list(sgm_ml_items, "glob_match_list items")
        set sgm_ml_expressions to []
        if is_list(sgm_ml_pattern) then
            for each sgm_ml_candidate in sgm_ml_pattern
                set sgm_ml_expressions to push(sgm_ml_expressions, _sgm_expression_from(sgm_ml_candidate, "glob pattern"))
            end
        else
            set sgm_ml_expressions to push(sgm_ml_expressions, _sgm_expression_from(sgm_ml_pattern, "glob pattern"))
        end
        set sgm_ml_result to []
        for each sgm_ml_item in sgm_ml_items
            _sgm_require_text(sgm_ml_item, "glob_match_list item")
            set sgm_ml_matched to no
            for each sgm_ml_active_expression in sgm_ml_expressions
                if sgm_ml_matched is no then
                    if _sgm_regex_matches(sgm_ml_active_expression, sgm_ml_item) is yes then
                        set sgm_ml_matched to yes
                    end
                end
            end
            if sgm_ml_matched is yes then
                set sgm_ml_result to push(sgm_ml_result, sgm_ml_item)
            end
        end
        give back sgm_ml_result
    end
    to glob_escape(value)
        _sgm_require_text(value, "glob_escape text")
        set sgm_ge_total to length(value)
        set sgm_ge_index to 0
        set sgm_ge_result to ""
        while sgm_ge_index < sgm_ge_total
            set sgm_ge_character to text.slice(value, sgm_ge_index, 1)
            if text.contains(SGM_GLOB_SPECIAL, sgm_ge_character) then
                set sgm_ge_result to sgm_ge_result + "\\" + sgm_ge_character
            else
                set sgm_ge_result to sgm_ge_result + sgm_ge_character
            end
            set sgm_ge_index to sgm_ge_index + 1
        end
        give back sgm_ge_result
    end
    export glob_compile, glob_is_match, glob_match_list, glob_escape
    export glob_to_regex, glob_is_pattern
end
