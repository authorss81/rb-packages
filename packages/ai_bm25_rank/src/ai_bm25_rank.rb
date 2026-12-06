module ai_bm25_rank
    constant DEFAULT_K1 to 1.5
    constant DEFAULT_B to 0.75
    constant SPLIT_PATTERN to "[^\\pL\\pN]+"
    constant NUMBER_PATTERN to "\\A\\pN+\\z"

    to _bm25_fail(reason)
        assert(no, "ai_bm25_rank: " + reason)
        give back nothing
    end

    to _bm25_options(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _bm25_fail("options must be a record when provided")
        end
        give back value
    end

    to _bm25_option(options, names, fallback)
        if is_record(options) then
            for each bm25_o_name in names
                if bm25_o_name is in keys(options) then
                    give back collections.field(options, bm25_o_name)
                end
            end
        end
        give back fallback
    end

    to _bm25_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _bm25_fail(label + " must be yes or no")
        give back no
    end

    to _bm25_lowercase(options)
        give back _bm25_yes_no(_bm25_option(options, ["lowercase", "lower"], yes), "lowercase")
    end

    to _bm25_keep_numbers(options)
        give back _bm25_yes_no(_bm25_option(options, ["keep_numbers", "keep_numeric"], yes), "keep_numbers")
    end

    to _bm25_min_length(options)
        set bm25_ml_value to _bm25_option(options, ["min_length", "min_len"], 1)
        if not is_number(bm25_ml_value) then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value % 1 is not 0 then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value < 0 then
            _bm25_fail("min_length must not be negative")
        end
        give back bm25_ml_value
    end

    to _bm25_stopwords(options, lower)
        set bm25_sw_raw to _bm25_option(options, ["stopwords", "stop_words", "stop"], [])
        if bm25_sw_raw is nothing then
            set bm25_sw_raw to []
        end
        if is_text(bm25_sw_raw) then
            set bm25_sw_raw to text.split(bm25_sw_raw, ",")
        end
        if not is_list(bm25_sw_raw) then
            _bm25_fail("stopwords must be text or a list of text")
        end
        set bm25_sw_out to []
        for each bm25_sw_item in bm25_sw_raw
            if not is_text(bm25_sw_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            set bm25_sw_word to text.trim(bm25_sw_item)
            if lower then
                set bm25_sw_word to lowercase(bm25_sw_word)
            end
            if bm25_sw_word is not "" then
                set bm25_sw_out to push(bm25_sw_out, bm25_sw_word)
            end
        end
        give back bm25_sw_out
    end

    to _bm25_raw_terms(value, label)
        if is_text(value) then
            give back regex.split(value, SPLIT_PATTERN)
        end
        if is_list(value) then
            set bm25_rt_out to []
            for each bm25_rt_item in value
                if not is_text(bm25_rt_item) then
                    _bm25_fail(label + " must be text or a list of text tokens")
                end
                set bm25_rt_out to push(bm25_rt_out, bm25_rt_item)
            end
            give back bm25_rt_out
        end
        _bm25_fail(label + " must be text or a list of text tokens")
        give back []
    end

    to _bm25_terms(value, options)
        set bm25_t_opts to _bm25_options(options)
        set bm25_t_lower to _bm25_lowercase(bm25_t_opts)
        set bm25_t_min to _bm25_min_length(bm25_t_opts)
        set bm25_t_numbers to _bm25_keep_numbers(bm25_t_opts)
        set bm25_t_stop to _bm25_stopwords(bm25_t_opts, bm25_t_lower)
        set bm25_t_raw to _bm25_raw_terms(value, "text")
        set bm25_t_out to []
        for each bm25_t_item in bm25_t_raw
            set bm25_t_token to text.trim(bm25_t_item)
            if bm25_t_lower then
                set bm25_t_token to lowercase(bm25_t_token)
            end
            if bm25_t_token is not "" then
                if length(bm25_t_token) >= bm25_t_min then
                    set bm25_t_keep to yes
                    if bm25_t_numbers is no then
                        if regex.is_match(bm25_t_token, NUMBER_PATTERN) then
                            set bm25_t_keep to no
                        end
                    end
                    if bm25_t_keep then
                        if not (bm25_t_token is in bm25_t_stop) then
                            set bm25_t_out to push(bm25_t_out, bm25_t_token)
                        end
                    end
                end
            end
        end
        give back bm25_t_out
    end

    to _bm25_unique(values)
        set bm25_u_out to []
        for each bm25_u_item in values
            if not (bm25_u_item is in bm25_u_out) then
                set bm25_u_out to push(bm25_u_out, bm25_u_item)
            end
        end
        give back bm25_u_out
    end

    to _bm25_tf_map(terms)
        set bm25_tf_counts to collections.defaultdict(0)
        for each bm25_tf_term in terms
            set bm25_tf_found to collections.get(bm25_tf_counts, bm25_tf_term)
            set bm25_tf_counts to collections.put(bm25_tf_counts, bm25_tf_term, bm25_tf_found.value + 1)
        end
        give back bm25_tf_counts
    end

    to _bm25_df_map(documents)
        set bm25_df_counts to collections.defaultdict(0)
        for each bm25_df_doc in documents
            set bm25_df_seen to []
            for each bm25_df_term in bm25_df_doc
                if not (bm25_df_term is in bm25_df_seen) then
                    set bm25_df_seen to push(bm25_df_seen, bm25_df_term)
                    set bm25_df_found to collections.get(bm25_df_counts, bm25_df_term)
                    set bm25_df_counts to collections.put(bm25_df_counts, bm25_df_term, bm25_df_found.value + 1)
                end
            end
        end
        give back bm25_df_counts
    end

    to _bm25_documents(corpus, options)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        set bm25_d_out to []
        for each bm25_d_item in corpus
            set bm25_d_out to push(bm25_d_out, _bm25_terms(bm25_d_item, options))
        end
        give back bm25_d_out
    end

    to _bm25_average_length(documents)
        if length(documents) is 0 then
            give back 0
        end
        set bm25_al_total to 0
        for each bm25_al_doc in documents
            set bm25_al_total to bm25_al_total + length(bm25_al_doc)
        end
        give back bm25_al_total / length(documents)
    end

    to _bm25_int(value, label)
        if not is_number(value) then
            _bm25_fail(label + " must be a whole number")
        end
        if value % 1 is not 0 then
            _bm25_fail(label + " must be a whole number")
        end
        give back value
    end

    to _bm25_idf_value(document_frequency, document_count)
        if document_count <= 0 then
            give back 0
        end
        set bm25_iv_ratio to (document_count - document_frequency + 0.5) / (document_frequency + 0.5)
        give back math.log(1 + bm25_iv_ratio)
    end

    to _bm25_k1(options)
        set bm25_k1_value to _bm25_option(options, ["k1"], DEFAULT_K1)
        if not is_number(bm25_k1_value) then
            _bm25_fail("k1 must be a number")
        end
        if bm25_k1_value < 0 then
            _bm25_fail("k1 must not be negative")
        end
        give back bm25_k1_value
    end

    to _bm25_b(options)
        set bm25_b_value to _bm25_option(options, ["b", "b_param"], DEFAULT_B)
        if not is_number(bm25_b_value) then
            _bm25_fail("b must be a number")
        end
        if bm25_b_value < 0 then
            _bm25_fail("b must be between 0 and 1")
        end
        if bm25_b_value > 1 then
            _bm25_fail("b must be between 0 and 1")
        end
        give back bm25_b_value
    end

    to _bm25_use_idf(options)
        give back _bm25_yes_no(_bm25_option(options, ["use_idf", "idf"], yes), "use_idf")
    end

    to _bm25_limit(options)
        set bm25_l_names to ["limit", "top_k", "topk"]
        set bm25_l_found to no
        set bm25_l_value to nothing
        if is_record(options) then
            for each bm25_l_name in bm25_l_names
                if bm25_l_name is in keys(options) then
                    if bm25_l_found is no then
                        set bm25_l_candidate to collections.field(options, bm25_l_name)
                        if bm25_l_candidate is not nothing then
                            set bm25_l_value to bm25_l_candidate
                            set bm25_l_found to yes
                        end
                    end
                end
            end
        end
        if bm25_l_found is no then
            give back nothing
        end
        if bm25_l_value is nothing then
            give back nothing
        end
        set bm25_l_int to _bm25_int(bm25_l_value, "limit")
        if bm25_l_int < 0 then
            _bm25_fail("limit must not be negative")
        end
        give back bm25_l_int
    end

    to _bm25_score_terms(query_terms, document_terms, document_frequency, document_count, average_length, k1, b, use_idf)
        set bm25_st_unique to _bm25_unique(query_terms)
        set bm25_st_tf to _bm25_tf_map(document_terms)
        set bm25_st_length to length(document_terms)
        set bm25_st_norm to 0
        if average_length > 0 then
            set bm25_st_norm to bm25_st_length / average_length
        end
        set bm25_st_base to 1 - b + b * bm25_st_norm
        set bm25_st_score to 0
        for each bm25_st_term in bm25_st_unique
            set bm25_st_tf_value to collections.get(bm25_st_tf, bm25_st_term).value
            if bm25_st_tf_value > 0 then
                set bm25_st_weight to 1
                if use_idf then
                    set bm25_st_df to collections.get(document_frequency, bm25_st_term).value
                    set bm25_st_weight to _bm25_idf_value(bm25_st_df, document_count)
                end
                set bm25_st_denominator to bm25_st_tf_value + k1 * bm25_st_base
                set bm25_st_score to bm25_st_score + bm25_st_weight * (bm25_st_tf_value * (k1 + 1)) / bm25_st_denominator
            end
        end
        give back bm25_st_score
    end

    to tokenize(value, options)
        give back _bm25_terms(value, options)
    end

    to term_freq(value, options)
        set bm25_tf_terms to _bm25_terms(value, options)
        set bm25_tf_counts to _bm25_tf_map(bm25_tf_terms)
        set bm25_tf_names to []
        set bm25_tf_values to []
        for each bm25_tf_entry in bm25_tf_counts.entries
            set bm25_tf_names to push(bm25_tf_names, bm25_tf_entry[0])
            set bm25_tf_values to push(bm25_tf_values, bm25_tf_entry[1])
        end
        give back collections.namedtuple(bm25_tf_names, bm25_tf_values)
    end

    to idf_from_counts(document_frequency, document_count)
        set bm25_ifc_df to _bm25_int(document_frequency, "document_frequency")
        set bm25_ifc_n to _bm25_int(document_count, "document_count")
        if bm25_ifc_df < 0 then
            _bm25_fail("document_frequency must not be negative")
        end
        if bm25_ifc_n < 0 then
            _bm25_fail("document_count must not be negative")
        end
        if bm25_ifc_df > bm25_ifc_n then
            _bm25_fail("document_frequency must not exceed document_count")
        end
        give back _bm25_idf_value(bm25_ifc_df, bm25_ifc_n)
    end

    to idf(term, documents, options)
        set bm25_i_opts to _bm25_options(options)
        if is_number(term) and is_number(documents) then
            _bm25_terms("", bm25_i_opts)
            give back idf_from_counts(term, documents)
        end
        set bm25_i_terms to _bm25_terms(term, bm25_i_opts)
        if not is_list(documents) then
            _bm25_fail("documents must be a list of documents")
        end
        set bm25_i_docs to _bm25_documents(documents, bm25_i_opts)
        if length(bm25_i_terms) is 0 then
            give back 0
        end
        if length(bm25_i_terms) is not 1 then
            _bm25_fail("idf term must contain exactly one token")
        end
        set bm25_i_count to length(bm25_i_docs)
        if bm25_i_count is 0 then
            give back 0
        end
        set bm25_i_df to _bm25_df_map(bm25_i_docs)
        set bm25_i_df_value to collections.get(bm25_i_df, bm25_i_terms[0]).value
        give back _bm25_idf_value(bm25_i_df_value, bm25_i_count)
    end

    to score_doc(query, document, corpus, options)
        set bm25_s_opts to _bm25_options(options)
        set bm25_s_k1 to _bm25_k1(bm25_s_opts)
        set bm25_s_b to _bm25_b(bm25_s_opts)
        set bm25_s_use_idf to _bm25_use_idf(bm25_s_opts)
        set bm25_s_query to _bm25_terms(query, bm25_s_opts)
        set bm25_s_document to _bm25_terms(document, bm25_s_opts)
        set bm25_s_docs to _bm25_documents(corpus, bm25_s_opts)
        set bm25_s_count to length(bm25_s_docs)
        if bm25_s_count is 0 then
            give back 0
        end
        set bm25_s_df to _bm25_df_map(bm25_s_docs)
        set bm25_s_average to _bm25_average_length(bm25_s_docs)
        give back _bm25_score_terms(bm25_s_query, bm25_s_document, bm25_s_df, bm25_s_count, bm25_s_average, bm25_s_k1, bm25_s_b, bm25_s_use_idf)
    end

    to rank_corpus(query, corpus, options)
        set bm25_r_opts to _bm25_options(options)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        set bm25_r_k1 to _bm25_k1(bm25_r_opts)
        set bm25_r_b to _bm25_b(bm25_r_opts)
        set bm25_r_use_idf to _bm25_use_idf(bm25_r_opts)
        set bm25_r_limit to _bm25_limit(bm25_r_opts)
        set bm25_r_query to _bm25_terms(query, bm25_r_opts)
        set bm25_r_docs to _bm25_documents(corpus, bm25_r_opts)
        set bm25_r_count to length(bm25_r_docs)
        if bm25_r_count is 0 then
            give back []
        end
        set bm25_r_df to _bm25_df_map(bm25_r_docs)
        set bm25_r_average to _bm25_average_length(bm25_r_docs)
        set bm25_r_candidates to []
        set bm25_r_index to 0
        while bm25_r_index < bm25_r_count
            set bm25_r_score to _bm25_score_terms(bm25_r_query, bm25_r_docs[bm25_r_index], bm25_r_df, bm25_r_count, bm25_r_average, bm25_r_k1, bm25_r_b, bm25_r_use_idf)
            set bm25_r_candidate to {index: bm25_r_index, score: bm25_r_score, neg: 0 - bm25_r_score, document: corpus[bm25_r_index]}
            set bm25_r_candidates to push(bm25_r_candidates, bm25_r_candidate)
            set bm25_r_index to bm25_r_index + 1
        end
        set bm25_r_ranked to []
        for each bm25_r_sorted in sort(bm25_r_candidates, "neg")
            set bm25_r_item to {index: bm25_r_sorted.index, score: bm25_r_sorted.score, document: bm25_r_sorted.document}
            set bm25_r_ranked to push(bm25_r_ranked, bm25_r_item)
        end
        if bm25_r_limit is nothing then
            give back bm25_r_ranked
        end
        if bm25_r_limit >= length(bm25_r_ranked) then
            give back bm25_r_ranked
        end
        set bm25_r_out to []
        set bm25_r_position to 0
        while bm25_r_position < bm25_r_limit
            set bm25_r_out to push(bm25_r_out, bm25_r_ranked[bm25_r_position])
            set bm25_r_position to bm25_r_position + 1
        end
        give back bm25_r_out
    end

    to tokenise(value, options)
        give back tokenize(value, options)
    end

    to term_frequencies(value, options)
        give back term_freq(value, options)
    end

    to inverse_document_frequency(term, documents, options)
        give back idf(term, documents, options)
    end

    to score_document(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to bm25_score(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to rank_documents(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    to rank(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    export all
end
