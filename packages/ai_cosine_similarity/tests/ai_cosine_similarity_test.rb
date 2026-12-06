// Tests for the ai_cosine_similarity package.

test "dot_product multiplies matching components and adds them"
    import ai_cosine_similarity to C
    expect C.dot_product([1, 2, 3], [4, 5, 6]) to be 32
end

test "dot_product handles negative and fractional values"
    import ai_cosine_similarity to C
    expect C.dot_product([1.5, -2, 0], [-4, 0.5, 7]) to be -7
end

test "dot_product of orthogonal vectors is zero"
    import ai_cosine_similarity to C
    expect C.dot_product([1, 0], [0, 1]) to be 0
    expect C.dot_product([1, 0, 0], [0, 0, 1]) to be 0
end

test "dot_product of a single component multiplies scalars"
    import ai_cosine_similarity to C
    expect C.dot_product([7], [-3]) to be -21
end

test "dot_product is commutative"
    import ai_cosine_similarity to C
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect C.dot_product(left, right) to be C.dot_product(right, left)
end

test "dot_product rejects vectors of different lengths"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.dot_product([1, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects a non-list argument"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.dot_product("vector", [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects a list with a non-number element"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.dot_product([1, "2"], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "dot_product rejects an empty vector"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.dot_product([], [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vector_norm of a 3-4-5 triangle is five"
    import ai_cosine_similarity to C
    expect C.vector_norm([3, 4]) to be 5
    expect C.vector_norm([-3, -4]) to be 5
end

test "vector_norm of unit vectors is one"
    import ai_cosine_similarity to C
    expect C.vector_norm([1, 0, 0]) to be 1
    expect C.vector_norm([0, 1, 0]) to be 1
    expect C.vector_norm([0, 0, 1]) to be 1
end

test "vector_norm of the zero vector is zero"
    import ai_cosine_similarity to C
    expect C.vector_norm([0, 0, 0]) to be 0
end

test "vector_norm uses every component"
    import ai_cosine_similarity to C
    expect C.vector_norm([2, 3, 6]) to be 7
    expect math.abs(C.vector_norm([1, 1, 1]) - math.sqrt(3)) < 0.000000001 to be yes
end

test "vector_norm is always non-negative for mixed signs"
    import ai_cosine_similarity to C
    expect C.vector_norm([-2, 3, -6]) to be 7
    expect C.vector_norm([-5]) to be 5
end

test "vector_norm rejects an empty vector"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.vector_norm([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vector_norm rejects a non-list argument"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.vector_norm(5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "vector_norm rejects a list with a non-number element"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.vector_norm([1, yes])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vector returns a unit vector"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([3, 4])
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
    expect math.abs(unit[1] - 0.8) < 0.000000001 to be yes
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
end

test "normalize_vector preserves direction for negative vectors"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([-3, 0])
    expect math.abs(unit[0] + 1) < 0.000000001 to be yes
    expect unit[1] to be 0
end

test "normalize_vector of an already unit vector is unchanged"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([1, 0, 0])
    expect unit[0] to be 1
    expect unit[1] to be 0
    expect unit[2] to be 0
end

test "normalize_vector handles high dimensional input"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([1, 1, 1, 1])
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
    expect length(unit) to be 4
end

test "normalize_vector does not modify its input"
    import ai_cosine_similarity to C
    set original to [3, 4]
    set unit to C.normalize_vector(original)
    expect original[0] to be 3
    expect original[1] to be 4
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
end

test "normalize_vector rejects the zero vector"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.normalize_vector([0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vector rejects an empty vector"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.normalize_vector([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vector rejects a non-list argument"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.normalize_vector(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "normalize_vector rejects a list with a non-number element"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.normalize_vector([1, [2]])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity of identical vectors is one"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([1, 2, 3], [1, 2, 3]) - 1) < 0.000000001 to be yes
end

test "cosine_similarity of orthogonal vectors is zero"
    import ai_cosine_similarity to C
    expect C.cosine_similarity([1, 0], [0, 1]) to be 0
    expect C.cosine_similarity([1, 0, 0], [0, 1, 0]) to be 0
end

test "cosine_similarity of opposite vectors is negative one"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([1, 2], [-1, -2]) + 1) < 0.000000001 to be yes
end

test "cosine_similarity ignores magnitude"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([1, 1], [10, 10]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([2, 0], [1, 1]) - math.sqrt(0.5)) < 0.000000001 to be yes
end

test "cosine_similarity is symmetric"
    import ai_cosine_similarity to C
    set left to [2, -3, 5]
    set right to [-7, 11, 13]
    expect math.abs(C.cosine_similarity(left, right) - C.cosine_similarity(right, left)) < 0.000000001 to be yes
end

test "cosine_similarity of a single component is its sign product"
    import ai_cosine_similarity to C
    expect C.cosine_similarity([5], [9]) to be 1
    expect C.cosine_similarity([5], [-9]) to be -1
end

test "cosine_similarity stays within minus one and one"
    import ai_cosine_similarity to C
    set score to C.cosine_similarity([0.1, 0.2, 0.3], [-0.3, 0.2, 0.1])
    expect score <= 1 to be yes
    expect score >= -1 to be yes
end

test "cosine_similarity rejects a zero vector"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity([0, 0], [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects a zero vector on the right"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity([1, 2], [0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects vectors of different lengths"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity([1, 2], [1, 2, 3])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects a non-list argument"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity({x: 1, y: 2}, [1, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects a list with a non-number element"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity([1, 2], [1, nothing])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity rejects an empty vector"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity([], [])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "cosine_similarity does not modify its inputs"
    import ai_cosine_similarity to C
    set left to [1, 2]
    set right to [3, 4]
    set score to C.cosine_similarity(left, right)
    expect left[0] to be 1
    expect left[1] to be 2
    expect right[0] to be 3
    expect right[1] to be 4
    expect math.abs(score - 0.9838699100999074) < 0.000000001 to be yes
end

test "vector_norm is stable for very large finite magnitudes"
    import ai_cosine_similarity to C
    set expected to math.sqrt(2) * 1e200
    set actual to C.vector_norm([1e200, 1e200])
    expect math.abs(actual - expected) / expected < 0.000000000001 to be yes
end

test "vector_norm is stable for very small finite magnitudes"
    import ai_cosine_similarity to C
    set expected to math.sqrt(2) * 1e-200
    set actual to C.vector_norm([1e-200, 1e-200])
    expect math.abs(actual - expected) / expected < 0.000000000001 to be yes
end

test "normalize_vector handles very large finite magnitudes"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([1e200, 1e200])
    expect math.abs(unit[0] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(unit[1] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
end

test "normalize_vector handles very small finite magnitudes"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([1e-200, 1e-200])
    expect math.abs(unit[0] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(unit[1] - math.sqrt(0.5)) < 0.000000001 to be yes
    expect math.abs(C.vector_norm(unit) - 1) < 0.000000001 to be yes
end

test "normalize_vector does not treat a mixed underflow vector as zero"
    import ai_cosine_similarity to C
    set unit to C.normalize_vector([0, 1e-200])
    expect unit[0] to be 0
    expect math.abs(unit[1] - 1) < 0.000000001 to be yes
end

test "cosine_similarity handles very large finite magnitudes"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([1e200, 1e200], [1e200, 1e200]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e200, 1e200], [-1e200, -1e200]) + 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e200, 0], [0, 1e200])) < 0.000000001 to be yes
end

test "cosine_similarity handles very small finite magnitudes"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([1e-200, 1e-200], [1e-200, 1e-200]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e-200, 1e-200], [-1e-200, -1e-200]) + 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e-200, 0], [0, 1e-200])) < 0.000000001 to be yes
end

test "cosine_similarity handles vectors with very different finite scales"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([1e200, 1e200], [1e-200, 1e-200]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e-200, 1e-200], [-1e200, -1e200]) + 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([1e200, 0], [0, 1e-200])) < 0.000000001 to be yes
end

test "cosine_similarity does not treat a mixed underflow vector as zero"
    import ai_cosine_similarity to C
    expect math.abs(C.cosine_similarity([0, 1e-200], [0, 1e-200]) - 1) < 0.000000001 to be yes
    expect math.abs(C.cosine_similarity([0, 1e-200], [0, 2e-200]) - 1) < 0.000000001 to be yes
end

test "exact zero vectors still raise for normalize and cosine"
    import ai_cosine_similarity to C
    set normalize_caught to no
    try
        C.normalize_vector([0, 0])
    catch problem
        set normalize_caught to yes
    end
    expect normalize_caught to be yes
    set cosine_caught to no
    try
        C.cosine_similarity([0, 0], [0, 0])
    catch problem
        set cosine_caught to yes
    end
    expect cosine_caught to be yes
end

test "aliases delegate to the canonical functions"
    import ai_cosine_similarity to C
    expect C.dot([1, 2], [3, 4]) to be 11
    expect C.norm([3, 4]) to be 5
    expect math.abs(C.cosine([1, 0], [1, 0]) - 1) < 0.000000001 to be yes
    set unit to C.normalize([3, 4])
    expect math.abs(unit[0] - 0.6) < 0.000000001 to be yes
end

test "a failed call leaves the module usable"
    import ai_cosine_similarity to C
    set caught to no
    try
        C.cosine_similarity([0, 0], [1, 1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.dot_product([1, 2], [3, 4]) to be 11
    expect C.vector_norm([3, 4]) to be 5
    set unit to C.normalize_vector([0, 5])
    expect unit[0] to be 0
    expect math.abs(unit[1] - 1) < 0.000000001 to be yes
end
