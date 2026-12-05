module math_primes
    to _mpr_require_whole(value, label)
        if not is_number(value) then
            assert(no, label + " must be a number")
        end
        if value is not math.floor(value) then
            assert(no, label + " must be a whole number")
        end
        give back value
    end
    to _mpr_abs(value)
        if value < 0 then
            give back 0 - value
        end
        give back value
    end
    to is_prime(value)
        set mpr_ip_n to _mpr_require_whole(value, "value")
        if mpr_ip_n < 2 then
            give back no
        end
        if mpr_ip_n is 2 or mpr_ip_n is 3 then
            give back yes
        end
        if mpr_ip_n % 2 is 0 or mpr_ip_n % 3 is 0 then
            give back no
        end
        set mpr_ip_divisor to 5
        while mpr_ip_divisor * mpr_ip_divisor <= mpr_ip_n
            if mpr_ip_n % mpr_ip_divisor is 0 then
                give back no
            end
            if mpr_ip_n % (mpr_ip_divisor + 2) is 0 then
                give back no
            end
            set mpr_ip_divisor to mpr_ip_divisor + 6
        end
        give back yes
    end
    to next_prime(value)
        set mpr_np_n to _mpr_require_whole(value, "value")
        if mpr_np_n < 2 then
            give back 2
        end
        set mpr_np_candidate to mpr_np_n + 1
        if mpr_np_candidate % 2 is 0 then
            set mpr_np_candidate to mpr_np_candidate + 1
        end
        while not is_prime(mpr_np_candidate)
            set mpr_np_candidate to mpr_np_candidate + 2
        end
        give back mpr_np_candidate
    end
    to prime_factors(value)
        set mpr_pf_n to _mpr_require_whole(value, "value")
        if mpr_pf_n < 1 then
            assert(no, "value must be a positive whole number")
        end
        set mpr_pf_factors to []
        set mpr_pf_remaining to mpr_pf_n
        while mpr_pf_remaining % 2 is 0 and mpr_pf_remaining >= 2
            set mpr_pf_factors to push(mpr_pf_factors, 2)
            set mpr_pf_remaining to math.floor(mpr_pf_remaining / 2)
        end
        set mpr_pf_divisor to 3
        while mpr_pf_divisor * mpr_pf_divisor <= mpr_pf_remaining
            while mpr_pf_remaining % mpr_pf_divisor is 0
                set mpr_pf_factors to push(mpr_pf_factors, mpr_pf_divisor)
                set mpr_pf_remaining to math.floor(mpr_pf_remaining / mpr_pf_divisor)
            end
            set mpr_pf_divisor to mpr_pf_divisor + 2
        end
        if mpr_pf_remaining > 1 then
            set mpr_pf_factors to push(mpr_pf_factors, mpr_pf_remaining)
        end
        give back mpr_pf_factors
    end
    to sieve_primes(limit)
        set mpr_sp_limit to _mpr_require_whole(limit, "limit")
        if mpr_sp_limit < 2 then
            give back []
        end
        set mpr_sp_primes to []
        set mpr_sp_candidate to 2
        while mpr_sp_candidate <= mpr_sp_limit
            set mpr_sp_prime to yes
            for each mpr_sp_known in mpr_sp_primes
                if mpr_sp_known * mpr_sp_known > mpr_sp_candidate then
                    break
                end
                if mpr_sp_candidate % mpr_sp_known is 0 then
                    set mpr_sp_prime to no
                    break
                end
            end
            if mpr_sp_prime then
                set mpr_sp_primes to push(mpr_sp_primes, mpr_sp_candidate)
            end
            set mpr_sp_candidate to mpr_sp_candidate + 1
        end
        give back mpr_sp_primes
    end
    to nth_prime(position)
        set mpr_nth_position to _mpr_require_whole(position, "position")
        if mpr_nth_position < 1 then
            assert(no, "position must be at least 1")
        end
        set mpr_nth_found to 0
        set mpr_nth_candidate to 1
        while mpr_nth_found < mpr_nth_position
            set mpr_nth_candidate to next_prime(mpr_nth_candidate)
            set mpr_nth_found to mpr_nth_found + 1
        end
        give back mpr_nth_candidate
    end
    to gcd(first, second)
        set mpr_gcd_a to _mpr_abs(_mpr_require_whole(first, "first"))
        set mpr_gcd_b to _mpr_abs(_mpr_require_whole(second, "second"))
        while mpr_gcd_b is not 0
            set mpr_gcd_remainder to mpr_gcd_a % mpr_gcd_b
            set mpr_gcd_a to mpr_gcd_b
            set mpr_gcd_b to mpr_gcd_remainder
        end
        give back mpr_gcd_a
    end
    to lcm(first, second)
        set mpr_lcm_a to _mpr_require_whole(first, "first")
        set mpr_lcm_b to _mpr_require_whole(second, "second")
        if mpr_lcm_a is 0 or mpr_lcm_b is 0 then
            give back 0
        end
        give back _mpr_abs(math.floor(mpr_lcm_a / gcd(mpr_lcm_a, mpr_lcm_b)) * mpr_lcm_b)
    end
    to is_composite(value)
        set mpr_ic_n to _mpr_require_whole(value, "value")
        if mpr_ic_n < 4 then
            give back no
        end
        give back not is_prime(mpr_ic_n)
    end
    to count_primes(limit)
        give back length(sieve_primes(limit))
    end
    to largest_prime_factor(value)
        set mpr_lpf_factors to prime_factors(value)
        if length(mpr_lpf_factors) is 0 then
            give back nothing
        end
        give back mpr_lpf_factors[length(mpr_lpf_factors) - 1]
    end
    to is_twin_prime(value)
        set mpr_tp_n to _mpr_require_whole(value, "value")
        if not is_prime(mpr_tp_n) then
            give back no
        end
        if is_prime(mpr_tp_n + 2) or is_prime(mpr_tp_n - 2) then
            give back yes
        end
        give back no
    end
    export all
end
