// ai_cosine_sim — pure Redblue cosine similarity scorer.
//
// A vector is a non-empty list of numbers. The public functions validate their
// input, never modify their arguments, and fail through Redblue's own runtime
// assertion path so callers can recover with try/catch.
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
        set acs_vn_total to 0
        for each acs_vn_item in acs_vn_vector
            set acs_vn_total to acs_vn_total + acs_vn_item * acs_vn_item
        end
        give back math.sqrt(acs_vn_total)
    end

    to cosine_similarity(first, second)
        set acs_cs_pair to _acs_pair(first, second)
        set acs_cs_first to acs_cs_pair[0]
        set acs_cs_second to acs_cs_pair[1]
        set acs_cs_dot to 0
        set acs_cs_first_total to 0
        set acs_cs_second_total to 0
        set acs_cs_index to 0
        while acs_cs_index < length(acs_cs_first)
            set acs_cs_left to acs_cs_first[acs_cs_index]
            set acs_cs_right to acs_cs_second[acs_cs_index]
            set acs_cs_dot to acs_cs_dot + acs_cs_left * acs_cs_right
            set acs_cs_first_total to acs_cs_first_total + acs_cs_left * acs_cs_left
            set acs_cs_second_total to acs_cs_second_total + acs_cs_right * acs_cs_right
            set acs_cs_index to acs_cs_index + 1
        end
        if acs_cs_first_total is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        if acs_cs_second_total is 0 then
            _acs_fail("cosine similarity is undefined for a zero vector")
        end
        set acs_cs_score to acs_cs_dot / (math.sqrt(acs_cs_first_total) * math.sqrt(acs_cs_second_total))
        if acs_cs_score > 1 then
            set acs_cs_score to 1
        end
        if acs_cs_score < -1 then
            set acs_cs_score to -1
        end
        give back acs_cs_score
    end

    to _acs_rank_insert(ranked, candidate)
        set acs_ri_out to []
        set acs_ri_placed to no
        for each acs_ri_item in ranked
            if acs_ri_placed is no then
                if candidate.score > acs_ri_item.score then
                    set acs_ri_out to push(acs_ri_out, candidate)
                    set acs_ri_placed to yes
                end
            end
            set acs_ri_out to push(acs_ri_out, acs_ri_item)
        end
        if acs_ri_placed is no then
            set acs_ri_out to push(acs_ri_out, candidate)
        end
        give back acs_ri_out
    end

    to _acs_limit(value)
        if value is nothing then
            give back -1
        end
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

    to rank_by_score(query, vectors, limit)
        set acs_rbs_query to _acs_vector(query)
        if not is_list(vectors) then
            _acs_fail("candidates must be a list of vectors")
        end
        set acs_rbs_limit to _acs_limit(limit)
        set acs_rbs_ranked to []
        set acs_rbs_index to 0
        for each acs_rbs_vector in vectors
            set acs_rbs_candidate to _acs_vector(acs_rbs_vector)
            set acs_rbs_score to cosine_similarity(acs_rbs_query, acs_rbs_candidate)
            set acs_rbs_record to {index: acs_rbs_index, score: acs_rbs_score, vector: acs_rbs_candidate}
            set acs_rbs_ranked to _acs_rank_insert(acs_rbs_ranked, acs_rbs_record)
            set acs_rbs_index to acs_rbs_index + 1
        end
        if acs_rbs_limit < 0 then
            give back acs_rbs_ranked
        end
        if acs_rbs_limit >= length(acs_rbs_ranked) then
            give back acs_rbs_ranked
        end
        set acs_rbs_out to []
        set acs_rbs_position to 0
        while acs_rbs_position < acs_rbs_limit
            set acs_rbs_out to push(acs_rbs_out, acs_rbs_ranked[acs_rbs_position])
            set acs_rbs_position to acs_rbs_position + 1
        end
        give back acs_rbs_out
    end

    export all
end
