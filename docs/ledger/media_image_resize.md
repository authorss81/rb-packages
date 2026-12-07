# media_image_resize — Slice 2 Hardening Ledger

Package: `packages/media_image_resize` (pkg-media-103)
Scope: Slice 2 hardening. Existing public API and all 28 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/media_image_resize.rb`, mirrored through
`modules/media_image_resize.rb`):

- Added `_mir_is_finite()` using the standard `value is not value` (NaN) and
  `value - value is not 0` (infinity) probes so whole-number and dimension
  checks cannot accept non-finite values.
- Dimension validation now requires finite whole numbers and rejects values
  above `MIR_MAX_DIMENSION` (`1,000,000`). Crop origins and sizes share the
  same bound.
- Added `MIR_MAX_PIXELS` (`4,000,000`) and reject oversized source images,
  target images, and expanded rotations before allocating or iterating output.
  Flat-record, row-list, and `data`-alias inputs are all covered.
- Added `MIR_MAX_CHANNELS` (`256`) and reject pixels whose consistent channel
  count exceeds the cap.
- Added `MIR_MAX_SAMPLE_MAGNITUDE` (`1e300`) and reject pixel channels and
  rotation backgrounds above the cap. This turns extreme finite inputs such as
  `1.7e308` into package-prefixed errors instead of raw VM overflow during
  bilinear blending.
- `_mir_pixel_is_valid()` now requires finite channel values, and
  `_mir_pixel_in_range()` separately enforces the magnitude cap.
- `_mir_normalize_angle()` rejects non-finite angles while preserving modulo
  360 normalization for finite positive and negative angles.
- Rotation background validation now also enforces the sample magnitude cap.
- Row-list inputs are bounded by dimension and pixel caps before flattening.
- No public signatures, return shapes, canonical `{width, height, pixels}`
  outputs, edge-clamping rules, or existing behavior inside the limits were
  changed.

## Tests

- `tests/media_image_resize_test.rb` — existing 28 tests (unchanged, passing).
- `tests/media_image_resize_hardening_test.rb` — 37 tests: single-pixel and
  constant-image expansion, edge clamping when shrinking and widening single
  rows/columns, exact ramp interpolation, negative whole samples, whole-input
  rounding, downscale averaging, `data` alias handling, canonical output
  records, input immutability, every crop corner, clipping at the last pixel,
  channel-preserving crops, equivalent and negative rotation angles, exact
  quarter-turn channel remapping, tall/wide rotation, constant preservation
  under arbitrary angles, clipped corners, scalar backgrounds, single-pixel
  rotation, malformed containers, incomplete records, invalid dimensions,
  ragged rows, pixel-count mismatches, invalid pixel shapes and channel
  values, channel-cap and magnitude-cap rejection, oversized source/target
  dimensions and areas, malformed crop rectangles, malformed angles, expansion
  flags, and backgrounds, plus oversized background magnitude rejection.
- `tests/media_image_resize_stress_test.rb` — 11 tests: nearest identity for
  sizes 1–12, bilinear identity for sizes 1–10 with fractional samples,
  constant preservation across five up/downscale ratios for grayscale and RGB,
  channel-shape preservation across four aspect ratios, monotonic bounded
  ramps under both resamplers, every single-pixel crop position in a 6×5
  image, four quarter-turns restoring landscape and portrait images, a large
  constant image under arbitrary rotation, a crop→resize→rotate→restore
  pipeline, a 64×64 grayscale downscale/upscale range check, and RGBA channel
  preservation through rotation.

## Verification

- `rb test` for all three files: 76/76 passing.
- `bash ops-core/verify.sh media_image_resize` (run from `ops-core/`):
  exit 0, `[PASS] Package 'media_image_resize' passed delta verification
  (3 test file(s))`.
- `rb lint` passes for the source and both new test files.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Resampling, cropping, and rotation semantics continue to follow the Rust
`image` crate (MIT OR Apache-2.0) and Python Pillow (MIT-CMU) as recorded in
`rb.toml`. This package remains an original pure Redblue implementation with
no copied upstream source and no FFI shims.
