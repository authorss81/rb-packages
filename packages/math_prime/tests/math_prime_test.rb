test "is_prime recognises small primes"
    import math_prime to P
    expect P.is_prime(2) to be yes
    expect P.is_prime(3) to be yes
    expect P.is_prime(5) to be yes
    expect P.is_prime(7) to be yes
    expect P.is_prime(11) to be yes
    expect P.is_prime(13) to be yes
    expect P.is_prime(17) to be yes
    expect P.is_prime(19) to be yes
    expect P.is_prime(23) to be yes
    expect P.is_prime(29) to be yes
    expect P.is_prime(31) to be yes
end
test "is_prime recognises larger primes"
    import math_prime to P
    expect P.is_prime(97) to be yes
    expect P.is_prime(101) to be yes
    expect P.is_prime(7919) to be yes
    expect P.is_prime(104729) to be yes
end
test "is_prime rejects composites"
    import math_prime to P
    expect P.is_prime(4) to be no
    expect P.is_prime(6) to be no
    expect P.is_prime(8) to be no
    expect P.is_prime(9) to be no
    expect P.is_prime(15) to be no
    expect P.is_prime(21) to be no
    expect P.is_prime(25) to be no
    expect P.is_prime(49) to be no
    expect P.is_prime(100) to be no
    expect P.is_prime(1001) to be no
end
test "is_prime rejects zero, one, and negative numbers"
    import math_prime to P
    expect P.is_prime(0) to be no
    expect P.is_prime(1) to be no
    expect P.is_prime(0 - 1) to be no
    expect P.is_prime(0 - 7) to be no
    expect P.is_prime(0 - 97) to be no
end
test "next_prime returns two for values below two"
    import math_prime to P
    expect P.next_prime(0 - 100) to be 2
    expect P.next_prime(0) to be 2
    expect P.next_prime(1) to be 2
end
test "next_prime is strictly greater than its input"
    import math_prime to P
    expect P.next_prime(2) to be 3
    expect P.next_prime(3) to be 5
    expect P.next_prime(5) to be 7
    expect P.next_prime(7) to be 11
    expect P.next_prime(10) to be 11
    expect P.next_prime(13) to be 17
    expect P.next_prime(89) to be 97
    expect P.next_prime(97) to be 101
end
test "prime_factors handles one and primes"
    import math_prime to P
    expect P.prime_factors(1) to be []
    expect P.prime_factors(2) to be [2]
    expect P.prime_factors(3) to be [3]
    expect P.prime_factors(97) to be [97]
    expect P.prime_factors(7919) to be [7919]
