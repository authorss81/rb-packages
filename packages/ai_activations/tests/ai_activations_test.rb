// Tests for the ai_activations package.
test "relu returns positive inputs unchanged"
    import ai_activations to A
    expect A.relu(3) to be 3
    expect A.relu(0.25) to be 0.25
    expect A.relu(1000000) to be 1000000
end
test "relu clamps negative inputs and zero to zero"
    import ai_activations to A
    expect A.relu(-3) to be 0
    expect A.relu(-0.0001) to be 0
    expect A.relu(0) to be 0
end
test "relu applies elementwise to a vector"
    import ai_activations to A
    expect A.relu([-2, 0, 4]) to be [0, 0, 4]
    expect A.relu([1.5, -1.5]) to be [1.5, 0]
end
test "relu does not modify its input vector"
    import ai_activations to A
    set values to [-2, 0, 4]
    set activated to A.relu(values)
    expect values to be [-2, 0, 4]
    expect activated to be [0, 0, 4]
end
test "relu rejects non-numeric and empty inputs"
    import ai_activations to A
    set text_caught to no
    set empty_caught to no
    set mixed_caught to no
    set nothing_caught to no
    try
        A.relu("three")
    catch problem
        set text_caught to yes
    end
    try
        A.relu([])
    catch problem
        set empty_caught to yes
    end
    try
        A.relu([1, "2"])
    catch problem
        set mixed_caught to yes
    end
    try
        A.relu(nothing)
    catch problem
        set nothing_caught to yes
    end
    expect text_caught to be yes
    expect empty_caught to be yes
    expect mixed_caught to be yes
    expect nothing_caught to be yes
end
test "leaky_relu uses the default 0.01 slope"
    import ai_activations to A
    expect A.leaky_relu(2) to be 2
    expect A.leaky_relu(0) to be 0
    expect math.abs(A.leaky_relu(-2) - -0.02) < 0.000000000001 to be yes
    expect math.abs(A.leaky_relu(-100) - -1) < 0.000000000001 to be yes
end
test "leaky_relu accepts a custom slope"
    import ai_activations to A
    expect A.leaky_relu(4, 0.2) to be 4
    expect math.abs(A.leaky_relu(-4, 0.2) - -0.8) < 0.000000000001 to be yes
    expect math.abs(A.leaky_relu(-1, 0.5) - -0.5) < 0.000000000001 to be yes
end
test "leaky_relu applies elementwise to a vector"
    import ai_activations to A
    set activated to A.leaky_relu([-2, 3], 0.1)
    expect length(activated) to be 2
    expect math.abs(activated[0] - -0.2) < 0.000000000001 to be yes
    expect activated[1] to be 3
end
test "leaky_relu with a zero slope matches relu"
    import ai_activations to A
    expect A.leaky_relu(-5, 0) to be 0
    expect A.leaky_relu([-5, 5], 0) to be [0, 5]
end
test "leaky_relu rejects invalid slopes and inputs"
    import ai_activations to A
    set text_caught to no
    set negative_caught to no
    set input_caught to no
    set empty_caught to no
    try
        A.leaky_relu(-2, "slope")
    catch problem
        set text_caught to yes
    end
    try
        A.leaky_relu(-2, -0.5)
    catch problem
        set negative_caught to yes
    end
    try
        A.leaky_relu("two")
    catch problem
        set input_caught to yes
    end
    try
        A.leaky_relu([])
    catch problem
        set empty_caught to yes
    end
    expect text_caught to be yes
    expect negative_caught to be yes
    expect input_caught to be yes
    expect empty_caught to be yes
end
test "sigmoid maps zero to one half"
    import ai_activations to A
    expect A.sigmoid(0) to be 0.5
