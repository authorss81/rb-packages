# math_primes

A pure Redblue number-theory package for primality testing, prime generation,
sieving, integer factorization, and greatest common divisors. It contains no C
or Rust FFI shims and no host-language dependencies.

Concept id: `math_math_primes`

## Install and import

The package publishes its module from `src/math_primes.rb`.

```redblue
import math_primes to P
```

## Required API

### `is_prime(value)`

Reports whether a whole number is prime. Values below `2`, including zero and
negative numbers, are not prime. Fractional, text, and `nothing` inputs are
refused with a runtime error.

```redblue
expect P.is_prime(2) to be yes
expect P.is_prime(97) to be yes
expect P.is_prime(1) to be no
expect P.is_prime(-7) to be no
```

### `nth_prime(position)`

Returns the one-based `position`-th prime. Positions below `1` and fractional
positions are refused with a runtime error.

```redblue
expect P.nth_prime(1) to be 2
expect P.nth_prime(6) to be 13
expect P.nth_prime(100) to be 541
```

### `prime_factors(value)`

Returns the prime factorization of a positive whole number as an ascending list
that includes repeated factors. `prime_factors(1)` is the empty list. Zero,
negative, fractional, text, and `nothing` inputs are refused with a runtime
error.

```redblue
expect P.prime_factors(1) to be []
expect P.prime_factors(12) to be [2, 2, 3]
expect P.prime_factors(1001) to be [7, 11, 13]
```

### `sieve_primes(limit)`

Returns every prime less than or equal to `limit` in ascending order. A limit
below `2` yields the empty list. Fractional, text, and `nothing` limits are
refused with a runtime error.

```redblue
expect P.sieve_primes(10) to be [2, 3, 5, 7]
expect P.sieve_primes(30) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
expect P.sieve_primes(1) to be []
```

### `gcd(first, second)`

Returns the non-negative greatest common divisor of two whole numbers using the
Euclidean algorithm. Signs are ignored, `gcd(0, 0)` is `0`, and `gcd(0, n)` is
`abs(n)`. Fractional, text, and `nothing` inputs are refused with a runtime
error.

```redblue
expect P.gcd(48, 18) to be 6
expect P.gcd(-12, 18) to be 6
expect P.gcd(0, 5) to be 5
expect P.gcd(0, 0) to be 0
```

## Additional helpers

- `next_prime(value)` returns the smallest prime strictly greater than `value`.
- `lcm(first, second)` returns the least common multiple, or `0` when either input is `0`.
- `is_composite(value)` reports whether a whole number greater than `1` is not prime.
- `count_primes(limit)` returns the number of primes up to and including `limit`.
- `largest_prime_factor(value)` returns the largest factor of `value`, or `nothing` for `1`.
- `is_twin_prime(value)` reports whether `value` is prime and has a prime neighbour two away.

## Behaviour

All numeric arguments must be whole numbers. Invalid inputs fail through
Redblue's normal `try`/`catch` mechanism rather than returning partial results.
The implementation uses only lists, arithmetic, and plain control flow.

## Attribution

The algorithms are conventional trial division, incremental prime search,
integer factorization, and the Euclidean algorithm, following the semantics of
SymPy's `sympy.ntheory` (BSD-3-Clause) and CPython's `math.gcd` (PSF-2.0). This
package is an independent pure-Redblue reimplementation and contains no upstream
source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_primes_test.rb
```

## License

MIT
