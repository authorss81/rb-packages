# cli_progress_bar — Slice 3 Hardening Ledger

Package: `packages/cli_progress_bar` (pkg-cli.terminal.progress-147)

Scope: Slice 3 hardening. The existing public API (`version`, `clamp_ratio`,
`format_percent`, `render_bar`, `spinner_frame`, `eta_label`,
`format_progress`) and the original 31-test suite are preserved unchanged. New
edge-case, malformed-input, spec-compliance, and bounded stress coverage has
been added.

## Source changes

`src/cli_progress_bar.rb` (mirrored byte-for-byte by
`modules/cli_progress_bar.rb`):

- Added `_char_code`, `_has_forbidden_control`, and `_reject_controls` helpers.
  Bar glyphs (`fill`, `empty`, `head`, `left`, `right`), custom spinner frames,
  and progress labels now reject C0 controls (except ESC), DEL, C1 controls, and
  the U+2028/U+2029 line/paragraph separators. ESC is deliberately allowed so
  ANSI-coloured decorations and spinner frames keep working.
- Added a `MAX_SPINNER_FRAMES` cap of 10,000 entries for custom spinner frame
  lists, validated in `spinner_frame` before the per-frame scan, so an
  arbitrarily large list cannot drive unbounded work.
- Added `_round_half` and a scaled equivalent inside `_format_fixed` that apply
  a tiny, magnitude-aware tolerance before half-away-from-zero rounding. This
  fixes binary-float boundary cases such as `format_percent(1.005, {decimals:
  2})` and `format_percent(0.01005, {ratio: yes, decimals: 2})`, which now both
  report `1.01%` instead of `1.00%`, without changing the existing outputs in
  the original suite. `eta_label` uses the same half-up helper for fractional
  seconds.
- No public function names, signatures, defaults, return shapes, constants, or
  documented successful-output behaviour were removed or renamed.

## Tests

- `tests/cli_progress_bar_test.rb` — original 31 tests, unchanged and passing.
- `tests/cli_progress_bar_hardening_test.rb` — 13 tests covering wrong option
  field types for every formatter, exact/inclusive `width` and `decimals`
  limits, control-character rejection in glyphs/frames/labels, ANSI
  pass-through, half-away-from-zero percentage and ETA rounding, spinner style
  case/whitespace normalisation, record `frames` precedence, the 10,000-frame
  cap boundary, progress toggle/label edges, malformed totals/currents/labels,
  extreme `clamp_ratio` values, unknown option fields, and package-prefixed
  catchable error messages.
- `tests/cli_progress_bar_stress_test.rb` — 6 tests covering 40 renders at the
  maximum 10,000-column width, 2,000 varied percentage calls, 5,000 positive
  and negative spinner indexes, 3,000 progress updates, ETA formatting across
  durations up to one year, and a full 10,000-entry custom frame list.

## Verification

- `rb test tests/cli_progress_bar_test.rb`: 31/31 passing.
- `rb test tests/cli_progress_bar_hardening_test.rb`: 13/13 passing.
- `rb test tests/cli_progress_bar_stress_test.rb`: 6/6 passing.
- `bash ops-core/verify.sh cli_progress_bar target-repo`: exit 0,
  `[PASS] Package 'cli_progress_bar' passed delta verification (3 test file(s))`.
- `rb lint` on the source and both new test files: clean.

No `[BLOCKED_BY_CORE]` findings were encountered.
