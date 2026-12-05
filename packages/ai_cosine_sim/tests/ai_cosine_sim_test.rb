// Tests for the ai_cosine_sim package.

test "dot_product multiplies matching components and adds them"
    import ai_cosine_sim to C
    expect C.dot_product([1, 2, 3], [4, 5, 6]) to be 32
end

test "dot_product handles negative and fractional values"
    import ai_cosine_sim to C
    expect C.dot_product([1.5, -2, 0], [-4, 0.5, 7]) to be -7
end

test "dot_product of orthogonal vectors is zero"
    import ai_cosine_sim to C
    expect C.dot_product([1, 0], [0, 1]) to be 0
    expect C.dot_product([1, 0, 0], [0, 0, 1]) to be 0
end

test "dot_product is commutative"
    import ai_cosine_sim to C
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect C.dot_product(left, right) to be C.dot_product(right, left)
end

test "dot_product rejects vectors of different lengths"
    import ai_cosine_sim to C
    set caught to no
    try
        C.dot_product([1, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects a non-list argument"
    import ai_cosine_sim to C
    set caught to no
    try
        C.dot_product("vector", [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects a list with a non-number element"
    import ai_cosine_sim to C
    set caught to no
    try
        C.dot_product([1, "2"], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects an empty vector"
    import ai_cosine_sim to C
    set caught to no
    try
        C.dot_product([], [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vector_norm of a 3-4-5 triangle is five"
    import ai_cosine_sim to C
    expect C.vector_norm([3, 4]) to be 5
    expect C.vector_norm([-3, -4]) to be 5
end

test "vector_norm of unit vectors is one"
    import ai_cosine_sim to C
    expect C.vector_norm([1, 0, 0]) to be 1
    expect C.vector_norm([0, 1, 0]) to be 1
    expect C.vector_norm([0, 0, 1]) to be 1
end

test "vector_norm of the zero vector is zero"
    import ai_cosine_sim to C
    expect C.vector_norm([0, 0, 0]) to be 0
end

test "vector_norm uses every component"
    import ai_cosine_sim to C
    expect C.vector_norm([2, 3, 6]) to be 7
    expect math.abs(C.vector_norm([1, 1, 1]) - math.sqrt(3)) < 0.000000001 to be yes
end

test "vector_norm rejects an empty vector"
    import ai_cosine_sim to C
    set caught to no
    try
        C.vector_norm([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vector_norm rejects a non-list argument"
    import ai_cosine_sim to C
    set caught to no
    try
        C.vector_norm(5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vector_norm rejects a list with a non-number element"
    import ai_cosine_sim to C
    set caught to no
    try
        C.vector_norm([1, yes])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity of identical vectors is one"
    import ai_cosine_sim to C
    expect math.abs(C.cosine_similarity([1, 2, 3], [1, 2, 3]) - 1) < 0.000000001 to be yes
end

test "cosine_similarity of orthogonal vectors is zero"
    import ai_cosine_sim to C
    expect C.cosine_similarity([1, 0], [0, 1]) to be 0
    expect C.cosine_similarity([1, 0, 0], [0, 1, 0]) to be 0
end

test "cosine_similarity of opposite vectors is negative one"
    import ai_cosine_sim to C
    expect math.abs(C.cosine_similarity([1, 2], [-1, -2]) + 1) < 0.000000001 to be yes
end

test "cosine_similarity ignores magnitude"
    import ai_cosine_sim to C
    expect math.abs(C.cosine_similarity([1, 1], [10, 10]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([2, 0], [1, 1]) - math.sqrt(0.5)) < 0.000000001 to be yes
end

test "cosine_similarity is symmetric"
    import ai_cosine_sim to C
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect math.abs(C.cosine_similarity(left, right) - C.cosine_similarity(right, left)) < 0.000000001 to be yes
end

test "cosine_similarity rejects a zero vector"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity([0, 0], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects a zero vector on the right"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity([1, 2], [0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects vectors of different lengths"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity([1, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects a non-list argument"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity({x: 1, y: 2}, [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects a list with a non-number element"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity([1, 2], [1, nothing])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity does not modify its inputs"
    import ai_cosine_sim to C
    set left to [1, 2]
    set right to [3, 4]
    set score to C.cosine_similarity(left, right)
    expect left[0] to be 1
    expect left[1] to be 2
    expect right[0] to be 3
    expect right[1] to be 4
    expect math.abs(score - 0.9838699100999074) < 0.000000001 to be yes
end

test "rank_by_score orders most similar first"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]])
    expect length(results) to be 3
    expect results[0].index to be 1
    expect math.abs(results[0].score - 1) < 0.000000001 to be yes
    expect results[1].index to be 2
    expect math.abs(results[1].score - 0.6) < 0.000000001 to be yes
    expect results[2].index to be 0
    expect results[2].score to be 0
end

test "rank_by_score honours an explicit limit"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]], 2)
    expect length(results) to be 2
    expect results[0].index to be 1
    expect results[1].index to be 2
end

test "rank_by_score returns everything when the limit exceeds the corpus"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [[1, 0], [0, 1]], 10)
    expect length(results) to be 2
    expect results[0].index to be 0
    expect results[1].index to be 1
end

test "rank_by_score with zero returns an empty list"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [[1, 0], [0, 1]], 0)
    expect length(results) to be 0
end

test "rank_by_score with an empty corpus returns an empty list"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [])
    expect length(results) to be 0
end

test "rank_by_score keeps original order for tied scores"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [[1, 0], [1, 0], [0, 1]])
    expect results[0].index to be 0
    expect results[1].index to be 1
    expect results[2].index to be 2
end

test "rank_by_score returns copies of the candidate vectors"
    import ai_cosine_sim to C
    set original to [1, 0]
    set results to C.rank_by_score([1, 0], [original])
    expect results[0].vector[0] to be 1
    expect results[0].vector[1] to be 0
    expect results[0].index to be 0
end

test "rank_by_score ranks negative similarity last"
    import ai_cosine_sim to C
    set results to C.rank_by_score([1, 0], [[-1, 0], [0, 1], [1, 0]])
    expect results[0].index to be 2
    expect results[1].index to be 1
    expect results[2].index to be 0
    expect results[2].score to be -1
end

test "rank_by_score rejects a non-list corpus"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([1, 0], "corpus")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_by_score rejects an invalid candidate vector"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([1, 0], [[1, 0], [1, "0"]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_by_score rejects a zero vector candidate"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([1, 0], [[1, 0], [0, 0]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_by_score rejects an invalid query"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([], [[1, 0]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_by_score rejects a negative limit"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([1, 0], [[1, 0]], -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_by_score rejects a fractional limit"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([1, 0], [[1, 0]], 1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rank_by_score rejects a non-number limit"
    import ai_cosine_sim to C
    set caught to no
    try
        C.rank_by_score([1, 0], [[1, 0]], "one")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "a failed call leaves the module usable"
    import ai_cosine_sim to C
    set caught to no
    try
        C.cosine_similarity([0, 0], [1, 1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.dot_product([1, 2], [3, 4]) to be 11
    expect C.vector_norm([3, 4]) to be 5
    set results to C.rank_by_score([1, 0], [[1, 0], [0, 1]], 1)
    expect results[0].index to be 0
end
