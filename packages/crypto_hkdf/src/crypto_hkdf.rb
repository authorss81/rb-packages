module crypto_hkdf
    // Explicitly bind every runtime dependency used below so caller-scope
    // variables named `hash`, `uuid`, `math`, `hex`, `bytes`, `text`, or
    // `collections` cannot shadow ambient lookup and hijack host boundaries.
    import math to math
    import hex to hex
    import bytes to bytes
    import text to text
    import collections to collections
    import hash to hash
    import uuid to uuid

    set _sx_k to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    set _sx_h0 to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    // Largest SHA-256 one-shot input that fits the reachable 1,024-block
    // budget: 65,527 bytes = 1,023 full blocks plus one final padding block.
    // Anything larger is rejected before text conversion or byte-list copying.
    set _sx_max_input_bytes to 65527
    // Largest single streaming update accepted from a fresh state after
    // reserving the state transition overhead, final padding, and update work:
    // 65,394 bytes (1,021 full blocks, 50 buffered bytes). Updates are also
    // checked against the exact per-state cumulative budget before conversion.
    set _sx_max_stream_input_bytes to 65394
    // Reachable bound on a state's processed length. The 1,024-block work cap
    // already implies a 65,536-byte maximum (1,024 * 64), and every real state
    // is additionally capped by _sx_max_input_bytes, so the structural guard
    // uses the same reachable limit instead of an unreachable 2^50 allowance.
    set _sx_max_state_bytes to _sx_max_input_bytes
    // Calibrated for the interpreted bit-level SHA-256 core. A worst-case
    // accepted call performs at most 1,024 compression blocks (about 64 KiB of
    // hashing), which keeps a single request inside a bounded CPU budget while
    // still allowing the 8,160-byte maximum HKDF output with small info.
    set _sx_max_work_blocks to 1024
    // Process-local one-time guard for the native hash binding self-check.
    set _sx_selfcheck_done to no
    set _sx_text_chunk_chars to 4096
    // Global per-field validation ceiling. Execution paths additionally apply
    // role-specific caps derived from the 1,024-block budget before any text
    // preflight or byte-list scan: salt/prk 65,271 bytes (key normalization),
    // ikm 65,335 bytes (message blocks), and info 65,334 bytes (info || 0x01
    // message blocks for one output block). Derived single-shot calls use the
    // tighter combined caps below. Zero-output calls still validate up to this
    // global ceiling because they perform no compression work.
    set _hk_max_input_bytes to 65335
    set _hk_salt_exec_bytes to 65271
    set _hk_ikm_exec_bytes to 65335
    set _hk_info_exec_bytes to 65334
    set _hk_prk_exec_bytes to 65271
    // Exact per-role caps for one-shot derive with nonzero output (minimum
    // 1..32-byte output), reserving both extract and expand overhead.
    set _hk_derive_salt_exec_bytes to 65015
    set _hk_derive_ikm_exec_bytes to 65079
    set _hk_derive_info_exec_bytes to 65078
    // Aggregate byte-validation budget for one HKDF call. This bounds the
    // interpreted UTF-8/byte-list validation and copying work even when the
    // output length is zero and no compression blocks run. With the per-field
    // cap above, two maximum fields fit (130,670 bytes) while a third large
    // field is refused before its bytes are converted.
    set _hk_max_validation_bytes to 131072
    set _hk_max_output_bytes to 8160
    // RFC 5869 HashLen for SHA-256. Extract always emits exactly this many
    // bytes and salt defaults to HashLen zero bytes.
    set _hk_hash_len_bytes to 32
    set _hk_min_prk_bytes to _hk_hash_len_bytes
    // Streaming states that have compressed at least one block are opaque
    // capabilities: the historical `auth` field holds a random 32-byte token
    // minted by this module and the authoritative state tuple (including the
    // cumulative transition overhead) lives in the process-local registry
    // below. Module variables are not directly reachable through an import
    // handle, and no helper exposes the registry or can register an arbitrary
    // tuple, so callers cannot forge a nonzero-work state or reset its
    // cumulative work accounting. Work-zero states stay plain records pinned
    // to the SHA-256 IV.
    set _sx_state_registry to collections.defaultdict(nothing)
    // Hard bound on live streaming capabilities. Each entry is small.
    // Overflow fails closed for the new capability instead of evicting
    // existing entries: one caller minting many streams can never revoke or
    // invalidate capabilities owned by unrelated callers/components.
    set _sx_max_state_registry_entries to 128
    // Per-process randomized challenge probes: each self-check precomputes a
    // small secret set of random probe inputs and their independent local
    // SHA-256 digests. Every host hash call checks the host against a freshly
    // selected probe, and a bounded periodic audit differentially recomputes
    // short actual inputs with the local core. This replaces any public fixed
    // vector with per-process secret randomness while keeping steady-state
    // host-path cost bounded.
    set _sx_host_probe_inputs to []
    set _sx_host_probe_digests to []
    set _sx_host_probe_state to 0
    set _sx_host_call_count to 0
    set _sx_host_audit_interval to 1024
    set _sx_host_audit_max_bytes to 64
    to _sx_fail(reason)
        if not is_text(reason) then
            assert(no, "crypto_hkdf: failure reason must be text")
        end
        assert(no, "crypto_hkdf: " + reason)
    end
    to _sx_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        set sx_ifn_finite to yes
        try
            if value is not value then
                set sx_ifn_finite to no
            end
            if value > 1.7976931348623157e308 then
                set sx_ifn_finite to no
            end
            if value < 0 - 1.7976931348623157e308 then
                set sx_ifn_finite to no
            end
        catch error of Runtime
            // Some hosts raise on NaN/Infinity arithmetic or comparisons
            // instead of producing a non-finite value. Treat that host
            // boundary as a finite-number guard rejection, never as an
            // unprefixed host error.
            set sx_ifn_finite to no
        end
        give back sx_ifn_finite
    end
    to _sx_blocks_for_bytes(byte_length)
        if not _sx_is_finite_number(byte_length) then
            _sx_fail("work budget length must be a finite number")
        end
        if byte_length < 0 then
            _sx_fail("work budget length must not be negative")
        end
        if byte_length is not math.floor(byte_length) then
            _sx_fail("work budget length must be a whole number")
        end
        // SHA-256 padding adds one bit, between zero and 63 zero bits, and an
        // eight-byte length, so ceil((byte_length + 9) / 64) blocks are needed.
        give back math.floor((byte_length + 72) / 64)
    end
    to _sx_require_work_blocks(blocks, label)
        if not is_text(label) then
            _sx_fail("work budget label must be text")
        end
        if not _sx_is_finite_number(blocks) then
            _sx_fail(label + " work budget must be a finite number of compression blocks")
        end
        if blocks < 0 then
            _sx_fail(label + " work budget must not be negative")
        end
        if blocks is not math.floor(blocks) then
            _sx_fail(label + " work budget must be a whole number of compression blocks")
        end
        if blocks > _sx_max_work_blocks then
            _sx_fail(label + " exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        give back blocks
    end
    to _sx_state_work(state)
        // _sx_state_guard requires "work" and pins it to the processed byte
        // count, so the counter can never be omitted or forged here.
        set sx_sw_state to _sx_state_guard(state)
        give back sx_sw_state.work
    end
    to _sx_hmac_key_blocks(key_length)
        // HMAC hashes a key longer than one block before building its pads.
        if not _sx_is_finite_number(key_length) then
            _sx_fail("HMAC key length must be a finite number")
        end
        if key_length < 0 or key_length is not math.floor(key_length) then
            _sx_fail("HMAC key length must be a non-negative whole number")
        end
        if key_length > 64 then
            give back _sx_blocks_for_bytes(key_length)
        end
        give back 0
    end
    to _hk_require_byte_length(value, label)
        if not is_text(label) then
            _sx_fail("length label must be text")
        end
        if not _sx_is_finite_number(value) then
            _sx_fail(label + " length must be a finite number")
        end
        if value < 0 or value is not math.floor(value) then
            _sx_fail(label + " length must be a non-negative whole number")
        end
        give back value
    end
    to _hk_hmac_work_blocks(message_length)
        // Exact HMAC-SHA256 compression-block cost for one message: the inner
        // digest hashes the 64-byte inner pad plus the message, then the outer
        // digest hashes the 64-byte outer pad plus the 32-byte inner digest.
        _hk_require_byte_length(message_length, "HMAC message")
        give back _sx_blocks_for_bytes(64 + message_length) + _sx_blocks_for_bytes(64 + _hk_hash_len_bytes)
    end
    to _hk_extract_work_blocks(salt_length, ikm_length)
        // Optional key normalization plus the inner and outer HMAC digests.
        _hk_require_byte_length(ikm_length, "ikm")
        give back _sx_hmac_key_blocks(salt_length) + _hk_hmac_work_blocks(ikm_length)
    end
    to _hk_expand_work_blocks(prk_length, info_length, output_length)
        _sx_hmac_key_blocks(prk_length)
        _hk_require_byte_length(info_length, "info")
        if not _sx_is_finite_number(output_length) then
            _sx_fail("output length must be a finite number")
        end
        if output_length < 0 or output_length is not math.floor(output_length) then
            _sx_fail("output length must be a non-negative whole number")
        end
        if output_length is 0 then
            give back 0
        end
        set hk_wb_blocks to math.floor((output_length + _hk_hash_len_bytes - 1) / _hk_hash_len_bytes)
        // The first HMAC input is info || 0x01; later inputs add the previous
        // 32-byte block. Every expansion block is a full HMAC (inner pad block,
        // outer pad block, and both digests), not just the message blocks.
        set hk_wb_total to _sx_hmac_key_blocks(prk_length) + _hk_hmac_work_blocks(info_length + 1)
        if hk_wb_blocks > 1 then
            set hk_wb_total to hk_wb_total + (hk_wb_blocks - 1) * _hk_hmac_work_blocks(_hk_hash_len_bytes + info_length + 1)
        end
        give back hk_wb_total
    end
    to _sx_is_byte(value)
        if not _sx_is_finite_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _sx_bits_guard(value, label)
        if not is_text(label) then
            _sx_fail("bit list label must be text")
        end
        if not is_list(value) then
            _sx_fail(label + " must be a list of 32 bits")
        end
        if length(value) is not 32 then
            _sx_fail(label + " must be a list of 32 bits")
        end
        set sx_bg_index to 0
        while sx_bg_index < 32
            set sx_bg_bit to value[sx_bg_index]
            if sx_bg_bit is not 0 and sx_bg_bit is not 1 then
                _sx_fail(label + " must be a list of 32 bits")
            end
            set sx_bg_index to sx_bg_index + 1
        end
        give back yes
    end
    to _sx_xor8(left, right)
        if not _sx_is_byte(left) or not _sx_is_byte(right) then
            _sx_fail("xor operands must be whole numbers between 0 and 255")
        end
        set sx_x8_result to 0
        set sx_x8_result to sx_x8_result + ((((left % 2) + (right % 2)) % 2) * 1)
        set sx_x8_result to sx_x8_result + (((((left % 4 - left % 2) / 2) + ((right % 4 - right % 2) / 2)) % 2) * 2)
        set sx_x8_result to sx_x8_result + (((((left % 8 - left % 4) / 4) + ((right % 8 - right % 4) / 4)) % 2) * 4)
        set sx_x8_result to sx_x8_result + (((((left % 16 - left % 8) / 8) + ((right % 16 - right % 8) / 8)) % 2) * 8)
        set sx_x8_result to sx_x8_result + (((((left % 32 - left % 16) / 16) + ((right % 32 - right % 16) / 16)) % 2) * 16)
        set sx_x8_result to sx_x8_result + (((((left % 64 - left % 32) / 32) + ((right % 64 - right % 32) / 32)) % 2) * 32)
        set sx_x8_result to sx_x8_result + (((((left % 128 - left % 64) / 64) + ((right % 128 - right % 64) / 64)) % 2) * 64)
        set sx_x8_result to sx_x8_result + (((((left % 256 - left % 128) / 128) + ((right % 256 - right % 128) / 128)) % 2) * 128)
        give back sx_x8_result
    end
    to _sx_bits32(value)
        if not _sx_is_finite_number(value) then
            _sx_fail("32-bit word must be a finite number")
        end
        if value < 0 or value is not math.floor(value) or value > 4294967295 then
            _sx_fail("32-bit word must be a whole number between 0 and 4294967295")
        end
        give back [value % 2, ((value % 4 - value % 2) / 2), ((value % 8 - value % 4) / 4), ((value % 16 - value % 8) / 8), ((value % 32 - value % 16) / 16), ((value % 64 - value % 32) / 32), ((value % 128 - value % 64) / 64), ((value % 256 - value % 128) / 128), ((value % 512 - value % 256) / 256), ((value % 1024 - value % 512) / 512), ((value % 2048 - value % 1024) / 1024), ((value % 4096 - value % 2048) / 2048), ((value % 8192 - value % 4096) / 4096), ((value % 16384 - value % 8192) / 8192), ((value % 32768 - value % 16384) / 16384), ((value % 65536 - value % 32768) / 32768), ((value % 131072 - value % 65536) / 65536), ((value % 262144 - value % 131072) / 131072), ((value % 524288 - value % 262144) / 262144), ((value % 1048576 - value % 524288) / 524288), ((value % 2097152 - value % 1048576) / 1048576), ((value % 4194304 - value % 2097152) / 2097152), ((value % 8388608 - value % 4194304) / 4194304), ((value % 16777216 - value % 8388608) / 8388608), ((value % 33554432 - value % 16777216) / 16777216), ((value % 67108864 - value % 33554432) / 33554432), ((value % 134217728 - value % 67108864) / 67108864), ((value % 268435456 - value % 134217728) / 134217728), ((value % 536870912 - value % 268435456) / 268435456), ((value % 1073741824 - value % 536870912) / 536870912), ((value % 2147483648 - value % 1073741824) / 1073741824), ((value % 4294967296 - value % 2147483648) / 2147483648)]
    end
    to _sx_bits_big_sigma0(a)
        _sx_bits_guard(a, "SHA-256 bit list")
        set sx_sb0_result to 0
        set sx_sb0_result to sx_sb0_result + (a[2] + a[13] + a[22]) % 2 * 1
        set sx_sb0_result to sx_sb0_result + (a[3] + a[14] + a[23]) % 2 * 2
        set sx_sb0_result to sx_sb0_result + (a[4] + a[15] + a[24]) % 2 * 4
        set sx_sb0_result to sx_sb0_result + (a[5] + a[16] + a[25]) % 2 * 8
        set sx_sb0_result to sx_sb0_result + (a[6] + a[17] + a[26]) % 2 * 16
        set sx_sb0_result to sx_sb0_result + (a[7] + a[18] + a[27]) % 2 * 32
        set sx_sb0_result to sx_sb0_result + (a[8] + a[19] + a[28]) % 2 * 64
        set sx_sb0_result to sx_sb0_result + (a[9] + a[20] + a[29]) % 2 * 128
        set sx_sb0_result to sx_sb0_result + (a[10] + a[21] + a[30]) % 2 * 256
        set sx_sb0_result to sx_sb0_result + (a[11] + a[22] + a[31]) % 2 * 512
        set sx_sb0_result to sx_sb0_result + (a[12] + a[23] + a[0]) % 2 * 1024
        set sx_sb0_result to sx_sb0_result + (a[13] + a[24] + a[1]) % 2 * 2048
        set sx_sb0_result to sx_sb0_result + (a[14] + a[25] + a[2]) % 2 * 4096
        set sx_sb0_result to sx_sb0_result + (a[15] + a[26] + a[3]) % 2 * 8192
        set sx_sb0_result to sx_sb0_result + (a[16] + a[27] + a[4]) % 2 * 16384
        set sx_sb0_result to sx_sb0_result + (a[17] + a[28] + a[5]) % 2 * 32768
        set sx_sb0_result to sx_sb0_result + (a[18] + a[29] + a[6]) % 2 * 65536
        set sx_sb0_result to sx_sb0_result + (a[19] + a[30] + a[7]) % 2 * 131072
        set sx_sb0_result to sx_sb0_result + (a[20] + a[31] + a[8]) % 2 * 262144
        set sx_sb0_result to sx_sb0_result + (a[21] + a[0] + a[9]) % 2 * 524288
        set sx_sb0_result to sx_sb0_result + (a[22] + a[1] + a[10]) % 2 * 1048576
        set sx_sb0_result to sx_sb0_result + (a[23] + a[2] + a[11]) % 2 * 2097152
        set sx_sb0_result to sx_sb0_result + (a[24] + a[3] + a[12]) % 2 * 4194304
        set sx_sb0_result to sx_sb0_result + (a[25] + a[4] + a[13]) % 2 * 8388608
        set sx_sb0_result to sx_sb0_result + (a[26] + a[5] + a[14]) % 2 * 16777216
        set sx_sb0_result to sx_sb0_result + (a[27] + a[6] + a[15]) % 2 * 33554432
        set sx_sb0_result to sx_sb0_result + (a[28] + a[7] + a[16]) % 2 * 67108864
        set sx_sb0_result to sx_sb0_result + (a[29] + a[8] + a[17]) % 2 * 134217728
        set sx_sb0_result to sx_sb0_result + (a[30] + a[9] + a[18]) % 2 * 268435456
        set sx_sb0_result to sx_sb0_result + (a[31] + a[10] + a[19]) % 2 * 536870912
        set sx_sb0_result to sx_sb0_result + (a[0] + a[11] + a[20]) % 2 * 1073741824
        set sx_sb0_result to sx_sb0_result + (a[1] + a[12] + a[21]) % 2 * 2147483648
        give back sx_sb0_result
    end
    to _sx_bits_big_sigma1(e)
        _sx_bits_guard(e, "SHA-256 bit list")
        set sx_sb1_result to 0
        set sx_sb1_result to sx_sb1_result + (e[6] + e[11] + e[25]) % 2 * 1
        set sx_sb1_result to sx_sb1_result + (e[7] + e[12] + e[26]) % 2 * 2
        set sx_sb1_result to sx_sb1_result + (e[8] + e[13] + e[27]) % 2 * 4
        set sx_sb1_result to sx_sb1_result + (e[9] + e[14] + e[28]) % 2 * 8
        set sx_sb1_result to sx_sb1_result + (e[10] + e[15] + e[29]) % 2 * 16
        set sx_sb1_result to sx_sb1_result + (e[11] + e[16] + e[30]) % 2 * 32
        set sx_sb1_result to sx_sb1_result + (e[12] + e[17] + e[31]) % 2 * 64
        set sx_sb1_result to sx_sb1_result + (e[13] + e[18] + e[0]) % 2 * 128
        set sx_sb1_result to sx_sb1_result + (e[14] + e[19] + e[1]) % 2 * 256
        set sx_sb1_result to sx_sb1_result + (e[15] + e[20] + e[2]) % 2 * 512
        set sx_sb1_result to sx_sb1_result + (e[16] + e[21] + e[3]) % 2 * 1024
        set sx_sb1_result to sx_sb1_result + (e[17] + e[22] + e[4]) % 2 * 2048
        set sx_sb1_result to sx_sb1_result + (e[18] + e[23] + e[5]) % 2 * 4096
        set sx_sb1_result to sx_sb1_result + (e[19] + e[24] + e[6]) % 2 * 8192
        set sx_sb1_result to sx_sb1_result + (e[20] + e[25] + e[7]) % 2 * 16384
        set sx_sb1_result to sx_sb1_result + (e[21] + e[26] + e[8]) % 2 * 32768
        set sx_sb1_result to sx_sb1_result + (e[22] + e[27] + e[9]) % 2 * 65536
        set sx_sb1_result to sx_sb1_result + (e[23] + e[28] + e[10]) % 2 * 131072
        set sx_sb1_result to sx_sb1_result + (e[24] + e[29] + e[11]) % 2 * 262144
        set sx_sb1_result to sx_sb1_result + (e[25] + e[30] + e[12]) % 2 * 524288
        set sx_sb1_result to sx_sb1_result + (e[26] + e[31] + e[13]) % 2 * 1048576
        set sx_sb1_result to sx_sb1_result + (e[27] + e[0] + e[14]) % 2 * 2097152
        set sx_sb1_result to sx_sb1_result + (e[28] + e[1] + e[15]) % 2 * 4194304
        set sx_sb1_result to sx_sb1_result + (e[29] + e[2] + e[16]) % 2 * 8388608
        set sx_sb1_result to sx_sb1_result + (e[30] + e[3] + e[17]) % 2 * 16777216
        set sx_sb1_result to sx_sb1_result + (e[31] + e[4] + e[18]) % 2 * 33554432
        set sx_sb1_result to sx_sb1_result + (e[0] + e[5] + e[19]) % 2 * 67108864
        set sx_sb1_result to sx_sb1_result + (e[1] + e[6] + e[20]) % 2 * 134217728
        set sx_sb1_result to sx_sb1_result + (e[2] + e[7] + e[21]) % 2 * 268435456
        set sx_sb1_result to sx_sb1_result + (e[3] + e[8] + e[22]) % 2 * 536870912
        set sx_sb1_result to sx_sb1_result + (e[4] + e[9] + e[23]) % 2 * 1073741824
        set sx_sb1_result to sx_sb1_result + (e[5] + e[10] + e[24]) % 2 * 2147483648
        give back sx_sb1_result
    end
    to _sx_bits_small_sigma0(w)
        _sx_bits_guard(w, "SHA-256 bit list")
        set sx_ss0_result to 0
        set sx_ss0_result to sx_ss0_result + (w[7] + w[18] + w[3]) % 2 * 1
        set sx_ss0_result to sx_ss0_result + (w[8] + w[19] + w[4]) % 2 * 2
        set sx_ss0_result to sx_ss0_result + (w[9] + w[20] + w[5]) % 2 * 4
        set sx_ss0_result to sx_ss0_result + (w[10] + w[21] + w[6]) % 2 * 8
        set sx_ss0_result to sx_ss0_result + (w[11] + w[22] + w[7]) % 2 * 16
        set sx_ss0_result to sx_ss0_result + (w[12] + w[23] + w[8]) % 2 * 32
        set sx_ss0_result to sx_ss0_result + (w[13] + w[24] + w[9]) % 2 * 64
        set sx_ss0_result to sx_ss0_result + (w[14] + w[25] + w[10]) % 2 * 128
        set sx_ss0_result to sx_ss0_result + (w[15] + w[26] + w[11]) % 2 * 256
        set sx_ss0_result to sx_ss0_result + (w[16] + w[27] + w[12]) % 2 * 512
        set sx_ss0_result to sx_ss0_result + (w[17] + w[28] + w[13]) % 2 * 1024
        set sx_ss0_result to sx_ss0_result + (w[18] + w[29] + w[14]) % 2 * 2048
        set sx_ss0_result to sx_ss0_result + (w[19] + w[30] + w[15]) % 2 * 4096
        set sx_ss0_result to sx_ss0_result + (w[20] + w[31] + w[16]) % 2 * 8192
        set sx_ss0_result to sx_ss0_result + (w[21] + w[0] + w[17]) % 2 * 16384
        set sx_ss0_result to sx_ss0_result + (w[22] + w[1] + w[18]) % 2 * 32768
        set sx_ss0_result to sx_ss0_result + (w[23] + w[2] + w[19]) % 2 * 65536
        set sx_ss0_result to sx_ss0_result + (w[24] + w[3] + w[20]) % 2 * 131072
        set sx_ss0_result to sx_ss0_result + (w[25] + w[4] + w[21]) % 2 * 262144
        set sx_ss0_result to sx_ss0_result + (w[26] + w[5] + w[22]) % 2 * 524288
        set sx_ss0_result to sx_ss0_result + (w[27] + w[6] + w[23]) % 2 * 1048576
        set sx_ss0_result to sx_ss0_result + (w[28] + w[7] + w[24]) % 2 * 2097152
        set sx_ss0_result to sx_ss0_result + (w[29] + w[8] + w[25]) % 2 * 4194304
        set sx_ss0_result to sx_ss0_result + (w[30] + w[9] + w[26]) % 2 * 8388608
        set sx_ss0_result to sx_ss0_result + (w[31] + w[10] + w[27]) % 2 * 16777216
        set sx_ss0_result to sx_ss0_result + (w[0] + w[11] + w[28]) % 2 * 33554432
        set sx_ss0_result to sx_ss0_result + (w[1] + w[12] + w[29]) % 2 * 67108864
        set sx_ss0_result to sx_ss0_result + (w[2] + w[13] + w[30]) % 2 * 134217728
        set sx_ss0_result to sx_ss0_result + (w[3] + w[14] + w[31]) % 2 * 268435456
        set sx_ss0_result to sx_ss0_result + (w[4] + w[15]) % 2 * 536870912
        set sx_ss0_result to sx_ss0_result + (w[5] + w[16]) % 2 * 1073741824
        set sx_ss0_result to sx_ss0_result + (w[6] + w[17]) % 2 * 2147483648
        give back sx_ss0_result
    end
    to _sx_bits_small_sigma1(w)
        _sx_bits_guard(w, "SHA-256 bit list")
        set sx_ss1_result to 0
        set sx_ss1_result to sx_ss1_result + (w[17] + w[19] + w[10]) % 2 * 1
        set sx_ss1_result to sx_ss1_result + (w[18] + w[20] + w[11]) % 2 * 2
        set sx_ss1_result to sx_ss1_result + (w[19] + w[21] + w[12]) % 2 * 4
        set sx_ss1_result to sx_ss1_result + (w[20] + w[22] + w[13]) % 2 * 8
        set sx_ss1_result to sx_ss1_result + (w[21] + w[23] + w[14]) % 2 * 16
        set sx_ss1_result to sx_ss1_result + (w[22] + w[24] + w[15]) % 2 * 32
        set sx_ss1_result to sx_ss1_result + (w[23] + w[25] + w[16]) % 2 * 64
        set sx_ss1_result to sx_ss1_result + (w[24] + w[26] + w[17]) % 2 * 128
        set sx_ss1_result to sx_ss1_result + (w[25] + w[27] + w[18]) % 2 * 256
        set sx_ss1_result to sx_ss1_result + (w[26] + w[28] + w[19]) % 2 * 512
        set sx_ss1_result to sx_ss1_result + (w[27] + w[29] + w[20]) % 2 * 1024
        set sx_ss1_result to sx_ss1_result + (w[28] + w[30] + w[21]) % 2 * 2048
        set sx_ss1_result to sx_ss1_result + (w[29] + w[31] + w[22]) % 2 * 4096
        set sx_ss1_result to sx_ss1_result + (w[30] + w[0] + w[23]) % 2 * 8192
        set sx_ss1_result to sx_ss1_result + (w[31] + w[1] + w[24]) % 2 * 16384
        set sx_ss1_result to sx_ss1_result + (w[0] + w[2] + w[25]) % 2 * 32768
        set sx_ss1_result to sx_ss1_result + (w[1] + w[3] + w[26]) % 2 * 65536
        set sx_ss1_result to sx_ss1_result + (w[2] + w[4] + w[27]) % 2 * 131072
        set sx_ss1_result to sx_ss1_result + (w[3] + w[5] + w[28]) % 2 * 262144
        set sx_ss1_result to sx_ss1_result + (w[4] + w[6] + w[29]) % 2 * 524288
        set sx_ss1_result to sx_ss1_result + (w[5] + w[7] + w[30]) % 2 * 1048576
        set sx_ss1_result to sx_ss1_result + (w[6] + w[8] + w[31]) % 2 * 2097152
        set sx_ss1_result to sx_ss1_result + (w[7] + w[9]) % 2 * 4194304
        set sx_ss1_result to sx_ss1_result + (w[8] + w[10]) % 2 * 8388608
        set sx_ss1_result to sx_ss1_result + (w[9] + w[11]) % 2 * 16777216
        set sx_ss1_result to sx_ss1_result + (w[10] + w[12]) % 2 * 33554432
        set sx_ss1_result to sx_ss1_result + (w[11] + w[13]) % 2 * 67108864
        set sx_ss1_result to sx_ss1_result + (w[12] + w[14]) % 2 * 134217728
        set sx_ss1_result to sx_ss1_result + (w[13] + w[15]) % 2 * 268435456
        set sx_ss1_result to sx_ss1_result + (w[14] + w[16]) % 2 * 536870912
        set sx_ss1_result to sx_ss1_result + (w[15] + w[17]) % 2 * 1073741824
        set sx_ss1_result to sx_ss1_result + (w[16] + w[18]) % 2 * 2147483648
        give back sx_ss1_result
    end
    to _sx_bits_ch(e, f, g)
        _sx_bits_guard(e, "SHA-256 bit list")
        _sx_bits_guard(f, "SHA-256 bit list")
        _sx_bits_guard(g, "SHA-256 bit list")
        set sx_bc_result to 0
        set sx_bc_result to sx_bc_result + (g[0] + e[0] * (f[0] - g[0])) * 1
        set sx_bc_result to sx_bc_result + (g[1] + e[1] * (f[1] - g[1])) * 2
        set sx_bc_result to sx_bc_result + (g[2] + e[2] * (f[2] - g[2])) * 4
        set sx_bc_result to sx_bc_result + (g[3] + e[3] * (f[3] - g[3])) * 8
        set sx_bc_result to sx_bc_result + (g[4] + e[4] * (f[4] - g[4])) * 16
        set sx_bc_result to sx_bc_result + (g[5] + e[5] * (f[5] - g[5])) * 32
        set sx_bc_result to sx_bc_result + (g[6] + e[6] * (f[6] - g[6])) * 64
        set sx_bc_result to sx_bc_result + (g[7] + e[7] * (f[7] - g[7])) * 128
        set sx_bc_result to sx_bc_result + (g[8] + e[8] * (f[8] - g[8])) * 256
        set sx_bc_result to sx_bc_result + (g[9] + e[9] * (f[9] - g[9])) * 512
        set sx_bc_result to sx_bc_result + (g[10] + e[10] * (f[10] - g[10])) * 1024
        set sx_bc_result to sx_bc_result + (g[11] + e[11] * (f[11] - g[11])) * 2048
        set sx_bc_result to sx_bc_result + (g[12] + e[12] * (f[12] - g[12])) * 4096
        set sx_bc_result to sx_bc_result + (g[13] + e[13] * (f[13] - g[13])) * 8192
        set sx_bc_result to sx_bc_result + (g[14] + e[14] * (f[14] - g[14])) * 16384
        set sx_bc_result to sx_bc_result + (g[15] + e[15] * (f[15] - g[15])) * 32768
        set sx_bc_result to sx_bc_result + (g[16] + e[16] * (f[16] - g[16])) * 65536
        set sx_bc_result to sx_bc_result + (g[17] + e[17] * (f[17] - g[17])) * 131072
        set sx_bc_result to sx_bc_result + (g[18] + e[18] * (f[18] - g[18])) * 262144
        set sx_bc_result to sx_bc_result + (g[19] + e[19] * (f[19] - g[19])) * 524288
        set sx_bc_result to sx_bc_result + (g[20] + e[20] * (f[20] - g[20])) * 1048576
        set sx_bc_result to sx_bc_result + (g[21] + e[21] * (f[21] - g[21])) * 2097152
        set sx_bc_result to sx_bc_result + (g[22] + e[22] * (f[22] - g[22])) * 4194304
        set sx_bc_result to sx_bc_result + (g[23] + e[23] * (f[23] - g[23])) * 8388608
        set sx_bc_result to sx_bc_result + (g[24] + e[24] * (f[24] - g[24])) * 16777216
        set sx_bc_result to sx_bc_result + (g[25] + e[25] * (f[25] - g[25])) * 33554432
        set sx_bc_result to sx_bc_result + (g[26] + e[26] * (f[26] - g[26])) * 67108864
        set sx_bc_result to sx_bc_result + (g[27] + e[27] * (f[27] - g[27])) * 134217728
        set sx_bc_result to sx_bc_result + (g[28] + e[28] * (f[28] - g[28])) * 268435456
        set sx_bc_result to sx_bc_result + (g[29] + e[29] * (f[29] - g[29])) * 536870912
        set sx_bc_result to sx_bc_result + (g[30] + e[30] * (f[30] - g[30])) * 1073741824
        set sx_bc_result to sx_bc_result + (g[31] + e[31] * (f[31] - g[31])) * 2147483648
        give back sx_bc_result
    end
    to _sx_bits_maj(a, b, c)
        _sx_bits_guard(a, "SHA-256 bit list")
        _sx_bits_guard(b, "SHA-256 bit list")
        _sx_bits_guard(c, "SHA-256 bit list")
        set sx_bm_result to 0
        set sx_bm_result to sx_bm_result + (a[0] * b[0] + c[0] * ((a[0] + b[0]) % 2)) * 1
        set sx_bm_result to sx_bm_result + (a[1] * b[1] + c[1] * ((a[1] + b[1]) % 2)) * 2
        set sx_bm_result to sx_bm_result + (a[2] * b[2] + c[2] * ((a[2] + b[2]) % 2)) * 4
        set sx_bm_result to sx_bm_result + (a[3] * b[3] + c[3] * ((a[3] + b[3]) % 2)) * 8
        set sx_bm_result to sx_bm_result + (a[4] * b[4] + c[4] * ((a[4] + b[4]) % 2)) * 16
        set sx_bm_result to sx_bm_result + (a[5] * b[5] + c[5] * ((a[5] + b[5]) % 2)) * 32
        set sx_bm_result to sx_bm_result + (a[6] * b[6] + c[6] * ((a[6] + b[6]) % 2)) * 64
        set sx_bm_result to sx_bm_result + (a[7] * b[7] + c[7] * ((a[7] + b[7]) % 2)) * 128
        set sx_bm_result to sx_bm_result + (a[8] * b[8] + c[8] * ((a[8] + b[8]) % 2)) * 256
        set sx_bm_result to sx_bm_result + (a[9] * b[9] + c[9] * ((a[9] + b[9]) % 2)) * 512
        set sx_bm_result to sx_bm_result + (a[10] * b[10] + c[10] * ((a[10] + b[10]) % 2)) * 1024
        set sx_bm_result to sx_bm_result + (a[11] * b[11] + c[11] * ((a[11] + b[11]) % 2)) * 2048
        set sx_bm_result to sx_bm_result + (a[12] * b[12] + c[12] * ((a[12] + b[12]) % 2)) * 4096
        set sx_bm_result to sx_bm_result + (a[13] * b[13] + c[13] * ((a[13] + b[13]) % 2)) * 8192
        set sx_bm_result to sx_bm_result + (a[14] * b[14] + c[14] * ((a[14] + b[14]) % 2)) * 16384
        set sx_bm_result to sx_bm_result + (a[15] * b[15] + c[15] * ((a[15] + b[15]) % 2)) * 32768
        set sx_bm_result to sx_bm_result + (a[16] * b[16] + c[16] * ((a[16] + b[16]) % 2)) * 65536
        set sx_bm_result to sx_bm_result + (a[17] * b[17] + c[17] * ((a[17] + b[17]) % 2)) * 131072
        set sx_bm_result to sx_bm_result + (a[18] * b[18] + c[18] * ((a[18] + b[18]) % 2)) * 262144
        set sx_bm_result to sx_bm_result + (a[19] * b[19] + c[19] * ((a[19] + b[19]) % 2)) * 524288
        set sx_bm_result to sx_bm_result + (a[20] * b[20] + c[20] * ((a[20] + b[20]) % 2)) * 1048576
        set sx_bm_result to sx_bm_result + (a[21] * b[21] + c[21] * ((a[21] + b[21]) % 2)) * 2097152
        set sx_bm_result to sx_bm_result + (a[22] * b[22] + c[22] * ((a[22] + b[22]) % 2)) * 4194304
        set sx_bm_result to sx_bm_result + (a[23] * b[23] + c[23] * ((a[23] + b[23]) % 2)) * 8388608
        set sx_bm_result to sx_bm_result + (a[24] * b[24] + c[24] * ((a[24] + b[24]) % 2)) * 16777216
        set sx_bm_result to sx_bm_result + (a[25] * b[25] + c[25] * ((a[25] + b[25]) % 2)) * 33554432
        set sx_bm_result to sx_bm_result + (a[26] * b[26] + c[26] * ((a[26] + b[26]) % 2)) * 67108864
        set sx_bm_result to sx_bm_result + (a[27] * b[27] + c[27] * ((a[27] + b[27]) % 2)) * 134217728
        set sx_bm_result to sx_bm_result + (a[28] * b[28] + c[28] * ((a[28] + b[28]) % 2)) * 268435456
        set sx_bm_result to sx_bm_result + (a[29] * b[29] + c[29] * ((a[29] + b[29]) % 2)) * 536870912
        set sx_bm_result to sx_bm_result + (a[30] * b[30] + c[30] * ((a[30] + b[30]) % 2)) * 1073741824
        set sx_bm_result to sx_bm_result + (a[31] * b[31] + c[31] * ((a[31] + b[31]) % 2)) * 2147483648
        give back sx_bm_result
    end
    to _sx_round_ch_bits(e, f, g)
        give back (_sx_bits_big_sigma1(e) + _sx_bits_ch(e, f, g)) % 4294967296
    end
    to _sx_round_maj_bits(a, b, c)
        give back (_sx_bits_big_sigma0(a) + _sx_bits_maj(a, b, c)) % 4294967296
    end
    to _sx_text_chunk_byte_length(chunk)
        set sx_tcb_result to 0 - 1
        try
            set sx_tcb_bytes to bytes.from_text(chunk)
            if bytes.text(sx_tcb_bytes) is chunk then
                set sx_tcb_result to length(sx_tcb_bytes)
            end
        catch error of Runtime
            // Normalize every host conversion failure/problem to the
            // package-level sentinel so callers only observe crypto_hkdf:
            // errors.
            set sx_tcb_result to 0 - 1
        end
        give back sx_tcb_result
    end
    to _sx_text_scalar_indexed()
        // Prove that length/text.slice address Unicode scalar values rather
        // than UTF-16 code units or bytes before relying on fixed-size chunks.
        // Host conversion failures/problems select the whole-string fallback
        // instead of leaking an unprefixed runtime error.
        set sx_tsi_indexed to yes
        try
            set sx_tsi_probe to bytes.text([240, 159, 148, 145])
            if length(sx_tsi_probe) is not 1 then
                set sx_tsi_indexed to no
            end
            if sx_tsi_indexed is yes then
                set sx_tsi_slice to text.slice(sx_tsi_probe, 0, 1)
                if sx_tsi_slice is not sx_tsi_probe then
                    set sx_tsi_indexed to no
                end
            end
            if sx_tsi_indexed is yes then
                if length(text.slice(sx_tsi_probe + "a", 0, 1)) is not 1 then
                    set sx_tsi_indexed to no
                end
            end
            // Probe a slice that starts past offset zero: a runtime that slices
            // by code unit or byte can still return one character at offset 0,
            // but must return the whole scalar when the offset lands inside it.
            if sx_tsi_indexed is yes then
                if text.slice("a" + sx_tsi_probe, 1, 1) is not sx_tsi_probe then
                    set sx_tsi_indexed to no
                end
            end
            if sx_tsi_indexed is yes then
                if text.slice(sx_tsi_probe + sx_tsi_probe, 1, 1) is not sx_tsi_probe then
                    set sx_tsi_indexed to no
                end
            end
        catch error of Runtime
            set sx_tsi_indexed to no
        end
        give back sx_tsi_indexed
    end
    to _sx_text_preflight(value, limit, label)
        if not is_text(label) then
            _sx_fail("text preflight label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        set sx_tp_total to 0
        set sx_tp_length to length(value)
        if not _sx_text_scalar_indexed() then
            // Fallback for code-unit/byte indexing runtimes: validate the
            // whole string at once instead of risking a split scalar.
            give back _sx_text_preflight_fallback(value, limit, label)
        end
        if sx_tp_length > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        set sx_tp_offset to 0
        while sx_tp_offset < sx_tp_length
            set sx_tp_take to _sx_text_chunk_chars
            if sx_tp_length - sx_tp_offset < sx_tp_take then
                set sx_tp_take to sx_tp_length - sx_tp_offset
            end
            set sx_tp_chunk to text.slice(value, sx_tp_offset, sx_tp_take)
            set sx_tp_chunk_len to length(sx_tp_chunk)
            if sx_tp_chunk_len is 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tp_chunk_bytes to _sx_text_chunk_byte_length(sx_tp_chunk)
            if sx_tp_chunk_bytes < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tp_total to sx_tp_total + sx_tp_chunk_bytes
            if sx_tp_total > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            set sx_tp_offset to sx_tp_offset + sx_tp_chunk_len
        end
        give back sx_tp_total
    end
    to _sx_text_preflight_fallback(value, limit, label)
        // Whole-string fallback for code-unit/byte indexing runtimes. The
        // declared index count is a lower bound on the encoded byte length,
        // so an over-limit string is rejected before any whole-string UTF-8
        // conversion or round-trip allocation.
        if not is_text(label) then
            _sx_fail("text preflight label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if length(value) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        set sx_tpf_whole to _sx_text_chunk_byte_length(value)
        if sx_tpf_whole < 0 then
            _sx_fail(label + " must contain only valid Unicode scalar values")
        end
        if sx_tpf_whole > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        give back sx_tpf_whole
    end
    to _sx_text_preflight_budget(value, max_limit, label, remaining, context, budget_total)
        // Budget-aware single-pass preflight: aborts as soon as accumulated
        // UTF-8 bytes exceed either the remaining aggregate validation budget
        // or the role-specific byte limit, before full conversion/copying.
        if not is_text(label) or not is_text(context) then
            _sx_fail("budget preflight label and context must be text")
        end
        if not _sx_is_finite_number(budget_total) or budget_total < 0 or budget_total is not math.floor(budget_total) then
            _sx_fail("validation budget total must be a non-negative whole number")
        end
        if not _sx_is_finite_number(max_limit) or max_limit < 0 or max_limit is not math.floor(max_limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not _sx_is_finite_number(remaining) or remaining < 0 or remaining is not math.floor(remaining) then
            _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        set sx_tpb_total to 0
        set sx_tpb_length to length(value)
        if not _sx_text_scalar_indexed() then
            give back _sx_text_preflight_budget_fallback(value, max_limit, label, remaining, context, budget_total)
        end
        if sx_tpb_length > remaining then
            _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
        end
        if sx_tpb_length > max_limit then
            if max_limit is _hk_max_input_bytes then
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
            end
            _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes; " + label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        set sx_tpb_offset to 0
        while sx_tpb_offset < sx_tpb_length
            set sx_tpb_take to _sx_text_chunk_chars
            if sx_tpb_length - sx_tpb_offset < sx_tpb_take then
                set sx_tpb_take to sx_tpb_length - sx_tpb_offset
            end
            set sx_tpb_chunk to text.slice(value, sx_tpb_offset, sx_tpb_take)
            set sx_tpb_chunk_len to length(sx_tpb_chunk)
            if sx_tpb_chunk_len is 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tpb_chunk_bytes to _sx_text_chunk_byte_length(sx_tpb_chunk)
            if sx_tpb_chunk_bytes < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            set sx_tpb_total to sx_tpb_total + sx_tpb_chunk_bytes
            if sx_tpb_total > remaining then
                _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
            end
            if sx_tpb_total > max_limit then
                if max_limit is _hk_max_input_bytes then
                    _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
                end
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes; " + label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
            end
            set sx_tpb_offset to sx_tpb_offset + sx_tpb_chunk_len
        end
        give back sx_tpb_total
    end
    to _sx_text_preflight_budget_fallback(value, max_limit, label, remaining, context, budget_total)
        // Whole-string budget fallback: reject declared-length violations on
        // both the aggregate remaining budget and the role cap before doing a
        // full UTF-8 conversion/round-trip on code-unit/byte indexed hosts.
        if not is_text(label) or not is_text(context) then
            _sx_fail("budget preflight label and context must be text")
        end
        if not _sx_is_finite_number(budget_total) or budget_total < 0 or budget_total is not math.floor(budget_total) then
            _sx_fail("validation budget total must be a non-negative whole number")
        end
        if not _sx_is_finite_number(max_limit) or max_limit < 0 or max_limit is not math.floor(max_limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not _sx_is_finite_number(remaining) or remaining < 0 or remaining is not math.floor(remaining) then
            _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if length(value) > remaining then
            _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
        end
        if length(value) > max_limit then
            if max_limit is _hk_max_input_bytes then
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
            end
            _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes; " + label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        set sx_tpbf_whole to _sx_text_chunk_byte_length(value)
        if sx_tpbf_whole < 0 then
            _sx_fail(label + " must contain only valid Unicode scalar values")
        end
        if sx_tpbf_whole > remaining then
            _sx_fail(context + " input validation exceeds the aggregate validation budget of " + to_text(budget_total) + " bytes")
        end
        if sx_tpbf_whole > max_limit then
            if max_limit is _hk_max_input_bytes then
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
            end
            _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes; " + label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        give back sx_tpbf_whole
    end
    to _sx_to_bytes_limited(value, limit, label)
        if not is_text(label) then
            _sx_fail("byte conversion label must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if is_text(value) then
            if length(value) > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            set sx_tb_preflight to _sx_text_preflight(value, limit, label)
            if sx_tb_preflight > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            set sx_tb_bytes to []
            set sx_tb_ok to yes
            try
                set sx_tb_bytes to bytes.from_text(value)
                if bytes.text(sx_tb_bytes) is not value then
                    set sx_tb_ok to no
                end
            catch error of Runtime
                // Catch both Runtime failure and Runtime problem so malformed
                // text always becomes a crypto_hkdf: validation error.
                set sx_tb_ok to no
            end
            if not sx_tb_ok then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            if length(sx_tb_bytes) > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            give back sx_tb_bytes
        end
        if not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        if length(value) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        set sx_tb_bytes to []
        set sx_tb_index to 0
        while sx_tb_index < length(value)
            set sx_tb_item to value[sx_tb_index]
            if not _sx_is_byte(sx_tb_item) then
                _sx_fail("byte at index " + to_text(sx_tb_index) + " must be a whole number between 0 and 255")
            end
            if sx_tb_item is 0 then
                set sx_tb_item to 0
            end
            append("sx_tb_bytes", sx_tb_item)
            set sx_tb_index to sx_tb_index + 1
        end
        give back sx_tb_bytes
    end
    to _sx_to_bytes(value)
        give back _sx_to_bytes_limited(value, _sx_max_input_bytes, "data")
    end
    to _sx_bytes_list_guard(data, max_length, label)
        if not is_text(label) then
            _sx_fail("byte list label must be text")
        end
        if not _sx_is_finite_number(max_length) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if max_length < 0 or max_length is not math.floor(max_length) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not is_list(data) then
            _sx_fail(label + " must be a list of bytes")
        end
        if length(data) > max_length then
            _sx_fail(label + " must be at most " + to_text(max_length) + " bytes")
        end
        set sx_blg_out to []
        set sx_blg_index to 0
        while sx_blg_index < length(data)
            set sx_blg_item to data[sx_blg_index]
            if not _sx_is_byte(sx_blg_item) then
                _sx_fail(label + " byte at index " + to_text(sx_blg_index) + " must be a whole number between 0 and 255")
            end
            // Normalize negative zero and detach from the caller-owned list.
            if sx_blg_item is 0 then
                set sx_blg_item to 0
            end
            append("sx_blg_out", sx_blg_item)
            set sx_blg_index to sx_blg_index + 1
        end
        give back sx_blg_out
    end
    to _sx_hash_words_guard(hash, label)
        if not is_text(label) then
            _sx_fail("hash words label must be text")
        end
        if not is_list(hash) then
            _sx_fail(label + " must be a list of eight 32-bit words")
        end
        if length(hash) is not 8 then
            _sx_fail(label + " must be a list of eight 32-bit words")
        end
        set sx_hwg_index to 0
        while sx_hwg_index < 8
            set sx_hwg_word to hash[sx_hwg_index]
            if not _sx_is_finite_number(sx_hwg_word) then
                _sx_fail(label + " must be a list of eight 32-bit words")
            end
            if sx_hwg_word is not math.floor(sx_hwg_word) then
                _sx_fail(label + " must be a list of eight 32-bit words")
            end
            if sx_hwg_word < 0 or sx_hwg_word > 4294967295 then
                _sx_fail(label + " must be a list of eight 32-bit words")
            end
            set sx_hwg_index to sx_hwg_index + 1
        end
        give back hash
    end
    to _sx_bytes32(value)
        if not _sx_is_finite_number(value) then
            _sx_fail("32-bit byte value must be a finite number")
        end
        if value < 0 or value is not math.floor(value) then
            _sx_fail("32-bit byte value must be a non-negative whole number")
        end
        if value > 4294967295 then
            _sx_fail("32-bit byte value must be at most 4294967295")
        end
        if value is 0 then
            set value to 0
        end
        set sx_b32_hi0 to value % 256
        set sx_b32_v to (value - sx_b32_hi0) / 256
        set sx_b32_hi1 to sx_b32_v % 256
        set sx_b32_v to (sx_b32_v - sx_b32_hi1) / 256
        set sx_b32_hi2 to sx_b32_v % 256
        set sx_b32_hi3 to (sx_b32_v - sx_b32_hi2) / 256
        give back [sx_b32_hi3, sx_b32_hi2, sx_b32_hi1, sx_b32_hi0]
    end
    to _sx_compress_at_core(initial, data, offset)
        // Bounded single-block core: validates the chaining words, container
        // size, offset range, and the exact 64 accessed bytes before indexing.
        // Local validated-input fast helpers avoid per-round validation in the
        // hot compression loop while the module-level helpers stay guarded.
        to lc_bits32(value)
            give back [value % 2, ((value % 4 - value % 2) / 2), ((value % 8 - value % 4) / 4), ((value % 16 - value % 8) / 8), ((value % 32 - value % 16) / 16), ((value % 64 - value % 32) / 32), ((value % 128 - value % 64) / 64), ((value % 256 - value % 128) / 128), ((value % 512 - value % 256) / 256), ((value % 1024 - value % 512) / 512), ((value % 2048 - value % 1024) / 1024), ((value % 4096 - value % 2048) / 2048), ((value % 8192 - value % 4096) / 4096), ((value % 16384 - value % 8192) / 8192), ((value % 32768 - value % 16384) / 16384), ((value % 65536 - value % 32768) / 32768), ((value % 131072 - value % 65536) / 65536), ((value % 262144 - value % 131072) / 131072), ((value % 524288 - value % 262144) / 262144), ((value % 1048576 - value % 524288) / 524288), ((value % 2097152 - value % 1048576) / 1048576), ((value % 4194304 - value % 2097152) / 2097152), ((value % 8388608 - value % 4194304) / 4194304), ((value % 16777216 - value % 8388608) / 8388608), ((value % 33554432 - value % 16777216) / 16777216), ((value % 67108864 - value % 33554432) / 33554432), ((value % 134217728 - value % 67108864) / 67108864), ((value % 268435456 - value % 134217728) / 134217728), ((value % 536870912 - value % 268435456) / 268435456), ((value % 1073741824 - value % 536870912) / 536870912), ((value % 2147483648 - value % 1073741824) / 1073741824), ((value % 4294967296 - value % 2147483648) / 2147483648)]
        end
        to lc_big_sigma0(a)
            set sx_sb0_result to 0
            set sx_sb0_result to sx_sb0_result + (a[2] + a[13] + a[22]) % 2 * 1
            set sx_sb0_result to sx_sb0_result + (a[3] + a[14] + a[23]) % 2 * 2
            set sx_sb0_result to sx_sb0_result + (a[4] + a[15] + a[24]) % 2 * 4
            set sx_sb0_result to sx_sb0_result + (a[5] + a[16] + a[25]) % 2 * 8
            set sx_sb0_result to sx_sb0_result + (a[6] + a[17] + a[26]) % 2 * 16
            set sx_sb0_result to sx_sb0_result + (a[7] + a[18] + a[27]) % 2 * 32
            set sx_sb0_result to sx_sb0_result + (a[8] + a[19] + a[28]) % 2 * 64
            set sx_sb0_result to sx_sb0_result + (a[9] + a[20] + a[29]) % 2 * 128
            set sx_sb0_result to sx_sb0_result + (a[10] + a[21] + a[30]) % 2 * 256
            set sx_sb0_result to sx_sb0_result + (a[11] + a[22] + a[31]) % 2 * 512
            set sx_sb0_result to sx_sb0_result + (a[12] + a[23] + a[0]) % 2 * 1024
            set sx_sb0_result to sx_sb0_result + (a[13] + a[24] + a[1]) % 2 * 2048
            set sx_sb0_result to sx_sb0_result + (a[14] + a[25] + a[2]) % 2 * 4096
            set sx_sb0_result to sx_sb0_result + (a[15] + a[26] + a[3]) % 2 * 8192
            set sx_sb0_result to sx_sb0_result + (a[16] + a[27] + a[4]) % 2 * 16384
            set sx_sb0_result to sx_sb0_result + (a[17] + a[28] + a[5]) % 2 * 32768
            set sx_sb0_result to sx_sb0_result + (a[18] + a[29] + a[6]) % 2 * 65536
            set sx_sb0_result to sx_sb0_result + (a[19] + a[30] + a[7]) % 2 * 131072
            set sx_sb0_result to sx_sb0_result + (a[20] + a[31] + a[8]) % 2 * 262144
            set sx_sb0_result to sx_sb0_result + (a[21] + a[0] + a[9]) % 2 * 524288
            set sx_sb0_result to sx_sb0_result + (a[22] + a[1] + a[10]) % 2 * 1048576
            set sx_sb0_result to sx_sb0_result + (a[23] + a[2] + a[11]) % 2 * 2097152
            set sx_sb0_result to sx_sb0_result + (a[24] + a[3] + a[12]) % 2 * 4194304
            set sx_sb0_result to sx_sb0_result + (a[25] + a[4] + a[13]) % 2 * 8388608
            set sx_sb0_result to sx_sb0_result + (a[26] + a[5] + a[14]) % 2 * 16777216
            set sx_sb0_result to sx_sb0_result + (a[27] + a[6] + a[15]) % 2 * 33554432
            set sx_sb0_result to sx_sb0_result + (a[28] + a[7] + a[16]) % 2 * 67108864
            set sx_sb0_result to sx_sb0_result + (a[29] + a[8] + a[17]) % 2 * 134217728
            set sx_sb0_result to sx_sb0_result + (a[30] + a[9] + a[18]) % 2 * 268435456
            set sx_sb0_result to sx_sb0_result + (a[31] + a[10] + a[19]) % 2 * 536870912
            set sx_sb0_result to sx_sb0_result + (a[0] + a[11] + a[20]) % 2 * 1073741824
            set sx_sb0_result to sx_sb0_result + (a[1] + a[12] + a[21]) % 2 * 2147483648
            give back sx_sb0_result
        end
        to lc_big_sigma1(e)
            set sx_sb1_result to 0
            set sx_sb1_result to sx_sb1_result + (e[6] + e[11] + e[25]) % 2 * 1
            set sx_sb1_result to sx_sb1_result + (e[7] + e[12] + e[26]) % 2 * 2
            set sx_sb1_result to sx_sb1_result + (e[8] + e[13] + e[27]) % 2 * 4
            set sx_sb1_result to sx_sb1_result + (e[9] + e[14] + e[28]) % 2 * 8
            set sx_sb1_result to sx_sb1_result + (e[10] + e[15] + e[29]) % 2 * 16
            set sx_sb1_result to sx_sb1_result + (e[11] + e[16] + e[30]) % 2 * 32
            set sx_sb1_result to sx_sb1_result + (e[12] + e[17] + e[31]) % 2 * 64
            set sx_sb1_result to sx_sb1_result + (e[13] + e[18] + e[0]) % 2 * 128
            set sx_sb1_result to sx_sb1_result + (e[14] + e[19] + e[1]) % 2 * 256
            set sx_sb1_result to sx_sb1_result + (e[15] + e[20] + e[2]) % 2 * 512
            set sx_sb1_result to sx_sb1_result + (e[16] + e[21] + e[3]) % 2 * 1024
            set sx_sb1_result to sx_sb1_result + (e[17] + e[22] + e[4]) % 2 * 2048
            set sx_sb1_result to sx_sb1_result + (e[18] + e[23] + e[5]) % 2 * 4096
            set sx_sb1_result to sx_sb1_result + (e[19] + e[24] + e[6]) % 2 * 8192
            set sx_sb1_result to sx_sb1_result + (e[20] + e[25] + e[7]) % 2 * 16384
            set sx_sb1_result to sx_sb1_result + (e[21] + e[26] + e[8]) % 2 * 32768
            set sx_sb1_result to sx_sb1_result + (e[22] + e[27] + e[9]) % 2 * 65536
            set sx_sb1_result to sx_sb1_result + (e[23] + e[28] + e[10]) % 2 * 131072
            set sx_sb1_result to sx_sb1_result + (e[24] + e[29] + e[11]) % 2 * 262144
            set sx_sb1_result to sx_sb1_result + (e[25] + e[30] + e[12]) % 2 * 524288
            set sx_sb1_result to sx_sb1_result + (e[26] + e[31] + e[13]) % 2 * 1048576
            set sx_sb1_result to sx_sb1_result + (e[27] + e[0] + e[14]) % 2 * 2097152
            set sx_sb1_result to sx_sb1_result + (e[28] + e[1] + e[15]) % 2 * 4194304
            set sx_sb1_result to sx_sb1_result + (e[29] + e[2] + e[16]) % 2 * 8388608
            set sx_sb1_result to sx_sb1_result + (e[30] + e[3] + e[17]) % 2 * 16777216
            set sx_sb1_result to sx_sb1_result + (e[31] + e[4] + e[18]) % 2 * 33554432
            set sx_sb1_result to sx_sb1_result + (e[0] + e[5] + e[19]) % 2 * 67108864
            set sx_sb1_result to sx_sb1_result + (e[1] + e[6] + e[20]) % 2 * 134217728
            set sx_sb1_result to sx_sb1_result + (e[2] + e[7] + e[21]) % 2 * 268435456
            set sx_sb1_result to sx_sb1_result + (e[3] + e[8] + e[22]) % 2 * 536870912
            set sx_sb1_result to sx_sb1_result + (e[4] + e[9] + e[23]) % 2 * 1073741824
            set sx_sb1_result to sx_sb1_result + (e[5] + e[10] + e[24]) % 2 * 2147483648
            give back sx_sb1_result
        end
        to lc_small_sigma0(w)
            set sx_ss0_result to 0
            set sx_ss0_result to sx_ss0_result + (w[7] + w[18] + w[3]) % 2 * 1
            set sx_ss0_result to sx_ss0_result + (w[8] + w[19] + w[4]) % 2 * 2
            set sx_ss0_result to sx_ss0_result + (w[9] + w[20] + w[5]) % 2 * 4
            set sx_ss0_result to sx_ss0_result + (w[10] + w[21] + w[6]) % 2 * 8
            set sx_ss0_result to sx_ss0_result + (w[11] + w[22] + w[7]) % 2 * 16
            set sx_ss0_result to sx_ss0_result + (w[12] + w[23] + w[8]) % 2 * 32
            set sx_ss0_result to sx_ss0_result + (w[13] + w[24] + w[9]) % 2 * 64
            set sx_ss0_result to sx_ss0_result + (w[14] + w[25] + w[10]) % 2 * 128
            set sx_ss0_result to sx_ss0_result + (w[15] + w[26] + w[11]) % 2 * 256
            set sx_ss0_result to sx_ss0_result + (w[16] + w[27] + w[12]) % 2 * 512
            set sx_ss0_result to sx_ss0_result + (w[17] + w[28] + w[13]) % 2 * 1024
            set sx_ss0_result to sx_ss0_result + (w[18] + w[29] + w[14]) % 2 * 2048
            set sx_ss0_result to sx_ss0_result + (w[19] + w[30] + w[15]) % 2 * 4096
            set sx_ss0_result to sx_ss0_result + (w[20] + w[31] + w[16]) % 2 * 8192
            set sx_ss0_result to sx_ss0_result + (w[21] + w[0] + w[17]) % 2 * 16384
            set sx_ss0_result to sx_ss0_result + (w[22] + w[1] + w[18]) % 2 * 32768
            set sx_ss0_result to sx_ss0_result + (w[23] + w[2] + w[19]) % 2 * 65536
            set sx_ss0_result to sx_ss0_result + (w[24] + w[3] + w[20]) % 2 * 131072
            set sx_ss0_result to sx_ss0_result + (w[25] + w[4] + w[21]) % 2 * 262144
            set sx_ss0_result to sx_ss0_result + (w[26] + w[5] + w[22]) % 2 * 524288
            set sx_ss0_result to sx_ss0_result + (w[27] + w[6] + w[23]) % 2 * 1048576
            set sx_ss0_result to sx_ss0_result + (w[28] + w[7] + w[24]) % 2 * 2097152
            set sx_ss0_result to sx_ss0_result + (w[29] + w[8] + w[25]) % 2 * 4194304
            set sx_ss0_result to sx_ss0_result + (w[30] + w[9] + w[26]) % 2 * 8388608
            set sx_ss0_result to sx_ss0_result + (w[31] + w[10] + w[27]) % 2 * 16777216
            set sx_ss0_result to sx_ss0_result + (w[0] + w[11] + w[28]) % 2 * 33554432
            set sx_ss0_result to sx_ss0_result + (w[1] + w[12] + w[29]) % 2 * 67108864
            set sx_ss0_result to sx_ss0_result + (w[2] + w[13] + w[30]) % 2 * 134217728
            set sx_ss0_result to sx_ss0_result + (w[3] + w[14] + w[31]) % 2 * 268435456
            set sx_ss0_result to sx_ss0_result + (w[4] + w[15]) % 2 * 536870912
            set sx_ss0_result to sx_ss0_result + (w[5] + w[16]) % 2 * 1073741824
            set sx_ss0_result to sx_ss0_result + (w[6] + w[17]) % 2 * 2147483648
            give back sx_ss0_result
        end
        to lc_small_sigma1(w)
            set sx_ss1_result to 0
            set sx_ss1_result to sx_ss1_result + (w[17] + w[19] + w[10]) % 2 * 1
            set sx_ss1_result to sx_ss1_result + (w[18] + w[20] + w[11]) % 2 * 2
            set sx_ss1_result to sx_ss1_result + (w[19] + w[21] + w[12]) % 2 * 4
            set sx_ss1_result to sx_ss1_result + (w[20] + w[22] + w[13]) % 2 * 8
            set sx_ss1_result to sx_ss1_result + (w[21] + w[23] + w[14]) % 2 * 16
            set sx_ss1_result to sx_ss1_result + (w[22] + w[24] + w[15]) % 2 * 32
            set sx_ss1_result to sx_ss1_result + (w[23] + w[25] + w[16]) % 2 * 64
            set sx_ss1_result to sx_ss1_result + (w[24] + w[26] + w[17]) % 2 * 128
            set sx_ss1_result to sx_ss1_result + (w[25] + w[27] + w[18]) % 2 * 256
            set sx_ss1_result to sx_ss1_result + (w[26] + w[28] + w[19]) % 2 * 512
            set sx_ss1_result to sx_ss1_result + (w[27] + w[29] + w[20]) % 2 * 1024
            set sx_ss1_result to sx_ss1_result + (w[28] + w[30] + w[21]) % 2 * 2048
            set sx_ss1_result to sx_ss1_result + (w[29] + w[31] + w[22]) % 2 * 4096
            set sx_ss1_result to sx_ss1_result + (w[30] + w[0] + w[23]) % 2 * 8192
            set sx_ss1_result to sx_ss1_result + (w[31] + w[1] + w[24]) % 2 * 16384
            set sx_ss1_result to sx_ss1_result + (w[0] + w[2] + w[25]) % 2 * 32768
            set sx_ss1_result to sx_ss1_result + (w[1] + w[3] + w[26]) % 2 * 65536
            set sx_ss1_result to sx_ss1_result + (w[2] + w[4] + w[27]) % 2 * 131072
            set sx_ss1_result to sx_ss1_result + (w[3] + w[5] + w[28]) % 2 * 262144
            set sx_ss1_result to sx_ss1_result + (w[4] + w[6] + w[29]) % 2 * 524288
            set sx_ss1_result to sx_ss1_result + (w[5] + w[7] + w[30]) % 2 * 1048576
            set sx_ss1_result to sx_ss1_result + (w[6] + w[8] + w[31]) % 2 * 2097152
            set sx_ss1_result to sx_ss1_result + (w[7] + w[9]) % 2 * 4194304
            set sx_ss1_result to sx_ss1_result + (w[8] + w[10]) % 2 * 8388608
            set sx_ss1_result to sx_ss1_result + (w[9] + w[11]) % 2 * 16777216
            set sx_ss1_result to sx_ss1_result + (w[10] + w[12]) % 2 * 33554432
            set sx_ss1_result to sx_ss1_result + (w[11] + w[13]) % 2 * 67108864
            set sx_ss1_result to sx_ss1_result + (w[12] + w[14]) % 2 * 134217728
            set sx_ss1_result to sx_ss1_result + (w[13] + w[15]) % 2 * 268435456
            set sx_ss1_result to sx_ss1_result + (w[14] + w[16]) % 2 * 536870912
            set sx_ss1_result to sx_ss1_result + (w[15] + w[17]) % 2 * 1073741824
            set sx_ss1_result to sx_ss1_result + (w[16] + w[18]) % 2 * 2147483648
            give back sx_ss1_result
        end
        to lc_ch(e, f, g)
            set sx_bc_result to 0
            set sx_bc_result to sx_bc_result + (g[0] + e[0] * (f[0] - g[0])) * 1
            set sx_bc_result to sx_bc_result + (g[1] + e[1] * (f[1] - g[1])) * 2
            set sx_bc_result to sx_bc_result + (g[2] + e[2] * (f[2] - g[2])) * 4
            set sx_bc_result to sx_bc_result + (g[3] + e[3] * (f[3] - g[3])) * 8
            set sx_bc_result to sx_bc_result + (g[4] + e[4] * (f[4] - g[4])) * 16
            set sx_bc_result to sx_bc_result + (g[5] + e[5] * (f[5] - g[5])) * 32
            set sx_bc_result to sx_bc_result + (g[6] + e[6] * (f[6] - g[6])) * 64
            set sx_bc_result to sx_bc_result + (g[7] + e[7] * (f[7] - g[7])) * 128
            set sx_bc_result to sx_bc_result + (g[8] + e[8] * (f[8] - g[8])) * 256
            set sx_bc_result to sx_bc_result + (g[9] + e[9] * (f[9] - g[9])) * 512
            set sx_bc_result to sx_bc_result + (g[10] + e[10] * (f[10] - g[10])) * 1024
            set sx_bc_result to sx_bc_result + (g[11] + e[11] * (f[11] - g[11])) * 2048
            set sx_bc_result to sx_bc_result + (g[12] + e[12] * (f[12] - g[12])) * 4096
            set sx_bc_result to sx_bc_result + (g[13] + e[13] * (f[13] - g[13])) * 8192
            set sx_bc_result to sx_bc_result + (g[14] + e[14] * (f[14] - g[14])) * 16384
            set sx_bc_result to sx_bc_result + (g[15] + e[15] * (f[15] - g[15])) * 32768
            set sx_bc_result to sx_bc_result + (g[16] + e[16] * (f[16] - g[16])) * 65536
            set sx_bc_result to sx_bc_result + (g[17] + e[17] * (f[17] - g[17])) * 131072
            set sx_bc_result to sx_bc_result + (g[18] + e[18] * (f[18] - g[18])) * 262144
            set sx_bc_result to sx_bc_result + (g[19] + e[19] * (f[19] - g[19])) * 524288
            set sx_bc_result to sx_bc_result + (g[20] + e[20] * (f[20] - g[20])) * 1048576
            set sx_bc_result to sx_bc_result + (g[21] + e[21] * (f[21] - g[21])) * 2097152
            set sx_bc_result to sx_bc_result + (g[22] + e[22] * (f[22] - g[22])) * 4194304
            set sx_bc_result to sx_bc_result + (g[23] + e[23] * (f[23] - g[23])) * 8388608
            set sx_bc_result to sx_bc_result + (g[24] + e[24] * (f[24] - g[24])) * 16777216
            set sx_bc_result to sx_bc_result + (g[25] + e[25] * (f[25] - g[25])) * 33554432
            set sx_bc_result to sx_bc_result + (g[26] + e[26] * (f[26] - g[26])) * 67108864
            set sx_bc_result to sx_bc_result + (g[27] + e[27] * (f[27] - g[27])) * 134217728
            set sx_bc_result to sx_bc_result + (g[28] + e[28] * (f[28] - g[28])) * 268435456
            set sx_bc_result to sx_bc_result + (g[29] + e[29] * (f[29] - g[29])) * 536870912
            set sx_bc_result to sx_bc_result + (g[30] + e[30] * (f[30] - g[30])) * 1073741824
            set sx_bc_result to sx_bc_result + (g[31] + e[31] * (f[31] - g[31])) * 2147483648
            give back sx_bc_result
        end
        to lc_maj(a, b, c)
            set sx_bm_result to 0
            set sx_bm_result to sx_bm_result + (a[0] * b[0] + c[0] * ((a[0] + b[0]) % 2)) * 1
            set sx_bm_result to sx_bm_result + (a[1] * b[1] + c[1] * ((a[1] + b[1]) % 2)) * 2
            set sx_bm_result to sx_bm_result + (a[2] * b[2] + c[2] * ((a[2] + b[2]) % 2)) * 4
            set sx_bm_result to sx_bm_result + (a[3] * b[3] + c[3] * ((a[3] + b[3]) % 2)) * 8
            set sx_bm_result to sx_bm_result + (a[4] * b[4] + c[4] * ((a[4] + b[4]) % 2)) * 16
            set sx_bm_result to sx_bm_result + (a[5] * b[5] + c[5] * ((a[5] + b[5]) % 2)) * 32
            set sx_bm_result to sx_bm_result + (a[6] * b[6] + c[6] * ((a[6] + b[6]) % 2)) * 64
            set sx_bm_result to sx_bm_result + (a[7] * b[7] + c[7] * ((a[7] + b[7]) % 2)) * 128
            set sx_bm_result to sx_bm_result + (a[8] * b[8] + c[8] * ((a[8] + b[8]) % 2)) * 256
            set sx_bm_result to sx_bm_result + (a[9] * b[9] + c[9] * ((a[9] + b[9]) % 2)) * 512
            set sx_bm_result to sx_bm_result + (a[10] * b[10] + c[10] * ((a[10] + b[10]) % 2)) * 1024
            set sx_bm_result to sx_bm_result + (a[11] * b[11] + c[11] * ((a[11] + b[11]) % 2)) * 2048
            set sx_bm_result to sx_bm_result + (a[12] * b[12] + c[12] * ((a[12] + b[12]) % 2)) * 4096
            set sx_bm_result to sx_bm_result + (a[13] * b[13] + c[13] * ((a[13] + b[13]) % 2)) * 8192
            set sx_bm_result to sx_bm_result + (a[14] * b[14] + c[14] * ((a[14] + b[14]) % 2)) * 16384
            set sx_bm_result to sx_bm_result + (a[15] * b[15] + c[15] * ((a[15] + b[15]) % 2)) * 32768
            set sx_bm_result to sx_bm_result + (a[16] * b[16] + c[16] * ((a[16] + b[16]) % 2)) * 65536
            set sx_bm_result to sx_bm_result + (a[17] * b[17] + c[17] * ((a[17] + b[17]) % 2)) * 131072
            set sx_bm_result to sx_bm_result + (a[18] * b[18] + c[18] * ((a[18] + b[18]) % 2)) * 262144
            set sx_bm_result to sx_bm_result + (a[19] * b[19] + c[19] * ((a[19] + b[19]) % 2)) * 524288
            set sx_bm_result to sx_bm_result + (a[20] * b[20] + c[20] * ((a[20] + b[20]) % 2)) * 1048576
            set sx_bm_result to sx_bm_result + (a[21] * b[21] + c[21] * ((a[21] + b[21]) % 2)) * 2097152
            set sx_bm_result to sx_bm_result + (a[22] * b[22] + c[22] * ((a[22] + b[22]) % 2)) * 4194304
            set sx_bm_result to sx_bm_result + (a[23] * b[23] + c[23] * ((a[23] + b[23]) % 2)) * 8388608
            set sx_bm_result to sx_bm_result + (a[24] * b[24] + c[24] * ((a[24] + b[24]) % 2)) * 16777216
            set sx_bm_result to sx_bm_result + (a[25] * b[25] + c[25] * ((a[25] + b[25]) % 2)) * 33554432
            set sx_bm_result to sx_bm_result + (a[26] * b[26] + c[26] * ((a[26] + b[26]) % 2)) * 67108864
            set sx_bm_result to sx_bm_result + (a[27] * b[27] + c[27] * ((a[27] + b[27]) % 2)) * 134217728
            set sx_bm_result to sx_bm_result + (a[28] * b[28] + c[28] * ((a[28] + b[28]) % 2)) * 268435456
            set sx_bm_result to sx_bm_result + (a[29] * b[29] + c[29] * ((a[29] + b[29]) % 2)) * 536870912
            set sx_bm_result to sx_bm_result + (a[30] * b[30] + c[30] * ((a[30] + b[30]) % 2)) * 1073741824
            set sx_bm_result to sx_bm_result + (a[31] * b[31] + c[31] * ((a[31] + b[31]) % 2)) * 2147483648
            give back sx_bm_result
        end
        to lc_round_ch_bits(e, f, g)
            give back (lc_big_sigma1(e) + lc_ch(e, f, g)) % 4294967296
        end
        to lc_round_maj_bits(a, b, c)
            give back (lc_big_sigma0(a) + lc_maj(a, b, c)) % 4294967296
        end
        _sx_hash_words_guard(initial, "compression hash")
        if not is_list(data) then
            _sx_fail("compression data must be a list of bytes")
        end
        if length(data) > _sx_max_input_bytes + 72 then
            _sx_fail("compression data must be at most " + to_text(_sx_max_input_bytes + 72) + " bytes")
        end
        if not _sx_is_finite_number(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset is not math.floor(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset < 0 or offset + 64 > length(data) then
            _sx_fail("compression offset must address a complete 64-byte block")
        end
        set sx_c_bi to 0
        while sx_c_bi < 64
            if not _sx_is_byte(data[offset + sx_c_bi]) then
                _sx_fail("compression block byte at index " + to_text(offset + sx_c_bi) + " must be a whole number between 0 and 255")
            end
            set sx_c_bi to sx_c_bi + 1
        end
        set sx_c_w to [
            data[offset + 0] * 16777216 + data[offset + 1] * 65536 + data[offset + 2] * 256 + data[offset + 3],
            data[offset + 4] * 16777216 + data[offset + 5] * 65536 + data[offset + 6] * 256 + data[offset + 7],
            data[offset + 8] * 16777216 + data[offset + 9] * 65536 + data[offset + 10] * 256 + data[offset + 11],
            data[offset + 12] * 16777216 + data[offset + 13] * 65536 + data[offset + 14] * 256 + data[offset + 15],
            data[offset + 16] * 16777216 + data[offset + 17] * 65536 + data[offset + 18] * 256 + data[offset + 19],
            data[offset + 20] * 16777216 + data[offset + 21] * 65536 + data[offset + 22] * 256 + data[offset + 23],
            data[offset + 24] * 16777216 + data[offset + 25] * 65536 + data[offset + 26] * 256 + data[offset + 27],
            data[offset + 28] * 16777216 + data[offset + 29] * 65536 + data[offset + 30] * 256 + data[offset + 31],
            data[offset + 32] * 16777216 + data[offset + 33] * 65536 + data[offset + 34] * 256 + data[offset + 35],
            data[offset + 36] * 16777216 + data[offset + 37] * 65536 + data[offset + 38] * 256 + data[offset + 39],
            data[offset + 40] * 16777216 + data[offset + 41] * 65536 + data[offset + 42] * 256 + data[offset + 43],
            data[offset + 44] * 16777216 + data[offset + 45] * 65536 + data[offset + 46] * 256 + data[offset + 47],
            data[offset + 48] * 16777216 + data[offset + 49] * 65536 + data[offset + 50] * 256 + data[offset + 51],
            data[offset + 52] * 16777216 + data[offset + 53] * 65536 + data[offset + 54] * 256 + data[offset + 55],
            data[offset + 56] * 16777216 + data[offset + 57] * 65536 + data[offset + 58] * 256 + data[offset + 59],
            data[offset + 60] * 16777216 + data[offset + 61] * 65536 + data[offset + 62] * 256 + data[offset + 63]
        ]
        set sx_c_wb to []
        set sx_c_wi to 0
        while sx_c_wi < 16
            set sx_c_wb to push(sx_c_wb, lc_bits32(sx_c_w[sx_c_wi]))
            set sx_c_wi to sx_c_wi + 1
        end
        set sx_c_index to 16
        while sx_c_index < 64
            set sx_c_s0 to lc_small_sigma0(sx_c_wb[sx_c_index - 15])
            set sx_c_s1 to lc_small_sigma1(sx_c_wb[sx_c_index - 2])
            set sx_c_next to (sx_c_s1 + sx_c_w[sx_c_index - 7]) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_s0) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_w[sx_c_index - 16]) % 4294967296
            set sx_c_w to push(sx_c_w, sx_c_next)
            if sx_c_index < 62 then
                set sx_c_wb to push(sx_c_wb, lc_bits32(sx_c_next))
            end
            set sx_c_index to sx_c_index + 1
        end
        set sx_c_a to initial[0]
        set sx_c_b to initial[1]
        set sx_c_c to initial[2]
        set sx_c_d to initial[3]
        set sx_c_e to initial[4]
        set sx_c_f to initial[5]
        set sx_c_g to initial[6]
        set sx_c_h to initial[7]
        set sx_c_ab to lc_bits32(sx_c_a)
        set sx_c_bb to lc_bits32(sx_c_b)
        set sx_c_cb to lc_bits32(sx_c_c)
        set sx_c_eb to lc_bits32(sx_c_e)
        set sx_c_fb to lc_bits32(sx_c_f)
        set sx_c_gb to lc_bits32(sx_c_g)
        set sx_c_round to 0
        while sx_c_round < 64
            set sx_c_temp1 to (sx_c_h + lc_round_ch_bits(sx_c_eb, sx_c_fb, sx_c_gb)) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + _sx_k[sx_c_round]) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + sx_c_w[sx_c_round]) % 4294967296
            set sx_c_temp2 to lc_round_maj_bits(sx_c_ab, sx_c_bb, sx_c_cb)
            set sx_c_h to sx_c_g
            set sx_c_g to sx_c_f
            set sx_c_gb to sx_c_fb
            set sx_c_f to sx_c_e
            set sx_c_fb to sx_c_eb
            set sx_c_e to (sx_c_d + sx_c_temp1) % 4294967296
            set sx_c_eb to lc_bits32(sx_c_e)
            set sx_c_d to sx_c_c
            set sx_c_c to sx_c_b
            set sx_c_cb to sx_c_bb
            set sx_c_b to sx_c_a
            set sx_c_bb to sx_c_ab
            set sx_c_a to (sx_c_temp1 + sx_c_temp2) % 4294967296
            set sx_c_ab to lc_bits32(sx_c_a)
            set sx_c_round to sx_c_round + 1
        end
        set sx_c_hash to []
        set sx_c_hash to push(sx_c_hash, (initial[0] + sx_c_a) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[1] + sx_c_b) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[2] + sx_c_c) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[3] + sx_c_d) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[4] + sx_c_e) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[5] + sx_c_f) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[6] + sx_c_g) % 4294967296)
        set sx_c_hash to push(sx_c_hash, (initial[7] + sx_c_h) % 4294967296)
        give back sx_c_hash
    end
    to _sx_compress_at(initial, data, offset)
        _sx_hash_words_guard(initial, "compression hash")
        set sx_ca_data to _sx_bytes_list_guard(data, _sx_max_input_bytes, "compression data")
        if not _sx_is_finite_number(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset is not math.floor(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset < 0 or offset + 64 > length(sx_ca_data) then
            _sx_fail("compression offset must address a complete 64-byte block")
        end
        give back _sx_compress_at_core(initial, sx_ca_data, offset)
    end
    to _sx_state_guard(state)
        // Missing states fail closed instead of silently acting like an empty
        // stream; callers must create a state explicitly with sha256_init.
        if state is nothing then
            _sx_fail("state must be a record with hash, buffer, length, and work fields")
        end
        if not is_record(state) then
            _sx_fail("state must be a record with hash, buffer, length, and work fields")
        end
        if not ("hash" is in keys(state)) or not ("buffer" is in keys(state)) or not ("length" is in keys(state)) or not ("work" is in keys(state)) then
            _sx_fail("state is missing required fields")
        end
        if not is_list(state.hash) then
            _sx_fail("state hash must be a list of eight 32-bit words")
        end
        if length(state.hash) is not 8 then
            _sx_fail("state hash must be a list of eight 32-bit words")
        end
        set sx_sg_index to 0
        while sx_sg_index < 8
            set sx_sg_word to state.hash[sx_sg_index]
            if not _sx_is_finite_number(sx_sg_word) then
                _sx_fail("state hash must be a list of eight 32-bit words")
            end
            if sx_sg_word is not math.floor(sx_sg_word) then
                _sx_fail("state hash must be a list of eight 32-bit words")
            end
            if sx_sg_word < 0 or sx_sg_word > 4294967295 then
                _sx_fail("state hash must be a list of eight 32-bit words")
            end
            set sx_sg_index to sx_sg_index + 1
        end
        if not is_list(state.buffer) then
            _sx_fail("state buffer must be a list of bytes")
        end
        if length(state.buffer) >= 64 then
            _sx_fail("state buffer must be shorter than one SHA-256 block")
        end
        set sx_sg_buffer to []
        set sx_sg_index to 0
        while sx_sg_index < length(state.buffer)
            set sx_sg_byte to state.buffer[sx_sg_index]
            if not _sx_is_byte(sx_sg_byte) then
                _sx_fail("state buffer must be a list of bytes")
            end
            if sx_sg_byte is 0 then
                set sx_sg_byte to 0
            end
            set sx_sg_buffer to push(sx_sg_buffer, sx_sg_byte)
            set sx_sg_index to sx_sg_index + 1
        end
        if not _sx_is_finite_number(state.length) then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length is not math.floor(state.length) then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length < 0 then
            _sx_fail("state length must be a non-negative whole number")
        end
        if state.length > _sx_max_state_bytes then
            _sx_fail("state length must not exceed " + to_text(_sx_max_state_bytes) + " bytes")
        end
        if state.length % 64 is not length(state.buffer) then
            _sx_fail("state length is inconsistent with the buffered bytes")
        end
        // "work" is a required field (checked above), so its validation is
        // unconditional here.
        if not _sx_is_finite_number(state.work) then
            _sx_fail("state work must be a non-negative whole number of compression blocks")
        end
        if state.work is not math.floor(state.work) then
            _sx_fail("state work must be a non-negative whole number of compression blocks")
        end
        if state.work < 0 then
            _sx_fail("state work must be a non-negative whole number of compression blocks")
        end
        if state.work > _sx_max_work_blocks then
            _sx_fail("state work must not exceed " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        // The work counter is not caller-trusted bookkeeping: it must match the
        // number of full blocks implied by the processed byte length. A state
        // that claims fewer blocks than it processed (for example work=0 with a
        // large length) could otherwise reset the aggregate streaming budget.
        set sx_sg_expected_work to math.floor((state.length - length(state.buffer)) / 64)
        if state.work is not sx_sg_expected_work then
            _sx_fail("state work is inconsistent with the processed byte length")
        end
        // Work-zero states are plain records pinned to the SHA-256 IV so a
        // caller cannot select arbitrary chaining words. Once work > 0 the
        // opaque token in `auth` is resolved against the process-local
        // capability registry by _sx_state_resolve; cumulative transition
        // overhead is private registry state and never a caller-supplied field.
        if sx_sg_expected_work is 0 then
            set sx_sg_index to 0
            while sx_sg_index < 8
                if state.hash[sx_sg_index] is not _sx_h0[sx_sg_index] then
                    _sx_fail("state hash is inconsistent with the processed byte length")
                end
                set sx_sg_index to sx_sg_index + 1
            end
        end
        // Normalize negative zero on the public counters.
        set sx_sg_length to state.length
        if sx_sg_length is 0 then
            set sx_sg_length to 0
        end
        set sx_sg_work to state.work
        if sx_sg_work is 0 then
            set sx_sg_work to 0
        end
        // Validate the opaque state token's shape when present.
        if "auth" is in keys(state) then
            if not is_list(state.auth) then
                _sx_fail("state auth must be a list of bytes")
            end
            if length(state.auth) is not 32 then
                _sx_fail("state auth must be 32 bytes")
            end
            set sx_sg_index to 0
            while sx_sg_index < 32
                if not _sx_is_byte(state.auth[sx_sg_index]) then
                    _sx_fail("state auth must be a list of bytes")
                end
                set sx_sg_index to sx_sg_index + 1
            end
            // Work-zero states are plain IV-pinned records, never capability
            // handles. Rejecting `auth` here prevents a caller from supplying
            // a live registry token on a work-zero record and triggering the
            // capability-revocation path during update/final.
            if sx_sg_work <= 0 then
                _sx_fail("state auth must not be present on work-zero states")
            end
        end
        // Return a fresh, detached record instead of mutating the caller's
        // record: reusing the caller-owned hash/buffer lists after an
        // update/final must not be able to alter the validated state, and the
        // caller's record itself must stay untouched.
        if "auth" is in keys(state) then
            set sx_sg_auth to []
            set sx_sg_index to 0
            while sx_sg_index < length(state.auth)
                set sx_sg_auth_byte to state.auth[sx_sg_index]
                if sx_sg_auth_byte is 0 then
                    set sx_sg_auth_byte to 0
                end
                set sx_sg_auth to push(sx_sg_auth, sx_sg_auth_byte)
                set sx_sg_index to sx_sg_index + 1
            end
            give back {hash: chain([], state.hash), buffer: sx_sg_buffer, length: sx_sg_length, work: sx_sg_work, auth: sx_sg_auth}
        end
        give back {hash: chain([], state.hash), buffer: sx_sg_buffer, length: sx_sg_length, work: sx_sg_work}
    end
    to _sx_hash_bytes(hash)
        _sx_hash_words_guard(hash, "hash")
        give back chain(chain(chain(chain(chain(chain(chain(_sx_bytes32(hash[0]), _sx_bytes32(hash[1])), _sx_bytes32(hash[2])), _sx_bytes32(hash[3])), _sx_bytes32(hash[4])), _sx_bytes32(hash[5])), _sx_bytes32(hash[6])), _sx_bytes32(hash[7]))
    end
    to _sx_length_bytes(byte_length)
        if not _sx_is_finite_number(byte_length) then
            _sx_fail("state length is outside the supported SHA-256 range")
        end
        if byte_length is not math.floor(byte_length) then
            _sx_fail("state length is outside the supported SHA-256 range")
        end
        if byte_length < 0 or byte_length > _sx_max_state_bytes then
            _sx_fail("state length is outside the supported SHA-256 range")
        end
        if byte_length is 0 then
            set byte_length to 0
        end
        set sx_lb_bits to byte_length * 8
        set sx_lb_high to (sx_lb_bits - sx_lb_bits % 4294967296) / 4294967296
        set sx_lb_low to sx_lb_bits % 4294967296
        give back chain(_sx_bytes32(sx_lb_high), _sx_bytes32(sx_lb_low))
    end
    to _sx_host_digest_from_hex(hex_text)
        // Validate and decode the native hash output. Any malformed or failing
        // host result is normalized to a crypto_hkdf: error instead of leaking
        // an unprefixed runtime failure.
        if not is_text(hex_text) then
            _sx_fail("hash.sha256 returned non-text output")
        end
        if length(hex_text) is not 64 then
            _sx_fail("hash.sha256 returned a digest that is not 64 hex characters")
        end
        set sx_hdh_bytes to []
        set sx_hdh_ok to yes
        try
            set sx_hdh_bytes to hex.decode(hex_text)
        catch error of Runtime
            set sx_hdh_ok to no
        end
        if not sx_hdh_ok then
            _sx_fail("hash.sha256 returned malformed hex output")
        end
        if not is_list(sx_hdh_bytes) or length(sx_hdh_bytes) is not 32 then
            _sx_fail("hash.sha256 returned a digest that is not 32 bytes")
        end
        set sx_hdh_index to 0
        while sx_hdh_index < 32
            if not _sx_is_byte(sx_hdh_bytes[sx_hdh_index]) then
                _sx_fail("hash.sha256 returned a digest with invalid byte values")
            end
            set sx_hdh_index to sx_hdh_index + 1
        end
        give back sx_hdh_bytes
    end
    to _sx_local_sha256(message)
        // Self-contained local one-shot SHA-256 over a validated byte list.
        // Used for the import-time cross-check against the native primitive and
        // as an independent oracle in tests.
        set sx_ls_message to _sx_bytes_list_guard(message, _sx_max_input_bytes, "local message")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(sx_ls_message)), "local SHA-256")
        set sx_ls_tail to chain([], sx_ls_message)
        set sx_ls_tail to push(sx_ls_tail, 128)
        while (length(sx_ls_tail) + 8) % 64 is not 0
            set sx_ls_tail to push(sx_ls_tail, 0)
        end
        set sx_ls_tail to chain(sx_ls_tail, _sx_length_bytes(length(sx_ls_message)))
        set sx_ls_hash to chain([], _sx_h0)
        set sx_ls_offset to 0
        while sx_ls_offset < length(sx_ls_tail)
            set sx_ls_hash to _sx_compress_at_core(sx_ls_hash, sx_ls_tail, sx_ls_offset)
            set sx_ls_offset to sx_ls_offset + 64
        end
        give back _sx_hash_bytes(sx_ls_hash)
    end
    to _sx_sha256_bytes(data)
        // Public one-shot digest path. The host binding is the only bulk
        // primitive that fits the interpreter step budget; its work is charged
        // exactly, and there is no per-call probe or revalidation hash.
        give back _sx_host_sha256(data)
    end
    to _sx_pattern_bytes(count)
        // Deterministic test-pattern bytes (i % 251) built by chaining a
        // 251-byte unit so large self-check probes avoid tens of thousands of
        // interpreted push operations.
        if not _sx_is_finite_number(count) or count < 0 or count is not math.floor(count) then
            _sx_fail("pattern length must be a non-negative whole number")
        end
        if count > _sx_max_input_bytes then
            _sx_fail("pattern length must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        set sx_pb_unit to []
        set sx_pb_i to 0
        while sx_pb_i < 251
            set sx_pb_unit to push(sx_pb_unit, sx_pb_i)
            set sx_pb_i to sx_pb_i + 1
        end
        set sx_pb_out to []
        while length(sx_pb_out) + 251 <= count
            set sx_pb_out to chain(sx_pb_out, sx_pb_unit)
        end
        set sx_pb_i to 0
        while length(sx_pb_out) < count
            set sx_pb_out to push(sx_pb_out, sx_pb_i)
            set sx_pb_i to sx_pb_i + 1
        end
        give back sx_pb_out
    end
    to _sx_uuid_v4_bytes(value)
        // Strictly validate a textual UUIDv4 (hyphen positions, hex digits,
        // RFC 4122 version nibble 4, and variant bits 10xx) and decode only
        // its 128 bits. Returns nothing for any malformed or runtime-failing
        // host value so the token source can retry/fail closed with a
        // crypto_hkdf: error instead of leaking unprefixed host failures.
        if not is_text(value) then
            give back nothing
        end
        if length(value) is not 36 then
            give back nothing
        end
        set sx_u4_hex to ""
        set sx_u4_i to 0
        set sx_u4_ok to yes
        try
            while sx_u4_i < 36
                if sx_u4_ok is yes then
                    set sx_u4_ch to text.slice(value, sx_u4_i, 1)
                    if sx_u4_i is 8 or sx_u4_i is 13 or sx_u4_i is 18 or sx_u4_i is 23 then
                        if sx_u4_ch is not "-" then
                            set sx_u4_ok to no
                        end
                    else
                        set sx_u4_ch to text.lowercase(sx_u4_ch)
                        if not contains("0123456789abcdef", sx_u4_ch) then
                            set sx_u4_ok to no
                        end
                        if sx_u4_i is 14 and sx_u4_ch is not "4" then
                            set sx_u4_ok to no
                        end
                        if sx_u4_i is 19 and not contains("89ab", sx_u4_ch) then
                            set sx_u4_ok to no
                        end
                        if sx_u4_ok is yes then
                            set sx_u4_hex to sx_u4_hex + sx_u4_ch
                        end
                    end
                end
                set sx_u4_i to sx_u4_i + 1
            end
        catch error of Runtime
            set sx_u4_ok to no
        end
        if sx_u4_ok is not yes then
            give back nothing
        end
        if length(sx_u4_hex) is not 32 then
            give back nothing
        end
        set sx_u4_bytes to nothing
        try
            set sx_u4_bytes to hex.decode(sx_u4_hex)
        catch error of Runtime
            set sx_u4_bytes to nothing
        end
        if not is_list(sx_u4_bytes) or length(sx_u4_bytes) is not 16 then
            give back nothing
        end
        set sx_u4_i to 0
        while sx_u4_i < 16
            if not _sx_is_byte(sx_u4_bytes[sx_u4_i]) then
                give back nothing
            end
            set sx_u4_i to sx_u4_i + 1
        end
        give back sx_u4_bytes
    end
    to _sx_host_self_check()
        // Cross-check the native primitive against the local core at the
        // classic padding boundaries and against pinned independent reference
        // digests covering every residue class modulo 64 (lengths 0..129),
        // higher block boundaries, and the maximum reachable sizes. The guard
        // is idempotent and sets its completion flag only after every probe
        // succeeds; concurrent first callers both run complete probes or fail
        // closed without observing a partially initialized flag.
        if _sx_selfcheck_done is yes then
            give back yes
        end
        set sx_hsc_local_sizes to [0, 1, 55, 56, 63, 64, 119, 120]
        set sx_hsc_index to 0
        while sx_hsc_index < length(sx_hsc_local_sizes)
            set sx_hsc_size to sx_hsc_local_sizes[sx_hsc_index]
            set sx_hsc_probe to _sx_pattern_bytes(sx_hsc_size)
            set sx_hsc_hex to nothing
            set sx_hsc_ok to yes
            try
                set sx_hsc_hex to hash.sha256(sx_hsc_probe)
            catch error of Runtime
                set sx_hsc_ok to no
            end
            if not sx_hsc_ok then
                _sx_fail("hash.sha256 failed")
            end
            set sx_hsc_host to _sx_host_digest_from_hex(sx_hsc_hex)
            set sx_hsc_local to _sx_local_sha256(sx_hsc_probe)
            if sx_hsc_host is not sx_hsc_local then
                _sx_fail("hash.sha256 failed the local SHA-256 cross-check at length " + to_text(sx_hsc_size))
            end
            set sx_hsc_index to sx_hsc_index + 1
        end
        set sx_hsc_sizes to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 191, 192, 255, 256, 1023, 1024, 65394, 65527]
        set sx_hsc_expected_hex to [
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
            "6e340b9cffb37a989ca544e6bb780a2c78901d3fb33738768511a30617afa01d",
            "b413f47d13ee2fe6c845b2ee141af81de858df4ec549a58b7970bb96645bc8d2",
            "ae4b3280e56e2faf83f414a6e3dabe9d5fbe18976544c05fed121accb85b53fc",
            "054edec1d0211f624fed0cbca9d4f9400b0e491c43742af2c5b0abebf0c990d8",
            "08bb5e5d6eaac1049ede0893d30ed022b1a4d9b5b48db414871f51c9cb35283d",
            "17e88db187afd62c16e5debf3e6527cd006bc012bc90b51a810cd80c2d511f43",
            "57355ac3303c148f11aef7cb179456b9232cde33a818dfda2c2fcb9325749a6b",
            "8a851ff82ee7048ad09ec3847f1ddf44944104d2cbd17ef4e3db22c6785a0d45",
            "f8348e0b1df00833cbbbd08f07abdecc10c0efb78829d7828c62a7f36d0cc549",
            "1f825aa2f0020ef7cf91dfa30da4668d791c5d4824fc8e41354b89ec05795ab3",
            "78a6273103d17c39a0b6126e226cec70e33337f4bc6a38067401b54a33e78ead",
            "fff3a9bcdd37363d703c1c4f9512533686157868f0d4f16a0f02d0f1da24f9a2",
            "86eba947d50c2c01570fe1bb5ca552958dabbdbb59b0657f0f26e21ff011e5c7",
            "ab107f1bd632d3c3f5c724a99d024f7faa033f33c07696384b604bfe78ac352d",
            "7071fc3188fde7e7e500d4768f1784bede1a22e991648dcab9dc3219acff1d4c",
            "be45cb2605bf36bebde684841a28f0fd43c69850a3dce5fedba69928ee3a8991",
            "3e5718fea51a8f3f5baca61c77afab473c1810f8b9db330273b4011ce92c787e",
            "7a096cc12702bcfa647ee070d4f3ba4c2d1d715b484b55b825d0edba6545803b",
            "5f9a753613d87b8a17302373c4aee56faa310d3b24b6ae1862d673aa22e1790f",
            "e7aebf577f60412f0312d442c70a1fa6148c090bf5bab404caec29482ae779e8",
            "75aee9dcc9fbe7ddc9394f5bc5d38d9f5ad361f0520f7ceab59616e38f5950b5",
            "22cb4df00cddd6067ad5cfa2bba9857f21a06843e1a6e39ad1a68cb9a45ab8b7",
            "f6a954a68555187d88cd9a026940d15ab2a7e24c7517d21ceeb028e93c96f318",
            "1d64add2a6388367c9bc2d1f1b384b069a6ef382cdaaa89771dd103e28613a25",
            "b729ce724d9a48d3884dbfcbee1d3793d922b29fa9d639e7290af4978263772b",
            "b858da80d8a57dc546905fd147612ebddd3c9188620405d058f9ee5ab1e6bc52",
            "d78750726155a89c9131d0ecf2704b973b8710865bf9e831845de4f2dcbc19da",
            "dc27f8e8ee2d08a2bccbb2dbd6c8e07ffba194101fc3458c34ded55f72c0971a",
            "d09bea65dff48928a14b79741de3274b646f55ac898b71a66fa3eae2d9facd77",
            "f2192584b67da35dfc26f743e5f53bb0376046f899dc6dabd5e7b541ae86c32f",
            "4f23c2ca8c5c962e50cd31e221bfb6d0adca19111dca8e0c62598ff146dd19c4",
            "630dcd2966c4336691125448bbb25b4ff412a49c732db2c8abc1b8581bd710dd",
            "5d8fcfefa9aeeb711fb8ed1e4b7d5c8a9bafa46e8e76e68aa18adce5a10df6ab",
            "14cdbf171499f86bd18b262243d669067efbdbb5431a48289cf02f2b5448b3d4",
            "f12dd12340cb84e4d0d9958d62be7c59bb8f7243a7420fd043177ac542a26aaa",
            "5d7e2d9b1dcbc85e7c890036a2cf2f9fe7b66554f2df08cec6aa9c0a25c99c21",
            "f4d285f47a1e4959a445ea6528e5df3efab041fa15aad94db1e2600b3f395518",
            "a2fd0e15d72c9d18f383e40016f9ddc706673c54252084285aaa47a812552577",
            "4aba23aea5e2a91b7807cf3026cdd10a1c38533ce55332683d4ccb88456e0703",
            "5faa4eec3611556812c2d74b437c8c49add3f910f10063d801441f7d75cd5e3b",
            "753629a6117f5a25d338dff10f4dd3d07e63eecc2eaf8eabe773f6399706fe67",
            "40a1ed73b46030c8d7e88682078c5ab1ae5a2e524e066e8c8743c484de0e21e5",
            "c033843682818c475e187d260d5e2edf0469862dfa3bb0c116f6816a29edbf60",
            "17619ec4250ef65f083e2314ef30af796b6f1198d0fddfbb0f272930bf9bb991",
            "a8e960c769a9508d098451e3d74dd5a2ac6c861eb0341ae94e9fc273597278c9",
            "8ebfeb2e3a159e9f39ad7cc040e6678dade70d4f59a67d529fa76af301ab2946",
            "ef8a7781a95c32fa02ebf511eda3dc6e273be59cb0f9e20a4f84d54f41427791",
            "4dbdc2b2b62cb00749785bc84202236dbc3777d74660611b8e58812f0cfde6c3",
            "7509fe148e2c426ed16c990f22fe8116905c82c561756e723f63223ace0e147e",
            "a622e13829e488422ee72a5fc92cb11d25c3d0f185a1384b8138df5074c983bf",
            "3309847cee454b4f99dcfe8fdc5511a7ba168ce0b6e5684ef73f9030d009b8b5",
            "c4c6540a15fc140a784056fe6d9e13566fb614ecb2d9ac0331e264c386442acd",
            "90962cc12ae9cdae32d7c33c4b93194b11fac835942ee41b98770c6141c66795",
            "675f28acc0b90a72d1c3a570fe83ac565555db358cf01826dc8eefb2bf7ca0f3",
            "463eb28e72f82e0a96c0a4cc53690c571281131f672aa229e0d45ae59b598b59",
            "da2ae4d6b36748f2a318f23e7ab1dfdf45acdc9d049bd80e59de82a60895f562",
            "2fe741af801cc238602ac0ec6a7b0c3a8a87c7fc7d7f02a3fe03d1c12eac4d8f",
            "e03b18640c635b338a92b82cce4ff072f9f1aba9ac5261ee1340f592f35c0499",
            "bd2de8f5dd15c73f68dfd26a614080c2e323b2b51b1b5ed9d7933e535d223bda",
            "0ddde28e40838ef6f9853e887f597d6adb5f40eb35d5763c52e1e64d8ba3bfff",
            "4b5c2783c91ceccb7c839213bcbb6a902d7fe8c2ec866877a51f433ea17f3e85",
            "c89da82cbcd76ddf220e4e9091019b9866ffda72bee30de1effe6c99701a2221",
            "29af2686fd53374a36b0846694cc342177e428d1647515f078784d69cdb9e488",
            "fdeab9acf3710362bd2658cdc9a29e8f9c757fcf9811603a8c447cd1d9151108",
            "4bfd2c8b6f1eec7a2afeb48b934ee4b2694182027e6d0fc075074f2fabb31781",
            "b6dfd259f6e0d07deb658a88148f8253f9bbbb74ddd6db3edbe159a56bc35073",
            "8fa5913b62847d42bb4b464e00a72c612d2ab0df2af0b9a96af8d323fa509077",
            "7ded979c0153ebb9ef28a15a314d0b27b41c4f8eed700b54974b48eb3ecaf91c",
            "1cf3aa651dcf35dbfe296e770ad7ebc4e00bcccd0224db296183dc952d0008c9",
            "5767d69a906d4860db9079eb7e90ab4a543e5cb032fce846554aef6ceb600e1d",
            "8189e3d54767d51e8d1942659a9e2905f9ec3ae72860c16a66e75b8cc9bd2087",
            "107de2bc788e11029f7851f8e1b0b5afb4e34379c709fc840689ebd3d1f51b5b",
            "169f6f093a9be82febe1a6a4471425697ec25d5040b472c5b1822aeea2625988",
            "2087ebd358ae3ea2a092fc19c2dfee57c5f0860296bc7b057c14e1227c5cb9d1",
            "182ab56f7739e43cee0b9ba1e92c4b2a81b088705516a5243910159744f21be9",
            "081f6c68899a48a1be455a55416104921d2fe4bdae696f4b72f9d9626a47915e",
            "5ce02376cc256861b78f87e34783814ba1aec6d09ab500d579ed8ee95c8afcc8",
            "b93e407404e3e95f20fd647365e0e7f46afabe9af1ff083af996135e00d54009",
            "e81fa832b37be8ed8f79da29987aa4d61310dcb14b2859dedf8fb1daa2541fd3",
            "c56705fea5b110b8dc63688533ced21167e628017387c885423b835a55edd5ef",
            "c2226285d08a245a17058ed2d24ad095b714f608ae364fddf119e0a7df890540",
            "f9c270da8793221a6809ac685fdd4f5387e0fe1ee6aaf01c74f1e0a719621614",
            "e69befd6ef7f685c36e343ac1702d87ad6a0e4ac8c0d5c521d04aad4ef0b7458",
            "4e3033562ad74a7d43eb5ff5fc2382622c6307cb10e245ad62da77c4c63cb178",
            "2ea17629472564a59e5eb845a2cdd04f442df2ff26bcc866e400f77158d612a1",
            "b90223df74dd49a8a1461f340f2d7a90f96903ccbb5bc3c74ea3658fc8948b20",
            "e0209f42b927ec9c0f6d6a76007ed540e9bdd6e427b3368a1ea6c5e7565972dd",
            "10d9bd424114319c0999adf6288f74060cd8918ef1228827a6269b2bf0f0880c",
            "7d1978a65ac94dbbcdc62e3d81850299fe157dd9b7bd9e01b170156210d2815a",
            "e052dff9e1c94aaa49556f86fad55029a4875839fda57f5005f4c4403876b256",
            "58d29459b2130a2e151252d408b95e6dac424c564062eb911cc76440cb926ca0",
            "4e4530c392316f598e1bd07f32166380a8f712a33a48e9eb4247131ec5dc05d3",
            "a09c9d3e42342c7dea44edb4aeb48cf6727cacd8032a12cf77a25829fc249d32",
            "eb978d0f1ac03ce5c3510b5f4a16073a7a2bdc15c4ab7777dcf01030cc316667",
            "7d1905a3ace827ea1ac51c4fa08c281ed3be87e7f4e928d696bfde35c8f2dc0f",
            "08359b108fa567f5dcf319fa3434da6abbc1d595f426372666447f09cc5a87dc",
            "a7b3830ffab0f2bbabbef6df0b169a7917008bf238880bbf8c20b8e000077312",
            "b4f5d9b1555994c5ebaebd82918d560a3bf82962a171a1614e7551939e943366",
            "014ecaea1b378900f1212898c6ddb01565d81af1d0ef78df5e28d46e9caf7cfc",
            "bce0aff19cf5aa6a7469a30d61d04e4376e4bbf6381052ee9e7f33925c954d52",
            "4565d7b898ccea3139ad260f9273115f806b30079d7683218c4e3ecd43af3b33",
            "ddadeb660fe8902c9fb2db9b6cf237c9ce5b31753398085c4367eb5910b9cc13",
            "c15a8928131f6687dd10f3c115ddf8d7c8f2df7e18d12c08c4fd16f666ce60ba",
            "ae8e3d799b1353a39815f90eceebefa265cc448fe39faf2008cb20784cb2df9f",
            "98545371a3d9981abe5ab4a32a1d7b2fadd9801d89da52a94a4f78a42740d21c",
            "6323dce2f8b3a04dcea8d205602348c40403cb200c677eb1a1c0fe37edb6eb2f",
            "8150f7c5da910d709ff02ddf85dd293c6a2672633de8cda30f2e0aa58b14b0c4",
            "44d21db70716bd7644cb0d819fa6791805ebc526ea32996a60e41dc753fcfafc",
            "b9b7c375cca45db19466ebd0fe7c9e147948cc42c1c90f0579728cfb2651956d",
            "a47a551b01e55aaaa015531a4fa26a666f1ebd4ba4573898de712b8b5e0ca7e9",
            "60780e9451bdc43cf4530ffc95cbb0c4eb24dae2c39f55f334d679e076c08065",
            "09373f127d34e61dbbaa8bc4499c87074f2ddb10e1b465f506d7d70a15011979",
            "13aaa9b5fb739cdb0e2af99d9ac0a409390adc4d1cb9b41f1ef94f8552060e92",
            "5b0a32f1219524f5d72b00ba1a1b1c09a05ff10c83bb7a86042e42988f2afc06",
            "32796a0a246ea67eb785eda2e045192b9d6e40b9fe2047b21ef0cee929039651",
            "da9ab8930992a9f65eccec4c310882cab428a708e6c899181046a8c73af00855",
            "9c94557382c966753c8cab0957eaedbe1d737b5fcb35c56c220ddd36f8a2d351",
            "d32ab00929cb935b79d44e74c5a745db460ff794dea3b79be40c1cc5cf5388ef",
            "da18797ed7c3a777f0847f429724a2d8cd5138e6ed2895c3fa1a6d39d18f7ec6",
            "f52b23db1fbb6ded89ef42a23ce0c8922c45f25c50b568a93bf1c075420bbb7c",
            "335a461692b30bba1d647cc71604e88e676c90e4c22455d0b8c83f4bd7c8ac9b",
            "3d08c4d7bdda7ec922b0741df357de46e7bd102f9ab7a5c67624ab58da6d9d75",
            "cc63be92e3a900cd067da89473b61b40579b54ef54f8305c2ffcc893743792e9",
            "865447fc4fae01471f2fc973bfb448de00217521ef02e3214d5177ea89c3ef31",
            "3daa582f9563601e290f3cd6d304bff7e25a9ee42a34ffbac5cf2bf40134e0d4",
            "5dda7cb7c2282a55676f8ad5c448092f4a9ebd65338b07ed224fcd7b6c73f5ef",
            "92ca0fa6651ee2f97b884b7246a562fa71250fedefe5ebf270d31c546bfea976",
            "471fb943aa23c511f6f72f8d1652d9c880cfa392ad80503120547703e56a2be5",
            "5099c6a56203f9687f7d33f4bfdf576d31dc91f6b695ecea38b2770c87631135",
            "d280f473c251cb75c91880ea0eca2a2f1cda3152bef54a38c4a3aedad615c819",
            "8b4a544837a1a0280fa8a7c82865c27a1064b3cc6281fda0753566b9bb104a87",
            "857df204175f077a9986709897f00ee0bcc0449585248e4b42498337e9329999",
            "5bc31b283cef0072274e97d74916552954c935794536cab632641e5ea071379d",
            "1c5e88a585b61754df6137d66632a7348557a88358afc401b0a0a4fc427104a9",
            "2bce1ba628720664be4b9fdd77aae0678e5f0f3f02fc6ff641ec879094f6a404",
            "732bdb923d711279b55710e7ff277aa8ff70e9c0fce96ac56bd87688a6e9317f",
            "9731426a5d7bd50924c814594ff4423c00c7fca9dac6513f713bfaa97669ca4a"
        ]
        set sx_hsc_index to 0
        while sx_hsc_index < length(sx_hsc_sizes)
            set sx_hsc_size to sx_hsc_sizes[sx_hsc_index]
            set sx_hsc_probe to _sx_pattern_bytes(sx_hsc_size)
            set sx_hsc_hex to nothing
            set sx_hsc_ok to yes
            try
                set sx_hsc_hex to hash.sha256(sx_hsc_probe)
            catch error of Runtime
                set sx_hsc_ok to no
            end
            if not sx_hsc_ok then
                _sx_fail("hash.sha256 failed")
            end
            set sx_hsc_host to _sx_host_digest_from_hex(sx_hsc_hex)
            set sx_hsc_expected to _sx_host_digest_from_hex(sx_hsc_expected_hex[sx_hsc_index])
            if sx_hsc_host is not sx_hsc_expected then
                _sx_fail("hash.sha256 failed the pinned SHA-256 cross-check at length " + to_text(sx_hsc_size))
            end
            set sx_hsc_index to sx_hsc_index + 1
        end
        // Generate per-process secret random challenge probes and pin their
        // independent local digests. Fresh UUIDv4 bytes make the probes
        // unpredictable to a binding altered after import.
        set sx_hsc_probe_inputs to []
        set sx_hsc_probe_digests to []
        set sx_hsc_probe_index to 0
        while sx_hsc_probe_index < 4
            set sx_hsc_probe_ok to yes
            set sx_hsc_probe_u1 to nothing
            set sx_hsc_probe_u2 to nothing
            try
                set sx_hsc_probe_u1 to uuid.generate()
                set sx_hsc_probe_u2 to uuid.generate()
            catch error of Runtime
                set sx_hsc_probe_ok to no
            end
            if not sx_hsc_probe_ok then
                _sx_fail("uuid.generate failed during SHA-256 host self-check")
            end
            set sx_hsc_probe_b1 to _sx_uuid_v4_bytes(sx_hsc_probe_u1)
            set sx_hsc_probe_b2 to _sx_uuid_v4_bytes(sx_hsc_probe_u2)
            if sx_hsc_probe_b1 is nothing or sx_hsc_probe_b2 is nothing or sx_hsc_probe_b1 is sx_hsc_probe_b2 then
                _sx_fail("uuid.generate returned malformed or repeated UUIDv4 values during SHA-256 host self-check")
            end
            set sx_hsc_probe_list to []
            set sx_hsc_probe_len to 1 + (sx_hsc_probe_b2[0] % 48)
            set sx_hsc_probe_i to 0
            while sx_hsc_probe_i < sx_hsc_probe_len
                set sx_hsc_probe_j to sx_hsc_probe_i % 16
                set sx_hsc_probe_val to (sx_hsc_probe_b1[sx_hsc_probe_j] + sx_hsc_probe_b2[(sx_hsc_probe_j + 5) % 16] + sx_hsc_probe_i) % 256
                set sx_hsc_probe_list to push(sx_hsc_probe_list, sx_hsc_probe_val)
                set sx_hsc_probe_i to sx_hsc_probe_i + 1
            end
            set sx_hsc_probe_inputs to push(sx_hsc_probe_inputs, sx_hsc_probe_list)
            set sx_hsc_probe_digests to push(sx_hsc_probe_digests, _sx_local_sha256(sx_hsc_probe_list))
            set sx_hsc_probe_index to sx_hsc_probe_index + 1
        end
        set _sx_host_probe_inputs to sx_hsc_probe_inputs
        set _sx_host_probe_digests to sx_hsc_probe_digests
        // Secret per-process selector state for randomized probe choice; a
        // cheap 16-bit LCG avoids host-call overhead on every digest.
        set sx_hsc_seed_u1 to nothing
        set sx_hsc_seed_u2 to nothing
        set sx_hsc_seed_ok to yes
        try
            set sx_hsc_seed_u1 to uuid.generate()
            set sx_hsc_seed_u2 to uuid.generate()
        catch error of Runtime
            set sx_hsc_seed_ok to no
        end
        if not sx_hsc_seed_ok then
            _sx_fail("uuid.generate failed during SHA-256 host self-check")
        end
        set sx_hsc_seed_b1 to _sx_uuid_v4_bytes(sx_hsc_seed_u1)
        set sx_hsc_seed_b2 to _sx_uuid_v4_bytes(sx_hsc_seed_u2)
        if sx_hsc_seed_b1 is nothing or sx_hsc_seed_b2 is nothing then
            _sx_fail("uuid.generate returned malformed UUIDv4 values during SHA-256 host self-check")
        end
        set _sx_host_probe_state to (sx_hsc_seed_b1[0] * 256 + sx_hsc_seed_b1[1] + sx_hsc_seed_b2[0] * 17) % 65536
        if _sx_host_probe_state is 0 then
            set _sx_host_probe_state to 1
        end
        set _sx_selfcheck_done to yes
        give back yes
    end
    to _sx_host_live_probe_check()
        // Randomized live challenge drawn from the per-process secret probe
        // set built during self-check. A binding altered after import cannot
        // precompute a public probe tail, and each call chooses a fresh probe
        // using explicitly imported uuid material. The expected digest was
        // pinned once by the independent local SHA-256 core.
        if length(_sx_host_probe_inputs) is 0 or length(_sx_host_probe_digests) is not length(_sx_host_probe_inputs) then
            _sx_fail("hash.sha256 host probe set is not initialized")
        end
        // Advance the secret per-process selector cheaply. The probe set was
        // generated from fresh UUIDv4 entropy during self-check; a binding
        // altered after import cannot know which prepared digest applies.
        set _sx_host_probe_state to (_sx_host_probe_state * 25173 + 13849) % 65536
        set sx_hlp_index to _sx_host_probe_state % length(_sx_host_probe_inputs)
        set sx_hlp_probe to _sx_host_probe_inputs[sx_hlp_index]
        set sx_hlp_hex to nothing
        set sx_hlp_ok to yes
        try
            set sx_hlp_hex to hash.sha256(sx_hlp_probe)
        catch error of Runtime
            set sx_hlp_ok to no
        end
        if not sx_hlp_ok then
            _sx_fail("hash.sha256 failed")
        end
        set sx_hlp_host to _sx_host_digest_from_hex(sx_hlp_hex)
        if sx_hlp_host is not _sx_host_probe_digests[sx_hlp_index] then
            _sx_fail("hash.sha256 failed the randomized local cross-check")
        end
        give back yes
    end
    to _sx_host_sha256(data)
        // Validated single entry point to the runtime's native `hash.sha256`
        // binding. The complete byte list is checked before the primitive sees
        // it, the exact compression-block cost is charged, output shape is
        // validated on every call, and a binding altered after import is
        // contained by a fresh randomized challenge from the per-process
        // secret probe set before the actual digest is accepted. A bounded
        // periodic audit additionally recomputes short actual inputs with the
        // independent local core (and always audits one-block inputs every
        // 32 calls; empty inputs are always cross-checked). `hash` and `uuid`
        // are explicitly imported module bindings, so caller-scope variables
        // named `hash` or `uuid` cannot shadow or replace them.
        set sx_hs_data to _sx_bytes_list_guard(data, _sx_max_input_bytes, "hash input")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(sx_hs_data)), "SHA-256")
        if _sx_selfcheck_done is not yes then
            _sx_host_self_check()
        end
        _sx_host_live_probe_check()
        set sx_hs_hex to nothing
        set sx_hs_ok to yes
        try
            set sx_hs_hex to hash.sha256(sx_hs_data)
        catch error of Runtime
            set sx_hs_ok to no
        end
        if not sx_hs_ok then
            _sx_fail("hash.sha256 failed")
        end
        set sx_hs_digest to _sx_host_digest_from_hex(sx_hs_hex)
        set _sx_host_call_count to _sx_host_call_count + 1
        set sx_hs_audit to no
        if length(sx_hs_data) is 0 then
            set sx_hs_audit to yes
        end
        if _sx_host_call_count % _sx_host_audit_interval is 0 then
            if length(sx_hs_data) <= _sx_host_audit_max_bytes then
                set sx_hs_audit to yes
            end
        end
        if sx_hs_audit then
            set sx_hs_local to _sx_local_sha256(sx_hs_data)
            if sx_hs_digest is not sx_hs_local then
                _sx_fail("hash.sha256 failed the local differential cross-check")
            end
            give back sx_hs_local
        end
        give back sx_hs_digest
    end
    to _sx_state_transition_work_blocks(buffer_length)
        // Accountable overhead charged for each non-empty state transition so
        // repeated tiny updates cannot mint/register an unbounded number of
        // state capabilities outside the aggregate compression-block budget.
        // The cost is one block per transition and is persisted privately in
        // the registry entry for the resulting capability.
        if not _sx_is_finite_number(buffer_length) or buffer_length < 0 or buffer_length is not math.floor(buffer_length) then
            _sx_fail("state transition buffer length must be a non-negative whole number")
        end
        if buffer_length > 63 then
            _sx_fail("state transition buffer must be shorter than one SHA-256 block")
        end
        give back 1
    end
    to _sx_state_new_token()
        // Mint a 32-byte capability token from two validated, distinct OS
        // UUIDv4 values obtained through the explicitly imported runtime uuid
        // module (244 random bits). Reject non-v4 / malformed values and
        // identical pairs, retry briefly, and fail closed with a prefixed
        // crypto_hkdf: error if the host source fails, is shadowed by caller
        // scope (ignored thanks to the explicit import), or repeats. No helper
        // exposes the registry or accepts a caller-supplied state tuple for
        // registration.
        set sx_snt_attempt to 0
        while sx_snt_attempt < 4
            set sx_snt_u1 to nothing
            set sx_snt_u2 to nothing
            set sx_snt_b1 to nothing
            set sx_snt_b2 to nothing
            set sx_snt_ok to yes
            try
                set sx_snt_u1 to uuid.generate()
                set sx_snt_u2 to uuid.generate()
                set sx_snt_b1 to _sx_uuid_v4_bytes(sx_snt_u1)
                set sx_snt_b2 to _sx_uuid_v4_bytes(sx_snt_u2)
            catch error of Runtime
                set sx_snt_ok to no
            end
            if sx_snt_ok then
                if sx_snt_b1 is not nothing and sx_snt_b2 is not nothing then
                    if sx_snt_b1 is not sx_snt_b2 then
                        set sx_snt_token to chain(sx_snt_b1, sx_snt_b2)
                        if is_list(sx_snt_token) and length(sx_snt_token) is 32 then
                            set sx_snt_key to nothing
                            set sx_snt_key_ok to yes
                            try
                                set sx_snt_key to hex.encode(sx_snt_token)
                            catch error of Runtime
                                set sx_snt_key_ok to no
                            end
                            if sx_snt_key_ok then
                                if collections.get(_sx_state_registry, sx_snt_key).value is nothing then
                                    give back sx_snt_token
                                end
                            end
                        end
                    end
                end
            end
            set sx_snt_attempt to sx_snt_attempt + 1
        end
        _sx_fail("state token source failed to provide a fresh 32-byte UUIDv4 token")
    end
    to _sx_state_resolve(state)
        // Resolve a guarded state against the process-local capability
        // registry. Work-zero states are plain IV-pinned records; work>0
        // states must present an issued token whose registered tuple (hash,
        // buffer, length, work) matches every public field exactly. The
        // authoritative cumulative transition overhead comes only from the
        // registry entry and is never read from caller-controlled fields.
        // Arbitrary caller-built states and transplanted tokens are rejected
        // before any input conversion or hashing.
        set sx_sr_state to _sx_state_guard(state)
        if sx_sr_state.work <= 0 then
            give back {state: sx_sr_state, overhead: 0}
        end
        if not ("auth" is in keys(sx_sr_state)) then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        set sx_sr_key to hex.encode(sx_sr_state.auth)
        set sx_sr_entry to collections.get(_sx_state_registry, sx_sr_key).value
        if sx_sr_entry is nothing then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        if sx_sr_state.length - sx_sr_entry.length is not 0 then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        if sx_sr_state.work - sx_sr_entry.work is not 0 then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        if length(sx_sr_state.buffer) is not length(sx_sr_entry.buffer) then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        set sx_sr_i to 0
        while sx_sr_i < length(sx_sr_state.buffer)
            if sx_sr_state.buffer[sx_sr_i] - sx_sr_entry.buffer[sx_sr_i] is not 0 then
                _sx_fail("state hash is inconsistent with the processed byte length")
            end
            set sx_sr_i to sx_sr_i + 1
        end
        set sx_sr_i to 0
        while sx_sr_i < 8
            if sx_sr_state.hash[sx_sr_i] - sx_sr_entry.hash[sx_sr_i] is not 0 then
                _sx_fail("state hash is inconsistent with the processed byte length")
            end
            set sx_sr_i to sx_sr_i + 1
        end
        if not _sx_is_finite_number(sx_sr_entry.overhead) or sx_sr_entry.overhead < 0 then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        give back {state: sx_sr_state, overhead: sx_sr_entry.overhead}
    end
    to _sx_process_blocks(hash, data)
        _sx_hash_words_guard(hash, "block hash")
        if not is_list(data) then
            _sx_fail("block data must be a list of bytes")
        end
        if length(data) > _sx_max_input_bytes then
            _sx_fail("block data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(math.floor(length(data) / 64), "SHA-256 block processing")
        set sx_pb_data to _sx_bytes_list_guard(data, _sx_max_input_bytes, "block data")
        // Always start from a fresh list so a zero-block call cannot return a
        // state whose hash aliases the caller's (possibly reusable) input.
        set sx_pb_hash to chain([], hash)
        set sx_pb_offset to 0
        while sx_pb_offset + 64 <= length(sx_pb_data)
            set sx_pb_hash to _sx_compress_at_core(sx_pb_hash, sx_pb_data, sx_pb_offset)
            set sx_pb_offset to sx_pb_offset + 64
        end
        give back {hash: sx_pb_hash, consumed: sx_pb_offset}
    end
    to _sx_digest_continue(initial_hash, message)
        _sx_hash_words_guard(initial_hash, "continuation hash")
        if not is_list(message) then
            _sx_fail("continuation message must be a list of bytes")
        end
        if length(message) > _sx_max_input_bytes then
            _sx_fail("continuation message must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_sx_blocks_for_bytes(64 + length(message)), "SHA-256 continuation")
        set sx_dc_message to _sx_bytes_list_guard(message, _sx_max_input_bytes, "continuation message")
        set sx_dc_hash to initial_hash
        set sx_dc_offset to 0
        set sx_dc_len to length(sx_dc_message)
        while sx_dc_offset + 64 <= sx_dc_len
            set sx_dc_hash to _sx_compress_at_core(sx_dc_hash, sx_dc_message, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        set sx_dc_rem to sx_dc_len - sx_dc_offset
        if sx_dc_offset is 0 then
            set sx_dc_tail to chain([], sx_dc_message)
        else
            set sx_dc_tail to []
            while sx_dc_offset < sx_dc_len
                set sx_dc_tail to push(sx_dc_tail, sx_dc_message[sx_dc_offset])
                set sx_dc_offset to sx_dc_offset + 1
            end
        end
        set sx_dc_tail to chain(sx_dc_tail, [128])
        while (length(sx_dc_tail) + 8) % 64 is not 0
            set sx_dc_tail to push(sx_dc_tail, 0)
        end
        set sx_dc_tail to chain(sx_dc_tail, _sx_length_bytes(64 + sx_dc_len))
        set sx_dc_offset to 0
        while sx_dc_offset < length(sx_dc_tail)
            set sx_dc_hash to _sx_compress_at_core(sx_dc_hash, sx_dc_tail, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        give back _sx_hash_bytes(sx_dc_hash)
    end
    to _sx_require_nonneg_whole(value, label)
        if not is_text(label) then
            _sx_fail("whole-number label must be text")
        end
        if not _sx_is_finite_number(value) then
            _sx_fail(label + " must be a finite number")
        end
        if value < 0 or value is not math.floor(value) then
            _sx_fail(label + " must be a non-negative whole number")
        end
        give back value
    end
    to _sx_update_intra_cost(work_total_blocks, overhead_blocks, low_rem, high_rem)
        // Minimum total block cost for a fixed total-length block count and a
        // remainder interval. Work-zero states have no capability overhead;
        // any transition resulting in work>0 carries the persisted cumulative
        // overhead plus one block for the new state capability and the final
        // padding estimate for the resulting remainder.
        _sx_require_nonneg_whole(work_total_blocks, "update work total")
        _sx_require_nonneg_whole(overhead_blocks, "update overhead blocks")
        _sx_require_nonneg_whole(low_rem, "update low remainder")
        _sx_require_nonneg_whole(high_rem, "update high remainder")
        if low_rem > 63 or high_rem > 63 then
            _sx_fail("update remainder must be between 0 and 63")
        end
        if low_rem > high_rem then
            _sx_fail("update remainder range must be ordered")
        end
        set sx_uic_work to work_total_blocks
        if sx_uic_work is 0 then
            // Only padding applies; no work>0 capability is generated.
            if low_rem <= 55 then
                give back 1
            end
            give back 2
        end
        set sx_uic_padding to 1
        if low_rem > 55 then
            set sx_uic_padding to 2
        end
        give back sx_uic_work + overhead_blocks + _sx_state_transition_work_blocks(low_rem) + sx_uic_padding
    end
    to _sx_update_min_total_cost(state_work, overhead_blocks, lower_total, upper_total)
        // Minimum exact block cost over all achievable total byte lengths in
        // [lower_total, upper_total]. Used to reject over-budget updates
        // before converting/copying untrusted input without rejecting valid
        // padding-boundary transitions.
        _sx_require_nonneg_whole(state_work, "update state work")
        _sx_require_nonneg_whole(overhead_blocks, "update overhead blocks")
        _sx_require_nonneg_whole(lower_total, "update lower length")
        _sx_require_nonneg_whole(upper_total, "update upper length")
        if lower_total > upper_total then
            _sx_fail("update length range must be ordered")
        end
        set sx_umc_low_w to math.floor(lower_total / 64)
        set sx_umc_low_r to lower_total % 64
        set sx_umc_high_w to math.floor(upper_total / 64)
        set sx_umc_high_r to upper_total % 64
        if sx_umc_low_w is sx_umc_high_w then
            give back _sx_update_intra_cost(sx_umc_low_w, overhead_blocks, sx_umc_low_r, sx_umc_high_r)
        end
        set sx_umc_first to _sx_update_intra_cost(sx_umc_low_w, overhead_blocks, sx_umc_low_r, 63)
        // Within later block ranges the minimum is at remainder 0 and
        // increases by one block per range.
        set sx_umc_next to sx_umc_low_w + overhead_blocks + 3
        if sx_umc_next < sx_umc_first then
            give back sx_umc_next
        end
        give back sx_umc_first
    end
    to sha256_init()
        set sx_i_hash to []
        set sx_i_index to 0
        while sx_i_index < length(_sx_h0)
            set sx_i_hash to push(sx_i_hash, _sx_h0[sx_i_index])
            set sx_i_index to sx_i_index + 1
        end
        give back {hash: sx_i_hash, buffer: [], length: 0, work: 0}
    end
    to sha256_update(state, data)
        // Resolve the state capability before touching input: forged or
        // mismatched work>0 states are rejected without paying for text/UTF-8
        // conversion, byte-list validation, or preflight scanning.
        set sx_u_resolved to _sx_state_resolve(state)
        set sx_u_state to sx_u_resolved.state
        set sx_u_overhead_before to sx_u_resolved.overhead
        // Cheap pre-conversion bounds: validate the container type and reject
        // inputs whose declared scalar/item count already blows the reachable
        // input or work budget, before UTF-8 conversion or byte-list validation.
        if not is_text(data) and not is_list(data) then
            _sx_fail("data must be text or a list of byte values")
        end
        set sx_u_declared_length to length(data)
        // An empty update is a true no-op: the state already passed
        // capability validation above, so return the detached, validated
        // state without minting a new token or charging transition/padding
        // work. This keeps a genuine near-budget state usable for a final
        // empty flush.
        if sx_u_declared_length is 0 then
            give back sx_u_state
        end
        if sx_u_declared_length > _sx_max_stream_input_bytes then
            _sx_fail("data must be at most " + to_text(_sx_max_stream_input_bytes) + " bytes (streaming maximum; one-shot data must be at most " + to_text(_sx_max_input_bytes) + " bytes); SHA-256 update exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        // Both Unicode scalar counts and byte-list item counts are lower bounds
        // on the encoded byte length. Reserve the persisted cumulative overhead,
        // new state-transition cost, and final padding before conversion so an
        // over-budget update is rejected without materializing or scanning the
        // input.
        set sx_u_lower_length to sx_u_state.length + sx_u_declared_length
        if sx_u_lower_length > _sx_max_stream_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_stream_input_bytes) + " bytes")
        end
        if is_list(data) then
            set sx_u_upper_length to sx_u_lower_length
        else
            set sx_u_max_extra to sx_u_declared_length * 4
            if sx_u_max_extra > _sx_max_stream_input_bytes then
                set sx_u_max_extra to _sx_max_stream_input_bytes
            end
            set sx_u_upper_length to sx_u_state.length + sx_u_max_extra
        end
        set sx_u_early_cost to _sx_update_min_total_cost(sx_u_state.work, sx_u_overhead_before, sx_u_lower_length, sx_u_upper_length)
        _sx_require_work_blocks(sx_u_early_cost, "SHA-256 update")
        set sx_u_incoming_limit to _sx_max_stream_input_bytes - sx_u_state.length
        set sx_u_incoming to _sx_to_bytes_limited(data, sx_u_incoming_limit, "data")
        set sx_u_new_length to sx_u_state.length + length(sx_u_incoming)
        if sx_u_new_length > _sx_max_stream_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_stream_input_bytes) + " bytes")
        end
        // sx_u_state was already validated and normalized by _sx_state_guard.
        set sx_u_work_before to sx_u_state.work
        set sx_u_buffered to length(sx_u_state.buffer) + length(sx_u_incoming)
        set sx_u_update_blocks to math.floor(sx_u_buffered / 64)
        set sx_u_remainder_len to sx_u_buffered % 64
        set sx_u_work_after to sx_u_work_before + sx_u_update_blocks
        // Charge the complete cumulative budget: processed data blocks, all
        // transition overhead persisted by previous updates, the new
        // state-transition cost, and final padding for the resulting
        // remainder. Persisting overhead prevents tiny repeated updates from
        // spending unbounded state-transition work outside the 1,024-block cap.
        set sx_u_overhead_after to 0
        if sx_u_work_after > 0 then
            set sx_u_overhead_after to sx_u_overhead_before + _sx_state_transition_work_blocks(sx_u_remainder_len)
        end
        _sx_require_work_blocks(sx_u_work_after + sx_u_overhead_after + _sx_blocks_for_bytes(sx_u_remainder_len), "SHA-256 update")
        set sx_u_buffer to chain(sx_u_state.buffer, sx_u_incoming)
        set sx_u_processed to _sx_process_blocks(sx_u_state.hash, sx_u_buffer)
        set sx_u_remaining to []
        set sx_u_index to sx_u_processed.consumed
        while sx_u_index < length(sx_u_buffer)
            set sx_u_remaining to push(sx_u_remaining, sx_u_buffer[sx_u_index])
            set sx_u_index to sx_u_index + 1
        end
        if sx_u_work_after > 0 then
            // Mint an opaque capability token and register an independent copy
            // of the complete resulting tuple. Revoke the prior token for this
            // stream, keep the registry under its hard cap without evicting
            // unrelated live capabilities (overflow fails closed for this new
            // capability), and only then publish the new token. The token is
            // the only handle callers receive; reusing or mutating public lists
            // cannot alter the registered entry.
            set sx_u_token to _sx_state_new_token()
            set sx_u_entry to {hash: chain([], sx_u_processed.hash), buffer: chain([], sx_u_remaining), length: sx_u_new_length, work: sx_u_work_after, overhead: sx_u_overhead_after}
            set sx_u_old_key to nothing
            if sx_u_state.work > 0 and "auth" is in keys(sx_u_state) then
                set sx_u_old_key to hex.encode(sx_u_state.auth)
            end
            set sx_u_kept to []
            set sx_u_reg_entries to _sx_state_registry.entries
            set sx_u_reg_i to 0
            while sx_u_reg_i < length(sx_u_reg_entries)
                set sx_u_reg_pair to sx_u_reg_entries[sx_u_reg_i]
                if sx_u_old_key is nothing or sx_u_reg_pair[0] is not sx_u_old_key then
                    set sx_u_kept to push(sx_u_kept, sx_u_reg_pair)
                end
                set sx_u_reg_i to sx_u_reg_i + 1
            end
            if length(sx_u_kept) >= _sx_max_state_registry_entries then
                _sx_fail("state capability registry is full")
            end
            set sx_u_new_registry to collections.defaultdict(nothing)
            set sx_u_reg_i to 0
            while sx_u_reg_i < length(sx_u_kept)
                set sx_u_new_registry to collections.put(sx_u_new_registry, sx_u_kept[sx_u_reg_i][0], sx_u_kept[sx_u_reg_i][1])
                set sx_u_reg_i to sx_u_reg_i + 1
            end
            set _sx_state_registry to collections.put(sx_u_new_registry, hex.encode(sx_u_token), sx_u_entry)
            give back {hash: chain([], sx_u_processed.hash), buffer: chain([], sx_u_remaining), length: sx_u_new_length, work: sx_u_work_after, auth: chain([], sx_u_token)}
        end
        give back {hash: chain([], sx_u_processed.hash), buffer: chain([], sx_u_remaining), length: sx_u_new_length, work: 0}
    end
    to sha256_final(state)
        set sx_f_resolved to _sx_state_resolve(state)
        set sx_f_state to sx_f_resolved.state
        set sx_f_overhead to sx_f_resolved.overhead
        // Capability validation happened above; the final budget includes the
        // persisted cumulative overhead plus the final padding block(s).
        _sx_require_work_blocks(sx_f_state.work + sx_f_overhead + _sx_blocks_for_bytes(length(sx_f_state.buffer)), "SHA-256 final")
        set sx_f_padding to [128]
        while (length(sx_f_state.buffer) + length(sx_f_padding)) % 64 is not 56
            set sx_f_padding to push(sx_f_padding, 0)
        end
        set sx_f_length_bytes to _sx_length_bytes(sx_f_state.length)
        set sx_f_index to 0
        while sx_f_index < length(sx_f_length_bytes)
            set sx_f_padding to push(sx_f_padding, sx_f_length_bytes[sx_f_index])
            set sx_f_index to sx_f_index + 1
        end
        set sx_f_data to chain(sx_f_state.buffer, sx_f_padding)
        set sx_f_processed to _sx_process_blocks(sx_f_state.hash, sx_f_data)
        set sx_f_digest to _sx_hash_bytes(sx_f_processed.hash)
        // Consume the work>0 capability on successful finalization so replay
        // of the same token is rejected and the registry entry is released.
        // Work-zero plain records stay repeatable and can never carry an auth
        // token (enforced by _sx_state_guard), so they cannot revoke entries.
        if sx_f_state.work > 0 and "auth" is in keys(sx_f_state) then
            set sx_f_key to hex.encode(sx_f_state.auth)
            set sx_f_kept to []
            set sx_f_reg_entries to _sx_state_registry.entries
            set sx_f_reg_i to 0
            while sx_f_reg_i < length(sx_f_reg_entries)
                set sx_f_reg_pair to sx_f_reg_entries[sx_f_reg_i]
                if sx_f_reg_pair[0] is not sx_f_key then
                    set sx_f_kept to push(sx_f_kept, sx_f_reg_pair)
                end
                set sx_f_reg_i to sx_f_reg_i + 1
            end
            set sx_f_new_registry to collections.defaultdict(nothing)
            set sx_f_reg_i to 0
            while sx_f_reg_i < length(sx_f_kept)
                set sx_f_new_registry to collections.put(sx_f_new_registry, sx_f_kept[sx_f_reg_i][0], sx_f_kept[sx_f_reg_i][1])
                set sx_f_reg_i to sx_f_reg_i + 1
            end
            set _sx_state_registry to sx_f_new_registry
        end
        give back sx_f_digest
    end
    to sha256_digest(data)
        // One-shot hashing uses the runtime hash.sha256 fast path through
        // _sx_sha256_bytes after these budget checks. That builtin binding is
        // not shadowable by caller scope, is cross-checked once at import
        // against the independent local SHA-256 core, and a host mismatch or
        // failure is normalized to a prefixed crypto_hkdf error; the exact
        // compression-block cost is charged here and again in the host path.
        if not is_text(data) and not is_list(data) then
            _sx_fail("data must be text or a list of byte values")
        end
        set sx_d_declared to length(data)
        if sx_d_declared > _sx_max_input_bytes then
            _sx_fail("data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_sx_blocks_for_bytes(sx_d_declared), "SHA-256 update")
        set sx_d_bytes to _sx_to_bytes_limited(data, _sx_max_input_bytes, "data")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(sx_d_bytes)), "SHA-256 update")
        give back _sx_sha256_bytes(sx_d_bytes)
    end
    to _sx_digest_hex_guard(hex_text)
        // Validate the encoded digest boundary so a malformed or failing
        // hex.encode result is normalized to a prefixed crypto_hkdf error.
        if not is_text(hex_text) then
            _sx_fail("hex.encode returned non-text output")
        end
        if length(hex_text) is not 64 then
            _sx_fail("hex.encode returned a digest that is not 64 hex characters")
        end
        set sx_dhg_bytes to nothing
        set sx_dhg_ok to yes
        try
            set sx_dhg_bytes to bytes.from_text(hex_text)
        catch error of Runtime
            set sx_dhg_ok to no
        end
        if not sx_dhg_ok then
            _sx_fail("hex.encode returned malformed hex output")
        end
        if not is_list(sx_dhg_bytes) or length(sx_dhg_bytes) is not 64 then
            _sx_fail("hex.encode returned a digest that is not 64 hex characters")
        end
        set sx_dhg_index to 0
        while sx_dhg_index < 64
            set sx_dhg_byte to sx_dhg_bytes[sx_dhg_index]
            if not _sx_is_byte(sx_dhg_byte) then
                _sx_fail("hex.encode returned malformed hex output")
            end
            if not ((sx_dhg_byte >= 48 and sx_dhg_byte <= 57) or (sx_dhg_byte >= 97 and sx_dhg_byte <= 102)) then
                _sx_fail("hex.encode returned malformed hex output")
            end
            set sx_dhg_index to sx_dhg_index + 1
        end
        give back hex_text
    end
    to sha256_hex(data)
        set sx_hx_digest to sha256_digest(data)
        set sx_hx_text to nothing
        set sx_hx_ok to yes
        try
            set sx_hx_text to hex.encode(sx_hx_digest)
        catch error of Runtime
            set sx_hx_ok to no
        end
        if not sx_hx_ok then
            _sx_fail("hex.encode failed")
        end
        give back _sx_digest_hex_guard(sx_hx_text)
    end
    to _hk_require_validation(total, label)
        if not _sx_is_finite_number(total) or total < 0 or total is not math.floor(total) then
            _sx_fail("validation byte total must be a non-negative whole number")
        end
        if not is_text(label) then
            _sx_fail("validation label must be text")
        end
        if total > _hk_max_validation_bytes then
            _sx_fail(label + " input validation exceeds the aggregate validation budget of " + to_text(_hk_max_validation_bytes) + " bytes")
        end
        give back total
    end
    to _hk_work_fail(context, label, max_bytes)
        if not is_text(context) then
            _sx_fail("work failure context must be text")
        end
        set hk_wf_msg to context + " exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks"
        if max_bytes is not nothing then
            if not is_text(label) then
                _sx_fail("work failure label must be text")
            end
            if not _sx_is_finite_number(max_bytes) or max_bytes < 0 or max_bytes is not math.floor(max_bytes) then
                _sx_fail("work failure byte limit must be a non-negative whole number")
            end
            set hk_wf_msg to hk_wf_msg + " (" + label + " must be at most " + to_text(max_bytes) + " bytes for this operation)"
        end
        _sx_fail(hk_wf_msg)
    end
    to _hk_declared_length(value, label, allow_nothing)
        if not is_text(label) then
            _sx_fail("declared length label must be text")
        end
        if allow_nothing and value is nothing then
            give back nothing
        end
        if not is_text(value) and not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        set hk_dl_len to length(value)
        if hk_dl_len > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        give back hk_dl_len
    end
    to _hk_optional_lower_length(value, label)
        set hk_oll_declared to _hk_declared_length(value, label, yes)
        if hk_oll_declared is nothing then
            give back 0
        end
        give back hk_oll_declared
    end
    to _hk_output_positive(value)
        if not is_number(value) then
            give back no
        end
        if not _sx_is_finite_number(value) then
            give back no
        end
        if value < 0 or value is not math.floor(value) then
            give back no
        end
        if value > _hk_max_output_bytes then
            give back no
        end
        if value is 0 then
            give back no
        end
        give back yes
    end
    to _hk_convert_preflighted(value, label)
        // Convert text after validating its UTF-8 scalar sequence and global
        // byte bound. Direct calls cannot skip preflight and force unbounded
        // conversion; public callers also pass already-preflighted values.
        if not is_text(label) then
            _sx_fail("field label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if length(value) > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        _sx_text_preflight(value, _hk_max_input_bytes, label)
        set hk_cp_bytes to []
        set hk_cp_ok to yes
        try
            set hk_cp_bytes to bytes.from_text(value)
            if bytes.text(hk_cp_bytes) is not value then
                set hk_cp_ok to no
            end
        catch error of Runtime
            set hk_cp_ok to no
        end
        if not hk_cp_ok then
            _sx_fail(label + " must contain only valid Unicode scalar values")
        end
        give back hk_cp_bytes
    end
    to _hk_text_bytes_preflighted(value, limit, label)
        // Direct-call hardened entry point: never trust a caller's claim that
        // preflight already ran. Validate and preflight before conversion.
        if not is_text(label) then
            _sx_fail("field label must be text")
        end
        if not is_text(value) then
            _sx_fail(label + " must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if limit > _hk_max_input_bytes then
            _sx_fail(label + " byte limit must be at most " + to_text(_hk_max_input_bytes))
        end
        if length(value) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        set hk_tbp_checked to _sx_text_preflight(value, limit, label)
        set hk_tbp_bytes to _hk_convert_preflighted(value, label)
        if hk_tbp_checked > limit or length(hk_tbp_bytes) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        give back hk_tbp_bytes
    end
    to _hk_list_bytes(value, limit, label)
        if not is_text(label) then
            _sx_fail("field label must be text")
        end
        if not _sx_is_finite_number(limit) then
            _sx_fail(label + " byte limit must be a finite number")
        end
        if limit < 0 or limit is not math.floor(limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not is_list(value) then
            _sx_fail(label + " must be a list of bytes")
        end
        if length(value) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        set hk_lb_bytes to []
        set hk_lb_index to 0
        while hk_lb_index < length(value)
            set hk_lb_item to value[hk_lb_index]
            if not _sx_is_byte(hk_lb_item) then
                _sx_fail("byte at index " + to_text(hk_lb_index) + " must be a whole number between 0 and 255")
            end
            // Normalize negative zero to positive zero in the copied byte list.
            if hk_lb_item is 0 then
                set hk_lb_item to 0
            end
            append("hk_lb_bytes", hk_lb_item)
            set hk_lb_index to hk_lb_index + 1
        end
        give back hk_lb_bytes
    end
    to _hk_field_limited(value, label, context, charged, max_limit)
        // Single-pass field preparation: validate shape, check remaining and
        // role-specific budget BEFORE any text preflight or list scan, then
        // preflight with the remaining allowance, convert once, and detach.
        if not is_text(label) or not is_text(context) then
            _sx_fail("field label and context must be text")
        end
        if not _sx_is_finite_number(charged) or charged < 0 or charged is not math.floor(charged) then
            _sx_fail("charged validation bytes must be a non-negative whole number")
        end
        if not _sx_is_finite_number(max_limit) or max_limit < 0 or max_limit is not math.floor(max_limit) then
            _sx_fail(label + " byte limit must be a non-negative whole number")
        end
        if not is_text(value) and not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        set hk_fl_declared to length(value)
        set hk_fl_remaining to _hk_max_validation_bytes - charged
        if hk_fl_remaining < 0 then
            _hk_require_validation(charged, context)
        end
        if hk_fl_declared > hk_fl_remaining then
            _hk_require_validation(charged + hk_fl_declared, context)
        end
        if hk_fl_declared > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if max_limit < _hk_max_input_bytes and hk_fl_declared > max_limit then
            _hk_work_fail(context, label, max_limit)
        end
        if is_text(value) then
            _sx_text_preflight_budget(value, max_limit, label, hk_fl_remaining, context, _hk_max_validation_bytes)
            set hk_fl_bytes to _hk_convert_preflighted(value, label)
            if length(hk_fl_bytes) > max_limit then
                _sx_fail(label + " must be at most " + to_text(max_limit) + " bytes")
            end
            give back hk_fl_bytes
        end
        give back _hk_list_bytes(value, max_limit, label)
    end
    to _hk_field(value, label, context, charged)
        give back _hk_field_limited(value, label, context, charged, _hk_max_input_bytes)
    end
    to _hk_salt_field_limited(salt, context, charged, max_limit)
        if not is_text(context) then
            _sx_fail("field context must be text")
        end
        _sx_require_nonneg_whole(charged, "charged validation bytes")
        _sx_require_nonneg_whole(max_limit, "salt byte limit")
        if salt is nothing then
            set hk_sf_zeros to []
            set hk_sf_index to 0
            while hk_sf_index < _hk_hash_len_bytes
                set hk_sf_zeros to push(hk_sf_zeros, 0)
                set hk_sf_index to hk_sf_index + 1
            end
            give back hk_sf_zeros
        end
        give back _hk_field_limited(salt, "salt", context, charged, max_limit)
    end
    to _hk_salt_field(salt, context, charged)
        give back _hk_salt_field_limited(salt, context, charged, _hk_max_input_bytes)
    end
    to _hk_info_field_limited(info, context, charged, max_limit)
        if not is_text(context) then
            _sx_fail("field context must be text")
        end
        _sx_require_nonneg_whole(charged, "charged validation bytes")
        _sx_require_nonneg_whole(max_limit, "info byte limit")
        if info is nothing then
            give back []
        end
        give back _hk_field_limited(info, "info", context, charged, max_limit)
    end
    to _hk_info_field(info, context, charged)
        give back _hk_info_field_limited(info, context, charged, _hk_max_input_bytes)
    end
    to _hk_require_length(value, label)
        if not is_text(label) then
            _sx_fail("length label must be text")
        end
        if not is_number(value) then
            _sx_fail(label + " must be a number")
        end
        if not _sx_is_finite_number(value) then
            _sx_fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            _sx_fail(label + " must be a whole number")
        end
        if value < 0 then
            _sx_fail(label + " must not be negative")
        end
        if value > _hk_max_output_bytes then
            _sx_fail(label + " must not exceed " + to_text(_hk_max_output_bytes) + " bytes (255 * HashLen)")
        end
        // Normalize negative zero so the returned length is always +0.
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _hk_fast_pads(key_bytes)
        set hk_fp_key to _sx_bytes_list_guard(key_bytes, _sx_max_input_bytes, "HMAC key")
        if length(hk_fp_key) > 64 then
            _sx_require_work_blocks(_sx_hmac_key_blocks(length(hk_fp_key)), "HMAC key normalization")
            set hk_fp_key to _sx_sha256_bytes(hk_fp_key)
        end
        set hk_fp_inner to []
        set hk_fp_outer to []
        set hk_fp_i to 0
        while hk_fp_i < 64
            set hk_fp_byte to 0
            if hk_fp_i < length(hk_fp_key) then
                set hk_fp_byte to hk_fp_key[hk_fp_i]
            end
            set hk_fp_inner to push(hk_fp_inner, _sx_xor8(hk_fp_byte, 54))
            set hk_fp_outer to push(hk_fp_outer, _sx_xor8(hk_fp_byte, 92))
            set hk_fp_i to hk_fp_i + 1
        end
        give back {inner: hk_fp_inner, outer: hk_fp_outer}
    end
    to _hk_fast_hmac_padded(pads, message_bytes)
        // Direct-call hardened helper: validate pads and message, charge the
        // complete HMAC block cost before scanning/copying, then hash with the
        // normalized detached lists. The two SHA-256 calls together remain
        // inside the single aggregate 1,024-block budget.
        if not is_record(pads) then
            _sx_fail("HMAC pads must be a record with inner and outer byte lists")
        end
        if not ("inner" is in keys(pads)) or not ("outer" is in keys(pads)) then
            _sx_fail("HMAC pads must be a record with inner and outer byte lists")
        end
        set hk_fh_inner_pad to _sx_bytes_list_guard(pads.inner, 64, "HMAC inner pad")
        set hk_fh_outer_pad to _sx_bytes_list_guard(pads.outer, 64, "HMAC outer pad")
        if length(hk_fh_inner_pad) is not 64 then
            _sx_fail("HMAC inner pad must be 64 bytes")
        end
        if length(hk_fh_outer_pad) is not 64 then
            _sx_fail("HMAC outer pad must be 64 bytes")
        end
        if not is_list(message_bytes) then
            _sx_fail("HMAC message must be a list of bytes")
        end
        if length(message_bytes) > _sx_max_input_bytes then
            _sx_fail("HMAC message must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_hk_hmac_work_blocks(length(message_bytes)), "HMAC")
        set hk_fh_message to _sx_bytes_list_guard(message_bytes, _hk_ikm_exec_bytes, "HMAC message")
        set hk_fh_inner_msg to chain(hk_fh_inner_pad, hk_fh_message)
        set hk_fh_inner to _sx_sha256_bytes(hk_fh_inner_msg)
        set hk_fh_outer_msg to chain(hk_fh_outer_pad, hk_fh_inner)
        give back _sx_sha256_bytes(hk_fh_outer_msg)
    end
    to _hk_hmac_sha256(key, message)
        set hk_hs_key_len to _hk_declared_length(key, "HMAC key", no)
        set hk_hs_msg_len to _hk_declared_length(message, "HMAC message", no)
        set hk_hs_lower_work to _hk_extract_work_blocks(hk_hs_key_len, hk_hs_msg_len)
        if hk_hs_lower_work > _sx_max_work_blocks then
            _sx_fail("HMAC exceeds the aggregate work budget of " + to_text(_sx_max_work_blocks) + " compression blocks")
        end
        set hk_hs_key to _sx_to_bytes(key)
        set hk_hs_message to _sx_to_bytes(message)
        _sx_require_work_blocks(_hk_extract_work_blocks(length(hk_hs_key), length(hk_hs_message)), "HMAC")
        give back _hk_fast_hmac_padded(_hk_fast_pads(hk_hs_key), hk_hs_message)
    end
    to _hk_extract_bytes(salt_bytes, ikm_bytes)
        if not is_list(salt_bytes) then
            _sx_fail("salt must be a list of bytes")
        end
        if not is_list(ikm_bytes) then
            _sx_fail("ikm must be a list of bytes")
        end
        if length(salt_bytes) > _hk_max_input_bytes then
            _sx_fail("salt must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if length(ikm_bytes) > _hk_max_input_bytes then
            _sx_fail("ikm must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        _sx_require_work_blocks(_hk_extract_work_blocks(length(salt_bytes), length(ikm_bytes)), "HKDF extract")
        set hk_eb_salt to _sx_bytes_list_guard(salt_bytes, _hk_salt_exec_bytes, "salt")
        set hk_eb_ikm to _sx_bytes_list_guard(ikm_bytes, _hk_ikm_exec_bytes, "ikm")
        give back _hk_hmac_sha256(hk_eb_salt, hk_eb_ikm)
    end
    to _hk_expand_bytes(prk_bytes, info_bytes, output_length)
        if not is_list(prk_bytes) then
            _sx_fail("prk must be a list of bytes")
        end
        if not is_list(info_bytes) then
            _sx_fail("info must be a list of bytes")
        end
        if length(prk_bytes) > _hk_max_input_bytes then
            _sx_fail("prk must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if length(info_bytes) > _hk_max_input_bytes then
            _sx_fail("info must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if length(prk_bytes) is 0 then
            _sx_fail("prk must not be empty")
        end
        if length(prk_bytes) < _hk_min_prk_bytes then
            _sx_fail("prk must be at least " + to_text(_hk_min_prk_bytes) + " bytes (HashLen)")
        end
        set hk_eb_length to _hk_require_length(output_length, "output length")
        if hk_eb_length > 0 then
            _sx_require_work_blocks(_hk_expand_work_blocks(length(prk_bytes), length(info_bytes), hk_eb_length), "HKDF expand")
        end
        set hk_eb_prk_cap to _hk_max_input_bytes
        set hk_eb_info_cap to _hk_max_input_bytes
        if hk_eb_length > 0 then
            set hk_eb_prk_cap to _hk_prk_exec_bytes
            set hk_eb_info_cap to _hk_info_exec_bytes
        end
        set hk_eb_prk to _sx_bytes_list_guard(prk_bytes, hk_eb_prk_cap, "prk")
        set hk_eb_info to _sx_bytes_list_guard(info_bytes, hk_eb_info_cap, "info")
        set hk_eb_okm to []
        if hk_eb_length is 0 then
            give back hk_eb_okm
        end
        set hk_eb_previous to []
        set hk_eb_counter to 1
        set hk_eb_pads to _hk_fast_pads(hk_eb_prk)
        while length(hk_eb_okm) < hk_eb_length
            if hk_eb_counter > 255 then
                _sx_fail("output length exceeds the RFC 5869 block counter limit")
            end
            set hk_eb_input to chain(hk_eb_previous, hk_eb_info)
            set hk_eb_input to push(hk_eb_input, hk_eb_counter)
            set hk_eb_previous to _hk_fast_hmac_padded(hk_eb_pads, hk_eb_input)
            set hk_eb_index to 0
            while hk_eb_index < length(hk_eb_previous) and length(hk_eb_okm) < hk_eb_length
                append("hk_eb_okm", hk_eb_previous[hk_eb_index])
                set hk_eb_index to hk_eb_index + 1
            end
            set hk_eb_counter to hk_eb_counter + 1
        end
        give back hk_eb_okm
    end
    to hkdf_extract(salt, ikm)
        if not is_text(ikm) and not is_list(ikm) then
            _sx_fail("ikm must be text or a list of byte values")
        end
        set hk_e_ikm_declared to length(ikm)
        if hk_e_ikm_declared > _hk_ikm_exec_bytes then
            _hk_work_fail("HKDF extract", "ikm", _hk_ikm_exec_bytes)
        end
        set hk_e_ikm to _hk_field_limited(ikm, "ikm", "HKDF extract", 0, _hk_ikm_exec_bytes)
        set hk_e_salt_lower to _hk_optional_lower_length(salt, "salt")
        set hk_e_lower_work to _hk_extract_work_blocks(hk_e_salt_lower, length(hk_e_ikm))
        if hk_e_lower_work > _sx_max_work_blocks then
            if hk_e_salt_lower > _hk_salt_exec_bytes then
                _hk_work_fail("HKDF extract", "salt", _hk_salt_exec_bytes)
            end
            _hk_work_fail("HKDF extract", nothing, nothing)
        end
        set hk_e_salt to _hk_salt_field_limited(salt, "HKDF extract", length(hk_e_ikm), _hk_salt_exec_bytes)
        give back _hk_extract_bytes(hk_e_salt, hk_e_ikm)
    end
    to hkdf_expand(prk, info, output_length)
        set hk_x_out_pos to _hk_output_positive(output_length)
        set hk_x_prk_cap to _hk_max_input_bytes
        if hk_x_out_pos then
            set hk_x_prk_cap to _hk_prk_exec_bytes
        end
        _hk_declared_length(prk, "prk", no)
        set hk_x_prk to _hk_field_limited(prk, "prk", "HKDF expand", 0, hk_x_prk_cap)
        if length(hk_x_prk) is 0 then
            _sx_fail("prk must not be empty")
        end
        if length(hk_x_prk) < _hk_min_prk_bytes then
            _sx_fail("prk must be at least " + to_text(_hk_min_prk_bytes) + " bytes (HashLen)")
        end
        set hk_x_info_lower to _hk_optional_lower_length(info, "info")
        if hk_x_out_pos then
            set hk_x_lower_work to _hk_expand_work_blocks(length(hk_x_prk), hk_x_info_lower, output_length)
            if hk_x_lower_work > _sx_max_work_blocks then
                if hk_x_info_lower > _hk_info_exec_bytes then
                    _hk_work_fail("HKDF expand", "info", _hk_info_exec_bytes)
                end
                _hk_work_fail("HKDF expand", nothing, nothing)
            end
        end
        set hk_x_info_cap to _hk_max_input_bytes
        if hk_x_out_pos then
            set hk_x_info_cap to _hk_info_exec_bytes
        end
        set hk_x_info to _hk_info_field_limited(info, "HKDF expand", length(hk_x_prk), hk_x_info_cap)
        set hk_x_length to _hk_require_length(output_length, "output length")
        give back _hk_expand_bytes(hk_x_prk, hk_x_info, hk_x_length)
    end
    to hkdf_derive(ikm, salt, info, output_length)
        set hk_d_out_pos to _hk_output_positive(output_length)
        set hk_d_ikm_cap to _hk_max_input_bytes
        if hk_d_out_pos then
            set hk_d_ikm_cap to _hk_derive_ikm_exec_bytes
        end
        _hk_declared_length(ikm, "ikm", no)
        set hk_d_ikm to _hk_field_limited(ikm, "ikm", "HKDF derive", 0, hk_d_ikm_cap)
        set hk_d_salt_lower to _hk_optional_lower_length(salt, "salt")
        if hk_d_out_pos then
            set hk_d_work_lower to _hk_extract_work_blocks(hk_d_salt_lower, length(hk_d_ikm)) + _hk_expand_work_blocks(_hk_hash_len_bytes, 0, output_length)
            if hk_d_work_lower > _sx_max_work_blocks then
                if hk_d_salt_lower > _hk_derive_salt_exec_bytes then
                    _hk_work_fail("HKDF derive", "salt", _hk_derive_salt_exec_bytes)
                end
                if length(hk_d_ikm) > _hk_derive_ikm_exec_bytes then
                    _hk_work_fail("HKDF derive", "ikm", _hk_derive_ikm_exec_bytes)
                end
                _hk_work_fail("HKDF derive", nothing, nothing)
            end
        end
        set hk_d_salt_cap to _hk_max_input_bytes
        if hk_d_out_pos then
            set hk_d_salt_cap to _hk_derive_salt_exec_bytes
        end
        set hk_d_salt to _hk_salt_field_limited(salt, "HKDF derive", length(hk_d_ikm), hk_d_salt_cap)
        set hk_d_info_lower to _hk_optional_lower_length(info, "info")
        if hk_d_out_pos then
            set hk_d_work_lower to _hk_extract_work_blocks(length(hk_d_salt), length(hk_d_ikm)) + _hk_expand_work_blocks(_hk_hash_len_bytes, hk_d_info_lower, output_length)
            if hk_d_work_lower > _sx_max_work_blocks then
                if hk_d_info_lower > _hk_derive_info_exec_bytes then
                    _hk_work_fail("HKDF derive", "info", _hk_derive_info_exec_bytes)
                end
                _hk_work_fail("HKDF derive", nothing, nothing)
            end
        end
        set hk_d_info_cap to _hk_max_input_bytes
        if hk_d_out_pos then
            set hk_d_info_cap to _hk_derive_info_exec_bytes
        end
        set hk_d_info to _hk_info_field_limited(info, "HKDF derive", length(hk_d_ikm) + length(hk_d_salt), hk_d_info_cap)
        set hk_d_length to _hk_require_length(output_length, "output length")
        if hk_d_length is 0 then
            // Zero-length derivation validates every argument (including the
            // aggregate validation budget) but performs no extract or expand
            // compression work.
            give back []
        end
        _sx_require_work_blocks(_hk_extract_work_blocks(length(hk_d_salt), length(hk_d_ikm)) + _hk_expand_work_blocks(_hk_hash_len_bytes, length(hk_d_info), hk_d_length), "HKDF derive")
        set hk_d_prk to _hk_extract_bytes(hk_d_salt, hk_d_ikm)
        give back _hk_expand_bytes(hk_d_prk, hk_d_info, hk_d_length)
    end
    to hkdf_sha256(ikm, salt, info, output_length)
        give back hkdf_derive(ikm, salt, info, output_length)
    end
    export hkdf_extract, hkdf_expand, hkdf_derive, hkdf_sha256
    export sha256_init, sha256_update, sha256_final, sha256_digest, sha256_hex
    // The native hash binding self-check runs once on the first host call
    // (module top-level expression statements are not executed by the test
    // runtime, so a lazy guard guarantees it always runs in each process).
end
