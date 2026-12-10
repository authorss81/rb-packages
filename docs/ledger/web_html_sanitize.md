# web_html_sanitize — Slice 2 Hardening Ledger

Package: `packages/web_html_sanitize` (pkg-web-204)
Concept: `web_web_html_sanitize`
Scope: Slice 2 hardening of the existing pure Redblue allowlist HTML sanitizer.
All existing public APIs (`sanitize_html`, `strip_tags`, `escape_attr`,
`allow_tag`) and every existing test file are preserved. No FFI shims, host
calls, placeholders or TODOs are used.

## Source

Canonical `src/web_html_sanitize.rbl` and the byte-identical `.rb` compatibility
copy contain the Slice 2 implementation and this pass's review fixes:

- Existing allowlist behavior, entity handling, URL-scheme filtering, data URL
  raster-image allowlisting, `srcset`/`imagesrcset` candidate parsing, `ping`
  URL-list parsing, namespaced URL attributes, option coercion and error paths
  are unchanged.
- Open-tag name scanning now stops at the first character that can never belong
  to a tag name. Invalid names are rejected immediately instead of scanning the
  rest of the input, keeping adversarial runs of malformed `<` fragments linear.
- An open tag that reaches EOF without an unquoted terminator now returns an
  `unterminated` marker. `sanitize_html` escapes the remaining input once rather
  than retrying every following `<` against the same unterminated tail.
- Closing-tag name scanning gets the same early-invalid guard, and a closing tag
  with no unquoted terminator also returns `unterminated`. This removes the
  equivalent quadratic behavior for long runs such as `</a ` and `</a x`.
- An unclosed quoted attribute cannot hide or leak markup that follows it: the
  remainder is escaped as text, so a later `<script>` or event handler remains
  inert text instead of being parsed as markup.
- Ordinary raw-text and drop-content semantics are unchanged: `<script>` with a
  terminator still drops through its closing tag, while `<script` without a
  terminator is escaped as text.

## Tests

Five suites (96 tests) are kept and extended; no previous test was deleted:

- `tests/web_html_sanitize_test.rb` (26 tests): unchanged original nominal suite.
- `tests/web_html_sanitize_slice2_hardening_test.rbl` (22 tests): unchanged.
- `tests/web_html_sanitize_slice2_edge_test.rbl` (10 tests): unchanged.
- `tests/web_html_sanitize_slice2_comprehensive_test.rbl` (32 tests): unchanged.
- `tests/web_html_sanitize_slice2_unterminated_test.rbl` (6 tests): new
  regressions for 2000-fragment unterminated open and closing runs, unclosed
  quoted attributes that attempt to hide later markup, raw-container
  distinctions, idempotence of escaped tails, and mixed malformed fragments.

## Verification

- `bash /home/runner/work/rb-packages-ops/rb-packages-ops/ops-core/verify.sh web_html_sanitize .`
  (run from `target-repo`): exit 0,
  `[PASS] Package 'web_html_sanitize' passed delta verification (5 test file(s))`
  with 96/96 tests passing.
- `rb lint packages/web_html_sanitize/src/web_html_sanitize.rbl` exits 0.

No `[BLOCKED_BY_CORE]` items.
