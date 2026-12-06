test "new builds a quaternion record from four numbers"
    import quaternion to Q
    set q to Q.new(1, 2, 3, 4)
    expect is_record(q) to be yes
    expect q.w to be 1
    expect q.x to be 2
    expect q.y to be 3
    expect q.z to be 4
end

test "new accepts negative and fractional parts"
    import quaternion to Q
    set q to Q.new(-1.5, 0, 2.25, -0.5)
    expect q.w to be -1.5
    expect q.x to be 0
    expect q.y to be 2.25
    expect q.z to be -0.5
end

test "new honors the imaginary unit ordering w x y z"
    import quaternion to Q
    set q to Q.new(0, 1, 0, 0)
    expect q.w to be 0
    expect q.x to be 1
    expect q.y to be 0
    expect q.z to be 0
end

test "identity is the multiplicative unit"
    import quaternion to Q
    set q to Q.identity()
    expect q.w to be 1
    expect q.x to be 0
    expect q.y to be 0
    expect q.z to be 0
end

test "conjugate flips the signs of the vector parts"
    import quaternion to Q
    set c to Q.conjugate(Q.new(1, 2, -3, 4))
    expect c.w to be 1
    expect c.x to be -2
    expect c.y to be 3
    expect c.z to be -4
end

test "conjugate leaves a purely real quaternion unchanged"
    import quaternion to Q
    expect Q.same(Q.conjugate(Q.new(7, 0, 0, 0)), Q.new(7, 0, 0, 0)) to be yes
end

test "conjugate is its own inverse"
    import quaternion to Q
    set q to Q.new(-2, 5, -7, 11)
    expect Q.same(Q.conjugate(Q.conjugate(q)), q) to be yes
end

test "conjugate accepts a four-element list"
    import quaternion to Q
    set c to Q.conjugate([1, 2, 3, 4])
    expect c.w to be 1
    expect c.x to be -2
    expect c.y to be -3
    expect c.z to be -4
end

test "multiply by identity on the right leaves a quaternion unchanged"
    import quaternion to Q
    set q to Q.new(3, -4, 5, -6)
    expect Q.same(Q.multiply(q, Q.identity()), q) to be yes
end

test "multiply by identity on the left leaves a quaternion unchanged"
    import quaternion to Q
    set q to Q.new(3, -4, 5, -6)
    expect Q.same(Q.multiply(Q.identity(), q), q) to be yes
end

test "multiply of the imaginary unit i with j gives k"
    import quaternion to Q
    set product to Q.multiply(Q.new(0, 1, 0, 0), Q.new(0, 0, 1, 0))
    expect product.w to be 0
    expect product.x to be 0
    expect product.y to be 0
    expect product.z to be 1
end

test "multiply of j with i gives negative k"
    import quaternion to Q
    set product to Q.multiply(Q.new(0, 0, 1, 0), Q.new(0, 1, 0, 0))
    expect product.w to be 0
    expect product.x to be 0
    expect product.y to be 0
    expect product.z to be -1
end

test "multiply of i with itself gives minus one"
    import quaternion to Q
    set product to Q.multiply(Q.new(0, 1, 0, 0), Q.new(0, 1, 0, 0))
    expect product.w to be -1
    expect product.x to be 0
    expect product.y to be 0
    expect product.z to be 0
end

test "multiply of j with j and k with k also gives minus one"
    import quaternion to Q
    set jj to Q.multiply(Q.new(0, 0, 1, 0), Q.new(0, 0, 1, 0))
    set kk to Q.multiply(Q.new(0, 0, 0, 1), Q.new(0, 0, 0, 1))
    expect jj.w to be -1
    expect jj.x to be 0
    expect jj.y to be 0
    expect jj.z to be 0
    expect kk.w to be -1
    expect kk.x to be 0
    expect kk.y to be 0
    expect kk.z to be 0
end

test "multiply follows the Hamilton product for general quaternions"
    import quaternion to Q
    set product to Q.multiply(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8))
    expect product.w to be -60
    expect product.x to be 12
    expect product.y to be 30
    expect product.z to be 24
end

test "multiply is associative for integer quaternions"
    import quaternion to Q
    set a to Q.new(1, 2, 3, 4)
    set b to Q.new(-2, 5, 0, 7)
    set c to Q.new(3, -1, 2, 1)
    set left to Q.multiply(Q.multiply(a, b), c)
    set right to Q.multiply(a, Q.multiply(b, c))
    expect Q.same(left, right) to be yes
end

