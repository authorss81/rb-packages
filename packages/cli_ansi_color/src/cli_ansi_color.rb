// cli_ansi_color - pure Redblue ANSI terminal colour styling and stripping.
//
// The module emits standard ECMA-48 SGR escape sequences, always resets the
// style after coloured text, converts #rgb/#rrggbb colours to truecolor SGR
// prefixes, removes ANSI/VT escape sequences for plain-text measurement, and
// reports whether a terminal is expected to support colour. No host FFI,
// dependencies or bytecode shims are used.
module cli_ansi_color
    constant ESC to "\u001b"
    constant BEL to "\u0007"
    constant C1_CSI to "\u009b"
    constant C1_ST to "\u009c"
    constant RESET to "\u001b[0m"
    constant CSI_FINAL to "@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    constant INTERMEDIATES to " !\"#$%&'()*+,-./"
    constant HEX_DIGITS to "0123456789abcdef"

    constant NAMED_COLORS to {
        black: 30,
        red: 31,
        green: 32,
        yellow: 33,
        blue: 34,
        magenta: 35,
        purple: 35,
        cyan: 36,
        aqua: 36,
        white: 37,
        default: 39,
        gray: 90,
        grey: 90,
        bright_black: 90,
        bright_red: 91,
        bright_green: 92,
        bright_yellow: 93,
        bright_blue: 94,
        bright_magenta: 95,
        bright_purple: 95,
        bright_cyan: 96,
        bright_white: 97
    }

    to _fail(cfc_fail_reason)
        assert(no, "cli_ansi_color: " + cfc_fail_reason)
        give back nothing
    end

    to _field(cfc_field_record, cfc_field_key, cfc_field_fallback)
        if is_record(cfc_field_record) then
            if contains(keys(cfc_field_record), cfc_field_key) then
                give back collections.field(cfc_field_record, cfc_field_key)
            end
        end
        give back cfc_field_fallback
    end

    to _has_field(cfc_hf_record, cfc_hf_key)
        if not is_record(cfc_hf_record) then
            give back no
        end
        give back contains(keys(cfc_hf_record), cfc_hf_key)
    end

    to _is_yes(cfc_iy_value)
        if cfc_iy_value is yes then
            give back yes
        end
        if is_text(cfc_iy_value) then
            set cfc_iy_word to text.lowercase(text.trim(cfc_iy_value))
            if cfc_iy_word is "yes" or cfc_iy_word is "true" or cfc_iy_word is "1" or cfc_iy_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _is_off_switch(cfc_ios_value)
        if cfc_ios_value is no then
            give back yes
        end
        if is_text(cfc_ios_value) then
            set cfc_ios_word to text.lowercase(text.trim(cfc_ios_value))
            if cfc_ios_word is "0" or cfc_ios_word is "false" or cfc_ios_word is "off" or cfc_ios_word is "no" then
                give back yes
            end
        end
        give back no
    end

    to _require_text(cfc_rt_value, cfc_rt_label)
        if not is_text(cfc_rt_value) then
            _fail(cfc_rt_label + " must be text")
        end
        give back cfc_rt_value
    end

    to _channel(cfc_ch_value, cfc_ch_label)
        if not is_number(cfc_ch_value) then
            _fail(cfc_ch_label + " must be a number")
        end
        if cfc_ch_value is not math.floor(cfc_ch_value) then
            _fail(cfc_ch_label + " must be a whole number")
        end
        if cfc_ch_value < 0 or cfc_ch_value > 255 then
            _fail(cfc_ch_label + " must be between 0 and 255")
        end
        give back cfc_ch_value
    end

    to _normalize_color(cfc_nc_value)
        set cfc_nc_name to text.lowercase(text.trim(cfc_nc_value))
        set cfc_nc_name to text.replace(cfc_nc_name, " ", "_")
        set cfc_nc_name to text.replace(cfc_nc_name, "-", "_")
        give back cfc_nc_name
    end

    to _named_code(cfc_nd_name)
        if contains(keys(NAMED_COLORS), cfc_nd_name) then
            give back collections.field(NAMED_COLORS, cfc_nd_name)
        end
        give back nothing
    end

    to _hex_digit(cfc_hd_character)
        give back text.index_of(HEX_DIGITS, text.lowercase(cfc_hd_character))
    end

    to _hex_rgb(cfc_hr_value)
        set cfc_hr_text to text.lowercase(text.trim(_require_text(cfc_hr_value, "hex color")))
        if starts_with(cfc_hr_text, "#") then
            set cfc_hr_text to text.slice(cfc_hr_text, 1, length(cfc_hr_text) - 1)
        else if starts_with(cfc_hr_text, "0x") then
            set cfc_hr_text to text.slice(cfc_hr_text, 2, length(cfc_hr_text) - 2)
        end
        if length(cfc_hr_text) is not 3 and length(cfc_hr_text) is not 6 then
            _fail("hex color must have 3 or 6 hexadecimal digits")
        end
        set cfc_hr_digits to []
        set cfc_hr_index to 0
        while cfc_hr_index < length(cfc_hr_text)
            set cfc_hr_digit to _hex_digit(text.slice(cfc_hr_text, cfc_hr_index, 1))
            if cfc_hr_digit is nothing then
                _fail("hex color contains a non-hexadecimal digit")
            end
            set cfc_hr_digits to push(cfc_hr_digits, cfc_hr_digit)
            set cfc_hr_index to cfc_hr_index + 1
        end
        if length(cfc_hr_digits) is 3 then
            give back {
                r: cfc_hr_digits[0] * 17,
                g: cfc_hr_digits[1] * 17,
                b: cfc_hr_digits[2] * 17
            }
        end
        give back {
            r: cfc_hr_digits[0] * 16 + cfc_hr_digits[1],
            g: cfc_hr_digits[2] * 16 + cfc_hr_digits[3],
            b: cfc_hr_digits[4] * 16 + cfc_hr_digits[5]
        }
    end

    to _rgb_code(cfc_rc_red, cfc_rc_green, cfc_rc_blue)
        set cfc_rc_red_value to _channel(cfc_rc_red, "red")
        set cfc_rc_green_value to _channel(cfc_rc_green, "green")
        set cfc_rc_blue_value to _channel(cfc_rc_blue, "blue")
        give back "38;2;" + to_text(cfc_rc_red_value) + ";" + to_text(cfc_rc_green_value) + ";" + to_text(cfc_rc_blue_value)
    end

    to _record_rgb_code(cfc_rr_color)
        if "r" is in keys(cfc_rr_color) and "g" is in keys(cfc_rr_color) and "b" is in keys(cfc_rr_color) then
            give back _rgb_code(cfc_rr_color.r, cfc_rr_color.g, cfc_rr_color.b)
        end
        if "red" is in keys(cfc_rr_color) and "green" is in keys(cfc_rr_color) and "blue" is in keys(cfc_rr_color) then
            give back _rgb_code(cfc_rr_color.red, cfc_rr_color.green, cfc_rr_color.blue)
        end
        if "hex" is in keys(cfc_rr_color) then
            set cfc_rr_rgb to _hex_rgb(_require_text(cfc_rr_color.hex, "hex"))
            give back _rgb_code(cfc_rr_rgb.r, cfc_rr_rgb.g, cfc_rr_rgb.b)
        end
        _fail("RGB record needs r, g, b or red, green, blue fields")
        give back nothing
    end

    to _color_code(cfc_cc_color)
        if is_number(cfc_cc_color) then
            give back "38;5;" + to_text(_channel(cfc_cc_color, "color"))
        end
        if is_list(cfc_cc_color) then
            if length(cfc_cc_color) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            give back _rgb_code(cfc_cc_color[0], cfc_cc_color[1], cfc_cc_color[2])
        end
        if is_record(cfc_cc_color) then
            give back _record_rgb_code(cfc_cc_color)
        end
        if is_text(cfc_cc_color) then
            set cfc_cc_name to _normalize_color(cfc_cc_color)
            if cfc_cc_name is "" then
                _fail("color name must not be empty")
            end
            if starts_with(cfc_cc_name, "#") then
                set cfc_cc_rgb to _hex_rgb(cfc_cc_name)
                give back _rgb_code(cfc_cc_rgb.r, cfc_cc_rgb.g, cfc_cc_rgb.b)
            end
            set cfc_cc_code to _named_code(cfc_cc_name)
            if cfc_cc_code is nothing then
                _fail("unknown color '" + cfc_cc_name + "'")
            end
            give back to_text(cfc_cc_code)
        end
        _fail("color must be a name, number, list, or record")
        give back nothing
    end

    to colorize(cfc_cz_value, cfc_cz_color)
        set cfc_cz_text to _require_text(cfc_cz_value, "text")
        set cfc_cz_code to _color_code(cfc_cz_color)
        give back ESC + "[" + cfc_cz_code + "m" + cfc_cz_text + RESET
    end

    to style_bold(cfc_sb_value)
        set cfc_sb_text to _require_text(cfc_sb_value, "text")
        give back ESC + "[1m" + cfc_sb_text + RESET
    end

    to bold(cfc_bd_value)
        give back style_bold(cfc_bd_value)
    end

    to dim(cfc_dm_value)
        set cfc_dm_text to _require_text(cfc_dm_value, "text")
        give back ESC + "[2m" + cfc_dm_text + RESET
    end

    to fg_rgb(cfc_fg_value, cfc_fg_red, cfc_fg_green, cfc_fg_blue)
        set cfc_fg_text to _require_text(cfc_fg_value, "text")
        set cfc_fg_code to ""
        if is_list(cfc_fg_red) then
            if length(cfc_fg_red) is not 3 then
                _fail("an RGB list must contain exactly three channels")
            end
            set cfc_fg_code to _rgb_code(cfc_fg_red[0], cfc_fg_red[1], cfc_fg_red[2])
        else if is_record(cfc_fg_red) then
            set cfc_fg_code to _record_rgb_code(cfc_fg_red)
        else if is_text(cfc_fg_red) then
            set cfc_fg_rgb to _hex_rgb(cfc_fg_red)
            set cfc_fg_code to _rgb_code(cfc_fg_rgb.r, cfc_fg_rgb.g, cfc_fg_rgb.b)
        else
            if cfc_fg_green is nothing or cfc_fg_blue is nothing then
                _fail("fg_rgb needs red, green, and blue channels")
            end
            set cfc_fg_code to _rgb_code(cfc_fg_red, cfc_fg_green, cfc_fg_blue)
        end
        give back ESC + "[" + cfc_fg_code + "m" + cfc_fg_text + RESET
    end

    to hex_to_ansi(cfc_ha_value, cfc_ha_options)
        set cfc_ha_rgb to _hex_rgb(cfc_ha_value)
        set cfc_ha_background to no
        if is_record(cfc_ha_options) then
            set cfc_ha_background to _is_yes(_field(cfc_ha_options, "background", no))
        else if cfc_ha_options is not nothing then
            if _is_yes(cfc_ha_options) then
                set cfc_ha_background to yes
            else if is_text(cfc_ha_options) then
                set cfc_ha_word to text.lowercase(text.trim(cfc_ha_options))
                if cfc_ha_word is "bg" or cfc_ha_word is "background" or cfc_ha_word is "back" then
                    set cfc_ha_background to yes
                end
            end
        end
        if cfc_ha_background then
            give back ESC + "[48;2;" + to_text(cfc_ha_rgb.r) + ";" + to_text(cfc_ha_rgb.g) + ";" + to_text(cfc_ha_rgb.b) + "m"
        end
        give back ESC + "[38;2;" + to_text(cfc_ha_rgb.r) + ";" + to_text(cfc_ha_rgb.g) + ";" + to_text(cfc_ha_rgb.b) + "m"
    end

    to reset()
        give back RESET
    end

    to _skip_csi(cfc_sc_value, cfc_sc_start)
        set cfc_sc_index to cfc_sc_start
        while cfc_sc_index < length(cfc_sc_value)
            set cfc_sc_char to text.slice(cfc_sc_value, cfc_sc_index, 1)
            if contains(CSI_FINAL, cfc_sc_char) then
                give back cfc_sc_index + 1
            end
            set cfc_sc_index to cfc_sc_index + 1
        end
        give back length(cfc_sc_value)
    end

    to _skip_string(cfc_ss_value, cfc_ss_start, cfc_ss_allow_bel)
        set cfc_ss_index to cfc_ss_start
        while cfc_ss_index < length(cfc_ss_value)
            set cfc_ss_char to text.slice(cfc_ss_value, cfc_ss_index, 1)
            if cfc_ss_char is C1_ST then
                give back cfc_ss_index + 1
            end
            if cfc_ss_allow_bel and cfc_ss_char is BEL then
                give back cfc_ss_index + 1
            end
            if cfc_ss_char is ESC and cfc_ss_index + 1 < length(cfc_ss_value) then
                if text.slice(cfc_ss_value, cfc_ss_index + 1, 1) is "\\" then
                    give back cfc_ss_index + 2
                end
            end
            set cfc_ss_index to cfc_ss_index + 1
        end
        give back length(cfc_ss_value)
    end

    to _skip_ss3(cfc_s3_value, cfc_s3_start)
        if cfc_s3_start < length(cfc_s3_value) then
            give back cfc_s3_start + 1
        end
        give back length(cfc_s3_value)
    end

    to _skip_escape(cfc_se_value, cfc_se_start)
        set cfc_se_index to cfc_se_start + 1
        if cfc_se_index >= length(cfc_se_value) then
            give back length(cfc_se_value)
        end
        set cfc_se_next to text.slice(cfc_se_value, cfc_se_index, 1)
        if cfc_se_next is "[" then
            give back _skip_csi(cfc_se_value, cfc_se_index + 1)
        end
        if cfc_se_next is "O" then
            give back _skip_ss3(cfc_se_value, cfc_se_index + 1)
        end
        if cfc_se_next is "]" then
            give back _skip_string(cfc_se_value, cfc_se_index + 1, yes)
        end
        if cfc_se_next is "P" or cfc_se_next is "X" or cfc_se_next is "^" or cfc_se_next is "_" then
            give back _skip_string(cfc_se_value, cfc_se_index + 1, no)
        end
        while cfc_se_index < length(cfc_se_value)
            set cfc_se_char to text.slice(cfc_se_value, cfc_se_index, 1)
            if not contains(INTERMEDIATES, cfc_se_char) then
                give back cfc_se_index + 1
            end
            set cfc_se_index to cfc_se_index + 1
        end
        give back length(cfc_se_value)
    end

    to strip_ansi(cfc_sa_value)
        set cfc_sa_source to _require_text(cfc_sa_value, "text")
        set cfc_sa_result to ""
        set cfc_sa_index to 0
        while cfc_sa_index < length(cfc_sa_source)
            set cfc_sa_char to text.slice(cfc_sa_source, cfc_sa_index, 1)
            if cfc_sa_char is ESC then
                set cfc_sa_index to _skip_escape(cfc_sa_source, cfc_sa_index)
            else if cfc_sa_char is C1_CSI then
                set cfc_sa_index to _skip_csi(cfc_sa_source, cfc_sa_index + 1)
            else if cfc_sa_char is "\u008f" then
                set cfc_sa_index to _skip_ss3(cfc_sa_source, cfc_sa_index + 1)
            else if cfc_sa_char is "\u009d" then
                set cfc_sa_index to _skip_string(cfc_sa_source, cfc_sa_index + 1, yes)
            else if cfc_sa_char is "\u0090" or cfc_sa_char is "\u0098" or cfc_sa_char is "\u009e" or cfc_sa_char is "\u009f" then
                set cfc_sa_index to _skip_string(cfc_sa_source, cfc_sa_index + 1, no)
            else
                set cfc_sa_result to cfc_sa_result + cfc_sa_char
                set cfc_sa_index to cfc_sa_index + 1
            end
        end
        give back cfc_sa_result
    end

    to visible_len(cfc_vl_value)
        give back length(strip_ansi(cfc_vl_value))
    end

    to _env_text(cfc_et_value)
        if cfc_et_value is nothing then
            give back ""
        end
        if is_text(cfc_et_value) then
            give back cfc_et_value
        end
        give back to_text(cfc_et_value)
    end

    to _env_lookup(cfc_el_environment, cfc_el_key)
        if is_record(cfc_el_environment) then
            if contains(keys(cfc_el_environment), cfc_el_key) then
                give back {found: yes, value: collections.field(cfc_el_environment, cfc_el_key)}
            end
            give back {found: no, value: nothing}
        end
        if is_list(cfc_el_environment) then
            for each cfc_el_entry in cfc_el_environment
                if is_record(cfc_el_entry) then
                    if _has_field(cfc_el_entry, "name") then
                        if _field(cfc_el_entry, "name", "") is cfc_el_key then
                            give back {found: yes, value: _field(cfc_el_entry, "value", "")}
                        end
                    end
                else if is_text(cfc_el_entry) then
                    set cfc_el_equals to text.index_of(cfc_el_entry, "=")
                    if cfc_el_equals is not nothing then
                        set cfc_el_name to text.slice(cfc_el_entry, 0, cfc_el_equals)
                        if cfc_el_name is cfc_el_key then
                            give back {found: yes, value: text.slice(cfc_el_entry, cfc_el_equals + 1, length(cfc_el_entry) - cfc_el_equals - 1)}
                        end
                    end
                end
            end
            give back {found: no, value: nothing}
        end
        _fail("environment must be a record or list")
        give back {found: no, value: nothing}
    end

    to _env_value(cfc_ev_environment, cfc_ev_key)
        set cfc_ev_entry to _env_lookup(cfc_ev_environment, cfc_ev_key)
        if cfc_ev_entry.found then
            give back _env_text(cfc_ev_entry.value)
        end
        give back ""
    end

    to _normalize_environment(cfc_ne_value)
        if is_record(cfc_ne_value) or is_list(cfc_ne_value) then
            give back cfc_ne_value
        end
        _fail("environment must be a record or list")
        give back []
    end

    to _process_environment()
        set cfc_pe_entries to []
        set cfc_pe_exists to no
        try
            set cfc_pe_exists to files.exists("/proc/self/environ")
        catch cfc_pe_exists_error
            set cfc_pe_exists to no
        end
        if cfc_pe_exists is not yes then
            give back cfc_pe_entries
        end
        set cfc_pe_raw to nothing
        try
            set cfc_pe_raw to files.read("/proc/self/environ")
        catch cfc_pe_read_error
            set cfc_pe_raw to nothing
        end
        if cfc_pe_raw is nothing then
            give back cfc_pe_entries
        end
        for each cfc_pe_part in text.split(cfc_pe_raw, "\u0000")
            set cfc_pe_equals to text.index_of(cfc_pe_part, "=")
            if cfc_pe_equals is not nothing then
                if cfc_pe_equals > 0 then
                    set cfc_pe_name to text.slice(cfc_pe_part, 0, cfc_pe_equals)
                    set cfc_pe_value to text.slice(cfc_pe_part, cfc_pe_equals + 1, length(cfc_pe_part) - cfc_pe_equals - 1)
                    set cfc_pe_entries to push(cfc_pe_entries, {name: cfc_pe_name, value: cfc_pe_value})
                end
            end
        end
        give back cfc_pe_entries
    end

    to supports_color(cfc_sp_options)
        set cfc_sp_config to cfc_sp_options
        if cfc_sp_config is nothing then
            set cfc_sp_config to {}
        end
        if not is_record(cfc_sp_config) then
            _fail("supports_color options must be a record")
        end

        set cfc_sp_environment to []
        if _has_field(cfc_sp_config, "env") then
            set cfc_sp_environment to _normalize_environment(_field(cfc_sp_config, "env", {}))
        else
            set cfc_sp_environment to _process_environment()
        end

        set cfc_sp_tty to nothing
        if _has_field(cfc_sp_config, "is_tty") then
            set cfc_sp_tty to _is_yes(_field(cfc_sp_config, "is_tty", no))
        end

        set cfc_sp_force to _env_lookup(cfc_sp_environment, "FORCE_COLOR")
        if cfc_sp_force.found then
            if _is_off_switch(cfc_sp_force.value) then
                give back no
            end
            give back yes
        end

        set cfc_sp_no_color to _env_lookup(cfc_sp_environment, "NO_COLOR")
        if cfc_sp_no_color.found then
            if _env_text(cfc_sp_no_color.value) is not "" then
                give back no
            end
        end

        set cfc_sp_clicolor_force to _env_lookup(cfc_sp_environment, "CLICOLOR_FORCE")
        if cfc_sp_clicolor_force.found then
            if _env_text(cfc_sp_clicolor_force.value) is not "0" then
                give back yes
            end
        end

        set cfc_sp_clicolor to _env_lookup(cfc_sp_environment, "CLICOLOR")
        if cfc_sp_clicolor.found then
            if _env_text(cfc_sp_clicolor.value) is "0" then
                give back no
            end
        end

        set cfc_sp_term to _env_value(cfc_sp_environment, "TERM")
        if text.lowercase(cfc_sp_term) is "dumb" then
            give back no
        end

        if cfc_sp_tty is no then
            give back no
        end

        if _env_value(cfc_sp_environment, "COLORTERM") is not "" then
            give back yes
        end
        if _env_value(cfc_sp_environment, "TERM_PROGRAM") is not "" then
            give back yes
        end
        if cfc_sp_term is not "" then
            give back yes
        end
        if cfc_sp_tty is yes then
            give back yes
        end
        give back no
    end

    export colorize, strip_ansi, hex_to_ansi, style_bold, supports_color, bold, dim, fg_rgb, reset, visible_len
end
