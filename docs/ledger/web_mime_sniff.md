# web_mime_sniff — Slice 3 Hardening Ledger

Package: `packages/web_mime_sniff` (pkg-web-177)
Concept: `web_web_mime_sniff`
Scope: edge cases, malformed inputs, RFC-style spec compliance, and
deterministic bounded stress. All four public functions, the manifests, the
README contract, and all 23 original tests in
`tests/web_mime_sniff_test.rb` are preserved unchanged. New source and tests use
the canonical `.rbl` extension; the original `.rb` source remains supported and
identical. The nominal suite is also mirrored to
`tests/web_mime_sniff_test.rbl` so the canonical-extension test tree is
complete.

## Changes

Source (`src/web_mime_sniff.rb`, mirrored byte-for-byte to
`src/web_mime_sniff.rbl`):

- Added `has_control_character` and `has_media_control_character`. Path and
  extension parsing now rejects NUL, every C0 control byte, and DEL after
  trimming, so header/query injection attempts fail closed. Media type parsing
  rejects the same bytes except HTAB, which RFC 9110 permits as optional
  whitespace around the media type and parameters.
- Hardened `strip_path_parameters`: a semicolon after a filename that already
  contains a dot is always treated as a path parameter, even when the parameter
  has no `=` and itself contains dots (`report.pdf;v.1` resolves while the
  previously pinned `file;v=1.txt` still fails closed).
- Rewrote `split_semicolons` to accumulate characters in a list and join once.
  The public behavior is unchanged, but very large `Content-Type` parameter
  lists no longer perform repeated per-character string concatenation.
- Added generic `+zip` structured-suffix fallback beside the existing `+json`,
  `+xml`, `+yaml`, and `+toml` fallbacks.
- Appended a final web-payload registry block for subtitle formats (`vtt`,
  `srt`, `ttml`), JSON5 (`json5`), and 3D models (`gltf`, `glb`, `obj`, `stl`,
  `usdz`, `blend`), plus textual classification for the new text-like rows.
- Appended a curated mime-db-aligned registry block for modern source/markup
  (`scss`, `sass`, `less`, `cs`, `ps1`, `bat`, `swift`, `kt`, `scala`, `clj`,
  `hs`, `erl`, `ex`, `jl`, `r`, `dart`, `zig`, `nim`, `sol`, `proto`, template
  languages), data/archive (`sqlite3`, `lz4`, `lzip`, `cpio`, `cab`, `pcap`,
  `pcapng`), e-book/office, camera raw, additional font, and certificate/key
  extensions. Rows are appended after every original row, so no earlier
  extension or media type mapping changes.
- Added `src/web_mime_sniff.rbl` and `modules/web_mime_sniff.rbl`; manifest
  `entry`/`main` and `package.json` `main` now point at the canonical `.rbl`
  entry. The `.rb` source and `.rb` module symlink remain in place.

No public function names, signatures, return shapes, or existing documented
results changed.

## Tests

Existing `tests/web_mime_sniff_test.rb` (23 tests) is untouched and passes.
`tests/web_mime_sniff_test.rbl` mirrors it byte-for-byte (23 tests) so the
canonical `.rbl` tree covers the original nominal contract as well.

New `tests/web_mime_sniff_slice3_edge_cases_test.rbl` (9 tests):

- Repeated dots, hidden names, trailing separators, and Windows/UNC paths.
- Query, fragment, and matrix parameters in every order, including dotted and
  valueless path parameters.
- URL authorities, userinfo, ports, IPv6 hosts, protocol-relative URLs, and
  extensionless paths.
- Unicode filenames with ASCII extensions, full-width dots, percent-encoded
  dots/extensions, and literal plus signs.
- NUL, C0 controls, DEL, and trailing control-byte behavior across all helpers.
- New registry entries and their case-insensitive round trips.
- Generated long names with hundreds of dots, semicolons, and segments.

New `tests/web_mime_sniff_slice3_additional_edge_test.rbl` (7 tests):

- RFC 5987 `charset*` parameters and quoted parameter values containing URLs,
  commas, semicolons, fragments, and hashes.
- Scheme and authority variants (`git+ssh`, uppercase `HTTPS`, `ws`, `wss`,
  `file`, `ftp`), including extensionless authority-only URLs failing closed.
