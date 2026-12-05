# math_prime

A pure Redblue implementation of prime number utilities: primality testing,
next-prime search, integer factorization, and prime sieving.

## Install and import

The package publishes its module from `src/math_prime.rb`.

```redblue
import math_prime to P
```

## Required API

### `is_prime(value)`

Reports whether a whole number is prime. Values below `2`, including zero and
negative numbers, are not prime. Fractional inputs are refused with a runtime
error.

```redblue
expect P.is_prime(2) to be yes
expect P.is_prime(97) to be yes
expect P.is_prime(1) to be no
expect P.is_prime(0 - 7) to be no
```

### `next_prime(value)`

Returns the smallest prime strictly greater than `value`. Any whole number
below `2` yields `2`.

```redblue
expect P.next_prime(0) to be 2
expect P.next_prime(2) to be 3
expect P.next_prime(7) to be 11
```

### `prime_factors(value)`

Returns the prime factorization of a positive whole number as an ascending list
that includes repeated factors. `prime_factors(1)` is the empty list. Zero and
negative inputs are refused with a runtime error.

```redblue
expect P.prime_factors(1) to be []
expect P.prime_factors(12) to be [2, 2, 3]
expect P.prime_factors(97) to be [97]
```

### `sieve_primes(limit)`

Returns every prime less than or equal to `limit` in ascending order. A limit
below `2` yields the empty list.

```redblue
expect P.sieve_primes(10) to be [2, 3, 5, 7]
expect P.sieve_primes(1) to be []
```

## Additional helpers

- `is_composite(value)` reports whether a whole number greater than `1` is not prime.
- `count_primes(limit)` returns the number of primes up to and including `limit`.
- `nth_prime(position)` returns the one-based `position`-th prime.
- `largest_prime_factor(value)` returns the largest factor of `value`, or `nothing` for `1`.
- `is_twin_prime(value)` reports whether `value` is prime and has a prime neighbour two away.

## Behaviour

All functions validate that their numeric arguments are whole numbers. Invalid
inputs fail through Redblue's normal `try`/`catch` mechanism rather than
returning partial results. The implementation uses only lists, records, and
arithmetic, so it contains no C or Rust FFI shims.

## Attribution

The algorithms are conventional trial division and incremental sieve techniques
also used by SymPy's `sympy.ntheory` (BSD-3-Clause) and CPython's mathematical
reference implementations. This package is an independent pure-Redblue
reimplementation and contains no upstream source code.

## License

MIT
