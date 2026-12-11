# cli_unicode_width — Slice 2 Hardening Ledger

Package: `packages/cli_unicode_width` (pkg-cli-235)
Concept: `cli_cli_unicode_width`

Scope: Slice 2 hardening for edge cases, malformed inputs, Unicode/East Asian
Width and ECMA-48 specification compliance, and bounded stress testing. All
existing public APIs (`char_width`, `str_width`, `truncate_width`, `pad_width`,
`is_wide`) and the original 35 tests in
`tests/cli_unicode_width_test.rb` (27) and
`tests/cli_unicode_width_hardening_test.rb` (8) are preserved unchanged. The
package stays pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Layout changes

- Added canonical `src/cli_unicode_width.rbl`. The original
  `src/cli_unicode_width.rb` remains and is byte-identical to the canonical
  module, so both import paths behave the same.
- Added `modules/cli_unicode_width.rbl` (package) and repository-root
  `modules/cli_unicode_width.rbl` links beside the existing `.rb` links, so
  `import cli_unicode_width` resolves from both the package root and the
  workspace root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/cli_unicode_width.rbl`, and richer attribution/metadata.
- Added a canonical `.rbl` test plus dedicated Slice 2 hardening,
  specification, and stress suites. The original `.rb` test files are
  untouched.

## Slice 2 source changes

`src/cli_unicode_width.rbl` (mirrored byte-for-byte into
`src/cli_unicode_width.rb`):

- Fixed an exact-width padding bug caused by malformed CSI sequences. When a
  truncated piece ended with an introducer such as `ESC [` or `ESC [31`,
  appending padding spaces made those spaces part of the still-open sequence,
  so `pad_width` could return one column short. Truncation now trims a trailing
  incomplete escape introducer (ESC and C1 forms) after cutting, and iterates
  with the existing trailing-joiner trimming until the output suffix is stable.
  This preserves all previously documented malformed-CSI measurements, including
  `str_width(ESC + "[" + "世") == 2`, while guaranteeing exact padding.
- Added finite-number validation to the shared whole-number helper and to code
  point normalization. Integral floats such as `5.0` remain accepted, while
  fractions, NaN and positive/negative infinity are rejected before `floor`,
  bound checks, or padding loops.
- Added EC-48 SS3 support for `ESC O <final>` and the C1 SS3 form `U+008F`, with
  the final byte constrained to `0x40`-`0x7E`. Valid SS3 sequences are zero
  width and malformed tails leave the following printable byte visible.
- Tightened control-string termination: OSC may end on BEL or ST; DCS, SOS, PM
  and APC end only on ST. This matches ECMA-48/xterm behaviour and keeps BEL
  inside a DCS payload from exposing hidden text.
- Added a `CUW_VERSION` constant and additive `version()` accessor. No public
  signature, return shape, or previously valid input was removed or altered.

## Slice 2 tests

Original suites untouched and passing:

- `tests/cli_unicode_width_test.rb` — 27 tests.
- `tests/cli_unicode_width_hardening_test.rb` — 8 tests.

New `.rbl` suites:

- `tests/cli_unicode_width_test.rbl` (5 tests): canonical nominal, edge, and
  failure coverage for all five public functions plus `version()`, including
  CJK, combining marks, emoji clusters, ANSI escapes, malformed escape tails,
  exact padding, type errors, code-point errors, and recovery after failure.
- `tests/cli_unicode_width_slice2_hardening_test.rbl` (8 tests):
  - Malformed CSI at truncation boundaries across widths 0 through 8, checking
    padding never under-fills and truncation never exceeds the limit.
  - Trailing joiner plus incomplete escape combinations (`ESC [`, `ESC [31`,
    `ESC ]`), repeated joiners, and emoji followed by a dangling joiner.
  - Width validation for `nothing`, booleans, text, lists, negatives,
    fractions, and widths above the documented maximum.
  - Code point/text validation for non-text values, out-of-range numbers,
    fractional numbers, both surrogate boundaries, and the package error
    message contract.
  - Integral-float acceptance for widths and code points, including `-0.0`.
  - A finite-number guard matrix (numbers, fractions, text, `nothing`, lists,
    booleans).
  - A zero-width mark matrix covering combining marks, format controls,
    variation selectors, keycaps and skin-tone modifiers, asserting stable
    truncation and exact padding.
  - Recovery checks proving every public function still works after a rejected
    call.
- `tests/cli_unicode_width_slice2_spec_test.rbl` (6 tests): East Asian
  Width/fullwidth/Hangul jamo boundaries, control/mark/format/variation-selector
  boundaries, emoji presentation/keycap/flag/modifier/ZWJ vectors, ECMA-48
  escape families (CSI, OSC, DCS, SOS, PM, APC, SS3, ESC designations and C1
  forms, plus BEL-vs-ST termination), display-column truncation/padding versus
  bytes/code points, and real-world table-row alignment.
- `tests/cli_unicode_width_slice2_stress_test.rbl` (5 tests): 65,536-byte plain
  ASCII, 5,000 CJK scalars, 1,000 ZWJ family emoji, 5,000 combining sequences,
  the 1,000,000-column maximum and rejection at 1,000,001, 1,000-iteration
  joiner chains, 2,000 flags, and a deterministic 40-sample Park-Miller
  malformed corpus asserting truncate/pad invariants only.
- `tests/cli_unicode_width_slice2_edge_contracts_test.rbl` (5 tests): C1
  DCS/SOS/PM/APC/OSC termination rules (including BEL-vs-ST and swallowed
  payload text), malformed C1 and ESC tails across every boundary from 0 to 6,
  systematic prefix/idempotence/exact-padding invariants for mixed CJK, emoji,
  flag, joiner, combining and escape samples, scalar surrogate/out-of-range
  boundaries with recovery, and zero-width-only plus wide-plus-mark cluster
  contracts.

## Verification

- `rb test tests/cli_unicode_width_test.rb`: 27/27 passing, exit 0 (original
  suite unchanged).
- `rb test tests/cli_unicode_width_hardening_test.rb`: 8/8 passing, exit 0
  (original hardening suite unchanged).
- `rb test tests/cli_unicode_width_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/cli_unicode_width_slice2_hardening_test.rbl`: 8/8 passing,
  exit 0.
- `rb test tests/cli_unicode_width_slice2_spec_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/cli_unicode_width_slice2_stress_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/cli_unicode_width_slice2_edge_contracts_test.rbl`: 5/5
  passing, exit 0.
- `rb lint` on the canonical source and all new `.rbl` tests: exit 0.
- `rb format --check` on the canonical source and all new `.rbl` tests: exit 0.
- `ops-core/verify.sh cli_unicode_width target-repo`: exit 0,
  `[PASS] Package 'cli_unicode_width' passed delta verification (8 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Attribution

Behaviour and range coverage are informed by battle-tested MIT / Apache-2.0
implementations: Go `go-runewidth` (MIT), Rust `unicode-width`
(MIT/Apache-2.0), Python `wcwidth` (MIT), Unicode Standard Annex #11 (East Asian
Width), and the ECMA-48 / xterm control-sequence reference. The implementation
is original pure Redblue with no copied upstream source code, C shims, FFI,
native extensions, placeholders, or external processes.
