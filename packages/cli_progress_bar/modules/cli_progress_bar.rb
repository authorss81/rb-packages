// cli_progress_bar - pure Redblue deterministic progress bar, percentage,
// spinner and ETA formatting utilities.
//
// All functions are pure and deterministic: callers supply the current ratio,
// frame index or remaining seconds, and the module returns formatted text.
// No terminal I/O, time reads, or host FFI are used.
module cli_progress_bar
    constant VERSION to "0.1.0"
    constant DEFAULT_WIDTH to 20
    constant MAX_WIDTH to 10000
    constant MAX_DECIMALS to 20
    constant MAX_SPINNER_FRAMES to 10000
    constant MAX_FORMAT_VALUE to 1.0e308
    constant DEFAULT_FILL to "#"
    constant DEFAULT_EMPTY to "-"
    constant DEFAULT_HEAD to ""
    constant DEFAULT_LEFT to "["
    constant DEFAULT_RIGHT to "]"

    constant SPINNER_CLASSIC to ["|", "/", "-", "\\"]
    constant SPINNER_DOTS to ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]
    constant SPINNER_LINE to ["-", "\\", "|", "/"]
    constant SPINNER_BOUNCE to [".   ", " .  ", "  . ", "   .", "  . ", " .  "]
    constant SPINNER_ARROWS to ["←", "↖", "↑", "↗", "→", "↘", "↓", "↙"]

    to _fail(cpb_fail_reason)
        assert(no, "cli_progress_bar: " + cpb_fail_reason)
        give back nothing
    end

    to _field(cpb_field_record, cpb_field_key, cpb_field_fallback)
        if is_record(cpb_field_record) then
            if contains(keys(cpb_field_record), cpb_field_key) then
                give back collections.field(cpb_field_record, cpb_field_key)
            end
        end
        give back cpb_field_fallback
    end

    to _has_field(cpb_hf_record, cpb_hf_key)
        if not is_record(cpb_hf_record) then
            give back no
        end
        give back contains(keys(cpb_hf_record), cpb_hf_key)
    end

    to _is_finite_number(cpb_fn_value)
        if not is_number(cpb_fn_value) then
            give back no
        end
        if cpb_fn_value is not cpb_fn_value then
            give back no
        end
        if cpb_fn_value - cpb_fn_value is not 0 then
            give back no
        end
        give back yes
    end

    to _require_number(cpb_rn_value, cpb_rn_label)
        if not is_number(cpb_rn_value) then
            _fail(cpb_rn_label + " must be a number")
        end
        if not _is_finite_number(cpb_rn_value) then
            _fail(cpb_rn_label + " must be a finite number")
        end
        give back cpb_rn_value
    end

    to _require_text(cpb_rt_value, cpb_rt_label)
        if not is_text(cpb_rt_value) then
            _fail(cpb_rt_label + " must be text")
        end
        give back cpb_rt_value
    end

    to _require_bool(cpb_rb_value, cpb_rb_label)
        if cpb_rb_value is yes or cpb_rb_value is no then
            give back cpb_rb_value
        end
        _fail(cpb_rb_label + " must be yes or no")
        give back no
    end

    to _require_int(cpb_ri_value, cpb_ri_label)
        set cpb_ri_n to _require_number(cpb_ri_value, cpb_ri_label)
        if cpb_ri_n is not math.floor(cpb_ri_n) then
            _fail(cpb_ri_label + " must be a whole number")
        end
        give back cpb_ri_n
    end

    to _require_options(cpb_ro_value)
        if cpb_ro_value is nothing then
            give back nothing
        end
        if is_record(cpb_ro_value) then
            give back cpb_ro_value
        end
        _fail("options must be a record or nothing")
        give back nothing
    end

    to _require_decimals(cpb_rd_value, cpb_rd_label)
        set cpb_rd_n to _require_int(cpb_rd_value, cpb_rd_label)
        if cpb_rd_n < 0 then
            _fail("decimals must not be negative")
        end
        if cpb_rd_n > MAX_DECIMALS then
            _fail("decimals must be at most " + to_text(MAX_DECIMALS))
        end
        give back cpb_rd_n
    end

    to _require_width(cpb_rw_value)
        set cpb_rw_n to _require_int(cpb_rw_value, "width")
        if cpb_rw_n < 1 then
            _fail("width must be at least 1")
        end
        if cpb_rw_n > MAX_WIDTH then
            _fail("width must be at most " + to_text(MAX_WIDTH))
        end
        give back cpb_rw_n
    end

    to _option_int(cpb_oi_options, cpb_oi_key, cpb_oi_fallback)
        if not _has_field(cpb_oi_options, cpb_oi_key) then
            give back cpb_oi_fallback
        end
        give back _require_int(_field(cpb_oi_options, cpb_oi_key, cpb_oi_fallback), cpb_oi_key)
    end

    to _option_text(cpb_ot_options, cpb_ot_key, cpb_ot_fallback)
        if not _has_field(cpb_ot_options, cpb_ot_key) then
            give back cpb_ot_fallback
        end
        give back _require_text(_field(cpb_ot_options, cpb_ot_key, cpb_ot_fallback), cpb_ot_key)
    end

    to _option_bool(cpb_ob_options, cpb_ob_key, cpb_ob_fallback)
        if not _has_field(cpb_ob_options, cpb_ob_key) then
            give back cpb_ob_fallback
        end
        give back _require_bool(_field(cpb_ob_options, cpb_ob_key, cpb_ob_fallback), cpb_ob_key)
    end

    to _pow10(cpb_p10_count)
        set cpb_p10_result to 1
        set cpb_p10_index to 0
        while cpb_p10_index < cpb_p10_count
            set cpb_p10_result to cpb_p10_result * 10
            set cpb_p10_index to cpb_p10_index + 1
        end
        give back cpb_p10_result
    end

    to _pad_left(cpb_pl_text, cpb_pl_width, cpb_pl_pad)
        set cpb_pl_out to _require_text(cpb_pl_text, "text")
        set cpb_pl_target to _require_int(cpb_pl_width, "width")
        set cpb_pl_pad_char to _require_text(cpb_pl_pad, "pad_char")
        if length(cpb_pl_pad_char) is not 1 then
            _fail("pad_char must be a single character")
        end
        while length(cpb_pl_out) < cpb_pl_target
            set cpb_pl_out to cpb_pl_pad_char + cpb_pl_out
        end
        give back cpb_pl_out
    end

    to _repeat_text(cpb_rep_text, cpb_rep_count)
        set cpb_rep_chunk to _require_text(cpb_rep_text, "text")
        set cpb_rep_total to _require_int(cpb_rep_count, "count")
        if cpb_rep_total < 0 then
            _fail("count must not be negative")
        end
        set cpb_rep_out to ""
        set cpb_rep_index to 0
        while cpb_rep_index < cpb_rep_total
            set cpb_rep_out to cpb_rep_out + cpb_rep_chunk
            set cpb_rep_index to cpb_rep_index + 1
        end
        give back cpb_rep_out
    end

    to _char_code(cpb_cc_character)
        set cpb_cc_bytes to bytes_from_text(cpb_cc_character)
        if length(cpb_cc_bytes) is 1 then
            give back cpb_cc_bytes[0]
        end
        if length(cpb_cc_bytes) is 2 then
            give back (cpb_cc_bytes[0] - 192) * 64 + (cpb_cc_bytes[1] - 128)
        end
        if length(cpb_cc_bytes) is 3 then
            give back (cpb_cc_bytes[0] - 224) * 4096 + (cpb_cc_bytes[1] - 128) * 64 + (cpb_cc_bytes[2] - 128)
        end
        if length(cpb_cc_bytes) is 4 then
            give back (cpb_cc_bytes[0] - 240) * 262144 + (cpb_cc_bytes[1] - 128) * 4096 + (cpb_cc_bytes[2] - 128) * 64 + (cpb_cc_bytes[3] - 128)
        end
        give back -1
    end

    to _is_format_control(cpb_fc_code)
        if cpb_fc_code is 1564 then
            give back yes
        end
        if cpb_fc_code is 173 or cpb_fc_code is 847 then
            give back yes
        end
        if cpb_fc_code is 4447 then
            give back yes
        end
        if cpb_fc_code >= 8203 and cpb_fc_code <= 8207 then
            give back yes
        end
        if cpb_fc_code >= 8234 and cpb_fc_code <= 8238 then
            give back yes
        end
        if cpb_fc_code >= 8288 and cpb_fc_code <= 8292 then
            give back yes
        end
        if cpb_fc_code >= 8294 and cpb_fc_code <= 8297 then
            give back yes
        end
        if cpb_fc_code is 65279 then
            give back yes
        end
        give back no
    end

    to _has_forbidden_control(cpb_hfc_value, cpb_hfc_allow_esc)
        set cpb_hfc_text to _require_text(cpb_hfc_value, "text")
        set cpb_hfc_index to 0
        while cpb_hfc_index < length(cpb_hfc_text)
            set cpb_hfc_char to text.slice(cpb_hfc_text, cpb_hfc_index, 1)
            set cpb_hfc_code to _char_code(cpb_hfc_char)
            if cpb_hfc_code < 32 and cpb_hfc_code is not 27 then
                give back yes
            end
            if cpb_hfc_code is 27 and not cpb_hfc_allow_esc then
                give back yes
            end
            if cpb_hfc_code is 127 or cpb_hfc_code >= 128 and cpb_hfc_code < 160 then
                give back yes
            end
            if cpb_hfc_code is 8232 or cpb_hfc_code is 8233 then
                give back yes
            end
            if _is_format_control(cpb_hfc_code) then
                give back yes
            end
            set cpb_hfc_index to cpb_hfc_index + 1
        end
        give back no
    end

    to _reject_controls(cpb_rc_value, cpb_rc_label)
        set cpb_rc_text to _require_text(cpb_rc_value, cpb_rc_label)
        if _has_forbidden_control(cpb_rc_text, no) then
            _fail(cpb_rc_label + " must not contain line breaks or control characters")
        end
        give back cpb_rc_text
    end

    to _reject_decoration(cpb_rdc_value, cpb_rdc_label)
        set cpb_rdc_text to _require_text(cpb_rdc_value, cpb_rdc_label)
        if _has_forbidden_control(cpb_rdc_text, yes) then
            _fail(cpb_rdc_label + " must not contain line breaks or control characters")
        end
        give back cpb_rdc_text
    end

    to _increment_digits(cpb_id_text)
        set cpb_id_out to cpb_id_text
        set cpb_id_index to length(cpb_id_out) - 1
        set cpb_id_carry to 1
        while cpb_id_index >= 0 and cpb_id_carry is 1
            set cpb_id_digit to _char_code(text.slice(cpb_id_out, cpb_id_index, 1)) - 48 + cpb_id_carry
            if cpb_id_digit >= 10 then
                set cpb_id_digit to cpb_id_digit - 10
                set cpb_id_carry to 1
            else
                set cpb_id_carry to 0
            end
            set cpb_id_out to text.slice(cpb_id_out, 0, cpb_id_index) + to_text(cpb_id_digit) + text.slice(cpb_id_out, cpb_id_index + 1, length(cpb_id_out) - cpb_id_index - 1)
            set cpb_id_index to cpb_id_index - 1
        end
        if cpb_id_carry is 1 then
            set cpb_id_out to "1" + cpb_id_out
        end
        give back cpb_id_out
    end

    to _digits_are_zero(cpb_dz_text)
        set cpb_dz_index to 0
        while cpb_dz_index < length(cpb_dz_text)
            if text.slice(cpb_dz_text, cpb_dz_index, 1) is not "0" then
                give back no
            end
            set cpb_dz_index to cpb_dz_index + 1
        end
        give back yes
    end

    to _round_half(cpb_rh_value)
        set cpb_rh_n to _require_number(cpb_rh_value, "value")
        give back to_number(_format_fixed(cpb_rh_n, 0))
    end

    to _format_fixed(cpb_ff_value, cpb_ff_decimals)
        set cpb_ff_n to _require_number(cpb_ff_value, "value")
        set cpb_ff_places to _require_decimals(cpb_ff_decimals, "decimals")
        set cpb_ff_sign to ""
        set cpb_ff_abs to cpb_ff_n
        if cpb_ff_abs < 0 then
            set cpb_ff_sign to "-"
            set cpb_ff_abs to 0 - cpb_ff_abs
        end
        set cpb_ff_factor to _pow10(cpb_ff_places)
        if cpb_ff_abs > MAX_FORMAT_VALUE / cpb_ff_factor then
            _fail("value is too large to format")
        end

        set cpb_ff_text to to_text(cpb_ff_abs)
        set cpb_ff_dot to text.index_of(cpb_ff_text, ".")
        set cpb_ff_int to cpb_ff_text
        set cpb_ff_frac to ""
        if cpb_ff_dot is not nothing then
            set cpb_ff_int to text.slice(cpb_ff_text, 0, cpb_ff_dot)
            set cpb_ff_frac to text.slice(cpb_ff_text, cpb_ff_dot + 1, length(cpb_ff_text) - cpb_ff_dot - 1)
        end

        set cpb_ff_kept to ""
        set cpb_ff_index to 0
        while cpb_ff_index < cpb_ff_places
            if cpb_ff_index < length(cpb_ff_frac) then
                set cpb_ff_kept to cpb_ff_kept + text.slice(cpb_ff_frac, cpb_ff_index, 1)
            else
                set cpb_ff_kept to cpb_ff_kept + "0"
            end
            set cpb_ff_index to cpb_ff_index + 1
        end

        set cpb_ff_round_digit to 0
        if cpb_ff_places < length(cpb_ff_frac) then
            set cpb_ff_round_digit to _char_code(text.slice(cpb_ff_frac, cpb_ff_places, 1)) - 48
        end

        set cpb_ff_combined to cpb_ff_int + cpb_ff_kept
        if cpb_ff_round_digit >= 5 then
            set cpb_ff_combined to _increment_digits(cpb_ff_combined)
        end

        set cpb_ff_out_int to cpb_ff_combined
        set cpb_ff_out_frac to ""
        if cpb_ff_places > 0 then
            if length(cpb_ff_combined) <= cpb_ff_places then
                set cpb_ff_out_frac to _pad_left(cpb_ff_combined, cpb_ff_places, "0")
                set cpb_ff_out_int to "0"
            else
                set cpb_ff_out_int to text.slice(cpb_ff_combined, 0, length(cpb_ff_combined) - cpb_ff_places)
                set cpb_ff_out_frac to text.slice(cpb_ff_combined, length(cpb_ff_combined) - cpb_ff_places, cpb_ff_places)
            end
        end

        if cpb_ff_sign is "-" and _digits_are_zero(cpb_ff_out_int) and _digits_are_zero(cpb_ff_out_frac) then
            set cpb_ff_sign to ""
        end

        if cpb_ff_places is 0 then
            give back cpb_ff_sign + cpb_ff_out_int
        end
        give back cpb_ff_sign + cpb_ff_out_int + "." + cpb_ff_out_frac
    end

    to version()
        give back VERSION
    end

    to clamp_ratio(cpb_cr_value)
        set cpb_cr_n to _require_number(cpb_cr_value, "ratio")
        if cpb_cr_n < 0 then
            give back 0.0
        end
        if cpb_cr_n > 1 then
            give back 1.0
        end
        give back cpb_cr_n + 0.0
    end

    to format_percent(cpb_fp_value, cpb_fp_options)
        _require_options(cpb_fp_options)
        set cpb_fp_n to _require_number(cpb_fp_value, "value")
        set cpb_fp_decimals to _require_decimals(_option_int(cpb_fp_options, "decimals", 0), "decimals")
        set cpb_fp_clamp to _option_bool(cpb_fp_options, "clamp", no)
        set cpb_fp_ratio_mode to _option_bool(cpb_fp_options, "ratio", no)
        set cpb_fp_percent to cpb_fp_n
        if cpb_fp_ratio_mode then
            set cpb_fp_abs to cpb_fp_n
            if cpb_fp_abs < 0 then
                set cpb_fp_abs to 0 - cpb_fp_abs
            end
            if cpb_fp_abs > MAX_FORMAT_VALUE / 100 then
                _fail("value is too large to format")
            end
            set cpb_fp_percent to cpb_fp_n * 100
        end
        if cpb_fp_clamp then
            if cpb_fp_percent < 0 then
                set cpb_fp_percent to 0
            end
            if cpb_fp_percent > 100 then
                set cpb_fp_percent to 100
            end
        end
        give back _format_fixed(cpb_fp_percent, cpb_fp_decimals) + "%"
    end

    to _is_zero_width_code(cpb_zw_code)
        if cpb_zw_code is 173 or cpb_zw_code is 847 then
            give back yes
        end
        if cpb_zw_code is 4447 then
            give back yes
        end
        if cpb_zw_code >= 768 and cpb_zw_code <= 879 then
            give back yes
        end
        if cpb_zw_code >= 1155 and cpb_zw_code <= 1161 then
            give back yes
        end
        if cpb_zw_code >= 1425 and cpb_zw_code <= 1469 then
            give back yes
        end
        if cpb_zw_code >= 1536 and cpb_zw_code <= 1541 then
            give back yes
        end
        if cpb_zw_code >= 1552 and cpb_zw_code <= 1562 then
            give back yes
        end
        if cpb_zw_code >= 1611 and cpb_zw_code <= 1631 then
            give back yes
        end
        if cpb_zw_code >= 1750 and cpb_zw_code <= 1764 then
            give back yes
        end
        if cpb_zw_code >= 1840 and cpb_zw_code <= 1866 then
            give back yes
        end
        if cpb_zw_code >= 1958 and cpb_zw_code <= 1968 then
            give back yes
        end
        if cpb_zw_code >= 2027 and cpb_zw_code <= 2035 then
            give back yes
        end
        if cpb_zw_code >= 2070 and cpb_zw_code <= 2093 then
            give back yes
        end
        if cpb_zw_code >= 2250 and cpb_zw_code <= 2306 then
            give back yes
        end
        if cpb_zw_code >= 8203 and cpb_zw_code <= 8207 then
            give back yes
        end
        if cpb_zw_code >= 8234 and cpb_zw_code <= 8238 then
            give back yes
        end
        if cpb_zw_code >= 8288 and cpb_zw_code <= 8303 then
            give back yes
        end
        if cpb_zw_code >= 65024 and cpb_zw_code <= 65039 then
            give back yes
        end
        if cpb_zw_code is 65279 then
            give back yes
        end
        if cpb_zw_code >= 917760 and cpb_zw_code <= 917999 then
            give back yes
        end
        give back no
    end

    to _is_wide_code(cpb_wc_code)
        if cpb_wc_code >= 4352 and cpb_wc_code <= 4447 then
            give back yes
        end
        if cpb_wc_code >= 8986 and cpb_wc_code <= 8987 then
            give back yes
        end
        if cpb_wc_code >= 9001 and cpb_wc_code <= 9002 then
            give back yes
        end
        if cpb_wc_code >= 9193 and cpb_wc_code <= 9196 then
            give back yes
        end
        if cpb_wc_code is 9200 or cpb_wc_code is 9203 then
            give back yes
        end
        if cpb_wc_code >= 9725 and cpb_wc_code <= 9726 then
            give back yes
        end
        if cpb_wc_code >= 9748 and cpb_wc_code <= 9749 then
            give back yes
        end
        if cpb_wc_code >= 9776 and cpb_wc_code <= 9783 then
            give back yes
        end
        if cpb_wc_code >= 9800 and cpb_wc_code <= 9811 then
            give back yes
        end
        if cpb_wc_code is 9855 or cpb_wc_code is 9875 or cpb_wc_code is 9889 then
            give back yes
        end
        if cpb_wc_code >= 9866 and cpb_wc_code <= 9871 then
            give back yes
        end
        if cpb_wc_code >= 9898 and cpb_wc_code <= 9899 then
            give back yes
        end
        if cpb_wc_code >= 9917 and cpb_wc_code <= 9918 then
            give back yes
        end
        if cpb_wc_code >= 9924 and cpb_wc_code <= 9925 then
            give back yes
        end
        if cpb_wc_code is 9934 or cpb_wc_code is 9940 then
            give back yes
        end
        if cpb_wc_code is 9962 then
            give back yes
        end
        if cpb_wc_code >= 9970 and cpb_wc_code <= 9971 then
            give back yes
        end
        if cpb_wc_code is 9973 or cpb_wc_code is 9978 or cpb_wc_code is 9981 then
            give back yes
        end
        if cpb_wc_code is 9989 then
            give back yes
        end
        if cpb_wc_code >= 9994 and cpb_wc_code <= 9995 then
            give back yes
        end
        if cpb_wc_code is 10024 or cpb_wc_code is 10060 or cpb_wc_code is 10062 then
            give back yes
        end
        if cpb_wc_code >= 10067 and cpb_wc_code <= 10069 then
            give back yes
        end
        if cpb_wc_code is 10071 then
            give back yes
        end
        if cpb_wc_code >= 10133 and cpb_wc_code <= 10135 then
            give back yes
        end
        if cpb_wc_code is 10160 or cpb_wc_code is 10175 then
            give back yes
        end
        if cpb_wc_code >= 11035 and cpb_wc_code <= 11036 then
            give back yes
        end
        if cpb_wc_code is 11088 or cpb_wc_code is 11093 then
            give back yes
        end
        if cpb_wc_code >= 11904 and cpb_wc_code <= 42182 then
            give back yes
        end
        if cpb_wc_code >= 43360 and cpb_wc_code <= 43388 then
            give back yes
        end
        if cpb_wc_code >= 44032 and cpb_wc_code <= 55203 then
            give back yes
        end
        if cpb_wc_code >= 63744 and cpb_wc_code <= 64255 then
            give back yes
        end
        if cpb_wc_code >= 65040 and cpb_wc_code <= 65049 then
            give back yes
        end
        if cpb_wc_code >= 65072 and cpb_wc_code <= 65131 then
            give back yes
        end
        if cpb_wc_code >= 65281 and cpb_wc_code <= 65376 then
            give back yes
        end
        if cpb_wc_code >= 65504 and cpb_wc_code <= 65510 then
            give back yes
        end
        if cpb_wc_code >= 94176 and cpb_wc_code <= 94193 then
            give back yes
        end
        if cpb_wc_code >= 94208 and cpb_wc_code <= 101589 then
            give back yes
        end
        if cpb_wc_code >= 101631 and cpb_wc_code <= 101640 then
            give back yes
        end
        if cpb_wc_code >= 110576 and cpb_wc_code <= 110951 then
            give back yes
        end
        if cpb_wc_code >= 110960 and cpb_wc_code <= 111355 then
            give back yes
        end
        if cpb_wc_code >= 119552 and cpb_wc_code <= 119670 then
            give back yes
        end
        if cpb_wc_code >= 126980 and cpb_wc_code <= 129784 then
            give back yes
        end
        if cpb_wc_code >= 131072 and cpb_wc_code <= 262141 then
            give back yes
        end
        give back no
    end

    to _glyph_width(cpb_gw_glyph)
        set cpb_gw_code to _char_code(cpb_gw_glyph)
        if cpb_gw_code < 0 then
            give back 1
        end
        if cpb_gw_code < 32 or cpb_gw_code >= 127 and cpb_gw_code < 160 then
            give back 0
        end
        if _is_zero_width_code(cpb_gw_code) then
            give back 0
        end
        if _is_wide_code(cpb_gw_code) then
            give back 2
        end
        give back 1
    end

    to render_bar(cpb_rb_progress, cpb_rb_options)
        _require_options(cpb_rb_options)
        set cpb_rb_p to _require_number(cpb_rb_progress, "progress")
        set cpb_rb_width to _require_width(_option_int(cpb_rb_options, "width", DEFAULT_WIDTH))
        set cpb_rb_fill to _option_text(cpb_rb_options, "fill", DEFAULT_FILL)
        set cpb_rb_empty to _option_text(cpb_rb_options, "empty", DEFAULT_EMPTY)
        set cpb_rb_head to _option_text(cpb_rb_options, "head", DEFAULT_HEAD)
        set cpb_rb_left to _option_text(cpb_rb_options, "left", DEFAULT_LEFT)
        set cpb_rb_right to _option_text(cpb_rb_options, "right", DEFAULT_RIGHT)
        set cpb_rb_ratio_mode to _option_bool(cpb_rb_options, "ratio", yes)

        if length(cpb_rb_fill) is not 1 then
            _fail("fill must be a single character")
        end
        if length(cpb_rb_empty) is not 1 then
            _fail("empty must be a single character")
        end
        if cpb_rb_head is not "" and length(cpb_rb_head) is not 1 then
            _fail("head must be empty or a single character")
        end
        _reject_controls(cpb_rb_fill, "fill")
        _reject_controls(cpb_rb_empty, "empty")
        _reject_controls(cpb_rb_head, "head")
        _reject_decoration(cpb_rb_left, "left")
        _reject_decoration(cpb_rb_right, "right")

        set cpb_rb_fill_width to _glyph_width(cpb_rb_fill)
        set cpb_rb_empty_width to _glyph_width(cpb_rb_empty)
        set cpb_rb_head_width to 0
        if cpb_rb_head is not "" then
            set cpb_rb_head_width to _glyph_width(cpb_rb_head)
        end
        if cpb_rb_fill_width < 1 then
            _fail("fill must occupy at least one terminal column")
        end
        if cpb_rb_empty_width < 1 then
            _fail("empty must occupy at least one terminal column")
        end
        if cpb_rb_head is not "" and cpb_rb_head_width < 1 then
            _fail("head must occupy at least one terminal column")
        end

        set cpb_rb_ratio to cpb_rb_p
        if not cpb_rb_ratio_mode then
            set cpb_rb_ratio to cpb_rb_p / 100
        end
        set cpb_rb_ratio to clamp_ratio(cpb_rb_ratio)

        set cpb_rb_filled to math.floor(cpb_rb_ratio * cpb_rb_width + 0.000000001)
        if cpb_rb_filled > cpb_rb_width then
            set cpb_rb_filled to cpb_rb_width
        end
        if cpb_rb_filled < 0 then
            set cpb_rb_filled to 0
        end
        if cpb_rb_ratio > 0 and cpb_rb_filled is 0 then
            set cpb_rb_filled to 1
        end
        if cpb_rb_ratio < 1 and cpb_rb_filled >= cpb_rb_width then
            set cpb_rb_filled to cpb_rb_width - 1
        end
        if cpb_rb_filled < 0 then
            set cpb_rb_filled to 0
        end
        if cpb_rb_width is 1 and cpb_rb_ratio > 0 then
            set cpb_rb_filled to 1
        end

        set cpb_rb_head_text to ""
        set cpb_rb_fill_cols to cpb_rb_filled
        if cpb_rb_head is not "" and cpb_rb_ratio > 0 and cpb_rb_ratio < 1 then
            set cpb_rb_fill_cols to cpb_rb_filled - cpb_rb_head_width
            if cpb_rb_fill_cols < 0 then
                set cpb_rb_fill_cols to 0
            end
            set cpb_rb_head_text to cpb_rb_head
        end

        set cpb_rb_bar to ""
        set cpb_rb_used to 0
        while cpb_rb_used + cpb_rb_fill_width <= cpb_rb_fill_cols
            set cpb_rb_bar to cpb_rb_bar + cpb_rb_fill
            set cpb_rb_used to cpb_rb_used + cpb_rb_fill_width
        end
        if cpb_rb_fill_cols > 0 and cpb_rb_used is 0 then
            set cpb_rb_bar to cpb_rb_bar + cpb_rb_fill
            set cpb_rb_used to cpb_rb_used + cpb_rb_fill_width
        end
        if cpb_rb_head_text is not "" and cpb_rb_used + cpb_rb_head_width <= cpb_rb_width then
            set cpb_rb_bar to cpb_rb_bar + cpb_rb_head_text
            set cpb_rb_used to cpb_rb_used + cpb_rb_head_width
        end
        if cpb_rb_ratio < 1 then
            while cpb_rb_used + cpb_rb_empty_width <= cpb_rb_width
                set cpb_rb_bar to cpb_rb_bar + cpb_rb_empty
                set cpb_rb_used to cpb_rb_used + cpb_rb_empty_width
            end
        end
        while cpb_rb_used < cpb_rb_width
            set cpb_rb_bar to cpb_rb_bar + " "
            set cpb_rb_used to cpb_rb_used + 1
        end
        give back cpb_rb_left + cpb_rb_bar + cpb_rb_right
    end

    to _spinner_frames(cpb_sf_name)
        set cpb_sf_name_safe to _reject_controls(cpb_sf_name, "style")
        set cpb_sf_key to text.lowercase(text.trim(cpb_sf_name_safe))
        if cpb_sf_key is "classic" or cpb_sf_key is "ascii" then
            give back SPINNER_CLASSIC
        end
        if cpb_sf_key is "dots" or cpb_sf_key is "braille" then
            give back SPINNER_DOTS
        end
        if cpb_sf_key is "line" or cpb_sf_key is "slash" then
            give back SPINNER_LINE
        end
        if cpb_sf_key is "bounce" then
            give back SPINNER_BOUNCE
        end
        if cpb_sf_key is "arrows" or cpb_sf_key is "arrow" then
            give back SPINNER_ARROWS
        end
        _fail("unknown spinner style: " + cpb_sf_name_safe)
        give back SPINNER_CLASSIC
    end

    to spinner_frame(cpb_sp_index, cpb_sp_options)
        set cpb_sp_i to _require_int(cpb_sp_index, "index")
        set cpb_sp_frames to SPINNER_CLASSIC
        if cpb_sp_options is nothing then
            set cpb_sp_frames to SPINNER_CLASSIC
        else if is_text(cpb_sp_options) then
            set cpb_sp_frames to _spinner_frames(cpb_sp_options)
        else if is_list(cpb_sp_options) then
            if length(cpb_sp_options) < 1 then
                _fail("frames must not be empty")
            end
            set cpb_sp_frames to cpb_sp_options
        else if is_record(cpb_sp_options) then
            if _has_field(cpb_sp_options, "frames") then
                set cpb_sp_custom to _field(cpb_sp_options, "frames", nothing)
                if not is_list(cpb_sp_custom) or length(cpb_sp_custom) < 1 then
                    _fail("frames must be a non-empty list")
                end
                set cpb_sp_frames to cpb_sp_custom
            else
                set cpb_sp_style to _option_text(cpb_sp_options, "style", "classic")
                set cpb_sp_frames to _spinner_frames(cpb_sp_style)
            end
        else
            _fail("options must be text, list, record, or nothing")
        end

        set cpb_sp_total to length(cpb_sp_frames)
        if cpb_sp_total > MAX_SPINNER_FRAMES then
            _fail("frames must contain at most " + to_text(MAX_SPINNER_FRAMES) + " entries")
        end
        set cpb_sp_validate_index to 0
        while cpb_sp_validate_index < cpb_sp_total
            if not is_text(cpb_sp_frames[cpb_sp_validate_index]) then
                _fail("spinner frame must be text")
            end
            _reject_controls(cpb_sp_frames[cpb_sp_validate_index], "spinner frame")
            set cpb_sp_validate_index to cpb_sp_validate_index + 1
        end

        set cpb_sp_pos to cpb_sp_i % cpb_sp_total
        if cpb_sp_pos < 0 then
            set cpb_sp_pos to cpb_sp_pos + cpb_sp_total
        end
        if cpb_sp_pos < 0 then
            set cpb_sp_pos to 0
        end
        set cpb_sp_frame to cpb_sp_frames[cpb_sp_pos]
        give back cpb_sp_frame
    end

    to eta_label(cpb_eta_seconds, cpb_eta_options)
        _require_options(cpb_eta_options)
        set cpb_eta_value to _require_number(cpb_eta_seconds, "seconds")
        if cpb_eta_value < 0 then
            _fail("seconds must not be negative")
        end
        set cpb_eta_compact to _option_bool(cpb_eta_options, "compact", no)
        set cpb_eta_unit_style to _reject_controls(_option_text(cpb_eta_options, "unit_style", "short"), "unit_style")
        set cpb_eta_unit_key to text.lowercase(text.trim(cpb_eta_unit_style))
        if cpb_eta_unit_key is not "short" and cpb_eta_unit_key is not "long" then
            _fail("unit_style must be short or long")
        end

        set cpb_eta_total to _round_half(cpb_eta_value)
        set cpb_eta_hours to math.floor(cpb_eta_total / 3600)
        set cpb_eta_rem to cpb_eta_total - (cpb_eta_hours * 3600)
        set cpb_eta_minutes to math.floor(cpb_eta_rem / 60)
        set cpb_eta_secs to cpb_eta_rem - (cpb_eta_minutes * 60)

        if cpb_eta_compact then
            if cpb_eta_hours > 0 then
                give back to_text(cpb_eta_hours) + ":" + _pad_left(to_text(cpb_eta_minutes), 2, "0") + ":" + _pad_left(to_text(cpb_eta_secs), 2, "0")
            end
            give back to_text(cpb_eta_minutes) + ":" + _pad_left(to_text(cpb_eta_secs), 2, "0")
        end

        if cpb_eta_unit_key is "short" then
            if cpb_eta_hours > 0 then
                give back to_text(cpb_eta_hours) + "h " + to_text(cpb_eta_minutes) + "m " + to_text(cpb_eta_secs) + "s"
            end
            if cpb_eta_minutes > 0 then
                give back to_text(cpb_eta_minutes) + "m " + to_text(cpb_eta_secs) + "s"
            end
            give back to_text(cpb_eta_secs) + "s"
        end

        if cpb_eta_unit_key is "long" then
            set cpb_eta_hour_unit to "hours"
            if cpb_eta_hours is 1 then
                set cpb_eta_hour_unit to "hour"
            end
            set cpb_eta_minute_unit to "minutes"
            if cpb_eta_minutes is 1 then
                set cpb_eta_minute_unit to "minute"
            end
            set cpb_eta_second_unit to "seconds"
            if cpb_eta_secs is 1 then
                set cpb_eta_second_unit to "second"
            end
            if cpb_eta_hours > 0 then
                give back to_text(cpb_eta_hours) + " " + cpb_eta_hour_unit + " " + to_text(cpb_eta_minutes) + " " + cpb_eta_minute_unit + " " + to_text(cpb_eta_secs) + " " + cpb_eta_second_unit
            end
            if cpb_eta_minutes > 0 then
                give back to_text(cpb_eta_minutes) + " " + cpb_eta_minute_unit + " " + to_text(cpb_eta_secs) + " " + cpb_eta_second_unit
            end
            give back to_text(cpb_eta_secs) + " " + cpb_eta_second_unit
        end

        _fail("unit_style must be short or long")
        give back ""
    end

    to format_progress(cpb_fp2_current, cpb_fp2_total, cpb_fp2_options)
        _require_options(cpb_fp2_options)
        set cpb_fp2_cur to _require_int(cpb_fp2_current, "current")
        set cpb_fp2_tot to _require_int(cpb_fp2_total, "total")
        if cpb_fp2_tot <= 0 then
            _fail("total must be greater than 0")
        end
        set cpb_fp2_ratio to cpb_fp2_cur / cpb_fp2_tot
        set cpb_fp2_clamped to clamp_ratio(cpb_fp2_ratio)
        set cpb_fp2_width to _require_width(_option_int(cpb_fp2_options, "width", DEFAULT_WIDTH))
        set cpb_fp2_percent_decimals to _require_decimals(_option_int(cpb_fp2_options, "decimals", 0), "decimals")
        set cpb_fp2_show_counts to _option_bool(cpb_fp2_options, "show_counts", yes)
        set cpb_fp2_show_percent to _option_bool(cpb_fp2_options, "show_percent", yes)
        set cpb_fp2_label to _reject_controls(_option_text(cpb_fp2_options, "label", ""), "label")

        set cpb_fp2_bar to render_bar(cpb_fp2_clamped, {width: cpb_fp2_width, ratio: yes})
        set cpb_fp2_custom_bar to no
        if _has_field(cpb_fp2_options, "fill") then
            set cpb_fp2_custom_bar to yes
        end
        if _has_field(cpb_fp2_options, "empty") then
            set cpb_fp2_custom_bar to yes
        end
        if _has_field(cpb_fp2_options, "head") then
            set cpb_fp2_custom_bar to yes
        end
        if _has_field(cpb_fp2_options, "left") then
            set cpb_fp2_custom_bar to yes
        end
        if _has_field(cpb_fp2_options, "right") then
            set cpb_fp2_custom_bar to yes
        end
        if cpb_fp2_custom_bar then
            set cpb_fp2_bar to render_bar(cpb_fp2_clamped, {
                width: cpb_fp2_width,
                ratio: yes,
                fill: _option_text(cpb_fp2_options, "fill", DEFAULT_FILL),
                empty: _option_text(cpb_fp2_options, "empty", DEFAULT_EMPTY),
                head: _option_text(cpb_fp2_options, "head", DEFAULT_HEAD),
                left: _option_text(cpb_fp2_options, "left", DEFAULT_LEFT),
                right: _option_text(cpb_fp2_options, "right", DEFAULT_RIGHT)
            })
        end

        set cpb_fp2_parts to []
        if cpb_fp2_label is not "" then
            set cpb_fp2_parts to push(cpb_fp2_parts, cpb_fp2_label)
        end
        set cpb_fp2_parts to push(cpb_fp2_parts, cpb_fp2_bar)
        if cpb_fp2_show_percent then
            set cpb_fp2_parts to push(cpb_fp2_parts, format_percent(cpb_fp2_clamped, {ratio: yes, decimals: cpb_fp2_percent_decimals, clamp: yes}))
        end
        if cpb_fp2_show_counts then
            set cpb_fp2_parts to push(cpb_fp2_parts, to_text(math.floor(cpb_fp2_cur)) + "/" + to_text(math.floor(cpb_fp2_tot)))
        end

        set cpb_fp2_out to ""
        set cpb_fp2_index to 0
        while cpb_fp2_index < length(cpb_fp2_parts)
            if cpb_fp2_index > 0 then
                set cpb_fp2_out to cpb_fp2_out + " "
            end
            set cpb_fp2_out to cpb_fp2_out + cpb_fp2_parts[cpb_fp2_index]
            set cpb_fp2_index to cpb_fp2_index + 1
        end
        give back cpb_fp2_out
    end
end
