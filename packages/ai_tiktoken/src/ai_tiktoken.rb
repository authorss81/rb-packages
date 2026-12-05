module ai_tiktoken
    constant DEFAULT_PATTERN to "'s|'t|'re|'ve|'m|'ll|'d| ?\\pL+| ?\\pN+| ?[^\\s\\pL\\pN]+|\\s+(?!\\S)|\\s+"
    constant BASE_PATTERN to "'s|'t|'re|'ve|'m|'ll|'d| ?\\pL+| ?\\pN+| ?[^\\s\\pL\\pN]+|\\s+"
    constant BYTE_UNICODE to "\u0100\u0101\u0102\u0103\u0104\u0105\u0106\u0107\u0108\u0109\u010a\u010b\u010c\u010d\u010e\u010f\u0110\u0111\u0112\u0113\u0114\u0115\u0116\u0117\u0118\u0119\u011a\u011b\u011c\u011d\u011e\u011f\u0120!\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\u0121\u0122\u0123\u0124\u0125\u0126\u0127\u0128\u0129\u012a\u012b\u012c\u012d\u012e\u012f\u0130\u0131\u0132\u0133\u0134\u0135\u0136\u0137\u0138\u0139\u013a\u013b\u013c\u013d\u013e\u013f\u0140\u0141\u0142\u00a1\u00a2\u00a3\u00a4\u00a5\u00a6\u00a7\u00a8\u00a9\u00aa\u00ab\u00ac\u0143\u00ae\u00af\u00b0\u00b1\u00b2\u00b3\u00b4\u00b5\u00b6\u00b7\u00b8\u00b9\u00ba\u00bb\u00bc\u00bd\u00be\u00bf\u00c0\u00c1\u00c2\u00c3\u00c4\u00c5\u00c6\u00c7\u00c8\u00c9\u00ca\u00cb\u00cc\u00cd\u00ce\u00cf\u00d0\u00d1\u00d2\u00d3\u00d4\u00d5\u00d6\u00d7\u00d8\u00d9\u00da\u00db\u00dc\u00dd\u00de\u00df\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5\u00e6\u00e7\u00e8\u00e9\u00ea\u00eb\u00ec\u00ed\u00ee\u00ef\u00f0\u00f1\u00f2\u00f3\u00f4\u00f5\u00f6\u00f7\u00f8\u00f9\u00fa\u00fb\u00fc\u00fd\u00fe\u00ff"

    to _tk_map_entry(key, value)
        give back {key: key, value: value}
    end

    to _tk_namedtuple_map(entries)
        set tk_ntm_names to []
        set tk_ntm_values to []
        set tk_ntm_i to 0
        while tk_ntm_i < length(entries)
            append("tk_ntm_names", entries[tk_ntm_i].key)
            append("tk_ntm_values", entries[tk_ntm_i].value)
            set tk_ntm_i to tk_ntm_i + 1
        end
        give back collections.namedtuple(tk_ntm_names, tk_ntm_values)
    end

    to _tk_map_from_entries(entries)
        if length(entries) is 0 then
            give back {}
        end
        set tk_mfe_built to nothing
        set tk_mfe_ok to yes
        try
            set tk_mfe_built to _tk_namedtuple_map(entries)
        catch problem
            set tk_mfe_ok to no
        end
        if tk_mfe_ok is yes then
            give back tk_mfe_built
        end
        set tk_mfe_sorted to sort(entries, "key")
        set tk_mfe_names to []
        set tk_mfe_values to []
        set tk_mfe_i to 0
        while tk_mfe_i < length(tk_mfe_sorted)
            set tk_mfe_key to tk_mfe_sorted[tk_mfe_i].key
            set tk_mfe_value to tk_mfe_sorted[tk_mfe_i].value
            set tk_mfe_j to tk_mfe_i + 1
            while tk_mfe_j < length(tk_mfe_sorted)
                if tk_mfe_sorted[tk_mfe_j].key is not tk_mfe_key then
                    break
                end
                set tk_mfe_value to tk_mfe_sorted[tk_mfe_j].value
                set tk_mfe_j to tk_mfe_j + 1
            end
            append("tk_mfe_names", tk_mfe_key)
            append("tk_mfe_values", tk_mfe_value)
            set tk_mfe_i to tk_mfe_j
        end
        give back collections.namedtuple(tk_mfe_names, tk_mfe_values)
    end

    to _tk_fail(reason)
        assert(no, "ai_tiktoken: " + reason)
        give back nothing
    end

    to _tk_text(value, label)
        if not is_text(value) then
            _tk_fail(label + " must be text")
        end
        give back value
    end

    to _tk_number(value, label)
        if is_text(value) then
            set tk_n to to_number(value)
        else if is_number(value) then
            set tk_n to value
        else
            _tk_fail(label + " must be a number")
        end
        if tk_n % 1 is not 0 then
            _tk_fail(label + " must be a whole number")
        end
        give back tk_n
    end

    to _tk_non_negative(value, label)
        set tk_nn to _tk_number(value, label)
        if tk_nn < 0 then
            _tk_fail(label + " must not be negative")
        end
        give back tk_nn
    end

    to _tk_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _tk_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _tk_fail(label + " must be yes or no")
        give back no
    end

    to _tk_lookup(map, key)
        set tk_l_value to nothing
        if not is_text(key) then
            give back nothing
        end
        try
            set tk_l_value to collections.field(map, key)
        catch problem
            set tk_l_value to nothing
        end
        give back tk_l_value
    end

    to _tk_default_forward()
        set tk_df_parts to []
        set tk_df_b to 0
        while tk_df_b < 256
            append("tk_df_parts", _tk_map_entry(text.slice(BYTE_UNICODE, tk_df_b, 1), tk_df_b))
            set tk_df_b to tk_df_b + 1
        end
        give back _tk_map_from_entries(tk_df_parts)
    end

    to _tk_default_reverse()
        set tk_dr_parts to []
        set tk_dr_b to 0
        while tk_dr_b < 256
            append("tk_dr_parts", _tk_map_entry(to_text(tk_dr_b), text.slice(BYTE_UNICODE, tk_dr_b, 1)))
            set tk_dr_b to tk_dr_b + 1
        end
        give back _tk_map_from_entries(tk_dr_parts)
    end

    to _tk_contains_value(items, value)
        for each tk_cv_item in items
            if tk_cv_item is value then
                give back yes
            end
        end
        give back no
    end

    to _tk_looks_byte_level(vocab)
        set tk_lb_sentinels to [text.slice(BYTE_UNICODE, 0, 1), text.slice(BYTE_UNICODE, 32, 1), text.slice(BYTE_UNICODE, 128, 1)]
        if is_list(vocab) then
            for each tk_lb_sentinel in tk_lb_sentinels
                if not _tk_contains_value(vocab, tk_lb_sentinel) then
                    give back no
                end
            end
            give back yes
        end
        if is_record(vocab) then
            set tk_lb_keys to keys(vocab)
            set tk_lb_values to values(vocab)
            for each tk_lb_sentinel in tk_lb_sentinels
                if not (tk_lb_sentinel is in tk_lb_keys) and not _tk_contains_value(tk_lb_values, tk_lb_sentinel) then
                    give back no
                end
            end
            give back yes
        end
        give back no
    end

    to _tk_record_field_any(record, names, label)
        if is_record(record) then
            for each tk_rf_name in names
                if tk_rf_name is in keys(record) then
                    give back collections.field(record, tk_rf_name)
                end
            end
        end
        _tk_fail(label + " is missing")
        give back nothing
    end

    to _tk_vocab_item_token(item)
        if is_text(item) then
            give back item
        end
        if is_list(item) then
            if length(item) < 1 then
                _tk_fail("vocabulary entry pair must contain a token")
            end
            give back _tk_text(item[0], "vocabulary entry token")
        end
        if is_record(item) then
            set tk_vit_token to _tk_record_field_any(item, ["token", "text", "value", "piece"], "vocabulary entry token")
            give back _tk_text(tk_vit_token, "vocabulary entry token")
        end
        _tk_fail("vocabulary entry must be text, a pair, or a record")
        give back ""
    end

    to _tk_vocab_item_id(item, fallback)
        if is_list(item) then
            if length(item) >= 2 then
                give back _tk_non_negative(item[1], "vocabulary entry id")
            end
        end
        if is_record(item) then
            if "id" is in keys(item) then
                give back _tk_non_negative(collections.field(item, "id"), "vocabulary entry id")
            end
            if "index" is in keys(item) then
                give back _tk_non_negative(collections.field(item, "index"), "vocabulary entry id")
            end
        end
        give back _tk_non_negative(fallback, "vocabulary entry id")
    end

    to _tk_all_numbers(items)
        for each tk_an_item in items
            if not is_number(tk_an_item) then
                give back no
            end
        end
        give back yes
    end

    to _tk_all_text(items)
        for each tk_at_item in items
            if not is_text(tk_at_item) then
                give back no
            end
        end
        give back yes
    end

    to _tk_is_numeric_text(value)
        if not is_text(value) then
            give back no
        end
        try
            set tk_int_number to to_number(value)
            if tk_int_number % 1 is 0 then
                give back yes
            end
        catch problem
            give back no
        end
        give back no
    end

    to _tk_all_ids(items)
        for each tk_ai_item in items
            if is_number(tk_ai_item) then
                if tk_ai_item % 1 is not 0 then
                    give back no
                end
            else if is_text(tk_ai_item) then
                if not _tk_is_numeric_text(tk_ai_item) then
                    give back no
                end
            else
                give back no
            end
        end
        give back yes
    end

    to _tk_vocab_forward(vocab)
        if vocab is nothing then
            give back _tk_default_forward()
        end
        set tk_vf_parts to []
        if is_list(vocab) then
            set tk_vf_i to 0
            while tk_vf_i < length(vocab)
                set tk_vf_item to vocab[tk_vf_i]
                set tk_vf_token to _tk_vocab_item_token(tk_vf_item)
                set tk_vf_id to _tk_vocab_item_id(tk_vf_item, tk_vf_i)
                append("tk_vf_parts", _tk_map_entry(tk_vf_token, tk_vf_id))
                set tk_vf_i to tk_vf_i + 1
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        if not is_record(vocab) then
            _tk_fail("vocabulary must be a record, a list, or nothing")
        end
        set tk_vf_keys to keys(vocab)
        if length(tk_vf_keys) is 0 then
            give back _tk_map_from_entries(tk_vf_parts)
        end
        set tk_vf_values to values(vocab)
        if _tk_all_numbers(tk_vf_values) then
            for each tk_vf_key in tk_vf_keys
                set tk_vf_id to _tk_non_negative(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        if _tk_all_text(tk_vf_values) then
            if _tk_all_ids(tk_vf_keys) then
                for each tk_vf_key in tk_vf_keys
                    set tk_vf_id to _tk_non_negative(tk_vf_key, "vocabulary id")
                    set tk_vf_token to _tk_text(collections.field(vocab, tk_vf_key), "vocabulary token")
                    append("tk_vf_parts", _tk_map_entry(tk_vf_token, tk_vf_id))
                end
                give back _tk_map_from_entries(tk_vf_parts)
            end
            for each tk_vf_key in tk_vf_keys
                set tk_vf_id to _tk_non_negative(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        if _tk_all_ids(tk_vf_values) then
            for each tk_vf_key in tk_vf_keys
                set tk_vf_id to _tk_non_negative(collections.field(vocab, tk_vf_key), "vocabulary id")
                append("tk_vf_parts", _tk_map_entry(tk_vf_key, tk_vf_id))
            end
            give back _tk_map_from_entries(tk_vf_parts)
        end
        _tk_fail("vocabulary values must be all ids or all tokens")
        give back _tk_map_from_entries(tk_vf_parts)
    end

    to _tk_vocab_reverse(vocab)
        if vocab is nothing then
            give back _tk_default_reverse()
        end
        set tk_vr_parts to []
        if is_list(vocab) then
            set tk_vr_i to 0
            while tk_vr_i < length(vocab)
                set tk_vr_item to vocab[tk_vr_i]
                set tk_vr_token to _tk_vocab_item_token(tk_vr_item)
                set tk_vr_id to _tk_vocab_item_id(tk_vr_item, tk_vr_i)
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_token))
                set tk_vr_i to tk_vr_i + 1
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        if not is_record(vocab) then
            _tk_fail("vocabulary must be a record, a list, or nothing")
        end
        set tk_vr_keys to keys(vocab)
        if length(tk_vr_keys) is 0 then
            give back _tk_map_from_entries(tk_vr_parts)
        end
        set tk_vr_values to values(vocab)
        if _tk_all_numbers(tk_vr_values) then
            for each tk_vr_key in tk_vr_keys
                set tk_vr_id to _tk_non_negative(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        if _tk_all_text(tk_vr_values) then
            if _tk_all_ids(tk_vr_keys) then
                for each tk_vr_key in tk_vr_keys
                    set tk_vr_id to _tk_non_negative(tk_vr_key, "vocabulary id")
                    set tk_vr_token to _tk_text(collections.field(vocab, tk_vr_key), "vocabulary token")
                    append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_token))
                end
                give back _tk_map_from_entries(tk_vr_parts)
            end
            for each tk_vr_key in tk_vr_keys
                set tk_vr_id to _tk_non_negative(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        if _tk_all_ids(tk_vr_values) then
            for each tk_vr_key in tk_vr_keys
                set tk_vr_id to _tk_non_negative(collections.field(vocab, tk_vr_key), "vocabulary id")
                append("tk_vr_parts", _tk_map_entry(to_text(tk_vr_id), tk_vr_key))
            end
            give back _tk_map_from_entries(tk_vr_parts)
        end
        _tk_fail("vocabulary values must be all ids or all tokens")
        give back _tk_map_from_entries(tk_vr_parts)
    end

    to _tk_pair_key(first, second)
        give back first + "\u0000" + second
    end

    to _tk_split_merge_text(value)
        set tk_sm_nul to text.split(value, "\u0000")
        if length(tk_sm_nul) >= 2 then
            give back tk_sm_nul
        end
        set tk_sm_tab to text.split(value, "\t")
        if length(tk_sm_tab) >= 2 then
            give back tk_sm_tab
        end
        set tk_sm_pos to text.index_of(value, " ")
        if tk_sm_pos is nothing then
            give back [value]
        end
        set tk_sm_first to text.slice(value, 0, tk_sm_pos)
        set tk_sm_second to text.slice(value, tk_sm_pos + 1, length(value) - tk_sm_pos - 1)
        give back [tk_sm_first, tk_sm_second]
    end

    to _tk_normalize_pair_key(key)
        set tk_np_parts to _tk_split_merge_text(key)
        if length(tk_np_parts) >= 2 then
            give back _tk_pair_key(tk_np_parts[0], tk_np_parts[1])
        end
        give back key
    end

    to _tk_merge_ranks(merges)
        set tk_mr_parts to []
        if merges is nothing then
            give back _tk_map_from_entries(tk_mr_parts)
        end
        if is_record(merges) then
            for each tk_mr_key in keys(merges)
                set tk_mr_rank to _tk_non_negative(collections.field(merges, tk_mr_key), "merge rank")
                append("tk_mr_parts", _tk_map_entry(_tk_normalize_pair_key(tk_mr_key), tk_mr_rank))
            end
            give back _tk_map_from_entries(tk_mr_parts)
        end
        if not is_list(merges) then
            _tk_fail("merges must be a list, a record, or nothing")
        end
        set tk_mr_index to length(merges) - 1
        for each tk_mr_item in reverse(merges)
            set tk_mr_first to nothing
            set tk_mr_second to nothing
            if is_list(tk_mr_item) then
                if length(tk_mr_item) < 2 then
                    _tk_fail("merge pair must contain two tokens")
                end
                set tk_mr_first to _tk_text(tk_mr_item[0], "merge token")
                set tk_mr_second to _tk_text(tk_mr_item[1], "merge token")
            else if is_record(tk_mr_item) then
                set tk_mr_first to _tk_text(_tk_record_field_any(tk_mr_item, ["first", "left", "a", "prefix", "token"], "merge pair"), "merge token")
                set tk_mr_second to _tk_text(_tk_record_field_any(tk_mr_item, ["second", "right", "b", "suffix", "next"], "merge pair"), "merge token")
            else if is_text(tk_mr_item) then
                set tk_mr_text_parts to _tk_split_merge_text(tk_mr_item)
                if length(tk_mr_text_parts) < 2 then
                    _tk_fail("merge text must contain two tokens separated by a space or NUL")
                end
                set tk_mr_first to tk_mr_text_parts[0]
                set tk_mr_second to tk_mr_text_parts[1]
            else
                _tk_fail("merge entry must be a pair, record, or text")
            end
            append("tk_mr_parts", _tk_map_entry(_tk_pair_key(tk_mr_first, tk_mr_second), tk_mr_index))
            set tk_mr_index to tk_mr_index - 1
        end
        give back _tk_map_from_entries(tk_mr_parts)
    end

    to _tk_chars(value)
        set tk_ch_out to []
        set tk_ch_i to 0
        while tk_ch_i < length(value)
            set tk_ch_out to push(tk_ch_out, text.slice(value, tk_ch_i, 1))
            set tk_ch_i to tk_ch_i + 1
        end
        give back tk_ch_out
    end

    to _tk_trim_edges(parts)
        set tk_te_start to 0
        set tk_te_stop to length(parts)
        while tk_te_start < tk_te_stop
            if parts[tk_te_start] is not "" then
                break
            end
            set tk_te_start to tk_te_start + 1
        end
        while tk_te_stop > tk_te_start
            if parts[tk_te_stop - 1] is not "" then
                break
            end
            set tk_te_stop to tk_te_stop - 1
        end
        set tk_te_out to []
        set tk_te_i to tk_te_start
        while tk_te_i < tk_te_stop
            set tk_te_out to push(tk_te_out, parts[tk_te_i])
            set tk_te_i to tk_te_i + 1
        end
        give back tk_te_out
    end

    to _tk_is_whitespace_pattern(pattern)
        set tk_wp_space to regex.match(" ", pattern)
        if tk_wp_space is nothing then
            give back no
        end
        if length(tk_wp_space.text) is 0 then
            give back no
        end
        set tk_wp_probes to ["a", "1", "_", "!", "中"]
        for each tk_wp_probe in tk_wp_probes
            set tk_wp_match to regex.match(tk_wp_probe, pattern)
            if tk_wp_match is not nothing then
                if length(tk_wp_match.text) > 0 then
                    give back no
                end
            end
        end
        give back yes
    end

    to _tk_is_delimiter_pattern(pattern)
        if pattern is "" then
            give back yes
        end
        set tk_dp_ws to ["\\s", "\\s+", "\\s*", "\\s{1,}", "[\\s]+", "[ \\t]+", "[ \\t\\n\\r]+", "[[:space:]]+", "\\t", "\\t+", "\\n", "\\n+", "\\r", "\\r+"]
        if pattern is in tk_dp_ws then
            give back yes
        end
        if _tk_is_whitespace_pattern(pattern) then
            give back yes
        end
        set tk_dp_meta to "\\^$.*+?()[]{}|"
        set tk_dp_i to 0
        while tk_dp_i < length(pattern)
            set tk_dp_ch to text.slice(pattern, tk_dp_i, 1)
            if text.index_of(tk_dp_meta, tk_dp_ch) is not nothing then
                give back no
            end
            set tk_dp_i to tk_dp_i + 1
        end
        give back yes
    end

    to _tk_mode(options, pattern)
        set tk_md to "auto"
        if is_record(options) then
            if "mode" is in keys(options) then
                set tk_md to lowercase(to_text(collections.field(options, "mode")))
            else if "by" is in keys(options) then
                set tk_md to lowercase(to_text(collections.field(options, "by")))
            end
        end
        if tk_md is "split" or tk_md is "delimiter" or tk_md is "separator" or tk_md is "delimit" then
            give back "split"
        end
        if tk_md is "match" or tk_md is "matches" or tk_md is "findall" or tk_md is "token" or tk_md is "tokens" then
            give back "match"
        end
        if pattern is DEFAULT_PATTERN or pattern is BASE_PATTERN then
            give back "match"
        end
        if _tk_is_delimiter_pattern(pattern) then
            give back "split"
        end
        give back "match"
    end

    to _tk_find_matches(value, pattern)
        set tk_fm_out to []
        set tk_fm_rest to value
        while length(tk_fm_rest) > 0
            set tk_fm_match to regex.match(tk_fm_rest, pattern)
            if tk_fm_match is nothing then
                set tk_fm_rest to ""
            else
                set tk_fm_text to tk_fm_match.text
                set tk_fm_finish to tk_fm_match.finish
                if length(tk_fm_text) is 0 then
                    set tk_fm_advance to tk_fm_finish + 1
                    if tk_fm_advance > length(tk_fm_rest) then
                        set tk_fm_advance to length(tk_fm_rest)
                    end
                    set tk_fm_rest to text.slice(tk_fm_rest, tk_fm_advance, length(tk_fm_rest) - tk_fm_advance)
                else
                    set tk_fm_out to push(tk_fm_out, tk_fm_text)
                    set tk_fm_rest to text.slice(tk_fm_rest, tk_fm_finish, length(tk_fm_rest) - tk_fm_finish)
                end
            end
        end
        give back tk_fm_out
    end

    to _tk_is_all_whitespace(value)
        if value is "" then
            give back no
        end
        if regex.match(value, "\\A\\s+\\z") is nothing then
            give back no
        end
        give back yes
    end

    to _tk_gpt2_matches(value)
        set tk_gm_raw to _tk_find_matches(value, BASE_PATTERN)
        set tk_gm_out to []
        set tk_gm_carry to ""
        set tk_gm_i to 0
        while tk_gm_i < length(tk_gm_raw)
            set tk_gm_had_carry to length(tk_gm_carry) > 0
            set tk_gm_chunk to tk_gm_carry + tk_gm_raw[tk_gm_i]
            set tk_gm_carry to ""
            if tk_gm_had_carry then
                for each tk_gm_part in _tk_find_matches(tk_gm_chunk, BASE_PATTERN)
                    append("tk_gm_out", tk_gm_part)
                end
            else if _tk_is_all_whitespace(tk_gm_chunk) and tk_gm_i + 1 < length(tk_gm_raw) then
                set tk_gm_last to text.slice(tk_gm_chunk, length(tk_gm_chunk) - 1, 1)
                set tk_gm_prefix to text.slice(tk_gm_chunk, 0, length(tk_gm_chunk) - 1)
                if length(tk_gm_prefix) > 0 then
                    append("tk_gm_out", tk_gm_prefix)
                end
                if tk_gm_last is " " then
                    set tk_gm_carry to " "
                else
                    append("tk_gm_out", tk_gm_last)
                end
            else
                append("tk_gm_out", tk_gm_chunk)
            end
            set tk_gm_i to tk_gm_i + 1
        end
        if length(tk_gm_carry) > 0 then
            append("tk_gm_out", tk_gm_carry)
        end
        give back tk_gm_out
    end

    to split_pattern(value, pattern, options)
        set tk_sp_text to _tk_text(value, "split_pattern text")
        if is_record(pattern) and options is nothing then
            set options to pattern
            set pattern to nothing
        end
        set tk_sp_pattern to pattern
        if tk_sp_pattern is nothing then
            if is_record(options) then
                if "pattern" is in keys(options) then
                    set tk_sp_pattern to collections.field(options, "pattern")
                else
                    set tk_sp_pattern to DEFAULT_PATTERN
                end
            else
                set tk_sp_pattern to DEFAULT_PATTERN
            end
        end
        if is_list(tk_sp_pattern) then
            set tk_sp_parts to []
            for each tk_sp_part in tk_sp_pattern
                set tk_sp_parts to push(tk_sp_parts, _tk_text(tk_sp_part, "split pattern"))
            end
            set tk_sp_pattern to join(tk_sp_parts, "|")
        end
        if not is_text(tk_sp_pattern) then
            _tk_fail("split pattern must be text, a list of text, or nothing")
        end
        set tk_sp_is_default to no
        if tk_sp_pattern is DEFAULT_PATTERN or tk_sp_pattern is BASE_PATTERN then
            set tk_sp_is_default to yes
        end
        set tk_sp_mode to _tk_mode(options, tk_sp_pattern)
        if tk_sp_pattern is "" then
            give back _tk_chars(tk_sp_text)
        end
        if tk_sp_is_default then
            if tk_sp_mode is "split" then
                give back _tk_trim_edges(regex.split(tk_sp_text, BASE_PATTERN))
            end
            give back _tk_gpt2_matches(tk_sp_text)
        end
        if tk_sp_mode is "split" then
            give back _tk_trim_edges(regex.split(tk_sp_text, tk_sp_pattern))
        end
        give back _tk_find_matches(tk_sp_text, tk_sp_pattern)
    end

    to _tk_options_pattern(options)
        if is_text(options) then
            give back options
        end
        if is_record(options) then
            set tk_op_names to ["pattern", "split_pattern", "token_pattern"]
            for each tk_op_name in tk_op_names
                if tk_op_name is in keys(options) then
                    set tk_op_value to collections.field(options, tk_op_name)
                    if tk_op_value is nothing then
                        give back DEFAULT_PATTERN
                    end
                    if is_text(tk_op_value) then
                        give back tk_op_value
                    end
                    _tk_fail(tk_op_name + " must be text")
                end
            end
        end
        give back DEFAULT_PATTERN
    end

    to _tk_should_split(options)
        if is_record(options) then
            if "split" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "split"), "split")
            end
            if "pre_tokenize" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "pre_tokenize"), "pre_tokenize")
            end
        end
        give back yes
    end

    to _tk_byte_level(options, vocab)
        if is_record(options) then
            if "byte_level" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "byte_level"), "byte_level")
            end
            if "bytes" is in keys(options) then
                give back _tk_yes_no(collections.field(options, "bytes"), "bytes")
            end
        end
        if vocab is nothing then
            give back yes
        end
        if _tk_looks_byte_level(vocab) then
            give back yes
        end
        give back no
    end

    to _tk_pieces(value, options)
        if value is "" then
            give back []
        end
        if not _tk_should_split(options) then
            give back [value]
        end
        set tk_pc_pattern to _tk_options_pattern(options)
        if tk_pc_pattern is "" then
            give back [value]
        end
        if tk_pc_pattern is DEFAULT_PATTERN or tk_pc_pattern is BASE_PATTERN then
            give back _tk_gpt2_matches(value)
        end
        give back _tk_find_matches(value, tk_pc_pattern)
    end

    to _tk_piece_symbols(piece, byte_level)
        set tk_ps_out to []
        if byte_level then
            set tk_ps_data to bytes.from_text(piece)
            set tk_ps_i to 0
            while tk_ps_i < length(tk_ps_data)
                set tk_ps_out to push(tk_ps_out, text.slice(BYTE_UNICODE, tk_ps_data[tk_ps_i], 1))
                set tk_ps_i to tk_ps_i + 1
            end
        else
            set tk_ps_i to 0
            while tk_ps_i < length(piece)
                set tk_ps_out to push(tk_ps_out, text.slice(piece, tk_ps_i, 1))
                set tk_ps_i to tk_ps_i + 1
            end
        end
        give back tk_ps_out
    end

    to _tk_merge_symbols(symbols, ranks)
        set tk_ms_current to symbols
        while length(tk_ms_current) > 1
            set tk_ms_best_rank to nothing
            set tk_ms_best_first to nothing
            set tk_ms_best_second to nothing
            set tk_ms_i to 0
            while tk_ms_i + 1 < length(tk_ms_current)
                set tk_ms_key to _tk_pair_key(tk_ms_current[tk_ms_i], tk_ms_current[tk_ms_i + 1])
                set tk_ms_rank to _tk_lookup(ranks, tk_ms_key)
                if tk_ms_rank is not nothing then
                    if tk_ms_best_rank is nothing then
                        set tk_ms_best_rank to tk_ms_rank
                        set tk_ms_best_first to tk_ms_current[tk_ms_i]
                        set tk_ms_best_second to tk_ms_current[tk_ms_i + 1]
                    else if tk_ms_rank < tk_ms_best_rank then
                        set tk_ms_best_rank to tk_ms_rank
                        set tk_ms_best_first to tk_ms_current[tk_ms_i]
                        set tk_ms_best_second to tk_ms_current[tk_ms_i + 1]
                    end
                end
                set tk_ms_i to tk_ms_i + 1
            end
            if tk_ms_best_rank is nothing then
                give back tk_ms_current
            end
            set tk_ms_merged to []
            set tk_ms_i to 0
            while tk_ms_i < length(tk_ms_current)
                set tk_ms_can_merge to no
                if tk_ms_i + 1 < length(tk_ms_current) then
                    if tk_ms_current[tk_ms_i] is tk_ms_best_first then
                        if tk_ms_current[tk_ms_i + 1] is tk_ms_best_second then
                            set tk_ms_can_merge to yes
                        end
                    end
                end
                if tk_ms_can_merge then
                    set tk_ms_merged to push(tk_ms_merged, tk_ms_best_first + tk_ms_best_second)
                    set tk_ms_i to tk_ms_i + 2
                else
                    set tk_ms_merged to push(tk_ms_merged, tk_ms_current[tk_ms_i])
                    set tk_ms_i to tk_ms_i + 1
                end
            end
            if length(tk_ms_merged) is length(tk_ms_current) then
                give back tk_ms_current
            end
            set tk_ms_current to tk_ms_merged
        end
        give back tk_ms_current
    end

    to _tk_encode_piece(piece, forward, ranks, byte_level)
        set tk_ep_symbols to _tk_merge_symbols(_tk_piece_symbols(piece, byte_level), ranks)
        set tk_ep_ids to []
        for each tk_ep_symbol in tk_ep_symbols
            set tk_ep_id to _tk_lookup(forward, tk_ep_symbol)
            if tk_ep_id is nothing then
                _tk_fail("token not in vocabulary: " + tk_ep_symbol)
            end
            set tk_ep_ids to push(tk_ep_ids, _tk_non_negative(tk_ep_id, "vocabulary id"))
        end
        give back tk_ep_ids
    end

    to encode_bpe(value, vocab, merges, options)
        set tk_en_text to _tk_text(value, "encode_bpe text")
        set tk_en_forward to _tk_vocab_forward(vocab)
        set tk_en_ranks to _tk_merge_ranks(merges)
        set tk_en_byte_level to _tk_byte_level(options, vocab)
        set tk_en_pieces to _tk_pieces(tk_en_text, options)
        set tk_en_ids to []
        for each tk_en_piece in tk_en_pieces
            for each tk_en_id in _tk_encode_piece(tk_en_piece, tk_en_forward, tk_en_ranks, tk_en_byte_level)
                set tk_en_ids to push(tk_en_ids, tk_en_id)
            end
        end
        give back tk_en_ids
    end

    to _tk_token_list(tokens)
        if is_list(tokens) then
            give back tokens
        end
        if is_text(tokens) then
            give back [tokens]
        end
        _tk_fail("tokens must be a list or text")
        give back []
    end

    to _tk_utf8_bytes_text(data, start, count)
        set tk_ubt_out to []
        set tk_ubt_i to start
        while tk_ubt_i < start + count
            append("tk_ubt_out", data[tk_ubt_i])
            set tk_ubt_i to tk_ubt_i + 1
        end
        give back bytes.text(tk_ubt_out)
    end

    to _tk_utf8_lossy(data)
        set tk_ul_fast to might fail bytes.text(data)
        if tk_ul_fast is not nothing then
            give back tk_ul_fast
        end
        set tk_ul_out to ""
        set tk_ul_i to 0
        set tk_ul_len to length(data)
        while tk_ul_i < tk_ul_len
            set tk_ul_b to data[tk_ul_i]
            if tk_ul_b < 128 then
                set tk_ul_out to tk_ul_out + bytes.text([tk_ul_b])
                set tk_ul_i to tk_ul_i + 1
            else
                set tk_ul_n to 0
                if tk_ul_b >= 194 and tk_ul_b <= 223 then
                    set tk_ul_n to 2
                else if tk_ul_b >= 224 and tk_ul_b <= 239 then
                    set tk_ul_n to 3
                else if tk_ul_b >= 240 and tk_ul_b <= 244 then
                    set tk_ul_n to 4
                end
                if tk_ul_n is 0 then
                    set tk_ul_out to tk_ul_out + "\uFFFD"
                    set tk_ul_i to tk_ul_i + 1
                else
                    set tk_ul_j to tk_ul_i + 1
                    set tk_ul_ok to yes
                    while tk_ul_j < tk_ul_i + tk_ul_n
                        if tk_ul_j >= tk_ul_len then
                            set tk_ul_ok to no
                            break
                        end
                        set tk_ul_c to data[tk_ul_j]
                        set tk_ul_allowed to yes
                        if tk_ul_j is tk_ul_i + 1 then
                            if tk_ul_b is 224 then
                                if tk_ul_c < 160 or tk_ul_c > 191 then
                                    set tk_ul_allowed to no
                                end
                            else if tk_ul_b is 237 then
                                if tk_ul_c < 128 or tk_ul_c > 159 then
                                    set tk_ul_allowed to no
                                end
                            else if tk_ul_b is 240 then
                                if tk_ul_c < 144 or tk_ul_c > 191 then
                                    set tk_ul_allowed to no
                                end
                            else if tk_ul_b is 244 then
                                if tk_ul_c < 128 or tk_ul_c > 143 then
                                    set tk_ul_allowed to no
                                end
                            else
                                if tk_ul_c < 128 or tk_ul_c > 191 then
                                    set tk_ul_allowed to no
                                end
                            end
                        else
                            if tk_ul_c < 128 or tk_ul_c > 191 then
                                set tk_ul_allowed to no
                            end
                        end
                        if tk_ul_allowed is no then
                            set tk_ul_ok to no
                            break
                        end
                        set tk_ul_j to tk_ul_j + 1
                    end
                    if tk_ul_ok is yes then
                        set tk_ul_out to tk_ul_out + _tk_utf8_bytes_text(data, tk_ul_i, tk_ul_n)
                        set tk_ul_i to tk_ul_i + tk_ul_n
                    else if tk_ul_j >= tk_ul_len then
                        set tk_ul_out to tk_ul_out + "\uFFFD"
                        set tk_ul_i to tk_ul_len
                    else
                        set tk_ul_out to tk_ul_out + "\uFFFD"
                        set tk_ul_i to tk_ul_j
                    end
                end
            end
        end
        give back tk_ul_out
    end

    to decode_bpe(tokens, vocab, options)
        set tk_de_reverse to _tk_vocab_reverse(vocab)
        set tk_de_byte_level to _tk_byte_level(options, vocab)
        set tk_de_pieces to []
        for each tk_de_token in _tk_token_list(tokens)
            set tk_de_text to nothing
            if is_number(tk_de_token) then
                set tk_de_id to _tk_non_negative(tk_de_token, "token id")
                set tk_de_text to _tk_lookup(tk_de_reverse, to_text(tk_de_id))
                if tk_de_text is nothing then
                    _tk_fail("unknown token id: " + to_text(tk_de_id))
                end
            else if is_text(tk_de_token) then
                set tk_de_text to tk_de_token
            else
                _tk_fail("token must be a number or text")
            end
            set tk_de_pieces to push(tk_de_pieces, _tk_text(tk_de_text, "token text"))
        end
        if tk_de_byte_level then
            set tk_de_bytes to []
            for each tk_de_piece in tk_de_pieces
                set tk_de_i to 0
                while tk_de_i < length(tk_de_piece)
                    set tk_de_char to text.slice(tk_de_piece, tk_de_i, 1)
                    set tk_de_byte to text.index_of(BYTE_UNICODE, tk_de_char)
                    if tk_de_byte is nothing then
                        _tk_fail("token text is not byte-level encoded: " + tk_de_piece)
                    end
                    set tk_de_bytes to push(tk_de_bytes, tk_de_byte)
                    set tk_de_i to tk_de_i + 1
                end
            end
            if length(tk_de_bytes) is 0 then
                give back ""
            end
            give back _tk_utf8_lossy(tk_de_bytes)
        end
        give back join(tk_de_pieces, "")
    end

    to count_tokens(value, vocab, merges, options)
        if is_list(value) then
            give back length(value)
        end
        give back length(encode_bpe(value, vocab, merges, options))
    end

    export all
end
