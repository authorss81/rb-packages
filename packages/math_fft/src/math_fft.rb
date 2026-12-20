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
    // The deny list is intentionally complete across every host language this
    // package claims to run on (Redblue, Python, JavaScript, Java, C/C++,
    // Ruby). Caller-supplied keys are reconstructed through host record
    // constructors, so any name that is a keyword or a hazardous attribute in
    // ANY of those hosts is rejected up front, before any budget work.
    set fft_reserved_record_keys to ["constructor", "prototype", "toString", "toLocaleString", "valueOf", "hasOwnProperty", "isPrototypeOf", "propertyIsEnumerable", "__defineGetter__", "__defineSetter__", "__lookupGetter__", "__lookupSetter__", "__proto__", "_fields", "_field_defaults", "_replace", "_asdict", "_make", "and", "as", "back", "break", "can", "catch", "constant", "each", "else", "end", "expect", "export", "extends", "fail", "finally", "for", "from", "give", "has", "if", "import", "in", "is", "might", "mod", "module", "no", "not", "nothing", "object", "or", "print", "repeat", "return", "say", "set", "skip", "test", "then", "this", "times", "to", "try", "unless", "until", "while", "yes", "true", "false", "null", "assert", "async", "await", "class", "continue", "def", "del", "elif", "except", "global", "lambda", "nonlocal", "pass", "raise", "with", "yield", "abstract", "boolean", "byte", "case", "char", "debugger", "default", "delete", "do", "double", "enum", "eval", "final", "float", "function", "goto", "implements", "instanceof", "int", "interface", "let", "long", "native", "new", "package", "private", "protected", "public", "short", "static", "super", "switch", "synchronized", "throw", "throws", "transient", "typeof", "var", "void", "volatile", "arguments", "undefined", "NaN", "Infinity", "nil", "self", "begin", "ensure", "next", "redo", "rescue", "retry", "then", "undef", "when", "alias", "defined", "elsif", "const", "True", "False", "None"]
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
        set fft_cd_prefix to "Cannot read '"
        set fft_cd_suffix to "' as a number"
        set fft_cd_guard to 0
        while fft_cd_guard < 16
            if starts_with(fft_cd_detail, fft_cd_prefix) and ends_with(fft_cd_detail, fft_cd_suffix) then
                // Strip exactly one outer wrapper prefix/suffix by rebuilding
                // through split/join, preserving any identical text that is
                // part of the caller-supplied reason. No text.slice index is
                // used, so multi-byte text stays safe across runtimes.
                set fft_cd_prefix_parts to text.split(fft_cd_detail, fft_cd_prefix)
                if length(fft_cd_prefix_parts) > 1 then
                    set fft_cd_detail to text.join(skip(fft_cd_prefix_parts, 1), fft_cd_prefix)
                end
                set fft_cd_suffix_parts to text.split(fft_cd_detail, fft_cd_suffix)
                if length(fft_cd_suffix_parts) > 0 then
                    set fft_cd_detail to text.join(take(fft_cd_suffix_parts, length(fft_cd_suffix_parts) - 1), fft_cd_suffix)
                end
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
        catch fft_host_problem
            set fft_fail_coerce_raised to yes
        end
        if fft_fail_coerce_raised is yes then
            set fft_fail_probe to to_number(fft_fail_text)
        end
        // Guaranteed non-returning fallback for hosts that return NaN from
        // to_number instead of raising. Assertions can be disabled in
        // production builds, so the assertion is never the only fail-closed
        // path: indexing an empty list aborts in every runtime configuration
        // and cannot be stubbed through math or text coercion. Every validator
        // relies on _fft_fail never returning, so this line is load-bearing.
        assert(no, fft_fail_text)
        set fft_fail_guard to [][0]
        give back fft_fail_guard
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
            give back _fft_fail(label + " length must be a non-negative integer")
        end
        if size > _fft_max_length() then
            give back _fft_fail(label + " length " + to_text(size) + " exceeds maximum supported length " + to_text(_fft_max_length()))
        end
        give back yes
    end
    to _fft_check_direct_work(size)
        if not _fft_is_nonneg_integer(size) then
            give back _fft_fail("direct transform length must be a non-negative integer")
        end
        // Prevent floating-point overflow in the quadratic work cost for
        // absurdly large lengths; any size above one million is far beyond
        // the budget regardless of exact cost.
        if size > 1000000 then
            give back _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
        end
        if _fft_direct_work_cost(size) > _fft_max_direct_work() then
            give back _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " with real work cost " + to_text(_fft_direct_work_cost(size)) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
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
    to _fft_secure_equal(first, second)
        // Constant-time-ish byte comparison for capability tokens. It always
        // scans the longer input length without early exit and combines a
        // length difference with a running byte-difference accumulator, so
        // callers never branch on a matching prefix. Non-text inputs are
        // rejected without comparing contents.
        if not is_text(first) or not is_text(second) then
            give back no
        end
        set fft_se_a to bytes.from_text(first)
        set fft_se_b to bytes.from_text(second)
        set fft_se_la to length(fft_se_a)
        set fft_se_lb to length(fft_se_b)
        set fft_se_n to fft_se_la
        if fft_se_lb > fft_se_n then
            set fft_se_n to fft_se_lb
        end
        set fft_se_diff to fft_se_la - fft_se_lb
        if fft_se_diff < 0 then
            set fft_se_diff to 0 - fft_se_diff
        end
        set fft_se_acc to fft_se_diff
        set fft_se_index to 0
        while fft_se_index < fft_se_n
            set fft_se_av to 0
            set fft_se_bv to 0
            if fft_se_index < fft_se_la then
                set fft_se_av to fft_se_a[fft_se_index]
            end
            if fft_se_index < fft_se_lb then
                set fft_se_bv to fft_se_b[fft_se_index]
            end
            set fft_se_delta to fft_se_av - fft_se_bv
            set fft_se_acc to fft_se_acc + (fft_se_delta * fft_se_delta)
            set fft_se_index to fft_se_index + 1
        end
        if fft_se_acc is 0 then
            give back yes
        end
        give back no
    end
    to _fft_is_strict_uuid_text(value)
        // Strict RFC-4122 textual UUID shape: 36 characters, dashes at
        // 8/13/18/23, and hexadecimal elsewhere. Both lowercase and uppercase
        // hex are accepted because host UUID generators differ in casing;
        // short, clock-derived, or non-UUID text is still rejected.
        if not is_text(value) then
            give back no
        end
        if length(value) is not 36 then
            give back no
        end
        set fft_isu_bytes to bytes.from_text(value)
        if length(fft_isu_bytes) is not 36 then
            give back no
        end
        set fft_isu_index to 0
        while fft_isu_index < 36
            set fft_isu_byte to fft_isu_bytes[fft_isu_index]
            set fft_isu_dash to no
            if fft_isu_index is 8 or fft_isu_index is 13 or fft_isu_index is 18 or fft_isu_index is 23 then
                set fft_isu_dash to yes
            end
            if fft_isu_dash is yes then
                if fft_isu_byte is not 45 then
                    give back no
                end
            else
                set fft_isu_hex to no
                if fft_isu_byte >= 48 and fft_isu_byte <= 57 then
                    set fft_isu_hex to yes
                else if fft_isu_byte >= 65 and fft_isu_byte <= 70 then
                    set fft_isu_hex to yes
                else if fft_isu_byte >= 97 and fft_isu_byte <= 102 then
                    set fft_isu_hex to yes
                end
                if fft_isu_hex is not yes then
                    give back no
                end
            end
            set fft_isu_index to fft_isu_index + 1
        end
        give back yes
    end
    to _fft_guard_new_nonce()
        // Capability nonce comes from a host UUID generator, never from clock
        // nanoseconds, so a failed/regressed clock cannot make it predictable.
        set fft_gnn_value to ""
        try
            set fft_gnn_value to uuid.generate()
        catch fft_gnn_problem
            set fft_gnn_value to ""
        end
        if not is_text(fft_gnn_value) then
            give back _fft_fail("single-flight guard nonce generation failed")
        end
        if not _fft_is_strict_uuid_text(fft_gnn_value) then
            give back _fft_fail("single-flight guard nonce generation failed: uniform UUID format required")
        end
        give back fft_gnn_value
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
        // Returns the live per-invocation budget record ({remaining} only; the
        // owner capability is kept in a separate module global and is never
        // returned), or nothing when no invocation is active.
        try
            if is_record(fft_key_budget_state) and _fft_has(fft_key_budget_state, "remaining") then
                give back {remaining: fft_key_budget_state.remaining}
            end
            give back nothing
        catch fft_kbs_problem
            give back nothing
        end
    end
    to _fft_guard_owner_matches(candidate)
        // Capability check without disclosure: callers can prove they already
        // hold the live owner token, but this helper never returns it. A public
        // helper therefore cannot harvest a live claim and reap it later.
        if not is_text(candidate) then
            give back no
        end
        if length(candidate) < 16 then
            give back no
        end
        try
            if fft_busy is yes then
                if is_text(fft_busy_owner) then
                    if _fft_secure_equal(fft_busy_owner, candidate) then
                        give back yes
                    end
                end
            end
            give back no
        catch fft_gom_problem
            give back no
        end
    end
    to _fft_live_guard_owner()
        // Deprecated non-disclosing compatibility helper. It deliberately
        // returns no owner capability: exposing the live token would let any
        // public caller release or hijack an in-flight invocation.
        give back ""
    end
    to _fft_key_budget_scopes()
        // Non-disclosing compatibility view: never export live scope owner
        // capabilities, otherwise a caller could feed one to _fft_key_budget_end
        // and reset an in-flight budget. Internal code reads the bounded list
        // directly below.
        give back []
    end
    to _fft_key_budget_scope_add(owner)
        // Mutating scope helpers are not part of the public contract; scope
        // handles are created and retired only by begin_scoped/end_scoped.
        give back _fft_fail("record key inspection scope requires an internal invocation handle")
    end
    to _fft_key_budget_scope_remove(owner)
        give back _fft_fail("record key inspection scope requires an internal invocation handle")
    end
    to _fft_key_budget_scope_owns(owner)
        try
            if is_list(fft_key_budget_scope_owners) then
                if length(fft_key_budget_scope_owners) <= 64 then
                    for each fft_kbso_item in fft_key_budget_scope_owners
                        if _fft_secure_equal(fft_kbso_item, owner) then
                            give back yes
                        end
                    end
                end
            end
            give back no
        catch fft_kbso_problem
            give back no
        end
    end
    to _fft_key_budget_clear_stale()
        // No tokenless public reset. Reclaiming abandoned state happens inline
        // inside begin/begin_scoped after proving the owner is not live, so a
        // public helper can never erase an in-flight budget or its scope.
        give back _fft_fail("record key inspection budget cannot be cleared without an owning invocation handle")
    end
    to _fft_key_budget_begin(owner)
        // Fresh caller-owned budget for exactly one invocation. The owner
        // capability must match the live single-flight claim: arbitrary text
        // (or a self-generated UUID) can no longer install module-global state
        // and permanently deny every public entry point. A leftover budget from
        // an abandoned/forged invocation is reclaimed instead of being treated
        // as a permanent block.
        if not is_text(owner) then
            give back _fft_fail("record key inspection budget requires an internal invocation token")
        end
        if length(owner) < 16 then
            give back _fft_fail("record key inspection budget requires an internal invocation token")
        end
        if _fft_guard_owner_matches(owner) is not yes then
            give back _fft_fail("record key inspection budget requires the live invocation token")
        end
        set fft_kbb_existing to _fft_key_budget_snapshot()
        if is_record(fft_kbb_existing) then
            set fft_kbb_owner to ""
            try
                set fft_kbb_owner to fft_key_budget_owner
            catch fft_kbb_problem
                set fft_kbb_owner to ""
            end
            if _fft_secure_equal(fft_kbb_owner, owner) then
                give back _fft_fail("record key inspection budget is already active; refusing to reset")
            end
            // Stale budget owned by nobody live: reclaim it inline so no
            // public tokenless helper is involved.
            set fft_key_budget_state to nothing
            set fft_key_budget_owner to ""
            set fft_key_budget_scope_owners to []
        end
        set fft_key_budget_owner to owner
        set fft_key_budget_state to {remaining: _fft_max_key_inspections()}
        give back yes
    end
    to _fft_key_budget_end(owner)
        // Only the owning capability can release the budget. A caller that
        // does not know the live random owner token cannot clear the cap.
        if not is_text(owner) then
            give back _fft_fail("record key inspection budget release requires an internal invocation token")
        end
        if length(owner) < 16 then
            give back _fft_fail("record key inspection budget release requires an internal invocation token")
        end
        set fft_kbe_existing to _fft_key_budget_snapshot()
        if not is_record(fft_kbe_existing) then
            give back yes
        end
        set fft_kbe_owner to ""
        try
            set fft_kbe_owner to fft_key_budget_owner
        catch fft_kbe_problem
            set fft_kbe_owner to ""
        end
        if not _fft_secure_equal(fft_kbe_owner, owner) then
            give back _fft_fail("record key inspection budget release requires the owning invocation token")
        end
        set fft_key_budget_state to nothing
        set fft_key_budget_owner to ""
        give back yes
    end
    to _fft_key_budget_begin_scoped()
        // Direct helper calls are themselves entry points: start a fresh
        // per-invocation budget only when no outer invocation already owns
        // one, so nested calls share the outer allowance instead of resetting
        // or double-charging it. The scoped owner is an unguessable nonce and
        // is registered as an internal scope, which is what lets nested scopes
        // be distinguished from a forged/abandoned activation.
        set fft_kbbs_existing to _fft_key_budget_snapshot()
        if is_record(fft_kbbs_existing) then
            set fft_kbbs_owner to ""
            try
                set fft_kbbs_owner to fft_key_budget_owner
            catch fft_kbbs_problem
                set fft_kbbs_owner to ""
            end
            if _fft_key_budget_scope_owns(fft_kbbs_owner) is yes then
                give back {owned: no}
            end
            if _fft_guard_owner_matches(fft_kbbs_owner) is yes then
                give back {owned: no}
            end
            // Stale budget from an abandoned direct-helper scope or a forged
            // activation: reclaim it inline. There is deliberately no public
            // tokenless clear helper that could reset an in-flight budget.
            set fft_key_budget_state to nothing
            set fft_key_budget_owner to ""
            set fft_key_budget_scope_owners to []
        end
        set fft_kbbs_nonce to _fft_guard_new_nonce()
        set fft_key_budget_owner to fft_kbbs_nonce
        set fft_key_budget_state to {remaining: _fft_max_key_inspections()}
        set fft_kbbs_next_scopes to []
        try
            if is_list(fft_key_budget_scope_owners) then
                if length(fft_key_budget_scope_owners) < 64 then
                    for each fft_kbbs_item in fft_key_budget_scope_owners
                        set fft_kbbs_next_scopes to push(fft_kbbs_next_scopes, fft_kbbs_item)
                    end
                end
            end
        catch fft_kbbs_problem
            set fft_kbbs_next_scopes to []
        end
        set fft_kbbs_next_scopes to push(fft_kbbs_next_scopes, fft_kbbs_nonce)
        set fft_key_budget_scope_owners to fft_kbbs_next_scopes
        give back {owned: yes, owner: fft_kbbs_nonce}
    end
    to _fft_key_budget_end_scoped(scope)
        if is_record(scope) then
            if _fft_has(scope, "owned") then
                if scope.owned is yes then
                    if _fft_has(scope, "owner") then
                        if is_text(scope.owner) then
                            if _fft_key_budget_scope_owns(scope.owner) is not yes then
                                give back _fft_fail("scoped record key inspection budget release requires an internal invocation token")
                            end
                            _fft_key_budget_end(scope.owner)
                            set fft_kbse_next_scopes to []
                            try
                                if is_list(fft_key_budget_scope_owners) then
                                    for each fft_kbse_item in fft_key_budget_scope_owners
                                        if not _fft_secure_equal(fft_kbse_item, scope.owner) then
                                            set fft_kbse_next_scopes to push(fft_kbse_next_scopes, fft_kbse_item)
                                        end
                                    end
                                end
                            catch fft_kbse_problem
                                set fft_kbse_next_scopes to []
                            end
                            set fft_key_budget_scope_owners to fft_kbse_next_scopes
                        else
                            give back _fft_fail("scoped record key inspection budget release requires an internal invocation token")
                        end
                    else
                        give back _fft_fail("scoped record key inspection budget release requires an internal invocation token")
                    end
                end
            end
        end
        give back yes
    end
    to _fft_key_budget_charge(count)
        if not _fft_is_nonneg_integer(count) then
            give back _fft_fail("record key inspection budget requires a non-negative integer charge")
        end
        set fft_kbc_state to _fft_key_budget_snapshot()
        if not is_record(fft_kbc_state) then
            // Direct helper call with no active budget: one bounded record
            // inspection is allowed, never more than the global budget.
            if count > _fft_max_key_inspections() then
                give back _fft_fail("record key inspection budget exceeded; maximum " + to_text(_fft_max_key_inspections()) + " keys per invocation")
            end
            give back yes
        end
        set fft_kbc_remaining to fft_kbc_state.remaining
        if not _fft_is_nonneg_integer(fft_kbc_remaining) then
            give back _fft_fail("record key inspection budget state is corrupted; refusing to continue")
        end
        if count > fft_kbc_remaining then
            give back _fft_fail("record key inspection budget exceeded; maximum " + to_text(_fft_max_key_inspections()) + " keys per invocation (possible repeated wide-record aliasing)")
        end
        set fft_key_budget_state to {remaining: fft_kbc_remaining - count}
        give back yes
    end
    to _fft_key_budget_refund(count)
        // Refunds require a reservation handle issued by the owner. Without
        // one, a public caller could inflate or reset an in-flight budget.
        if not _fft_is_nonneg_integer(count) then
            give back _fft_fail("record key inspection budget refund requires a non-negative integer amount")
        end
        if count is 0 then
            give back yes
        end
        give back _fft_fail("record key inspection budget refund requires an internal reservation handle")
    end
    to _fft_inspect_record_keys(record, label)
        // Single bounded key materialization for one record. Narrow complex
        // records (width <= 2) stay free so output bins can still be
        // normalized when the wide-record allowance reaches zero. Wider
        // records are charged their full width before callers continue.
        if not is_record(record) then
            give back _fft_fail(label + " key inspection requires a record")
        end
        set fft_irk_names to nothing
        try
            set fft_irk_names to keys(record)
        catch fft_irk_problem
            give back _fft_fail(label + " record keys could not be inspected safely")
        end
        set fft_irk_count to length(fft_irk_names)
        if fft_irk_count > _fft_max_record_fields() then
            give back _fft_fail(label + " record field count " + to_text(fft_irk_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
        end
        if fft_irk_count > 2 then
            if _fft_key_budget_charge(fft_irk_count) is not yes then
                give back _fft_fail("record key inspection budget validation failed")
            end
        end
        give back fft_irk_names
    end
    to _fft_try_inspect_record_keys(record, label)
        // Non-raising key inspection for shape predicates: every validation
        // failure (non-record, over-wide record) and any record-key budget
        // exhaustion collapses to `nothing` so documented `yes`/`no`
        // predicates never throw. Uses a bare catch so no host failure class
        // escapes with an unlabeled message.
        set fft_tirk_names to nothing
        try
            set fft_tirk_names to _fft_inspect_record_keys(record, label)
        catch fft_tirk_problem
            give back nothing
        end
        give back fft_tirk_names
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
        set fft_icr_names to _fft_try_inspect_record_keys(value, "complex record")
        if not is_list(fft_icr_names) then
            give back no
        end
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
            if _fft_check_length(length(value), "signal") is not yes then
                give back _fft_fail("signal length validation failed")
            end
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
            try
                set fft_addv_real to first.real + second.real
                set fft_addv_imag to first.imag + second.imag
            catch error of Runtime failure
                give back _fft_fail("add result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("add result is non-finite: unexpected host arithmetic failure")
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
            try
                set fft_subv_real to first.real - second.real
                set fft_subv_imag to first.imag - second.imag
            catch error of Runtime failure
                give back _fft_fail("subtract result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("subtract result is non-finite: unexpected host arithmetic failure")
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
            try
                set fft_mulv_real to first.real * second.real - first.imag * second.imag
                set fft_mulv_imag to first.real * second.imag + first.imag * second.real
            catch error of Runtime failure
                give back _fft_fail("multiply result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("multiply result is non-finite: unexpected host arithmetic failure")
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
            try
                set fft_scv_real to value.real * factor
                set fft_scv_imag to value.imag * factor
            catch error of Runtime failure
                give back _fft_fail("scale result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("scale result is non-finite: unexpected host arithmetic failure")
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
            give back _fft_fail(label + " result must be a list")
        end
        set fft_fb_out to []
        set fft_fb_index to 0
        for each fft_fb_bin in values
            if not is_record(fft_fb_bin) then
                give back _fft_fail(label + " result bin is malformed")
            end
            if not _fft_has(fft_fb_bin, "real") then
                give back _fft_fail(label + " result bin is malformed")
            end
            if not _fft_has(fft_fb_bin, "imag") then
                give back _fft_fail(label + " result bin is malformed")
            end
            if not _fft_is_finite_number(fft_fb_bin.real) then
                give back _fft_fail(label + " produced a non-finite real part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            if not _fft_is_finite_number(fft_fb_bin.imag) then
                give back _fft_fail(label + " produced a non-finite imaginary part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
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
        set fft_ck_bytes to nothing
        try
            set fft_ck_bytes to bytes.from_text(key)
        catch fft_ck_byte_problem
            give back _fft_fail("fft_shift record key must be valid UTF-8 text")
        end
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
            give back _fft_fail("clone budget helper requires a per-invocation budget state")
        end
        set fft_dc_remaining to state.remaining
        if not _fft_is_nonneg_integer(fft_dc_remaining) then
            give back _fft_fail("clone budget helper requires a non-negative integer node budget")
        end
        if fft_dc_remaining > _fft_max_clone_nodes() then
            give back _fft_fail("clone budget helper budget exceeds maximum supported node budget " + to_text(_fft_max_clone_nodes()))
        end
        set fft_dc_result to nothing
        set fft_dc_work to collections.deque([["visit", value, 0]])
        set fft_dc_results to collections.deque([])
        set fft_dc_max_depth to _fft_max_clone_depth()
        try
            if fft_dc_remaining < 1 then
                give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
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
                        give back _fft_fail("fft_shift deep copy exceeds maximum nesting depth " + to_text(fft_dc_max_depth) + " (possible cycle)")
                    end
                    if is_list(fft_dc_item) then
                        set fft_dc_count to length(fft_dc_item)
                        if fft_dc_remaining < fft_dc_count then
                            give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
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
                            give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        set fft_dc_names to nothing
                        try
                            set fft_dc_names to keys(fft_dc_item)
                        catch fft_dc_key_problem
                            give back _fft_fail("fft_shift could not inspect record keys safely")
                        end
                        set fft_dc_count to length(fft_dc_names)
                        // Budget-check before per-key validation or enqueueing
                        // so oversized records win over key errors and no
                        // validation work runs until the field count is paid.
                        if fft_dc_remaining < fft_dc_count then
                            give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        if fft_dc_count > _fft_max_record_fields() then
                            give back _fft_fail("fft_shift record field count " + to_text(fft_dc_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
                        end
                        // Charge wide-record key materialization against the
                        // per-invocation budget. The scan above is the only
                        // unbounded one and is capped by the field-count check;
                        // every repeat of an aliased wide record pays here, so
                        // total work stays bounded instead of growing with
                        // signal_len * record_width.
                        if fft_dc_count > 2 then
                            if _fft_key_budget_charge(fft_dc_count) is not yes then
                                give back _fft_fail("record key inspection budget validation failed")
                            end
                        end
                        set fft_dc_remaining to fft_dc_remaining - fft_dc_count
                        set fft_dc_key_index to 0
                        while fft_dc_key_index < fft_dc_count
                            if _fft_check_record_key(fft_dc_names[fft_dc_key_index]) is not yes then
                                give back _fft_fail("fft_shift record key validation failed")
                            end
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
                        give back _fft_fail("fft_shift deep copy does not support mutable or opaque values")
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
                    if length(fft_dc_names) is 0 then
                        // Empty records {} have no fields to reconstruct; a
                        // literal keeps the clone valid on hosts where
                        // namedtuple([], []) is rejected.
                        set fft_dc_results to collections.push_right(fft_dc_results, {})
                    else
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
                            give back _fft_fail("fft_shift could not reconstruct record safely: record reconstruction rejected by host")
                        end
                        set fft_dc_results to collections.push_right(fft_dc_results, fft_dc_built)
                    end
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
            give back _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        set fft_h_result to fft_h_scale * fft_h_q
        if not _fft_is_finite_number(fft_h_result) then
            give back _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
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
    to _fft_check_validated_bins(values, label)
        // Shape validation for the internal fast paths, which remain directly
        // reachable through the module import. Only real/imag are probed, so a
        // wide record costs O(1) per sample and never materializes key lists or
        // charges the key-inspection budget twice.
        if not is_list(values) then
            give back _fft_fail(label + " input must be a list")
        end
        for each fft_cvb_item in values
            if not is_record(fft_cvb_item) then
                give back _fft_fail(label + " input must contain complex records with real and imag fields")
            end
            if not _fft_has(fft_cvb_item, "real") or not _fft_has(fft_cvb_item, "imag") then
                give back _fft_fail(label + " input must contain complex records with real and imag fields")
            end
            if not _fft_is_finite_number(fft_cvb_item.real) or not _fft_is_finite_number(fft_cvb_item.imag) then
                give back _fft_fail(label + " input must contain finite real and imag values")
            end
        end
        give back yes
    end
    to _fft_radix2_validated(values)
        // Fast internal radix-2 path for already-validated complex records.
        // The path is also directly reachable through the module import, so it
        // self-validates list shape, length cap, power-of-two length, and
        // element finiteness before doing any transform work.
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2v_n to length(values)
        if _fft_check_length(fft_r2v_n, "radix2 input") is not yes then
            give back _fft_fail("radix2 input length validation failed")
        end
        if not _fft_is_power_of_two(fft_r2v_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        if _fft_check_validated_bins(values, "radix2") is not yes then
            give back _fft_fail("radix2 input element validation failed")
        end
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
        if _fft_check_length(fft_r2_n, "radix2 input") is not yes then
            give back _fft_fail("radix2 input length validation failed")
        end
        if not _fft_is_power_of_two(fft_r2_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        give back _fft_radix2_validated(fft_r2_values)
    end
    to _fft_radix2(values)
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        if _fft_check_length(fft_r2_n, "radix2 input") is not yes then
            give back _fft_fail("radix2 input length validation failed")
        end
        if not _fft_is_power_of_two(fft_r2_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        give back _fft_radix2_validated(fft_r2_values)
    end
    to _fft_direct_validated(values)
        // Fast internal direct DFT for already-validated complex records.
        // Directly reachable, so enforce list shape, non-empty length, the
        // global length cap, the quadratic work budget, and element
        // finiteness before any twiddle table or O(n^2) work begins.
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_dv_n to length(values)
        if fft_dv_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        if _fft_check_length(fft_dv_n, "direct input") is not yes then
            give back _fft_fail("direct input length validation failed")
        end
        if _fft_check_direct_work(fft_dv_n) is not yes then
            give back _fft_fail("direct input work budget validation failed")
        end
        if _fft_check_validated_bins(values, "direct") is not yes then
            give back _fft_fail("direct input element validation failed")
        end
        // Twiddles are precomputed once and the phase index is reduced modulo
        // n before indexing them, keeping both work and angle precision tight.
        set fft_dv_result to []
        try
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
        catch fft_host_problem
            give back _fft_fail("direct transform produced a non-finite result or arithmetic overflow: unexpected host failure")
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
        if _fft_check_length(fft_d_n, "direct input") is not yes then
            give back _fft_fail("direct input length validation failed")
        end
        if _fft_check_direct_work(fft_d_n) is not yes then
            give back _fft_fail("direct input work budget validation failed")
        end
        set fft_d_values to _fft_complex_list(values)
        give back _fft_direct_validated(fft_d_values)
    end
    to _fft_direct(values)
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        if _fft_check_length(fft_d_n, "direct input") is not yes then
            give back _fft_fail("direct input length validation failed")
        end
        if _fft_check_direct_work(fft_d_n) is not yes then
            give back _fft_fail("direct input work budget validation failed")
        end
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
        if _fft_check_length(length(values), "conjugated input") is not yes then
            give back _fft_fail("conjugated input length validation failed")
        end
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_validated(fft_cg_values)
    end
    to _fft_conjugated(values)
        if not is_list(values) then
            give back _fft_fail("conjugated input must be a list")
        end
        if _fft_check_length(length(values), "conjugated input") is not yes then
            give back _fft_fail("conjugated input length validation failed")
        end
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_validated(fft_cg_values)
    end
    to _fft_max_clock_seconds()
        // Absolute ceiling for a trustworthy host timestamp. Real monotonic
        // clocks are far below this; anything above it is a poisoned value
        // that would otherwise pin the shared regression marker forever.
        give back 10000000000000
    end
    to _fft_max_clock_advance_seconds()
        // Maximum forward jump accepted between consecutive readings. A host
        // timestamp a week ahead of the last observation is treated as poison
        // (or a broken clock) instead of permanently advancing the marker.
        give back 604800
    end
    to _fft_clock_seconds_from(clock)
        // Validate a host timestamp snapshot before using it for guard health.
        // Malformed or non-finite clock data fails explicitly instead of
        // collapsing to 0 (which would make leases and nonces predictable).
        if not is_record(clock) then
            give back _fft_fail("monotonic clock returned a malformed timestamp")
        end
        if not _fft_has(clock, "seconds") or not _fft_has(clock, "nanoseconds") then
            give back _fft_fail("monotonic clock timestamp is missing seconds or nanoseconds")
        end
        set fft_csf_seconds to collections.field(clock, "seconds")
        set fft_csf_nanos to collections.field(clock, "nanoseconds")
        if not _fft_is_finite_number(fft_csf_seconds) or not _fft_is_finite_number(fft_csf_nanos) then
            give back _fft_fail("monotonic clock timestamp is not finite")
        end
        if fft_csf_seconds < 0 or fft_csf_nanos < 0 or fft_csf_nanos >= 1000000000 then
            give back _fft_fail("monotonic clock timestamp is out of range")
        end
        if fft_csf_seconds > _fft_max_clock_seconds() then
            give back _fft_fail("monotonic clock timestamp is too large to be trusted")
        end
        if fft_csf_seconds - math.floor(fft_csf_seconds) > 0 or fft_csf_nanos - math.floor(fft_csf_nanos) > 0 then
            give back _fft_fail("monotonic clock timestamp requires integer seconds and nanoseconds")
        end
        set fft_csf_total to fft_csf_seconds + fft_csf_nanos / 1000000000
        if not _fft_is_finite_number(fft_csf_total) then
            give back _fft_fail("monotonic clock timestamp is not finite")
        end
        give back fft_csf_total
    end
    to _fft_host_clock_seconds_or_nothing()
        // Trusted host reading used only to decide whether a shared marker is
        // future-poisoned. Never raises: callers fall back to fail-closed.
        set fft_hc_clock to nothing
        try
            set fft_hc_clock to time.now()
        catch fft_hc_problem
            give back nothing
        end
        set fft_hc_value to nothing
        try
            set fft_hc_value to _fft_clock_seconds_from(fft_hc_clock)
        catch fft_hc_problem
            give back nothing
        end
        if not _fft_is_finite_number(fft_hc_value) then
            give back nothing
        end
        give back fft_hc_value
    end
    to _fft_monotonic_seconds_from(clock)
        // Monotonic clock wrapper: time.now can be reserved or fail; genuine
        // regressions are rejected explicitly so leases cannot be rewound.
        // The marker is self-healing: a marker left far in the future by an
        // earlier accepted advance cannot permanently poison real host reads,
        // and a rejected step-back re-anchors so the next sane reading works.
        set fft_msf_raw to _fft_clock_seconds_from(clock)
        if not _fft_is_finite_number(fft_msf_raw) then
            give back _fft_fail("monotonic clock value is not finite")
        end
        set fft_msf_initialized to no
        try
            set fft_msf_marker to fft_clock_last_seconds
            set fft_msf_initialized to yes
        catch fft_msf_problem
            set fft_msf_initialized to no
        end
        if fft_msf_initialized is not yes then
            set fft_clock_last_seconds to fft_msf_raw
            give back fft_msf_raw
        end
        if not _fft_is_finite_number(fft_clock_last_seconds) then
            // Corrupt shared state is recoverable: re-anchor to this validated
            // reading instead of wedging every future call.
            set fft_clock_last_seconds to fft_msf_raw
            give back fft_msf_raw
        end
        if fft_msf_raw > fft_clock_last_seconds + _fft_max_clock_advance_seconds() then
            give back _fft_fail("monotonic clock jumped forward from " + to_text(fft_clock_last_seconds) + " to " + to_text(fft_msf_raw) + "; refusing to evaluate single-flight guard")
        end
        if fft_msf_raw < fft_clock_last_seconds then
            set fft_msf_host to _fft_host_clock_seconds_or_nothing()
            if _fft_is_finite_number(fft_msf_host) then
                if fft_clock_last_seconds > fft_msf_host + _fft_max_clock_advance_seconds() then
                    // The marker itself was pushed into the future by earlier
                    // incremental advances; trust the validated host reading
                    // and self-heal instead of rejecting forever.
                    set fft_clock_last_seconds to fft_msf_raw
                    give back fft_msf_raw
                end
                if fft_msf_raw >= fft_msf_host - _fft_max_clock_advance_seconds() then
                    // A plausible step-back: reject this reading but re-anchor
                    // to it so the next sane reading recovers immediately.
                    set fft_clock_last_seconds to fft_msf_raw
                else
                    // Implausibly ancient value: keep recovery anchored to the
                    // trusted host clock so later real readings still work.
                    set fft_clock_last_seconds to fft_msf_host
                end
            end
            give back _fft_fail("monotonic clock regressed from " + to_text(fft_msf_marker) + " to " + to_text(fft_msf_raw) + "; refusing to evaluate single-flight guard")
        end
        if fft_msf_raw > fft_clock_last_seconds then
            set fft_clock_last_seconds to fft_msf_raw
        end
        give back fft_msf_raw
    end
    to _fft_now_seconds()
        set fft_now_clock to nothing
        try
            set fft_now_clock to time.now()
        catch fft_now_problem
            give back _fft_fail("monotonic clock unavailable: host clock failure")
        end
        give back _fft_monotonic_seconds_from(fft_now_clock)
    end
    to _fft_guard_lease_seconds()
        // Lease keeps a crashed/abandoned claim from wedging the module forever
        // while still rejecting genuine concurrent/reentrant invocations.
        give back 30
    end
    to _fft_guard_snapshot_at(now)
        // Single source of truth for the single-flight guard. Returns the live
        // owner token, "" when free, "expired" for a lapsed lease, or
        // "corrupted" for any unexpected value. The first call also creates the
        // guard globals: module-level bindings would shadow function writes and
        // make the guard read-only.
        if not _fft_is_finite_number(now) or now < 0 then
            give back _fft_fail("single-flight guard timestamp must be a non-negative finite number")
        end
        set fft_gsa_initialized to no
        try
            set fft_gsa_marker to fft_busy_generation
            set fft_gsa_initialized to yes
        catch fft_gsa_problem
            set fft_gsa_initialized to no
        end
        if fft_gsa_initialized is not yes then
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_generation to 0
            set fft_busy_expires to 0
            set fft_busy_issued to 0
            give back ""
        end
        if not _fft_is_nonneg_integer(fft_busy_generation) then
            // Free-state corruption is safe to self-heal: no live owner can
            // exist when the busy flag is clear and the owner field is empty.
            if fft_busy is no then
                if is_text(fft_busy_owner) then
                    if length(fft_busy_owner) is 0 then
                        set fft_busy_generation to 0
                        set fft_busy_expires to 0
                        set fft_busy_issued to 0
                        give back ""
                    end
                end
            end
            give back "corrupted"
        end
        if fft_busy is yes then
            if not is_text(fft_busy_owner) then
                give back "corrupted"
            end
            if length(fft_busy_owner) is 0 then
                give back "corrupted"
            end
            if not _fft_is_finite_number(fft_busy_expires) then
                give back "corrupted"
            end
            if not _fft_is_finite_number(fft_busy_issued) then
                give back "corrupted"
            end
            if now < fft_busy_issued then
                // A timestamp earlier than the claim itself is a clock
                // regression; fail closed rather than trusting the lease.
                give back "corrupted"
            end
            if now > fft_busy_expires then
                give back "expired"
            end
            give back fft_busy_owner
        end
        if fft_busy is no then
            if is_text(fft_busy_owner) then
                if length(fft_busy_owner) is 0 then
                    // Idle guard: repair stale auxiliary fields instead of
                    // making a single bad write permanently disable entries.
                    if not _fft_is_finite_number(fft_busy_expires) then
                        set fft_busy_expires to 0
                    else if fft_busy_expires is not 0 then
                        set fft_busy_expires to 0
                    end
                    if not _fft_is_finite_number(fft_busy_issued) then
                        set fft_busy_issued to 0
                    else if fft_busy_issued is not 0 then
                        set fft_busy_issued to 0
                    end
                    give back ""
                end
            end
            give back "corrupted"
        end
        give back "corrupted"
    end
    to _fft_guard_snapshot()
        set fft_gs_now to _fft_now_seconds()
        give back _fft_guard_snapshot_at(fft_gs_now)
    end
    to _fft_guard_claim_confirm(token)
        // Verifies that this invocation still owns the live guard. Used both as
        // the read-back half of the optimistic claim and as an end-of-call
        // check so a clobbered invocation fails closed instead of returning
        // results computed from shared scratch state another caller mutated.
        if not is_text(token) then
            give back no
        end
        try
            if fft_busy is yes then
                if is_text(fft_busy_owner) then
                    if _fft_secure_equal(fft_busy_owner, token) then
                        give back yes
                    end
                end
            end
            give back no
        catch fft_gcc_problem
            give back no
        end
    end
    to _fft_busy_claim_at(label, now, nonce)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        if not _fft_is_finite_number(now) or now < 0 then
            give back _fft_fail("busy guard claim requires a non-negative finite timestamp")
        end
        if not is_text(nonce) then
            give back _fft_fail("busy guard claim requires an unforgeable nonce capability")
        end
        if length(nonce) < 16 then
            give back _fft_fail("busy guard claim requires an unforgeable nonce capability")
        end
        // Optimistic claim with bounded retry: snapshot, write our owner token,
        // then read it back. If another writer interleaved, the last write wins
        // and only that writer observes its own token, so the loser retries
        // (and then fails closed) instead of both callers entering the critical
        // section. This is the strongest CAS emulation available without a host
        // atomic primitive; end-of-call ownership verification below makes any
        // remaining interleaving fail closed rather than corrupt results.
        set fft_claim_attempts to 0
        while fft_claim_attempts < 4
            set fft_claim_holder to _fft_guard_snapshot_at(now)
            if fft_claim_holder is "corrupted" then
                give back _fft_fail("single-flight guard state is corrupted; refusing to start " + label)
            end
            if fft_claim_holder is "expired" then
                // A caller-supplied timestamp can say "expired" while the real
                // host clock has not reached the lease end. Reaping a live
                // claim that way is a concurrent hijack, so only the trusted
                // host clock may expire a live lease.
                if not _fft_is_finite_number(fft_busy_expires) then
                    give back _fft_fail("single-flight guard state is corrupted; refusing to start " + label)
                end
                set fft_claim_reap_now to _fft_host_clock_seconds_or_nothing()
                if not _fft_is_finite_number(fft_claim_reap_now) then
                    give back _fft_fail("single-flight guard lease expiry requires a trusted host clock; refusing to start " + label)
                end
                if fft_claim_reap_now <= fft_busy_expires then
                    give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; the live claim lease has not expired by the host clock")
                end
                // Inline the expired-state reset so no tokenless clear helper is
                // exposed on the module surface.
                set fft_busy to no
                set fft_busy_owner to ""
                set fft_busy_expires to 0
                set fft_busy_issued to 0
                set fft_claim_holder to ""
            end
            if fft_claim_holder is not "" then
                give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
            end
            set fft_claim_generation to fft_busy_generation + 1
            set fft_claim_token to label + "#" + to_text(fft_claim_generation) + "#" + nonce
            set fft_busy_generation to fft_claim_generation
            set fft_busy_owner to fft_claim_token
            set fft_busy to yes
            set fft_busy_issued to now
            set fft_busy_expires to now + _fft_guard_lease_seconds()
            if _fft_guard_claim_confirm(fft_claim_token) is yes then
                if fft_busy_generation is fft_claim_generation then
                    if _fft_guard_claim_confirm(fft_claim_token) is yes then
                        give back fft_busy_owner
                    end
                end
            end
            set fft_claim_attempts to fft_claim_attempts + 1
        end
        give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
    end
    to _fft_busy_claim_from_clock(label, clock)
        // Testable/manual clock entry point: validates and advances the
        // monotonic wrapper before any guard mutation or token creation.
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_cfc_now to _fft_monotonic_seconds_from(clock)
        set fft_cfc_nonce to _fft_guard_new_nonce()
        give back _fft_busy_claim_at(label, fft_cfc_now, fft_cfc_nonce)
    end
    to _fft_busy_claim(label)
        // Fail-closed claim: one owner capability per invocation, a random
        // nonce, a monotonic lease, and explicit clock failure (never 0).
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_claim_clock to nothing
        try
            set fft_claim_clock to time.now()
        catch fft_claim_problem
            give back _fft_fail("monotonic clock unavailable: host clock failure")
        end
        give back _fft_busy_claim_from_clock(label, fft_claim_clock)
    end
    to _fft_busy_unclaim(token)
        // Release only the exact owner capability. Matching the stored owner
        // token releases even if the lease expired or auxiliary guard fields
        // were damaged, giving a token-authenticated recovery path without a
        // tokenless clear. Lease expiry on release is always non-fatal.
        if not is_text(token) then
            give back _fft_fail("busy guard release requires an internal invocation token")
        end
        set fft_unclaim_initialized to no
        try
            set fft_unclaim_marker to fft_busy_generation
            set fft_unclaim_initialized to yes
        catch fft_unclaim_problem
            set fft_unclaim_initialized to no
        end
        if fft_unclaim_initialized is not yes then
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_generation to 0
            set fft_busy_expires to 0
            set fft_busy_issued to 0
            give back _fft_fail("busy guard release requires a live invocation token")
        end
        if fft_busy is yes then
            if not is_text(fft_busy_owner) then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if length(fft_busy_owner) is 0 then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if _fft_secure_equal(fft_busy_owner, token) then
                set fft_busy to no
                set fft_busy_owner to ""
                set fft_busy_expires to 0
                set fft_busy_issued to 0
                if not _fft_is_nonneg_integer(fft_busy_generation) then
                    set fft_busy_generation to 0
                end
                give back yes
            end
            give back _fft_fail("busy guard release requires the owning invocation token")
        end
        if fft_busy is no then
            if not is_text(fft_busy_owner) then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if length(fft_busy_owner) is not 0 then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if not _fft_is_nonneg_integer(fft_busy_generation) then
                set fft_busy_generation to 0
            end
            if not _fft_is_finite_number(fft_busy_expires) then
                set fft_busy_expires to 0
            else if fft_busy_expires is not 0 then
                set fft_busy_expires to 0
            end
            if not _fft_is_finite_number(fft_busy_issued) then
                set fft_busy_issued to 0
            else if fft_busy_issued is not 0 then
                set fft_busy_issued to 0
            end
            give back _fft_fail("busy guard release requires a live invocation token")
        end
        give back _fft_fail("single-flight guard state is corrupted; refusing to release")
    end
    to _fft_busy_check_at(label, now)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_check_holder to _fft_guard_snapshot_at(now)
        if fft_check_holder is "corrupted" then
            give back _fft_fail("single-flight guard state is corrupted; refusing to run " + label)
        end
        if fft_check_holder is "expired" then
            // Only the trusted host clock may reap a live lease; a public
            // helper passing a future timestamp must not clear an active claim.
            if not _fft_is_finite_number(fft_busy_expires) then
                give back _fft_fail("single-flight guard state is corrupted; refusing to run " + label)
            end
            set fft_check_reap_now to _fft_host_clock_seconds_or_nothing()
            if not _fft_is_finite_number(fft_check_reap_now) then
                give back _fft_fail("single-flight guard lease expiry requires a trusted host clock; refusing to run " + label)
            end
            if fft_check_reap_now <= fft_busy_expires then
                give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; the live claim lease has not expired by the host clock")
            end
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_expires to 0
            set fft_busy_issued to 0
            give back yes
        end
        if fft_check_holder is not "" then
            give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
        end
        give back yes
    end
    to _fft_busy_check(label)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_check_now to _fft_now_seconds()
        give back _fft_busy_check_at(label, fft_check_now)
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
        if _fft_check_length(fft_n, "signal") is not yes then
            give back _fft_fail("signal length validation failed")
        end
        if fft_n is 0 then
            give back []
        end
        set fft_is_radix to _fft_is_power_of_two(fft_n)
        if not fft_is_radix then
            // Budget validation stays ahead of element validation and outside
            // the arithmetic try block so an over-budget input is rejected
            // before any sample work or relabeling as overflow.
            if _fft_check_direct_work(fft_n) is not yes then
                give back _fft_fail("direct transform work budget validation failed")
            end
        end
        set fft_values to _fft_complex_list(signal)
        set fft_result to []
        try
            try
                if fft_is_radix then
                    set fft_result to _fft_radix2_validated(fft_values)
                else
                    set fft_result to _fft_direct_validated(fft_values)
                end
            catch error of Runtime failure
                give back _fft_fail("transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
        end
        give back _fft_ensure_finite_bins(fft_result, "fft")
    end
    to fft(signal)
        set fft_claim_token to _fft_busy_claim("transform")
        set fft_budget_active to no
        try
            _fft_key_budget_begin(fft_claim_token)
            set fft_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_guard_result to []
        set fft_guard_failed to no
        set fft_guard_error to ""
        try
            try
                try
                    set fft_guard_result to _fft_core(signal)
                catch error of Runtime failure
                    set fft_guard_failed to yes
                    set fft_guard_error to failure.message
                end
            catch fft_host_problem
                set fft_guard_failed to yes
                set fft_guard_error to "transform failed with an unexpected host failure"
            end
        catch fft_g_caught_error
            set fft_guard_failed to yes
            set fft_guard_error to "transform failed with an unexpected runtime error"
        finally
            if fft_budget_active is yes then
                try
                    _fft_key_budget_end(fft_claim_token)
                catch fft_budget_end_error
                    set fft_guard_failed to yes
                    set fft_guard_error to "single-flight guard ownership was lost during transform; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_claim_token) is yes then
                _fft_busy_unclaim(fft_claim_token)
            else
                // Never return results built from scratch state another caller
                // may have clobbered, and never clear a claim we no longer own.
                set fft_guard_failed to yes
                set fft_guard_error to "single-flight guard ownership was lost during transform; concurrent invocation detected"
            end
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
        set fft_if_budget_active to no
        try
            _fft_key_budget_begin(fft_if_claim_token)
            set fft_if_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_if_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_if_guard_result to []
        set fft_if_guard_failed to no
        set fft_if_guard_error to ""
        try
            try
                try
                    if not is_list(spectrum) then
                        give back _fft_fail("signal must be a list")
                    end
                    set fft_if_n to length(spectrum)
                    if _fft_check_length(fft_if_n, "signal") is not yes then
                        give back _fft_fail("signal length validation failed")
                    end
                    if fft_if_n is 0 then
                        set fft_if_guard_result to []
                    else
                        set fft_if_is_radix to _fft_is_power_of_two(fft_if_n)
                        if not fft_if_is_radix then
                            if _fft_check_direct_work(fft_if_n) is not yes then
                                give back _fft_fail("direct transform work budget validation failed")
                            end
                        end
                        set fft_if_values to _fft_complex_list(spectrum)
                        set fft_if_out to []
                        try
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
                                catch fft_if_host_problem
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
                                give back _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
                            end
                        catch fft_host_problem
                            give back _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
                        end
                        set fft_if_guard_result to _fft_ensure_finite_bins(fft_if_out, "inverse transform")
                    end
                catch error of Runtime failure
                    set fft_if_guard_failed to yes
                    set fft_if_guard_error to failure.message
                end
            catch fft_host_problem
                set fft_if_guard_failed to yes
                set fft_if_guard_error to "inverse transform failed with an unexpected host failure"
            end
        catch fft_if_caught_error
            set fft_if_guard_failed to yes
            set fft_if_guard_error to "inverse transform failed with an unexpected runtime error"
        finally
            if fft_if_budget_active is yes then
                try
                    _fft_key_budget_end(fft_if_claim_token)
                catch fft_if_budget_end_error
                    set fft_if_guard_failed to yes
                    set fft_if_guard_error to "single-flight guard ownership was lost during inverse transform; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_if_claim_token) is yes then
                _fft_busy_unclaim(fft_if_claim_token)
            else
                set fft_if_guard_failed to yes
                set fft_if_guard_error to "single-flight guard ownership was lost during inverse transform; concurrent invocation detected"
            end
        end
        if fft_if_guard_failed is yes then
            give back _fft_fail(fft_if_guard_error)
        end
        give back fft_if_guard_result
    end
    to fft_shift(spectrum)
        set fft_s_claim_token to _fft_busy_claim("fft_shift")
        set fft_s_budget_active to no
        try
            _fft_key_budget_begin(fft_s_claim_token)
            set fft_s_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_s_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_s_budget_state to {remaining: _fft_max_clone_nodes()}
        set fft_s_guard_result to []
        set fft_s_guard_failed to no
        set fft_s_guard_error to ""
        try
            try
                try
                    if not is_list(spectrum) then
                        give back _fft_fail("spectrum must be a list")
                    end
                    set fft_s_n to length(spectrum)
                    if _fft_check_length(fft_s_n, "spectrum") is not yes then
                        give back _fft_fail("spectrum length validation failed")
                    end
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
            catch fft_host_problem
                set fft_s_guard_failed to yes
                set fft_s_guard_error to "fft_shift failed with an unexpected host failure"
            end
        catch fft_s_caught_error
            set fft_s_guard_failed to yes
            set fft_s_guard_error to "fft_shift failed with an unexpected runtime error"
        finally
            if fft_s_budget_active is yes then
                try
                    _fft_key_budget_end(fft_s_claim_token)
                catch fft_s_budget_end_error
                    set fft_s_guard_failed to yes
                    set fft_s_guard_error to "single-flight guard ownership was lost during fft_shift; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_s_claim_token) is yes then
                _fft_busy_unclaim(fft_s_claim_token)
            else
                set fft_s_guard_failed to yes
                set fft_s_guard_error to "single-flight guard ownership was lost during fft_shift; concurrent invocation detected"
            end
        end
        if fft_s_guard_failed is yes then
            give back _fft_fail(fft_s_guard_error)
        end
        give back fft_s_guard_result
    end
    to magnitude_spectrum(signal)
        set fft_ms_claim_token to _fft_busy_claim("magnitude spectrum")
        set fft_ms_budget_active to no
        try
            _fft_key_budget_begin(fft_ms_claim_token)
            set fft_ms_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_ms_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_ms_guard_result to []
        set fft_ms_guard_failed to no
        set fft_ms_guard_error to ""
        try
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
            catch fft_host_problem
                set fft_ms_guard_failed to yes
                set fft_ms_guard_error to "magnitude spectrum failed with an unexpected host failure"
            end
        catch fft_ms_caught_error
            set fft_ms_guard_failed to yes
            set fft_ms_guard_error to "magnitude spectrum failed with an unexpected runtime error"
        finally
            if fft_ms_budget_active is yes then
                try
                    _fft_key_budget_end(fft_ms_claim_token)
                catch fft_ms_budget_end_error
                    set fft_ms_guard_failed to yes
                    set fft_ms_guard_error to "single-flight guard ownership was lost during magnitude spectrum; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_ms_claim_token) is yes then
                _fft_busy_unclaim(fft_ms_claim_token)
            else
                set fft_ms_guard_failed to yes
                set fft_ms_guard_error to "single-flight guard ownership was lost during magnitude spectrum; concurrent invocation detected"
            end
        end
        if fft_ms_guard_failed is yes then
            give back _fft_fail(fft_ms_guard_error)
        end
        give back fft_ms_guard_result
    end
    export fft, ifft, fft_shift, magnitude_spectrum
end