end
test "sigmoid stays bounded for very large finite inputs"
    import ai_activations to A
    expect A.sigmoid(1000) to be 1
    expect A.sigmoid(-1000) to be 0
    expect A.sigmoid(100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be 1
    expect A.sigmoid(-100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be 0
end
test "sigmoid is symmetric around zero"
    import ai_activations to A
    expect math.abs(A.sigmoid(2) + A.sigmoid(-2) - 1) < 0.000000000001 to be yes
    expect math.abs(A.sigmoid(7.5) + A.sigmoid(-7.5) - 1) < 0.000000000001 to be yes
end
test "sigmoid returns known values"
    import ai_activations to A
    expect math.abs(A.sigmoid(1) - 0.7310585786300049) < 0.000000000001 to be yes
    expect math.abs(A.sigmoid(-1) - 0.2689414213699951) < 0.000000000001 to be yes
end
test "sigmoid applies elementwise to a vector"
    import ai_activations to A
    set activated to A.sigmoid([0, 0])
    expect activated to be [0.5, 0.5]
    set mixed to A.sigmoid([1000, -1000])
    expect mixed to be [1, 0]
end
test "sigmoid rejects non-numeric and empty inputs"
    import ai_activations to A
    set text_caught to no
    set empty_caught to no
    set mixed_caught to no
    try
        A.sigmoid("zero")
    catch problem
        set text_caught to yes
    end
    try
        A.sigmoid([])
    catch problem
        set empty_caught to yes
    end
    try
        A.sigmoid([0, nothing])
    catch problem
        set mixed_caught to yes
    end
    expect text_caught to be yes
    expect empty_caught to be yes
    expect mixed_caught to be yes
end
test "tanh maps zero to zero and preserves sign"
    import ai_activations to A
    expect A.tanh(0) to be 0
    expect A.tanh(1) > 0 to be yes
    expect A.tanh(-1) < 0 to be yes
end
test "tanh approaches one and minus one for large inputs"
    import ai_activations to A
    expect A.tanh(1000) to be 1
    expect A.tanh(-1000) to be -1
    expect A.tanh(100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be 1
    expect A.tanh(-100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000) to be -1
end
test "tanh is an odd function"
    import ai_activations to A
    expect math.abs(A.tanh(1.5) + A.tanh(-1.5)) < 0.000000000001 to be yes
    expect math.abs(A.tanh(0.25) + A.tanh(-0.25)) < 0.000000000001 to be yes
end
test "tanh returns known values"
    import ai_activations to A
    expect math.abs(A.tanh(1) - 0.7615941559557649) < 0.000000000001 to be yes
    expect math.abs(A.tanh(-1) + 0.7615941559557649) < 0.000000000001 to be yes
end
test "tanh applies elementwise to a vector"
    import ai_activations to A
    set activated to A.tanh([0, 1000, -1000])
    expect activated to be [0, 1, -1]
end
test "tanh rejects non-numeric and empty inputs"
    import ai_activations to A
    set text_caught to no
    set empty_caught to no
    set mixed_caught to no
    try
        A.tanh("zero")
    catch problem
        set text_caught to yes
    end
    try
        A.tanh([])
    catch problem
        set empty_caught to yes
    end
    try
        A.tanh([0, [1]])
    catch problem
        set mixed_caught to yes
    end
    expect text_caught to be yes
    expect empty_caught to be yes
    expect mixed_caught to be yes
end
test "softmax of equal scores is uniform"
    import ai_activations to A
    set result to A.softmax([2, 2, 2, 2])
    expect length(result) to be 4
    set index to 0
    while index < length(result)
        expect math.abs(result[index] - 0.25) < 0.000000000001 to be yes
        set index to index + 1
    end
end
test "softmax returns a distribution that sums to one"
    import ai_activations to A
    set result to A.softmax([1, 2, 3])
    set total to 0
    for each item in result
        set total to total + item
    end
    expect math.abs(total - 1) < 0.000000000001 to be yes
end
test "softmax preserves the ranking of its inputs"
    import ai_activations to A
    set result to A.softmax([1, 3, 2])
    expect result[1] > result[2] to be yes
    expect result[2] > result[0] to be yes
end
test "softmax of a single score is one"
    import ai_activations to A
    expect A.softmax([5]) to be [1]
    expect A.softmax([-5]) to be [1]
end
test "softmax returns known values"
    import ai_activations to A
    set result to A.softmax([1, 2, 3])
    expect math.abs(result[0] - 0.09003057317038046) < 0.000000000001 to be yes
    expect math.abs(result[1] - 0.24472847105479764) < 0.000000000001 to be yes
    expect math.abs(result[2] - 0.6652409557748219) < 0.000000000001 to be yes
end
test "softmax is stable for large scores"
    import ai_activations to A
    set small to A.softmax([0, 1, 2])
    set large to A.softmax([1000, 1001, 1002])
    expect math.abs(large[0] - small[0]) < 0.000000000001 to be yes
    expect math.abs(large[1] - small[1]) < 0.000000000001 to be yes
    expect math.abs(large[2] - small[2]) < 0.000000000001 to be yes
end
test "softmax is stable across extreme magnitudes"
    import ai_activations to A
    expect A.softmax([-100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000, 100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000]) to be [0, 1]
    expect A.softmax([100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000, 100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000]) to be [0.5, 0.5]
end
test "softmax does not modify its input"
    import ai_activations to A
    set scores to [1, 2, 3]
    set result to A.softmax(scores)
    expect scores to be [1, 2, 3]
    expect length(result) to be 3
end
test "softmax rejects empty, non-list, and non-numeric inputs"
    import ai_activations to A
    set empty_caught to no
    set text_caught to no
    set number_caught to no
    set mixed_caught to no
    try
        A.softmax([])
    catch problem
        set empty_caught to yes
    end
    try
        A.softmax("scores")
    catch problem
        set text_caught to yes
    end
    try
        A.softmax(3)
    catch problem
        set number_caught to yes
    end
    try
        A.softmax([1, "2"])
    catch problem
        set mixed_caught to yes
    end
    expect empty_caught to be yes
    expect text_caught to be yes
    expect number_caught to be yes
    expect mixed_caught to be yes
end
test "argmax returns the index of the maximum value"
    import ai_activations to A
    expect A.argmax([1, 3, 2]) to be 1
    expect A.argmax([10, 20, 30, 40]) to be 3
    expect A.argmax([0.5, 0.25, 0.75]) to be 2
end
test "argmax breaks ties with the lowest index"
    import ai_activations to A
    expect A.argmax([3, 3, 1]) to be 0
    expect A.argmax([1, 3, 3, 2]) to be 1
    expect A.argmax([2, 2, 2]) to be 0
end
test "argmax handles negative and single-element inputs"
    import ai_activations to A
    expect A.argmax([-5, -2, -9]) to be 1
    expect A.argmax([-100, -200]) to be 0
    expect A.argmax([7]) to be 0
end
test "argmax rejects empty, non-list, and non-numeric inputs"
    import ai_activations to A
    set empty_caught to no
    set text_caught to no
    set number_caught to no
    set mixed_caught to no
    try
        A.argmax([])
    catch problem
        set empty_caught to yes
    end
    try
        A.argmax("scores")
    catch problem
        set text_caught to yes
    end
    try
        A.argmax(3)
    catch problem
        set number_caught to yes
    end
    try
        A.argmax([1, yes])
    catch problem
        set mixed_caught to yes
    end
    expect empty_caught to be yes
    expect text_caught to be yes
    expect number_caught to be yes
    expect mixed_caught to be yes
end
test "a failed call leaves the module usable"
    import ai_activations to A
    set caught to no
    try
        A.softmax([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect A.relu(-1) to be 0
    expect A.sigmoid(0) to be 0.5
    expect A.argmax([1, 5, 3]) to be 1
    expect A.softmax([0, 0]) to be [0.5, 0.5]
end
