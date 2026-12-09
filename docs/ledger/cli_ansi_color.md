# cli_ansi_color - Slice 3 Hardening Ledger

Package: `packages/cli_ansi_color` (pkg-cli-160)
Concept: `cli_cli_ansi_color`
Scope: Slice 3 hardening of the existing pure Redblue ANSI colour styling,
stripping, measuring and colour-support detection module. All previously
working public APIs, manifests and tests are preserved unchanged. No FFI
shims, host dependencies, placeholders or TODOs are used.

## Source

`src/cli_ansi_color.rb` (mirrored by `modules/cli_ansi_color.rb`) was extended
in backwards-compatible ways:

- Colour-name normalisation now treats ASCII vertical tab, form feed, NEL,
  non-breaking space, Ogham space, the en/em/thin/hair space family, line and
  paragraph separators, narrow no-break space, medium mathematical space and
  ideographic space as separators in addition to spaces, tabs, newlines,
  carriage returns, hyphens and underscores. Converted runs collapse to one
  underscore and leading/trailing separators are ignored, so values such as
  `"--bright---cyan--"`, `"bright\u00a0red"` and `"\u3000green\u3000"` resolve
  to the documented colours. The same normalisation is used when a colour
  argument is hexadecimal, so separator-padded values such as `"--#0f0--"`
  work.
- RGB channel validation now rejects non-finite numbers explicitly through a
  shared `_is_finite_number` guard, matching the defensive checks used by the
  numeric packages in this repository. Fractional and out-of-range checks and
  their error messages are unchanged for ordinary values.

No public function names, arguments, return shapes, SGR byte sequences or
error semantics changed.

## Tests

Existing `tests/cli_ansi_color_test.rb` (26 tests) and
`tests/cli_ansi_color_hardening_test.rb` (71 tests) are untouched and still
pass.

New canonical `.rbl` tests:

- `tests/cli_ansi_color_slice3_edge_test.rbl` (16 tests): leading/trailing and
  Unicode separators; malformed names that must not leak text;
  separator-padded hexadecimal forms; malformed hex across `hex_to_ansi`,
  `colorize` and `fg_rgb`; nested background records; overlapping RGB record
  precedence; empty/mixed channel collections; fractional and textual tty
  switches; malformed environment list names; C0/C1 interleaving; UTF-8
  preservation around removed C1 controls; idempotence of malformed sequences;
  reset stability; and three-digit hexadecimal words such as `"bad"`.
- `tests/cli_ansi_color_slice3_boundary_esc_test.rbl` (1 exhaustive test):
  compound CSI/OSC-BEL/DCS-ST/SS3 sequence swept across chunk-boundary offsets
  0 through 18.
- `tests/cli_ansi_color_slice3_boundary_c1_test.rbl` (1 exhaustive test):
  C1 CSI/OSC/DCS plus the legacy double-bracket CSI swept across boundary
  offsets 0 through 14.
- `tests/cli_ansi_color_slice3_stress_test.rbl` (3 tests): deterministic
  mixtures of plain text, valid escapes, malformed/truncated escapes and
  C0/C1 controls; large styled log streams; repeated C1/OSC payloads, each
  asserting idempotence, `visible_len` consistency, no ESC/C1 leaks and exact
  plain-text output.

## Verification

Run from the ops workspace root:

```bash
ops-core/verify.sh cli_ansi_color target-repo
```

Expected and observed: exit code `0` with every `.rb` and `.rbl` test file
passing.

## Blockers

None. No `[BLOCKED_BY_CORE]` items were encountered.
