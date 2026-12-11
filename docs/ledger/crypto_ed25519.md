# crypto_ed25519

[BLOCKED_BY_CORE]

## Summary
Pure-Redblue Ed25519 (RFC 8032) cannot be implemented correctly on the current Redblue runtime.

## Evidence
- Redblue integer arithmetic loses precision for values above ~2^53-2^60 in this runtime build.
- Probe: `57896044618658097711785492504343953926634992332820282019728792003956564819949 - 19` compared equal to the original value; large integer literals round when printed (e.g. 255-bit values print with trailing zeros / lose low bits).
- Ed25519 requires exact 255-bit field arithmetic (mod p = 2^255-19), exact 253-bit scalar arithmetic (mod L), and exact SHA-512-derived 512-bit scalar reduction.
- Existing `packages/crypto_ed25519/src/crypto_ed25519.rbl` (pre-existing) uses a big-integer approach that produces incorrect results under this runtime (smoke test derives public key as all-zeros).

## Required core support
One of:
- True arbitrary-precision integers (bigint) with exact +,-,*,/,%,comparisons at 512-bit sizes, OR
- A stdlib `crypto.ed25519`/`bigint` primitive, OR
- A fixed-width big integer type/library in stdlib with exact semantics.

## Package status
- Required layout files added (package.json, rb.toml, README.md).
- Existing source/tests preserved (no deletions).
- `rb test packages/crypto_ed25519/tests/` does not exit 0 due to incorrect results / runtime limits in existing implementation.
