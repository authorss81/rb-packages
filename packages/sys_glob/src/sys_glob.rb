module sys_glob
    constant REGEX_SPECIAL to "\\.^$|?*+()[]{}"
    to _require_text(sg_rt_value, sg_rt_label)
        if type_of(sg_rt_value) is not "text" then
            assert(no, sg_rt_label + " must be text")
        end
        give back sg_rt_value
    end
    to _char_at(sg_ca_pattern, sg_ca_index, sg_ca_total)
        if sg_ca_index < sg_ca_total then
            give back text.slice(sg_ca_pattern, sg_ca_index, 1)
        end
        give back ""
    end
    to _regex_escape(sg_re_character)
        if text.contains(REGEX_SPECIAL, sg_re_character) then
            give back "\\" + sg_re_character
        end
        give back sg_re_character
    end
    to _class_member(sg_cm_character)
        if sg_cm_character is "\\" then
            give back "\\\\"
        end
        if sg_cm_character is "]" then
            give back "\\]"
        end
        if sg_cm_character is "[" then
            give back "\\["
        end
        if sg_cm_character is "^" then
            give back "\\^"
        end
        if sg_cm_character is "&" then
            give back "\\&"
        end
        if sg_cm_character is "~" then
            give back "\\~"
        end
        give back sg_cm_character
    end
    to _class_escape(sg_ce_character)
        if sg_ce_character is "-" then
            give back "\\-"
        end
        give back _class_member(sg_ce_character)
    end
    to _parse_class(sg_pc_pattern, sg_pc_start, sg_pc_path_mode)
        set sg_pc_total to length(sg_pc_pattern)
        set sg_pc_position to sg_pc_start + 1
        if sg_pc_position >= sg_pc_total then
            give back nothing
        end
        set sg_pc_negated to no
        set sg_pc_first to text.slice(sg_pc_pattern, sg_pc_position, 1)
        if sg_pc_first is "!" or sg_pc_first is "^" then
            set sg_pc_negated to yes
            set sg_pc_position to sg_pc_position + 1
        end
        set sg_pc_body to ""
        set sg_pc_members to 0
        set sg_pc_closed to no
        while sg_pc_position < sg_pc_total
            set sg_pc_character to text.slice(sg_pc_pattern, sg_pc_position, 1)
            if sg_pc_character is "]" and sg_pc_members > 0 then
                set sg_pc_closed to yes
                set sg_pc_position to sg_pc_position + 1
                break
            end
            if sg_pc_character is "\\" then
                if sg_pc_position + 1 < sg_pc_total then
                    set sg_pc_body to sg_pc_body + _class_escape(text.slice(sg_pc_pattern, sg_pc_position + 1, 1))
                    set sg_pc_position to sg_pc_position + 2
                else
                    set sg_pc_body to sg_pc_body + "\\\\"
                    set sg_pc_position to sg_pc_position + 1
                end
            else
                set sg_pc_body to sg_pc_body + _class_member(sg_pc_character)
                set sg_pc_position to sg_pc_position + 1
            end
            set sg_pc_members to sg_pc_members + 1
        end
        if not sg_pc_closed then
            give back nothing
        end
        if sg_pc_members is 0 then
            give back nothing
        end
        set sg_pc_prefix to ""
        if sg_pc_negated then
            set sg_pc_prefix to "^"
            if sg_pc_path_mode then
                set sg_pc_prefix to "^/"
            end
        end
        give back {regex: "[" + sg_pc_prefix + sg_pc_body + "]", next_index: sg_pc_position}
    end
    to _parse_brace(sg_pb_pattern, sg_pb_start)
        set sg_pb_total to length(sg_pb_pattern)
        set sg_pb_position to sg_pb_start + 1
        set sg_pb_depth to 1
        set sg_pb_part_start to sg_pb_start + 1
        set sg_pb_parts to []
        set sg_pb_found to no
        while sg_pb_position < sg_pb_total
            set sg_pb_character to text.slice(sg_pb_pattern, sg_pb_position, 1)
            if sg_pb_character is "\\" then
                set sg_pb_position to sg_pb_position + 2
            else
                if sg_pb_character is "{" then
                    set sg_pb_depth to sg_pb_depth + 1
                    set sg_pb_position to sg_pb_position + 1
                else
                    if sg_pb_character is "}" then
                        set sg_pb_depth to sg_pb_depth - 1
                        if sg_pb_depth is 0 then
                            set sg_pb_parts to push(sg_pb_parts, text.slice(sg_pb_pattern, sg_pb_part_start, sg_pb_position - sg_pb_part_start))
                            set sg_pb_found to yes
                            break
                        end
                        set sg_pb_position to sg_pb_position + 1
                    else
                        if sg_pb_character is "," and sg_pb_depth is 1 then
                            set sg_pb_parts to push(sg_pb_parts, text.slice(sg_pb_pattern, sg_pb_part_start, sg_pb_position - sg_pb_part_start))
                            set sg_pb_part_start to sg_pb_position + 1
                        end
                        set sg_pb_position to sg_pb_position + 1
                    end
                end
            end
        end
        if not sg_pb_found then
            give back nothing
        end
        if length(sg_pb_parts) < 2 then
            give back nothing
        end
        give back {parts: sg_pb_parts, next_index: sg_pb_position + 1}
    end
    to _first_brace(sg_fb_pattern)
        set sg_fb_total to length(sg_fb_pattern)
        set sg_fb_index to 0
        while sg_fb_index < sg_fb_total
            set sg_fb_character to text.slice(sg_fb_pattern, sg_fb_index, 1)
            if sg_fb_character is "\\" then
                set sg_fb_index to sg_fb_index + 2
            else
                if sg_fb_character is "{" then
                    set sg_fb_parsed to _parse_brace(sg_fb_pattern, sg_fb_index)
                    if sg_fb_parsed is not nothing then
                        give back {start: sg_fb_index, parts: sg_fb_parsed.parts, next_index: sg_fb_parsed.next_index}
                    end
                end
                set sg_fb_index to sg_fb_index + 1
            end
        end
        give back nothing
    end
    to _drop_first(sg_df_items)
        set sg_df_result to []
        set sg_df_position to 0
        for each sg_df_item in sg_df_items
            if sg_df_position > 0 then
                set sg_df_result to push(sg_df_result, sg_df_item)
            end
            set sg_df_position to sg_df_position + 1
        end
        give back sg_df_result
    end
    to _expand_braces(sg_eb_pattern)
        set sg_eb_pending to [sg_eb_pattern]
        set sg_eb_result to []
        set sg_eb_guard to 0
        while length(sg_eb_pending) > 0
            set sg_eb_guard to sg_eb_guard + 1
            if sg_eb_guard > 10000 then
                for each sg_eb_rest in sg_eb_pending
                    set sg_eb_result to push(sg_eb_result, sg_eb_rest)
                end
                set sg_eb_pending to []
                break
            end
            set sg_eb_current to sg_eb_pending[0]
            set sg_eb_pending to _drop_first(sg_eb_pending)
            set sg_eb_parsed to _first_brace(sg_eb_current)
            if sg_eb_parsed is nothing then
                set sg_eb_result to push(sg_eb_result, sg_eb_current)
            else
                set sg_eb_prefix to text.slice(sg_eb_current, 0, sg_eb_parsed.start)
                set sg_eb_suffix to text.slice(sg_eb_current, sg_eb_parsed.next_index, length(sg_eb_current) - sg_eb_parsed.next_index)
                for each sg_eb_alt in sg_eb_parsed.parts
                    set sg_eb_pending to push(sg_eb_pending, sg_eb_prefix + sg_eb_alt + sg_eb_suffix)
                end
            end
        end
        give back sg_eb_result
    end
    to _glob_body(sg_gb_pattern, sg_gb_path_mode)
        set sg_gb_total to length(sg_gb_pattern)
        set sg_gb_result to ""
        set sg_gb_index to 0
        while sg_gb_index < sg_gb_total
            set sg_gb_character to text.slice(sg_gb_pattern, sg_gb_index, 1)
            if sg_gb_character is "\\" then
                if sg_gb_index + 1 < sg_gb_total then
                    set sg_gb_result to sg_gb_result + _regex_escape(text.slice(sg_gb_pattern, sg_gb_index + 1, 1))
                    set sg_gb_index to sg_gb_index + 2
                else
                    set sg_gb_result to sg_gb_result + "\\\\"
                    set sg_gb_index to sg_gb_index + 1
                end
            else
                if sg_gb_character is "*" then
                    set sg_gb_stars to 0
                    while sg_gb_index < sg_gb_total and _char_at(sg_gb_pattern, sg_gb_index, sg_gb_total) is "*"
                        set sg_gb_stars to sg_gb_stars + 1
                        set sg_gb_index to sg_gb_index + 1
                    end
                    if sg_gb_stars >= 2 then
                        if _char_at(sg_gb_pattern, sg_gb_index, sg_gb_total) is "/" then
                            set sg_gb_result to sg_gb_result + "(?:.*/)?"
                            set sg_gb_index to sg_gb_index + 1
                        else
                            set sg_gb_result to sg_gb_result + ".*"
                        end
                    else
                        if sg_gb_path_mode then
                            set sg_gb_result to sg_gb_result + "[^/]*"
                        else
                            set sg_gb_result to sg_gb_result + ".*"
                        end
                    end
                else
                    if sg_gb_character is "?" then
                        if sg_gb_path_mode then
                            set sg_gb_result to sg_gb_result + "[^/]"
                        else
                            set sg_gb_result to sg_gb_result + "."
                        end
                        set sg_gb_index to sg_gb_index + 1
                    else
                        if sg_gb_character is "[" then
                            set sg_gb_parsed to _parse_class(sg_gb_pattern, sg_gb_index, sg_gb_path_mode)
                            if sg_gb_parsed is nothing then
                                set sg_gb_result to sg_gb_result + "\\["
                                set sg_gb_index to sg_gb_index + 1
                            else
                                set sg_gb_result to sg_gb_result + sg_gb_parsed.regex
                                set sg_gb_index to sg_gb_parsed.next_index
                            end
                        else
                            set sg_gb_result to sg_gb_result + _regex_escape(sg_gb_character)
                            set sg_gb_index to sg_gb_index + 1
                        end
                    end
                end
            end
        end
        give back sg_gb_result
    end
    to glob_to_regex(sg_gtr_pattern)
        _require_text(sg_gtr_pattern, "glob pattern")
        set sg_gtr_expanded to _expand_braces(sg_gtr_pattern)
        set sg_gtr_parts to []
        for each sg_gtr_item in sg_gtr_expanded
            set sg_gtr_path_mode to text.contains(sg_gtr_item, "/")
            set sg_gtr_parts to push(sg_gtr_parts, _glob_body(sg_gtr_item, sg_gtr_path_mode))
        end
        if length(sg_gtr_parts) is 1 then
            give back "^" + sg_gtr_parts[0] + "$"
        end
        give back "^(?:" + join(sg_gtr_parts, "|") + ")$"
    end
    to is_glob_pattern(sg_igp_pattern)
        _require_text(sg_igp_pattern, "glob pattern")
        set sg_igp_total to length(sg_igp_pattern)
        set sg_igp_index to 0
        while sg_igp_index < sg_igp_total
            set sg_igp_character to text.slice(sg_igp_pattern, sg_igp_index, 1)
            if sg_igp_character is "\\" then
                set sg_igp_index to sg_igp_index + 2
            else
                if sg_igp_character is "*" or sg_igp_character is "?" or sg_igp_character is "[" then
                    give back yes
                end
                if sg_igp_character is "{" then
                    set sg_igp_parsed to _parse_brace(sg_igp_pattern, sg_igp_index)
                    if sg_igp_parsed is not nothing then
                        give back yes
                    end
                end
                set sg_igp_index to sg_igp_index + 1
            end
        end
        give back no
    end
    to _looks_like_pattern(sg_lp_value)
        if is_glob_pattern(sg_lp_value) is yes then
            give back yes
        end
        set sg_lp_total to length(sg_lp_value)
        set sg_lp_index to 0
        while sg_lp_index < sg_lp_total
            set sg_lp_character to text.slice(sg_lp_value, sg_lp_index, 1)
            if sg_lp_character is "\\" and sg_lp_index + 1 < sg_lp_total then
                set sg_lp_next to text.slice(sg_lp_value, sg_lp_index + 1, 1)
                if sg_lp_next is "*" or sg_lp_next is "?" or sg_lp_next is "[" or sg_lp_next is "]" or sg_lp_next is "{" or sg_lp_next is "}" or sg_lp_next is "\\" then
                    give back yes
                end
                set sg_lp_index to sg_lp_index + 2
            else
                set sg_lp_index to sg_lp_index + 1
            end
        end
        give back no
    end
    to _matches(sg_m_pattern, sg_m_subject)
        set sg_m_expression to glob_to_regex(sg_m_pattern)
        try
            if regex.is_match(sg_m_subject, sg_m_expression) then
                give back yes
            end
        catch sg_m_problem
            give back no
        end
        give back no
    end
    to glob_match(sg_gm_first, sg_gm_second)
        _require_text(sg_gm_first, "glob_match first argument")
        _require_text(sg_gm_second, "glob_match second argument")
        set sg_gm_first_is_pattern to _looks_like_pattern(sg_gm_first)
        set sg_gm_second_is_pattern to _looks_like_pattern(sg_gm_second)
        if sg_gm_first_is_pattern is no and sg_gm_second_is_pattern is yes then
            give back _matches(sg_gm_second, sg_gm_first)
        end
        if sg_gm_first_is_pattern is yes and sg_gm_second_is_pattern is yes then
            if _matches(sg_gm_first, sg_gm_second) is yes then
                give back yes
            end
            give back _matches(sg_gm_second, sg_gm_first)
        end
        if sg_gm_first_is_pattern is no and sg_gm_second_is_pattern is no then
            if sg_gm_first is sg_gm_second then
                give back yes
            end
            give back no
        end
        give back _matches(sg_gm_first, sg_gm_second)
    end
    export glob_match, glob_to_regex, is_glob_pattern
end
