module ai_bm25_rank
    constant DEFAULT_K1 to 1.5
    constant DEFAULT_B to 0.75
    constant SPLIT_PATTERN to "[^\\pL\\pN\\pM]+"
    constant NUMBER_PATTERN to "\\A\\pN+\\z"
    constant MARK_ONLY_PATTERN to "\\A\\pM+\\z"
    constant ASCII_ALNUM_PATTERN to "[A-Za-z0-9]"
    constant ASCII_LETTER_PATTERN to "[A-Za-z]"
    constant ASCII_DIGITS_PATTERN to "\\A[0-9]+\\z"
    constant BM25_MAX_INPUT_CHARS to 200000
    constant BM25_MAX_TOKEN_CHARS to 4096
    constant BM25_MAX_TOKENS to 20000
    constant BM25_MAX_QUERY_TOKENS to 1024
    constant BM25_MAX_DOCUMENTS to 20000
    constant BM25_MAX_CORPUS_TOKENS to 200000
    constant BM25_MAX_CORPUS_RAW_TOKENS to 200000
    constant BM25_MAX_CORPUS_CHARS to 2000000
    constant BM25_MAX_STOPWORDS to 10000
    constant BM25_MAX_K1 to 1000000
    constant BM25_MAX_WORK_CELLS to 4000000
    // Character-aware comparison budget: string comparisons scan bytes, so
    // long shared-prefix tokens can multiply cell costs by their length.
    constant BM25_MAX_COMPARE_CHARS to 64000000
    // 2^52 - 1: largest integer where n + 0.5 and n + 1 are exactly
    // representable as IEEE-754 doubles, keeping smoothed IDF precise.
    constant BM25_MAX_COUNT to 4503599627370495

    set _bm25_fail to to(reason)
        assert(no, "ai_bm25_rank: " + reason)
        // Defense in depth: still raise even if assertions are disabled.
        set bm25_f_impossible to [][0]
        give back bm25_f_impossible
    end

    set _bm25_options to to(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _bm25_fail("options must be a record when provided")
        end
        give back value
    end

    set _bm25_option to to(options, names, fallback)
        if is_record(options) then
            for each bm25_o_name in names
                if bm25_o_name is in keys(options) then
                    set bm25_o_value to collections.field(options, bm25_o_name)
                    if bm25_o_value is nothing then
                        _bm25_fail(bm25_o_name + " must not be nothing")
                    end
                    give back bm25_o_value
                end
            end
        end
        give back fallback
    end

    set _bm25_guard_chars to to(value, label)
        if length(value) > BM25_MAX_INPUT_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
        end
        give back nothing
    end

    set _bm25_guard_token_chars to to(value, label)
        if length(value) > BM25_MAX_TOKEN_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
        end
        give back nothing
    end

    set _bm25_is_finite to to(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    set _bm25_yes_no to to(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _bm25_fail(label + " must be yes or no")
        give back no
    end

    set _bm25_utf8_append to to(out, cp)
        if cp < 128 then
            append("out", cp)
        else if cp < 2048 then
            append("out", 192 + math.floor(cp / 64))
            append("out", 128 + cp % 64)
        else if cp < 65536 then
            append("out", 224 + math.floor(cp / 4096))
            append("out", 128 + math.floor(cp / 64) % 64)
            append("out", 128 + cp % 64)
        else
            append("out", 240 + math.floor(cp / 262144))
            append("out", 128 + math.floor(cp / 4096) % 64)
            append("out", 128 + math.floor(cp / 64) % 64)
            append("out", 128 + cp % 64)
        end
        give back out
    end

    set _bm25_utf8_cont to to(byte)
        if byte < 128 then
            give back no
        end
        if byte > 191 then
            give back no
        end
        give back yes
    end

    set _bm25_compat_fold to to(value)
        set bm25_cf_bytes to bytes.from_text(value)
        set bm25_cf_out to []
        set bm25_cf_i to 0
        set bm25_cf_n to length(bm25_cf_bytes)
        while bm25_cf_i < bm25_cf_n
            set bm25_cf_b0 to bm25_cf_bytes[bm25_cf_i]
            set bm25_cf_cp to 0
            if bm25_cf_b0 < 128 then
                set bm25_cf_cp to bm25_cf_b0
                set bm25_cf_i to bm25_cf_i + 1
            else if bm25_cf_b0 >= 194 and bm25_cf_b0 <= 223 then
                if bm25_cf_i + 1 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 192) * 64 + (bm25_cf_b1 - 128)
                set bm25_cf_i to bm25_cf_i + 2
            else if bm25_cf_b0 >= 224 and bm25_cf_b0 <= 239 then
                if bm25_cf_i + 2 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                set bm25_cf_b2 to bm25_cf_bytes[bm25_cf_i + 2]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 224 and bm25_cf_b1 < 160 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 237 and bm25_cf_b1 > 159 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 224) * 4096 + (bm25_cf_b1 - 128) * 64 + (bm25_cf_b2 - 128)
                set bm25_cf_i to bm25_cf_i + 3
            else if bm25_cf_b0 >= 240 and bm25_cf_b0 <= 244 then
                if bm25_cf_i + 3 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                set bm25_cf_b2 to bm25_cf_bytes[bm25_cf_i + 2]
                set bm25_cf_b3 to bm25_cf_bytes[bm25_cf_i + 3]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b3) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 240 and bm25_cf_b1 < 144 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 244 and bm25_cf_b1 > 143 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 240) * 262144 + (bm25_cf_b1 - 128) * 4096 + (bm25_cf_b2 - 128) * 64 + (bm25_cf_b3 - 128)
                set bm25_cf_i to bm25_cf_i + 4
            else
                _bm25_fail("text must be valid UTF-8")
            end
            // NFKC compatibility folding subset: fullwidth ASCII forms,
            // ideographic space, and the standard Latin ligatures.
            if bm25_cf_cp >= 65281 and bm25_cf_cp <= 65374 then
                set bm25_cf_cp to bm25_cf_cp - 65248
            else if bm25_cf_cp is 12288 then
                set bm25_cf_cp to 32
            end
            if bm25_cf_cp is 64256 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
            else if bm25_cf_cp is 64257 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 105)
            else if bm25_cf_cp is 64258 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 108)
            else if bm25_cf_cp is 64259 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 105)
            else if bm25_cf_cp is 64260 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 108)
            else if bm25_cf_cp is 64261 or bm25_cf_cp is 64262 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 115)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 116)
            else
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, bm25_cf_cp)
            end
        end
        give back bytes.text(bm25_cf_out)
    end

    set _bm25_compose_latin to to(base, mark)
        if mark is "\u0300" then
            if base is "a" then give back "à" end
            if base is "A" then give back "À" end
            if base is "e" then give back "è" end
            if base is "E" then give back "È" end
            if base is "i" then give back "ì" end
            if base is "I" then give back "Ì" end
            if base is "o" then give back "ò" end
            if base is "O" then give back "Ò" end
            if base is "u" then give back "ù" end
            if base is "U" then give back "Ù" end
        else if mark is "\u0301" then
            if base is "a" then give back "á" end
            if base is "A" then give back "Á" end
            if base is "c" then give back "ć" end
            if base is "C" then give back "Ć" end
            if base is "e" then give back "é" end
            if base is "E" then give back "É" end
            if base is "i" then give back "í" end
            if base is "I" then give back "Í" end
            if base is "l" then give back "ĺ" end
            if base is "L" then give back "Ĺ" end
            if base is "n" then give back "ń" end
            if base is "N" then give back "Ń" end
            if base is "o" then give back "ó" end
            if base is "O" then give back "Ó" end
            if base is "r" then give back "ŕ" end
            if base is "R" then give back "Ŕ" end
            if base is "s" then give back "ś" end
            if base is "S" then give back "Ś" end
            if base is "u" then give back "ú" end
            if base is "U" then give back "Ú" end
            if base is "y" then give back "ý" end
            if base is "Y" then give back "Ý" end
            if base is "z" then give back "ź" end
            if base is "Z" then give back "Ź" end
        else if mark is "\u0302" then
            if base is "a" then give back "â" end
            if base is "A" then give back "Â" end
            if base is "c" then give back "ĉ" end
            if base is "C" then give back "Ĉ" end
            if base is "e" then give back "ê" end
            if base is "E" then give back "Ê" end
            if base is "g" then give back "ĝ" end
            if base is "G" then give back "Ĝ" end
            if base is "h" then give back "ĥ" end
            if base is "H" then give back "Ĥ" end
            if base is "i" then give back "î" end
            if base is "I" then give back "Î" end
            if base is "o" then give back "ô" end
            if base is "O" then give back "Ô" end
            if base is "s" then give back "ŝ" end
            if base is "S" then give back "Ŝ" end
            if base is "u" then give back "û" end
            if base is "U" then give back "Û" end
            if base is "w" then give back "ŵ" end
            if base is "W" then give back "Ŵ" end
            if base is "y" then give back "ŷ" end
            if base is "Y" then give back "Ŷ" end
        else if mark is "\u0303" then
            if base is "a" then give back "ã" end
            if base is "A" then give back "Ã" end
            if base is "i" then give back "ĩ" end
            if base is "I" then give back "Ĩ" end
            if base is "n" then give back "ñ" end
            if base is "N" then give back "Ñ" end
            if base is "o" then give back "õ" end
            if base is "O" then give back "Õ" end
            if base is "u" then give back "ũ" end
            if base is "U" then give back "Ũ" end
        else if mark is "\u0304" then
            if base is "a" then give back "ā" end
            if base is "A" then give back "Ā" end
            if base is "e" then give back "ē" end
            if base is "E" then give back "Ē" end
            if base is "i" then give back "ī" end
            if base is "I" then give back "Ī" end
            if base is "o" then give back "ō" end
            if base is "O" then give back "Ō" end
            if base is "u" then give back "ū" end
            if base is "U" then give back "Ū" end
        else if mark is "\u0306" then
            if base is "a" then give back "ă" end
            if base is "A" then give back "Ă" end
            if base is "e" then give back "ĕ" end
            if base is "E" then give back "Ĕ" end
            if base is "g" then give back "ğ" end
            if base is "G" then give back "Ğ" end
            if base is "i" then give back "ĭ" end
            if base is "I" then give back "Ĭ" end
            if base is "o" then give back "ŏ" end
            if base is "O" then give back "Ŏ" end
            if base is "u" then give back "ŭ" end
            if base is "U" then give back "Ŭ" end
        else if mark is "\u0308" then
            if base is "a" then give back "ä" end
            if base is "A" then give back "Ä" end
            if base is "e" then give back "ë" end
            if base is "E" then give back "Ë" end
            if base is "i" then give back "ï" end
            if base is "I" then give back "Ï" end
            if base is "o" then give back "ö" end
            if base is "O" then give back "Ö" end
            if base is "u" then give back "ü" end
            if base is "U" then give back "Ü" end
            if base is "y" then give back "ÿ" end
            if base is "Y" then give back "Ÿ" end
        else if mark is "\u030A" then
            if base is "a" then give back "å" end
            if base is "A" then give back "Å" end
            if base is "u" then give back "ů" end
            if base is "U" then give back "Ů" end
        else if mark is "\u030C" then
            if base is "c" then give back "č" end
            if base is "C" then give back "Č" end
            if base is "e" then give back "ě" end
            if base is "E" then give back "Ě" end
            if base is "r" then give back "ř" end
            if base is "R" then give back "Ř" end
            if base is "s" then give back "š" end
            if base is "S" then give back "Š" end
            if base is "z" then give back "ž" end
            if base is "Z" then give back "Ž" end
        else if mark is "\u0327" then
            if base is "c" then give back "ç" end
            if base is "C" then give back "Ç" end
            if base is "s" then give back "ş" end
            if base is "S" then give back "Ş" end
        end
        give back ""
    end

    set _bm25_canonical_compose to to(value)
        set bm25_cc_n to length(value)
        if bm25_cc_n < 2 then
            give back value
        end
        set bm25_cc_out to []
        set bm25_cc_i to 0
        while bm25_cc_i < bm25_cc_n
            set bm25_cc_ch to text.slice(value, bm25_cc_i, 1)
            if bm25_cc_i + 1 < bm25_cc_n then
                set bm25_cc_next to text.slice(value, bm25_cc_i + 1, 1)
                set bm25_cc_joined to _bm25_compose_latin(bm25_cc_ch, bm25_cc_next)
                if bm25_cc_joined is not "" then
                    append("bm25_cc_out", bm25_cc_joined)
                    set bm25_cc_i to bm25_cc_i + 2
                else
                    append("bm25_cc_out", bm25_cc_ch)
                    set bm25_cc_i to bm25_cc_i + 1
                end
            else
                append("bm25_cc_out", bm25_cc_ch)
                set bm25_cc_i to bm25_cc_i + 1
            end
        end
        give back text.join(bm25_cc_out, "")
    end

    // Explicit normalization policy: tokens are trimmed, compatibility-folded
    // (fullwidth ASCII, ideographic space, Latin ligatures), lowercased when
    // requested, then canonically composed for Latin base+mark sequences.
    // The same policy applies to queries, documents, lists and stopwords.
    set _bm25_normalize_token to to(raw, lower)
        set bm25_nt_value to text.trim(raw)
        if bm25_nt_value is "" then
            give back ""
        end
        // UTF-8 is byte-length-preserving for ASCII; any non-ASCII character
        // expands to two or more bytes.
        if length(bytes.from_text(bm25_nt_value)) is length(bm25_nt_value) then
            if lower then
                give back lowercase(bm25_nt_value)
            end
            give back bm25_nt_value
        end
        set bm25_nt_value to _bm25_compat_fold(bm25_nt_value)
        if lower then
            set bm25_nt_value to lowercase(bm25_nt_value)
        end
        give back _bm25_canonical_compose(bm25_nt_value)
    end

    set _bm25_lowercase to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["lowercase", "lower"], yes), "lowercase")
    end

    set _bm25_keep_numbers to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["keep_numbers", "keep_numeric"], yes), "keep_numbers")
    end

    set _bm25_min_length to to(options)
        set bm25_ml_value to _bm25_option(options, ["min_length", "min_len"], 1)
        if bm25_ml_value is yes then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value is no then
            _bm25_fail("min_length must be a whole number")
        end
        if not _bm25_is_finite(bm25_ml_value) then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value % 1 is not 0 then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value < 0 then
            _bm25_fail("min_length must not be negative")
        end
        if bm25_ml_value > BM25_MAX_COUNT then
            _bm25_fail("min_length must be at most " + to_text(BM25_MAX_COUNT))
        end
        give back bm25_ml_value
    end

    set _bm25_stopwords to to(options, lower)
        set bm25_sw_raw to []
        set bm25_sw_found to no
        if is_record(options) then
            for each bm25_sw_name in ["stopwords", "stop_words", "stop"]
                if bm25_sw_name is in keys(options) then
                    if bm25_sw_found is no then
                        set bm25_sw_candidate to collections.field(options, bm25_sw_name)
                        if bm25_sw_candidate is nothing then
                            _bm25_fail("stopwords must be text or a list of text")
                        end
                        set bm25_sw_raw to bm25_sw_candidate
                        set bm25_sw_found to yes
                    end
                end
            end
        end
        if is_text(bm25_sw_raw) then
            _bm25_guard_chars(bm25_sw_raw, "stopwords")
            if text.count(bm25_sw_raw, ",") + 1 > BM25_MAX_STOPWORDS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_STOPWORDS) + " terms")
            end
            set bm25_sw_raw to text.split(bm25_sw_raw, ",")
        end
        if not is_list(bm25_sw_raw) then
            _bm25_fail("stopwords must be text or a list of text")
        end
        if length(bm25_sw_raw) > BM25_MAX_STOPWORDS then
            _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_STOPWORDS) + " terms")
        end
        set bm25_sw_out to []
        set bm25_sw_chars to 0
        set bm25_sw_raw_chars to 0
        for each bm25_sw_item in bm25_sw_raw
            if not is_text(bm25_sw_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            _bm25_guard_token_chars(bm25_sw_item, "stopwords")
            set bm25_sw_raw_chars to bm25_sw_raw_chars + length(bm25_sw_item)
            if bm25_sw_raw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            set bm25_sw_word to _bm25_normalize_token(bm25_sw_item, lower)
            _bm25_guard_token_chars(bm25_sw_word, "stopwords")
            set bm25_sw_chars to bm25_sw_chars + length(bm25_sw_word)
            if bm25_sw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            if bm25_sw_word is not "" then
                append("bm25_sw_out", bm25_sw_word)
            end
        end
        give back bm25_sw_out
    end

    set _bm25_nonempty_tokens to to(parts)
        set bm25_ne_out to []
        for each bm25_ne_part in parts
            if bm25_ne_part is not "" then
                append("bm25_ne_out", bm25_ne_part)
            end
        end
        give back bm25_ne_out
    end

    set _bm25_guard_text_token_count to to(value, label)
        set bm25_gtt_norm to text.trim(regex.replace(value, SPLIT_PATTERN, " "))
        if bm25_gtt_norm is "" then
            give back 0
        end
        set bm25_gtt_count to text.count(bm25_gtt_norm, " ") + 1
        if bm25_gtt_count > BM25_MAX_TOKENS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
        end
        give back bm25_gtt_count
    end

    set _bm25_raw_terms to to(value, label)
        if is_text(value) then
            _bm25_guard_chars(value, label)
            _bm25_guard_text_token_count(value, label)
            set bm25_rt_split to _bm25_nonempty_tokens(regex.split(value, SPLIT_PATTERN))
            if length(bm25_rt_split) > BM25_MAX_TOKENS then
                _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
            end
            give back bm25_rt_split
        end
        if is_list(value) then
            if length(value) > BM25_MAX_TOKENS then
                _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
            end
            set bm25_rt_out to []
            set bm25_rt_chars to 0
            set bm25_rt_raw_chars to 0
            for each bm25_rt_item in value
                if not is_text(bm25_rt_item) then
                    _bm25_fail(label + " must be text or a list of text tokens")
                end
                _bm25_guard_token_chars(bm25_rt_item, label + " token")
                set bm25_rt_raw_chars to bm25_rt_raw_chars + length(bm25_rt_item)
                if bm25_rt_raw_chars > BM25_MAX_INPUT_CHARS then
                    _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                set bm25_rt_token to text.trim(bm25_rt_item)
                _bm25_guard_token_chars(bm25_rt_token, label + " token")
                set bm25_rt_chars to bm25_rt_chars + length(bm25_rt_token)
                if bm25_rt_chars > BM25_MAX_INPUT_CHARS then
                    _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                append("bm25_rt_out", bm25_rt_token)
            end
            give back bm25_rt_out
        end
        _bm25_fail(label + " must be text or a list of text tokens")
        give back []
    end

    set _bm25_sorted_unique to to(values)
        set bm25_su_out to []
        for each bm25_su_item in sort(values)
            set bm25_su_len to length(bm25_su_out)
            if bm25_su_len is 0 then
                append("bm25_su_out", bm25_su_item)
            else if bm25_su_out[bm25_su_len - 1] is not bm25_su_item then
                append("bm25_su_out", bm25_su_item)
            end
        end
        give back bm25_su_out
    end

    set _bm25_stop_lookup_cost to to(count)
        if count <= 0 then
            give back 0
        end
        set bm25_slc_cost to 1
        set bm25_slc_span to count
        while bm25_slc_span > 1
            set bm25_slc_span to math.floor((bm25_slc_span + 1) / 2)
            set bm25_slc_cost to bm25_slc_cost + 1
        end
        give back bm25_slc_cost
    end

    // Per-lookup character cost: the binary search charges one comparison per
    // probe, each scanning min(token, stopword) bytes, plus the two endpoint
    // equality checks and two sorted-range comparisons that precede it.
    set _bm25_stop_token_work to to(prepared, token_len)
        if prepared.stop_count is 0 then
            give back 0
        end
        set bm25_stw_len to token_len
        if prepared.stop_max_len < bm25_stw_len then
            set bm25_stw_len to prepared.stop_max_len
        end
        give back (prepared.stop_cost + 4) * (1 + bm25_stw_len)
    end

    set _bm25_stop_work to to(raw, prepared)
        if prepared.stop_count is 0 then
            give back 0
        end
        set bm25_swk_total to 0
        for each bm25_swk_token in raw
            set bm25_swk_total to bm25_swk_total + _bm25_stop_token_work(prepared, length(bm25_swk_token))
        end
        give back bm25_swk_total
    end

    set _bm25_prepare to to(options)
        set bm25_p_opts to _bm25_options(options)
        set bm25_p_lower to _bm25_lowercase(bm25_p_opts)
        set bm25_p_min to _bm25_min_length(bm25_p_opts)
        set bm25_p_numbers to _bm25_keep_numbers(bm25_p_opts)
        set bm25_p_stopwords to _bm25_sorted_unique(_bm25_stopwords(bm25_p_opts, bm25_p_lower))
        set bm25_p_stop_bytes to []
        for each bm25_p_stopword in bm25_p_stopwords
            append("bm25_p_stop_bytes", bytes.from_text(bm25_p_stopword))
        end
        set bm25_p_stop_min_first to 0
        set bm25_p_stop_max_first to 0
        set bm25_p_stop_max_len to 0
        if length(bm25_p_stop_bytes) > 0 then
            set bm25_p_stop_min_first to bm25_p_stop_bytes[0][0]
            set bm25_p_stop_max_first to bm25_p_stop_bytes[length(bm25_p_stop_bytes) - 1][0]
        end
        for each bm25_p_stopword_len in bm25_p_stopwords
            set bm25_p_stop_len to length(bm25_p_stopword_len)
            if bm25_p_stop_len > bm25_p_stop_max_len then
                set bm25_p_stop_max_len to bm25_p_stop_len
            end
        end
        give back {
            options: bm25_p_opts,
            lower: bm25_p_lower,
            min_length: bm25_p_min,
            keep_numbers: bm25_p_numbers,
            stopwords: bm25_p_stopwords,
            stop_bytes: bm25_p_stop_bytes,
            stop_min_first: bm25_p_stop_min_first,
            stop_max_first: bm25_p_stop_max_first,
            stop_count: length(bm25_p_stopwords),
            stop_cost: _bm25_stop_lookup_cost(length(bm25_p_stopwords)),
            stop_max_len: bm25_p_stop_max_len
        }
    end

    set _bm25_compare_bytes to to(a, b)
        set bm25_cb_a_len to length(a)
        set bm25_cb_b_len to length(b)
        set bm25_cb_limit to bm25_cb_a_len
        if bm25_cb_b_len < bm25_cb_limit then
            set bm25_cb_limit to bm25_cb_b_len
        end
        set bm25_cb_index to 0
        while bm25_cb_index < bm25_cb_limit
            set bm25_cb_a_byte to a[bm25_cb_index]
            set bm25_cb_b_byte to b[bm25_cb_index]
            if bm25_cb_a_byte < bm25_cb_b_byte then
                give back -1
            end
            if bm25_cb_a_byte > bm25_cb_b_byte then
                give back 1
            end
            set bm25_cb_index to bm25_cb_index + 1
        end
        if bm25_cb_a_len < bm25_cb_b_len then
            give back -1
        end
        if bm25_cb_a_len > bm25_cb_b_len then
            give back 1
        end
        give back 0
    end

    // Bounded O(log n) membership check over sorted unique stopwords using a
    // comparator/lexicographic byte search with no per-probe allocations.
    // Sorted-range early exits keep out-of-range tokens cheap.
    set _bm25_sorted_contains to to(values, value_bytes, target, target_bytes)
        set bm25_sc_hi to length(values)
        if bm25_sc_hi is 0 then
            give back no
        end
        if target is values[0] then
            give back yes
        end
        if target is values[bm25_sc_hi - 1] then
            give back yes
        end
        if _bm25_compare_bytes(target_bytes, value_bytes[0]) < 0 then
            give back no
        end
        if _bm25_compare_bytes(value_bytes[bm25_sc_hi - 1], target_bytes) < 0 then
            give back no
        end
        set bm25_sc_lo to 0
        while bm25_sc_lo < bm25_sc_hi
            set bm25_sc_mid to math.floor((bm25_sc_lo + bm25_sc_hi) / 2)
            set bm25_sc_cmp to _bm25_compare_bytes(target_bytes, value_bytes[bm25_sc_mid])
            if bm25_sc_cmp is 0 then
                give back yes
            end
            if bm25_sc_cmp < 0 then
                set bm25_sc_hi to bm25_sc_mid
            else
                set bm25_sc_lo to bm25_sc_mid + 1
            end
        end
        give back no
    end

    set _bm25_is_stopword to to(prepared, token)
        if prepared.stop_count is 0 then
            give back no
        end
        set bm25_is_bytes to bytes.from_text(token)
        // O(1) first-byte range exit rejects most non-stopwords before the
        // comparator search without allocating per-probe lists.
        if bm25_is_bytes[0] < prepared.stop_min_first then
            give back no
        end
        if bm25_is_bytes[0] > prepared.stop_max_first then
            give back no
        end
        give back _bm25_sorted_contains(prepared.stopwords, prepared.stop_bytes, token, bm25_is_bytes)
    end

    set _bm25_terms_from_raw to to(raw, prepared)
        set bm25_tp_out to []
        for each bm25_tp_item in raw
            _bm25_guard_token_chars(bm25_tp_item, "text token")
            set bm25_tp_token to _bm25_normalize_token(bm25_tp_item, prepared.lower)
            if bm25_tp_token is not "" then
                _bm25_guard_token_chars(bm25_tp_token, "text token")
                set bm25_tp_mark_only to no
                if not regex.is_match(bm25_tp_token, ASCII_ALNUM_PATTERN) then
                    if regex.is_match(bm25_tp_token, MARK_ONLY_PATTERN) then
                        set bm25_tp_mark_only to yes
                    end
                end
                if bm25_tp_mark_only is no then
                    if length(bm25_tp_token) >= prepared.min_length then
                        set bm25_tp_keep to yes
                        if prepared.keep_numbers is no then
                            set bm25_tp_is_number to no
                            if not regex.is_match(bm25_tp_token, ASCII_LETTER_PATTERN) then
                                if regex.is_match(bm25_tp_token, ASCII_DIGITS_PATTERN) then
                                    set bm25_tp_is_number to yes
                                else if regex.is_match(bm25_tp_token, NUMBER_PATTERN) then
                                    set bm25_tp_is_number to yes
                                end
                            end
                            if bm25_tp_is_number then
                                set bm25_tp_keep to no
                            end
                        end
                        if bm25_tp_keep then
                            if not _bm25_is_stopword(prepared, bm25_tp_token) then
                                append("bm25_tp_out", bm25_tp_token)
                            end
                        end
                    end
                end
            end
        end
        give back bm25_tp_out
    end

    set _bm25_terms_prepared to to(value, prepared)
        set bm25_tprep_raw to _bm25_raw_terms(value, "text")
        if length(bm25_tprep_raw) * prepared.stop_cost > BM25_MAX_WORK_CELLS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
        end
        if _bm25_stop_work(bm25_tprep_raw, prepared) > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " character comparisons")
        end
        give back _bm25_terms_from_raw(bm25_tprep_raw, prepared)
    end

    set _bm25_terms to to(value, options)
        give back _bm25_terms_prepared(value, _bm25_prepare(options))
    end

    // Order-preserving deduplication backed by a hash map: membership is O(1)
    // per token (plus its length) instead of an O(n) list scan, so large
    // repeated queries cannot force quadratic string comparisons.
    set _bm25_unique to to(values)
        set bm25_u_out to []
        set bm25_u_seen to collections.defaultdict(no)
        for each bm25_u_item in values
            set bm25_u_flag to collections.get(bm25_u_seen, bm25_u_item)
            if bm25_u_flag.value is no then
                set bm25_u_seen to collections.put(bm25_u_seen, bm25_u_item, yes)
                append("bm25_u_out", bm25_u_item)
            end
        end
        give back bm25_u_out
    end

    set _bm25_tf_map to to(terms)
        set bm25_tf_counts to collections.defaultdict(0)
        for each bm25_tf_term in terms
            set bm25_tf_found to collections.get(bm25_tf_counts, bm25_tf_term)
            set bm25_tf_counts to collections.put(bm25_tf_counts, bm25_tf_term, bm25_tf_found.value + 1)
        end
        give back bm25_tf_counts
    end

    set _bm25_tf_entries to to(terms)
        set bm25_te_items to []
        set bm25_te_index to 0
        for each bm25_te_term in terms
            append("bm25_te_items", {term: bm25_te_term, first: bm25_te_index})
            set bm25_te_index to bm25_te_index + 1
        end
        set bm25_te_sorted to sort(bm25_te_items, "term")
        set bm25_te_groups to []
        set bm25_te_pos to 0
        set bm25_te_total to length(bm25_te_sorted)
        while bm25_te_pos < bm25_te_total
            set bm25_te_current to bm25_te_sorted[bm25_te_pos]
            set bm25_te_count to 0
            set bm25_te_first to bm25_te_current.first
            while bm25_te_pos < bm25_te_total
                if bm25_te_sorted[bm25_te_pos].term is not bm25_te_current.term then
                    break
                end
                set bm25_te_count to bm25_te_count + 1
                if bm25_te_sorted[bm25_te_pos].first < bm25_te_first then
                    set bm25_te_first to bm25_te_sorted[bm25_te_pos].first
                end
                set bm25_te_pos to bm25_te_pos + 1
            end
            append("bm25_te_groups", {term: bm25_te_current.term, count: bm25_te_count, first: bm25_te_first})
        end
        give back sort(bm25_te_groups, "first")
    end

    set _bm25_tf_count to to(entries, term)
        for each bm25_tc_entry in entries
            if bm25_tc_entry.term is term then
                give back bm25_tc_entry.count
            end
        end
        give back 0
    end

    set _bm25_df_map to to(documents)
        set bm25_df_counts to collections.defaultdict(0)
        for each bm25_df_doc in documents
            set bm25_df_seen to collections.defaultdict(0)
            for each bm25_df_term in bm25_df_doc
                set bm25_df_flag to collections.get(bm25_df_seen, bm25_df_term)
                if bm25_df_flag.value is 0 then
                    set bm25_df_seen to collections.put(bm25_df_seen, bm25_df_term, 1)
                    set bm25_df_found to collections.get(bm25_df_counts, bm25_df_term)
                    set bm25_df_counts to collections.put(bm25_df_counts, bm25_df_term, bm25_df_found.value + 1)
                end
            end
        end
        give back bm25_df_counts
    end

    set _bm25_documents to to(corpus, prepared)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        if length(corpus) > BM25_MAX_DOCUMENTS then
            _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_DOCUMENTS) + " documents")
        end
        set bm25_d_pre_raw to 0
        for each bm25_d_pre_item in corpus
            if is_list(bm25_d_pre_item) then
                if length(bm25_d_pre_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                set bm25_d_pre_raw to bm25_d_pre_raw + length(bm25_d_pre_item)
                if bm25_d_pre_raw > BM25_MAX_CORPUS_RAW_TOKENS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                end
            else if not is_text(bm25_d_pre_item) then
                _bm25_fail("corpus must be a list of documents")
            end
        end
        set bm25_d_out to []
        set bm25_d_total to 0
        set bm25_d_raw_total to 0
        set bm25_d_chars to 0
        set bm25_d_stop_checks to 0
        set bm25_d_stop_chars to 0
        for each bm25_d_item in corpus
            set bm25_d_raw to []
            set bm25_d_empty_doc to no
            if is_text(bm25_d_item) then
                set bm25_d_item_len to length(bm25_d_item)
                if bm25_d_item_len > BM25_MAX_INPUT_CHARS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                set bm25_d_chars to bm25_d_chars + bm25_d_item_len
                if bm25_d_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
                if bm25_d_item_len is 0 then
                    set bm25_d_terms to []
                    set bm25_d_empty_doc to yes
                else
                    _bm25_guard_text_token_count(bm25_d_item, "corpus document")
                    set bm25_d_raw to _bm25_nonempty_tokens(regex.split(bm25_d_item, SPLIT_PATTERN))
                    if length(bm25_d_raw) > BM25_MAX_TOKENS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                    end
                    if prepared.stop_count > 0 then
                        set bm25_d_stop_checks to bm25_d_stop_checks + length(bm25_d_raw)
                        set bm25_d_stop_chars to bm25_d_stop_chars + _bm25_stop_work(bm25_d_raw, prepared)
                    end
                    set bm25_d_empty_doc to no
                end
            else if is_list(bm25_d_item) then
                if length(bm25_d_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                set bm25_d_raw_total to bm25_d_raw_total + length(bm25_d_item)
                if bm25_d_raw_total > BM25_MAX_CORPUS_RAW_TOKENS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                end
                set bm25_d_item_chars to 0
                set bm25_d_terms to []
                for each bm25_d_token in bm25_d_item
                    if not is_text(bm25_d_token) then
                        _bm25_fail("corpus must be a list of documents")
                    end
                    set bm25_d_token_raw_len to length(bm25_d_token)
                    if bm25_d_token_raw_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    set bm25_d_item_chars to bm25_d_item_chars + bm25_d_token_raw_len
                    if bm25_d_item_chars > BM25_MAX_INPUT_CHARS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                    end
                    if prepared.stop_count > 0 then
                        set bm25_d_stop_checks to bm25_d_stop_checks + 1
                        set bm25_d_stop_chars to bm25_d_stop_chars + _bm25_stop_token_work(prepared, bm25_d_token_raw_len)
                    end
                    set bm25_d_token_clean to _bm25_normalize_token(bm25_d_token, prepared.lower)
                    set bm25_d_token_len to length(bm25_d_token_clean)
                    if bm25_d_token_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    if bm25_d_token_len > 0 then
                        if bm25_d_token_len >= prepared.min_length then
                            set bm25_d_mark_only to no
                            if not regex.is_match(bm25_d_token_clean, ASCII_ALNUM_PATTERN) then
                                if regex.is_match(bm25_d_token_clean, MARK_ONLY_PATTERN) then
                                    set bm25_d_mark_only to yes
                                end
                            end
                            if bm25_d_mark_only is no then
                                set bm25_d_keep to yes
                                if prepared.keep_numbers is no then
                                    set bm25_d_is_number to no
                                    if not regex.is_match(bm25_d_token_clean, ASCII_LETTER_PATTERN) then
                                        if regex.is_match(bm25_d_token_clean, ASCII_DIGITS_PATTERN) then
                                            set bm25_d_is_number to yes
                                        else if regex.is_match(bm25_d_token_clean, NUMBER_PATTERN) then
                                            set bm25_d_is_number to yes
                                        end
                                    end
                                    if bm25_d_is_number then
                                        set bm25_d_keep to no
                                    end
                                end
                                if bm25_d_keep then
                                    if not _bm25_is_stopword(prepared, bm25_d_token_clean) then
                                        append("bm25_d_terms", bm25_d_token_clean)
                                    end
                                end
                            end
                        end
                    end
                end
                set bm25_d_chars to bm25_d_chars + bm25_d_item_chars
                if bm25_d_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
            else
                _bm25_fail("corpus must be a list of documents")
            end
            if is_list(bm25_d_item) is no then
                if bm25_d_empty_doc is no then
                    set bm25_d_raw_total to bm25_d_raw_total + length(bm25_d_raw)
                    if bm25_d_raw_total > BM25_MAX_CORPUS_RAW_TOKENS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                    end
                    set bm25_d_terms to _bm25_terms_from_raw(bm25_d_raw, prepared)
                end
            end
            set bm25_d_total to bm25_d_total + length(bm25_d_terms)
            if bm25_d_total > BM25_MAX_CORPUS_TOKENS then
                _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_TOKENS) + " tokens")
            end
            if bm25_d_stop_checks * prepared.stop_cost > BM25_MAX_WORK_CELLS then
                _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
            end
            if bm25_d_stop_chars > BM25_MAX_COMPARE_CHARS then
                _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " character comparisons")
            end
            append("bm25_d_out", bm25_d_terms)
        end
        give back bm25_d_out
    end

    set _bm25_query_unique to to(query, prepared)
        // Enforce the query token cap before normalization/tokenization so an
        // over-cap list cannot force 20,000 token normalizations first.
        if is_list(query) then
            if length(query) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        end
        set bm25_qu_terms to _bm25_terms_prepared(query, prepared)
        if length(bm25_qu_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        set bm25_qu_chars to 0
        for each bm25_qu_term in bm25_qu_terms
            set bm25_qu_chars to bm25_qu_chars + length(bm25_qu_term)
        end
        if bm25_qu_chars * 2 > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("query requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " character comparisons")
        end
        set bm25_qu_unique to _bm25_unique(bm25_qu_terms)
        if length(bm25_qu_unique) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        give back bm25_qu_unique
    end

    set _bm25_guard_work to to(unique_terms, documents, extra_terms, prepared)
        set bm25_gw_total to 0
        for each bm25_gw_doc in documents
            set bm25_gw_total to bm25_gw_total + length(bm25_gw_doc)
        end
        set bm25_gw_doc_count to length(documents)
        // Charge one cell per scanned corpus document even when it has no
        // tokens, so empty and short-document corpora cannot bypass the
        // per-document scan cost. rank_corpus charges every document; the
        // score_doc extra-document path keeps its single-document exact
        // boundary contract.
        if extra_terms is nothing then
            set bm25_gw_total to bm25_gw_total + bm25_gw_doc_count
        else if bm25_gw_doc_count > 1 then
            set bm25_gw_total to bm25_gw_total + bm25_gw_doc_count - 1
        end
        if extra_terms is not nothing then
            set bm25_gw_total to bm25_gw_total + length(extra_terms)
        end
        set bm25_gw_work to length(unique_terms) * bm25_gw_total
        if prepared.stop_cost > 0 then
            set bm25_gw_work to bm25_gw_work + bm25_gw_total * prepared.stop_cost
        end
        if bm25_gw_work > BM25_MAX_WORK_CELLS then
            _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_WORK_CELLS) + " term comparisons")
        end
        // Character-aware budget: each DF/TF scan comparison walks
        // min(query token bytes, corpus token bytes), so long shared-prefix
        // tokens can blow up runtime while token cells stay under the cap.
        if length(unique_terms) > 0 then
            set bm25_gw_doc_max to 0
            for each bm25_gw_doc in documents
                for each bm25_gw_tok in bm25_gw_doc
                    set bm25_gw_len to length(bm25_gw_tok)
                    if bm25_gw_len > bm25_gw_doc_max then
                        set bm25_gw_doc_max to bm25_gw_len
                    end
                end
            end
            set bm25_gw_extra_max to 0
            set bm25_gw_extra_count to 0
            if extra_terms is not nothing then
                for each bm25_gw_extra in extra_terms
                    set bm25_gw_extra_count to bm25_gw_extra_count + 1
                    set bm25_gw_len to length(bm25_gw_extra)
                    if bm25_gw_len > bm25_gw_extra_max then
                        set bm25_gw_extra_max to bm25_gw_len
                    end
                end
            end
            set bm25_gw_chars to 0
            for each bm25_gw_qterm in unique_terms
                set bm25_gw_qlen to length(bm25_gw_qterm)
                if bm25_gw_doc_max > 0 then
                    set bm25_gw_cmp to bm25_gw_qlen
                    if bm25_gw_doc_max < bm25_gw_cmp then
                        set bm25_gw_cmp to bm25_gw_doc_max
                    end
                    set bm25_gw_chars to bm25_gw_chars + bm25_gw_cmp * bm25_gw_total
                end
                if bm25_gw_extra_max > 0 then
                    set bm25_gw_cmp to bm25_gw_qlen
                    if bm25_gw_extra_max < bm25_gw_cmp then
                        set bm25_gw_cmp to bm25_gw_extra_max
                    end
                    set bm25_gw_chars to bm25_gw_chars + bm25_gw_cmp * bm25_gw_extra_count
                end
                if bm25_gw_chars > BM25_MAX_COMPARE_CHARS then
                    _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_COMPARE_CHARS) + " character comparisons")
                end
            end
        end
        give back nothing
    end

    set _bm25_term_document_frequency to to(term, documents)
        set bm25_tdf_count to 0
        for each bm25_tdf_doc in documents
            if term is in bm25_tdf_doc then
                set bm25_tdf_count to bm25_tdf_count + 1
            end
        end
        give back bm25_tdf_count
    end

    set _bm25_query_weights to to(unique_terms, documents, document_count, use_idf)
        set bm25_qw_out to []
        for each bm25_qw_term in unique_terms
            set bm25_qw_weight to 1
            if use_idf then
                set bm25_qw_df to _bm25_term_document_frequency(bm25_qw_term, documents)
                set bm25_qw_weight to _bm25_idf_value(bm25_qw_df, document_count)
            end
            append("bm25_qw_out", bm25_qw_weight)
        end
        give back bm25_qw_out
    end

    set _bm25_average_length to to(documents)
        if length(documents) is 0 then
            give back 0
        end
        set bm25_al_total to 0
        for each bm25_al_doc in documents
            set bm25_al_total to bm25_al_total + length(bm25_al_doc)
        end
        give back bm25_al_total / length(documents)
    end

    set _bm25_int to to(value, label)
        if value is yes then
            _bm25_fail(label + " must be a whole number")
        end
        if value is no then
            _bm25_fail(label + " must be a whole number")
        end
        if not _bm25_is_finite(value) then
            _bm25_fail(label + " must be a whole number")
        end
        if value % 1 is not 0 then
            _bm25_fail(label + " must be a whole number")
        end
        give back value
    end

    set _bm25_count to to(value, label)
        set bm25_c_value to _bm25_int(value, label)
        if bm25_c_value < 0 then
            _bm25_fail(label + " must not be negative")
        end
        if bm25_c_value > BM25_MAX_COUNT then
            _bm25_fail(label + " must be at most " + to_text(BM25_MAX_COUNT))
        end
        give back bm25_c_value
    end

    set _bm25_idf_value to to(document_frequency, document_count)
        if document_count <= 0 then
            give back 0
        end
        set bm25_iv_n to document_count + 1
        set bm25_iv_d to document_frequency + 0.5
        set bm25_iv_delta to document_count - document_frequency + 0.5
        if bm25_iv_delta <= 0 then
            give back 0
        end
        // Stable log1p-style evaluation for tiny ratios near the count cap,
        // where log(n+1) - log(df+0.5) can cancel to zero in floating point.
        set bm25_iv_ratio to bm25_iv_delta / bm25_iv_d
        if bm25_iv_ratio < 0.000001 then
            set bm25_iv_r2 to bm25_iv_ratio * bm25_iv_ratio
            set bm25_iv_r3 to bm25_iv_r2 * bm25_iv_ratio
            set bm25_iv_r4 to bm25_iv_r2 * bm25_iv_r2
            set bm25_iv_r5 to bm25_iv_r4 * bm25_iv_ratio
            set bm25_iv_value to bm25_iv_ratio - bm25_iv_r2 / 2 + bm25_iv_r3 / 3 - bm25_iv_r4 / 4 + bm25_iv_r5 / 5
            if bm25_iv_value < 0 then
                give back 0
            end
            give back bm25_iv_value
        end
        // delta / d is computed directly (not n / d) so precision does not
        // collapse when n and d are both near the 2^52 count ceiling.
        set bm25_iv_value to math.log(1 + bm25_iv_ratio)
        if bm25_iv_value < 0 then
            give back 0
        end
        give back bm25_iv_value
    end

    set _bm25_k1 to to(options)
        set bm25_k1_value to _bm25_option(options, ["k1"], DEFAULT_K1)
        if bm25_k1_value is yes then
            _bm25_fail("k1 must be a number")
        end
        if bm25_k1_value is no then
            _bm25_fail("k1 must be a number")
        end
        if not is_number(bm25_k1_value) then
            _bm25_fail("k1 must be a number")
        end
        if not _bm25_is_finite(bm25_k1_value) then
            _bm25_fail("k1 must be a finite number")
        end
        if bm25_k1_value < 0 then
            _bm25_fail("k1 must not be negative")
        end
        if bm25_k1_value > BM25_MAX_K1 then
            _bm25_fail("k1 must be at most " + to_text(BM25_MAX_K1))
        end
        give back bm25_k1_value
    end

    set _bm25_b to to(options)
        set bm25_b_value to _bm25_option(options, ["b", "b_param"], DEFAULT_B)
        if bm25_b_value is yes then
            _bm25_fail("b must be a number")
        end
        if bm25_b_value is no then
            _bm25_fail("b must be a number")
        end
        if not is_number(bm25_b_value) then
            _bm25_fail("b must be a number")
        end
        if not _bm25_is_finite(bm25_b_value) then
            _bm25_fail("b must be a finite number")
        end
        if bm25_b_value < 0 then
            _bm25_fail("b must be between 0 and 1")
        end
        if bm25_b_value > 1 then
            _bm25_fail("b must be between 0 and 1")
        end
        give back bm25_b_value
    end

    set _bm25_use_idf to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["use_idf", "idf"], yes), "use_idf")
    end

    set _bm25_limit to to(options)
        set bm25_l_names to ["limit", "top_k", "topk"]
        set bm25_l_found to no
        set bm25_l_value to nothing
        if is_record(options) then
            for each bm25_l_name in bm25_l_names
                if bm25_l_name is in keys(options) then
                    if bm25_l_found is no then
                        set bm25_l_candidate to collections.field(options, bm25_l_name)
                        if bm25_l_candidate is nothing then
                            _bm25_fail("limit must be a whole number")
                        end
                        set bm25_l_value to bm25_l_candidate
                        set bm25_l_found to yes
                    end
                end
            end
        end
        if bm25_l_found is no then
            give back nothing
        end
        set bm25_l_int to _bm25_count(bm25_l_value, "limit")
        give back bm25_l_int
    end

    set _bm25_tf_component to to(term_frequency, k1, base)
        if term_frequency <= 0 then
            give back 0
        end
        if k1 is 0 then
            give back 1
        end
        set bm25_tc_denominator to term_frequency / (k1 + 1) + (k1 / (k1 + 1)) * base
        if bm25_tc_denominator <= 0 then
            give back 0
        end
        give back term_frequency / bm25_tc_denominator
    end

    set _bm25_copy_document to to(value)
        if is_list(value) then
            set bm25_cd_out to []
            for each bm25_cd_item in value
                append("bm25_cd_out", bm25_cd_item)
            end
            give back bm25_cd_out
        end
        give back value
    end

    set _bm25_term_frequency to to(terms, target)
        set bm25_tfq_count to 0
        for each bm25_tfq_term in terms
            if bm25_tfq_term is target then
                set bm25_tfq_count to bm25_tfq_count + 1
            end
        end
        give back bm25_tfq_count
    end

    set _bm25_score_terms to to(unique_terms, weights, document_terms, average_length, k1, b)
        set bm25_st_length to length(document_terms)
        set bm25_st_norm to 0
        if average_length > 0 then
            set bm25_st_norm to bm25_st_length / average_length
        end
        set bm25_st_base to 1 - b + b * bm25_st_norm
        set bm25_st_score to 0
        set bm25_st_index to 0
        while bm25_st_index < length(unique_terms)
            set bm25_st_tf_value to _bm25_term_frequency(document_terms, unique_terms[bm25_st_index])
            if bm25_st_tf_value > 0 then
                set bm25_st_component to _bm25_tf_component(bm25_st_tf_value, k1, bm25_st_base)
                set bm25_st_score to bm25_st_score + weights[bm25_st_index] * bm25_st_component
            end
            set bm25_st_index to bm25_st_index + 1
        end
        if not _bm25_is_finite(bm25_st_score) then
            _bm25_fail("score must be finite")
        end
        give back bm25_st_score
    end

    to tokenize(value, options)
        give back _bm25_terms(value, options)
    end

    to term_freq(value, options)
        set bm25_tf_terms to _bm25_terms(value, options)
        set bm25_tf_entries to _bm25_tf_entries(bm25_tf_terms)
        set bm25_tf_names to []
        set bm25_tf_values to []
        for each bm25_tf_entry in bm25_tf_entries
            append("bm25_tf_names", bm25_tf_entry.term)
            append("bm25_tf_values", bm25_tf_entry.count)
        end
        give back collections.namedtuple(bm25_tf_names, bm25_tf_values)
    end

    to idf_from_counts(document_frequency, document_count)
        set bm25_ifc_df to _bm25_count(document_frequency, "document_frequency")
        set bm25_ifc_n to _bm25_count(document_count, "document_count")
        if bm25_ifc_df > bm25_ifc_n then
            _bm25_fail("document_frequency must not exceed document_count")
        end
        give back _bm25_idf_value(bm25_ifc_df, bm25_ifc_n)
    end

    to idf(term, documents, options)
        set bm25_i_opts to _bm25_options(options)
        set bm25_i_prepared to _bm25_prepare(bm25_i_opts)
        if is_number(term) and is_number(documents) then
            give back idf_from_counts(term, documents)
        end
        set bm25_i_terms to _bm25_terms_prepared(term, bm25_i_prepared)
        if length(bm25_i_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        if not is_list(documents) then
            _bm25_fail("documents must be a list of documents")
        end
        if length(bm25_i_terms) is not 0 then
            if length(bm25_i_terms) is not 1 then
                _bm25_fail("idf term must contain exactly one token")
            end
        end
        set bm25_i_docs to _bm25_documents(documents, bm25_i_prepared)
        if length(bm25_i_terms) is 0 then
            give back 0
        end
        set bm25_i_count to length(bm25_i_docs)
        if bm25_i_count is 0 then
            give back 0
        end
        set bm25_i_df_value to _bm25_term_document_frequency(bm25_i_terms[0], bm25_i_docs)
        give back _bm25_idf_value(bm25_i_df_value, bm25_i_count)
    end

    to score_doc(query, document, corpus, options)
        set bm25_s_opts to _bm25_options(options)
        set bm25_s_k1 to _bm25_k1(bm25_s_opts)
        set bm25_s_b to _bm25_b(bm25_s_opts)
        set bm25_s_use_idf to _bm25_use_idf(bm25_s_opts)
        set bm25_s_prepared to _bm25_prepare(bm25_s_opts)
        set bm25_s_query to _bm25_query_unique(query, bm25_s_prepared)
        set bm25_s_document to _bm25_terms_prepared(document, bm25_s_prepared)
        set bm25_s_docs to _bm25_documents(corpus, bm25_s_prepared)
        set bm25_s_count to length(bm25_s_docs)
        if bm25_s_count is 0 then
            give back 0
        end
        _bm25_guard_work(bm25_s_query, bm25_s_docs, bm25_s_document, bm25_s_prepared)
        set bm25_s_weights to _bm25_query_weights(bm25_s_query, bm25_s_docs, bm25_s_count, bm25_s_use_idf)
        set bm25_s_average to _bm25_average_length(bm25_s_docs)
        give back _bm25_score_terms(bm25_s_query, bm25_s_weights, bm25_s_document, bm25_s_average, bm25_s_k1, bm25_s_b)
    end

    to rank_corpus(query, corpus, options)
        set bm25_r_opts to _bm25_options(options)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        set bm25_r_k1 to _bm25_k1(bm25_r_opts)
        set bm25_r_b to _bm25_b(bm25_r_opts)
        set bm25_r_use_idf to _bm25_use_idf(bm25_r_opts)
        set bm25_r_limit to _bm25_limit(bm25_r_opts)
        set bm25_r_prepared to _bm25_prepare(bm25_r_opts)
        set bm25_r_query to _bm25_query_unique(query, bm25_r_prepared)
        set bm25_r_docs to _bm25_documents(corpus, bm25_r_prepared)
        set bm25_r_count to length(bm25_r_docs)
        if bm25_r_count is 0 then
            give back []
        end
        _bm25_guard_work(bm25_r_query, bm25_r_docs, nothing, bm25_r_prepared)
        set bm25_r_weights to _bm25_query_weights(bm25_r_query, bm25_r_docs, bm25_r_count, bm25_r_use_idf)
        set bm25_r_average to _bm25_average_length(bm25_r_docs)
        set bm25_r_candidates to []
        set bm25_r_index to 0
        while bm25_r_index < bm25_r_count
            set bm25_r_score to _bm25_score_terms(bm25_r_query, bm25_r_weights, bm25_r_docs[bm25_r_index], bm25_r_average, bm25_r_k1, bm25_r_b)
            if not _bm25_is_finite(bm25_r_score) then
                _bm25_fail("score must be finite")
            end
            set bm25_r_candidate to {index: bm25_r_index, score: bm25_r_score, neg: 0 - bm25_r_score, document: _bm25_copy_document(corpus[bm25_r_index])}
            append("bm25_r_candidates", bm25_r_candidate)
            set bm25_r_index to bm25_r_index + 1
        end
        set bm25_r_ranked to []
        set bm25_r_sorted_all to sort(bm25_r_candidates, "neg")
        if length(bm25_r_sorted_all) is not bm25_r_count then
            _bm25_fail("ranking invariant violated")
        end
        set bm25_r_pos to 0
        while bm25_r_pos < length(bm25_r_sorted_all)
            set bm25_r_group_start to bm25_r_pos
            set bm25_r_group_key to bm25_r_sorted_all[bm25_r_pos].neg
            set bm25_r_group to []
            while bm25_r_pos < length(bm25_r_sorted_all)
                if bm25_r_sorted_all[bm25_r_pos].neg is not bm25_r_group_key then
                    break
                end
                append("bm25_r_group", bm25_r_sorted_all[bm25_r_pos])
                set bm25_r_pos to bm25_r_pos + 1
            end
            if bm25_r_pos is bm25_r_group_start then
                _bm25_fail("ranking invariant violated")
            end
            for each bm25_r_tied in sort(bm25_r_group, "index")
                set bm25_r_item to {index: bm25_r_tied.index, score: bm25_r_tied.score, document: _bm25_copy_document(bm25_r_tied.document)}
                append("bm25_r_ranked", bm25_r_item)
            end
        end
        if bm25_r_limit is nothing then
            give back bm25_r_ranked
        end
        if bm25_r_limit >= length(bm25_r_ranked) then
            give back bm25_r_ranked
        end
        set bm25_r_out to []
        set bm25_r_position to 0
        while bm25_r_position < bm25_r_limit
            append("bm25_r_out", bm25_r_ranked[bm25_r_position])
            set bm25_r_position to bm25_r_position + 1
        end
        give back bm25_r_out
    end

    to tokenise(value, options)
        give back tokenize(value, options)
    end

    to term_frequencies(value, options)
        give back term_freq(value, options)
    end

    to inverse_document_frequency(term, documents, options)
        give back idf(term, documents, options)
    end

    to score_document(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to bm25_score(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to rank_documents(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    to rank(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    export tokenize, term_freq, idf_from_counts, idf, score_doc, rank_corpus
    export tokenise, term_frequencies, inverse_document_frequency, score_document, bm25_score, rank_documents, rank
end
