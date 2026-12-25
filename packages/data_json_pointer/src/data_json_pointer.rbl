// data_json_pointer - a pure Redblue RFC 6901 JSON Pointer toolkit.
//
// The public surface is parse_json_pointer, resolve_json_pointer, and
// escape_pointer_token. A document is an already-decoded Redblue value: a
// record for JSON objects, a list for JSON arrays, and scalars for JSON
// primitives.

module data_json_pointer
    constant DJP_MAX_TOKEN_PREVIEW to 48
    constant DJP_MAX_REASON_CHARS to 256
    constant DJP_MAX_TOKEN_CHARS to 4096
    constant DJP_MAX_POINTER_CHARS to 65536
    constant DJP_MAX_POINTER_TOKENS to 4096
    constant DJP_ESCAPE_PATTERN to "\\A([^~]|~[01])*\\z"
    constant DJP_ARRAY_INDEX_PATTERN to "\\A(0|[1-9][0-9]*)\\z"
    // Cc covers C0/C1 controls (including NEL), Cf covers bidi/format and
    // zero-width controls (including astral tag characters), Zl/Zp cover
    // Unicode line/paragraph separators, and quotes are removed so attacker
    // text cannot break out of a quoted diagnostic field.
    constant DJP_UNSAFE_TEXT_PATTERN to "[" + "\\p" + "{" + "Cc" + "}" + "\\p" + "{" + "Cf" + "}" + "\\p" + "{" + "Zl" + "}" + "\\p" + "{" + "Zp" + "}" + "\\u034f\\u115f-\\u1160\\u17b4-\\u17b5\\u3164\\ufe00-\\ufe0f\\uffa0-\\uffa9\\ufff0-\\ufffb" + "'" + "\"" + "]"

    to _djp_sanitize_prefix(value, max_chars)
        if not is_text(value) then
            give back "<non-text>"
        end
        if not is_number(max_chars) then
            give back "<invalid>"
        end
        set djp_sp_limit to max_chars
        if djp_sp_limit is not djp_sp_limit then
            give back "<invalid>"
        end
        if djp_sp_limit - djp_sp_limit is not 0 then
            give back "<invalid>"
        end
        if djp_sp_limit < 0 then
            set djp_sp_limit to 0
        end
        if djp_sp_limit > DJP_MAX_REASON_CHARS then
            set djp_sp_limit to DJP_MAX_REASON_CHARS
        end
        try
            set djp_sp_length to length(value)
            set djp_sp_take to djp_sp_length
            if djp_sp_take > djp_sp_limit then
                set djp_sp_take to djp_sp_limit
            end
            set djp_sp_prefix to text.slice(value, 0, djp_sp_take)
            set djp_sp_clean to regex_replace(djp_sp_prefix, DJP_UNSAFE_TEXT_PATTERN, "?")
            if djp_sp_length > djp_sp_limit then
                set djp_sp_clean to djp_sp_clean + "..."
            end
            give back djp_sp_clean
        catch djp_sp_problem
            give back "<invalid>"
        end
    end

    to _djp_refuse(reason)
        set djp_refuse_detail to _djp_sanitize_prefix(reason, DJP_MAX_REASON_CHARS)
        set djp_refuse_message to "data_json_pointer: " + djp_refuse_detail
        assert(no, djp_refuse_message)
        // Defense in depth: every guard below is an unconditional runtime
        // failure on conforming hosts even if assertions are disabled. Each
        // assignment continues only when a permissive host returns a sentinel,
        // so conversion, field lookup, numeric coercion, slicing, out-of-bounds
        // indexing, and division by zero are all independent fail-closed seams.
        // The package-prefixed message is passed to the first guards so their
        // runtime errors retain the diagnostic.
        set djp_refuse_number to to_number(djp_refuse_message)
        set djp_refuse_field to collections.field({}, djp_refuse_message)
        set djp_refuse_floor to math.floor(djp_refuse_message)
        set djp_refuse_sliced to text.slice(nothing, 0, 1)
        set djp_refuse_empty to []
        set djp_refuse_index to djp_refuse_empty[0]
        set djp_refuse_zero to 0
        set djp_refuse_division to 1 / djp_refuse_zero
        give back djp_refuse_division
    end

    to _djp_token_preview(token)
        give back _djp_sanitize_prefix(token, DJP_MAX_TOKEN_PREVIEW)
    end

    to _djp_is_digit(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to _djp_valid_escape(token)
        if not is_text(token) then
            give back no
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back no
        end
        try
            give back regex_is_match(token, DJP_ESCAPE_PATTERN)
        catch djp_escape_problem
            give back no
        end
    end

    to _djp_decode_token(token)
        if not is_text(token) then
            give back _djp_refuse("token must be text")
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back _djp_refuse("token exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters: '" + _djp_token_preview(token) + "'")
        end
        if not _djp_valid_escape(token) then
            give back _djp_refuse("invalid escape sequence in token '" + _djp_token_preview(token) + "'")
        end
        set djp_decoded_token to text.replace(token, "~1", "/")
        set djp_decoded_token to text.replace(djp_decoded_token, "~0", "~")
        give back djp_decoded_token
    end

    to _djp_is_array_index(token)
        if not is_text(token) then
            give back no
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back no
        end
        try
            give back regex_is_match(token, DJP_ARRAY_INDEX_PATTERN)
        catch djp_index_pattern_problem
            give back no
        end
    end

    to _djp_parse_array_index(token, bound)
        // Redblue export lists are declarative, so this helper is also
        // validated as a direct-call seam. Every invalid token and every
        // out-of-range token (including token == bound) is refused rather than
        // returning a sentinel that a caller could mistake for a valid index.
        // Token length is compared with the canonical bound text before any
        // numeric conversion, so oversized digit strings are never parsed and
        // no multiplication can overflow for any representable list bound.
        if not is_text(token) then
            give back _djp_refuse("array index must be text")
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back _djp_refuse("array index exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
        end
        if not _djp_is_array_index(token) then
            give back _djp_refuse("'" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if not is_number(bound) then
            give back _djp_refuse("array bound must be a number")
        end
        // Reject NaN and +/-Infinity explicitly before any floor or text
        // conversion: NaN fails self-equality and infinities make bound-bound
        // non-zero (NaN), so neither can reach the canonical bound-text path.
        if bound is not bound then
            give back _djp_refuse("array bound must be finite")
        end
        if bound - bound is not 0 then
            give back _djp_refuse("array bound must be finite")
        end
        if bound < 0 then
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        set djp_bound_whole to 0
        try
            set djp_bound_whole to math.floor(bound)
        catch djp_bound_problem
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        if djp_bound_whole is not bound then
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        if djp_bound_whole is 0 then
            // Normalize negative zero to canonical 0.
            set djp_bound_whole to 0
        end
        set djp_bound_text to ""
        try
            set djp_bound_text to to_text(djp_bound_whole)
        catch djp_bound_text_problem
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        // Require the normalized host representation to be plain canonical
        // decimal digits (no signs, exponents, whitespace, or leading zeros).
        if not _djp_is_array_index(djp_bound_text) then
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        if length(token) > length(djp_bound_text) then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is out of range")
        end
        set djp_index_value to nothing
        try
            set djp_index_value to to_number(token)
        catch djp_index_value_problem
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if not is_number(djp_index_value) then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value is not djp_index_value then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value - djp_index_value is not 0 then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value < 0 then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if math.floor(djp_index_value) is not djp_index_value then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        // Round-tripping rejects permissive conversion sentinels and any
        // precision loss before the index can be used.
        if to_text(djp_index_value) is not token then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value is greater than or equal to djp_bound_whole then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is out of range")
        end
        give back djp_index_value
    end

    to _djp_resolve_tokens(document, tokens)
        if not is_list(tokens) then
            give back _djp_refuse("tokens must be a list")
        end
        if length(tokens) > DJP_MAX_POINTER_TOKENS then
            give back _djp_refuse("token list exceeds maximum of " + to_text(DJP_MAX_POINTER_TOKENS) + " tokens")
        end
        set djp_current to document
        set djp_token_position to 0
        while djp_token_position is less than length(tokens)
            set djp_token to tokens[djp_token_position]
            if not is_text(djp_token) then
                give back _djp_refuse("token at position " + to_text(djp_token_position) + " must be text")
            end
            if length(djp_token) > DJP_MAX_TOKEN_CHARS then
                give back _djp_refuse("token at position " + to_text(djp_token_position) + " exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
            end
            if is_record(djp_current) then
                if not (djp_token is in keys(djp_current)) then
                    give back _djp_refuse("record has no key '" + _djp_token_preview(djp_token) + "'")
                end
                set djp_current to collections.field(djp_current, djp_token)
            else if is_list(djp_current) then
                if djp_token is "-" then
                    give back _djp_refuse("'-' does not reference an existing array element")
                end
                set djp_array_limit to length(djp_current)
                set djp_array_index to _djp_parse_array_index(djp_token, djp_array_limit)
                if not is_number(djp_array_index) then
                    give back _djp_refuse("array index '" + _djp_token_preview(djp_token) + "' is out of range")
                end
                if djp_array_index is less than 0 then
                    give back _djp_refuse("array index '" + _djp_token_preview(djp_token) + "' is out of range")
                end
                if djp_array_index is greater than or equal to djp_array_limit then
                    give back _djp_refuse("array index '" + _djp_token_preview(djp_token) + "' is out of range")
                end
                set djp_current to djp_current[djp_array_index]
            else
                give back _djp_refuse("cannot descend into " + type_of(djp_current) + " with token '" + _djp_token_preview(djp_token) + "'")
            end
            set djp_token_position to djp_token_position + 1
        end
        give back djp_current
    end

    to escape_pointer_token(token)
        if not is_text(token) then
            give back _djp_refuse("token must be text")
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back _djp_refuse("token exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
        end
        set djp_escaped_token to text.replace(token, "~", "~0")
        set djp_escaped_token to text.replace(djp_escaped_token, "/", "~1")
        give back djp_escaped_token
    end

    to parse_json_pointer(pointer)
        if not is_text(pointer) then
            give back _djp_refuse("pointer must be text")
        end
        if length(pointer) > DJP_MAX_POINTER_CHARS then
            give back _djp_refuse("pointer exceeds maximum length of " + to_text(DJP_MAX_POINTER_CHARS) + " characters")
        end
        if pointer is "" then
            give back []
        end
        if not starts_with(pointer, "/") then
            give back _djp_refuse("pointer must be empty or start with '/'")
        end
        set djp_pointer_parts to text.split(pointer, "/")
        if length(djp_pointer_parts) - 1 > DJP_MAX_POINTER_TOKENS then
            give back _djp_refuse("pointer exceeds maximum of " + to_text(DJP_MAX_POINTER_TOKENS) + " tokens")
        end
        set djp_pointer_tokens to []
        set djp_pointer_position to 1
        while djp_pointer_position is less than length(djp_pointer_parts)
            set djp_pointer_part to djp_pointer_parts[djp_pointer_position]
            if length(djp_pointer_part) > DJP_MAX_TOKEN_CHARS then
                give back _djp_refuse("pointer token exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
            end
            set djp_pointer_tokens to push(djp_pointer_tokens, _djp_decode_token(djp_pointer_part))
            set djp_pointer_position to djp_pointer_position + 1
        end
        give back djp_pointer_tokens
    end

    to resolve_json_pointer(document, pointer)
        if is_list(pointer) then
            give back _djp_resolve_tokens(document, pointer)
        end
        give back _djp_resolve_tokens(document, parse_json_pointer(pointer))
    end

    export parse_json_pointer, resolve_json_pointer, escape_pointer_token
end
