# media_pcm_wave — Slice 3 Hardening Ledger

Package: `packages/media_pcm_wave` (pkg-media.graphics.pcm-145)
Concept id: `media.graphics.pcm_wave`
Scope: Slice 3 hardening. Existing public API and all 25 original tests are
preserved unchanged. New edge-case, malformed-input, spec-compliance, and
bounded stress coverage was added.

## Changes

Source (`src/media_pcm_wave.rb`, mirrored through the package-local
`packages/media_pcm_wave/modules/media_pcm_wave.rb` symlink and the repo-root
`modules/media_pcm_wave.rb` symlink):

- Added `_mpw_is_finite()` using the standard `value is not value` (NaN) and
  `value - value is not 0` (infinity) probes. `_mpw_number()` now rejects
  non-finite numeric values in addition to non-numbers.
- Added validated entry helpers `_mpw_frequency`, `_mpw_sample_rate`, and
  `_mpw_duration`; all generators use them so every public path shares the
  same finite, sign, and magnitude rules.
- Added inclusive safety caps: `MPW_MIN_SAMPLE_RATE` (`1e-9`),
  `MPW_MAX_SAMPLE_RATE` (`1e7`), `MPW_MAX_SAMPLES` (`1e6`),
  `MPW_MAX_FREQUENCY` (`1e9`), `MPW_MAX_PHASE_MAGNITUDE` (`1e12`),
  `MPW_MAX_AMPLITUDE` (`1e6`), `MPW_MAX_SAMPLE_MAGNITUDE` (`1e150`),
  `MPW_MAX_TRACKS` (`256`), and `MPW_MAX_MIX_SAMPLES` (`1e6`).
- `_mpw_sample_count` now rejects oversized requests before multiplying, using
  `duration > MPW_MAX_SAMPLES / sample_rate`. This avoids raw VM overflow for
  huge durations or rates and preserves the existing `round(rate * duration)`
  contract for all accepted inputs.
- `_mpw_samples` rejects lists longer than `MPW_MAX_SAMPLES`, non-finite
  values, and samples whose magnitude exceeds `MPW_MAX_SAMPLE_MAGNITUDE`,
  preventing overflow in RMS squaring and multi-track accumulation while
  preserving copy-on-input behavior.
- `_mpw_track_list` rejects more than `MPW_MAX_TRACKS` tracks, pre-scans list
  lengths to reject a mixed-sample total above `MPW_MAX_MIX_SAMPLES` before
  copying, then validates every track as before.
- `mix_tracks` caps a custom `limit` at `MPW_MAX_SAMPLE_MAGNITUDE`.
- `clamp_sample` now rejects non-finite values and bounds through the shared
  finite-number validator; inclusive clamping and custom bounds are unchanged.
- No public signatures, return shapes, waveform formulas, duty-cycle
  semantics, default arguments, clipping rules, or existing behavior inside
  the caps were changed.

README now documents non-finite rejection and the inclusive resource limits.
`rb.toml` port notes record the Slice 3 validation and caps.

## Follow-up hardening (post-review)

- Replaced per-sample `push` accumulation in every generator and in
  `mix_tracks` with `append` on a local output list. Output construction is now
  linear rather than quadratic; near-cap generation and mixing complete without
  raw VM step-budget errors.
- `_mpw_samples` no longer copies an input list solely to validate it: it
  validates in place and returns the original list, since sample lists are
  immutable. `_mpw_track_list` likewise validates tracks without copying them.
- Added `MPW_MAX_MIX_WORK` (`2000000` sample operations). `_mpw_track_list`
  rejects `max track length * track count` above that cap with a
  `media_pcm_wave:` error before validation or mixing begins.
- Added `MPW_MAX_CYCLE_MAGNITUDE` (`2^52` cycles, exclusive). All generators
  reject a last-sample `frequency * duration` span plus `abs(phase) / (2*pi)`
  that reaches the cap with a package-prefixed error rather than silently
  producing a degenerate constant square/triangle waveform. `2^52` is the
  first magnitude where IEEE-754 double spacing is `1.0`, so fractional cycle
  position is lost at and above it.
- `_mpw_sample_count` now validates its own sample rate and duration inputs, so
  direct calls cannot reach a core division-by-zero.
