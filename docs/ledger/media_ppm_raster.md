# media_ppm_raster — Slice 3 Hardening Ledger

Package: `packages/media_ppm_raster` (pkg-media.graphics.ppm-144)
Concept id: `media.graphics.ppm_raster`
Scope: Slice 3 hardening. The existing public API and all 40 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/media_ppm_raster.rb`, mirrored through the package-local
`packages/media_ppm_raster/modules/media_ppm_raster.rb` symlink and the
repo-root `modules/media_ppm_raster.rb` symlink):

- Added `_mpr_is_finite()` using the standard `value is not value` (NaN) and
  `value - value is not 0` (infinity) probes. `_mpr_is_whole()` now requires a
  finite number before checking `math.floor`, so every whole-number validation
  path inherits finite-input protection.
- Added `MAX_COORDINATE` (`1,000,000,000`), `_mpr_coord()`, and
  `_mpr_extent()`. Coordinates are validated to the inclusive range
  `[-MAX_COORDINATE, MAX_COORDINATE]`; rectangle extents are validated to the
  inclusive range `[0, MAX_COORDINATE]`.
- `set_pixel`, `set_pixels`, `fill_rect`, `draw_line`, and `get_pixel` now use
  the bounded helpers instead of the unbounded integer helper. This rejects
  values that could make `abs(x1 - x0)` or `2 * dy * step` overflow the VM's
  finite-number arithmetic before Bresenham clipping begins.
- No public signatures, return shapes, color forms, clipping rules, PPM output,
  buffer identity semantics, or existing behavior inside the caps were
  changed.

README now documents the coordinate/extent cap and the new test files.
`rb.toml` port notes record the Slice 3 validation and overflow protection.

## Tests

- `tests/media_ppm_raster_test.rb` — existing 40 tests (unchanged, passing).
- `tests/media_ppm_raster_hardening_test.rbl` — 26 tests: finite/whole
  predicates, inclusive coordinate and extent caps with prefixed errors,
  atomic rejection of overflow-prone public arguments, extreme in-cap clipping,
  exact pixel-count boundaries, every documented color form, malformed hex at
  every length and digit position, numeric gray boundaries, 1x1 corner writes,
  mixed duplicate batch entries, malformed batch atomicity, single-row and
  single-column rectangles, over-cap extent rejection, one-point-per-step
  Bresenham coverage across all octants, fully-outside clipping, canonical PPM
  header/whitespace, width sweeps up to 100 columns, row-major sample order,
  integer token ranges, buffer lifecycle and registry clearing, and direct
  internal-helper checks.
- `tests/media_ppm_raster_stress_test.rbl` — 8 tests: a 512x512 fill and border
  export, 2000-pixel-wide and tall canvases, a 10,000-pixel batch write, long
  diagonals and anti-diagonals, all 256 gray levels, 200 live buffers with
  selective deletion, repeated clipped line sweeps, and 99 nested overlapping
  rectangles.

## Verification

- `rb test` for all three files: 74/74 passing (40 + 26 + 8).
- `bash ops-core/verify.sh media_ppm_raster target-repo`: exit 0,
  `[PASS] Package 'media_ppm_raster' passed delta verification (3 test file(s))`.
- `rb lint` passes for the source and both new test files.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Plain PPM P3 output continues to follow the Netpbm specification. Drawing and
clipping semantics continue to be modelled on the Python Pillow PPM plugin
(MIT-CMU) and `stb_image_write` (MIT/public domain) as recorded in `rb.toml`.
This package remains an original pure Redblue implementation with no copied
upstream source and no FFI shims.