end
test "prime_factors includes repeated factors in ascending order"
    import math_prime to P
    expect P.prime_factors(4) to be [2, 2]
    expect P.prime_factors(8) to be [2, 2, 2]
    expect P.prime_factors(12) to be [2, 2, 3]
    expect P.prime_factors(360) to be [2, 2, 2, 3, 3, 5]
    expect P.prime_factors(1024) to be [2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
end
test "prime_factors factors semiprimes and composite products"
    import math_prime to P
    expect P.prime_factors(1001) to be [7, 11, 13]
    expect P.prime_factors(999) to be [3, 3, 3, 37]
    expect P.prime_factors(10403) to be [101, 103]
end
test "sieve_primes returns an empty list below two"
    import math_prime to P
    expect P.sieve_primes(0 - 5) to be []
    expect P.sieve_primes(0) to be []
    expect P.sieve_primes(1) to be []
end
test "sieve_primes lists primes up to the limit"
    import math_prime to P
    expect P.sieve_primes(2) to be [2]
    expect P.sieve_primes(3) to be [2, 3]
    expect P.sieve_primes(10) to be [2, 3, 5, 7]
    expect P.sieve_primes(20) to be [2, 3, 5, 7, 11, 13, 17, 19]
    expect P.sieve_primes(30) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
end
test "sieve_primes agrees with is_prime for every value in range"
    import math_prime to P
    set primes to P.sieve_primes(100)
    expect length(primes) to be 25
    expect primes[0] to be 2
    expect primes[24] to be 97
    set candidate to 2
    while candidate <= 100
        set expected to no
        for each prime in primes
            if prime is candidate then
                set expected to yes
            end
        end
        expect P.is_prime(candidate) to be expected
        set candidate to candidate + 1
    end
end
test "sieve_primes handles a limit exactly on a composite"
    import math_prime to P
    expect P.sieve_primes(9) to be [2, 3, 5, 7]
    expect P.sieve_primes(11) to be [2, 3, 5, 7, 11]
    expect P.sieve_primes(1) to be []
end
test "is_composite distinguishes composite numbers"
    import math_prime to P
    expect P.is_composite(0) to be no
    expect P.is_composite(1) to be no
    expect P.is_composite(2) to be no
    expect P.is_composite(3) to be no
    expect P.is_composite(4) to be yes
    expect P.is_composite(9) to be yes
    expect P.is_composite(97) to be no
    expect P.is_composite(100) to be yes
end
test "count_primes matches the sieve length"
    import math_prime to P
    expect P.count_primes(1) to be 0
    expect P.count_primes(2) to be 1
    expect P.count_primes(10) to be 4
    expect P.count_primes(100) to be 25
    expect P.count_primes(1000) to be 168
end
test "nth_prime returns the one-based sequence"
    import math_prime to P
    expect P.nth_prime(1) to be 2
    expect P.nth_prime(2) to be 3
    expect P.nth_prime(3) to be 5
    expect P.nth_prime(4) to be 7
    expect P.nth_prime(5) to be 11
    expect P.nth_prime(25) to be 97
end
test "largest_prime_factor returns the last factor"
    import math_prime to P
    expect P.largest_prime_factor(1) to be nothing
    expect P.largest_prime_factor(2) to be 2
    expect P.largest_prime_factor(12) to be 3
    expect P.largest_prime_factor(1001) to be 13
    expect P.largest_prime_factor(97) to be 97
end
test "is_twin_prime detects prime pairs two apart"
    import math_prime to P
    expect P.is_twin_prime(3) to be yes
    expect P.is_twin_prime(5) to be yes
    expect P.is_twin_prime(11) to be yes
    expect P.is_twin_prime(17) to be yes
    expect P.is_twin_prime(2) to be no
    expect P.is_twin_prime(23) to be no
    expect P.is_twin_prime(4) to be no
end
test "is_prime rejects a fractional input"
    import math_prime to P
    set caught to no
    try
        P.is_prime(2.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_prime rejects text input"
    import math_prime to P
    set caught to no
    try
        P.is_prime("7")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_prime rejects nothing"
    import math_prime to P
    set caught to no
    try
        P.is_prime(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "next_prime rejects a fractional input"
    import math_prime to P
    set caught to no
    try
        P.next_prime(3.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "next_prime rejects text input"
    import math_prime to P
    set caught to no
    try
        P.next_prime("11")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_factors rejects zero"
    import math_prime to P
    set caught to no
    try
        P.prime_factors(0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_factors rejects negative numbers"
    import math_prime to P
    set caught to no
    try
        P.prime_factors(0 - 12)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "prime_factors rejects a fractional input"
    import math_prime to P
    set caught to no
    try
        P.prime_factors(12.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sieve_primes rejects a fractional limit"
    import math_prime to P
    set caught to no
    try
        P.sieve_primes(10.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "sieve_primes rejects text input"
    import math_prime to P
    set caught to no
    try
        P.sieve_primes("10")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "nth_prime rejects positions below one"
    import math_prime to P
    set caught to no
    try
        P.nth_prime(0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "nth_prime rejects a fractional position"
    import math_prime to P
    set caught to no
    try
        P.nth_prime(1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
