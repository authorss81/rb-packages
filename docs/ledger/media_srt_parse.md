# media_srt_parse — Slice 2 Hardening Ledger

Package: `packages/media_srt_parse` (pkg-media-213)
Concept id: `media_media_srt_parse`

Scope: Slice 2 hardening for edge cases, malformed inputs, SubRip
serialization safety, and deterministic stress coverage. All existing public
APIs and the original 35-test `.rb` suite are preserved unchanged. The package
stays pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Source changes

Canonical source: `src/media_srt_parse.rbl`. The original
`src/media_srt_parse.rb` remains in place for compatibility, and the package
loader prefers `.rbl`. `package.json` and `rb.toml` now point at the canonical
`.rbl` entry point.

- Added `_msp_safe_text_lines`, an injection guard used by `format_srt`,
  `shift_timing`, and `merge_cues`. It rejects cue text containing a numeric
  line immediately followed by a valid timing line. The parser deliberately
  accepts cues without a blank separator, so this text shape could otherwise
  serialize as one cue but read back as two cues.
- `format_srt` validates each cue's text before emitting a block.
- `shift_timing` validates cue text before rebuilding cue records.
- `merge_cues` validates every input cue and revalidates the combined text after
  merging, so two individually safe cues cannot produce an unsafe merged cue.
- Existing hardening is retained: BOM stripping; CR, CRLF, NEL, U+2028, and
  U+2029 line-ending normalization; optional/padded indexes; comma or dot
  fractions with one to three digits; long hours; cue settings; safe-integer
  timestamp bounds; blank-line rejection; settings line-break and `-->`
  rejection; offset clamping; nested-track flattening; stable sorting; and
  identical-adjacent-text de-duplication.

No public function signatures, return shapes, or documented valid inputs were
removed.

## Tests

- `tests/media_srt_parse_test.rb` — preserved original suite (35 tests).
- `tests/media_srt_parse_test.rbl` — canonical Slice 2 suite (26 tests):
  nominal field/round-trip coverage; BOM and mixed line endings; optional,
  padded, zero, and large indexes; multiline text and settings; empty and
  BOM-only documents; missing blank separators; malformed document matrices;
  timestamp precision, padding, rejection, and safe-integer boundaries;
  `format_srt` aliases, lists, CRLF, empty text, malformed cues, malformed
  options, and injection guards; shift offset forms, clamping, and failures;
  merge overlap, gap, sorting, tracks, duplicates, empty text, zero-length
  cues, malformed inputs, and cross-cue injection; final-newline and
  separator/Unicode boundary probes; plus 1,000-cue parse/format and
  1,500-cue shift/merge stress gates.

## Verification

- `rb test tests/media_srt_parse_test.rbl`: 26/26 passing, exit 0.
- `rb test tests/media_srt_parse_test.rb`: 35/35 passing, exit 0.
- `bash ops-core/verify.sh media_srt_parse target-repo`: exit 0,
  `[PASS] Package 'media_srt_parse' passed delta verification (2 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.
