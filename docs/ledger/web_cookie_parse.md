# web_cookie_parse — Slice 3 Hardening Ledger

Package: `packages/web_cookie_parse` (pkg-web-162)
Concept: `web_web_cookie_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, RFC 6265 attribute
validation, and bounded stress testing. All existing public APIs and every
existing test are preserved unchanged. The package remains pure Redblue with no
FFI, native shims, external processes, or placeholder markers.

## Source change

`src/web_cookie_parse.rb` (resolved through `modules/web_cookie_parse.rb`):

- Fixed a parser crash on bare value-less known attributes. A Set-Cookie such
  as `sid=abc; Path`, `sid=abc; Domain`, or `sid=abc; Expires` assigned a
  boolean flag value, and the Path/Domain/Expires validation then evaluated
  `trim` on that non-text value. Depending on evaluation order this raised a
  catchable `trim was called with arguments it cannot use` error instead of
  ignoring the malformed attribute. The check now tests the value type first
  and only calls `trim` for text. This covers raw Set-Cookie text,
  attribute-only text, labeled and unlabeled list forms, and
  `cookie_attributes`.
- No public signatures, return shapes, or documented valid-input behaviour were
  changed.

## Tests

Existing files, unchanged and passing:

- `tests/web_cookie_parse_test.rb` — 54 tests.
- `tests/web_cookie_parse_hardening_test.rb` — 43 tests.

New canonical `.rbl` files:

- `tests/web_cookie_parse_slice3_test.rbl` — 19 tests:
  - bare `Path`/`Domain`/`Expires`/`Max-Age`/`SameSite`/`Priority` attributes
    are dropped without raising in every text and list form;
  - empty, escaped, quoted, and unterminated quote boundaries are unquoted
    exactly once;
  - control bytes (NUL, CR, LF, VT, FF, US, DEL, ESC) never survive
    serialization in names, values, Path, Domain, Expires, or extras;
  - percent escapes produced by serialization remain stable through parsing and
    re-serialization;
  - `Max-Age` accepts signed integer forms and rejects `+`, repeated signs,
    internal spaces, decimals, empty values, and non-ASCII digits;
  - `SameSite` and `Priority` trim, fold case, canonicalise, and reject unknown
    values;
  - legal `Path`, `Domain`, and `Expires` values are retained, including a
    quoted RFC 1123 Expires date with a comma;
  - RFC 6265 token normalization for names, including `:`, `/`, `"`, `,`, `\`,
    `=`, spaces, and parentheses;
  - default value quoting versus `raw: yes` percent encoding for spaces, tabs,
    commas, semicolons, quotes, and backslashes;
  - pair and record extras cannot inject CRLF or a second header;
  - non-record option values fall back to an empty option set;
  - Cookie/Set-Cookie record passthrough and attribute-only record parsing;
  - mixed label/record/duplicate list headers keep request order and last-value
    duplicate semantics;
  - reserved `$` request entries are skipped while `$` bytes inside values
    survive, and names remain case-sensitive;
  - duplicate attribute aliases keep the last valid value;
  - unknown attribute punctuation and empty values are retained;
  - `get_cookie_value` direct-field precedence and junk-shape tolerance;
  - a malformed-input matrix exercises all three parser entry points without
    raising.
- `tests/web_cookie_parse_slice3_stress_test.rbl` — 6 tests:
  - exact name (1,024) and value (65,536) length caps, including one-over
    rejection and both parse and serialize paths;
  - exact Path/text-extra length caps (16,384) and one-over omission;
  - the 1,024-attribute cap for serialized and raw-parsed cookies;
  - 500 quoted Cookie values with escaped quotes and semicolons plus 300 quoted
    Set-Cookie lines with quoted Path and custom attributes;
  - 600 full Set-Cookie lines with every supported attribute preserving order,
    values, and canonicalisation;
  - 1,000 serialize/parse/re-serialize round trips with stable output.

## Verification

Run from the ops root:

- `bash ops-core/verify.sh web_cookie_parse target-repo`: exit 0,
  `[PASS] Package 'web_cookie_parse' passed delta verification (4 test file(s)).`
  Test totals: 6 + 19 + 43 + 54 = 122 passing, 0 failed.
- `rb lint src/web_cookie_parse.rb`,
  `rb lint tests/web_cookie_parse_slice3_test.rbl`, and
  `rb lint tests/web_cookie_parse_slice3_stress_test.rbl`: exit 0.
- `rb format --check` passes for the source and both new `.rbl` test files.

No `[BLOCKED_BY_CORE]` condition was encountered.
