# net_idna_label — Slice 2 Hardening Ledger

Package: `packages/net_idna_label` (pkg-net-208)
Concept: `net_net_idna_label`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All earlier public APIs
(`validate_label`, `to_ascii`, `to_unicode`, `normalize_label`) and every earlier
test are preserved unchanged. The package remains pure Redblue with no FFI,
native shims, external processes, or placeholder markers.

## Residual run

`ops-core/verify.sh net_idna_label target-repo` already passed before this slice,
so the existing source path and 52-test `.rb` suite were preserved. This slice
adds defense-in-depth bounds, a new canonical `.rbl` suite, and metadata
updates. Version bumped to `0.2.0`, then to `0.2.1` when the edge/stress suite
below was added.

## Source hardening

`src/net_idna_label.rb`:

- Added named limits `IDN_MAX_LABEL_OCTETS` (63), `IDN_MAX_NAME_OCTETS` (253),
  `IDN_MAX_LABEL_INPUT_CHARS` (252), `IDN_MAX_NAME_INPUT_CHARS` (1016),
  `IDN_MAX_NAME_INPUT_CODEPOINTS` (254), and `IDN_MAX_PUNY_SUFFIX_OCTETS` (59).
  All previous magic numbers now use these constants with identical behavior.
- `idn_puny_encode` now stops as soon as a generated suffix exceeds 59 octets.
  Any such suffix would produce an A-label longer than 63 octets and was already
  rejected by every caller, so accepted inputs are unchanged while crafted
  labels no longer build an oversized intermediate string.
- `idn_puny_decode` now rejects an overlong suffix immediately. Valid A-label
  suffixes are at most 59 octets because the full label is capped at 63.
- The non-ASCII branch of `idn_label_to_ascii` now rejects a mapped label that
  becomes entirely ASCII, matching the existing `to_unicode` guard. Non-ASCII
  input is expected to produce a real `xn--` A-label, not an ASCII passthrough.
- `idn_is_forbidden_code` now rejects surrogates, the BMP and astral private-use
  ranges, code points above `U+10FFFF`, and noncharacters in every plane
  (`U+FDD0`–`U+FDEF` plus the final two code points of each 65,536-code-point
  plane). These were already rejected through Unicode general-category checks,
  so this is a defense-in-depth guard that does not change accepted inputs.

## Additional edge/stress suite

`tests/net_idna_label_slice2_edge_stress_test.rbl` (9 tests) uses explicit
UTF-8 byte sequences so forbidden astral code points are tested without relying
on escape parsing. It covers:

- Astral noncharacters (`U+1FFFE`, `U+2FFFF`, `U+3FFFE`, `U+EFFFE`, `U+FFFFE`,
  `U+10FFFF`), BMP/astral private-use ranges, variation selectors, and combining
  enclosing marks, alone and embedded in labels and names.
- Format controls, bidi controls, line/paragraph separators, zero-width
  characters, and DEL/C1 controls across all four public APIs.
- Valid astral letters next to those forbidden planes (Deseret `U+10400` and CJK
  Extension B `U+20000`) to prove the new guard is not over-broad.
- Dot-equivalent separator mixtures with root, empty-label, and trailing-root
  structure.
- Normalization-only whitespace trimming across tab, newline, CR, vertical tab,
  form feed, NBSP, em space, and ideographic space.
- Precomposed Latin-1 label round-tripping and rejection of decomposed
  combining sequences.
- Numeric and leading-digit LDH labels plus hostname/root combinations.
- Bidi hyphenated Hebrew/CJK labels and mixed RTL/LTR or mixed digit rejection.
- Malformed, non-LDH, numeric-overflow, and 200-character oversized A-label
  suffixes, including uppercase canonical round-tripping.

## Test hardening

`tests/net_idna_label_slice2_hardening_test.rbl` (12 tests) adds:

- Uniform rejection of non-text values and empty/whitespace-only inputs across
  all four public APIs.
- An exhaustive single-code-point sweep over all 128 ASCII values, pinning LDH
  acceptance, case folding, root-dot handling, and rejection of controls,
  spaces, punctuation, underscore, backslash, and DEL.
- An exhaustive hyphen/reserved-position matrix for every 1- to 5-character
  label over `{a, -, 0}` (363 labels), including reserved positions 3 and 4.
- RFC 3492 and real-world IDN vectors: Chinese, Czech, Japanese, Russian,
  Korean, Greek, German, Thai, Lao, Cherokee, Arabic, and Hebrew labels checked
  for canonical A-label output, uppercase round-tripping, normalization, and
  decode/re-encode stability.
- Astral-plane labels from Deseret, Osage, CJK Extension B, Gothic, Old Italic,
  Adlam, and Old Hungarian, plus emoji, private-use, noncharacter, and maximum
  code point rejection alone and inside names.
- An exhaustive two-character printable A-label suffix sweep (excluding dot)
  asserting every accepted suffix is canonical/idempotent and every rejected
  suffix is uniformly rejected.
- Malformed and overflowing Punycode suffixes, including the exact 63/64-octet
  suffix boundary and a 59-octet accepted suffix.
- UTS46 dot-equivalent separator composition with root, trailing-dot, leading
  empty, doubled, and mixed ASCII-dot forms.
- Non-NFC, compatibility, C0/C1 control, zero-width, noncharacter, fullwidth,
  enclosed, Roman-numeral, and ligature rejection, with precomposed Latin
  accents still accepted.
- The exact 127-label (253-octet) hostname boundary with 128-label rejection,
  plus 4,096-character label/Unicode and 2,048-label raw-input stress.
- Bidi numeral matrices for Arabic-Indic, extended Arabic-Indic, European, and
  mixed digit endings, leading-digit rejection, and mixed RTL/LTR rejection.
- Trimming boundaries for normalization and cross-API idempotence over an
  international corpus (ASCII, Latin, Greek, CJK, Korean, Arabic, Hebrew, Thai,
  Lao, Cherokee, and astral labels).

## Verification

- `rb test tests/net_idna_label_slice2_hardening_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/net_idna_label_slice2_edge_stress_test.rbl`: 9/9 passing, exit 0.
- `rb lint src/net_idna_label.rb`,
  `rb lint tests/net_idna_label_slice2_hardening_test.rbl`, and
  `rb lint tests/net_idna_label_slice2_edge_stress_test.rbl`: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (3 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.