test "multiply distributes over add"
    import quaternion to Q
    set a to Q.new(1, -2, 3, 4)
    set b to Q.new(5, 6, -7, 8)
    set c to Q.new(-9, 10, 11, 12)
    set left to Q.multiply(a, Q.add(b, c))
    set right to Q.add(Q.multiply(a, b), Q.multiply(a, c))
    expect Q.same(left, right) to be yes
end

test "multiply accepts four-element list quaternions"
    import quaternion to Q
    set product to Q.multiply([1, 2, 3, 4], [5, 6, 7, 8])
    expect product.w to be -60
    expect product.x to be 12
    expect product.y to be 30
    expect product.z to be 24
    set mixed to Q.multiply([1, 2, 3, 4], Q.new(5, 6, 7, 8))
    expect mixed.w to be -60
end

test "norm of a 3-4 quaternion is five"
    import quaternion to Q
    expect Q.norm(Q.new(0, 3, 4, 0)) to be 5
end

test "norm includes the real part"
    import quaternion to Q
    expect Q.norm(Q.new(1, 2, 2, 4)) to be 5
end

test "norm of a unit quaternion is one"
    import quaternion to Q
    expect Q.norm(Q.identity()) to be 1
    expect Q.norm(Q.new(0, 0, 0, -1)) to be 1
end

test "norm of zero is zero"
    import quaternion to Q
    expect Q.norm(Q.new(0, 0, 0, 0)) to be 0
end

test "norm squares negative parts"
    import quaternion to Q
    expect Q.norm(Q.new(-1, -2, -2, -4)) to be 5
end

test "norm_squared returns the squared magnitude without a square root"
    import quaternion to Q
    expect Q.norm_squared(Q.new(1, 2, 2, 4)) to be 25
    expect Q.norm_squared(Q.new(0, 0, 0, 0)) to be 0
end

test "normalize scales a quaternion to unit length"
    import quaternion to Q
    set n to Q.normalize(Q.new(1, 2, 2, 4))
    expect math.abs(Q.norm(n) - 1) < 0.000000001 to be yes
    expect math.abs(n.w - 0.2) < 0.000000001 to be yes
    expect math.abs(n.x - 0.4) < 0.000000001 to be yes
    expect math.abs(n.y - 0.4) < 0.000000001 to be yes
    expect math.abs(n.z - 0.8) < 0.000000001 to be yes
end

test "normalize leaves a unit quaternion unchanged"
    import quaternion to Q
    set q to Q.new(0, 1, 0, 0)
    expect Q.same(Q.normalize(q), q) to be yes
end

test "normalize keeps the direction of negative quaternions"
    import quaternion to Q
    set n to Q.normalize(Q.new(-3, 0, 0, 0))
    expect n.w to be -1
    expect n.x to be 0
    expect n.y to be 0
    expect n.z to be 0
end

test "normalize accepts a four-element list"
    import quaternion to Q
    set n to Q.normalize([0, 0, 0, 5])
    expect n.w to be 0
    expect n.x to be 0
    expect n.y to be 0
    expect n.z to be 1
end

