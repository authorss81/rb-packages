// math_prime — pure Redblue prime number utilities.
//
// The public API follows the conventional names is_prime, next_prime,
// prime_factors and sieve_primes. Inputs must be whole numbers; invalid
// inputs fail through Redblue's normal try/catch mechanism.
module math_prime
    to _mp_require_whole(value, label)
        if not is_number(value) then
            assert(no, label + " must be a number")
        end
        if value is not math.floor(value) then
            assert(no, label + " must be a whole number")
        end
        give back value
    end
    to is_prime(value)
        set mp_ip_n to _mp_require_whole(value, "value")
        if mp_ip_n < 2 then
            give back no
        end
        if mp_ip_n is 2 or mp_ip_n is 3 then
            give back yes
        end
        if mp_ip_n % 2 is 0 or mp_ip_n % 3 is 0 then
            give back no
        end
        set mp_ip_divisor to 5
        while mp_ip_divisor * mp_ip_divisor <= mp_ip_n
            if mp_ip_n % mp_ip_divisor is 0 then
                give back no
            end
            if mp_ip_n % (mp_ip_divisor + 2) is 0 then
                give back no
            end
            set mp_ip_divisor to mp_ip_divisor + 6
        end
        give back yes
    end
    to next_prime(value)
        set mp_np_n to _mp_require_whole(value, "value")
        if mp_np_n < 2 then
            give back 2
        end
        set mp_np_candidate to mp_np_n + 1
        if mp_np_candidate % 2 is 0 then
            set mp_np_candidate to mp_np_candidate + 1
        end
        while not is_prime(mp_np_candidate)
            set mp_np_candidate to mp_np_candidate + 2
        end
        give back mp_np_candidate
    end
    to prime_factors(value)
        set mp_pf_n to _mp_require_whole(value, "value")
        if mp_pf_n < 1 then
            assert(no, "value must be a positive whole number")
        end
        set mp_pf_factors to []
        set mp_pf_remaining to mp_pf_n
        while mp_pf_remaining % 2 is 0 and mp_pf_remaining >= 2
            set mp_pf_factors to push(mp_pf_factors, 2)
            set mp_pf_remaining to math.floor(mp_pf_remaining / 2)
        end
        set mp_pf_divisor to 3
        while mp_pf_divisor * mp_pf_divisor <= mp_pf_remaining
            while mp_pf_remaining % mp_pf_divisor is 0
                set mp_pf_factors to push(mp_pf_factors, mp_pf_divisor)
                set mp_pf_remaining to math.floor(mp_pf_remaining / mp_pf_divisor)
            end
            set mp_pf_divisor to mp_pf_divisor + 2
        end
        if mp_pf_remaining > 1 then
            set mp_pf_factors to push(mp_pf_factors, mp_pf_remaining)
        end
        give back mp_pf_factors
    end
    to sieve_primes(limit)
        set mp_sp_limit to _mp_require_whole(limit, "limit")
        if mp_sp_limit < 2 then
            give back []
        end
        set mp_sp_primes to []
        set mp_sp_candidate to 2
        while mp_sp_candidate <= mp_sp_limit
            set mp_sp_prime to yes
            for each mp_sp_known in mp_sp_primes
                if mp_sp_known * mp_sp_known > mp_sp_candidate then
                    break
                end
                if mp_sp_candidate % mp_sp_known is 0 then
                    set mp_sp_prime to no
                    break
                end
            end
            if mp_sp_prime then
                set mp_sp_primes to push(mp_sp_primes, mp_sp_candidate)
            end
            set mp_sp_candidate to mp_sp_candidate + 1
        end
        give back mp_sp_primes
    end
    to is_composite(value)
        set mp_ic_n to _mp_require_whole(value, "value")
        if mp_ic_n < 4 then
            give back no
        end
        give back not is_prime(mp_ic_n)
    end
    to count_primes(limit)
        give back length(sieve_primes(limit))
    end
    to nth_prime(position)
        set mp_nth_position to _mp_require_whole(position, "position")
        if mp_nth_position < 1 then
            assert(no, "position must be at least 1")
        end
        set mp_nth_found to 0
        set mp_nth_candidate to 1
        while mp_nth_found < mp_nth_position
            set mp_nth_candidate to next_prime(mp_nth_candidate)
            set mp_nth_found to mp_nth_found + 1
        end
        give back mp_nth_candidate
    end
    to largest_prime_factor(value)
        set mp_lpf_factors to prime_factors(value)
        if length(mp_lpf_factors) is 0 then
            give back nothing
        end
        give back mp_lpf_factors[length(mp_lpf_factors) - 1]
    end
    to is_twin_prime(value)
        set mp_tp_n to _mp_require_whole(value, "value")
        if not is_prime(mp_tp_n) then
            give back no
        end
        if is_prime(mp_tp_n + 2) or is_prime(mp_tp_n - 2) then
            give back yes
        end
        give back no
    end
    export all
end
