# cli_box_table — Slice 3 Hardening Ledger

Package: `packages/cli_box_table` (pkg-cli.terminal.box-146)
Concept: `cli.terminal.box_table`
Scope: Slice 3 hardening of the existing pure Redblue box-drawing and table
renderer. All existing public APIs, manifests and test files are preserved
unchanged. No FFI shims, host calls, placeholders or TODOs are used.

## Source

`src/cli_box_table.rb` (mirrored to `modules/cli_box_table.rb`) was extended in
backwards-compatible ways:

- Unicode bidi embeddings, overrides and isolates (U+202A-U+202E and
  U+2066-U+2069) are now rejected alongside C0/C1 controls and U+2028/U+2029 in
  box content, table cells, headers and titles. The same check is applied inside
  OSC-8 parameters and URIs so a hyperlink cannot reorder the rendered frame.
  Emoji ZWJ sequences, variation selectors, combining marks and other
  presentation characters remain allowed.
- `title_align` is validated whenever it is supplied, even when no title is
  drawn, so malformed options fail consistently instead of being silently
  ignored.
- Divider `position` values must be text (or absent). Non-text values such as
  numbers, lists and records are now rejected instead of silently falling back
  to the middle junction; absent or `nothing` still defaults to `middle`.
- Numeric-width dividers (`divider(3, {position: ...})`) now validate the same
  `position`/`where` option instead of silently ignoring it. The canonical
  position parser is shared by the numeric and column-list forms, so unknown
  positions such as `"diagonal"` and empty strings fail for both while
  `nothing` still means `middle`.
- `pad_cell`/`align_right` now reject raw C0/C1 controls, U+2028/U+2029,
  bidi overrides and truncated/malformed escape sequences, matching the
  validation already applied to table cells and box titles. Valid SGR and
  OSC-8 hyperlinks remain accepted and are measured by visible width only.
- `_repeat` now uses bounded binary doubling instead of one append per column.
  Output is identical for every existing input, but long dividers, padding and
  fixed box widths no longer pay quadratic concatenation for ordinary sizes.
  This is what makes the 4 KiB dividers, 1 KiB boxes and 64-column layouts in
  the stress suite practical.
- All previous renderers, aliases, option names, border styles, width rules and
  error paths are unchanged.

## Tests

Existing `tests/cli_box_table_test.rb` (40 tests) is untouched and still passes.

New canonical `tests/cli_box_table_hardening_test.rbl` (14 tests):

- Bidi embeddings/overrides/isolates rejected on every text surface: cells,
  headers, box content, titles and OSC-8 URLs, while ZWJ family emoji and LRM
  text remain accepted.
- `title_align` validation with and without a title.
- Boolean-ish option aliases (`on`/`off`, `true`/`false`, `1`/`0`) for
  `has_header`, `show_header`, `strict_width` and `row_separators`, plus
  rejection of unknown words.
- Deterministic conversion of negative numbers, fractions, booleans, `nothing`,
  numeric headers and numeric titles.
- Empty lists, empty cells, `nothing` lines, header-only tables, consumed empty
  headers, zero-column tables and empty divider column lists.
- Partial custom style records, style-name case/spacing normalization and
  invalid per-character style fields.
- Malformed padding, fill, alignment and width options across boxes, tables,
  dividers and `pad_cell`, including emoji and combining-mark fills.
- Divider zero widths, empty columns, string style arguments and per-column
  junction styles, plus rejection of non-text divider positions.
- Malformed table shapes (non-list tables, missing rows, non-list headers, bad
  rows/cells, non-list or undersized column widths) and strict-width mismatch.
- SGR, C1 SGR and OSC-8 (ST- and BEL-terminated) hyperlinks measured by visible
  text, plus truncated/injected OSC rejection.
- Wide CJK/emoji box alignment and left/center/right titled empty boxes.
- Ragged-row alignment, per-column alignment validation and a complete
  C0/DEL/C1 control sweep.

New canonical `tests/cli_box_table_stress_test.rbl` (7 tests):

- A 200-row, 6-column table with row separators: 403 lines, equal widths,
  right/left alignment and value spot checks.
- A 400-line box with empty, short and growing lines: 402 equal-width lines and
  stable corners.
- 4096-column dividers, 4096-column padding, 1024-column boxes and the bounded
  repetition path.
- A 64-column header/data table with every line equal width.
- 80 rows of CJK, emoji, ZWJ family and accented text with stable borders and
  separators.
- A 200-character centered title inside a 400-column padded box.
- 100 repeated renders of a wide table that must stay byte-identical.

New canonical `tests/cli_box_table_edge_spec_test.rbl` (13 tests):

- `pad_cell`/`align_right` reject C0/DEL/C1 controls, U+2028/U+2029, bidi
  overrides and truncated escapes, while SGR and OSC-8 hyperlinks still pad by
  visible width.
- Numeric dividers validate `position`/`where`, including non-text, empty and
  unknown values, and honour `nothing` as the middle default.
- Option containers accept `nothing`, style-name strings and records; numbers,
  lists, booleans and other shapes raise for boxes, tables and dividers.
- Table record precedence: `rows` beats `data`, `headers` beats `header`, and
  option-level headers override record headers; malformed `data`/`rows` raise.
- Hidden and empty header lists keep column counts and row separators stable.
- Zero-width columns produce valid top/middle/bottom junctions, including with
  `padding: 0` and `row_separators`.
- Padding alias precedence (`x` then `horizontal` then explicit sides; `y` then
  `vertical` then explicit top/bottom), unknown keys ignored and empty lists.
- Explicit column widths and header/data alignment lists validate every entry
  while ignoring unused trailing entries.
- ANSI SGR and OSC-8 links are measured by visible width in box content, box
  titles and table headers; malformed escapes and C1 DCS/CSI still raise.
- Scalar titles, headers and cells convert deterministically, including empty
  titles and rejection of list/record titles.
- Combining marks, ZWJ sequences, skin tones, keycaps, flags, halfwidth and
  fullwidth forms and Hangul syllables keep columns aligned.
- Boolean options reject numbers, lists and records.
- A 64-column zero-width table and a 32-column empty row-separator table keep
  every line and junction aligned at scale.

## Verification

- `bash ops-core/verify.sh cli_box_table target-repo` (run from the ops root):
  exit 0, `[PASS] Package 'cli_box_table' passed delta verification (4 test
  file(s))` with 74/74 tests passing (40 original + 14 hardening + 7 stress +
  13 edge/spec).
  This `rb` build takes a test file path rather than a tests directory, so the
  gate invokes every suite file individually.
- `rb lint packages/cli_box_table/src/cli_box_table.rb` exits 0.
- `rb lint` exits 0 for all three canonical `.rbl` test files.

No `[BLOCKED_BY_CORE]` items.

## Attribution

Behaviour continues to follow boxen (MIT), cli-table3 (MIT), Rich (MIT),
comfy-table (MIT), lipgloss (MIT) and Go `text/tabwriter` (BSD-3-Clause) as
recorded in `rb.toml`. The implementation remains original pure Redblue with no
copied upstream source and no FFI.
