# net_hostname_validate — Slice 2 Hardening Ledger

Package: `packages/net_hostname_validate` (pkg-net-117)
Concept: `net_net_hostname_validate`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 22 original tests and every public
API (`hostname_normalize`, `hostname_is_valid`, `hostname_split_labels`,
`hostname_to_ascii`) are preserved unchanged. The package remains pure Redblue
with no FFI, native shims, external processes, or placeholder markers.

## Source changes

`src/net_hostname_validate.rb` (mirrored through the
`modules/net_hostname_validate.rb` symlink):

- Added `NHV_MAX_INPUT_TEXT` (1024 characters) and `NHV_ASCII_WHITESPACE`
  (`" \t\n\r"`) constants plus `nhv_is_ascii_whitespace` and `nhv_trim_ascii`
  helpers.
- `hostname_normalize` now trims only ASCII space, tab, carriage return, and
  line feed at the input edges. Previously the generic `text.trim` silently
  stripped NBSP, OGHAM SPACE MARK, the EN QUAD through HAIR SPACE run, line and
  paragraph separators, NARROW NO-BREAK SPACE, MEDIUM MATHEMATICAL SPACE,
  IDEOGRAPHIC SPACE, vertical tab, and form feed. Those characters now reach
  the strict label validators and are rejected instead of being hidden.
  Existing ASCII-padded inputs such as `"  Example.COM  "` and
  `"\tExample.COM\n"` continue to normalize successfully.
- `hostname_normalize` rejects raw input longer than `NHV_MAX_INPUT_TEXT`
  before trimming or label scanning.
- `nhv_split_hostname` rejects raw input longer than `NHV_MAX_INPUT_TEXT`
  before the trailing-dot checks, interior-dot scan, and `split`. This bounds
  work on pathological names with thousands of labels or a multi-kilobyte
  label while remaining far above the largest valid hostname (253 octets, or
  at most 253 input characters after Unicode encoding constraints).
- Every existing validation, mapping, Punycode, IDNA label, bidi, length, and
  return-shape behavior is unchanged.

No public signatures, return shapes, or documented valid inputs were removed.

## Tests

Existing `tests/net_hostname_validate_test.rb` (22 tests) is untouched and
still passes.

New canonical `tests/net_hostname_validate_hardening_test.rbl` (13 tests):

- ASCII-only normalization trimming around ASCII and Unicode names, root, and
  whitespace-only input, plus rejection of vertical tab, form feed, NBSP,
  OGHAM space, U+2000/U+200A spaces, line/paragraph separators, NNBSP,
  ideographic space, and strict rejection by `hostname_to_ascii` /
  `hostname_is_valid`.
- Oversized raw input rejection for 2,048-character names and 1,100-character
  ASCII padding, covering every public API.
- A complete C0 (U+0000..U+001F), DEL (U+007F), and C1 (U+0080..U+009F)
  control-character sweep inside labels, asserting `nothing`/`no` from all
  public APIs.
- Unicode whitespace and separator rejection inside labels and at normalized
  input edges.
- Format, zero-width, joiner, BOM, bidi embedding/override/isolate,
  private-use, and noncharacter rejection.
- Unicode dot and slash look-alike rejection (`。`, fullwidth dot/slash,
  halfwidth ideographic dot, fullwidth reverse solidus, fraction slash, and
  division slash) while ordinary `example.com` stays valid.
- Idempotence and case canonicalization across an ASCII/Unicode/A-label corpus,
  including `faß.de`, Japanese, Greek, Cherokee, and canonical A-label
  round-trips.
- Root and trailing-dot matrices: `"."`, `"a."`, `".."`, `"..."`, `"a.."`,
  `".a"`, and normalization/strict-predicate differences.
- Malformed and non-canonical A-label rejection (`xn--`, truncated/overflowing
  suffixes, empty encodings, non-canonical rounds, reserved `--` positions),
  plus canonical A-label acceptance.
- Consistent non-text handling (`0`, `1`, `-1`, `3.5`, booleans, `nothing`,
  lists, and records) across all public APIs.
- Total-name boundary checks at 253 and 254 octets with and without a trailing
  dot.
- Pathological stress: 400-label and 600-label names, a 4,096-character label,
  and a 2,048-character name all reject quickly while valid boundary names
  still pass.

## Verification

- `rb test packages/net_hostname_validate/tests/net_hostname_validate_test.rb`:
  22/22 passing, exit 0 (original suite unchanged).
- `rb test packages/net_hostname_validate/tests/net_hostname_validate_hardening_test.rbl`:
  13/13 passing, exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (2 test file(s)).`
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_hardening_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