test "normalize rejects the zero quaternion"
    import quaternion to Q
    set caught to no
    try
        set n to Q.normalize(Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "norm is multiplicative"
    import quaternion to Q
    set a to Q.new(1, 2, 3, 4)
    set b to Q.new(5, 6, 7, 8)
    set expected to Q.norm(a) * Q.norm(b)
    expect math.abs(Q.norm(Q.multiply(a, b)) - expected) < 0.000000001 to be yes
end

test "a quaternion times its conjugate has squared norm as the real part"
    import quaternion to Q
    set q to Q.new(1, 2, 3, 4)
    set product to Q.multiply(q, Q.conjugate(q))
    expect product.w to be 30
    expect math.abs(product.x) < 0.000000001 to be yes
    expect math.abs(product.y) < 0.000000001 to be yes
    expect math.abs(product.z) < 0.000000001 to be yes
end

test "multiply by the inverse gives identity"
    import quaternion to Q
    set q to Q.new(1, 2, 3, 4)
    expect Q.close(Q.multiply(q, Q.inverse(q)), Q.identity(), 0.000000001) to be yes
    expect Q.close(Q.multiply(Q.inverse(q), q), Q.identity(), 0.000000001) to be yes
end

test "inverse of the identity is the identity"
    import quaternion to Q
    expect Q.same(Q.inverse(Q.identity()), Q.identity()) to be yes
end

test "inverse rejects the zero quaternion"
    import quaternion to Q
    set caught to no
    try
        set result to Q.inverse(Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "add sums matching parts"
    import quaternion to Q
    set sum to Q.add(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8))
    expect sum.w to be 6
    expect sum.x to be 8
    expect sum.y to be 10
    expect sum.z to be 12
end

test "subtract reverses add"
    import quaternion to Q
    set a to Q.new(1, 2, 3, 4)
    set b to Q.new(5, 6, 7, 8)
    expect Q.same(Q.subtract(Q.add(a, b), b), a) to be yes
end

test "scale multiplies every part by a real factor"
    import quaternion to Q
    set scaled to Q.scale(Q.new(1, -2, 3, -4), 2.5)
    expect scaled.w to be 2.5
    expect scaled.x to be -5
    expect scaled.y to be 7.5
    expect scaled.z to be -10
end

test "dot of orthogonal imaginary units is zero"
    import quaternion to Q
    expect Q.dot(Q.new(0, 1, 0, 0), Q.new(0, 0, 1, 0)) to be 0
    expect Q.dot(Q.new(0, 0, 1, 0), Q.new(0, 0, 0, 1)) to be 0
    expect Q.dot(Q.new(0, 1, 0, 0), Q.new(0, 0, 0, 1)) to be 0
end

test "dot includes the real part"
    import quaternion to Q
    expect Q.dot(Q.new(1, 2, 3, 4), Q.new(5, 6, 7, 8)) to be 70
end

test "from_axis_angle builds a unit quaternion"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    expect math.abs(Q.norm(q) - 1) < 0.000000001 to be yes
    expect math.abs(q.w - 0.7071067811865476) < 0.000000001 to be yes
    expect math.abs(q.z - 0.7071067811865476) < 0.000000001 to be yes
end

test "from_axis_angle normalizes the axis"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 5], 1.5707963267948966)
    expect math.abs(Q.norm(q) - 1) < 0.000000001 to be yes
    expect math.abs(q.z - 0.7071067811865476) < 0.000000001 to be yes
end

test "from_axis_angle with zero angle is the identity"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 0, 0], 0)
    expect Q.close(q, Q.identity(), 0.000000001) to be yes
end

test "from_axis_angle rejects a zero axis"
    import quaternion to Q
    set caught to no
    try
        set q to Q.from_axis_angle([0, 0, 0], 1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "from_axis_angle rejects a non-number angle"
    import quaternion to Q
    set caught to no
    try
        set q to Q.from_axis_angle([0, 0, 1], nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rotate by the identity leaves a vector unchanged"
    import quaternion to Q
    set result to Q.rotate([1, 2, 3], Q.identity())
    expect result.x to be 1
    expect result.y to be 2
    expect result.z to be 3
end

test "rotate 90 degrees about z maps x to y"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set result to Q.rotate([1, 0, 0], q)
    expect math.abs(result.x) < 0.000000001 to be yes
    expect math.abs(result.y - 1) < 0.000000001 to be yes
    expect math.abs(result.z) < 0.000000001 to be yes
end

test "rotate 90 degrees about z maps y to negative x"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set rotated to Q.rotate([0, 1, 0], q)
    expect math.abs(rotated.x + 1) < 0.000000001 to be yes
    expect math.abs(rotated.y) < 0.000000001 to be yes
    expect math.abs(rotated.z) < 0.000000001 to be yes
end

test "rotate 180 degrees about z flips x and y"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 3.141592653589793)
    set result to Q.rotate([1, 2, 0], q)
    expect math.abs(result.x + 1) < 0.000000001 to be yes
    expect math.abs(result.y + 2) < 0.000000001 to be yes
    expect math.abs(result.z) < 0.000000001 to be yes
end

test "rotate 90 degrees about x maps y to z"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 0, 0], 1.5707963267948966)
    set result to Q.rotate([0, 1, 0], q)
    expect math.abs(result.x) < 0.000000001 to be yes
    expect math.abs(result.y) < 0.000000001 to be yes
    expect math.abs(result.z - 1) < 0.000000001 to be yes
end

test "rotate preserves vector length"
    import quaternion to Q
    set q to Q.from_axis_angle([1, 2, 3], 0.7)
    set result to Q.rotate([4, -5, 6], q)
    set original to math.sqrt(4 * 4 + 5 * 5 + 6 * 6)
    set rotated to math.sqrt(result.x * result.x + result.y * result.y + result.z * result.z)
    expect math.abs(rotated - original) < 0.000000001 to be yes
end