- Replaced `export all` with an explicit export list documenting the six public
  functions. The Redblue 0.16.0 VM still resolves underscore-prefixed helpers
  by name through `import ... to X`, so they remain internal by convention
  rather than by access control. Their behavior is covered directly.
- README resource-limit claims now describe the work cap, in-place validation,
  and phase-precision cap accurately.

## Round 2 review fixes

- Corrected the cycle-precision cap from `2^53` to an exclusive `2^52`. The
  guard now bounds `frequency * ((count - 1) / sample_rate) + abs(phase) /
  (2*pi)`, so a permitted span near the cap can no longer be pushed over it by
  a large phase argument. The previously accepted
  `square_wave(1000000000, 0.15, 4800000)` style spans are now rejected instead
  of degenerating into constant output.
- Added boundary tests for acceptance just below `2^52`, rejection at/above it
  for all three generators, rejection of the known degenerate parameter
  combination, and phase-offset rejection.
- Replaced the vacuous helper-export assertion with a real unknown-member
  rejection test plus a direct internal-helper validation test, and removed the
  false claim that helpers are inaccessible through the module surface.
- Extended malformed-argument coverage to the required and optional parameters
  of every generator instead of only `sine_wave`.
- Corrected the README test command for `rb 0.16.0`, which rejects a directory
  argument.

## Round 3 edge extension

- Added `tests/media_pcm_wave_edge_test.rbl` (canonical `.rbl` for new files)
  without modifying the source or any existing test. It covers direct
  `_mpw_wrap01` and `_mpw_is_finite` behavior, signed-zero frequency/duration,
  sub-sample durations, one-cycle phase invariance, inclusive frequency and
  phase maxima on every generator, exact `MPW_MAX_SAMPLES` acceptance and
  overflow rejection through `_mpw_sample_count`, one-sided clamp bounds,
  negative-limit mixing, malformed tracks mixed with valid tracks, nested and
  non-numeric RMS samples, in-place RMS immutability, prefixed validation
  errors, the exact `MPW_MAX_TRACKS` boundary, non-zero-frequency duty-cycle
  extremes, and triangle peak amplitude under phase shift.
- No source changes were required: every new assertion passes against the
  existing validated entry points and caps, confirming the Slice 3 contracts.

## Round 4 review fixes

- Replaced absolute `frequency * time` phase evaluation with incremental
  wrapped-cycle accumulation in `sine_wave`, `square_wave`, and
  `triangle_wave`. The initial phase is wrapped once, then each sample advances
  by `frequency / sample_rate` and wraps modulo one cycle. This removes the
  large-angle error that previously made accepted long-span calls degenerate.
- Moved the precision cap from total cycle span to the per-sample increment
  (`frequency / sample_rate`, exclusive at `2^52`). Long-duration calls with a
  small increment are no longer rejected, while calls whose per-sample
  increment reaches `2^52` still fail with a package-prefixed
  `phase precision` error.
- Corrected `_mpw_sample_count` to accept products in `(MAX, MAX + 0.5)` whose
  rounded count is exactly `MPW_MAX_SAMPLES`, while still guarding the
  multiplication against overflow and keeping `count > MAX` authoritative.
- Validated `_mpw_wrap01` and `_mpw_check_cycle_precision` inputs so direct
  helper calls raise package-prefixed errors instead of raw VM errors.
- Added value-level tests for the reported long-span waveform, a formerly
  degenerate long-span case, non-divisible-rate sample-count boundaries, and
  direct helper validation.

## Round 5 review fixes

- Added `_mpw_reduce_phase`, which reduces large initial phases with a
  compensated multi-part decomposition of `2*pi` (`MPW_TWO_PI_0` through
  `MPW_TWO_PI_4`). Phases within `MPW_DIRECT_PHASE_LIMIT` (`1e6`) keep the
  direct division path so exact small multiples of `2*pi` and half-cycle
  boundaries retain their previous behavior. Larger phases now preserve
  fractional-cycle position instead of collapsing to an integer or the wrong
  side of a duty/segment boundary. For example,
  `square_wave(0, 1, 1, 1, 0.5, 999999999997.516)` now returns `[1]` and
  `sine_wave(0, 1, 1, 1, 999999999997.516)` matches `math.sin(phase)`.