- Matrix parameters in directory segments and filenames, plus extensionless
  names with valueless or dotted parameters.
- Hybrid Windows drive/UNC and URL paths, hidden names, and repeated leading
  dots.
- Registry override precedence (`epub`, `usdz`, `kmz`) ahead of generic
  `+zip`/`+json`/`+xml`/`+yaml`/`+toml` fallbacks, with round trips.
- OWS accepted by media-type helpers while tabs and controls remain rejected in
  path and extension helpers.
- Long Unicode stems, 300 escaped quoted parameters, and 3,000 matrix
  parameters staying deterministic.

New `tests/web_mime_sniff_slice3_malformed_test.rbl` (8 tests):

- Media type structure rejection grid, wildcard near misses, suffix near misses,
  malformed separators, empty tokens, and malformed path/header neighbours.
- Whitespace, quoted parameter, escaped-quote, unclosed-quote, and repeated
  semicolon torture.
- Allowed RFC token characters and forbidden token punctuation, with explicit
  wildcard and leading-`+` rejection.
- Invalid paths/extensions, non-text arguments, oversized tokens, and
  string-like object text.

New `tests/web_mime_sniff_slice3_spec_compliance_test.rbl` (7 tests):

- A frozen canonical extension table covering text, source code, applications,
  archives, office, images, audio, video, fonts, and new Slice 3 entries.
- Case/whitespace invariance and full round trips for canonical media types.
- RFC 6838 token and RFC 9110 OWS handling, including HTAB and quoted `;`.
- Structured-suffix fallback and registry override precedence.
- Textual/binary classification matrix.
- RFC 3986 path/query/fragment and matrix-parameter extraction order.

New `tests/web_mime_sniff_slice3_stress_test.rbl` (6 tests):

- 121-extension sweep through uppercase, dotted, path, URL, and round-trip
  variants.
- 2,000-segment paths, 2,000-pair query strings, 3,000-dot stems, and 20,000-byte
  filenames.
- 1,000 quoted/escaped parameters, 5,000 bare semicolons, and 2,000 repeated
  parameter values.
- A 500-iteration deterministic LCG ASCII fuzz that asserts no helper raises and
  every result has the expected type.
- 500 repetitions of 16 extension aliases, and oversized extensionless/header
  inputs failing closed.

New `tests/web_mime_sniff_slice3_web_formats_test.rbl` (4 tests):

- Subtitle and JSON5 extensions (`vtt`, `srt`, `ttml`, `json5`) across plain,
  case-folded, URL, Windows, and query/fragment forms.
- 3D payloads (`gltf`, `glb`, `obj`, `stl`, `usdz`, `blend`) with exact registry
  precedence ahead of generic `+json`/`+zip` suffix fallbacks.
- Textual/binary classification for the added media types.
- A 100-iteration deterministic sweep of extension, uppercase, nested-path, and
  round-trip lookups.

Total: 87 tests across 8 files, all passing (including the 23-test `.rb`
original and its 23-test `.rbl` mirror).

## Verification

Run from this operations root:

```sh
bash ops-core/verify.sh web_mime_sniff target-repo
```

Result: exit 0, `[PASS] Package 'web_mime_sniff' passed delta verification
(8 test file(s))`. `rb lint` passes for both source copies, the mirrored nominal
suite, and all new test files. No `[BLOCKED_BY_CORE]` items were encountered.

## Known limitation (non-blocking)

Percent-encoded dots and extensions are intentionally not decoded, matching the
existing extraction contract; `file%2Etxt` therefore returns `nothing` rather
than `text/plain`. `mime_from_extension(".env")` treats `env` as an explicit
extension and returns `text/plain`, while `mime_from_path(".env")` keeps hidden
file semantics and returns `nothing`; both behaviors are pinned by tests.

## Attribution

Registry data is derived from jshttp/mime-db (MIT) and jshttp/mime-types (MIT).
Behaviour is modelled on Python `mimetypes` (PSF-2.0), Go `net/http/mime`
(BSD-3-Clause), and the RFC 6838/9110 media type grammar plus RFC 3986 URI path
rules. The implementation remains original pure Redblue with no copied upstream
source, no FFI shims, and no placeholders.
