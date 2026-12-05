# math_prime_sieve

A pure Redblue prime number package built around the Sieve of Eratosthenes.
It also provides primality testing, nth-prime lookup, and integer
factorization. It contains no C or Rust FFI shims and no host-language
dependencies.

Concept id: `math_math_prime_sieve`

## Install and import

The package publishes its module from `src/math_prime_sieve.rb`.

```redblue
import math_prime_sieve to P
```

## Required API

### `prime_sieve(limit)`

Returns every prime less than or equal to `limit` in ascending order using the
Sieve of Eratosthenes. A limit below `2` yields the empty list. Fractional,
text, `nothing`, and out-of-safe-range limits are refused with a runtime error.

```redblue
expect P.prime_sieve(10) to be [2, 3, 5, 7]
expect P.prime_sieve(30) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
expect P.prime_sieve(1) to be []
```

### `is_prime(value)`

Reports whether a whole number is prime. Values below `2`, including zero and
negative numbers, are not prime. Fractional, text, `nothing`, and
out-of-safe-range inputs are refused with a runtime error.

```redblue
expect P.is_prime(2) to be yes
expect P.is_prime(97) to be yes
expect P.is_prime(1) to be no
expect P.is_prime(-7) to be no
```

### `nth_prime(position)`

Returns the one-based `position`-th prime. Positions below `1`, fractional
positions, and positions at or beyond the safe integer ceiling are refused with
a runtime error.

```redblue
expect P.nth_prime(1) to be 2
expect P.nth_prime(6) to be 13
expect P.nth_prime(100) to be 541
```

### `prime_factors(value)`

Returns the prime factorization of a positive whole number as an ascending list
that includes repeated factors. `prime_factors(1)` is the empty list. Zero,
negative, fractional, text, `nothing`, and out-of-safe-range inputs are refused
with a runtime error.

```redblue
expect P.prime_factors(1) to be []
expect P.prime_factors(12) to be [2, 2, 3]
expect P.prime_factors(1001) to be [7, 11, 13]
```

## Additional helpers

- `sieve_primes(limit)` is an alias for `prime_sieve(limit)`.
- `next_prime(value)` returns the smallest prime strictly greater than `value`.
- `is_composite(value)` reports whether a whole number greater than `1` is not prime.
- `count_primes(limit)` returns the number of primes up to and including `limit`.
- `largest_prime_factor(value)` returns the largest factor of `value`, or `nothing` for `1`.
- `is_twin_prime(value)` reports whether `value` is prime and has a prime neighbour two away.

## Behaviour

All numeric arguments must be whole numbers within the IEEE-754 safe integer
range, from `-9007199254740991` through `9007199254740991`. Redblue numbers are
IEEE-754 doubles, so larger whole numbers cannot be represented exactly and are
refused with a runtime error instead of being silently rounded. Search helpers
such as `next_prime`, `nth_prime`, and `is_twin_prime` also refuse inputs whose
search or neighbouring checks would cross that ceiling. Invalid inputs fail
through Redblue's normal `try`/`catch` mechanism rather than returning partial
results. The sieve marks composites in a dictionary keyed by value, so it needs
no list mutation and remains pure Redblue.

## Attribution

The Sieve of Eratosthenes, 6k +/- 1 primality testing, incremental prime search,
and trial-division factorization follow the semantics of SymPy's
`sympy.ntheory` (BSD-3-Clause) and CPython's mathematical reference
implementations. This package is an independent pure-Redblue reimplementation
and contains no upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_prime_sieve_test.rb
```

## License

MIT