- Wrapped each generator's per-sample `frequency / sample_rate` increment
  modulo one cycle before accumulation. Since the increment's integer part
  does not affect the sampled cycle position, this keeps `cycle + step` below
  `2` and prevents an accepted increment from crossing the `2^52` precision
  cliff during accumulation. The existing exclusive `2^52` increment cap is
  unchanged.
- Added independent-reference regression tests for large positive and negative
  phases: the reported reproducer, the inclusive phase maximum, hard-coded
  high-precision square/triangle expectations, and `math.sin(phase)` as the
  sine reference. Replaced the two self-referential `phase / (2*pi)` expected
  calculations in the hardening suite with those independent references.
- Added a modulo-one increment test showing that `frequency = 4.5` produces the
  same samples as `frequency = 0.5`, and that an integer increment behaves like
  zero.
- Added the repo-root `modules/media_pcm_wave.rb` symlink so
  `import media_pcm_wave` works from the repository root like the other
  packages.

## Tests

- `tests/media_pcm_wave_test.rb` — existing 25 tests (unchanged, passing).
- `tests/media_pcm_wave_hardening_test.rb` — 42 tests: omitted and
  explicit-`nothing` defaults, zero-duration empty output, rounded sample
  counts, sine/triangle reference samples, quarter-cycle phase shifts,
  multiple cycles per duration, zero-frequency DC behavior, exact square duty
  boundaries, negative phase wrapping, zero amplitude silence, inclusive and
  over-cap frequency/phase/sample-rate/amplitude bounds, sample-count overflow
  rejection with package-prefixed messages, extreme finite sample magnitude
  rejection for RMS and mixing, permitted `1e150` magnitudes, clamp boundary
  and extreme-value behavior, malformed clamp values and bounds, unequal-track
  sums and clipping, empty track shapes, input immutability, malformed track
  containers and shapes, track-count and mixed-sample-total caps, oversized
  sample-list rejection, invalid mix limits, analytic RMS values, malformed
  RMS inputs, malformed required and optional arguments for every generator,
  malformed duty cycles, value-level phase assertions, incremental
  accumulation at extreme long spans, formerly degenerate long-span
  acceptance, inclusive boundary acceptance below `2^52`, at/above-cap
  rejection, phase-offset wrapping without a spurious cap rejection,
  non-divisible-rate sample-count boundaries, unknown-module-member rejection,
  and direct internal-helper validation.
- `tests/media_pcm_wave_stress_test.rb` — 9 tests: 4096-sample sine bounds and
  RMS, 4096-sample square level/duty balance, 4096-sample triangle bounds and
  RMS, 16-track mixing with a custom limit, analytic constant/alternating RMS,
  rounded sample-count table, 4096-value clamp sweep, a generate → mix → clamp
  → RMS pipeline over 2048 samples, and a near-cap 1,000,000-sample sine
  generator with value-level phase checks.
- `tests/media_pcm_wave_limits_test.rb` — 3 tests: mixing at the exact
  `MPW_MAX_MIX_WORK` cap with a 1,000,000-sample track completes with the right
  length and values, the 256-track/100,000-sample long-track work-cap case is
  rejected with a package-prefixed error, and `rms_level` validates a full
  1,000,000-sample list without copying it.
- `tests/media_pcm_wave_edge_test.rbl` — 18 added edge tests described in
  Rounds 3 and 5 above (canonical `.rbl` for new files).

## Verification

- `rb test` for all five files: 97/97 passing (25 + 42 + 3 + 9 + 18).
- `bash ops-core/verify.sh media_pcm_wave target-repo`: exit 0,
  `[PASS] Package 'media_pcm_wave' passed delta verification (5 test file(s))`.
- `rb lint` passes for the source and all five test files.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Waveform, RMS, clamping, and track-mixing semantics continue to follow NumPy
(BSD-3-Clause), SciPy signal processing (BSD-3-Clause), Python `audioop`
(PSF-2.0), and pydub (MIT) as recorded in `rb.toml`. This package remains an
original pure Redblue implementation with no copied upstream source and no
FFI shims.
