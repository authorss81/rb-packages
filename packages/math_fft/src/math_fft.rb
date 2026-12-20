module math_fft
    // Public entry points are serialized by an explicit single-flight guard so
    // module scratch state is never observed by two invocations at once.
    //
    // The guard is deliberately NOT declared with a module-level `set` here:
    // in Redblue a module-level binding shadows function writes, which would
    // make every function read the original constant and silently disable the
    // guard. Guard globals are created once by _fft_guard_snapshot() and are
    // then shared by every function in the module (function assignments are
    // module-global), so claim/release observes the same state everywhere.
    //
    // Direct helper calls remain detached: they never claim or release the
    // guard, and a corrupted guard value fails closed instead of running.
    // Hoisted once instead of rebuilding a large reserved-name list for
    // every record key during deep cloning. Includes package keywords plus
    // host/Python/JavaScript keywords so accepted keys stay reconstructible.
    set fft_reserved_record_keys to ["constructor", "prototype", "toString", "toLocaleString", "valueOf", "hasOwnProperty", "isPrototypeOf", "propertyIsEnumerable", "__defineGetter__", "__defineSetter__", "__lookupGetter__", "__lookupSetter__", "_fields", "_field_defaults", "_replace", "_asdict", "_make", "and", "as", "back", "break", "can", "catch", "constant", "each", "else", "end", "expect", "export", "extends", "fail", "finally", "for", "from", "give", "has", "if", "import", "in", "is", "might", "mod", "module", "no", "not", "nothing", "object", "or", "print", "repeat", "return", "say", "set", "skip", "test", "then", "this", "times", "to", "try", "unless", "until", "while", "yes", "true", "false", "null"]
    to _fft_pi()
        give back 3.141592653589793
    end
    to _fft_clean_failure_detail(message)
        // Caught package failures arrive wrapped in the runtime's
        // "Cannot read '...' as a number" text. Unwrap those layers (and any
        // embedded package prefix) so re-raising a caught failure never stacks
        // duplicate "math_fft:" prefixes or nested wrapper text. Every
        // operation here is index-free (starts_with/ends_with/contains plus
        // replace/split) so multi-byte failure text can never be mis-sliced by
        // a host that mixes codepoint lengths with byte offsets.
        set fft_cd_detail to message
        if not is_text(fft_cd_detail) then
            give back fft_cd_detail
        end
        set fft_cd_guard to 0
        while fft_cd_guard < 16
            if starts_with(fft_cd_detail, "Cannot read '") and ends_with(fft_cd_detail, "' as a number") then
                set fft_cd_detail to text.replace(fft_cd_detail, "Cannot read '", "")
                set fft_cd_detail to text.replace(fft_cd_detail, "' as a number", "")
            else if contains(fft_cd_detail, "math_fft: ") and not starts_with(fft_cd_detail, "math_fft: ") then
                set fft_cd_parts to text.split(fft_cd_detail, "math_fft: ")
                set fft_cd_detail to "math_fft: " + fft_cd_parts[length(fft_cd_parts) - 1]
            else
                give back fft_cd_detail
            end
            set fft_cd_guard to fft_cd_guard + 1
        end
        give back fft_cd_detail
    end
    to _fft_fail(message)
        // Explicit failure contract: the primary path coerces non-numeric text
        // with to_number, raising a catchable Runtime failure whose message
        // carries the package prefix and the caller's reason. The assertion
        // below is only a fail-closed fallback for hosts that return NaN.
        set fft_fail_detail to _fft_clean_failure_detail(message)
        if not is_text(fft_fail_detail) then
            set fft_fail_detail to "transform failed with an invalid runtime failure"
        end
        if starts_with(fft_fail_detail, "math_fft: ") then
            set fft_fail_text to fft_fail_detail
        else
            set fft_fail_text to "math_fft: " + fft_fail_detail
        end
        // Primary failure contract: coercing a non-numeric text raises a
        // catchable Runtime failure carrying the package-prefixed reason.
        // Probe it inside a handler and re-trigger outside the handler so the
        // exact same failure propagates; hosts that return NaN from
        // to_number instead of raising fall through to the fail-closed
        // assertion below so a validator can never return a non-finite result.
        set fft_fail_coerce_raised to no
        try
            set fft_fail_ignored to to_number(fft_fail_text)
            set fft_fail_coerce_raised to no
        catch error of Runtime failure
            set fft_fail_coerce_raised to yes
        end
        if fft_fail_coerce_raised is yes then
            set fft_fail_probe to to_number(fft_fail_text)
        end
        // Guaranteed non-returning fallback for hosts that return NaN from
        // to_number instead of raising: the language assertion path always
        // fails closed, without relying on division by zero or list indexing.
        assert(no, fft_fail_text)
        give back nothing
    end
    to _fft_max_length()
        give back 4096
    end
    to _fft_max_direct_work()
        // Tight real-work budget for the O(n^2) direct DFT path: 2_097_152
        // caps direct lengths at 512 (radix-2 handles powers of two), while
        // precomputed twiddles and scalar accumulators keep each pair cheap.
        // Lengths above the cap (for example 513, 997, and 1000) are rejected
        // before any quadratic work or allocation begins.
        give back 2097152
    end
    to _fft_direct_work_cost(size)
        // Charge one realistic unit per inner (k, j) multiply-add pair plus
        // transform setup overhead; the multiplier keeps the quadratic term
        // dominant as lengths grow.
        give back size * size * 8
    end
    to _fft_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        // Redblue `is` is numeric value equality (pinned by tests): NaN and
        // infinities both yield a non-zero (or NaN) self-difference, while
        // every finite value, including signed zero, subtracts to 0.
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _fft_is_nonneg_integer(value)
        if not _fft_is_finite_number(value) then
            give back no
        end
        if value < 0 then
            give back no
        end
        // Compare the fractional remainder numerically instead of relying on
        // `is` between an integer and a float such as 4 vs 4.0.
        if value - math.floor(value) > 0 then
            give back no
        end
        give back yes
    end
    to _fft_check_length(size, label)
        if not _fft_is_nonneg_integer(size) then
            _fft_fail(label + " length must be a non-negative integer")
        end
        if size > _fft_max_length() then
            _fft_fail(label + " length " + to_text(size) + " exceeds maximum supported length " + to_text(_fft_max_length()))
        end
        give back yes
    end
    to _fft_check_direct_work(size)
        if not _fft_is_nonneg_integer(size) then
            _fft_fail("direct transform length must be a non-negative integer")
        end
        // Prevent floating-point overflow in the quadratic work cost for
        // absurdly large lengths; any size above one million is far beyond
        // the budget regardless of exact cost.
        if size > 1000000 then
            _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
        end
        if _fft_direct_work_cost(size) > _fft_max_direct_work() then
            _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " with real work cost " + to_text(_fft_direct_work_cost(size)) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
        end
        give back yes
    end
    to _fft_max_record_fields()
        // Bound per-record key validation and reconstruction work well below
        // the global node budget so a wide record cannot monopolize a call.
        give back 1024
    end
    to _fft_has(record, field)
        // Lightweight field probe: collections.field checks presence without
        // materializing a full key list for every probe on wide records.
        if not is_record(record) then
            give back no
        end
        if not is_text(field) then
            give back no
        end
        try
            set fft_has_probe to collections.field(record, field)
            give back yes
        catch fft_has_problem
            // Catch every host failure class (not just Runtime failure) so a
            // probe never escapes unlabeled; callers turn "no" into a
            // package-prefixed validation reason.
            give back no
        end
    end
    to _fft_max_key_inspections()
        // Bound total wide-record key materialization per public invocation.
        // Records of width 2 ({real, imag}) are not charged: their total cost
        // is already bounded by the 4096-sample length cap, and the transform
        // passes internal {real, imag} values through this path thousands of
        // times. Records wider than 2 fields are charged their full width, so
        // a signal repeating one aliased 1024-field record is rejected after a
        // bounded number of scans instead of O(signal_len * record_width).
        give back 16384
    end
    to _fft_key_budget_snapshot()
        // Returns the live per-invocation budget record, or nothing when no
        // public invocation is active (direct helper call).
        try
            if is_record(fft_key_budget_state) and _fft_has(fft_key_budget_state, "remaining") then
                give back fft_key_budget_state
            end
            give back nothing
        catch fft_kbs_problem
            give back nothing
        end
    end
    to _fft_key_budget_begin()
        // Fresh caller-owned budget for exactly one public invocation. The
        // guard guarantees only one invocation owns it at a time, and a
        // budget can only cause an early rejection, never a wrong result.
        set fft_key_budget_state to {remaining: _fft_max_key_inspections()}
        give back yes
    end
    to _fft_key_budget_end()
        set fft_key_budget_state to nothing
        give back yes
    end
    to _fft_key_budget_begin_scoped()
        // Direct helper calls are themselves entry points: start a fresh
        // per-invocation budget only when no outer public invocation already
        // owns one, so nested calls share the outer allowance instead of
        // resetting or double-charging it.
        set fft_kbbs_previous to _fft_key_budget_snapshot()
        if is_record(fft_kbbs_previous) then
            give back {owned: no}
        end
        _fft_key_budget_begin()
        give back {owned: yes}
    end
    to _fft_key_budget_end_scoped(scope)
        if is_record(scope) and _fft_has(scope, "owned") and scope.owned is yes then
            _fft_key_budget_end()
        end
        give back yes
    end
    to _fft_key_budget_charge(count)
        if not _fft_is_nonneg_integer(count) then
            give back _fft_fail("record key inspection budget requires a non-negative integer charge")
        end
        set fft_kbc_state to _fft_key_budget_snapshot()
        if not is_record(fft_kbc_state) then
            // Direct helper call: one bounded record inspection is allowed.
            if count > _fft_max_key_inspections() then
                give back _fft_fail("record key inspection budget exceeded; maximum " + to_text(_fft_max_key_inspections()) + " keys per invocation")
            end
            give back yes
        end
        set fft_kbc_remaining to fft_kbc_state.remaining
        if count > fft_kbc_remaining then
            give back _fft_fail("record key inspection budget exceeded; maximum " + to_text(_fft_max_key_inspections()) + " keys per invocation (possible repeated wide-record aliasing)")
        end
        set fft_key_budget_state to {remaining: fft_kbc_remaining - count}
        give back yes
    end
    to _fft_inspect_record_keys(record, label)
        // Single bounded key materialization for one record. Over-wide records
        // are still charged before the caller rejects them, so repeated
        // aliases cannot amplify into unbounded scans.
        if not is_record(record) then
            give back _fft_fail(label + " key inspection requires a record")
        end
        set fft_irk_names to keys(record)
        set fft_irk_count to length(fft_irk_names)
        if fft_irk_count > 2 then
            _fft_key_budget_charge(fft_irk_count)
        end
        give back fft_irk_names
    end
    to _fft_is_number_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 2 then
            give back no
        end
        if not _fft_is_finite_number(value[0]) then
            give back no
        end
        if not _fft_is_finite_number(value[1]) then
            give back no
        end
        give back yes
    end
    to _fft_is_complex_record(value)
        if not is_record(value) then
            give back no
        end
        // Constant-time presence probes first: a record without both fields is
        // not a complex sample, so it never pays for a key list. Only accepted
        // shapes materialize keys, through the bounded inspection helper.
        if not _fft_has(value, "real") then
            give back no
        end
        if not _fft_has(value, "imag") then
            give back no
        end
        if not _fft_is_finite_number(value.real) then
            give back no
        end
        if not _fft_is_finite_number(value.imag) then
            give back no
        end
        set fft_icr_names to _fft_inspect_record_keys(value, "complex record")
        if length(fft_icr_names) > _fft_max_record_fields() then
            give back no
        end
        give back yes
    end
    to _fft_is_complex(value)
        if _fft_is_finite_number(value) then
            give back yes
        end
        if _fft_is_number_list(value) then
            give back yes
        end
        if _fft_is_complex_record(value) then
            give back yes
        end
        give back no
    end
    to _fft_complex_at(value, label)
        if not is_text(label) then
            give back _fft_fail("complex value label must be text")
        end
        if _fft_is_finite_number(value) then
            give back {real: value, imag: 0}
        end
        if _fft_is_number_list(value) then
            give back {real: value[0], imag: value[1]}
        end
        if is_record(value) then
            // Probe the two required fields without materializing a key list.
            // Missing fields fail fast; only accepted records pay one bounded
            // key inspection for the width cap.
            if not _fft_has(value, "real") or not _fft_has(value, "imag") then
                give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
            end
            set fft_ca_names to _fft_inspect_record_keys(value, label)
            set fft_ca_count to length(fft_ca_names)
            if fft_ca_count > _fft_max_record_fields() then
                give back _fft_fail(label + " record field count " + to_text(fft_ca_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
            end
            if not _fft_is_finite_number(value.real) or not _fft_is_finite_number(value.imag) then
                give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
            end
            give back {real: value.real, imag: value.imag}
        end
        give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
    end
    to _fft_complex(value)
        give back _fft_complex_at(value, "value")
    end
    to _fft_complex_list(value)
        set fft_cl_scope to _fft_key_budget_begin_scoped()
        set fft_cl_out to []
        try
            if not is_list(value) then
                give back _fft_fail("signal must be a list")
            end
            _fft_check_length(length(value), "signal")
            set fft_cl_index to 0
            for each fft_cl_item in value
                set fft_cl_out to push(fft_cl_out, _fft_complex_at(fft_cl_item, "signal[" + to_text(fft_cl_index) + "]"))
                set fft_cl_index to fft_cl_index + 1
            end
        finally
            _fft_key_budget_end_scoped(fft_cl_scope)
        end
        give back fft_cl_out
    end
    to _fft_make_bin(real, imag, label)
        if not _fft_is_finite_number(real) then
            give back _fft_fail(label + " produced a non-finite real part")
        end
        if not _fft_is_finite_number(imag) then
            give back _fft_fail(label + " produced a non-finite imaginary part")
        end
        give back {real: real, imag: imag}
    end
    to _fft_add_validated(first, second)
        // Internal fast path for already-normalized {real, imag} operands.
        // Avoids re-running full public operand validation in every butterfly.
        set fft_addv_real to 0
        set fft_addv_imag to 0
        try
            set fft_addv_real to first.real + second.real
            set fft_addv_imag to first.imag + second.imag
        catch error of Runtime failure
            give back _fft_fail("add result is non-finite: " + to_text(failure.message))
        end
        give back _fft_make_bin(fft_addv_real, fft_addv_imag, "add result")
    end
    to _fft_add(first, second)
        set fft_add_first to _fft_complex_at(first, "add first operand")
        set fft_add_second to _fft_complex_at(second, "add second operand")
        give back _fft_add_validated(fft_add_first, fft_add_second)
    end
    to _fft_sub_validated(first, second)
        set fft_subv_real to 0
        set fft_subv_imag to 0
        try
            set fft_subv_real to first.real - second.real
            set fft_subv_imag to first.imag - second.imag
        catch error of Runtime failure
            give back _fft_fail("subtract result is non-finite: " + to_text(failure.message))
        end
        give back _fft_make_bin(fft_subv_real, fft_subv_imag, "subtract result")
    end
    to _fft_sub(first, second)
        set fft_sub_first to _fft_complex_at(first, "subtract first operand")
        set fft_sub_second to _fft_complex_at(second, "subtract second operand")
        give back _fft_sub_validated(fft_sub_first, fft_sub_second)
    end
    to _fft_mul_validated(first, second)
        set fft_mulv_real to 0
        set fft_mulv_imag to 0
        try
            set fft_mulv_real to first.real * second.real - first.imag * second.imag
            set fft_mulv_imag to first.real * second.imag + first.imag * second.real
        catch error of Runtime failure
            give back _fft_fail("multiply result is non-finite: " + to_text(failure.message))
        end
        give back _fft_make_bin(fft_mulv_real, fft_mulv_imag, "multiply result")
    end
    to _fft_mul(first, second)
        set fft_mul_first to _fft_complex_at(first, "multiply first operand")
        set fft_mul_second to _fft_complex_at(second, "multiply second operand")
        give back _fft_mul_validated(fft_mul_first, fft_mul_second)
    end
    to _fft_scale_validated(value, factor)
        if not _fft_is_finite_number(factor) then
            give back _fft_fail("scale factor must be a finite number")
        end
        set fft_scv_real to 0
        set fft_scv_imag to 0
        try
            set fft_scv_real to value.real * factor
            set fft_scv_imag to value.imag * factor
        catch error of Runtime failure
            give back _fft_fail("scale result is non-finite: " + to_text(failure.message))
        end
        give back _fft_make_bin(fft_scv_real, fft_scv_imag, "scale result")
    end
    to _fft_scale(value, factor)
        set fft_scale_value to _fft_complex_at(value, "scale operand")
        give back _fft_scale_validated(fft_scale_value, factor)
    end
    to _fft_normalize_scalar(value)
        // Redblue's "is" comparison is numeric value equality; fold -0.0 to
        // the canonical zero so output equality is deterministic.
        if is_number(value) then
            if value is 0 then
                give back 0
            end
        end
        give back value
    end
    to _fft_normalize_bin(value)
        set fft_nb_value to _fft_complex_at(value, "bin value")
        give back {real: _fft_normalize_scalar(fft_nb_value.real), imag: _fft_normalize_scalar(fft_nb_value.imag)}
    end
    to _fft_conjugate_validated(value)
        give back {real: _fft_normalize_scalar(value.real), imag: _fft_normalize_scalar(0 - value.imag)}
    end
    to _fft_conjugate(value)
        set fft_cj_value to _fft_complex_at(value, "conjugate operand")
        give back _fft_conjugate_validated(fft_cj_value)
    end
    to _fft_ensure_finite_bins(values, label)
        if not is_text(label) then
            give back _fft_fail("result label must be text")
        end
        if not is_list(values) then
            _fft_fail(label + " result must be a list")
        end
        set fft_fb_out to []
        set fft_fb_index to 0
        for each fft_fb_bin in values
            if not is_record(fft_fb_bin) then
                _fft_fail(label + " result bin is malformed")
            end
            if not _fft_has(fft_fb_bin, "real") then
                _fft_fail(label + " result bin is malformed")
            end
            if not _fft_has(fft_fb_bin, "imag") then
                _fft_fail(label + " result bin is malformed")
            end
            if not _fft_is_finite_number(fft_fb_bin.real) then
                _fft_fail(label + " produced a non-finite real part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            if not _fft_is_finite_number(fft_fb_bin.imag) then
                _fft_fail(label + " produced a non-finite imaginary part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            set fft_fb_out to push(fft_fb_out, _fft_normalize_bin(fft_fb_bin))
            set fft_fb_index to fft_fb_index + 1
        end
        give back fft_fb_out
    end
    to _fft_max_clone_depth()
        give back 64
    end
    to _fft_max_clone_nodes()
        give back 100000
    end
    to _fft_is_clone_leaf(value)
        if is_number(value) then
            give back yes
        end
        if is_text(value) then
            give back yes
        end
        if value is yes then
            give back yes
        end
        if value is no then
            give back yes
        end
        if value is nothing then
            give back yes
        end
        give back no
    end
    to _fft_is_dangerous_record_key(key)
        // Dynamic record construction must never be able to shadow runtime,
        // class, or prototype attributes or collide with language keywords.
        // The helper is directly reachable through the module import, so a
        // non-text key fails closed with the package prefix instead of leaking
        // a raw host failure from starts_with.
        if not is_text(key) then
            give back _fft_fail("record key must be text")
        end
        if starts_with(key, "__") then
            give back yes
        end
        if ends_with(key, "__") then
            give back yes
        end
        if key is in fft_reserved_record_keys then
            give back yes
        end
        give back no
    end
    to _fft_check_record_key(key)
        if not is_text(key) then
            give back _fft_fail("fft_shift record key must be text")
        end
        set fft_ck_length to length(key)
        if fft_ck_length < 1 then
            give back _fft_fail("fft_shift record key must not be empty")
        end
        if fft_ck_length > 64 then
            give back _fft_fail("fft_shift record key exceeds maximum supported key length 64")
        end
        // Convert once: the 64-character cap bounds this to at most 256 bytes.
        // Control-character and strict identifier checks then share that one
        // bounded byte view instead of allocating twice per key.
        set fft_ck_bytes to bytes.from_text(key)
        set fft_ck_byte_count to length(fft_ck_bytes)
        set fft_ck_index to 0
        while fft_ck_index < fft_ck_byte_count
            set fft_ck_byte to fft_ck_bytes[fft_ck_index]
            if fft_ck_byte < 32 or fft_ck_byte is 127 then
                give back _fft_fail("fft_shift record key contains unsupported control characters")
            end
            set fft_ck_allowed to no
            if fft_ck_index is 0 then
                if fft_ck_byte >= 65 and fft_ck_byte <= 90 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte >= 97 and fft_ck_byte <= 122 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte is 95 then
                    set fft_ck_allowed to yes
                end
            else
                if fft_ck_byte >= 48 and fft_ck_byte <= 57 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte >= 65 and fft_ck_byte <= 90 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte >= 97 and fft_ck_byte <= 122 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte is 95 then
                    set fft_ck_allowed to yes
                end
            end
            if fft_ck_allowed is not yes then
                give back _fft_fail("fft_shift record key must be a valid ASCII identifier")
            end
            set fft_ck_index to fft_ck_index + 1
        end
        if _fft_is_dangerous_record_key(key) is yes then
            give back _fft_fail("fft_shift record key uses a reserved or dangerous name")
        end
        // Preflight the exact host reconstruction constraint for every key
        // (leading underscores and host keywords vary by implementation) so an
        // accepted key never fails later after budget work is consumed.
        try
            set fft_ck_probe to collections.namedtuple([key], [0])
        catch fft_ck_problem
            give back _fft_fail("fft_shift record key is rejected by host record reconstruction")
        end
        give back yes
    end
    to _fft_clone_budget_acquire()
        // Direct compatibility helper: returns a detached handle only and
        // never activates, resets, or leaks shared budget state. Public
        // fft_shift calls keep their budget in a per-invocation record.
        give back "fft-budget-detached:" + to_text(_fft_max_clone_nodes())
    end
    to _fft_clone_budget_release(token)
        // Non-failing no-op: there is no shared budget handle to clear.
        give back yes
    end
    to _fft_clone_budget_begin(token)
        if not is_text(token) then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        if token is not _fft_clone_budget_acquire() then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        // A detached handle is accepted as an inert compatibility call and
        // cannot alter any in-flight per-invocation budget.
        give back yes
    end
    to _fft_clone_budget_end(token)
        if not is_text(token) then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        if token is not _fft_clone_budget_acquire() then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        give back yes
    end
    to _fft_deep_clone_budgeted(value, state)
        set fft_dc_scope to _fft_key_budget_begin_scoped()
        set fft_dc_scoped_result to nothing
        try
            set fft_dc_scoped_result to _fft_deep_clone_budgeted_impl(value, state)
        finally
            _fft_key_budget_end_scoped(fft_dc_scope)
        end
        give back fft_dc_scoped_result
    end
    to _fft_deep_clone_budgeted_impl(value, state)
        // Iterative deep copy of arbitrary values for fft_shift output.
        // Redblue module variables are shared, so an explicit work stack is
        // used instead of recursion. Numbers normalize signed zero. Opaque or
        // mutable container values are rejected instead of being aliased.
        // The node budget lives in the caller-owned state record: public
        // fft_shift shares one fresh budget across its slots, while direct
        // calls receive a fresh local budget and can never reset another
        // invocation's allowance.
        if not is_record(state) or not _fft_has(state, "remaining") then
            _fft_fail("clone budget helper requires a per-invocation budget state")
        end
        set fft_dc_remaining to state.remaining
        if not _fft_is_nonneg_integer(fft_dc_remaining) then
            _fft_fail("clone budget helper requires a non-negative integer node budget")
        end
        if fft_dc_remaining > _fft_max_clone_nodes() then
            _fft_fail("clone budget helper budget exceeds maximum supported node budget " + to_text(_fft_max_clone_nodes()))
        end
        set fft_dc_result to nothing
        set fft_dc_work to collections.deque([["visit", value, 0]])
        set fft_dc_results to collections.deque([])
        set fft_dc_max_depth to _fft_max_clone_depth()
        try
            if fft_dc_remaining < 1 then
                _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
            end
            set fft_dc_remaining to fft_dc_remaining - 1
            while length(fft_dc_work) > 0
                set fft_dc_popped to collections.pop_right(fft_dc_work)
                set fft_dc_work to fft_dc_popped.deque
                set fft_dc_task to fft_dc_popped.value
                set fft_dc_kind to fft_dc_task[0]
                if fft_dc_kind is "visit" then
                    set fft_dc_item to fft_dc_task[1]
                    set fft_dc_depth to fft_dc_task[2]
                    if fft_dc_depth > fft_dc_max_depth then
                        _fft_fail("fft_shift deep copy exceeds maximum nesting depth " + to_text(fft_dc_max_depth) + " (possible cycle)")
                    end
                    if is_list(fft_dc_item) then
                        set fft_dc_count to length(fft_dc_item)
                        if fft_dc_remaining < fft_dc_count then
                            _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        set fft_dc_remaining to fft_dc_remaining - fft_dc_count
                        set fft_dc_work to collections.push_right(fft_dc_work, ["build_list", fft_dc_count])
                        set fft_dc_index to fft_dc_count - 1
                        while fft_dc_index >= 0
                            set fft_dc_work to collections.push_right(fft_dc_work, ["visit", fft_dc_item[fft_dc_index], fft_dc_depth + 1])
                            set fft_dc_index to fft_dc_index - 1
                        end
                    else if is_record(fft_dc_item) then
                        // Refuse before materializing any key list when even the
                        // base record node cannot fit the remaining budget.
                        if fft_dc_remaining < 1 then
                            _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        set fft_dc_names to keys(fft_dc_item)
                        set fft_dc_count to length(fft_dc_names)
                        // Budget-check before per-key validation or enqueueing
                        // so oversized records win over key errors and no
                        // validation work runs until the field count is paid.
                        if fft_dc_remaining < fft_dc_count then
                            _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        if fft_dc_count > _fft_max_record_fields() then
                            _fft_fail("fft_shift record field count " + to_text(fft_dc_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
                        end
                        // Charge wide-record key materialization against the
                        // per-invocation budget. The scan above is the only
                        // unbounded one and is capped by the field-count check;
                        // every repeat of an aliased wide record pays here, so
                        // total work stays bounded instead of growing with
                        // signal_len * record_width.
                        if fft_dc_count > 2 then
                            _fft_key_budget_charge(fft_dc_count)
                        end
                        set fft_dc_remaining to fft_dc_remaining - fft_dc_count
                        set fft_dc_key_index to 0
                        while fft_dc_key_index < fft_dc_count
                            _fft_check_record_key(fft_dc_names[fft_dc_key_index])
                            set fft_dc_key_index to fft_dc_key_index + 1
                        end
                        set fft_dc_work to collections.push_right(fft_dc_work, ["build_record", fft_dc_names])
                        set fft_dc_index to fft_dc_count - 1
                        while fft_dc_index >= 0
                            set fft_dc_work to collections.push_right(fft_dc_work, ["visit", collections.field(fft_dc_item, fft_dc_names[fft_dc_index]), fft_dc_depth + 1])
                            set fft_dc_index to fft_dc_index - 1
                        end
                    else if _fft_is_clone_leaf(fft_dc_item) then
                        set fft_dc_results to collections.push_right(fft_dc_results, _fft_normalize_scalar(fft_dc_item))
                    else
                        _fft_fail("fft_shift deep copy does not support mutable or opaque values")
                    end
                else if fft_dc_kind is "build_list" then
                    set fft_dc_count to fft_dc_task[1]
                    set fft_dc_values to []
                    set fft_dc_index to 0
                    while fft_dc_index < fft_dc_count
                        set fft_dc_result_popped to collections.pop_right(fft_dc_results)
                        set fft_dc_results to fft_dc_result_popped.deque
                        set fft_dc_values to push(fft_dc_values, fft_dc_result_popped.value)
                        set fft_dc_index to fft_dc_index + 1
                    end
                    set fft_dc_results to collections.push_right(fft_dc_results, reverse(fft_dc_values))
                else if fft_dc_kind is "build_record" then
                    set fft_dc_names to fft_dc_task[1]
                    set fft_dc_values to []
                    set fft_dc_index to 0
                    while fft_dc_index < length(fft_dc_names)
                        set fft_dc_result_popped to collections.pop_right(fft_dc_results)
                        set fft_dc_results to fft_dc_result_popped.deque
                        set fft_dc_values to push(fft_dc_values, fft_dc_result_popped.value)
                        set fft_dc_index to fft_dc_index + 1
                    end
                    set fft_dc_ordered_values to reverse(fft_dc_values)
                    set fft_dc_built to nothing
                    try
                        set fft_dc_built to collections.namedtuple(fft_dc_names, fft_dc_ordered_values)
                    catch fft_dc_problem
                        _fft_fail("fft_shift could not reconstruct record safely: record reconstruction rejected by host")
                    end
                    set fft_dc_results to collections.push_right(fft_dc_results, fft_dc_built)
                end
            end
            set fft_dc_final to collections.pop_right(fft_dc_results)
            set fft_dc_result to fft_dc_final.value
        finally
            // Budget state is caller-owned; no shared cleanup is required.
            set fft_dc_cleanup to yes
        end
        give back {value: fft_dc_result, remaining: fft_dc_remaining}
    end
    to _fft_deep_clone(value)
        set fft_dc_fresh_state to {remaining: _fft_max_clone_nodes()}
        set fft_dc_fresh_clone to _fft_deep_clone_budgeted(value, fft_dc_fresh_state)
        give back fft_dc_fresh_clone.value
    end
    to _fft_hypot(real, imag)
        if not _fft_is_finite_number(real) then
            give back _fft_fail("hypot real part must be a finite number")
        end
        if not _fft_is_finite_number(imag) then
            give back _fft_fail("hypot imaginary part must be a finite number")
        end
        set fft_h_a to math.abs(real)
        set fft_h_b to math.abs(imag)
        set fft_h_scale to fft_h_a
        if fft_h_b > fft_h_scale then
            set fft_h_scale to fft_h_b
        end
        if fft_h_scale is 0 then
            give back 0
        end
        set fft_h_r to fft_h_a / fft_h_scale
        set fft_h_i to fft_h_b / fft_h_scale
        set fft_h_q to math.sqrt(fft_h_r * fft_h_r + fft_h_i * fft_h_i)
        set fft_h_limit to 1.7976931348623157e308
        if fft_h_q > 0 and fft_h_scale > fft_h_limit / fft_h_q then
            _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        set fft_h_result to fft_h_scale * fft_h_q
        if not _fft_is_finite_number(fft_h_result) then
            _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        give back _fft_normalize_scalar(fft_h_result)
    end
    to _fft_is_power_of_two(value)
        if not _fft_is_nonneg_integer(value) then
            give back no
        end
        if value < 1 then
            give back no
        end
        // The transform surface caps lengths at 4096, so larger values can
        // never be a supported radix-2 length; reject before the factoring
        // loop so absurdly large numeric inputs cannot burn iterations.
        if value > _fft_max_length() then
            give back no
        end
        set fft_p2_remaining to value
        while fft_p2_remaining % 2 is 0
            set fft_p2_remaining to math.floor(fft_p2_remaining / 2)
        end
        if fft_p2_remaining < 2 then
            give back yes
        end
        give back no
    end
    to _fft_log2(value)
        if not _fft_is_nonneg_integer(value) then
            give back _fft_fail("log2 value must be a non-negative integer")
        end
        if value < 1 then
            give back _fft_fail("log2 value must be at least 1")
        end
        if value > _fft_max_length() then
            give back _fft_fail("log2 value exceeds maximum supported length")
        end
        if not _fft_is_power_of_two(value) then
            give back _fft_fail("log2 value must be a power of two")
        end
        set fft_lg_remaining to value
        set fft_lg_bits to 0
        while fft_lg_remaining > 1
            set fft_lg_remaining to math.floor(fft_lg_remaining / 2)
            set fft_lg_bits to fft_lg_bits + 1
        end
        give back fft_lg_bits
    end
    to _fft_bit_reverse(index, bits)
        if not _fft_is_nonneg_integer(index) then
            give back _fft_fail("bit reverse index must be a non-negative integer")
        end
        if not _fft_is_nonneg_integer(bits) then
            give back _fft_fail("bit reverse width must be a non-negative integer")
        end
        set fft_br_cap to _fft_max_length()
        set fft_br_max_bits to _fft_log2(fft_br_cap)
        if bits > fft_br_max_bits then
            give back _fft_fail("bit reverse width exceeds maximum supported bit width " + to_text(fft_br_max_bits))
        end
        if index >= fft_br_cap then
            give back _fft_fail("bit reverse index exceeds maximum supported length " + to_text(fft_br_cap))
        end
        set fft_br_limit to math.pow(2, bits)
        if index >= fft_br_limit then
            give back _fft_fail("bit reverse index " + to_text(index) + " must be less than 2^" + to_text(bits) + " for bit width " + to_text(bits))
        end
        set fft_br_source to index
        set fft_br_result to 0
        set fft_br_position to 0
        while fft_br_position < bits
            set fft_br_result to fft_br_result * 2 + fft_br_source % 2
            set fft_br_source to math.floor(fft_br_source / 2)
            set fft_br_position to fft_br_position + 1
        end
        give back fft_br_result
    end
    to _fft_radix2_validated(values)
        // Fast internal radix-2 path for already-validated complex records.
        // Length/power-of-two/budget checks and public operand validation are
        // performed once by the calling checked helper.
        set fft_r2v_n to length(values)
        set fft_r2v_bits to _fft_log2(fft_r2v_n)
        set fft_r2v_work to []
        set fft_r2v_index to 0
        while fft_r2v_index < fft_r2v_n
            set fft_r2v_source to _fft_bit_reverse(fft_r2v_index, fft_r2v_bits)
            set fft_r2v_work to push(fft_r2v_work, values[fft_r2v_source])
            set fft_r2v_index to fft_r2v_index + 1
        end
        set fft_r2v_size to 2
        while fft_r2v_size <= fft_r2v_n
            set fft_r2v_half to math.floor(fft_r2v_size / 2)
            set fft_r2v_angle_step to (0 - 2) * _fft_pi() / fft_r2v_size
            set fft_r2v_twiddles to []
            set fft_r2v_k to 0
            while fft_r2v_k < fft_r2v_half
                set fft_r2v_angle to fft_r2v_angle_step * fft_r2v_k
                set fft_r2v_twiddles to push(fft_r2v_twiddles, {real: math.cos(fft_r2v_angle), imag: math.sin(fft_r2v_angle)})
                set fft_r2v_k to fft_r2v_k + 1
            end
            set fft_r2v_next to []
            set fft_r2v_start to 0
            while fft_r2v_start < fft_r2v_n
                set fft_r2v_k to 0
                while fft_r2v_k < fft_r2v_half
                    set fft_r2v_t to _fft_mul_validated(fft_r2v_twiddles[fft_r2v_k], fft_r2v_work[fft_r2v_start + fft_r2v_k + fft_r2v_half])
                    set fft_r2v_next to push(fft_r2v_next, _fft_add_validated(fft_r2v_work[fft_r2v_start + fft_r2v_k], fft_r2v_t))
                    set fft_r2v_k to fft_r2v_k + 1
                end
                set fft_r2v_k to 0
                while fft_r2v_k < fft_r2v_half
                    set fft_r2v_t to _fft_mul_validated(fft_r2v_twiddles[fft_r2v_k], fft_r2v_work[fft_r2v_start + fft_r2v_k + fft_r2v_half])
                    set fft_r2v_next to push(fft_r2v_next, _fft_sub_validated(fft_r2v_work[fft_r2v_start + fft_r2v_k], fft_r2v_t))
                    set fft_r2v_k to fft_r2v_k + 1
                end
                set fft_r2v_start to fft_r2v_start + fft_r2v_size
            end
            set fft_r2v_work to fft_r2v_next
            set fft_r2v_size to fft_r2v_size * 2
        end
        give back _fft_ensure_finite_bins(fft_r2v_work, "radix2 transform")
    end
    to _fft_radix2_checked(values)
        // Self-validating radix-2 path: callable directly through the module
        // import, so never trust length, power-of-two, or element invariants.
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        _fft_check_length(fft_r2_n, "radix2 input")
        if not _fft_is_power_of_two(fft_r2_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        give back _fft_radix2_validated(fft_r2_values)
    end
    to _fft_radix2(values)
        if not is_list(values) then
            _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        _fft_check_length(fft_r2_n, "radix2 input")
        if not _fft_is_power_of_two(fft_r2_n) then
            _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        give back _fft_radix2_validated(fft_r2_values)
    end
    to _fft_direct_validated(values)
        // Fast internal direct DFT for already-validated complex records.
        // Twiddles are precomputed once and the phase index is reduced modulo
        // n before indexing them, keeping both work and angle precision tight.
        set fft_dv_n to length(values)
        set fft_dv_result to []
        try
            set fft_dv_twiddle_real to []
            set fft_dv_twiddle_imag to []
            set fft_dv_t to 0
            while fft_dv_t < fft_dv_n
                set fft_dv_angle to (0 - 2) * _fft_pi() * fft_dv_t / fft_dv_n
                set fft_dv_twiddle_real to push(fft_dv_twiddle_real, math.cos(fft_dv_angle))
                set fft_dv_twiddle_imag to push(fft_dv_twiddle_imag, math.sin(fft_dv_angle))
                set fft_dv_t to fft_dv_t + 1
            end
            set fft_dv_k to 0
            while fft_dv_k < fft_dv_n
                set fft_dv_sum_real to 0
                set fft_dv_sum_imag to 0
                set fft_dv_phase_index to 0
                set fft_dv_j to 0
                while fft_dv_j < fft_dv_n
                    set fft_dv_sample to values[fft_dv_j]
                    set fft_dv_wr to fft_dv_twiddle_real[fft_dv_phase_index]
                    set fft_dv_wi to fft_dv_twiddle_imag[fft_dv_phase_index]
                    set fft_dv_sum_real to fft_dv_sum_real + fft_dv_sample.real * fft_dv_wr - fft_dv_sample.imag * fft_dv_wi
                    set fft_dv_sum_imag to fft_dv_sum_imag + fft_dv_sample.real * fft_dv_wi + fft_dv_sample.imag * fft_dv_wr
                    set fft_dv_phase_index to fft_dv_phase_index + fft_dv_k
                    if fft_dv_phase_index >= fft_dv_n then
                        set fft_dv_phase_index to fft_dv_phase_index - fft_dv_n
                    end
                    set fft_dv_j to fft_dv_j + 1
                end
                set fft_dv_result to push(fft_dv_result, _fft_make_bin(fft_dv_sum_real, fft_dv_sum_imag, "direct transform"))
                set fft_dv_k to fft_dv_k + 1
            end
            set fft_dv_result to _fft_ensure_finite_bins(fft_dv_result, "direct transform")
        catch error of Runtime failure
            give back _fft_fail("direct transform produced a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        give back fft_dv_result
    end
    to _fft_direct_checked(values)
        // Self-validating direct path: callable directly through the module
        // import, so enforce length, work budget, and complex element checks.
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        _fft_check_length(fft_d_n, "direct input")
        _fft_check_direct_work(fft_d_n)
        set fft_d_values to _fft_complex_list(values)
        give back _fft_direct_validated(fft_d_values)
    end
    to _fft_direct(values)
        if not is_list(values) then
            _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            _fft_fail("direct input must not be empty")
        end
        _fft_check_length(fft_d_n, "direct input")
        _fft_check_direct_work(fft_d_n)
        set fft_d_values to _fft_complex_list(values)
        give back _fft_direct_validated(fft_d_values)
    end
    to _fft_conjugated_validated(values)
        set fft_cgv_out to []
        for each fft_cgv_item in values
            set fft_cgv_out to push(fft_cgv_out, _fft_conjugate_validated(fft_cgv_item))
        end
        give back fft_cgv_out
    end
    to _fft_conjugated_checked(values)
        // Self-validating conjugated path: callable directly via module import.
        if not is_list(values) then
            give back _fft_fail("conjugated input must be a list")
        end
        _fft_check_length(length(values), "conjugated input")
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_validated(fft_cg_values)
    end
    to _fft_conjugated(values)
        if not is_list(values) then
            _fft_fail("conjugated input must be a list")
        end
        _fft_check_length(length(values), "conjugated input")
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_validated(fft_cg_values)
    end
    to _fft_now_seconds()
        try
            set fft_now_clock to time.now()
            give back fft_now_clock.seconds + fft_now_clock.nanoseconds / 1000000000
        catch fft_now_problem
            give back 0
        end
    end
    to _fft_guard_lease_seconds()
        // Lease keeps a crashed/abandoned claim from wedging the module forever
        // while still rejecting genuine concurrent/reentrant invocations.
        give back 30
    end
    to _fft_guard_clear()
        set fft_busy to no
        set fft_busy_owner to ""
        set fft_busy_expires to 0
        give back yes
    end
    to _fft_guard_snapshot()
        // Single source of truth for the single-flight guard. Returns the live
        // owner token, "" when free, "expired" for a lapsed lease, or
        // "corrupted" for any unexpected value. The first call also creates the
        // guard globals: module-level bindings would shadow function writes and
        // make the guard read-only. Presence of the generation counter is the
        // initialization marker, so a busy-but-damaged guard is reported as
        // corrupted instead of reset.
        set fft_gs_initialized to no
        try
            set fft_gs_marker to fft_busy_generation
            set fft_gs_initialized to yes
        catch fft_gs_problem
            set fft_gs_initialized to no
        end
        if fft_gs_initialized is not yes then
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_generation to 0
            set fft_busy_expires to 0
            give back ""
        end
        if not _fft_is_nonneg_integer(fft_busy_generation) then
            give back "corrupted"
        end
        if fft_busy is yes then
            if is_text(fft_busy_owner) and length(fft_busy_owner) > 0 then
                if not _fft_is_finite_number(fft_busy_expires) then
                    give back "corrupted"
                end
                if _fft_now_seconds() > fft_busy_expires then
                    give back "expired"
                end
                give back fft_busy_owner
            end
            give back "corrupted"
        end
        if fft_busy is no then
            if is_text(fft_busy_owner) and length(fft_busy_owner) is 0 then
                give back ""
            end
            give back "corrupted"
        end
        give back "corrupted"
    end
    to _fft_busy_claim(label)
        // Fail-closed atomic-style claim: one owner token per invocation, a
        // unique nonce/generation, a bounded lease, and a corrupted guard
        // refuses to start rather than running on another invocation's state.
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_claim_holder to _fft_guard_snapshot()
        if fft_claim_holder is "corrupted" then
            give back _fft_fail("single-flight guard state is corrupted; refusing to start " + label)
        end
        if fft_claim_holder is "expired" then
            _fft_guard_clear()
            set fft_claim_holder to ""
        end
        if fft_claim_holder is not "" then
            give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
        end
        set fft_busy_generation to fft_busy_generation + 1
        // Owner tokens carry a per-claim nonce that is not derivable from the
        // label or generation, so another caller cannot guess a live token
        // and release this invocation's claim.
        set fft_claim_nonce to 0
        try
            set fft_claim_clock to time.now()
            set fft_claim_nonce to fft_claim_clock.nanoseconds
        catch fft_claim_problem
            set fft_claim_nonce to 0
        end
        set fft_busy_owner to label + "#" + to_text(fft_busy_generation) + "#" + to_text(fft_claim_nonce)
        set fft_busy to yes
        set fft_busy_expires to _fft_now_seconds() + _fft_guard_lease_seconds()
        give back fft_busy_owner
    end
    to _fft_busy_unclaim(token)
        // Release only the exact owner token; a stale, forged, or duplicated
        // release can never clear another invocation's claim.
        if not is_text(token) then
            give back _fft_fail("busy guard release requires an internal invocation token")
        end
        set fft_unclaim_holder to _fft_guard_snapshot()
        if fft_unclaim_holder is "corrupted" then
            give back _fft_fail("single-flight guard state is corrupted; refusing to release")
        end
        if fft_unclaim_holder is "expired" then
            _fft_guard_clear()
            give back _fft_fail("busy guard release requires a live invocation token")
        end
        if fft_unclaim_holder is "" then
            give back _fft_fail("busy guard release requires a live invocation token")
        end
        if fft_unclaim_holder is not token then
            give back _fft_fail("busy guard release requires the owning invocation token")
        end
        _fft_guard_clear()
        give back yes
    end
    to _fft_busy_check(label)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_check_holder to _fft_guard_snapshot()
        if fft_check_holder is "corrupted" then
            give back _fft_fail("single-flight guard state is corrupted; refusing to run " + label)
        end
        if fft_check_holder is "expired" then
            _fft_guard_clear()
            give back yes
        end
        if fft_check_holder is not "" then
            give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
        end
        give back yes
    end
    to _fft_busy_acquire(label)
        // Direct compatibility helper: returns a detached descriptive handle
        // and never mutates the shared busy flag. Public wrappers claim the real
        // single-flight guard through _fft_busy_claim.
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        give back "fft-invoke-detached:" + label
    end
    to _fft_busy_release(token)
        // Non-failing no-op: detached handles never own shared busy state.
        give back yes
    end
    to _fft_busy_enter(label, token)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        if not is_text(token) then
            give back _fft_fail("busy guard helper requires an internal invocation token")
        end
        // Detached tokens from direct acquire calls are not live public
        // invocation capabilities and cannot toggle or wedge the guard.
        give back _fft_fail("busy guard helper requires an internal invocation token")
    end
    to _fft_busy_exit(token)
        if not is_text(token) then
            give back _fft_fail("busy guard helper requires an internal invocation token")
        end
        give back _fft_fail("busy guard helper requires an internal invocation token")
    end
    to _fft_core(signal)
        // Self-validating transform core; shared by fft and magnitude_spectrum.
        if not is_list(signal) then
            give back _fft_fail("signal must be a list")
        end
        set fft_n to length(signal)
        _fft_check_length(fft_n, "signal")
        if fft_n is 0 then
            give back []
        end
        set fft_is_radix to _fft_is_power_of_two(fft_n)
        if not fft_is_radix then
            // Budget validation stays ahead of element validation and outside
            // the arithmetic try block so an over-budget input is rejected
            // before any sample work or relabeling as overflow.
            _fft_check_direct_work(fft_n)
        end
        set fft_values to _fft_complex_list(signal)
        set fft_result to []
        try
            if fft_is_radix then
                set fft_result to _fft_radix2_validated(fft_values)
            else
                set fft_result to _fft_direct_validated(fft_values)
            end
        catch error of Runtime failure
            _fft_fail("transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        give back _fft_ensure_finite_bins(fft_result, "fft")
    end
    to fft(signal)
        set fft_claim_token to _fft_busy_claim("transform")
        _fft_key_budget_begin()
        set fft_guard_result to []
        set fft_guard_failed to no
        set fft_guard_error to ""
        try
            try
                set fft_guard_result to _fft_core(signal)
            catch error of Runtime failure
                set fft_guard_failed to yes
                set fft_guard_error to failure.message
            end
        catch fft_g_caught_error
            set fft_guard_failed to yes
            set fft_guard_error to "transform failed with an unexpected runtime error"
        finally
            _fft_key_budget_end()
            _fft_busy_unclaim(fft_claim_token)
        end
        if fft_guard_failed is yes then
            give back _fft_fail(fft_guard_error)
        end
        give back fft_guard_result
    end
    to ifft(spectrum)
        // Validate once; pre-scale conjugated inputs by 1/N before
        // transforming so finite near-max spectra never overflow intermediate
        // sums, then normalize signed zero on every output bin.
        set fft_if_claim_token to _fft_busy_claim("inverse transform")
        _fft_key_budget_begin()
        set fft_if_guard_result to []
        set fft_if_guard_failed to no
        set fft_if_guard_error to ""
        try
            try
                if not is_list(spectrum) then
                    _fft_fail("signal must be a list")
                end
                set fft_if_n to length(spectrum)
                _fft_check_length(fft_if_n, "signal")
                if fft_if_n is 0 then
                    set fft_if_guard_result to []
                else
                    set fft_if_is_radix to _fft_is_power_of_two(fft_if_n)
                    if not fft_if_is_radix then
                        _fft_check_direct_work(fft_if_n)
                    end
                    set fft_if_values to _fft_complex_list(spectrum)
                    set fft_if_out to []
                    try
                        set fft_if_transformed to []
                        set fft_if_conjugated to _fft_conjugated_validated(fft_if_values)
                        set fft_if_scale to 1 / fft_if_n
                        // Normal path: transform unscaled and post-scale by
                        // 1/N so tiny finite inputs do not lose precision to
                        // denormal underflow during pre-scaling.
                        set fft_if_overflowed to no
                        try
                            if fft_if_is_radix then
                                set fft_if_transformed to _fft_radix2_validated(fft_if_conjugated)
                            else
                                set fft_if_transformed to _fft_direct_validated(fft_if_conjugated)
                            end
                        catch error of Runtime failure
                            set fft_if_overflowed to yes
                        end
                        if fft_if_overflowed is yes then
                            // Overflow-safe fallback for near-max spectra:
                            // pre-scale conjugated inputs by 1/N so finite
                            // near-max sums never overflow, then only
                            // conjugate the already-scaled output.
                            set fft_if_scaled to []
                            for each fft_if_item in fft_if_conjugated
                                set fft_if_scaled to push(fft_if_scaled, _fft_scale_validated(fft_if_item, fft_if_scale))
                            end
                            if fft_if_is_radix then
                                set fft_if_transformed to _fft_radix2_validated(fft_if_scaled)
                            else
                                set fft_if_transformed to _fft_direct_validated(fft_if_scaled)
                            end
                            for each fft_if_item in fft_if_transformed
                                set fft_if_out to push(fft_if_out, _fft_conjugate_validated(fft_if_item))
                            end
                        else
                            for each fft_if_item in fft_if_transformed
                                set fft_if_out to push(fft_if_out, _fft_scale_validated(_fft_conjugate_validated(fft_if_item), fft_if_scale))
                            end
                        end
                    catch error of Runtime failure
                        _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
                    end
                    set fft_if_guard_result to _fft_ensure_finite_bins(fft_if_out, "inverse transform")
                end
            catch error of Runtime failure
                set fft_if_guard_failed to yes
                set fft_if_guard_error to failure.message
            end
        catch fft_if_caught_error
            set fft_if_guard_failed to yes
            set fft_if_guard_error to "inverse transform failed with an unexpected runtime error"
        finally
            _fft_key_budget_end()
            _fft_busy_unclaim(fft_if_claim_token)
        end
        if fft_if_guard_failed is yes then
            give back _fft_fail(fft_if_guard_error)
        end
        give back fft_if_guard_result
    end
    to fft_shift(spectrum)
        set fft_s_claim_token to _fft_busy_claim("fft_shift")
        _fft_key_budget_begin()
        set fft_s_budget_state to {remaining: _fft_max_clone_nodes()}
        set fft_s_guard_result to []
        set fft_s_guard_failed to no
        set fft_s_guard_error to ""
        try
            try
                if not is_list(spectrum) then
                    _fft_fail("spectrum must be a list")
                end
                set fft_s_n to length(spectrum)
                _fft_check_length(fft_s_n, "spectrum")
                if fft_s_n is 0 then
                    set fft_s_guard_result to []
                else
                    set fft_s_shift to math.floor(fft_s_n / 2)
                    set fft_s_out to []
                    set fft_s_index to 0
                    while fft_s_index < fft_s_n
                        set fft_s_source to fft_s_index - fft_s_shift
                        while fft_s_source < 0
                            set fft_s_source to fft_s_source + fft_s_n
                        end
                        set fft_s_source to fft_s_source % fft_s_n
                        set fft_s_cloned to _fft_deep_clone_budgeted(spectrum[fft_s_source], fft_s_budget_state)
                        set fft_s_budget_state to {remaining: fft_s_cloned.remaining}
                        set fft_s_out to push(fft_s_out, fft_s_cloned.value)
                        set fft_s_index to fft_s_index + 1
                    end
                    set fft_s_guard_result to fft_s_out
                end
            catch error of Runtime failure
                set fft_s_guard_failed to yes
                set fft_s_guard_error to failure.message
            end
        catch fft_s_caught_error
            set fft_s_guard_failed to yes
            set fft_s_guard_error to "fft_shift failed with an unexpected runtime error"
        finally
            _fft_key_budget_end()
            _fft_busy_unclaim(fft_s_claim_token)
        end
        if fft_s_guard_failed is yes then
            give back _fft_fail(fft_s_guard_error)
        end
        give back fft_s_guard_result
    end
    to magnitude_spectrum(signal)
        set fft_ms_claim_token to _fft_busy_claim("magnitude spectrum")
        _fft_key_budget_begin()
        set fft_ms_guard_result to []
        set fft_ms_guard_failed to no
        set fft_ms_guard_error to ""
        try
            try
                set fft_ms_values to _fft_core(signal)
                set fft_ms_out to []
                for each fft_ms_item in fft_ms_values
                    set fft_ms_out to push(fft_ms_out, _fft_hypot(fft_ms_item.real, fft_ms_item.imag))
                end
                set fft_ms_guard_result to fft_ms_out
            catch error of Runtime failure
                set fft_ms_guard_failed to yes
                set fft_ms_guard_error to failure.message
            end
        catch fft_ms_caught_error
            set fft_ms_guard_failed to yes
            set fft_ms_guard_error to "magnitude spectrum failed with an unexpected runtime error"
        finally
            _fft_key_budget_end()
            _fft_busy_unclaim(fft_ms_claim_token)
        end
        if fft_ms_guard_failed is yes then
            give back _fft_fail(fft_ms_guard_error)
        end
        give back fft_ms_guard_result
    end
    export fft, ifft, fft_shift, magnitude_spectrum
end
