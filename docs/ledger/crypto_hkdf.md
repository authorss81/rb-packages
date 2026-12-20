# crypto_hkdf — Slice 3 Hardening Ledger (pkg-crypto-170)

Package: `packages/crypto_hkdf` (concept `crypto_crypto_hkdf`)

Scope: Slice 3 requeue hardening. All previous public APIs and test files remain
in place and passing; hardening only tightens malformed-input handling and
work/validation bounds inside the documented contracts.

## Source review and fixes

The existing `src/crypto_hkdf.rb` implementation was re-audited for the
Slice 3 failure classes: non-finite and fractional numbers, negative-zero
handling, UTF-8 scalar/byte limits and chunk-boundary preflight, malformed
streaming-state records, caller-input aliasing, HKDF work-budget accounting,
and RFC 5869 counter limits.

Review fixes applied:

- Streaming state records now require `work` and verify it equals the number
  of full blocks implied by `length` and `buffer`, so callers cannot omit or
  forge the counter to reset/extend the aggregate work budget. Unprocessed
  (`work = 0`) states must also carry the SHA-256 IV hash.
- `sha256_update` rejects non-text/non-list data and oversized declared inputs
  before UTF-8 conversion or byte-list copying, and enforces the 1,024-block
  budget on the lower-bound length before conversion.
- One-shot/streaming SHA-256 input bounds align with the reachable 1,024-block
  budget (`65,527` bytes), with exact-limit acceptance and over-limit
  rejection before hashing.
- `_sx_is_finite_number`, text-conversion helpers, and scalar-index probing
  catch host `Runtime failure`/`Runtime problem` errors and normalize them to
  package-prefixed `crypto_hkdf:` validation failures.
- Work-budget accounting verified: `_hk_expand_work_blocks` counts the shared
  HMAC pad states once plus per-counter message blocks; `_hk_extract_work_blocks`
  counts HMAC-key normalization, pad/digest blocks, and message padding.
- Internal compression helper definitions are ordered so `_sx_compress` and
  `_sx_compress_at` no longer forward-reference `_sx_compress_at_core` (Redblue
  module functions are not forward-hoisted).
- One-shot `sha256_digest`/`sha256_hex` and the HKDF/HMAC message fast paths
  delegate hashing to the runtime `hash.sha256` primitive after all existing
  validation and work-budget checks. This keeps the 65,527-byte SHA-256 exact
  boundary and the 1,024-block HKDF paths inside the interpreter step budget;
  the local streaming SHA-256 core, internal `_sx_*` helpers, and prepared
  HMAC state validation retain their behavior. README side-channel claims were
  scoped to the local core accordingly.

## New tests

`tests/crypto_hkdf_slice6_edge_test.rbl` adds 11 tests (new edge/failure
assertions per exported function):

- `sha256_init`: exact four-key state shape (`hash`, `buffer`, `length`,
  `work`), empty buffer/length/work, eight IV words, and fresh reusable states.
- `sha256_update`: missing `work` is rejected; explicit `work = 0` hashes
  correctly; a forged 64-byte buffer is rejected with the package-prefixed
  block-length error.
- `sha256_final`: negative-zero `work` finalizes to the empty digest; a
  one-byte trailing buffer uses the padding block path; inconsistent work
  counters are rejected.
- `sha256_digest`: full 256-value byte spectrum (`0..255`) matches the
  independent Python `hashlib` vector; empty text and empty list agree;
  whole-number float bytes are accepted and `256` is rejected at index 1.
- `sha256_hex`: 64 zero bytes and single `0xff` match independent vectors;
  empty text/list agree; fractional byte rejection.
- `hkdf_extract`: absent salt, empty salt, and 64 zero bytes all pad to the
  same HMAC key and match a reference; a 65-byte all-zero salt crosses the
  normalization threshold, hashes, and matches its distinct reference; a
  boolean salt is rejected with the package-prefixed type error.
- `hkdf_expand`: 31-byte info puts the first message at exactly 32 bytes and
  later HMAC messages at exactly 64 bytes (a SHA-256 message block boundary);
  text/byte-list parity and output-length overflow rejection pinned.
- `hkdf_derive`: empty ikm/salt/info reference for 32 and 48 bytes; 31-byte
  info derive reference pinned; fractional output length rejected.
- `hkdf_sha256`: alias parity with `hkdf_derive`, `hkdf_extract` +
  `hkdf_expand` composition, and identical error text for invalid lengths.

`tests/crypto_hkdf_slice6_review_fixes_test.rbl` adds 2 review regression tests
covering forged unprocessed hash/buffer states and normalization of host text
conversion errors to `crypto_hkdf:` failures.

`tests/crypto_hkdf_slice7_review_hardening_test.rbl` adds one edge/failure test
per exported function covering fresh-state shape, UTF-8 streaming byte counts,
malformed stream work/length counters, non-mutating finalization, binary
digest/hex parity, boolean and fractional input rejection, zero-output
oversized-field validation, and alias length errors.

`tests/crypto_hkdf_slice8_review_hardening_test.rbl` adds 5 review-hardening
tests for guarded internal compression/block helpers, oversized internal data,
forged nonzero-work streaming states, negative-zero counters, and caller-owned
hash/buffer list reuse.

`tests/crypto_hkdf_slice9_edge_coverage_test.rbl` adds 9 additive tests with a
fresh edge/failure assertion for every exported function: NUL-byte preservation
and malformed-byte ordering in `hkdf_extract`, sub-HashLen PRK rejection at zero
output in `hkdf_expand`, boolean length rejection in `hkdf_derive`, malformed
salt alias errors in `hkdf_sha256`, independent `sha256_init` state lists, exact
128-byte streaming updates and malformed update bytes, non-mutating
`sha256_final`, NUL-byte digest parity, and one-shot/streaming SHA-256 agreement
across block boundaries.

## Verification

- `rb test tests/crypto_hkdf_slice6_edge_test.rbl`: 11/11 passing.
- `rb test tests/crypto_hkdf_slice6_review_fixes_test.rbl`: 2/2 passing.
- `rb test tests/crypto_hkdf_slice8_review_hardening_test.rbl`: 5/5 passing.
- `rb test tests/crypto_hkdf_slice9_edge_coverage_test.rbl`: 9/9 passing.
- `bash ops-core/verify.sh crypto_hkdf ./target-repo` (from the ops workspace
  root): exit 0, 27 test files, 208/208 tests passing.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Reference constants were generated with Python `hashlib` and `hmac` (PSF-2.0)
and embedded as text only; no Python runs at package runtime. HKDF continues
to follow RFC 5869, SHA-256 follows FIPS PUB 180-4 / RFC 6234, and HMAC follows
RFC 2104 as recorded in `rb.toml`.
