module crypto_hkdf
    set _sx_k to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    set _sx_h0 to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    // Largest SHA-256 streaming/one-shot input that can fit the reachable
    // 1,024-block budget: 65,527 bytes = 1,023 full blocks plus one final
    // padding block. Anything larger is rejected before text conversion or
    // byte-list copying.
    set _sx_max_input_bytes to 65527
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
    set _sx_text_chunk_chars to 4096
    // Largest per-field HKDF input that any single-field role can actually
    // process inside the 1,024-block budget: 65,335 bytes needs 1,021 padded
    // message blocks, leaving room for the three HMAC pad/digest blocks. The
    // old 1 MiB ceiling was unreachable for real hashing and only served as an
    // uncharged validation-only allowance.
    set _hk_max_input_bytes to 65335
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
    // Per-state keyed authentication: states produced after at least one
    // compressed block carry an `auth` tag keyed by a per-process key. The key
    // is created lazily from host UUIDv4 CSPRNG values and never leaves the
    // module; key generation fails closed when no CSPRNG is available.
    // Authentication is stateless: unrelated streams never evict or invalidate
    // a live state.
    set _sx_state_key to nothing
    set _sx_state_pads_cache to nothing
    set _sx_host_self_checked to no
    // Independent pinned SHA-256("abc") digest used to revalidate the host
    // primitive on every call, so later builtin shadowing/replacement fails
    // closed instead of reusing a stale one-time self-check result.
    set _sx_host_probe_bytes to [97, 98, 99]
    set _sx_host_probe_digest to [186, 120, 22, 191, 143, 1, 207, 234, 65, 65, 64, 222, 93, 174, 34, 35, 176, 3, 97, 163, 150, 23, 122, 156, 180, 16, 255, 97, 242, 0, 21, 173]
    to _sx_fail(reason)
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
        // SHA-256 padding adds one bit, between zero and 63 zero bits, and an
        // eight-byte length, so ceil((byte_length + 9) / 64) blocks are needed.
        give back math.floor((byte_length + 72) / 64)
    end
    to _sx_require_work_blocks(blocks, label)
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
        if key_length > 64 then
            give back _sx_blocks_for_bytes(key_length)
        end
        give back 0
    end
    to _hk_hmac_work_blocks(message_length)
        // Exact HMAC-SHA256 compression-block cost for one message: the inner
        // digest hashes the 64-byte inner pad plus the message, then the outer
        // digest hashes the 64-byte outer pad plus the 32-byte inner digest.
        give back _sx_blocks_for_bytes(64 + message_length) + _sx_blocks_for_bytes(64 + _hk_hash_len_bytes)
    end
    to _hk_extract_work_blocks(salt_length, ikm_length)
        // Optional key normalization plus the inner and outer HMAC digests.
        give back _sx_hmac_key_blocks(salt_length) + _hk_hmac_work_blocks(ikm_length)
    end
    to _hk_expand_work_blocks(prk_length, info_length, output_length)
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
    to _sx_xor8(left, right)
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
        give back [value % 2, ((value % 4 - value % 2) / 2), ((value % 8 - value % 4) / 4), ((value % 16 - value % 8) / 8), ((value % 32 - value % 16) / 16), ((value % 64 - value % 32) / 32), ((value % 128 - value % 64) / 64), ((value % 256 - value % 128) / 128), ((value % 512 - value % 256) / 256), ((value % 1024 - value % 512) / 512), ((value % 2048 - value % 1024) / 1024), ((value % 4096 - value % 2048) / 2048), ((value % 8192 - value % 4096) / 4096), ((value % 16384 - value % 8192) / 8192), ((value % 32768 - value % 16384) / 16384), ((value % 65536 - value % 32768) / 32768), ((value % 131072 - value % 65536) / 65536), ((value % 262144 - value % 131072) / 131072), ((value % 524288 - value % 262144) / 262144), ((value % 1048576 - value % 524288) / 524288), ((value % 2097152 - value % 1048576) / 1048576), ((value % 4194304 - value % 2097152) / 2097152), ((value % 8388608 - value % 4194304) / 4194304), ((value % 16777216 - value % 8388608) / 8388608), ((value % 33554432 - value % 16777216) / 16777216), ((value % 67108864 - value % 33554432) / 33554432), ((value % 134217728 - value % 67108864) / 67108864), ((value % 268435456 - value % 134217728) / 134217728), ((value % 536870912 - value % 268435456) / 268435456), ((value % 1073741824 - value % 536870912) / 536870912), ((value % 2147483648 - value % 1073741824) / 1073741824), ((value % 4294967296 - value % 2147483648) / 2147483648)]
    end
    to _sx_bits_big_sigma0(a)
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
            set sx_tp_whole to _sx_text_chunk_byte_length(value)
            if sx_tp_whole < 0 then
                _sx_fail(label + " must contain only valid Unicode scalar values")
            end
            if sx_tp_whole > limit then
                _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
            end
            give back sx_tp_whole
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
    to _sx_to_bytes_limited(value, limit, label)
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
            set sx_tb_bytes to push(sx_tb_bytes, sx_tb_item)
            set sx_tb_index to sx_tb_index + 1
        end
        give back sx_tb_bytes
    end
    to _sx_to_bytes(value)
        give back _sx_to_bytes_limited(value, _sx_max_input_bytes, "data")
    end
    to _sx_bytes_list_guard(data, max_length, label)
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
        set sx_blg_index to 0
        while sx_blg_index < length(data)
            if not _sx_is_byte(data[sx_blg_index]) then
                _sx_fail(label + " byte at index " + to_text(sx_blg_index) + " must be a whole number between 0 and 255")
            end
            set sx_blg_index to sx_blg_index + 1
        end
        give back data
    end
    to _sx_hash_words_guard(hash, label)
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
        _sx_hash_words_guard(initial, "compression hash")
        if not is_list(data) then
            _sx_fail("compression data must be a list of bytes")
        end
        if length(data) > _sx_max_input_bytes then
            _sx_fail("compression data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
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
            set sx_c_wb to push(sx_c_wb, _sx_bits32(sx_c_w[sx_c_wi]))
            set sx_c_wi to sx_c_wi + 1
        end
        set sx_c_index to 16
        while sx_c_index < 64
            set sx_c_s0 to _sx_bits_small_sigma0(sx_c_wb[sx_c_index - 15])
            set sx_c_s1 to _sx_bits_small_sigma1(sx_c_wb[sx_c_index - 2])
            set sx_c_next to (sx_c_s1 + sx_c_w[sx_c_index - 7]) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_s0) % 4294967296
            set sx_c_next to (sx_c_next + sx_c_w[sx_c_index - 16]) % 4294967296
            set sx_c_w to push(sx_c_w, sx_c_next)
            if sx_c_index < 62 then
                set sx_c_wb to push(sx_c_wb, _sx_bits32(sx_c_next))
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
        set sx_c_ab to _sx_bits32(sx_c_a)
        set sx_c_bb to _sx_bits32(sx_c_b)
        set sx_c_cb to _sx_bits32(sx_c_c)
        set sx_c_eb to _sx_bits32(sx_c_e)
        set sx_c_fb to _sx_bits32(sx_c_f)
        set sx_c_gb to _sx_bits32(sx_c_g)
        set sx_c_round to 0
        while sx_c_round < 64
            set sx_c_temp1 to (sx_c_h + _sx_round_ch_bits(sx_c_eb, sx_c_fb, sx_c_gb)) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + _sx_k[sx_c_round]) % 4294967296
            set sx_c_temp1 to (sx_c_temp1 + sx_c_w[sx_c_round]) % 4294967296
            set sx_c_temp2 to _sx_round_maj_bits(sx_c_ab, sx_c_bb, sx_c_cb)
            set sx_c_h to sx_c_g
            set sx_c_g to sx_c_f
            set sx_c_gb to sx_c_fb
            set sx_c_f to sx_c_e
            set sx_c_fb to sx_c_eb
            set sx_c_e to (sx_c_d + sx_c_temp1) % 4294967296
            set sx_c_eb to _sx_bits32(sx_c_e)
            set sx_c_d to sx_c_c
            set sx_c_c to sx_c_b
            set sx_c_cb to sx_c_bb
            set sx_c_b to sx_c_a
            set sx_c_bb to sx_c_ab
            set sx_c_a to (sx_c_temp1 + sx_c_temp2) % 4294967296
            set sx_c_ab to _sx_bits32(sx_c_a)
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
        _sx_bytes_list_guard(data, _sx_max_input_bytes, "compression data")
        if not _sx_is_finite_number(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset is not math.floor(offset) then
            _sx_fail("compression offset must be a whole number within the data")
        end
        if offset < 0 or offset + 64 > length(data) then
            _sx_fail("compression offset must address a complete 64-byte block")
        end
        give back _sx_compress_at_core(initial, data, offset)
    end
    to _sx_state_guard(state)
        if state is nothing then
            give back sha256_init()
        end
        if not is_record(state) then
            _sx_fail("state must be a record returned by sha256_init or sha256_update")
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
        set sx_sg_index to 0
        while sx_sg_index < length(state.buffer)
            if not _sx_is_byte(state.buffer[sx_sg_index]) then
                _sx_fail("state buffer must be a list of bytes")
            end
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
        // Trust boundary: streaming states are plain records for compatibility
        // with callers that inspect/round-trip them. They are not authenticated
        // capabilities and must not cross an untrusted trust boundary. Within
        // the record shape we still pin the one externally checkable hash
        // invariant: before any full block is compressed (work=0), the
        // chaining words must equal the SHA-256 IV. Forged hash/buffer records
        // that have not processed a block are therefore rejected.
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
        // Validate the optional authentication tag's shape when present.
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
        end
        // Return a fresh, detached record instead of mutating the caller's
        // record: reusing the caller-owned hash/buffer lists after an
        // update/final must not be able to alter the validated state, and the
        // caller's record itself must stay untouched.
        if "auth" is in keys(state) then
            give back {hash: chain([], state.hash), buffer: chain([], state.buffer), length: sx_sg_length, work: sx_sg_work, auth: chain([], state.auth)}
        end
        give back {hash: chain([], state.hash), buffer: chain([], state.buffer), length: sx_sg_length, work: sx_sg_work}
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
        set sx_lb_bits to byte_length * 8
        set sx_lb_high to (sx_lb_bits - sx_lb_bits % 4294967296) / 4294967296
        set sx_lb_low to sx_lb_bits % 4294967296
        give back chain(_sx_bytes32(sx_lb_high), _sx_bytes32(sx_lb_low))
    end
    to _sx_bytes_equal_ct(left, right)
        // Constant-time comparison over equal-length byte lists: always walks
        // every position and accumulates a mismatch flag.
        if not is_list(left) or not is_list(right) then
            give back no
        end
        if length(left) is not length(right) then
            give back no
        end
        set sx_bec_mismatch to 0
        set sx_bec_index to 0
        while sx_bec_index < length(left)
            if left[sx_bec_index] is not right[sx_bec_index] then
                set sx_bec_mismatch to 1
            end
            set sx_bec_index to sx_bec_index + 1
        end
        if sx_bec_mismatch is 0 then
            give back yes
        end
        give back no
    end
    to _sx_host_digest_from_hex(hex_text)
        // Validate and decode the host hash output. Any malformed or failing
        // host result is normalized to a crypto_hkdf: error instead of leaking
        // an unprefixed runtime failure.
        if not is_text(hex_text) then
            _sx_fail("host hash.sha256 returned non-text output")
        end
        if length(hex_text) is not 64 then
            _sx_fail("host hash.sha256 returned a digest that is not 64 hex characters")
        end
        set sx_hdh_bytes to []
        set sx_hdh_ok to yes
        try
            set sx_hdh_bytes to hex.decode(hex_text)
        catch error of Runtime
            set sx_hdh_ok to no
        end
        if not sx_hdh_ok then
            _sx_fail("host hash.sha256 returned malformed hex output")
        end
        if not is_list(sx_hdh_bytes) or length(sx_hdh_bytes) is not 32 then
            _sx_fail("host hash.sha256 returned a digest that is not 32 bytes")
        end
        set sx_hdh_index to 0
        while sx_hdh_index < 32
            if not _sx_is_byte(sx_hdh_bytes[sx_hdh_index]) then
                _sx_fail("host hash.sha256 returned a digest with invalid byte values")
            end
            set sx_hdh_index to sx_hdh_index + 1
        end
        give back sx_hdh_bytes
    end
    to _sx_host_sha256_raw(data)
        if not is_list(data) then
            _sx_fail("hash input must be a list of bytes")
        end
        set sx_hhr_hex to nothing
        set sx_hhr_ok to yes
        try
            set sx_hhr_hex to hash.sha256(data)
        catch error of Runtime
            set sx_hhr_ok to no
        end
        if not sx_hhr_ok then
            _sx_fail("host hash.sha256 failed")
        end
        give back _sx_host_digest_from_hex(sx_hhr_hex)
    end
    to _sx_local_sha256(message)
        // Self-contained local one-shot SHA-256 over a validated byte list.
        // Used to cross-check the host fast path and to provide an independent
        // oracle inside tests.
        _sx_bytes_list_guard(message, _sx_max_input_bytes, "local message")
        _sx_require_work_blocks(_sx_blocks_for_bytes(length(message)), "local SHA-256")
        set sx_ls_tail to chain([], message)
        set sx_ls_tail to push(sx_ls_tail, 128)
        while (length(sx_ls_tail) + 8) % 64 is not 0
            set sx_ls_tail to push(sx_ls_tail, 0)
        end
        set sx_ls_tail to chain(sx_ls_tail, _sx_length_bytes(length(message)))
        set sx_ls_hash to chain([], _sx_h0)
        set sx_ls_offset to 0
        while sx_ls_offset < length(sx_ls_tail)
            set sx_ls_hash to _sx_compress_at_core(sx_ls_hash, sx_ls_tail, sx_ls_offset)
            set sx_ls_offset to sx_ls_offset + 64
        end
        give back _sx_hash_bytes(sx_ls_hash)
    end
    to _sx_host_self_check()
        // One-time cross-check of the host primitive against the local core.
        // A diverging host implementation fails closed with a prefixed error.
        set sx_hsc_probe to bytes.from_text("abc")
        set sx_hsc_host to _sx_host_sha256_raw(sx_hsc_probe)
        set sx_hsc_local to _sx_local_sha256(sx_hsc_probe)
        if not _sx_bytes_equal_ct(sx_hsc_host, sx_hsc_local) then
            _sx_fail("host hash.sha256 failed the local SHA-256 cross-check")
        end
        set sx_hsc_probe2 to []
        set sx_hsc_i to 0
        while sx_hsc_i < 130
            set sx_hsc_probe2 to push(sx_hsc_probe2, sx_hsc_i % 251)
            set sx_hsc_i to sx_hsc_i + 1
        end
        set sx_hsc_host2 to _sx_host_sha256_raw(sx_hsc_probe2)
        set sx_hsc_local2 to _sx_local_sha256(sx_hsc_probe2)
        if not _sx_bytes_equal_ct(sx_hsc_host2, sx_hsc_local2) then
            _sx_fail("host hash.sha256 failed the multi-block local SHA-256 cross-check")
        end
        set _sx_host_self_checked to yes
        give back yes
    end
    to _sx_host_revalidate()
        // Revalidate the host primitive against an independent pinned digest
        // before any host hashing, then complete the one-time multi-block
        // cross-check. This keeps later builtin shadowing/replacement from
        // reusing a stale self-check result.
        if not _sx_bytes_equal_ct(_sx_host_sha256_raw(_sx_host_probe_bytes), _sx_host_probe_digest) then
            _sx_fail("host hash.sha256 failed the per-call local SHA-256 cross-check")
        end
        if _sx_host_self_checked is no then
            _sx_host_self_check()
        end
        give back yes
    end
    to _sx_host_sha256(data)
        // Validate the complete byte list before any host primitive sees it:
        // reachable internal helpers must never forward invalid byte values.
        _sx_bytes_list_guard(data, _sx_max_input_bytes, "hash input")
        _sx_host_revalidate()
        give back _sx_host_sha256_raw(data)
    end
    to _sx_state_key_hex(value)
        // Extract the 32 hex digits of one UUIDv4 value. Fail closed on any
        // non-CSPRNG or malformed host value instead of falling back to a
        // predictable clock/constant secret.
        if not is_text(value) then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        if length(value) is not 36 then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        set sx_skh_text to lowercase(value)
        if length(sx_skh_text) is not 36 then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        set sx_skh_i to 0
        while sx_skh_i < 36
            set sx_skh_char to text.slice(sx_skh_text, sx_skh_i, 1)
            if sx_skh_i is 8 or sx_skh_i is 13 or sx_skh_i is 18 or sx_skh_i is 23 then
                if sx_skh_char is not "-" then
                    _sx_fail("state authentication key generation requires a host CSPRNG")
                end
            else
                if length(sx_skh_char) is not 1 then
                    _sx_fail("state authentication key generation requires a host CSPRNG")
                end
                if contains("0123456789abcdef", sx_skh_char) is not yes then
                    _sx_fail("state authentication key generation requires a host CSPRNG")
                end
            end
            set sx_skh_i to sx_skh_i + 1
        end
        if text.slice(sx_skh_text, 14, 1) is not "4" then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        if contains("89ab", text.slice(sx_skh_text, 19, 1)) is not yes then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        give back text.slice(sx_skh_text, 0, 8) + text.slice(sx_skh_text, 9, 4) + text.slice(sx_skh_text, 14, 4) + text.slice(sx_skh_text, 19, 4) + text.slice(sx_skh_text, 24, 12)
    end
    to _sx_make_state_key()
        // Fail-closed CSPRNG key: four UUIDv4 values yield 64 key bytes, the
        // maximum HMAC-SHA256 key block size. No clock or constant fallback.
        set sx_msk_hex to ""
        set sx_msk_i to 0
        while sx_msk_i < 4
            set sx_msk_part to nothing
            set sx_msk_ok to yes
            try
                set sx_msk_part to uuid_generate()
            catch error of Runtime
                set sx_msk_ok to no
            end
            if not sx_msk_ok then
                _sx_fail("state authentication key generation requires a host CSPRNG")
            end
            set sx_msk_hex to sx_msk_hex + _sx_state_key_hex(sx_msk_part)
            set sx_msk_i to sx_msk_i + 1
        end
        if length(sx_msk_hex) is not 128 then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        set sx_msk_bytes to []
        set sx_msk_ok to yes
        try
            set sx_msk_bytes to hex.decode(sx_msk_hex)
        catch error of Runtime
            set sx_msk_ok to no
        end
        if not sx_msk_ok then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        if not is_list(sx_msk_bytes) or length(sx_msk_bytes) is not 64 then
            _sx_fail("state authentication key generation requires a host CSPRNG")
        end
        set sx_msk_i to 0
        while sx_msk_i < 64
            if not _sx_is_byte(sx_msk_bytes[sx_msk_i]) then
                _sx_fail("state authentication key generation requires a host CSPRNG")
            end
            set sx_msk_i to sx_msk_i + 1
        end
        give back sx_msk_bytes
    end
    to _sx_state_key_value()
        if _sx_state_key is nothing then
            set _sx_state_key to _sx_make_state_key()
        end
        give back _sx_state_key
    end
    to _sx_state_tag_material(hash, buffer, length_total, work_blocks)
        // Domain-separated HMAC message: label, NUL separator, then the full
        // state tuple (eight chaining words, buffered byte count, buffer
        // bytes, total length, and work blocks).
        set sx_stm_mat to bytes.from_text("crypto_hkdf/state-tag/v1")
        set sx_stm_mat to push(sx_stm_mat, 0)
        set sx_stm_mat to chain(sx_stm_mat, _sx_hash_bytes(hash))
        set sx_stm_mat to chain(sx_stm_mat, _sx_bytes32(length(buffer)))
        set sx_stm_mat to chain(sx_stm_mat, buffer)
        set sx_stm_mat to chain(sx_stm_mat, _sx_bytes32(length_total))
        set sx_stm_mat to chain(sx_stm_mat, _sx_bytes32(work_blocks))
        give back sx_stm_mat
    end
    to _sx_state_tag_work_blocks(buffer_length)
        // Exact HMAC-SHA256 block cost of one state tag: inner pad plus the
        // domain-separated material, then the outer pad plus the inner digest.
        give back _hk_hmac_work_blocks(69 + buffer_length)
    end
    to _sx_state_hmac(message)
        // HMAC-SHA256 with the module state key. The key is fixed for the
        // process, so its inner/outer pads are built once and reused: per-tag
        // work stays two host SHA-256 calls instead of re-deriving 128 pad
        // bytes on every streaming update.
        if _sx_state_pads_cache is nothing then
            set sx_sh_key to _sx_state_key_value()
            set sx_sh_inner to []
            set sx_sh_outer to []
            set sx_sh_i to 0
            while sx_sh_i < 64
                set sx_sh_byte to 0
                if sx_sh_i < length(sx_sh_key) then
                    set sx_sh_byte to sx_sh_key[sx_sh_i]
                end
                set sx_sh_inner to push(sx_sh_inner, _sx_xor8(sx_sh_byte, 54))
                set sx_sh_outer to push(sx_sh_outer, _sx_xor8(sx_sh_byte, 92))
                set sx_sh_i to sx_sh_i + 1
            end
            set _sx_state_pads_cache to {inner: sx_sh_inner, outer: sx_sh_outer}
        end
        // All HMAC inputs here are constructed from validated state material,
        // so validate the host primitive once and use raw calls for the two
        // digests instead of re-walking ~160 bytes on every streaming update.
        _sx_host_revalidate()
        set sx_sh_inner_hash to _sx_host_sha256_raw(chain(_sx_state_pads_cache.inner, message))
        give back _sx_host_sha256_raw(chain(_sx_state_pads_cache.outer, sx_sh_inner_hash))
    end
    to _sx_state_tag(hash, buffer, length_total, work_blocks)
        // Proper keyed HMAC-SHA256 with a dedicated domain label, replacing the
        // previous secret-prefix SHA256(key || material) construction.
        set sx_st_mat to _sx_state_tag_material(hash, buffer, length_total, work_blocks)
        give back _sx_state_hmac(sx_st_mat)
    end
    to _sx_state_authentic(state)
        // States that have compressed blocks must carry a valid per-state
        // keyed authentication tag. Unprocessed states are already pinned to
        // the SHA-256 IV by _sx_state_guard.
        if state.work <= 0 then
            give back yes
        end
        if not ("auth" is in keys(state)) then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        set sx_sa_expected to _sx_state_tag(state.hash, state.buffer, state.length, state.work)
        if not _sx_bytes_equal_ct(sx_sa_expected, state.auth) then
            _sx_fail("state hash is inconsistent with the processed byte length")
        end
        give back yes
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
        _sx_bytes_list_guard(data, _sx_max_input_bytes, "block data")
        // Always start from a fresh list so a zero-block call cannot return a
        // state whose hash aliases the caller's (possibly reusable) input.
        set sx_pb_hash to chain([], hash)
        set sx_pb_offset to 0
        while sx_pb_offset + 64 <= length(data)
            set sx_pb_hash to _sx_compress_at_core(sx_pb_hash, data, sx_pb_offset)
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
        _sx_bytes_list_guard(message, _sx_max_input_bytes, "continuation message")
        set sx_dc_hash to initial_hash
        set sx_dc_offset to 0
        set sx_dc_len to length(message)
        while sx_dc_offset + 64 <= sx_dc_len
            set sx_dc_hash to _sx_compress_at_core(sx_dc_hash, message, sx_dc_offset)
            set sx_dc_offset to sx_dc_offset + 64
        end
        set sx_dc_rem to sx_dc_len - sx_dc_offset
        if sx_dc_offset is 0 then
            set sx_dc_tail to message
        else
            set sx_dc_tail to []
            while sx_dc_offset < sx_dc_len
                set sx_dc_tail to push(sx_dc_tail, message[sx_dc_offset])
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
        set sx_u_state to _sx_state_guard(state)
        // Authenticate the incoming state before touching untrusted input:
        // forged work>0 states must be rejected without paying for text/UTF-8
        // conversion, byte-list validation, or preflight scanning.
        set sx_u_verify_blocks to 0
        if sx_u_state.work > 0 then
            set sx_u_verify_blocks to _sx_state_tag_work_blocks(length(sx_u_state.buffer))
        end
        _sx_state_authentic(sx_u_state)
        // Cheap pre-conversion bounds: validate the container type and reject
        // inputs whose declared scalar/item count already blows the reachable
        // input or work budget, before UTF-8 conversion or byte-list validation.
        if not is_text(data) and not is_list(data) then
            _sx_fail("data must be text or a list of byte values")
        end
        set sx_u_declared_length to length(data)
        if sx_u_declared_length > _sx_max_input_bytes then
            _sx_fail("data must be at most " + to_text(_sx_max_input_bytes) + " bytes")
        end
        // Both Unicode scalar counts and byte-list item counts are lower bounds
        // on the encoded byte length, so a work-budget rejection here is valid
        // without materializing the incoming bytes.
        set sx_u_lower_length to sx_u_state.length + sx_u_declared_length
        _sx_require_work_blocks(_sx_blocks_for_bytes(sx_u_lower_length), "SHA-256 update")
        if sx_u_lower_length > _sx_max_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_input_bytes) + " bytes")
        end
        set sx_u_incoming to _sx_to_bytes_limited(data, _sx_max_input_bytes, "data")
        set sx_u_new_length to sx_u_state.length + length(sx_u_incoming)
        if sx_u_new_length > _sx_max_input_bytes then
            _sx_fail("total SHA-256 input length must not exceed " + to_text(_sx_max_input_bytes) + " bytes")
        end
        // sx_u_state was already validated and normalized by _sx_state_guard.
        set sx_u_work_before to sx_u_state.work
        set sx_u_buffered to length(sx_u_state.buffer) + length(sx_u_incoming)
        set sx_u_update_blocks to math.floor(sx_u_buffered / 64)
        set sx_u_remainder_len to sx_u_buffered % 64
        set sx_u_work_after to sx_u_work_before + sx_u_update_blocks
        // Charge every compression block this call can reach: the new full
        // blocks, the final padding blocks, verification of the incoming state
        // tag, and generation of the resulting state tag. Without the tag
        // charges a max-budget stream could force unaccounted HMAC work.
        set sx_u_reserved_blocks to _sx_blocks_for_bytes(sx_u_remainder_len) + sx_u_verify_blocks
        if sx_u_work_after > 0 then
            set sx_u_reserved_blocks to sx_u_reserved_blocks + _sx_state_tag_work_blocks(sx_u_remainder_len)
        end
        _sx_require_work_blocks(sx_u_work_after + sx_u_reserved_blocks, "SHA-256 update")
        set sx_u_buffer to chain(sx_u_state.buffer, sx_u_incoming)
        set sx_u_processed to _sx_process_blocks(sx_u_state.hash, sx_u_buffer)
        set sx_u_remaining to []
        set sx_u_index to sx_u_processed.consumed
        while sx_u_index < length(sx_u_buffer)
            set sx_u_remaining to push(sx_u_remaining, sx_u_buffer[sx_u_index])
            set sx_u_index to sx_u_index + 1
        end
        set sx_u_result to {hash: sx_u_processed.hash, buffer: sx_u_remaining, length: sx_u_new_length, work: sx_u_work_after}
        if sx_u_work_after > 0 then
            // Attach a per-state HMAC-SHA256 tag over the complete resulting
            // tuple. No global registry is needed, so unrelated streams can
            // never evict or invalidate this live state.
            set sx_u_result to {hash: sx_u_processed.hash, buffer: sx_u_remaining, length: sx_u_new_length, work: sx_u_work_after, auth: _sx_state_tag(sx_u_result.hash, sx_u_result.buffer, sx_u_result.length, sx_u_result.work)}
        end
        give back sx_u_result
    end
    to sha256_final(state)
        set sx_f_state to _sx_state_guard(state)
        // Authenticate before any padding/digest work so forged states fail
        // closed at the earliest possible point.
        set sx_f_verify_blocks to 0
        if sx_f_state.work > 0 then
            set sx_f_verify_blocks to _sx_state_tag_work_blocks(length(sx_f_state.buffer))
        end
        _sx_state_authentic(sx_f_state)
        _sx_require_work_blocks(sx_f_state.work + _sx_blocks_for_bytes(length(sx_f_state.buffer)) + sx_f_verify_blocks, "SHA-256 final")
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
        give back _sx_hash_bytes(sx_f_processed.hash)
    end
    to sha256_digest(data)
        // One-shot hashing delegates to the host `hash.sha256` primitive after
        // these budget checks. Every host call is charged at its exact block
        // count by the callers (_sx_blocks_for_bytes), so the 1,024-block cap
        // still bounds the work the host performs. Trust boundary: the budget
        // assumes the host primitive is the standard SHA-256; a host that
        // shadows `hash.sha256` with unbounded work would bypass this cap.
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
        give back _sx_host_sha256(sx_d_bytes)
    end
    to sha256_hex(data)
        give back hex.encode(sha256_digest(data))
    end
    to _hk_require_validation(total, label)
        if total > _hk_max_validation_bytes then
            _sx_fail(label + " input validation exceeds the aggregate validation budget of " + to_text(_hk_max_validation_bytes) + " bytes")
        end
        give back total
    end
    to _hk_text_bytes_preflighted(value, limit, label)
        // Convert text whose UTF-8 validity and byte length were already
        // preflighted by _sx_text_preflight. Host conversion failures and
        // round-trip mismatches still normalize to crypto_hkdf: errors.
        set hk_tbp_bytes to []
        set hk_tbp_ok to yes
        try
            set hk_tbp_bytes to bytes.from_text(value)
            if bytes.text(hk_tbp_bytes) is not value then
                set hk_tbp_ok to no
            end
        catch error of Runtime
            set hk_tbp_ok to no
        end
        if not hk_tbp_ok then
            _sx_fail(label + " must contain only valid Unicode scalar values")
        end
        if length(hk_tbp_bytes) > limit then
            _sx_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
        give back hk_tbp_bytes
    end
    to _hk_list_bytes(value, limit, label)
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
            set hk_lb_bytes to push(hk_lb_bytes, hk_lb_item)
            set hk_lb_index to hk_lb_index + 1
        end
        give back hk_lb_bytes
    end
    to _hk_field(value, label, context, charged)
        // Single-pass field preparation: validate shape, preflight text once,
        // charge the aggregate validation budget, then convert once. Returns
        // the byte list for the field; callers never re-preflight or re-scan.
        if not is_text(value) and not is_list(value) then
            _sx_fail(label + " must be text or a list of byte values")
        end
        if length(value) > _hk_max_input_bytes then
            _sx_fail(label + " must be at most " + to_text(_hk_max_input_bytes) + " bytes")
        end
        if is_text(value) then
            set hk_fl_bound to _sx_text_preflight(value, _hk_max_input_bytes, label)
            _hk_require_validation(charged + hk_fl_bound, context)
            give back _hk_text_bytes_preflighted(value, _hk_max_input_bytes, label)
        end
        set hk_fl_bound to length(value)
        _hk_require_validation(charged + hk_fl_bound, context)
        give back _hk_list_bytes(value, _hk_max_input_bytes, label)
    end
    to _hk_salt_field(salt, context, charged)
        if salt is nothing then
            set hk_sf_zeros to []
            set hk_sf_index to 0
            while hk_sf_index < _hk_hash_len_bytes
                set hk_sf_zeros to push(hk_sf_zeros, 0)
                set hk_sf_index to hk_sf_index + 1
            end
            give back hk_sf_zeros
        end
        give back _hk_field(salt, "salt", context, charged)
    end
    to _hk_info_field(info, context, charged)
        if info is nothing then
            give back []
        end
        give back _hk_field(info, "info", context, charged)
    end
    to _hk_require_length(value, label)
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
        set hk_fp_key to key_bytes
        if length(hk_fp_key) > 64 then
            set hk_fp_key to _sx_host_sha256(hk_fp_key)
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
        set hk_fh_inner to _sx_host_sha256(chain(pads.inner, message_bytes))
        give back _sx_host_sha256(chain(pads.outer, hk_fh_inner))
    end
    to _hk_hmac_sha256(key, message)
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
        _sx_bytes_list_guard(salt_bytes, _hk_max_input_bytes, "salt")
        _sx_bytes_list_guard(ikm_bytes, _hk_max_input_bytes, "ikm")
        give back _hk_hmac_sha256(salt_bytes, ikm_bytes)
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
        _sx_bytes_list_guard(prk_bytes, _hk_max_input_bytes, "prk")
        _sx_bytes_list_guard(info_bytes, _hk_max_input_bytes, "info")
        set hk_eb_okm to []
        if hk_eb_length is 0 then
            give back hk_eb_okm
        end
        _sx_require_work_blocks(_hk_expand_work_blocks(length(prk_bytes), length(info_bytes), hk_eb_length), "HKDF expand")
        set hk_eb_previous to []
        set hk_eb_counter to 1
        set hk_eb_pads to _hk_fast_pads(prk_bytes)
        while length(hk_eb_okm) < output_length
            if hk_eb_counter > 255 then
                _sx_fail("output length exceeds the RFC 5869 block counter limit")
            end
            set hk_eb_input to chain(hk_eb_previous, info_bytes)
            set hk_eb_input to push(hk_eb_input, hk_eb_counter)
            set hk_eb_previous to _hk_fast_hmac_padded(hk_eb_pads, hk_eb_input)
            set hk_eb_index to 0
            while hk_eb_index < length(hk_eb_previous) and length(hk_eb_okm) < output_length
                set hk_eb_okm to push(hk_eb_okm, hk_eb_previous[hk_eb_index])
                set hk_eb_index to hk_eb_index + 1
            end
            set hk_eb_counter to hk_eb_counter + 1
        end
        give back hk_eb_okm
    end
    to hkdf_extract(salt, ikm)
        set hk_e_ikm to _hk_field(ikm, "ikm", "HKDF extract", 0)
        set hk_e_salt to _hk_salt_field(salt, "HKDF extract", length(hk_e_ikm))
        give back _hk_extract_bytes(hk_e_salt, hk_e_ikm)
    end
    to hkdf_expand(prk, info, output_length)
        set hk_x_prk to _hk_field(prk, "prk", "HKDF expand", 0)
        if length(hk_x_prk) is 0 then
            _sx_fail("prk must not be empty")
        end
        if length(hk_x_prk) < _hk_min_prk_bytes then
            _sx_fail("prk must be at least " + to_text(_hk_min_prk_bytes) + " bytes (HashLen)")
        end
        set hk_x_info to _hk_info_field(info, "HKDF expand", length(hk_x_prk))
        set hk_x_length to _hk_require_length(output_length, "output length")
        give back _hk_expand_bytes(hk_x_prk, hk_x_info, hk_x_length)
    end
    to hkdf_derive(ikm, salt, info, output_length)
        set hk_d_ikm to _hk_field(ikm, "ikm", "HKDF derive", 0)
        set hk_d_salt to _hk_salt_field(salt, "HKDF derive", length(hk_d_ikm))
        set hk_d_info to _hk_info_field(info, "HKDF derive", length(hk_d_ikm) + length(hk_d_salt))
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
end