test "rotate accepts a vector record"
    import quaternion to Q
    set q to Q.from_axis_angle([0, 0, 1], 1.5707963267948966)
    set result to Q.rotate({x: 1, y: 0, z: 0}, q)
    expect math.abs(result.x) < 0.000000001 to be yes
    expect math.abs(result.y - 1) < 0.000000001 to be yes
end

test "rotate rejects a zero rotation"
    import quaternion to Q
    set caught to no
    try
        set result to Q.rotate([1, 0, 0], Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "rotate rejects a non-vector argument"
    import quaternion to Q
    set caught to no
    try
        set result to Q.rotate("vector", Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "same distinguishes different quaternions"
    import quaternion to Q
    expect Q.same(Q.new(1, 2, 3, 4), Q.new(1, 2, 3, 4)) to be yes
    expect Q.same(Q.new(1, 2, 3, 4), Q.new(1, 2, 3, 5)) to be no
end

test "close accepts values within tolerance and rejects values outside it"
    import quaternion to Q
    expect Q.close(Q.new(1, 2, 3, 4), Q.new(1.0000000005, 2, 3, 4), 0.000000001) to be yes
    expect Q.close(Q.new(1, 2, 3, 4), Q.new(1.1, 2, 3, 4), 0.000000001) to be no
end

test "close rejects a negative tolerance"
    import quaternion to Q
    set caught to no
    try
        set result to Q.close(Q.new(1, 0, 0, 0), Q.new(1, 0, 0, 0), -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number real part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new("1", 2, 3, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number x part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new(1, nothing, 3, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number y part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new(1, 2, yes, 4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "new rejects a non-number z part"
    import quaternion to Q
    set caught to no
    try
        set q to Q.new(1, 2, 3, "4")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a non-quaternion argument"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply(5, Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a list with the wrong length"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply([1, 2, 3], Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a record with a non-number part"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply({w: 1, x: 2, y: 3, z: "4"}, Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "multiply rejects a record missing a part"
    import quaternion to Q
    set caught to no
    try
        set product to Q.multiply({w: 1, x: 2, y: 3}, Q.identity())
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "norm rejects a non-quaternion argument"
    import quaternion to Q
    set caught to no
    try
        set result to Q.norm("quaternion")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "conjugate rejects a list with a non-number element"
    import quaternion to Q
    set caught to no
    try
        set result to Q.conjugate([1, 2, 3, "4"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "a failed call leaves the module usable"
    import quaternion to Q
    set caught to no
    try
        set result to Q.normalize(Q.new(0, 0, 0, 0))
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect Q.norm(Q.new(0, 3, 4, 0)) to be 5
    expect Q.same(Q.multiply(Q.new(0, 1, 0, 0), Q.new(0, 0, 1, 0)), Q.new(0, 0, 0, 1)) to be yes
end

test "same accepts four-element list quaternions"
    import quaternion to Q
    expect Q.same([1, 2, 3, 4], [1, 2, 3, 4]) to be yes
    expect Q.same([1, 2, 3, 4], Q.new(1, 2, 3, 4)) to be yes
    expect Q.same(Q.new(1, 2, 3, 4), [1, 2, 3, 4]) to be yes
    expect Q.same([1, 2, 3, 4], [1, 2, 3, 5]) to be no
end

test "same rejects non-quaternion and malformed values"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3], {w: 1, x: 2, y: 3}, {w: 1, x: 2, y: 3, z: "4"}]
    set all_rejected to yes
    for each value in invalid
        set left_rejected to no
        try
            set result to Q.same(value, Q.identity())
        catch problem
            set left_rejected to yes
        end
        set right_rejected to no
        try
            set result to Q.same(Q.identity(), value)
        catch problem
            set right_rejected to yes
        end
        if left_rejected is no or right_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "norm handles tiny and huge component magnitudes"
    import quaternion to Q
    expect Q.norm(Q.new(1e-200, 0, 0, 0)) to be 1e-200
    expect Q.norm(Q.new(1e200, 0, 0, 0)) to be 1e200
    expect Q.norm(Q.new(1e-200, 1e-200, 0, 0)) > 0 to be yes
    expect Q.norm(Q.new(1e200, 1e200, 0, 0)) > 0 to be yes
end

test "normalize handles tiny and huge quaternions"
    import quaternion to Q
    expect Q.same(Q.normalize(Q.new(1e-200, 0, 0, 0)), Q.identity()) to be yes
    expect Q.same(Q.normalize(Q.new(1e200, 0, 0, 0)), Q.identity()) to be yes
    expect Q.same(Q.normalize(Q.new(0, 1e-200, 0, 0)), Q.new(0, 1, 0, 0)) to be yes
    expect Q.same(Q.normalize(Q.new(0, 0, 1e200, 0)), Q.new(0, 0, 1, 0)) to be yes
end

test "inverse handles tiny and huge quaternions"
    import quaternion to Q
    expect Q.inverse(Q.new(1e-200, 0, 0, 0)).w to be 1e200
    expect Q.inverse(Q.new(1e200, 0, 0, 0)).w to be 1e-200
    expect Q.inverse(Q.new(0, 1e-200, 0, 0)).x to be -1e200
    expect Q.inverse(Q.new(0, 0, 0, 1e200)).z to be -1e-200
end

test "from_axis_angle accepts tiny and huge axis components"
    import quaternion to Q
    set tiny to Q.from_axis_angle([1e-200, 0, 0], 1)
    set huge to Q.from_axis_angle([1e200, 0, 0], 1)
    expect math.abs(Q.norm(tiny) - 1) < 0.000000001 to be yes
    expect math.abs(Q.norm(huge) - 1) < 0.000000001 to be yes
    expect math.abs(tiny.x - 0.479425538604203) < 0.000000001 to be yes
    expect math.abs(huge.x - 0.479425538604203) < 0.000000001 to be yes
end

test "add rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.add(value, Q.identity())
        catch problem
            set rejected to yes
        end
        set reverse_rejected to no
        try
            set result to Q.add(Q.identity(), value)
        catch problem
            set reverse_rejected to yes
        end
        if rejected is no or reverse_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "subtract rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.subtract(value, Q.identity())
        catch problem
            set rejected to yes
        end
        set reverse_rejected to no
        try
            set result to Q.subtract(Q.identity(), value)
        catch problem
            set reverse_rejected to yes
        end
        if rejected is no or reverse_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "dot rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.dot(value, Q.identity())
        catch problem
            set rejected to yes
        end
        set reverse_rejected to no
        try
            set result to Q.dot(Q.identity(), value)
        catch problem
            set reverse_rejected to yes
        end
        if rejected is no or reverse_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "scale rejects a non-number factor"
    import quaternion to Q
    set invalid to ["x", [2], nothing]
    set all_rejected to yes
    for each factor in invalid
        set rejected to no
        try
            set result to Q.scale(Q.new(1, 2, 3, 4), factor)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "norm_squared rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.norm_squared(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "normalize rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.normalize(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "inverse rejects non-quaternion arguments"
    import quaternion to Q
    set invalid to [5, "x", [1, 2, 3]]
    set all_rejected to yes
    for each value in invalid
        set rejected to no
        try
            set result to Q.inverse(value)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "from_axis_angle rejects wrong-length and malformed axes"
    import quaternion to Q
    set invalid to [[0, 1], [0, 1, 2, 3], {x: 0, y: 0}, {x: 0, y: 0, z: "1"}, "axis"]
    set all_rejected to yes
    for each axis in invalid
        set rejected to no
        try
            set q to Q.from_axis_angle(axis, 1)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end

test "rotate rejects wrong-length vectors and malformed rotations"
    import quaternion to Q
    set bad_vectors to [[1, 2], [1, 2, 3, 4], {x: 1, y: 2}, "vector"]
    set all_vectors_rejected to yes
    for each vector in bad_vectors
        set rejected to no
        try
            set result to Q.rotate(vector, Q.identity())
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_vectors_rejected to no
        end
    end
    expect all_vectors_rejected to be yes
    set bad_rotations to [5, "x", [1, 2, 3], {w: 1, x: 2, y: 3}]
    set all_rotations_rejected to yes
    for each rotation in bad_rotations
        set rejected to no
        try
            set result to Q.rotate([1, 2, 3], rotation)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rotations_rejected to no
        end
    end
    expect all_rotations_rejected to be yes
end

test "close accepts list quaternions and rejects non-number tolerances"
    import quaternion to Q
    expect Q.close([1, 2, 3, 4], [1, 2, 3, 4], 0.000000001) to be yes
    expect Q.close([1, 2, 3, 4], Q.new(1, 2, 3, 4), 0.000000001) to be yes
    expect Q.close(Q.new(1, 2, 3, 4), [1, 2, 3, 5], 0.000000001) to be no
    set invalid to ["1", nothing, [1]]
    set all_rejected to yes
    for each tolerance in invalid
        set rejected to no
        try
            set result to Q.close(Q.new(1, 2, 3, 4), Q.new(1, 2, 3, 4), tolerance)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
