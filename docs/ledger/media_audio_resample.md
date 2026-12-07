# media_audio_resample — Slice 2 Hardening Ledger

Package: `packages/media_audio_resample` (pkg-media-104)
Scope: Slice 2 hardening. Existing public API and all 31 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/media_audio_resample.rb`, mirrored to
`modules/media_audio_resample.rb`):

- Added `_mar_is_finite()` helper using the standard `value is not value`
  (NaN) and `value - value is not 0` (infinity) probes.
- `_mar_rate` now rejects non-finite rates as well as non-positive rates.
- `_mar_count` now rejects non-finite counts; whole-number and positive checks
  are unchanged.
- `_mar_samples` now rejects non-finite sample values in addition to
  non-numeric values.
- Added expansion-factor safety caps: `MAR_MIN_RATE` (0.000000001),
  `MAR_MAX_RATE` (10000000), `MAR_MAX_CHANNELS` (256),
  `MAR_MAX_KERNEL_RADIUS` (128), `MAR_MAX_OUTPUT` (1000000), and
  `MAR_MAX_SINC_WORK` (50000000).
- `_mar_rate` rejects rates below `MAR_MIN_RATE` or above `MAR_MAX_RATE`;
  `_mar_bounded_count` rejects oversized channel counts and sinc radii.
- `_mar_output_length` now checks the output cap before multiplying, avoiding
  floating-point overflow and raw VM errors for extreme rate ratios.
- `resample_sinc` rejects kernel radii and estimated tap counts above the caps
  before entering the inner kernel loop.
- `convert_channels` rejects channel counts above `MAR_MAX_CHANNELS` and
  output expansions above `MAR_MAX_OUTPUT` before allocating output.
- `audio_duration` channel counts use the same bounded validation.
- No public signatures, return shapes, output-length rules, or existing
  behavior were changed for inputs within the caps.

README error behavior now mentions non-finite sample values and rates plus the
documented safety caps.

## Tests

- `tests/media_audio_resample_test.rb` — existing 31 tests (unchanged, passing).
- `tests/media_audio_resample_hardening_test.rb` — 40 tests: empty and
  single-sample inputs, constant-signal preservation, negative/fractional
  samples, edge clamping, immutability, non-integer and floating-point rates,
  rounded output-length contract, per-channel independence, malformed
  containers/values/frames, invalid rates, default-vs-explicit sinc radius,
  radius larger than the sample count, band-limited downsample reconstruction,
  channel duplication/averaging/cycling/grouping, flat-vs-frame conversion,
  duration inference plus mismatch rejection, and regression coverage for tiny
  and huge rates, oversized sinc radii, excessive sinc kernel work, huge
  channel counts, and output-cap/overflow rejection with package-controlled
  error messages.
- `tests/media_audio_resample_stress_test.rb` — new 7 tests: linear identity
  for lengths 0–40, 4096-sample linear upsample bounds, duration preservation
  across six common rate pairs, 256-sample sinc constant preservation across
  seven rate pairs, 1024-sample sinc upsample/downsample tone reconstruction,
  mono→stereo→mono round trips for lengths 0–24, and 512-frame three-channel
  linear/sinc shape and finiteness checks.

## Round 2 Review Fixes

- Frame widths are capped at `MAR_MAX_CHANNELS` before allocation, and both
  resamplers now enforce `frame width * per-channel output frames <=
  MAR_MAX_OUTPUT` before building channel outputs. Equal-rate resampling also
  goes through the same output-length check, so equal-rate frame and mono
  inputs cannot bypass the cap.
- Sinc work is now a global tap budget: the frame path checks
  `output frames * frame width * 2 * radius` before running the kernel, so a
  wide frame cannot multiply the documented work cap by its channel count.
- A lightweight frame-width hint lets over-cap frame lists fail before the
  package validates or copies every sample, keeping rejection cheap.
- Added `MAR_MAX_SAMPLE_MAGNITUDE` (`1e300`) validation so finite but extreme
  samples such as `1.7e308` raise a package-prefixed error instead of reaching
  sinc accumulation or downmix arithmetic and producing a raw VM infinity
  error.
- Added regression tests for the 50x50 frame output-amplification exploit,
  oversized frame widths, unequal per-channel/global sinc work, equal-rate
  frame output caps, and extreme finite sample magnitudes across resampling,
  channel conversion, and duration helpers. The hardening suite is now 44
  tests (82 total across all suites).

## Verification

- `rb test` for all three files: 82/82 passing.
- `bash ops-core/verify.sh media_audio_resample` (run from `ops-core/`):
  exit 0, `[PASS] Package 'media_audio_resample' passed delta verification
  (3 test file(s))`.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Resampling semantics continue to follow librosa (ISC) and SciPy
signal processing (BSD-3-Clause) as recorded in `rb.toml`. This package
remains an original pure Redblue implementation with no copied upstream source
and no FFI shims.
