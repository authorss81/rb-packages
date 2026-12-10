# media_qr_encode — Slice 3 Hardening Ledger

Package: `packages/media_qr_encode` (pkg-media-199)
Scope: Slice 3 hardening. Existing public API and all original plus Slice 2
tests are preserved unchanged. New edge-case, malformed-input, spec-compliance,
and bounded stress coverage was added.

## Changes

Canonical source (`src/media_qr_encode.rbl`):

- `_qr_is_integer()` now safely probes `math.floor()` inside `try`/`catch`, so
  non-finite values (for example `1e400`) are rejected with the package's own
  assertion error instead of leaking a raw VM "infinity is not a finite number"
  runtime error through `version`, `mask`, or `quiet`.
- No public signatures, return shapes, option semantics, matrix output, text
  rendering, or SVG rendering inside the supported range were changed.
- The original `src/media_qr_encode.rb` compatibility copy is intentionally
  preserved unchanged, as are the `modules/` symlinks.

## Tests

- Existing `media_qr_encode_test.rb` / `.rbl`, `_dump_test.rb`,
  `simple_test.rb`, and all four Slice 2 `.rbl` suites remain in place and
  passing.
- `tests/media_qr_encode_slice3_hardening_test.rbl` — 11 tests covering
  malformed option keys and ECC value types, per-field `nothing` defaults,
  fractional/non-finite numeric options, quiet-zone dimensions 0–16, quiet-zone
  module invariance, text/byte equivalence at forced versions, byte-list
  capacity transitions, oversized forced-version payloads through all four
  entry points, empty vs NUL payloads, option key order, call independence, and
  malformed byte positions.
- `tests/media_qr_encode_slice3_spec_compliance_test.rbl` — 8 tests with
  independent Python `qrcode` (BSD-2-Clause) byte-mode checksums for all
  versions 1–10 at all four ECC levels, all eight masks at versions 2 and 7,
  both format-information copies, version-information words for versions 7–10,
  alignment patterns, finder separators, timing patterns, and dark modules.
- `tests/media_qr_encode_slice3_stress_test.rbl` — 4 tests covering exact
  capacity encodes for versions 4 H, 7 Q, and 10 L, one-byte-overflow rejects,
  repeated deterministic version 2 encodes across all masks with interleaved
  noise, automatic mask stability across mixed text/byte payloads, and full
  byte-length version-selection sweeps for M and Q.

## Slice 2 Follow-up Hardening

Additional edge-case work after the Slice 3 pass, with all earlier tests and the
public API preserved:

- `src/media_qr_encode.rbl` now defines `MAX_QUIET = 1024` and rejects larger
  quiet zones before text/SVG rendering, preventing pathological widths such as
  `1e300` from attempting unbounded allocation. The compatibility `.rb` copy is
  still preserved unchanged.
- `tests/media_qr_encode_slice2_resource_unicode_test.rbl` adds seven tests for
  Unicode text versus explicit UTF-8 bytes (astral, combining, NUL, accented),
  long multibyte payloads, exactly integral float options, quiet-zone widths
  from 0 through 256 plus the 1024 maximum, rejection of widths above the limit
  through all four entry points, and error recovery that leaves later
  deterministic encodes unchanged.
- The root `modules/media_qr_encode.rbl` symlink points at the canonical source
  so root-level `rb test packages/media_qr_encode/tests/...` also exercises the
  hardened implementation.

## Verification

- `rb test` for all three new Slice 3 files: 23/23 passing.
- `rb test` for the Slice 2 follow-up file: 7/7 passing.
- `bash ops-core/verify.sh media_qr_encode target-repo`: exit 0, `[PASS]
  Package 'media_qr_encode' passed delta verification (12 test file(s))`.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Behavior continues to follow ISO/IEC 18004:2015 QR Code Model 2 and the
permissively licensed references recorded in `rb.toml`: Project Nayuki
`qrcodegen` (MIT), Kazuhiko Arase `qrcode-generator` (MIT), with independent
golden vectors from Python `qrcode` (BSD-2-Clause). This package remains an
original pure-Redblue implementation with no copied upstream source, FFI shims,
native extensions, or external processes.
