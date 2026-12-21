// data_uuid_parse - pure Redblue UUID parsing and formatting.
//
// A UUID is represented as a list of sixteen byte values from 0 to 255.
// uuid_parse accepts canonical 8-4-4-4-12 text, compact 32-digit hex, a
// braced form, and the RFC 8141 urn:uuid form. uuid_format accepts either
// text or a byte list and always returns lowercase canonical text, while
// uuid_hex and the format helper functions expose compact, uppercase, braced,
// and URN renderings. The default parser is a lenient input dialect for
// interoperability: "urn:uuid:{...}" and compact values are accepted and
// normalized to canonical output. Callers crossing a trust boundary must use
// uuid_parse_strict / uuid_parse_bytes_strict / uuid_normalize_strict, which
// accept only exact canonical 8-4-4-4-12 text or that same text behind one
// "urn:uuid:" prefix and reject braces, compact text, duplicate prefixes, and
// all outer whitespace. uuid_version reads the 4-bit version field,
// uuid_variant classifies byte 8, uuid_is_nil / uuid_is_max distinguish the
// RFC 9562 special UUIDs, uuid_is_valid reports whether a value is any accepted
// text form or a valid sixteen-byte list, and uuid_equal compares two values
// after normalization. Those lenient functions (uuid_version, uuid_variant,
// uuid_is_nil, uuid_is_max, uuid_is_valid, uuid_equal, uuid_equal_bytes,
// uuid_format, uuid_hex, uuid_normalize, uuid_parse_bytes) accept the lenient
// dialect and must not gate security decisions; use their strict counterparts
// uuid_version_strict, uuid_variant_strict, uuid_is_nil_strict,
// uuid_is_max_strict, uuid_is_valid_strict, uuid_equal_strict,
// uuid_parse_strict, uuid_parse_bytes_strict, uuid_normalize_strict, or
// uuid_parse_canonical. Note the input-domain asymmetry: uuid_parse is
// text-only, while uuid_is_valid, uuid_format, and the rest of the byte-aware
// API also accept sixteen-byte lists; use uuid_parse_bytes (or uuid_normalize
// for canonical text) when a strict list-aware path is needed. uuid_is_canonical
// accepts only exact lowercase 8-4-4-4-12 text with no trimming or wrappers.
// uuid_parse_strict / uuid_parse_bytes_strict / uuid_normalize_strict /
// uuid_is_valid_strict are the strict RFC surface: they reject the lenient
// hybrid wrappers, control whitespace, and decimal byte elements.
// uuid_parse_canonical is the strict, trust-boundary default for validation and
// normalization (strict parse in, canonical text out), and uuid_equal_strict
// strict-parses both operands before the constant-time comparison. The lenient
// uuid_parse / uuid_format / uuid_is_valid / uuid_equal family is a legacy
// interoperability dialect and must not be used across a trust boundary.
// The strict text scanner bounds raw length before case folding, requires
// printable ASCII only, and rejects any input whose lowercase mapping changes
// the character count (so overlong Unicode lookalikes cannot smuggle bytes
// into the hex scanner).
// uuid_constant_time_equal compares two already-parsed canonical byte lists
// (sixteen plain whole numbers in 0..255) with a fixed iteration count and
// branchless difference accumulation, and rejects text, decimals, and other
// shapes with `no` instead of parsing them. It does not promise constant-time
// behavior for malformed, non-finite, or non-canonical operand shapes: callers
// must pre-validate both operands with uuid_parse_bytes_strict (or use
// uuid_equal_strict) before treating the comparison as constant-time. It also
// accepts whole-number floats such as -0.0 and 255.0 because the runtime
// represents them as plain numbers; strict parsing is the canonical gate.
// uuid_equal_bytes compares two values after lenient normalization.
// Only ASCII text is accepted, and parsing is strict-first:
// raw text is capped at DUP_MAX_RAW_TEXT characters before any trimming, and
// every raw byte must be printable ASCII or one of the six ASCII whitespace
// characters (space, tab, LF, VT, FF, CR). NUL, other control bytes, DEL,
// Unicode whitespace (including NBSP), BOMs, zero-width characters, and
// lookalike digits/letters are rejected outright, even at the outer edges.
// Only leading/trailing ASCII whitespace is trimmed; interior whitespace is
// never accepted.
//
// Sentinel note: uuid_is_valid, uuid_equal, uuid_is_canonical,
// uuid_equal_bytes, uuid_is_nil, and uuid_is_max return `no` for malformed
// input as well as for a legitimate negative answer; they are predicates, not
// error channels. Authorization checks must use the strict path only:
// require uuid_parse_canonical(candidate) to return canonical lowercase text
// (non-nothing) for text or canonical byte-list input, or use
// uuid_parse_bytes_strict(candidate) to obtain a fresh sixteen-byte list, and
// compare yielded bytes against the expected parsed bytes with
// uuid_constant_time_equal. Do not use the lenient uuid_parse,
// uuid_parse_bytes, uuid_format, uuid_is_valid, or uuid_equal family for
// authorization or any trust-boundary decision. Because uuid_parse is
// text-only while uuid_is_valid also accepts lists, callers validating mixed
// input must not infer parseability from uuid_is_valid. uuid_equal is a
// convenience comparison and must not be used to distinguish "malformed" from
// "not equal". uuid_equal_bytes normalizes both operands (lenient dialect) and
// then compares all sixteen bytes in a fixed iteration count; malformed inputs
// still return early as `no`. For secret/token comparison, parse both operands
// with the strict path first and then call uuid_constant_time_equal on the
// resulting canonical byte lists, which never parses inside the comparison.
// Decimal byte elements in the lenient list path are accepted only when their
// bounded canonical decimal text is 1..3 ASCII digits representing 0..255;
// runtime decimals are already capped at 18 fractional places and about 39
// significant digits, and the text is length-capped before digit parsing, so
// adversarial exponent/scale forms cannot force unbounded work.
//
// The layout follows RFC 9562 (which obsoletes RFC 4122) and the parsing
// behaviour is informed by Python's uuid module, Go's google/uuid package,
// and the Rust uuid crate.

