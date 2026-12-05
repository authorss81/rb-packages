// math_prime_sieve — pure Redblue prime sieve and number-theory helpers.
//
// The public surface is prime_sieve, is_prime, nth_prime, and prime_factors.
// The sieve uses the Sieve of Eratosthenes, while primality testing and
// factorization use deterministic trial division. Inputs must be whole
// numbers in the IEEE-754 safe integer range; invalid inputs fail through
// Redblue's normal try/catch mechanism.
module math_prime_sieve
    constant MPS_SAFE_MAX to 9007199254740991
    to _mps_require_whole(value, label)
        if not is_number(value) then
            assert(no, label + " must be a number")
        end
        if value is not math.floor(value) then
            assert(no, label + " must be a whole number")
        end
        if value > MPS_SAFE_MAX or value < 0 - MPS_SAFE_MAX then
            assert(no, label + " must be within the safe integer range")
        end
        give back value
    end
    to is_prime(value)
        set mps_ip_n to _mps_require_whole(value, "value")
        if mps_ip_n < 2 then
            give back no
        end
        if mps_ip_n is 2 or mps_ip_n is 3 then
            give back yes
        end
        if mps_ip_n % 2 is 0 or mps_ip_n % 3 is 0 then
            give back no
        end
        set mps_ip_divisor to 5
        while mps_ip_divisor * mps_ip_divisor <= mps_ip_n
            if mps_ip_n % mps_ip_divisor is 0 then
                give back no
            end
            if mps_ip_n % (mps_ip_divisor + 2) is 0 then
                give back no
            end
            set mps_ip_divisor to mps_ip_divisor + 6
        end
        give back yes
    end
    to prime_sieve(limit)
        set mps_ps_limit to _mps_require_whole(limit, "limit")
        if mps_ps_limit < 2 then
            give back []
        end
        set mps_ps_composite to collections.defaultdict(0)
        set mps_ps_primes to []
        set mps_ps_candidate to 2
        while mps_ps_candidate <= mps_ps_limit
            if collections.get(mps_ps_composite, mps_ps_candidate).value is 0 then
                set mps_ps_primes to push(mps_ps_primes, mps_ps_candidate)
                if mps_ps_candidate * mps_ps_candidate <= mps_ps_limit then
                    set mps_ps_multiple to mps_ps_candidate * mps_ps_candidate
                    while mps_ps_multiple <= mps_ps_limit
                        set mps_ps_composite to collections.put(mps_ps_composite, mps_ps_multiple, 1)
                        set mps_ps_multiple to mps_ps_multiple + mps_ps_candidate
                    end
                end
            end
            set mps_ps_candidate to mps_ps_candidate + 1
        end
        give back mps_ps_primes
    end
    to sieve_primes(limit)
        give back prime_sieve(limit)
    end
    to next_prime(value)
        set mps_np_n to _mps_require_whole(value, "value")
        if mps_np_n >= MPS_SAFE_MAX then
            assert(no, "value must be below the safe integer ceiling")
        end
        if mps_np_n < 2 then
            give back 2
        end
        set mps_np_candidate to mps_np_n + 1
        if mps_np_candidate % 2 is 0 then
            set mps_np_candidate to mps_np_candidate + 1
        end
        while not is_prime(mps_np_candidate)
            set mps_np_candidate to mps_np_candidate + 2
            if mps_np_candidate > MPS_SAFE_MAX then
                assert(no, "next prime exceeds the safe integer range")
            end
        end
        give back mps_np_candidate
    end
    to nth_prime(position)
        set mps_nth_position to _mps_require_whole(position, "position")
        if mps_nth_position < 1 then
            assert(no, "position must be at least 1")
        end
        if mps_nth_position >= MPS_SAFE_MAX then
            assert(no, "position must be below the safe integer ceiling")
        end
        set mps_nth_found to 0
        set mps_nth_candidate to 1
        while mps_nth_found < mps_nth_position
            set mps_nth_candidate to next_prime(mps_nth_candidate)
            set mps_nth_found to mps_nth_found + 1
        end
        give back mps_nth_candidate
    end
    to prime_factors(value)
        set mps_pf_n to _mps_require_whole(value, "value")
        if mps_pf_n < 1 then
            assert(no, "value must be a positive whole number")
        end
        set mps_pf_factors to []
        set mps_pf_remaining to mps_pf_n
        while mps_pf_remaining % 2 is 0 and mps_pf_remaining >= 2
            set mps_pf_factors to push(mps_pf_factors, 2)
            set mps_pf_remaining to math.floor(mps_pf_remaining / 2)
        end
        set mps_pf_divisor to 3
        while mps_pf_divisor * mps_pf_divisor <= mps_pf_remaining
            while mps_pf_remaining % mps_pf_divisor is 0
                set mps_pf_factors to push(mps_pf_factors, mps_pf_divisor)
                set mps_pf_remaining to math.floor(mps_pf_remaining / mps_pf_divisor)
            end
            set mps_pf_divisor to mps_pf_divisor + 2
        end
        if mps_pf_remaining > 1 then
            set mps_pf_factors to push(mps_pf_factors, mps_pf_remaining)
        end
        give back mps_pf_factors
    end
    to is_composite(value)
        set mps_ic_n to _mps_require_whole(value, "value")
        if mps_ic_n < 4 then
            give back no
        end
        give back not is_prime(mps_ic_n)
    end
    to count_primes(limit)
        give back length(prime_sieve(limit))
    end
    to largest_prime_factor(value)
        set mps_lpf_factors to prime_factors(value)
        if length(mps_lpf_factors) is 0 then
            give back nothing
        end
        give back mps_lpf_factors[length(mps_lpf_factors) - 1]
    end
    to is_twin_prime(value)
        set mps_tp_n to _mps_require_whole(value, "value")
        if mps_tp_n > MPS_SAFE_MAX - 2 or mps_tp_n < 0 - MPS_SAFE_MAX + 2 then
            assert(no, "value must be within two of the safe integer range")
        end
        if not is_prime(mps_tp_n) then
            give back no
        end
        if is_prime(mps_tp_n + 2) or is_prime(mps_tp_n - 2) then
            give back yes
        end
        give back no
    end
    export all
end
