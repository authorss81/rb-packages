// ai_cosine_sim — pure Redblue cosine similarity scoring and ranking.
//
// A vector is a non-empty list of numbers. Public functions validate their
// arguments, never modify them, and fail through Redblue's runtime assertion
// path so callers can recover with try/catch.
//
// Ported conventions:
//   NumPy dot / linalg.norm           BSD-3-Clause  https://numpy.org
//   scikit-learn cosine_similarity    BSD-3-Clause  https://scikit-learn.org

module ai_cosine_sim
    to _acs_fail(reason)
        assert(no, "ai_cosine_sim: " + reason)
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

    to _acs_clamp(value)
        if value > 1 then
            give back 1
        end
        if value < -1 then
            give back -1
        end
        give back value
    end

    to _acs_limit_value(value)
        if not is_number(value) then
            _acs_fail("limit must be a whole number")
        end
        if value < 0 then
            _acs_fail("limit must not be negative")
        end
        if value % 1 is not 0 then
            _acs_fail("limit must be a whole number")
        end
        give back value
    end

    to _acs_limit(options)
        if options is nothing then
            give back nothing
        end
        if is_number(options) then
            give back _acs_limit_value(options)
        end
        if is_record(options) then
            set acs_l_found to no
            set acs_l_value to nothing
            for each acs_l_name in ["limit", "top_k", "topk", "k"]
                if acs_l_name is in keys(options) then
                    if acs_l_found is no then
                        set acs_l_candidate to collections.field(options, acs_l_name)
                        if acs_l_candidate is not nothing then
                            set acs_l_value to acs_l_candidate
                            set acs_l_found to yes
                        end
                    end
                end
            end
            if acs_l_found is no then
                give back nothing
            end
            give back _acs_limit_value(acs_l_value)
        end
        _acs_fail("options must be a limit number or a record")
        give back nothing
    end

    to _acs_truncate(ranked, limit)
        if limit is nothing then
            give back ranked
        end
        if limit >= length(ranked) then
            give back ranked
        end
        set acs_t_out to []
        set acs_t_index to 0
        while acs_t_index < limit
            set acs_t_out to push(acs_t_out, ranked[acs_t_index])
            set acs_t_index to acs_t_index + 1
        end
        give back acs_t_out
    end

    to _acs_candidate_vector(candidate)
        if is_list(candidate) then
            give back _acs_vector(candidate)
        end
        if is_record(candidate) then
            for each acs_cv_name in ["vector", "embedding", "vec"]
                if acs_cv_name is in keys(candidate) then
                    set acs_cv_value to collections.field(candidate, acs_cv_name)
                    if acs_cv_value is not nothing then
                        give back _acs_vector(acs_cv_value)
                    end
                end
            end
            _acs_fail("candidate record must contain a vector field")
        end
        _acs_fail("candidate must be a vector or a record with a vector field")
        give back []
    end

    to _acs_score_candidate(candidate)
        if is_number(candidate) then
            give back {score: candidate, value: candidate}
        end
        if is_record(candidate) then
            if "score" is in keys(candidate) then
                set acs_sc_value to collections.field(candidate, "score")
                if not is_number(acs_sc_value) then
                    _acs_fail("candidate score must be a number")
                end
                give back {score: acs_sc_value, value: candidate}
            end
        end
        _acs_fail("scored candidate must be a number or a record with a score field")
        give back {}
    end

    to _acs_rank_scores(candidates, options)
        set acs_rs_limit to _acs_limit(options)
        if not is_list(candidates) then
            _acs_fail("candidates must be a list")
        end
        set acs_rs_candidates to []
        set acs_rs_index to 0
        for each acs_rs_candidate in candidates
            set acs_rs_scored to _acs_score_candidate(acs_rs_candidate)
            set acs_rs_item to {index: acs_rs_index, score: acs_rs_scored.score, neg: 0 - acs_rs_scored.score, value: acs_rs_scored.value}
            set acs_rs_candidates to push(acs_rs_candidates, acs_rs_item)
            set acs_rs_index to acs_rs_index + 1
        end
        set acs_rs_ranked to []
        for each acs_rs_sorted in sort(acs_rs_candidates, "neg")
            set acs_rs_out to {index: acs_rs_sorted.index, score: acs_rs_sorted.score, value: acs_rs_sorted.value}
            set acs_rs_ranked to push(acs_rs_ranked, acs_rs_out)
        end
        give back _acs_truncate(acs_rs_ranked, acs_rs_limit)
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
        if acs_nv_scale <= 1 then
            if acs_nv_scale * acs_nv_norm is 1 then
                give back acs_nv_vector
            end
        end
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

    to rank_by_score(query, candidates, options)
        if candidates is nothing then
            give back _acs_rank_scores(query, options)
        end
        if not is_list(candidates) then
            _acs_fail("candidates must be a list")
        end
        set acs_rbs_limit to _acs_limit(options)
        set acs_rbs_query to _acs_vector(query)
        if _acs_max_abs(acs_rbs_query) is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        if length(candidates) is 0 then
            give back []
        end
        set acs_rbs_candidates to []
        set acs_rbs_index to 0
        for each acs_rbs_candidate in candidates
            set acs_rbs_source to _acs_candidate_vector(acs_rbs_candidate)
            set acs_rbs_vector to normalize_vector(acs_rbs_source)
            set acs_rbs_score to cosine_similarity(acs_rbs_query, acs_rbs_source)
            set acs_rbs_item to {index: acs_rbs_index, score: acs_rbs_score, neg: 0 - acs_rbs_score, vector: acs_rbs_vector, value: acs_rbs_candidate}
            set acs_rbs_candidates to push(acs_rbs_candidates, acs_rbs_item)
            set acs_rbs_index to acs_rbs_index + 1
        end
        set acs_rbs_ranked to []
        for each acs_rbs_sorted in sort(acs_rbs_candidates, "neg")
            set acs_rbs_out to {index: acs_rbs_sorted.index, score: acs_rbs_sorted.score, vector: acs_rbs_sorted.vector, value: acs_rbs_sorted.value}
            set acs_rbs_ranked to push(acs_rbs_ranked, acs_rbs_out)
        end
        give back _acs_truncate(acs_rbs_ranked, acs_rbs_limit)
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

    to rank(query, candidates, options)
        give back rank_by_score(query, candidates, options)
    end

    export all
end