module data_uuid_parse
    constant DUP_HEX to "0123456789abcdef"
    constant DUP_MAX_RAW_TEXT to 64
    constant DUP_CANONICAL_TEXT_LEN to 36
    constant DUP_COMPACT_HEX_LEN to 32
    constant DUP_URN_PREFIX_LEN to 9
    constant DUP_MAX_STRICT_TEXT to 45

    to _dup_hex_value(character)
        if not is_text(character) then
            give back nothing
        end
        if length(character) is not 1 then
            give back nothing
        end
        give back text.index_of(DUP_HEX, character)
    end

    to _dup_decimal_byte_number(value)
        // Require a real runtime decimal value, then inspect its canonical
        // decimal text before any arithmetic. The runtime already bounds a
        // decimal to at most 18 fractional places and about 39 significant
        // digits, and decimal.to_text is wrapped so a conversion failure is a
        // clean rejection. Canonical text for a byte in 0..255 is at most 3
        // characters ("0".."255"), so the length cap rejects any fractional,
        // negative, or oversized exponent/scale form before digit parsing.
        if type_of(value) is not "decimal" then
            give back nothing
        end
        set dup_dbn_text to nothing
        try
            set dup_dbn_text to decimal.to_text(value)
        catch dup_dbn_text_problem
            give back nothing
        end
        if not is_text(dup_dbn_text) then
            give back nothing
        end
        if length(dup_dbn_text) < 1 then
            give back nothing
        end
        if length(dup_dbn_text) > 3 then
            give back nothing
        end
        set dup_dbn_value to 0
        set dup_dbn_index to 0
        while dup_dbn_index < length(dup_dbn_text)
            set dup_dbn_digit to text.index_of("0123456789", text.slice(dup_dbn_text, dup_dbn_index, 1))
            if dup_dbn_digit is nothing then
                give back nothing
            end
            set dup_dbn_value to dup_dbn_value * 10 + dup_dbn_digit
            set dup_dbn_index to dup_dbn_index + 1
        end
        if dup_dbn_value > 255 then
            give back nothing
        end
        if dup_dbn_value is 0 then
            give back 0
        end
        give back dup_dbn_value
    end

    to _dup_try_number(value)
        if type_of(value) is "decimal" then
            give back _dup_decimal_byte_number(value)
        end
        if not is_number(value) then
            give back nothing
        end
        // Range checks reject out-of-range and non-finite values before any
        // arithmetic; self-inequality rejects NaN without a blanket catch.
        if value < 0 then
            give back nothing
        end
        if value > 255 then
            give back nothing
        end
        if value is not value then
            give back nothing
        end
        if value is not math.floor(value) then
            give back nothing
        end
        if value is 0 then
            give back 0
        end
        give back math.floor(value)
    end

    to _dup_is_ascii_space(byte_value)
        if byte_value is 32 then
            give back yes
        end
        if byte_value is 9 then
            give back yes
        end
        if byte_value is 10 then
            give back yes
        end
        if byte_value is 11 then
            give back yes
        end
        if byte_value is 12 then
            give back yes
        end
        if byte_value is 13 then
            give back yes
        end
        give back no
    end

    to _dup_is_ascii_space_char(character)
        // Character-based whitespace test for text slicing. Keeps byte offsets
        // (used only for ASCII validation) separate from character offsets
        // (used for trimming and slicing text).
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        if character is " " then
            give back yes
        end
        if character is "\t" then
            give back yes
        end
        if character is "\n" then
            give back yes
        end
        if character is "\r" then
            give back yes
        end
        if character is bytes.text([11]) then
            give back yes
        end
        if character is bytes.text([12]) then
            give back yes
        end
        give back no
    end

    to _dup_sanitize_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > DUP_MAX_RAW_TEXT then
            give back nothing
        end
        set dup_san_bytes to nothing
        try
            set dup_san_bytes to bytes.from_text(value)
        catch dup_san_problem
            give back nothing
        end
        // Byte length must equal character length: rejects multi-byte UTF-8
        // before any byte scanning or text-offset slicing.
        if length(dup_san_bytes) is not length(value) then
            give back nothing
        end
        set dup_san_total to length(value)
        if dup_san_total is 0 then
            give back nothing
        end
        set dup_san_index to 0
        while dup_san_index < dup_san_total
            set dup_san_byte to dup_san_bytes[dup_san_index]
            if dup_san_byte > 127 then
                give back nothing
            end
            if dup_san_byte is 127 then
                give back nothing
            end
            if dup_san_byte < 32 then
                if _dup_is_ascii_space(dup_san_byte) is no then
                    give back nothing
                end
            end
            set dup_san_index to dup_san_index + 1
        end
        set dup_san_lo to 0
        set dup_san_more to yes
        while dup_san_more is yes
            if dup_san_lo < dup_san_total then
                if _dup_is_ascii_space_char(text.slice(value, dup_san_lo, 1)) then
                    set dup_san_lo to dup_san_lo + 1
                else
                    set dup_san_more to no
                end
            else
                set dup_san_more to no
            end
        end
        set dup_san_hi to dup_san_total
        set dup_san_more to yes
        while dup_san_more is yes
            if dup_san_hi > dup_san_lo then
                if _dup_is_ascii_space_char(text.slice(value, dup_san_hi - 1, 1)) then
                    set dup_san_hi to dup_san_hi - 1
                else
                    set dup_san_more to no
                end
            else
                set dup_san_more to no
            end
        end
        set dup_san_len to dup_san_hi - dup_san_lo
        if dup_san_len < 1 then
            give back nothing
        end
        give back text.slice(value, dup_san_lo, dup_san_len)
    end

    to _dup_hex_text(value)
        set dup_body to _dup_sanitize_text(value)
        if dup_body is nothing then
            give back nothing
        end
        set dup_lower to lowercase(dup_body)
        // Accepted wrappers are a lenient input dialect, not RFC 8141 URN
        // syntax: "urn:uuid:{...}" and "urn:uuid:compact" are normalized to
        // canonical output by uuid_format before crossing trust boundaries.
        if length(dup_lower) >= DUP_URN_PREFIX_LEN then
            if text.slice(dup_lower, 0, DUP_URN_PREFIX_LEN) is "urn:uuid:" then
                set dup_lower to text.slice(dup_lower, DUP_URN_PREFIX_LEN, length(dup_lower) - DUP_URN_PREFIX_LEN)
            end
        end
        set dup_length to length(dup_lower)
        if dup_length >= 2 then
            if text.slice(dup_lower, 0, 1) is "{" and text.slice(dup_lower, dup_length - 1, 1) is "}" then
                set dup_lower to text.slice(dup_lower, 1, dup_length - 2)
                set dup_length to length(dup_lower)
            end
        end
        if dup_length is DUP_COMPACT_HEX_LEN then
            set dup_hex to ""
            set dup_index to 0
            while dup_index < DUP_COMPACT_HEX_LEN
                if _dup_hex_value(text.slice(dup_lower, dup_index, 1)) is nothing then
                    give back nothing
                end
                set dup_hex to dup_hex + text.slice(dup_lower, dup_index, 1)
                set dup_index to dup_index + 1
            end
            give back dup_hex
        end
        if dup_length is not DUP_CANONICAL_TEXT_LEN then
            give back nothing
        end
        set dup_hex to ""
        set dup_index to 0
        while dup_index < DUP_CANONICAL_TEXT_LEN
            if dup_index is 8 or dup_index is 13 or dup_index is 18 or dup_index is 23 then
                if text.slice(dup_lower, dup_index, 1) is not "-" then
                    give back nothing
                end
            else
                if _dup_hex_value(text.slice(dup_lower, dup_index, 1)) is nothing then
                    give back nothing
                end
                set dup_hex to dup_hex + text.slice(dup_lower, dup_index, 1)
            end
            set dup_index to dup_index + 1
        end
        give back dup_hex
    end

    to _dup_is_strict_ascii_text(value)
        // Strict text gate: every character must be printable ASCII
        // (0x21..0x7E). No whitespace at all, no controls, no DEL, no BOM,
        // no zero-width characters, no NBSP, and no lookalike digits. The byte
        // length must equal the character length so multi-byte encodings are
        // rejected before any case folding can run.
        if not is_text(value) then
            give back no
        end
        set dup_isat_bytes to nothing
        try
            set dup_isat_bytes to bytes.from_text(value)
        catch dup_isat_problem
            give back no
        end
        if length(dup_isat_bytes) is not length(value) then
            give back no
        end
        for each dup_isat_byte in dup_isat_bytes
            if dup_isat_byte < 33 then
                give back no
            end
            if dup_isat_byte > 126 then
                give back no
            end
        end
        give back yes
    end

    to _dup_strict_hex_text(value)
        // Strict RFC text only: exact 36-character canonical 8-4-4-4-12 text or
        // the same text behind a single "urn:uuid:" prefix. No trimming, no
        // braces, no compact form, no duplicate prefixes, no control bytes.
        // Length is bounded before case folding, the raw text must be printable
        // ASCII, and lowercase must not change the character count: Unicode
        // characters that expand under case mapping (for example U+0130) can
        // therefore never reach the hex scanner.
        if not is_text(value) then
            give back nothing
        end
        set dup_sht_raw_length to length(value)
        if dup_sht_raw_length is not DUP_CANONICAL_TEXT_LEN and dup_sht_raw_length is not DUP_MAX_STRICT_TEXT then
            give back nothing
        end
        if _dup_is_strict_ascii_text(value) is no then
            give back nothing
        end
        set dup_sht_lower to nothing
        try
            set dup_sht_lower to lowercase(value)
        catch dup_sht_problem
            give back nothing
        end
        if length(dup_sht_lower) is not dup_sht_raw_length then
            give back nothing
        end
        set dup_sht_body to dup_sht_lower
        if length(dup_sht_body) is DUP_MAX_STRICT_TEXT then
            if text.slice(dup_sht_body, 0, DUP_URN_PREFIX_LEN) is not "urn:uuid:" then
                give back nothing
            end
            set dup_sht_body to text.slice(dup_sht_body, DUP_URN_PREFIX_LEN, DUP_CANONICAL_TEXT_LEN)
        end
        if length(dup_sht_body) is not DUP_CANONICAL_TEXT_LEN then
            give back nothing
        end
        set dup_sht_hex to ""
        set dup_sht_index to 0
        while dup_sht_index < DUP_CANONICAL_TEXT_LEN
            if dup_sht_index is 8 or dup_sht_index is 13 or dup_sht_index is 18 or dup_sht_index is 23 then
                if text.slice(dup_sht_body, dup_sht_index, 1) is not "-" then
                    give back nothing
                end
            else
                if _dup_hex_value(text.slice(dup_sht_body, dup_sht_index, 1)) is nothing then
                    give back nothing
                end
                set dup_sht_hex to dup_sht_hex + text.slice(dup_sht_body, dup_sht_index, 1)
            end
            set dup_sht_index to dup_sht_index + 1
        end
        give back dup_sht_hex
    end

    to _dup_parse_text_strict(value)
        set dup_pts_hex to _dup_strict_hex_text(value)
        if dup_pts_hex is nothing then
            give back nothing
        end
        give back _dup_bytes_from_hex(dup_pts_hex)
    end

    to _dup_strict_byte_number(value)
        if type_of(value) is not "number" then
            give back nothing
        end
        if not is_number(value) then
            give back nothing
        end
        set dup_sbn_whole to nothing
        try
            if value is value then
                if value is math.floor(value) then
                    set dup_sbn_whole to value
                end
            end
        catch dup_sbn_problem
            give back nothing
        end
        if dup_sbn_whole is nothing then
            give back nothing
        end
        if dup_sbn_whole < 0 then
            give back nothing
        end
        if dup_sbn_whole > 255 then
            give back nothing
        end
        // Normalize negative zero so strict byte lists never carry -0.0.
        if dup_sbn_whole is 0 then
            set dup_sbn_whole to 0
        end
        give back dup_sbn_whole
    end

    to _dup_strict_bytes(value)
        // Strict list-aware path: strict text or a list of exactly sixteen plain
        // whole numbers in 0..255. Decimal elements are not canonical bytes and
        // are rejected here even though the lenient path normalizes them.
        if is_text(value) then
            give back _dup_parse_text_strict(value)
        end
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 16 then
            give back nothing
        end
        set dup_sb_normalized to []
        for each dup_sb_item in value
            set dup_sb_byte to _dup_strict_byte_number(dup_sb_item)
            if dup_sb_byte is nothing then
                give back nothing
            end
            set dup_sb_normalized to push(dup_sb_normalized, dup_sb_byte)
        end
        give back dup_sb_normalized
    end

    to _dup_is_canonical_byte_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 16 then
            give back no
        end
        set dup_icbl_ok to yes
        for each dup_icbl_item in value
            if _dup_strict_byte_number(dup_icbl_item) is nothing then
                set dup_icbl_ok to no
            end
        end
        give back dup_icbl_ok
    end

    to _dup_bytes_from_hex(hex_text)
        set dup_bytes to []
        set dup_index to 0
        while dup_index < DUP_COMPACT_HEX_LEN
            set dup_high to _dup_hex_value(text.slice(hex_text, dup_index, 1))
            set dup_low to _dup_hex_value(text.slice(hex_text, dup_index + 1, 1))
            if dup_high is nothing or dup_low is nothing then
                give back nothing
            end
            set dup_bytes to push(dup_bytes, dup_high * 16 + dup_low)
            set dup_index to dup_index + 2
        end
        give back dup_bytes
    end

    to _dup_parse_text(value)
        set dup_parse_hex to _dup_hex_text(value)
        if dup_parse_hex is nothing then
            give back nothing
        end
        give back _dup_bytes_from_hex(dup_parse_hex)
    end

    to _dup_normalize_bytes(value)
        if is_text(value) then
            give back _dup_parse_text(value)
        end
        if not is_list(value) then
            give back nothing
        end
        if length(value) is not 16 then
            give back nothing
        end
        set dup_normalized to []
        for each dup_item in value
            set dup_byte to _dup_try_number(dup_item)
            if dup_byte is nothing then
                give back nothing
            end
            if dup_byte < 0 or dup_byte > 255 then
                give back nothing
            end
            set dup_normalized to push(dup_normalized, dup_byte)
        end
        give back dup_normalized
    end

    to _dup_byte_to_hex(value)
        set dup_high to math.floor(value / 16)
        set dup_low to value % 16
        give back text.slice(DUP_HEX, dup_high, 1) + text.slice(DUP_HEX, dup_low, 1)
    end

    to _dup_hex_from_bytes(dup_hfb_bytes)
        set dup_hfb_parts to []
        for each dup_hfb_byte in dup_hfb_bytes
            set dup_hfb_parts to push(dup_hfb_parts, _dup_byte_to_hex(dup_hfb_byte))
        end
        give back text.join(dup_hfb_parts, "")
    end

    to _dup_canonical_from_bytes(dup_cfb_bytes)
        set dup_cfb_hex to _dup_hex_from_bytes(dup_cfb_bytes)
        give back text.slice(dup_cfb_hex, 0, 8) + "-" + text.slice(dup_cfb_hex, 8, 4) + "-" + text.slice(dup_cfb_hex, 12, 4) + "-" + text.slice(dup_cfb_hex, 16, 4) + "-" + text.slice(dup_cfb_hex, 20, 12)
    end

    to uuid_parse(value)
        give back _dup_parse_text(value)
    end

    to uuid_parse_bytes(value)
        give back _dup_normalize_bytes(value)
    end

    to uuid_parse_strict(value)
        // Strict RFC text parse: canonical 8-4-4-4-12 or urn:uuid: plus the same
        // text. Hybrid lenient forms and any outer whitespace are rejected.
        give back _dup_parse_text_strict(value)
    end

    to uuid_parse_bytes_strict(value)
        give back _dup_strict_bytes(value)
    end

    to uuid_normalize_strict(value)
        set dup_ns_bytes to _dup_strict_bytes(value)
        if dup_ns_bytes is nothing then
            give back nothing
        end
        give back _dup_canonical_from_bytes(dup_ns_bytes)
    end

    to uuid_parse_canonical(value)
        // Trust-boundary convenience entry point: strict parse in, canonical
        // lowercase text out (or nothing). This is the recommended default for
        // validation and normalization paths; the lenient hybrid dialect stays
        // available only through the explicitly named uuid_parse / uuid_format
        // family for legacy interoperability.
        set dup_pc_bytes to _dup_strict_bytes(value)
        if dup_pc_bytes is nothing then
            give back nothing
        end
        give back _dup_canonical_from_bytes(dup_pc_bytes)
    end

    to uuid_normalize(value)
        set dup_normalize_bytes to _dup_normalize_bytes(value)
        if dup_normalize_bytes is nothing then
            give back nothing
        end
        give back _dup_canonical_from_bytes(dup_normalize_bytes)
    end

    to uuid_is_canonical(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is not DUP_CANONICAL_TEXT_LEN then
            give back no
        end
        // ASCII and byte-length gate first: rejects controls, DEL, non-ASCII
        // lookalikes, and multi-byte characters before slicing or hex checks.
        if _dup_is_strict_ascii_text(value) is no then
            give back no
        end
        set dup_canonical_index to 0
        while dup_canonical_index < DUP_CANONICAL_TEXT_LEN
            set dup_canonical_char to text.slice(value, dup_canonical_index, 1)
            if dup_canonical_index is 8 or dup_canonical_index is 13 or dup_canonical_index is 18 or dup_canonical_index is 23 then
                if dup_canonical_char is not "-" then
                    give back no
                end
            else
                if _dup_hex_value(dup_canonical_char) is nothing then
                    give back no
                end
            end
            set dup_canonical_index to dup_canonical_index + 1
        end
        give back yes
    end

    to uuid_format(value)
        // Lenient dialect only (compact, braces, urn:uuid:, surrounding ASCII
        // whitespace, and decimal byte lists). For trust-boundary normalization
        // use uuid_parse_canonical or uuid_normalize_strict.
        set dup_format_bytes to _dup_normalize_bytes(value)
        if dup_format_bytes is nothing then
            give back nothing
        end
        give back _dup_canonical_from_bytes(dup_format_bytes)
    end

    to uuid_hex(value)
        // Lenient dialect only (compact, braces, urn:uuid:, surrounding ASCII
        // whitespace, and decimal byte lists). Values crossing a trust boundary
        // must be validated with uuid_parse_bytes_strict first.
        set dup_hex_bytes to _dup_normalize_bytes(value)
        if dup_hex_bytes is nothing then
            give back nothing
        end
        give back _dup_hex_from_bytes(dup_hex_bytes)
    end

    to uuid_format_upper(value)
        set dup_upper_text to uuid_format(value)
        if dup_upper_text is nothing then
            give back nothing
        end
        give back uppercase(dup_upper_text)
    end

    to uuid_format_compact(value)
        give back uuid_hex(value)
    end

    to uuid_format_braced(value)
        set dup_braced_text to uuid_format(value)
        if dup_braced_text is nothing then
            give back nothing
        end
        give back "{" + dup_braced_text + "}"
    end

    to uuid_format_urn(value)
        set dup_urn_text to uuid_format(value)
        if dup_urn_text is nothing then
            give back nothing
        end
        give back "urn:uuid:" + dup_urn_text
    end

    to uuid_version(value)
        // Lenient dialect only (compact, braces, urn:uuid:, surrounding ASCII
        // whitespace, and decimal byte lists). Security/trust-boundary callers
        // must use uuid_version_strict.
        set dup_version_bytes to _dup_normalize_bytes(value)
        if dup_version_bytes is nothing then
            give back nothing
        end
        give back math.floor(dup_version_bytes[6] / 16)
    end

    to uuid_version_strict(value)
        // Strict RFC dialect: canonical text or one urn:uuid: prefix (any
        // ASCII case) or a plain sixteen-byte list of whole numbers in 0..255.
        set dup_vs_bytes to _dup_strict_bytes(value)
        if dup_vs_bytes is nothing then
            give back nothing
        end
        give back math.floor(dup_vs_bytes[6] / 16)
    end

    to uuid_variant(value)
        // Lenient dialect only. Security/trust-boundary callers must use
        // uuid_variant_strict.
        set dup_variant_bytes to _dup_normalize_bytes(value)
        if dup_variant_bytes is nothing then
            give back nothing
        end
        set dup_variant_byte to dup_variant_bytes[8]
        if dup_variant_byte < 128 then
            give back "ncs"
        end
        if dup_variant_byte < 192 then
            give back "rfc9562"
        end
        if dup_variant_byte < 224 then
            give back "microsoft"
        end
        give back "future"
    end

    to uuid_variant_strict(value)
        // Strict RFC dialect counterpart of uuid_variant.
        set dup_vst_bytes to _dup_strict_bytes(value)
        if dup_vst_bytes is nothing then
            give back nothing
        end
        set dup_vst_byte to dup_vst_bytes[8]
        if dup_vst_byte < 128 then
            give back "ncs"
        end
        if dup_vst_byte < 192 then
            give back "rfc9562"
        end
        if dup_vst_byte < 224 then
            give back "microsoft"
        end
        give back "future"
    end

    to uuid_is_valid(value)
        if _dup_normalize_bytes(value) is nothing then
            give back no
        end
        give back yes
    end

    to uuid_is_valid_strict(value)
        if _dup_strict_bytes(value) is nothing then
            give back no
        end
        give back yes
    end

    to uuid_constant_time_equal(left, right)
        // Strict constant-time primitive: both operands must already be canonical
        // sixteen-element whole-number byte lists. Text, decimals, nested lists,
        // and malformed shapes are rejected with `no` instead of being parsed, so
        // content-dependent parsing never runs inside the comparison.
        // Contract note: validation of both operands always runs both shape
        // checks before either early `no` return, so malformed left/right shape
        // does not short-circuit the other side. Validation itself is NOT
        // constant-time (per-element strict byte checks return early on a bad
        // element, and NaN/Infinity/non-canonical numeric spellings depend on
        // shape/position). Callers that need a constant-time comparison MUST
        // pre-validate both operands with uuid_parse_bytes_strict first, or use
        // uuid_equal_strict, which validates both sides before comparing. This
        // is not a general constant-time comparator for arbitrary
        // attacker-shaped input.
        set dup_cte_left_ok to _dup_is_canonical_byte_list(left)
        set dup_cte_right_ok to _dup_is_canonical_byte_list(right)
        if dup_cte_left_ok is no then
            give back no
        end
        if dup_cte_right_ok is no then
            give back no
        end
        set dup_cte_diff to 0
        set dup_cte_index to 0
        while dup_cte_index < 16
            set dup_cte_delta to left[dup_cte_index] - right[dup_cte_index]
            set dup_cte_diff to dup_cte_diff + dup_cte_delta * dup_cte_delta
            set dup_cte_index to dup_cte_index + 1
        end
        if dup_cte_diff is 0 then
            give back yes
        end
        give back no
    end

    to uuid_equal_strict(left, right)
        // Trust-boundary equality: both operands go through the strict parser
        // (canonical text, one urn:uuid: prefix, or a plain sixteen-byte list)
        // before the constant-time comparison. Lenient wrappers, whitespace,
        // and decimal byte elements are rejected with `no`, never normalized.
        // Parse both operands before branching on validity so malformed left
        // input never short-circuits right-side parsing at the trust boundary.
        set dup_es_left to _dup_strict_bytes(left)
        set dup_es_right to _dup_strict_bytes(right)
        if dup_es_left is nothing then
            give back no
        end
        if dup_es_right is nothing then
            give back no
        end
        give back uuid_constant_time_equal(dup_es_left, dup_es_right)
    end

    to uuid_equal_bytes(left, right)
        set dup_eqb_left to _dup_normalize_bytes(left)
        set dup_eqb_right to _dup_normalize_bytes(right)
        if dup_eqb_left is nothing then
            give back no
        end
        if dup_eqb_right is nothing then
            give back no
        end
        set dup_eqb_diff to 0
        set dup_eqb_index to 0
        while dup_eqb_index < 16
            set dup_eqb_delta to dup_eqb_left[dup_eqb_index] - dup_eqb_right[dup_eqb_index]
            set dup_eqb_diff to dup_eqb_diff + dup_eqb_delta * dup_eqb_delta
            set dup_eqb_index to dup_eqb_index + 1
        end
        if dup_eqb_diff is 0 then
            give back yes
        end
        give back no
    end

    to uuid_equal(left, right)
        give back uuid_equal_bytes(left, right)
    end

    to uuid_is_nil(value)
        // Lenient dialect only. Security/trust-boundary callers must use
        // uuid_is_nil_strict.
        set dup_nil_bytes to _dup_normalize_bytes(value)
        if dup_nil_bytes is nothing then
            give back no
        end
        for each dup_nil_byte in dup_nil_bytes
            if dup_nil_byte is not 0 then
                give back no
            end
        end
        give back yes
    end

    to uuid_is_nil_strict(value)
        // Strict RFC dialect counterpart of uuid_is_nil.
        set dup_nils_bytes to _dup_strict_bytes(value)
        if dup_nils_bytes is nothing then
            give back no
        end
        for each dup_nils_byte in dup_nils_bytes
            if dup_nils_byte is not 0 then
                give back no
            end
        end
        give back yes
    end

    to uuid_is_max(value)
        // Lenient dialect only. Security/trust-boundary callers must use
        // uuid_is_max_strict.
        set dup_max_bytes to _dup_normalize_bytes(value)
        if dup_max_bytes is nothing then
            give back no
        end
        for each dup_max_byte in dup_max_bytes
            if dup_max_byte is not 255 then
                give back no
            end
        end
        give back yes
    end

    to uuid_is_max_strict(value)
        // Strict RFC dialect counterpart of uuid_is_max.
        set dup_maxs_bytes to _dup_strict_bytes(value)
        if dup_maxs_bytes is nothing then
            give back no
        end
        for each dup_maxs_byte in dup_maxs_bytes
            if dup_maxs_byte is not 255 then
                give back no
            end
        end
        give back yes
    end

    export uuid_parse, uuid_format, uuid_version, uuid_is_nil
    export uuid_hex, uuid_format_upper, uuid_format_compact, uuid_format_braced, uuid_format_urn
    export uuid_variant, uuid_is_valid, uuid_equal, uuid_is_max
    export uuid_parse_bytes, uuid_normalize, uuid_is_canonical, uuid_equal_bytes
    export uuid_parse_strict, uuid_parse_bytes_strict, uuid_normalize_strict
    export uuid_is_valid_strict, uuid_constant_time_equal
    export uuid_parse_canonical, uuid_equal_strict
    export uuid_version_strict, uuid_variant_strict
    export uuid_is_nil_strict, uuid_is_max_strict
end
