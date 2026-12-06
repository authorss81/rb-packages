// ai_cosine_similarity — pure Redblue vector cosine similarity.
//
// A vector is a non-empty list of numbers. The public functions validate their
// input, never modify their arguments, and fail through Redblue's own runtime
// assertion path so callers can recover with try/catch.
//
// Ported conventions:
//   NumPy dot / linalg.norm           BSD-3-Clause  https://numpy.org
//   scikit-learn cosine_similarity    BSD-3-Clause  https://scikit-learn.org

module ai_cosine_similarity
    to _acs_fail(reason)
        assert(no, "ai_cosine_similarity: " + reason)
        give back nothing
    end

    to _acs_is_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each acs_iv_item in value
            if not is_number(acs_iv_item) then
                give back no
            end
        end
        give back yes
    end

    to _acs_vector(value)
        if not _acs_is_vector(value) then
            _acs_fail("vector must be a non-empty list of numbers")
        end
        set acs_v_copy to []
        for each acs_v_item in value
            set acs_v_copy to push(acs_v_copy, acs_v_item)
        end
        give back acs_v_copy
    end

    to _acs_pair(first, second)
        set acs_p_first to _acs_vector(first)
        set acs_p_second to _acs_vector(second)
        if length(acs_p_first) is not length(acs_p_second) then
            _acs_fail("vectors must have equal length")
        end
        give back [acs_p_first, acs_p_second]
    end

    to _acs_clamp(value)
        if value > 1 then
            give back 1
        end
        if value < -1 then
            give back -1
        end
        give back value
    end

    to dot_product(first, second)
        set acs_dp_pair to _acs_pair(first, second)
        set acs_dp_first to acs_dp_pair[0]
        set acs_dp_second to acs_dp_pair[1]
        set acs_dp_total to 0
        set acs_dp_index to 0
        while acs_dp_index < length(acs_dp_first)
            set acs_dp_total to acs_dp_total + acs_dp_first[acs_dp_index] * acs_dp_second[acs_dp_index]
            set acs_dp_index to acs_dp_index + 1
        end
        give back acs_dp_total
    end

    to _acs_max_abs(vector)
        set acs_ma_scale to 0
        for each acs_ma_item in vector
            set acs_ma_abs to math.abs(acs_ma_item)
            if acs_ma_abs > acs_ma_scale then
                set acs_ma_scale to acs_ma_abs
            end
        end
        give back acs_ma_scale
    end

    to vector_norm(vector)
        set acs_vn_vector to _acs_vector(vector)
        set acs_vn_scale to _acs_max_abs(acs_vn_vector)
        if acs_vn_scale is 0 then
            give back 0
        end
        set acs_vn_total to 0
        for each acs_vn_item in acs_vn_vector
            set acs_vn_scaled to acs_vn_item / acs_vn_scale
            set acs_vn_total to acs_vn_total + acs_vn_scaled * acs_vn_scaled
        end
        give back acs_vn_scale * math.sqrt(acs_vn_total)
    end

    to normalize_vector(vector)
        set acs_nv_vector to _acs_vector(vector)
        set acs_nv_scale to _acs_max_abs(acs_nv_vector)
        if acs_nv_scale is 0 then
            _acs_fail("cannot normalize a zero vector")
        end
        set acs_nv_total to 0
        for each acs_nv_item in acs_nv_vector
            set acs_nv_scaled to acs_nv_item / acs_nv_scale
            set acs_nv_total to acs_nv_total + acs_nv_scaled * acs_nv_scaled
        end
        set acs_nv_norm to math.sqrt(acs_nv_total)
        set acs_nv_out to []
        for each acs_nv_item in acs_nv_vector
            set acs_nv_scaled to acs_nv_item / acs_nv_scale
            set acs_nv_out to push(acs_nv_out, acs_nv_scaled / acs_nv_norm)
        end
        give back acs_nv_out
    end

    to cosine_similarity(first, second)
        set acs_cs_pair to _acs_pair(first, second)
        set acs_cs_first to acs_cs_pair[0]
        set acs_cs_second to acs_cs_pair[1]
        set acs_cs_first_scale to _acs_max_abs(acs_cs_first)
        set acs_cs_second_scale to _acs_max_abs(acs_cs_second)
        if acs_cs_first_scale is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        if acs_cs_second_scale is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        set acs_cs_dot to 0
        set acs_cs_first_total to 0
        set acs_cs_second_total to 0
        set acs_cs_index to 0
        while acs_cs_index < length(acs_cs_first)
            set acs_cs_left to acs_cs_first[acs_cs_index] / acs_cs_first_scale
            set acs_cs_right to acs_cs_second[acs_cs_index] / acs_cs_second_scale
            set acs_cs_dot to acs_cs_dot + acs_cs_left * acs_cs_right
            set acs_cs_first_total to acs_cs_first_total + acs_cs_left * acs_cs_left
            set acs_cs_second_total to acs_cs_second_total + acs_cs_right * acs_cs_right
            set acs_cs_index to acs_cs_index + 1
        end
        set acs_cs_score to acs_cs_dot / (math.sqrt(acs_cs_first_total) * math.sqrt(acs_cs_second_total))
        give back _acs_clamp(acs_cs_score)
    end

    to dot(first, second)
        give back dot_product(first, second)
    end

    to norm(vector)
        give back vector_norm(vector)
    end

    to normalize(vector)
        give back normalize_vector(vector)
    end

    to cosine(first, second)
        give back cosine_similarity(first, second)
    end

    export all
end
