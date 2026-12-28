import hash

module net_dns_packet
    constant DNS_MAX_WIRE_BYTES to 65535
    constant DNS_MAX_NAME_COUNT to 1024
    constant DNS_MAX_DECODE_WORK to 65536
    constant DNS_MAX_EXPANDED_BYTES to 65536
    constant DNS_MAX_POINTER_HOPS to 128
    constant DNS_DECODE_CACHE_CAPACITY to 16

    // Explicit bounded LRU cache for sealed decode contexts. Keys are compact
    // deterministic SHA-256 digests over canonical wire bytes plus shaping
    // flags, so cache keys never retain whole caller wire lists. The store is
    // process-private, capped at DNS_DECODE_CACHE_CAPACITY entries, and
    // exposes narrow stats/maintenance hooks for validation tests.
    constant _NDP_DECODE_CACHE_FACTORY to to ()
        set ndp_cache_entries to []
        set ndp_cache_hits to 0
        set ndp_cache_misses to 0
        set ndp_cache_evictions to 0
        to ndp_cache_get(key)
            set ndp_found_index to -1
            set ndp_index to 0
            while ndp_index < length(ndp_cache_entries)
                if ndp_cache_entries[ndp_index].key is key then
                    set ndp_found_index to ndp_index
                end
                set ndp_index to ndp_index + 1
            end
            if ndp_found_index < 0 then
                set ndp_cache_misses to ndp_cache_misses + 1
                give back {hit: no, value: nothing}
            end
            set ndp_found_entry to ndp_cache_entries[ndp_found_index]
            set ndp_reordered to [ndp_found_entry]
            set ndp_index to 0
            while ndp_index < length(ndp_cache_entries)
                if not (ndp_index is ndp_found_index) then
                    set ndp_reordered to push(ndp_reordered, ndp_cache_entries[ndp_index])
                end
                set ndp_index to ndp_index + 1
            end
            set ndp_cache_entries to ndp_reordered
            set ndp_cache_hits to ndp_cache_hits + 1
            give back {hit: yes, value: ndp_found_entry.value}
        end
        to ndp_cache_put(key, value)
            set ndp_rebuilt to [{key: key, value: value}]
            set ndp_index to 0
            while ndp_index < length(ndp_cache_entries)
                if not (ndp_cache_entries[ndp_index].key is key) then
                    set ndp_rebuilt to push(ndp_rebuilt, ndp_cache_entries[ndp_index])
                end
                set ndp_index to ndp_index + 1
            end
            set ndp_cache_entries to ndp_rebuilt
            while length(ndp_cache_entries) > DNS_DECODE_CACHE_CAPACITY
                set ndp_trimmed to []
                set ndp_index to 0
                while ndp_index < length(ndp_cache_entries) - 1
                    set ndp_trimmed to push(ndp_trimmed, ndp_cache_entries[ndp_index])
                    set ndp_index to ndp_index + 1
                end
                set ndp_cache_entries to ndp_trimmed
                set ndp_cache_evictions to ndp_cache_evictions + 1
            end
            give back value
        end
        to ndp_cache_clear()
            set ndp_cache_entries to []
            set ndp_cache_hits to 0
            set ndp_cache_misses to 0
            set ndp_cache_evictions to 0
            give back yes
        end
        to ndp_cache_stats()
            give back {
                hits: ndp_cache_hits,
                misses: ndp_cache_misses,
                evictions: ndp_cache_evictions,
                size: length(ndp_cache_entries),
                capacity: DNS_DECODE_CACHE_CAPACITY
            }
        end
        give back {
            get: ndp_cache_get,
            put: ndp_cache_put,
            clear: ndp_cache_clear,
            stats: ndp_cache_stats
        }
    end
    constant _NDP_DECODE_CACHE to _NDP_DECODE_CACHE_FACTORY()

    to decode_cache_stats()
        set stats_fn to _NDP_DECODE_CACHE.stats
        give back stats_fn()
    end

    to clear_decode_cache()
        set clear_fn to _NDP_DECODE_CACHE.clear
        give back clear_fn()
    end

    to is_digit_byte(value)
        give back value >= 48 and value <= 57
    end

    to is_upper_byte(value)
        give back value >= 65 and value <= 90
    end

    to is_lower_byte(value)
        give back value >= 97 and value <= 122
    end

    to is_label_byte(value)
        if is_digit_byte(value) then
            give back yes
        end
        if is_upper_byte(value) then
            give back yes
        end
        if is_lower_byte(value) then
            give back yes
        end
        if value is 45 then
            give back yes
        end
        if value is 95 then
            give back yes
        end
        give back no
    end

    to is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        try
            if not (value is value) then
                give back no
            end
            if not (value - value is 0) then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end

    // Raw DNS wire labels may contain any octet (RFC 1035); LDH restrictions
    // belong only to hostname/text validation and encoding.
    to wire_label_bytes_are_valid(raw)
        if not is_list(raw) then
            give back no
        end
        set label_byte_count to length(raw)
        if label_byte_count < 1 then
            give back no
        end
        if label_byte_count > 63 then
            give back no
        end
        set index to 0
        while index < label_byte_count
            set byte_value to raw[index]
            if not is_finite_number(byte_value) then
                give back no
            end
            if not (floor(byte_value) is byte_value) then
                give back no
            end
            if byte_value < 0 or byte_value > 255 then
                give back no
            end
            set index to index + 1
        end
        give back yes
    end

    to hostname_label_bytes_are_valid(raw)
        set label_byte_count to length(raw)
        if label_byte_count < 1 then
            give back no
        end
        if label_byte_count > 63 then
            give back no
        end
        if label_byte_count is 1 and raw[0] is 42 then
            give back yes
        end
        if raw[0] is 45 then
            give back no
        end
        if raw[label_byte_count - 1] is 45 then
            give back no
        end
        set index to 0
        while index < label_byte_count
            if not is_label_byte(raw[index]) then
                give back no
            end
            set index to index + 1
        end
        give back yes
    end

    to label_bytes_are_valid(raw)
        give back hostname_label_bytes_are_valid(raw)
    end

    to label_is_valid(label)
        if not is_text(label) then
            give back no
        end
        give back label_bytes_are_valid(bytes_from_text(label))
    end

    to wire_length_of(domain)
        set labels to split(domain, ".")
        set total to 1
        for each label in labels
            set total to total + length(bytes_from_text(label)) + 1
        end
        give back total
    end

    to validate_domain(domain)
        if not is_text(domain) then
            give back no
        end
        if length(domain) is 0 then
            give back no
        end
        if domain is "." then
            give back yes
        end
        if length(domain) > 254 then
            give back no
        end
        set body to domain
        if ends_with(body, ".") then
            set body to text.slice(body, 0, length(body) - 1)
        end
        if length(body) is 0 then
            give back no
        end
        if length(body) > 253 then
            give back no
        end
        if starts_with(body, ".") then
            give back no
        end
        if ends_with(body, ".") then
            give back no
        end
        if contains(body, "..") then
            give back no
        end
        set labels to split(body, ".")
        set label_position to 0
        for each label in labels
            if not label_is_valid(label) then
                give back no
            end
            if label is "*" and label_position > 0 then
                give back no
            end
            set label_position to label_position + 1
        end
        if wire_length_of(body) > 255 then
            give back no
        end
        give back yes
    end

    to encode_qname(domain)
        if not validate_domain(domain) then
            give back nothing
        end
        if domain is "." then
            give back [0]
        end
        set body to domain
        if ends_with(body, ".") then
            set body to text.slice(body, 0, length(body) - 1)
        end
        set output to []
        set labels to split(body, ".")
        for each label in labels
            set raw to bytes_from_text(label)
            set output to push(output, length(raw))
            for each value in raw
                set output to push(output, value)
            end
        end
        give back push(output, 0)
    end

    to slice_bytes(wire, start, count)
        set slice_output to []
        set slice_index to 0
        while slice_index < count
            set slice_output to push(slice_output, wire[start + slice_index])
            set slice_index to slice_index + 1
        end
        give back slice_output
    end

    to canonical_wire(wire)
        if not is_list(wire) then
            give back nothing
        end
        if length(wire) > DNS_MAX_WIRE_BYTES then
            give back nothing
        end
        set cw_canonical to []
        set cw_check_index to 0
        while cw_check_index < length(wire)
            set cw_check_byte to wire[cw_check_index]
            if not is_finite_number(cw_check_byte) then
                give back nothing
            end
            if not (floor(cw_check_byte) is cw_check_byte) then
                give back nothing
            end
            if cw_check_byte < 0 or cw_check_byte > 255 then
                give back nothing
            end
            if cw_check_byte is 0 then
                set cw_canonical to push(cw_canonical, 0)
            else
                set cw_canonical to push(cw_canonical, floor(cw_check_byte))
            end
            set cw_check_index to cw_check_index + 1
        end
        give back cw_canonical
    end

    to wire_bytes_are_valid(wire)
        give back not (canonical_wire(wire) is nothing)
    end

    to field_of(record, name, fallback)
        if not is_record(record) then
            give back fallback
        end
        set lookup_names to keys(record)
        set lookup_values to values(record)
        set lookup_index to 0
        while lookup_index < length(lookup_names)
            if lookup_names[lookup_index] is name then
                give back lookup_values[lookup_index]
            end
            set lookup_index to lookup_index + 1
        end
        give back fallback
    end

    to record_has_field(record, name)
        if not is_record(record) then
            give back no
        end
        set has_names to keys(record)
        set has_index to 0
        while has_index < length(has_names)
            if has_names[has_index] is name then
                give back yes
            end
            set has_index to has_index + 1
        end
        give back no
    end

    to field_any(record, names, fallback)
        set alias_index to 0
        while alias_index < length(names)
            set alias_name to names[alias_index]
            if record_has_field(record, alias_name) then
                give back field_of(record, alias_name, nothing)
            end
            set alias_index to alias_index + 1
        end
        give back fallback
    end

    to wire_is_canonical_bytes(wire)
        if not is_list(wire) then
            give back no
        end
        if length(wire) > DNS_MAX_WIRE_BYTES then
            give back no
        end
        set wcb_index to 0
        while wcb_index < length(wire)
            set wcb_byte to wire[wcb_index]
            if not is_finite_number(wcb_byte) then
                give back no
            end
            if not (floor(wcb_byte) is wcb_byte) then
                give back no
            end
            if wcb_byte < 0 or wcb_byte > 255 then
                give back no
            end
            set wcb_index to wcb_index + 1
        end
        give back yes
    end

    to wire_lists_equal(left, right)
        if not is_list(left) or not is_list(right) then
            give back no
        end
        if not (length(left) is length(right)) then
            give back no
        end
        set wle_index to 0
        while wle_index < length(left)
            if not (left[wle_index] is right[wle_index]) then
                give back no
            end
            set wle_index to wle_index + 1
        end
        give back yes
    end

    to parse_canonical_offset_key(key)
        if not is_text(key) then
            give back nothing
        end
        set pco_raw to bytes_from_text(key)
        if length(pco_raw) < 1 or length(pco_raw) > 5 then
            give back nothing
        end
        set pco_value to 0
        set pco_index to 0
        while pco_index < length(pco_raw)
            set pco_byte to pco_raw[pco_index]
            if not is_digit_byte(pco_byte) then
                give back nothing
            end
            set pco_value to pco_value * 10 + (pco_byte - 48)
            if pco_value > DNS_MAX_WIRE_BYTES then
                give back nothing
            end
            set pco_index to pco_index + 1
        end
        if not (to_text(pco_value) is key) then
            give back nothing
        end
        give back pco_value
    end

    to context_runtime_is_valid(ctx)
        if not is_record(ctx) then
            give back no
        end
        for each ctxval_name in ["wire", "boundaries", "work", "expanded", "min_offset", "strict", "collect_boundaries", "boundaries_sealed"]
            if not record_has_field(ctx, ctxval_name) then
                give back no
            end
        end
        if not is_list(ctx.wire) then
            give back no
        end
        if not is_record(ctx.boundaries) then
            give back no
        end
        if not is_finite_number(ctx.work) then
            give back no
        end
        if not (floor(ctx.work) is ctx.work) then
            give back no
        end
        if ctx.work < 0 or ctx.work > DNS_MAX_DECODE_WORK then
            give back no
        end
        if not is_finite_number(ctx.expanded) then
            give back no
        end
        if not (floor(ctx.expanded) is ctx.expanded) then
            give back no
        end
        if ctx.expanded < 0 or ctx.expanded > DNS_MAX_EXPANDED_BYTES then
            give back no
        end
        if not is_finite_number(ctx.min_offset) then
            give back no
        end
        if not (floor(ctx.min_offset) is ctx.min_offset) then
            give back no
        end
        if ctx.min_offset < 0 or ctx.min_offset > length(ctx.wire) then
            give back no
        end
        if not (ctx.strict is yes or ctx.strict is no) then
            give back no
        end
        if not (ctx.collect_boundaries is yes or ctx.collect_boundaries is no) then
            give back no
        end
        if not (ctx.boundaries_sealed is yes or ctx.boundaries_sealed is no) then
            give back no
        end
        give back yes
    end

    to context_is_valid(ctx)
        if not context_runtime_is_valid(ctx) then
            give back no
        end
        if not wire_is_canonical_bytes(ctx.wire) then
            give back no
        end
        if not (ctx.strict is yes) then
            give back no
        end
        if not (ctx.collect_boundaries is no) then
            give back no
        end
        if not (ctx.boundaries_sealed is yes) then
            give back no
        end
        give back context_boundaries_are_valid(ctx)
    end

    to valid_offset_value(offset, maximum)
        if not is_finite_number(offset) then
            give back no
        end
        if not (floor(offset) is offset) then
            give back no
        end
        if offset < 0 or offset > maximum then
            give back no
        end
        give back yes
    end

    to new_decode_context(wire, min_offset)
        set ndc_canonical to canonical_wire(wire)
        if ndc_canonical is nothing then
            give back nothing
        end
        if not valid_offset_value(min_offset, length(ndc_canonical)) then
            give back nothing
        end
        set ndc_safe_min to 0
        if not (min_offset is 0) then
            set ndc_safe_min to floor(min_offset)
        end
        give back {
            wire: ndc_canonical,
            boundaries: collections.defaultdict(no),
            work: DNS_MAX_DECODE_WORK,
            expanded: DNS_MAX_EXPANDED_BYTES,
            min_offset: ndc_safe_min,
            strict: yes,
            collect_boundaries: yes,
            boundaries_sealed: no
        }
    end

    to context_with_bounds(ctx, boundaries, work, expanded)
        give back {
            wire: ctx.wire,
            boundaries: boundaries,
            work: work,
            expanded: expanded,
            min_offset: ctx.min_offset,
            strict: ctx.strict,
            collect_boundaries: ctx.collect_boundaries,
            boundaries_sealed: ctx.boundaries_sealed
        }
    end

    to context_register(ctx, offset)
        if not context_runtime_is_valid(ctx) then
            give back nothing
        end
        if not valid_offset_value(offset, length(ctx.wire)) then
            give back nothing
        end
        if ctx.work < 1 then
            give back context_with_bounds(ctx, ctx.boundaries, -1, ctx.expanded)
        end
        // Sealed/cached decode contexts are read-only: never learn boundaries during decode.
        if ctx.boundaries_sealed or not ctx.collect_boundaries then
            give back context_with_bounds(ctx, ctx.boundaries, ctx.work - 1, ctx.expanded)
        end
        set boundary_key to to_text(offset)
        if collections.get(ctx.boundaries, boundary_key).value is yes then
            give back context_with_bounds(ctx, ctx.boundaries, ctx.work - 1, ctx.expanded)
        end
        // Scan-only copy-on-write registration: returns a new boundary map so no
        // existing context (including any cached/sealed one) is ever mutated.
        set next_boundaries to collections.put(ctx.boundaries, boundary_key, yes)
        give back context_with_bounds(ctx, next_boundaries, ctx.work - 1, ctx.expanded)
    end

    to context_is_boundary(ctx, offset)
        if not context_runtime_is_valid(ctx) then
            give back no
        end
        if not valid_offset_value(offset, length(ctx.wire)) then
            give back no
        end
        if offset < ctx.min_offset then
            give back no
        end
        if collections.get(ctx.boundaries, to_text(offset)).value is yes then
            give back yes
        end
        give back no
    end

    to context_spend_work(ctx, units)
        if ctx.work < units then
            give back context_with_bounds(ctx, ctx.boundaries, -1, ctx.expanded)
        end
        give back context_with_bounds(ctx, ctx.boundaries, ctx.work - units, ctx.expanded)
    end

    to context_spend_expanded(ctx, units)
        if ctx.expanded < units then
            give back context_with_bounds(ctx, ctx.boundaries, ctx.work, -1)
        end
        give back context_with_bounds(ctx, ctx.boundaries, ctx.work, ctx.expanded - units)
    end

    to decode_name_ctx_canonical(wire, start, ctx)
        set dec_position to start
        set dec_labels to []
        set dec_next_offset to nothing
        set dec_ok to yes
        set dec_visited to collections.defaultdict(no)
        set dec_done to no
        set dec_expanded_length to 1
        set dec_pointer_hops to 0
        set dec_ctx to ctx
        while dec_ok and not dec_done
            if dec_ctx.work < 1 then
                set dec_ok to no
            else
                set dec_ctx to context_spend_work(dec_ctx, 1)
                if dec_position < 0 or dec_position >= length(wire) then
                    set dec_ok to no
                else
                    set dec_visit_key to to_text(dec_position)
                    if collections.get(dec_visited, dec_visit_key).value is yes then
                        set dec_ok to no
                    else
                        set dec_visited to collections.put(dec_visited, dec_visit_key, yes)
                        // Decode is strictly read-only with respect to cached/sealed
                        // boundary registries: only scan-built, unsealed contexts may
                        // learn new boundaries, and collections.put() is copy-on-write.
                        if dec_ctx.boundaries_sealed or not dec_ctx.collect_boundaries then
                            set dec_ctx to context_spend_work(dec_ctx, 1)
                        else
                            set dec_ctx to context_register(dec_ctx, dec_position)
                        end
                        if dec_ctx.work < 0 then
                            set dec_ok to no
                        else
                            set dec_marker to wire[dec_position]
                            if dec_marker is 0 then
                                if dec_next_offset is nothing then
                                    set dec_next_offset to dec_position + 1
                                end
                                set dec_done to yes
                            else
                                if dec_marker >= 192 then
                                    if dec_pointer_hops >= DNS_MAX_POINTER_HOPS then
                                        set dec_ok to no
                                    else
                                        if dec_position + 1 >= length(wire) then
                                            set dec_ok to no
                                        else
                                            set dec_target to (dec_marker - 192) * 256 + wire[dec_position + 1]
                                            if dec_target >= dec_position then
                                                set dec_ok to no
                                            else
                                                if dec_target < dec_ctx.min_offset then
                                                    set dec_ok to no
                                                else
                                                    if dec_target >= length(wire) then
                                                        set dec_ok to no
                                                    else
                                                        if not context_is_boundary(dec_ctx, dec_target) then
                                                            set dec_ok to no
                                                        else
                                                            if collections.get(dec_visited, to_text(dec_target)).value is yes then
                                                                set dec_ok to no
                                                            else
                                                                set dec_pointer_hops to dec_pointer_hops + 1
                                                                if dec_next_offset is nothing then
                                                                    set dec_next_offset to dec_position + 2
                                                                end
                                                                set dec_position to dec_target
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                else
                                    if dec_marker > 63 then
                                        set dec_ok to no
                                    else
                                        if dec_position + 1 + dec_marker > length(wire) then
                                            set dec_ok to no
                                        else
                                            set dec_label_size to 1 + dec_marker
                                            if dec_expanded_length + dec_label_size > 255 then
                                                set dec_ok to no
                                            else
                                                set dec_label to slice_bytes(wire, dec_position + 1, dec_marker)
                                                if not wire_label_bytes_are_valid(dec_label) then
                                                    set dec_ok to no
                                                else
                                                    if length(dec_label) is 1 and dec_label[0] is 42 and length(dec_labels) > 0 then
                                                        set dec_ok to no
                                                    else
                                                        set dec_ctx to context_spend_expanded(dec_ctx, dec_label_size)
                                                        if dec_ctx.expanded < 0 then
                                                            set dec_ok to no
                                                        else
                                                            set dec_expanded_length to dec_expanded_length + dec_label_size
                                                            set dec_labels to push(dec_labels, dec_label)
                                                            set dec_position to dec_position + dec_label_size
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if dec_ok and not (dec_next_offset is nothing) then
            give back {ok: yes, labels: dec_labels, next_offset: dec_next_offset, ctx: dec_ctx}
        end
        give back {ok: no, labels: [], next_offset: start, ctx: ctx}
    end

    to decode_name_ctx(wire, start, ctx)
        set dname_canonical to canonical_wire(wire)
        if dname_canonical is nothing then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not context_is_valid(ctx) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not wire_lists_equal(ctx.wire, dname_canonical) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not valid_offset_value(start, length(dname_canonical)) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        set dname_start to 0
        if not (start is 0) then
            set dname_start to floor(start)
        end
        if dname_start < ctx.min_offset then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        give back decode_name_ctx_canonical(dname_canonical, dname_start, ctx)
    end

    to scan_name_sequence_checked(wire, base, ctx)
        set scan_ctx to ctx
        set scan_pos to base
        set scan_steps to 0
        while scan_pos >= 0 and scan_pos < length(wire) and scan_steps < DNS_MAX_NAME_COUNT
            set scan_result to decode_name_ctx_canonical(wire, scan_pos, scan_ctx)
            if not scan_result.ok then
                give back nothing
            end
            set scan_ctx to scan_result.ctx
            if scan_result.next_offset <= scan_pos then
                give back nothing
            end
            set scan_pos to scan_result.next_offset
            set scan_steps to scan_steps + 1
        end
        if scan_pos < length(wire) then
            give back nothing
        end
        give back context_register(scan_ctx, scan_pos)
    end

    to scan_name_sequence(wire, base, ctx)
        set sns_canonical to canonical_wire(wire)
        if sns_canonical is nothing then
            give back nothing
        end
        if not context_runtime_is_valid(ctx) then
            give back nothing
        end
        if not wire_lists_equal(ctx.wire, sns_canonical) then
            give back nothing
        end
        if not valid_offset_value(base, length(sns_canonical)) then
            give back nothing
        end
        give back scan_name_sequence_checked(sns_canonical, base, ctx)
    end

    // Canonical mode allowlist at every API boundary: aliases are normalized
    // before validation and before LRU cache lookup so "raw"/"name" and
    // "packet"/"header" share one canonical key and unknown modes fail closed.
    to normalize_mode(mode)
        if mode is nothing then
            give back "auto"
        end
        if not is_text(mode) then
            give back "invalid"
        end
        if mode is "header" or mode is "packet" then
            give back "header"
        end
        if mode is "name" or mode is "raw" then
            give back "name"
        end
        give back "invalid"
    end

    to context_accepts_mode(mode, wanted)
        set normalized to normalize_mode(mode)
        set normalized_wanted to normalize_mode(wanted)
        if normalized is "invalid" or normalized_wanted is "invalid" then
            give back no
        end
        if normalized_wanted is "auto" then
            give back no
        end
        if normalized is "auto" then
            give back yes
        end
        give back normalized is normalized_wanted
    end

    to context_boundaries_are_valid(ctx)
        if not context_runtime_is_valid(ctx) then
            give back no
        end
        set boundary_seen to collections.defaultdict(no)
        set boundary_raw_entries to field_of(ctx.boundaries, "entries", nothing)
        if boundary_raw_entries is nothing then
            set boundary_keys to keys(ctx.boundaries)
            set boundary_values to values(ctx.boundaries)
            if not (length(boundary_keys) is length(boundary_values)) then
                give back no
            end
            set boundary_index to 0
            while boundary_index < length(boundary_keys)
                set boundary_key to boundary_keys[boundary_index]
                set boundary_value to boundary_values[boundary_index]
                if not (boundary_value is yes) then
                    give back no
                end
                set parsed_boundary to parse_canonical_offset_key(boundary_key)
                if parsed_boundary is nothing then
                    give back no
                end
                if parsed_boundary < ctx.min_offset or parsed_boundary > length(ctx.wire) then
                    give back no
                end
                if collections.get(boundary_seen, boundary_key).value is yes then
                    give back no
                end
                set boundary_seen to collections.put(boundary_seen, boundary_key, yes)
                set boundary_index to boundary_index + 1
            end
            give back yes
        end
        if not is_list(boundary_raw_entries) then
            give back no
        end
        set boundary_index to 0
        while boundary_index < length(boundary_raw_entries)
            set boundary_entry to boundary_raw_entries[boundary_index]
            if not is_list(boundary_entry) then
                give back no
            end
            if not (length(boundary_entry) is 2) then
                give back no
            end
            set boundary_key to boundary_entry[0]
            set boundary_value to boundary_entry[1]
            if not (boundary_value is yes) then
                give back no
            end
            set parsed_boundary to parse_canonical_offset_key(boundary_key)
            if parsed_boundary is nothing then
                give back no
            end
            if parsed_boundary < ctx.min_offset or parsed_boundary > length(ctx.wire) then
                give back no
            end
            if collections.get(boundary_seen, boundary_key).value is yes then
                give back no
            end
            set boundary_seen to collections.put(boundary_seen, boundary_key, yes)
            set boundary_index to boundary_index + 1
        end
        give back yes
    end

    to context_reset_budgets(ctx)
        if not context_runtime_is_valid(ctx) then
            give back nothing
        end
        if not context_boundaries_are_valid(ctx) then
            give back nothing
        end
        // Sealed contexts are used by cached decodes: fresh budgets, but boundaries
        // remain the immutable scan-built map and are never mutated during decode.
        // collections.put() is copy-on-write, so sharing the scan-built boundary map
        // with cached sealed contexts cannot let any decode mutate that map (or any
        // other context's view of it).
        set reset_ctx to context_with_bounds(ctx, ctx.boundaries, DNS_MAX_DECODE_WORK, DNS_MAX_EXPANDED_BYTES)
        give back {
            wire: reset_ctx.wire,
            boundaries: reset_ctx.boundaries,
            work: reset_ctx.work,
            expanded: reset_ctx.expanded,
            min_offset: reset_ctx.min_offset,
            strict: yes,
            collect_boundaries: no,
            boundaries_sealed: yes
        }
    end

    to escape_wire_label(raw)
        set escaped_bytes to []
        set escape_index to 0
        while escape_index < length(raw)
            set escape_byte to raw[escape_index]
            if escape_byte is 46 then
                set escaped_bytes to push(escaped_bytes, 92)
                set escaped_bytes to push(escaped_bytes, 46)
            else
                if escape_byte is 92 then
                    set escaped_bytes to push(escaped_bytes, 92)
                    set escaped_bytes to push(escaped_bytes, 92)
                else
                    if escape_byte >= 33 and escape_byte <= 126 then
                        set escaped_bytes to push(escaped_bytes, escape_byte)
                    else
                        set escaped_bytes to push(escaped_bytes, 92)
                        set escaped_bytes to push(escaped_bytes, 48 + floor(escape_byte / 100))
                        set escaped_bytes to push(escaped_bytes, 48 + floor(escape_byte / 10) % 10)
                        set escaped_bytes to push(escaped_bytes, 48 + escape_byte % 10)
                    end
                end
            end
            set escape_index to escape_index + 1
        end
        give back bytes_text(escaped_bytes)
    end

    to name_text_from_labels(labels)
        if not is_list(labels) then
            give back nothing
        end
        set ntfl_parts to []
        set ntfl_used_wire to 1
        set ntfl_label_index to 0
        for each ntfl_label in labels
            if not is_list(ntfl_label) then
                give back nothing
            end
            set ntfl_raw to canonical_wire(ntfl_label)
            if ntfl_raw is nothing then
                give back nothing
            end
            if not wire_label_bytes_are_valid(ntfl_raw) then
                give back nothing
            end
            if length(ntfl_raw) is 1 and ntfl_raw[0] is 42 and ntfl_label_index > 0 then
                give back nothing
            end
            set ntfl_used_wire to ntfl_used_wire + length(ntfl_raw) + 1
            if ntfl_used_wire > 255 then
                give back nothing
            end
            set ntfl_parts to push(ntfl_parts, escape_wire_label(ntfl_raw))
            set ntfl_label_index to ntfl_label_index + 1
        end
        if length(ntfl_parts) is 0 then
            give back "."
        end
        give back join(ntfl_parts, ".")
    end

    to read_u16(wire, offset)
        if offset < 0 or offset + 1 >= length(wire) then
            give back nothing
        end
        give back wire[offset] * 256 + wire[offset + 1]
    end

    to read_u32(wire, offset)
        if offset < 0 or offset + 3 >= length(wire) then
            give back nothing
        end
        give back wire[offset] * 16777216 + wire[offset + 1] * 65536 + wire[offset + 2] * 256 + wire[offset + 3]
    end

    to rdata_type_is(record_type, candidates)
        set candidate_index to 0
        while candidate_index < length(candidates)
            if record_type is candidates[candidate_index] then
                give back yes
            end
            set candidate_index to candidate_index + 1
        end
        give back no
    end

    to parse_rdata_name(wire, position, data_end, ctx)
        if position < 0 or position >= data_end then
            give back nothing
        end
        set result to decode_name_ctx_canonical(wire, position, ctx)
        if not result.ok then
            give back nothing
        end
        if result.next_offset <= position or result.next_offset > data_end then
            give back nothing
        end
        give back {
            name: name_text_from_labels(result.labels),
            labels: result.labels,
            next_offset: result.next_offset,
            ctx: result.ctx
        }
    end

    to skip_character_string(wire, position, limit)
        if position < 0 or position >= limit then
            give back nothing
        end
        set string_length to wire[position]
        if position + 1 + string_length > limit then
            give back nothing
        end
        give back position + 1 + string_length
    end

    to parse_uncompressed_rdata_name(wire, position, data_end, ctx)
        if position < 0 or position >= data_end then
            give back nothing
        end
        set check_pos to position
        set check_done to no
        set check_valid to no
        while check_pos < data_end and not check_done
            set check_marker to wire[check_pos]
            if check_marker is 0 then
                set check_valid to yes
                set check_done to yes
            else
                if check_marker > 63 then
                    give back nothing
                end
                set check_pos to check_pos + 1 + check_marker
                if check_pos > data_end then
                    give back nothing
                end
            end
        end
        if not check_valid then
            give back nothing
        end
        give back parse_rdata_name(wire, position, data_end, ctx)
    end

    to validate_nxt_bitmap(wire, position, data_end)
        if position < 0 or position >= data_end then
            give back no
        end
        set bitmap_length to data_end - position
        if bitmap_length < 1 then
            give back no
        end
        if bitmap_length > 16 then
            give back no
        end
        if wire[data_end - 1] is 0 then
            give back no
        end
        set bitmap_index to position
        set has_bit to no
        while bitmap_index < data_end
            if not (wire[bitmap_index] is 0) then
                set has_bit to yes
            end
            set bitmap_index to bitmap_index + 1
        end
        if not has_bit then
            give back no
        end
        give back yes
    end

    to validate_nsec_bitmap(wire, position, data_end)
        if position < 0 or position >= data_end then
            give back no
        end
        set nsec_pos to position
        set previous_window to -1
        while nsec_pos < data_end
            if nsec_pos + 2 > data_end then
                give back no
            end
            set nsec_window to wire[nsec_pos]
            set nsec_length to wire[nsec_pos + 1]
            if nsec_length < 1 or nsec_length > 32 then
                give back no
            end
            if nsec_pos + 2 + nsec_length > data_end then
                give back no
            end
            if nsec_window <= previous_window then
                give back no
            end
            set bitmap_end to nsec_pos + 2 + nsec_length
            if wire[bitmap_end - 1] is 0 then
                give back no
            end
            set bitmap_index to nsec_pos + 2
            set has_bit to no
            while bitmap_index < bitmap_end
                if not (wire[bitmap_index] is 0) then
                    set has_bit to yes
                end
                set bitmap_index to bitmap_index + 1
            end
            if not has_bit then
                give back no
            end
            set previous_window to nsec_window
            set nsec_pos to bitmap_end
        end
        if not (nsec_pos is data_end) then
            give back no
        end
        give back yes
    end

    to parse_svcb_mandatory_keys(wire, position, data_end)
        set value_length to data_end - position
        if value_length < 2 or not (value_length % 2 is 0) then
            give back nothing
        end
        set keys to []
        set pos to position
        set previous to -1
        while pos < data_end
            if pos + 2 > data_end then
                give back nothing
            end
            set key to read_u16(wire, pos)
            if key is nothing then
                give back nothing
            end
            if key is 0 or key <= previous then
                give back nothing
            end
            set keys to push(keys, key)
            set previous to key
            set pos to pos + 2
        end
        if not (pos is data_end) then
            give back nothing
        end
        give back keys
    end

    to validate_svcb_alpn(wire, position, data_end)
        if position >= data_end then
            give back no
        end
        set pos to position
        while pos < data_end
            set id_length to wire[pos]
            if id_length < 1 then
                give back no
            end
            if pos + 1 + id_length > data_end then
                give back no
            end
            set pos to pos + 1 + id_length
        end
        if not (pos is data_end) then
            give back no
        end
        give back yes
    end

    to validate_ech_config_extensions(wire, position, data_end)
        if position < 0 or position > data_end then
            give back no
        end
        set vece_pos to position
        while vece_pos < data_end
            if vece_pos + 4 > data_end then
                give back no
            end
            set vece_extension_length to read_u16(wire, vece_pos + 2)
            if vece_extension_length is nothing then
                give back no
            end
            set vece_next to vece_pos + 4 + vece_extension_length
            if vece_next > data_end then
                give back no
            end
            set vece_pos to vece_next
        end
        if not (vece_pos is data_end) then
            give back no
        end
        give back yes
    end

    to validate_ech_config_entry(wire, position, data_end)
        if position < 0 or position >= data_end then
            give back no
        end
        set vec_pos to position
        // config_id (uint8)
        set vec_pos to vec_pos + 1
        if vec_pos + 2 > data_end then
            give back no
        end
        set vec_kem_id to read_u16(wire, vec_pos)
        if vec_kem_id is nothing then
            give back no
        end
        if vec_kem_id < 1 then
            give back no
        end
        set vec_pos to vec_pos + 2
        // public_key: uint16 length-prefixed non-empty opaque vector
        if vec_pos + 2 > data_end then
            give back no
        end
        set vec_public_key_length to read_u16(wire, vec_pos)
        if vec_public_key_length is nothing then
            give back no
        end
        if vec_public_key_length < 1 then
            give back no
        end
        set vec_pos to vec_pos + 2 + vec_public_key_length
        if vec_pos > data_end then
            give back no
        end
        // cipher_suites: uint16 length-prefixed vector of 2x uint16 suites
        if vec_pos + 2 > data_end then
            give back no
        end
        set vec_suites_length to read_u16(wire, vec_pos)
        if vec_suites_length is nothing then
            give back no
        end
        if vec_suites_length < 4 or not (vec_suites_length % 4 is 0) then
            give back no
        end
        set vec_pos to vec_pos + 2
        if vec_pos + vec_suites_length > data_end then
            give back no
        end
        set vec_suites_end to vec_pos + vec_suites_length
        while vec_pos < vec_suites_end
            set vec_kdf_id to read_u16(wire, vec_pos)
            set vec_aead_id to read_u16(wire, vec_pos + 2)
            if vec_kdf_id is nothing or vec_aead_id is nothing then
                give back no
            end
            if vec_kdf_id < 1 or vec_aead_id < 1 then
                give back no
            end
            set vec_pos to vec_pos + 4
        end
        // maximum_name_length (uint8)
        if vec_pos + 1 > data_end then
            give back no
        end
        set vec_pos to vec_pos + 1
        // extensions: uint16 length-prefixed vector of extension TLVs
        if vec_pos + 2 > data_end then
            give back no
        end
        set vec_extensions_length to read_u16(wire, vec_pos)
        if vec_extensions_length is nothing then
            give back no
        end
        set vec_pos to vec_pos + 2
        set vec_extensions_end to vec_pos + vec_extensions_length
        if vec_extensions_end > data_end then
            give back no
        end
        if not validate_ech_config_extensions(wire, vec_pos, vec_extensions_end) then
            give back no
        end
        set vec_pos to vec_extensions_end
        give back vec_pos is data_end
    end

    to validate_svcb_ech_config_list(wire, value_start, value_end)
        set list_length to value_end - value_start
        if list_length < 2 then
            give back no
        end
        set declared_length to read_u16(wire, value_start)
        if declared_length is nothing then
            give back no
        end
        if not (declared_length + 2 is list_length) then
            give back no
        end
        set pos to value_start + 2
        while pos < value_end
            if pos + 4 > value_end then
                give back no
            end
            set config_version to read_u16(wire, pos)
            set entry_length to read_u16(wire, pos + 2)
            if config_version is nothing or entry_length is nothing then
                give back no
            end
            if not (config_version is 65037) then
                give back no
            end
            if entry_length < 1 then
                give back no
            end
            set contents_start to pos + 4
            set next_pos to contents_start + entry_length
            if next_pos > value_end then
                give back no
            end
            if not validate_ech_config_entry(wire, contents_start, next_pos) then
                give back no
            end
            set pos to next_pos
        end
        if not (pos is value_end) then
            give back no
        end
        give back yes
    end

    to validate_svcb_param_value(wire, key, value_start, value_end)
        set value_length to value_end - value_start
        if key is 1 then
            give back validate_svcb_alpn(wire, value_start, value_end)
        end
        if key is 2 then
            give back value_length is 0
        end
        if key is 3 then
            give back value_length is 2
        end
        if key is 4 then
            if value_length < 4 or not (value_length % 4 is 0) then
                give back no
            end
            give back yes
        end
        if key is 5 then
            give back validate_svcb_ech_config_list(wire, value_start, value_end)
        end
        if key is 6 then
            if value_length < 16 or not (value_length % 16 is 0) then
                give back no
            end
            give back yes
        end
        give back yes
    end

    to validate_svcb_params(wire, position, data_end, priority)
        if position < 0 or position > data_end then
            give back no
        end
        if priority is 0 then
            if not (position is data_end) then
                give back no
            end
            give back yes
        end
        set svcb_pos to position
        set previous_key to -1
        set present_keys to collections.defaultdict(no)
        set mandatory_keys to []
        while svcb_pos < data_end
            if svcb_pos + 4 > data_end then
                give back no
            end
            set svcb_key to read_u16(wire, svcb_pos)
            set svcb_length to read_u16(wire, svcb_pos + 2)
            if svcb_key is nothing or svcb_length is nothing then
                give back no
            end
            if svcb_key <= previous_key then
                give back no
            end
            set value_start to svcb_pos + 4
            set value_end to value_start + svcb_length
            if value_end > data_end then
                give back no
            end
            if svcb_key is 0 then
                set parsed_mandatory to parse_svcb_mandatory_keys(wire, value_start, value_end)
                if parsed_mandatory is nothing then
                    give back no
                end
                set mandatory_keys to parsed_mandatory
            else
                if not validate_svcb_param_value(wire, svcb_key, value_start, value_end) then
                    give back no
                end
            end
            set present_keys to collections.put(present_keys, to_text(svcb_key), yes)
            set previous_key to svcb_key
            set svcb_pos to value_end
        end
        if not (svcb_pos is data_end) then
            give back no
        end
        for each mandatory_key in mandatory_keys
            if not (collections.get(present_keys, to_text(mandatory_key)).value is yes) then
                give back no
            end
        end
        give back yes
    end

    to validate_tkey_tail(wire, position, data_end)
        if position < 0 or position + 14 > data_end then
            give back no
        end
        set key_length to read_u16(wire, position + 12)
        if key_length is nothing then
            give back no
        end
        set key_end to position + 14 + key_length
        if key_end > data_end or key_end + 2 > data_end then
            give back no
        end
        set other_length to read_u16(wire, key_end)
        if other_length is nothing then
            give back no
        end
        if not (key_end + 2 + other_length is data_end) then
            give back no
        end
        give back yes
    end

    to validate_tsig_tail(wire, position, data_end)
        if position < 0 or position + 10 > data_end then
            give back no
        end
        set mac_length to read_u16(wire, position + 8)
        if mac_length is nothing then
            give back no
        end
        set mac_end to position + 10 + mac_length
        if mac_end > data_end or mac_end + 6 > data_end then
            give back no
        end
        set other_length to read_u16(wire, mac_end + 4)
        if other_length is nothing then
            give back no
        end
        if not (mac_end + 6 + other_length is data_end) then
            give back no
        end
        give back yes
    end

    to rdata_type_has_name_fields(record_type)
        give back rdata_type_is(record_type, [2, 3, 4, 5, 6, 7, 8, 9, 12, 14, 15, 17, 18, 21, 23, 24, 26, 30, 33, 35, 36, 38, 39, 45, 46, 47, 55, 58, 64, 65, 66, 107, 249, 250, 260])
    end

    to rdata_type_requires_validation(record_type)
        give back rdata_type_is(record_type, [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 23, 24, 25, 26, 27, 28, 29, 30, 33, 35, 36, 37, 38, 39, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 99, 104, 105, 106, 107, 108, 109, 249, 250, 256, 257, 258, 260, 261, 32768, 32769])
    end

    to validate_character_string_sequence(wire, position, data_end, min_count, max_count)
        if position < 0 or position > data_end then
            give back no
        end
        set vcss_pos to position
        set vcss_count to 0
        while vcss_pos < data_end
            set vcss_next to skip_character_string(wire, vcss_pos, data_end)
            if vcss_next is nothing then
                give back no
            end
            set vcss_pos to vcss_next
            set vcss_count to vcss_count + 1
        end
        if not (vcss_pos is data_end) then
            give back no
        end
        if vcss_count < min_count then
            give back no
        end
        if max_count >= 0 and vcss_count > max_count then
            give back no
        end
        give back yes
    end

    to validate_opt_options(wire, position, data_end)
        if position < 0 or position > data_end then
            give back no
        end
        set voo_pos to position
        while voo_pos < data_end
            if voo_pos + 4 > data_end then
                give back no
            end
            set voo_length to read_u16(wire, voo_pos + 2)
            if voo_length is nothing then
                give back no
            end
            set voo_end to voo_pos + 4 + voo_length
            if voo_end > data_end then
                give back no
            end
            set voo_pos to voo_end
        end
        if not (voo_pos is data_end) then
            give back no
        end
        give back yes
    end

    to validate_nsec3_rdata(wire, position, data_end)
        if position < 0 or position + 5 > data_end then
            give back no
        end
        if not (wire[position] is 1) then
            give back no
        end
        if wire[position + 1] > 1 then
            give back no
        end
        set vn3_salt_length to wire[position + 4]
        set vn3_pos to position + 5 + vn3_salt_length
        if vn3_pos >= data_end then
            give back no
        end
        set vn3_hash_length to wire[vn3_pos]
        if vn3_hash_length < 1 then
            give back no
        end
        set vn3_pos to vn3_pos + 1 + vn3_hash_length
        if vn3_pos >= data_end then
            give back no
        end
        give back validate_nsec_bitmap(wire, vn3_pos, data_end)
    end

    to validate_nsec3param_rdata(wire, position, data_end)
        if position < 0 or position + 5 > data_end then
            give back no
        end
        if not (wire[position] is 1) then
            give back no
        end
        if not (wire[position + 1] is 0) then
            give back no
        end
        set vn3p_salt_length to wire[position + 4]
        if not (position + 5 + vn3p_salt_length is data_end) then
            give back no
        end
        give back yes
    end

    to apl_host_bits_are_zero(wire, address_start, prefix_length, address_length)
        if address_length < 1 or prefix_length % 8 is 0 then
            give back yes
        end
        set host_bits to 8 - (prefix_length % 8)
        set modulus to 1
        set bit_index to 0
        while bit_index < host_bits
            set modulus to modulus * 2
            set bit_index to bit_index + 1
        end
        set last_byte to wire[address_start + address_length - 1]
        give back last_byte % modulus is 0
    end

    to validate_apl_rdata(wire, position, data_end)
        if position < 0 or position > data_end then
            give back no
        end
        set vapl_pos to position
        while vapl_pos < data_end
            if vapl_pos + 4 > data_end then
                give back no
            end
            set vapl_family to read_u16(wire, vapl_pos)
            if vapl_family is nothing then
                give back no
            end
            set vapl_prefix to wire[vapl_pos + 2]
            set vapl_length to wire[vapl_pos + 3] % 128
            set vapl_max_prefix to 0
            if vapl_family is 1 then
                set vapl_max_prefix to 32
            else
                if vapl_family is 2 then
                    set vapl_max_prefix to 128
                else
                    give back no
                end
            end
            if vapl_prefix > vapl_max_prefix then
                give back no
            end
            set expected_octets to floor((vapl_prefix + 7) / 8)
            if not (vapl_length is expected_octets) then
                give back no
            end
            set vapl_address_start to vapl_pos + 4
            if vapl_address_start + vapl_length > data_end then
                give back no
            end
            if not apl_host_bits_are_zero(wire, vapl_address_start, vapl_prefix, vapl_length) then
                give back no
            end
            set vapl_pos to vapl_address_start + vapl_length
        end
        if not (vapl_pos is data_end) then
            give back no
        end
        give back yes
    end

    to dnssec_algorithm_is_valid(algorithm)
        if not is_finite_number(algorithm) then
            give back no
        end
        if not (floor(algorithm) is algorithm) then
            give back no
        end
        give back rdata_type_is(algorithm, [1, 2, 3, 5, 6, 7, 8, 10, 12, 13, 14, 15, 16, 17, 23, 252, 253, 254])
    end

    to dnssec_key_minimum_bytes(algorithm)
        if algorithm is 12 or algorithm is 13 or algorithm is 17 or algorithm is 23 then
            give back 64
        end
        if algorithm is 14 then
            give back 96
        end
        if algorithm is 15 then
            give back 32
        end
        if algorithm is 16 then
            give back 57
        end
        give back 1
    end

    to validate_dnssec_key_rdata(wire, position, data_end, record_type)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vdk_flags to read_u16(wire, position)
        if vdk_flags is nothing then
            give back no
        end
        if not (wire[position + 2] is 3) then
            give back no
        end
        set vdk_algorithm to wire[position + 3]
        if not dnssec_algorithm_is_valid(vdk_algorithm) then
            give back no
        end
        if record_type is 48 or record_type is 60 then
            // RFC 4034: only Zone Key (0x0100) and SEP (0x0001) bits are defined.
            set vdk_allowed to (floor(vdk_flags / 256) % 2) * 256 + (vdk_flags % 2)
            if not (vdk_allowed is vdk_flags) then
                give back no
            end
        end
        set vdk_key_length to data_end - (position + 4)
        if vdk_key_length < dnssec_key_minimum_bytes(vdk_algorithm) then
            give back no
        end
        give back yes
    end

    to ds_digest_length(digest_type)
        if digest_type is 1 then
            give back 20
        end
        if digest_type is 2 then
            give back 32
        end
        if digest_type is 3 then
            give back 32
        end
        if digest_type is 4 then
            give back 48
        end
        give back nothing
    end

    to validate_ds_rdata(wire, position, data_end)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vds_algorithm to wire[position + 2]
        if not dnssec_algorithm_is_valid(vds_algorithm) then
            give back no
        end
        set vds_digest_length to ds_digest_length(wire[position + 3])
        if vds_digest_length is nothing then
            give back no
        end
        if not (position + 4 + vds_digest_length is data_end) then
            give back no
        end
        give back yes
    end

    to validate_caa_rdata(wire, position, data_end)
        if position < 0 or position + 2 > data_end then
            give back no
        end
        set vcaa_flags to wire[position]
        if not (vcaa_flags is 0 or vcaa_flags is 128) then
            give back no
        end
        set vcaa_tag_length to wire[position + 1]
        if vcaa_tag_length < 1 or vcaa_tag_length > 15 then
            give back no
        end
        if position + 2 + vcaa_tag_length > data_end then
            give back no
        end
        set vcaa_tag_index to 0
        while vcaa_tag_index < vcaa_tag_length
            set vcaa_tag_byte to wire[position + 2 + vcaa_tag_index]
            if not (is_digit_byte(vcaa_tag_byte) or is_upper_byte(vcaa_tag_byte) or is_lower_byte(vcaa_tag_byte)) then
                give back no
            end
            set vcaa_tag_index to vcaa_tag_index + 1
        end
        give back yes
    end

    to validate_zonemd_rdata(wire, position, data_end)
        if position < 0 or position + 6 > data_end then
            give back no
        end
        if not (wire[position + 4] is 1) then
            give back no
        end
        set vzm_hash_algorithm to wire[position + 5]
        set vzm_digest_length to nothing
        if vzm_hash_algorithm is 1 then
            set vzm_digest_length to 48
        end
        if vzm_hash_algorithm is 2 then
            set vzm_digest_length to 64
        end
        if vzm_digest_length is nothing then
            give back no
        end
        if not (position + 6 + vzm_digest_length is data_end) then
            give back no
        end
        give back yes
    end

    to sshfp_fingerprint_length(fingerprint_type)
        if fingerprint_type is 1 then
            give back 20
        end
        if fingerprint_type is 2 then
            give back 32
        end
        give back nothing
    end

    to validate_sshfp_rdata(wire, position, data_end)
        if position < 0 or position + 2 > data_end then
            give back no
        end
        set vssh_algorithm to wire[position]
        if vssh_algorithm < 1 or vssh_algorithm > 6 then
            give back no
        end
        set vssh_fp_length to sshfp_fingerprint_length(wire[position + 1])
        if vssh_fp_length is nothing then
            give back no
        end
        if not (position + 2 + vssh_fp_length is data_end) then
            give back no
        end
        give back yes
    end

    to validate_tlsa_rdata(wire, position, data_end)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vtlsa_usage to wire[position]
        set vtlsa_selector to wire[position + 1]
        set vtlsa_matching_type to wire[position + 2]
        if vtlsa_usage > 3 then
            give back no
        end
        if vtlsa_selector > 1 then
            give back no
        end
        if vtlsa_matching_type > 2 then
            give back no
        end
        set vtlsa_data_length to data_end - (position + 3)
        if vtlsa_data_length < 1 then
            give back no
        end
        if vtlsa_matching_type is 1 and not (vtlsa_data_length is 32) then
            give back no
        end
        if vtlsa_matching_type is 2 and not (vtlsa_data_length is 64) then
            give back no
        end
        give back yes
    end

    to parse_rdata_for_type(wire, record_type, data_start, data_end, ctx)
        set rd_ctx to ctx
        set rd_names to []
        set rd_ok to yes
        set rd_handled to no
        if rdata_type_is(record_type, [2, 3, 4, 5, 7, 8, 9, 12]) then
            set rd_handled to yes
            set parsed to parse_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed.ctx
                set rd_names to push(rd_names, parsed.name)
                if not (parsed.next_offset is data_end) then
                    set rd_ok to no
                end
            end
        end
        if rd_ok and rdata_type_is(record_type, [23, 39]) then
            set rd_handled to yes
            set parsed to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed.ctx
                set rd_names to push(rd_names, parsed.name)
                if not (parsed.next_offset is data_end) then
                    set rd_ok to no
                end
            end
        end
        if rd_ok and rdata_type_is(record_type, [30, 47, 249, 250]) then
            set rd_handled to yes
            set parsed to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed.ctx
                set rd_names to push(rd_names, parsed.name)
                if record_type is 30 then
                    if not validate_nxt_bitmap(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
                if rd_ok and record_type is 47 then
                    if not validate_nsec_bitmap(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
                if rd_ok and record_type is 249 then
                    if not validate_tkey_tail(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
                if rd_ok and record_type is 250 then
                    if not validate_tsig_tail(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 14 then
            set rd_handled to yes
            set parsed_one to parse_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 17 then
            set rd_handled to yes
            set parsed_one to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_uncompressed_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 15 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed to parse_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and rdata_type_is(record_type, [18, 21, 36]) then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 26 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed_one to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed_one is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_one.ctx
                    set rd_names to push(rd_names, parsed_one.name)
                    set parsed_two to parse_uncompressed_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                    if parsed_two is nothing then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed_two.ctx
                        set rd_names to push(rd_names, parsed_two.name)
                        if not (parsed_two.next_offset is data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 6 then
            set rd_handled to yes
            set parsed_one to parse_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset + 20 is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 33 then
            set rd_handled to yes
            if data_start + 6 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 6, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 35 then
            set rd_handled to yes
            if data_start + 4 > data_end then
                set rd_ok to no
            else
                set naptr_pos to data_start + 4
                set naptr_index to 0
                while rd_ok and naptr_index < 3
                    set next_naptr_pos to skip_character_string(wire, naptr_pos, data_end)
                    if next_naptr_pos is nothing then
                        set rd_ok to no
                    else
                        set naptr_pos to next_naptr_pos
                    end
                    set naptr_index to naptr_index + 1
                end
                if rd_ok then
                    set parsed to parse_uncompressed_rdata_name(wire, naptr_pos, data_end, rd_ctx)
                    if parsed is nothing then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed.ctx
                        set rd_names to push(rd_names, parsed.name)
                        if not (parsed.next_offset is data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and (record_type is 24 or record_type is 46) then
            set rd_handled to yes
            if data_start + 18 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 18, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    if parsed.next_offset >= data_end then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed.ctx
                        set rd_names to push(rd_names, parsed.name)
                    end
                end
            end
        end
        if rd_ok and record_type is 58 then
            set rd_handled to yes
            set parsed_one to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_uncompressed_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 66 then
            set rd_handled to yes
            if data_start + 5 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 5, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 107 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and (record_type is 64 or record_type is 65) then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set svcb_priority to read_u16(wire, data_start)
                if svcb_priority is nothing then
                    set rd_ok to no
                end
                if rd_ok then
                    // RFC 9460: TargetName is an uncompressed name. AliasMode (SvcPriority 0)
                    // requires empty SvcParams (enforced below). A root TargetName (".") is
                    // valid wire-format in both modes: in AliasMode it signals that the service
                    // is unavailable (Section 2.5.1), and in ServiceMode the owner name is the
                    // effective target (Section 2.5.2; interpretation is caller-level).
                    set parsed to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                    if parsed is nothing then
                        set rd_ok to no
                    else
                        if rd_ok and not validate_svcb_params(wire, parsed.next_offset, data_end, svcb_priority) then
                            set rd_ok to no
                        end
                        if rd_ok then
                            set rd_ctx to parsed.ctx
                            set rd_names to push(rd_names, parsed.name)
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 38 then
            set rd_handled to yes
            if data_start + 1 > data_end then
                set rd_ok to no
            else
                set a6_prefix to wire[data_start]
                if a6_prefix > 128 then
                    set rd_ok to no
                else
                    set a6_suffix_bytes to floor((128 - a6_prefix + 7) / 8)
                    set a6_pos to data_start + 1 + a6_suffix_bytes
                    if a6_pos > data_end then
                        set rd_ok to no
                    else
                        if a6_prefix > 0 then
                            set parsed to parse_uncompressed_rdata_name(wire, a6_pos, data_end, rd_ctx)
                            if parsed is nothing then
                                set rd_ok to no
                            else
                                set rd_ctx to parsed.ctx
                                set rd_names to push(rd_names, parsed.name)
                                if not (parsed.next_offset is data_end) then
                                    set rd_ok to no
                                end
                            end
                        else
                            if not (a6_pos is data_end) then
                                set rd_ok to no
                            end
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 55 then
            set rd_handled to yes
            if data_start + 4 > data_end then
                set rd_ok to no
            else
                set hip_hit_length to wire[data_start]
                set hip_pk_algorithm to wire[data_start + 1]
                set hip_pk_length to read_u16(wire, data_start + 2)
                if hip_pk_length is nothing then
                    set rd_ok to no
                else
                    if not (hip_hit_length is 16) then
                        set rd_ok to no
                    end
                    if hip_pk_algorithm < 1 or hip_pk_algorithm > 3 then
                        set rd_ok to no
                    end
                    if hip_pk_length < 1 then
                        set rd_ok to no
                    end
                    if rd_ok then
                        set hip_pos to data_start + 4 + hip_hit_length + hip_pk_length
                        if hip_pos > data_end then
                            set rd_ok to no
                        end
                        while rd_ok and hip_pos < data_end
                            set parsed to parse_uncompressed_rdata_name(wire, hip_pos, data_end, rd_ctx)
                            if parsed is nothing then
                                set rd_ok to no
                            else
                                set rd_ctx to parsed.ctx
                                set rd_names to push(rd_names, parsed.name)
                                set hip_pos to parsed.next_offset
                            end
                        end
                        if rd_ok and not (hip_pos is data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 45 then
            set rd_handled to yes
            if data_start + 3 > data_end then
                set rd_ok to no
            else
                set ipseckey_gateway_type to wire[data_start + 1]
                set ipseckey_algorithm to wire[data_start + 2]
                set ipseckey_pos to data_start + 3
                if ipseckey_algorithm > 2 then
                    set rd_ok to no
                end
                if rd_ok and ipseckey_gateway_type is 0 then
                    set ipseckey_pos to ipseckey_pos
                end
                if rd_ok and ipseckey_gateway_type is 1 then
                    if ipseckey_pos + 4 > data_end then
                        set rd_ok to no
                    else
                        set ipseckey_pos to ipseckey_pos + 4
                    end
                end
                if rd_ok and ipseckey_gateway_type is 2 then
                    if ipseckey_pos + 16 > data_end then
                        set rd_ok to no
                    else
                        set ipseckey_pos to ipseckey_pos + 16
                    end
                end
                if rd_ok and ipseckey_gateway_type is 3 then
                    set parsed to parse_uncompressed_rdata_name(wire, ipseckey_pos, data_end, rd_ctx)
                    if parsed is nothing then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed.ctx
                        set rd_names to push(rd_names, parsed.name)
                        set ipseckey_pos to parsed.next_offset
                    end
                end
                if rd_ok and not (ipseckey_gateway_type is 0) and not (ipseckey_gateway_type is 1) and not (ipseckey_gateway_type is 2) and not (ipseckey_gateway_type is 3) then
                    set rd_ok to no
                end
                if rd_ok then
                    if ipseckey_algorithm is 0 then
                        if not (ipseckey_pos is data_end) then
                            set rd_ok to no
                        end
                    else
                        if ipseckey_pos >= data_end then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 260 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set amt_flags to wire[data_start + 1]
                set amt_relay_type to amt_flags % 128
                if amt_flags >= 128 and not (amt_relay_type is 0) then
                    set rd_ok to no
                end
                set amt_pos to data_start + 2
                if rd_ok then
                    if amt_relay_type is 0 then
                        set amt_pos to amt_pos
                    else
                        if amt_relay_type is 1 then
                            set amt_pos to amt_pos + 4
                        else
                            if amt_relay_type is 2 then
                                set amt_pos to amt_pos + 16
                            else
                                if amt_relay_type is 3 then
                                    set parsed to parse_uncompressed_rdata_name(wire, amt_pos, data_end, rd_ctx)
                                    if parsed is nothing then
                                        set rd_ok to no
                                    else
                                        set rd_ctx to parsed.ctx
                                        set rd_names to push(rd_names, parsed.name)
                                        set amt_pos to parsed.next_offset
                                    end
                                else
                                    set rd_ok to no
                                end
                            end
                        end
                    end
                    if rd_ok and not (amt_pos is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 1 then
            set rd_handled to yes
            if not (data_end - data_start is 4) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 28 then
            set rd_handled to yes
            if not (data_end - data_start is 16) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 11 then
            set rd_handled to yes
            if data_end - data_start < 5 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 13 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 2, 2) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [16, 56, 99, 258, 261]) then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 1, -1) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 19 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 1, 1) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 20 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 1, 2) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 27 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 3, 3) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 41 then
            set rd_handled to yes
            if not validate_opt_options(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 42 then
            set rd_handled to yes
            if not validate_apl_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [25, 48, 57, 60]) then
            set rd_handled to yes
            if not validate_dnssec_key_rdata(wire, data_start, data_end, record_type) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [43, 59, 32768, 32769]) then
            set rd_handled to yes
            if not validate_ds_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 44 then
            set rd_handled to yes
            if not validate_sshfp_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [52, 53]) then
            set rd_handled to yes
            if not validate_tlsa_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 50 then
            set rd_handled to yes
            if not validate_nsec3_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 51 then
            set rd_handled to yes
            if not validate_nsec3param_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 62 then
            set rd_handled to yes
            if data_start + 6 > data_end then
                set rd_ok to no
            else
                if not validate_nsec_bitmap(wire, data_start + 6, data_end) then
                    set rd_ok to no
                end
            end
        end
        if rd_ok and record_type is 63 then
            set rd_handled to yes
            if not validate_zonemd_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 37 then
            set rd_handled to yes
            if data_end - data_start < 6 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 29 then
            set rd_handled to yes
            if not (data_end - data_start is 16) then
                set rd_ok to no
            else
                if not (wire[data_start] is 0) then
                    set rd_ok to no
                end
            end
        end
        if rd_ok and record_type is 49 then
            set rd_handled to yes
            if data_end - data_start < 4 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 61 then
            set rd_handled to yes
            if data_end - data_start < 1 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 256 then
            set rd_handled to yes
            if data_end - data_start < 5 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 257 then
            set rd_handled to yes
            if not validate_caa_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [104, 106]) then
            set rd_handled to yes
            if not (data_end - data_start is 10) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 105 then
            set rd_handled to yes
            if not (data_end - data_start is 6) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 108 then
            set rd_handled to yes
            if not (data_end - data_start is 6) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 109 then
            set rd_handled to yes
            if not (data_end - data_start is 8) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_requires_validation(record_type) and not rd_handled then
            set rd_ok to no
        end
        if not rd_ok then
            give back nothing
        end
        give back {ok: yes, names: rd_names, ctx: rd_ctx}
    end

    to scan_dns_sections_checked(wire, ctx, allow_trailing)
        set scan_ctx to ctx
        set qd to read_u16(wire, 4)
        set an to read_u16(wire, 6)
        set ns to read_u16(wire, 8)
        set ar to read_u16(wire, 10)
        if qd is nothing or an is nothing or ns is nothing or ar is nothing then
            give back nothing
        end
        if qd + an + ns + ar > DNS_MAX_NAME_COUNT then
            give back nothing
        end
        set scan_pos to 12
        set question_index to 0
        while question_index < qd
            if scan_pos < 0 or scan_pos >= length(wire) then
                give back nothing
            end
            set question_result to decode_name_ctx_canonical(wire, scan_pos, scan_ctx)
            set scan_ctx to question_result.ctx
            if not question_result.ok then
                give back nothing
            end
            set scan_pos to question_result.next_offset
            if scan_pos < 0 or scan_pos + 4 > length(wire) then
                give back nothing
            end
            set scan_pos to scan_pos + 4
            set question_index to question_index + 1
        end
        set section_counts to [an, ns, ar]
        for each section_count in section_counts
            set record_index to 0
            while record_index < section_count
                if scan_pos < 0 or scan_pos >= length(wire) then
                    give back nothing
                end
                set record_result to decode_name_ctx_canonical(wire, scan_pos, scan_ctx)
                set scan_ctx to record_result.ctx
                if not record_result.ok then
                    give back nothing
                end
                set scan_pos to record_result.next_offset
                if scan_pos < 0 or scan_pos + 10 > length(wire) then
                    give back nothing
                end
                set rdlength to read_u16(wire, scan_pos + 8)
                if rdlength is nothing then
                    give back nothing
                end
                set data_end to scan_pos + 10 + rdlength
                if data_end > length(wire) then
                    give back nothing
                end
                set rdata_type to read_u16(wire, scan_pos)
                if rdata_type is nothing then
                    give back nothing
                end
                set scanned_rdata to parse_rdata_for_type(wire, rdata_type, scan_pos + 10, data_end, scan_ctx)
                if scanned_rdata is nothing then
                    give back nothing
                end
                set scan_ctx to scanned_rdata.ctx
                set scan_pos to data_end
                set record_index to record_index + 1
            end
        end
        if scan_pos is length(wire) then
            give back context_register(scan_ctx, scan_pos)
        end
        if allow_trailing then
            give back scan_ctx
        end
        give back nothing
    end

    // Cached decode-context builders live after scan_dns_sections_checked and
    // parse_rdata_for_type so their lexical scope contains every scan helper;
    // this keeps direct calls to build_decode_context safe for every mode.
    to decode_cache_key(canonical, high_flag, canonical_mode, allow_trailing)
        // Key on canonical bytes + mode + offset-class + trailing framing policy.
        // Strict and permissive scans produce different boundary maps and must not
        // share cache entries.
        set dck_parts to []
        set dck_parts to push(dck_parts, canonical_mode)
        if high_flag then
            set dck_parts to push(dck_parts, "high")
        else
            set dck_parts to push(dck_parts, "low")
        end
        if allow_trailing then
            set dck_parts to push(dck_parts, "trail")
        else
            set dck_parts to push(dck_parts, "strict")
        end
        set dck_byte_index to 0
        while dck_byte_index < length(canonical)
            set dck_parts to push(dck_parts, to_text(canonical[dck_byte_index]))
            set dck_byte_index to dck_byte_index + 1
        end
        give back to_text(length(canonical)) + ":" + hash.sha256(join(dck_parts, ","))
    end

    to build_decode_context_miss(canonical, high_flag, canonical_mode, allow_trailing)
        if canonical_mode is "auto" then
            give back build_auto_context(canonical, high_flag, allow_trailing)
        end
        if canonical_mode is "header" then
            if length(canonical) < 12 or not high_flag then
                give back nothing
            end
            set bdcm_header_base to new_decode_context(canonical, 12)
            if bdcm_header_base is nothing then
                give back nothing
            end
            // Strict context builders fail closed when the section scan does not
            // consume the full wire; callers must opt in explicitly to tolerate
            // trailing bytes.
            set bdcm_header_scanned to scan_dns_sections_checked(canonical, bdcm_header_base, allow_trailing)
            if bdcm_header_scanned is nothing then
                give back nothing
            end
            give back context_reset_budgets(bdcm_header_scanned)
        end
        if canonical_mode is "name" then
            set bdcm_raw_base to new_decode_context(canonical, 0)
            if bdcm_raw_base is nothing then
                give back nothing
            end
            set bdcm_raw_scanned to scan_name_sequence_checked(canonical, 0, bdcm_raw_base)
            if bdcm_raw_scanned is nothing then
                give back nothing
            end
            give back context_reset_budgets(bdcm_raw_scanned)
        end
        give back nothing
    end

    to build_decode_context_canonical(canonical, high_start, canonical_mode, allow_trailing)
        set bdcc_high_flag to no
        if high_start then
            set bdcc_high_flag to yes
        end
        set bdcc_allow_trailing to no
        if allow_trailing then
            set bdcc_allow_trailing to yes
        end
        set bdcc_cache_key to decode_cache_key(canonical, bdcc_high_flag, canonical_mode, bdcc_allow_trailing)
        set bdcc_lookup_fn to _NDP_DECODE_CACHE.get
        set bdcc_cached_lookup to bdcc_lookup_fn(bdcc_cache_key)
        if bdcc_cached_lookup.hit then
            give back bdcc_cached_lookup.value
        end
        set bdcc_built_context to build_decode_context_miss(canonical, bdcc_high_flag, canonical_mode, bdcc_allow_trailing)
        set bdcc_put_fn to _NDP_DECODE_CACHE.put
        set bdcc_ignored to bdcc_put_fn(bdcc_cache_key, bdcc_built_context)
        give back bdcc_built_context
    end

    to build_decode_context(wire, high_start, mode, allow_trailing)
        set bdc_canonical to canonical_wire(wire)
        if bdc_canonical is nothing then
            give back nothing
        end
        set bdc_canonical_mode to normalize_mode(mode)
        if bdc_canonical_mode is "invalid" then
            give back nothing
        end
        give back build_decode_context_canonical(bdc_canonical, high_start, bdc_canonical_mode, allow_trailing)
    end

    to select_decode_context(wire, start, canonical_mode, allow_trailing)
        if canonical_mode is "invalid" then
            give back nothing
        end
        set sdc_high_start to no
        if start >= 12 then
            set sdc_high_start to yes
        end
        // Auto mode at header-shaped offsets fails closed when the header/section
        // scan fails: raw fallback requires explicit "name"/"raw" mode.
        give back build_decode_context_canonical(wire, sdc_high_start, canonical_mode, allow_trailing)
    end

    to build_auto_context(wire, high_start, allow_trailing)
        if length(wire) >= 12 and high_start then
            set bac_header_base to new_decode_context(wire, 12)
            if bac_header_base is nothing then
                give back nothing
            end
            set bac_header_scanned to scan_dns_sections_checked(wire, bac_header_base, allow_trailing)
            if not (bac_header_scanned is nothing) then
                give back context_reset_budgets(bac_header_scanned)
            end
            give back nothing
        end
        if high_start then
            give back nothing
        end
        set bac_raw_base to new_decode_context(wire, 0)
        if bac_raw_base is nothing then
            give back nothing
        end
        set bac_raw_scanned to scan_name_sequence_checked(wire, 0, bac_raw_base)
        if bac_raw_scanned is nothing then
            give back nothing
        end
        give back context_reset_budgets(bac_raw_scanned)
    end

    to name_from_labels(labels)
        if not is_list(labels) then
            give back nothing
        end
        set safe_labels to []
        set used_wire to 1
        set label_index to 0
        for each label in labels
            if not is_list(label) then
                give back nothing
            end
            set raw_label to canonical_wire(label)
            if raw_label is nothing then
                give back nothing
            end
            if not wire_label_bytes_are_valid(raw_label) then
                give back nothing
            end
            if length(raw_label) is 1 and raw_label[0] is 42 and label_index > 0 then
                give back nothing
            end
            set used_wire to used_wire + length(raw_label) + 1
            if used_wire > 255 then
                give back nothing
            end
            set safe_labels to push(safe_labels, raw_label)
            set label_index to label_index + 1
        end
        give back name_text_from_labels(safe_labels)
    end

    to decode_qname_result(wire, start, mode, allow_trailing)
        set canonical to canonical_wire(wire)
        if canonical is nothing then
            give back nothing
        end
        set canonical_mode to normalize_mode(mode)
        if canonical_mode is "invalid" then
            give back nothing
        end
        if start is nothing then
            set start to 0
        end
        if not is_finite_number(start) then
            give back nothing
        end
        if not (floor(start) is start) then
            give back nothing
        end
        set allow_trailing_flag to no
        if allow_trailing is yes then
            set allow_trailing_flag to yes
        else
            if not (allow_trailing is no or allow_trailing is nothing) then
                give back nothing
            end
        end
        set start_offset to 0
        if not (start is 0) then
            set start_offset to floor(start)
        end
        if start_offset < 0 or start_offset >= length(canonical) then
            give back nothing
        end
        set ctx to select_decode_context(canonical, start_offset, canonical_mode, allow_trailing_flag)
        if ctx is nothing then
            give back nothing
        end
        if not ctx.strict or not context_is_boundary(ctx, start_offset) then
            give back nothing
        end
        set result to decode_name_ctx_canonical(canonical, start_offset, ctx)
        if not result.ok then
            give back nothing
        end
        set result_name to name_text_from_labels(result.labels)
        if result_name is nothing then
            give back nothing
        end
        give back {ok: yes, name: result_name, labels: result.labels, next_offset: result.next_offset}
    end

    to decode_qname(wire, start, mode, allow_trailing)
        set result to decode_qname_result(wire, start, mode, allow_trailing)
        if result is nothing then
            give back nothing
        end
        give back result.name
    end

    to decode_qname_sequence(wire, start, count, mode, allow_trailing)
        set canonical to canonical_wire(wire)
        if canonical is nothing then
            give back nothing
        end
        set canonical_mode to normalize_mode(mode)
        if canonical_mode is "invalid" then
            give back nothing
        end
        set allow_trailing_flag to no
        if allow_trailing is yes then
            set allow_trailing_flag to yes
        else
            if not (allow_trailing is no or allow_trailing is nothing) then
                give back nothing
            end
        end
        if start is nothing then
            set start to 0
        end
        if not is_finite_number(start) then
            give back nothing
        end
        if not (floor(start) is start) then
            give back nothing
        end
        set offset to 0
        if not (start is 0) then
            set offset to floor(start)
        end
        if offset < 0 then
            give back nothing
        end
        if not is_finite_number(count) then
            give back nothing
        end
        if not (floor(count) is count) then
            give back nothing
        end
        set total_count to floor(count)
        if total_count < 0 then
            give back nothing
        end
        if total_count > DNS_MAX_NAME_COUNT then
            give back nothing
        end
        if total_count is 0 then
            if offset > length(canonical) then
                give back nothing
            end
            if canonical_mode is "header" then
                if length(canonical) < 12 or offset < 12 then
                    give back nothing
                end
            end
            set zero_ctx to select_decode_context(canonical, offset, canonical_mode, allow_trailing_flag)
            if zero_ctx is nothing then
                give back nothing
            end
            if not zero_ctx.strict or not context_is_boundary(zero_ctx, offset) then
                give back nothing
            end
            give back {ok: yes, names: [], next_offset: offset}
        end
        if offset >= length(canonical) then
            give back nothing
        end
        set names to []
        set sequence_index to 0
        set seq_ctx to select_decode_context(canonical, offset, canonical_mode, allow_trailing_flag)
        if seq_ctx is nothing then
            give back nothing
        end
        if not seq_ctx.strict or not context_is_boundary(seq_ctx, offset) then
            give back nothing
        end
        while sequence_index < total_count
            if not seq_ctx.strict or not context_is_boundary(seq_ctx, offset) then
                give back nothing
            end
            set result to decode_name_ctx_canonical(canonical, offset, seq_ctx)
            if not result.ok then
                give back nothing
            end
            set seq_ctx to result.ctx
            set names to push(names, name_text_from_labels(result.labels))
            set offset to result.next_offset
            set sequence_index to sequence_index + 1
        end
        give back {ok: yes, names: names, next_offset: offset}
    end

    to type_name_for(number)
        set number to floor(number)
        if number is 0 then
            give back "TYPE0"
        end
        if number is 1 then
            give back "A"
        end
        if number is 2 then
            give back "NS"
        end
        if number is 3 then
            give back "MD"
        end
        if number is 4 then
            give back "MF"
        end
        if number is 5 then
            give back "CNAME"
        end
        if number is 6 then
            give back "SOA"
        end
        if number is 7 then
            give back "MB"
        end
        if number is 8 then
            give back "MG"
        end
        if number is 9 then
            give back "MR"
        end
        if number is 10 then
            give back "NULL"
        end
        if number is 11 then
            give back "WKS"
        end
        if number is 12 then
            give back "PTR"
        end
        if number is 13 then
            give back "HINFO"
        end
        if number is 14 then
            give back "MINFO"
        end
        if number is 15 then
            give back "MX"
        end
        if number is 16 then
            give back "TXT"
        end
        if number is 17 then
            give back "RP"
        end
        if number is 18 then
            give back "AFSDB"
        end
        if number is 19 then
            give back "X25"
        end
        if number is 20 then
            give back "ISDN"
        end
        if number is 21 then
            give back "RT"
        end
        if number is 22 then
            give back "NSAP"
        end
        if number is 23 then
            give back "NSAP-PTR"
        end
        if number is 24 then
            give back "SIG"
        end
        if number is 25 then
            give back "KEY"
        end
        if number is 26 then
            give back "PX"
        end
        if number is 27 then
            give back "GPOS"
        end
        if number is 28 then
            give back "AAAA"
        end
        if number is 29 then
            give back "LOC"
        end
        if number is 30 then
            give back "NXT"
        end
        if number is 31 then
            give back "EID"
        end
        if number is 32 then
            give back "NIMLOC"
        end
        if number is 33 then
            give back "SRV"
        end
        if number is 34 then
            give back "ATMA"
        end
        if number is 35 then
            give back "NAPTR"
        end
        if number is 36 then
            give back "KX"
        end
        if number is 37 then
            give back "CERT"
        end
        if number is 38 then
            give back "A6"
        end
        if number is 39 then
            give back "DNAME"
        end
        if number is 40 then
            give back "SINK"
        end
        if number is 41 then
            give back "OPT"
        end
        if number is 42 then
            give back "APL"
        end
        if number is 43 then
            give back "DS"
        end
        if number is 44 then
            give back "SSHFP"
        end
        if number is 45 then
            give back "IPSECKEY"
        end
        if number is 46 then
            give back "RRSIG"
        end
        if number is 47 then
            give back "NSEC"
        end
        if number is 48 then
            give back "DNSKEY"
        end
        if number is 49 then
            give back "DHCID"
        end
        if number is 50 then
            give back "NSEC3"
        end
        if number is 51 then
            give back "NSEC3PARAM"
        end
        if number is 52 then
            give back "TLSA"
        end
        if number is 53 then
            give back "SMIMEA"
        end
        if number is 55 then
            give back "HIP"
        end
        if number is 56 then
            give back "NINFO"
        end
        if number is 57 then
            give back "RKEY"
        end
        if number is 58 then
            give back "TALINK"
        end
        if number is 59 then
            give back "CDS"
        end
        if number is 60 then
            give back "CDNSKEY"
        end
        if number is 61 then
            give back "OPENPGPKEY"
        end
        if number is 62 then
            give back "CSYNC"
        end
        if number is 63 then
            give back "ZONEMD"
        end
        if number is 64 then
            give back "SVCB"
        end
        if number is 65 then
            give back "HTTPS"
        end
        if number is 66 then
            give back "DSYNC"
        end
        if number is 99 then
            give back "SPF"
        end
        if number is 100 then
            give back "UINFO"
        end
        if number is 101 then
            give back "UID"
        end
        if number is 102 then
            give back "GID"
        end
        if number is 103 then
            give back "UNSPEC"
        end
        if number is 104 then
            give back "NID"
        end
        if number is 105 then
            give back "L32"
        end
        if number is 106 then
            give back "L64"
        end
        if number is 107 then
            give back "LP"
        end
        if number is 108 then
            give back "EUI48"
        end
        if number is 109 then
            give back "EUI64"
        end
        if number is 249 then
            give back "TKEY"
        end
        if number is 250 then
            give back "TSIG"
        end
        if number is 251 then
            give back "IXFR"
        end
        if number is 252 then
            give back "AXFR"
        end
        if number is 253 then
            give back "MAILB"
        end
        if number is 254 then
            give back "MAILA"
        end
        if number is 255 then
            give back "ANY"
        end
        if number is 256 then
            give back "URI"
        end
        if number is 257 then
            give back "CAA"
        end
        if number is 258 then
            give back "AVC"
        end
        if number is 259 then
            give back "DOA"
        end
        if number is 260 then
            give back "AMTRELAY"
        end
        if number is 261 then
            give back "RESINFO"
        end
        if number is 262 then
            give back "WALLET"
        end
        if number is 263 then
            give back "CLA"
        end
        if number is 264 then
            give back "IPN"
        end
        if number is 32768 then
            give back "TA"
        end
        if number is 32769 then
            give back "DLV"
        end
        give back "TYPE" + to_text(number)
    end

    to is_known_type_name(name)
        set known_names to ["A", "NS", "MD", "MF", "CNAME", "SOA", "MB", "MG", "MR", "NULL", "WKS", "PTR", "HINFO", "MINFO", "MX", "TXT", "RP", "AFSDB", "X25", "ISDN", "RT", "NSAP", "NSAP-PTR", "SIG", "KEY", "PX", "GPOS", "AAAA", "LOC", "NXT", "EID", "NIMLOC", "SRV", "ATMA", "NAPTR", "KX", "CERT", "A6", "DNAME", "SINK", "OPT", "APL", "DS", "SSHFP", "IPSECKEY", "RRSIG", "NSEC", "DNSKEY", "DHCID", "NSEC3", "NSEC3PARAM", "TLSA", "SMIMEA", "HIP", "NINFO", "RKEY", "TALINK", "CDS", "CDNSKEY", "OPENPGPKEY", "CSYNC", "ZONEMD", "SVCB", "HTTPS", "DSYNC", "SPF", "UINFO", "UID", "GID", "UNSPEC", "NID", "L32", "L64", "LP", "EUI48", "EUI64", "TKEY", "TSIG", "IXFR", "AXFR", "MAILB", "MAILA", "ANY", "URI", "CAA", "AVC", "DOA", "AMTRELAY", "RESINFO", "WALLET", "CLA", "IPN", "TA", "DLV"]
        for each known in known_names
            if name is known then
                give back yes
            end
        end
        give back no
    end

    to is_type_name_byte(value)
        if is_upper_byte(value) then
            give back yes
        end
        if is_lower_byte(value) then
            give back yes
        end
        if is_digit_byte(value) then
            give back yes
        end
        if value is 45 then
            give back yes
        end
        give back no
    end

    to type_name_for_text(name)
        if not is_text(name) then
            give back ""
        end
        if length(name) > 36 then
            give back ""
        end
        set raw_name_bytes to bytes_from_text(name)
        if length(raw_name_bytes) > 36 then
            give back ""
        end
        for each raw_byte in raw_name_bytes
            if not is_type_name_byte(raw_byte) then
                give back ""
            end
        end
        set upper to uppercase(name)
        if length(upper) > 36 then
            give back ""
        end
        if is_known_type_name(upper) then
            give back upper
        end
        if starts_with(upper, "TYPE") then
            set suffix to text.slice(upper, 4, length(upper) - 4)
            if length(suffix) < 1 then
                give back ""
            end
            set suffix_bytes to bytes_from_text(suffix)
            if length(suffix_bytes) > 32 then
                give back ""
            end
            set parsed_type to 0
            for each digit in suffix_bytes
                if not is_digit_byte(digit) then
                    give back ""
                end
                set parsed_type to parsed_type * 10 + (digit - 48)
                if parsed_type > 65535 then
                    give back ""
                end
            end
            give back "TYPE" + to_text(parsed_type)
        end
        give back ""
    end

    to record_type_name(record_type)
        if is_number(record_type) then
            if not is_finite_number(record_type) then
                give back ""
            end
            if record_type < 0 or record_type > 65535 then
                give back ""
            end
            if not (floor(record_type) is record_type) then
                give back ""
            end
            set normalized_type to 0
            if not (record_type is 0) then
                set normalized_type to floor(record_type)
            end
            give back type_name_for(normalized_type)
        end
        if is_text(record_type) then
            give back type_name_for_text(record_type)
        end
        give back ""
    end


    to flag_on(value)
        if value is 1 then
            give back yes
        end
        if value is yes then
            give back yes
        end
        if value is 0 then
            give back no
        end
        if value is no then
            give back no
        end
        give back nothing
    end

    to small_uint_field(value, modulus)
        if not is_finite_number(value) then
            give back nothing
        end
        if not (floor(value) is value) then
            give back nothing
        end
        if value < 0 then
            give back nothing
        end
        if value >= modulus then
            give back nothing
        end
        if value is 0 then
            give back 0
        end
        give back floor(value)
    end

    to flags_from_record(record)
        if not is_record(record) then
            give back nothing
        end
        set flags to 0
        set qr_flag to flag_on(field_of(record, "qr", 0))
        if qr_flag is nothing then
            give back nothing
        end
        if qr_flag then
            set flags to flags + 32768
        end
        set opcode_value to small_uint_field(field_of(record, "opcode", 0), 16)
        if opcode_value is nothing then
            give back nothing
        end
        set flags to flags + opcode_value * 2048
        set aa_flag to flag_on(field_of(record, "aa", 0))
        if aa_flag is nothing then
            give back nothing
        end
        if aa_flag then
            set flags to flags + 1024
        end
        set tc_flag to flag_on(field_of(record, "tc", 0))
        if tc_flag is nothing then
            give back nothing
        end
        if tc_flag then
            set flags to flags + 512
        end
        set rd_flag to flag_on(field_of(record, "rd", 0))
        if rd_flag is nothing then
            give back nothing
        end
        if rd_flag then
            set flags to flags + 256
        end
        set ra_flag to flag_on(field_of(record, "ra", 0))
        if ra_flag is nothing then
            give back nothing
        end
        if ra_flag then
            set flags to flags + 128
        end
        set z_value to small_uint_field(field_of(record, "z", 0), 8)
        if z_value is nothing then
            give back nothing
        end
        set flags to flags + z_value * 16
        set rcode_value to small_uint_field(field_of(record, "rcode", 0), 16)
        if rcode_value is nothing then
            give back nothing
        end
        set flags to flags + rcode_value
        give back flags
    end

    to to_u16(value)
        if not is_finite_number(value) then
            give back nothing
        end
        if value < 0 or value > 65535 then
            give back nothing
        end
        if not (floor(value) is value) then
            give back nothing
        end
        if value is 0 then
            give back 0
        end
        set normalized to floor(value)
        if normalized is 0 then
            give back 0
        end
        give back normalized
    end

    to header_bytes(id, flags, qdcount, ancount, nscount, arcount)
        set words to [to_u16(id), to_u16(flags), to_u16(qdcount), to_u16(ancount), to_u16(nscount), to_u16(arcount)]
        set output to []
        for each word in words
            if word is nothing then
                give back nothing
            end
            set output to push(output, floor(word / 256))
            set output to push(output, word % 256)
        end
        give back output
    end

    to to_u16_legacy(value)
        give back to_u16(value)
    end

    to build_header(id, flags, qdcount, ancount, nscount, arcount)
        if is_record(id) then
            set header to id
            set header_id to field_any(header, ["id", "transaction_id"], 0)
            if to_u16(header_id) is nothing then
                give back nothing
            end
            set header_flags to 0
            if record_has_field(header, "flags") then
                set raw_flags to field_of(header, "flags", nothing)
                if raw_flags is nothing then
                    give back nothing
                end
                if is_record(raw_flags) then
                    set header_flags to flags_from_record(raw_flags)
                else
                    set header_flags to to_u16(raw_flags)
                end
            else
                set header_flags to flags_from_record(header)
            end
            if header_flags is nothing then
                give back nothing
            end
            set header_qd to field_any(header, ["qdcount", "qd", "questions"], 0)
            set header_an to field_any(header, ["ancount", "an", "answers"], 0)
            set header_ns to field_any(header, ["nscount", "ns", "authority"], 0)
            set header_ar to field_any(header, ["arcount", "ar", "additional"], 0)
            give back header_bytes(header_id, header_flags, header_qd, header_an, header_ns, header_ar)
        end
        if is_record(flags) then
            set flags to flags_from_record(flags)
            if flags is nothing then
                give back nothing
            end
        end
        give back header_bytes(id, flags, qdcount, ancount, nscount, arcount)
    end

    to decode_resource_records(wire, start, record_count, ctx)
        set records to []
        set position to start
        set record_index to 0
        set rec_ctx to ctx
        while record_index < record_count
            set name_result to decode_name_ctx_canonical(wire, position, rec_ctx)
            if not name_result.ok then
                give back nothing
            end
            set rec_ctx to name_result.ctx
            set position to name_result.next_offset
            if position < 0 or position + 10 > length(wire) then
                give back nothing
            end
            set record_type to read_u16(wire, position)
            set record_class to read_u16(wire, position + 2)
            set record_ttl to read_u32(wire, position + 4)
            set record_rdlength to read_u16(wire, position + 8)
            if record_type is nothing or record_class is nothing or record_ttl is nothing or record_rdlength is nothing then
                give back nothing
            end
            set data_start to position + 10
            if data_start + record_rdlength > length(wire) then
                give back nothing
            end
            set record_rdata to slice_bytes(wire, data_start, record_rdlength)
            set parsed_rdata to parse_rdata_for_type(wire, record_type, data_start, data_start + record_rdlength, rec_ctx)
            if parsed_rdata is nothing then
                give back nothing
            end
            set rec_ctx to parsed_rdata.ctx
            set record_rdata_name to nothing
            if length(parsed_rdata.names) > 0 then
                set record_rdata_name to parsed_rdata.names[0]
            end
            set records to push(records, {
                name: name_text_from_labels(name_result.labels),
                labels: name_result.labels,
                type: record_type,
                record_type: record_type,
                type_name: record_type_name(record_type),
                class: record_class,
                record_class: record_class,
                ttl: record_ttl,
                rdlength: record_rdlength,
                rdata: record_rdata,
                rdata_name: record_rdata_name,
                rdata_names: parsed_rdata.names
            })
            set position to data_start + record_rdlength
            set record_index to record_index + 1
        end
        give back {ok: yes, records: records, next_offset: position, ctx: rec_ctx}
    end

    to decode_query_sections(wire, allow_trailing)
        set canonical to canonical_wire(wire)
        if canonical is nothing then
            give back nothing
        end
        if length(canonical) < 12 then
            give back nothing
        end
        set header_id to read_u16(canonical, 0)
        set header_flags to read_u16(canonical, 2)
        set question_count to read_u16(canonical, 4)
        set answer_count to read_u16(canonical, 6)
        set authority_count to read_u16(canonical, 8)
        set additional_count to read_u16(canonical, 10)
        if header_id is nothing or header_flags is nothing or question_count is nothing or answer_count is nothing or authority_count is nothing or additional_count is nothing then
            give back nothing
        end
        set total_records to question_count + answer_count + authority_count + additional_count
        if total_records > DNS_MAX_NAME_COUNT then
            give back nothing
        end
        set q_ctx to new_decode_context(canonical, 12)
        set position to 12
        set questions to []
        set question_index to 0
        while question_index < question_count
            set question_name to decode_name_ctx_canonical(canonical, position, q_ctx)
            if not question_name.ok then
                give back nothing
            end
            set q_ctx to question_name.ctx
            set position to question_name.next_offset
            if position < 0 or position + 4 > length(canonical) then
                give back nothing
            end
            set question_type to read_u16(canonical, position)
            set question_class to read_u16(canonical, position + 2)
            if question_type is nothing or question_class is nothing then
                give back nothing
            end
            set position to position + 4
            set questions to push(questions, {
                name: name_text_from_labels(question_name.labels),
                labels: question_name.labels,
                type: question_type,
                record_type: question_type,
                type_name: record_type_name(question_type),
                class: question_class,
                record_class: question_class,
                qtype: question_type,
                qclass: question_class
            })
            set question_index to question_index + 1
        end
        set answer_section to decode_resource_records(canonical, position, answer_count, q_ctx)
        if answer_section is nothing then
            give back nothing
        end
        set authority_section to decode_resource_records(canonical, answer_section.next_offset, authority_count, answer_section.ctx)
        if authority_section is nothing then
            give back nothing
        end
        set additional_section to decode_resource_records(canonical, authority_section.next_offset, additional_count, authority_section.ctx)
        if additional_section is nothing then
            give back nothing
        end
        if additional_section.next_offset > length(canonical) then
            give back nothing
        end
        if additional_section.next_offset < length(canonical) and not allow_trailing then
            give back nothing
        end
        give back {
            ok: yes,
            id: header_id,
            flags: header_flags,
            qdcount: question_count,
            ancount: answer_count,
            nscount: authority_count,
            arcount: additional_count,
            questions: questions,
            answers: answer_section.records,
            authority: authority_section.records,
            additional: additional_section.records,
            next_offset: additional_section.next_offset
        }
    end


    export encode_qname
    export decode_qname
    export decode_qname_result
    export decode_qname_sequence
    export decode_query_sections
    export name_from_labels
    export build_header
    export record_type_name
    export validate_domain
    export decode_cache_stats
    export clear_decode_cache
end
