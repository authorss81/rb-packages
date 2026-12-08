# sys_glob_match — Hardening Ledger

Package: `packages/sys_glob_match` (pkg-sys-106)
Scope: Slice 2 hardening plus review rounds 2-4. Public function names and
return shapes are preserved. Two unsafe compatibility behaviours were
intentionally removed: subject-as-pattern argument reversal and raw-regex
compiled records.

## Slice 2 changes

Source (`src/sys_glob_match.rb`, exposed through the `modules/` symlink):

- Added POSIX named character class support inside bracket expressions:
  `[[:alnum:]]`, `[[:alpha:]]`, `[[:ascii:]]`, `[[:blank:]]`, `[[:cntrl:]]`,
  `[[:digit:]]`, `[[:graph:]]`, `[[:lower:]]`, `[[:print:]]`, `[[:punct:]]`,
  `[[:space:]]`, `[[:upper:]]`, `[[:word:]]`, and `[[:xdigit:]]`.
- Added `SGM_POSIX_CLASSES` and `_sgm_parse_posix_class()` so POSIX classes are
  recognised before ordinary bracket members are escaped. Unknown names fall
  back to the previous valid literal-ish class behaviour instead of producing
  an invalid regular expression.
- POSIX class tokens are excluded from range endpoint detection, so constructs
  such as `[[:alpha:]-z]` compile to a valid class instead of an unstable range.
- Replaced the inline brace-expansion limit with
  `SGM_MAX_ALTERNATIVES` (10000) and kept the existing catchable error message.

README documents POSIX classes, the unknown-class fallback, and the expanded
hardening coverage.

## Review round 2 changes

Source:

- `glob_is_match` now always uses canonical pattern-first order for text
  arguments. `_sgm_looks_like_pattern()` and the automatic subject-as-pattern
  reversal were removed. A compiled record is still accepted in either argument
  position; the other argument is the subject text.
- Compiled records must contain a `pattern` field. Raw regex-only records are
  rejected. If a record contains `regex`, it must exactly equal the regex
  recomputed from `pattern`; otherwise the record is rejected. This prevents a
  raw regex such as `.*` from bypassing glob anchoring or segment rules.
- `glob_compile(record)` now normalises a valid record by recomputing its regex,
  path mode, and alternatives from `pattern`.
- `glob_is_pattern(record)` inspects the record's `pattern` field instead of
  treating every record as a glob pattern.
- Path mode is derived once from the original whole pattern and applies to every
  brace alternative. A pattern such as `{a/b,c*}` is path aware for both `a/b`
  and `c*`.
- Reworked scanning around byte data and list joining. Hot paths no longer call
  `text.slice` for every character or repeatedly grow strings per character.
- Added `SGM_MAX_EXPANSION_STEPS` (50000) and `SGM_MAX_EXPANSION_BYTES`
  (16 MiB) alongside `SGM_MAX_ALTERNATIVES`. `_sgm_check_simple_budget()` checks
  alternative count, expansion steps, and estimated expanded bytes before
  materialising candidates.
- Added a fast parser/expander for non-nested brace segments and retained the
  deque-based fallback for nested, adjacent, escaped, or malformed groups.
- `_sgm_compile_direct()` now emits compact grouped regexes such as
  `(?:rb|txt)` instead of expanding simple brace cross-products into a large
  alternation, while still falling back when a text segment ends with `[`, `\`,
  or `**` immediately before a slash-bearing group.
- Path-aware matching remains a matcher, not a traversal guard. The README now
  states that `.`, `..`, absolute paths, symlinks, and duplicate separators are
  not normalised, and callers using matched names as filesystem paths must apply
  their own containment policy.

README now documents canonical argument order, record validation, raw-regex
rejection, whole-pattern path mode, expansion budgets, and the traversal
boundary.

## Review round 3 changes

Source required no behavioural changes: the round 3 audit exercised empty and
single-part brace groups, nested brace sequences, bracket edge rules, POSIX
class composition, Unicode code points, record normalisation with stale extra
fields, a 200-chunk escaped metacharacter round trip, and malformed delimiter
combinations. Every case already behaved consistently through the public API,
so only tests and this ledger were extended. No `[BLOCKED_BY_CORE]` issue was
found.

## Review round 4 changes

Source:

- `glob_compile()` now derives brace alternatives from the direct segment AST
  when `_sgm_compile_direct()` succeeds. It no longer runs the fallback brace
  expander unconditionally over simple patterns, removing the quadratic
  concatenation path that the previous record builder hit for long runs of
  single-part groups.
- Added `SGM_MAX_EXPANSION_WORK` (2,200,000) and `SGM_MAX_SEQUENCE_NODES`
  (2048). The work budget counts characters combined during cross-product
  construction, and the node cap rejects oversized sequences before list
  growth becomes quadratic. Adversarial single-part brace chains fail quickly
  while ordinary small groups still compile.
- `_sgm_is_pattern()` now follows matcher semantics. It ignores braces entirely
  when the pattern contains an unclosed brace and otherwise reports `yes` for
  any balanced brace group, including `{}`, `{a}`, `{a\,b}`, and nested
  single-part groups. This removes both the under-report for active single-part
  braces and the over-report for patterns whose whole brace structure is
  literalised by an unclosed brace.

Tests:

- Pattern detection regression cases for `a{b}c`, `{}`, `{a\,b}`,
  `{{a}}`, a trailing-unclosed-brace pattern, an unclosed brace paired with a
  wildcard, a stray closing brace before a real group, and escaped braces.
- Direct brace alternative regression cases showing 256 small single-part
  groups compile, while 4000-group direct, nested-wrapped, metacharacter
  fallback, and empty-group adversarial shapes are rejected by the work budget
  or sequence-node cap.
- Dotfile behaviour is pinned to pure wildcard semantics, and the documented
  ambiguity of list-first calls with a bare text second argument is covered.

## Tests

`tests/sys_glob_match_test.rb` — 67 total, all passing. The suite includes the
original coverage plus 32 hardening/stress tests added across Slice 2 and review
rounds 2-4:

- POSIX named sets: alpha, alnum, digit, lower, upper, xdigit, word, ascii.
- POSIX whitespace/punctuation/control precision: space, blank, cntrl, punct,
  graph, print.
- POSIX combinations with negation, ranges, path separators and brace
  alternatives.
- Unknown POSIX class names degrade to a valid literal-ish class without
  raising.
- Brace alternative ordering for nested and adjacent groups, empty
  alternatives, and mixed path/segment alternatives.
- Globstar zero-directory forms, trailing `**/`, root `/**`, exact slash
  matching, and segment boundary preservation.
- Escaped `]`, `}`, backslash, trailing backslash, and escaped text round trips
  across CR/LF, tabs, slashes and Unicode.
- Canonical pattern-first order, including cases where both arguments look like
  globs; subject-as-pattern reversal is asserted not to happen.
- Compiled records in either argument position, including empty records.
- Raw regex records, missing `pattern` fields, non-text patterns, and
  pattern/regex mismatches are rejected.
- Whole-pattern path mode across mixed brace alternatives.
- Traversal documentation cases: `src/*` versus `src/..`, `src/**` versus
  `src/../../etc/passwd`, `*` versus `../../etc/passwd`, and absolute patterns.
- Brace amplification, byte-budget, and step-budget rejection before expensive
  materialisation.
- Non-text and NUL rejection across every public entry point and list item.
- Stress: 50-level nested braces, 1000-member classes, 100 repeated POSIX
  classes, 2000-item lists matched by POSIX/globstar patterns, 500-character
  question runs, and 900-character malformed fragments.
- Round 3: `{}`, `{,}`, `{a}`, and `{a,,b}` empty/single-part brace groups.
- Round 3: nested sequence expansion order for `{a,{b,c}{d,e}}`,
  `{{a,b},{c,d}}`, and escaped braces inside alternatives.
- Round 3: bracket edge rules for `[]]`, `[!]]`, `[-]`, `[a-]`, `[-a]`,
  repeated hyphen classes, `[^]]`, and unclosed classes.
- Round 3: POSIX classes combined with ranges, leading/trailing hyphens, and
  negated multi-class sets; uppercase and over-long class names degrade safely.
- Round 3: Unicode code points for `?`, `*`, Unicode ranges, path segments, and
  escaped literal round trips.
- Round 3: record normalisation ignores stale `path_mode`/`alternatives`/extra
  fields and recomputes from `pattern`.
- Round 3 stress: 200 escaped metacharacter chunks (braces, classes, regex
  characters, slashes) round trip without becoming a pattern.
- Round 3: malformed delimiter combinations such as `[!`, `[^]`, `[[:`, an
  unclosed brace/bracket fragment, `]}`, trailing backslash, `[a-`, `[]`, and
  `[!]` remain literal and consistent between `glob_compile` and
  `glob_to_regex`.
- Round 4: pattern detection agrees with brace matching for single-part, empty,
  nested, escaped-comma, stray-closing, and unclosed-brace patterns.
- Round 4: direct alternatives stay within the expansion work budget; small
  single-part chains compile and large direct, nested-wrapped, or fallback
  metacharacter chains raise a catchable error.
- Round 4: dotfiles remain ordinary characters for `*`, `?`, and positional
  wildcards, and ambiguous list-first calls keep their documented reversal.

## Verification

- `rb test tests/sys_glob_match_test.rb`: 67/67 passing, exit 0.
- `rb lint src/sys_glob_match.rb`: exit 0.
- `rb lint tests/sys_glob_match_test.rb`: exit 0.
- `rb format --check src/sys_glob_match.rb`: exit 0.
- `rb format --check tests/sys_glob_match_test.rb`: exit 0.
- `./verify.sh sys_glob_match` from `ops-core/`: exit 0,
  `[PASS] Package 'sys_glob_match' passed delta verification (1 test file(s)).`
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Glob semantics continue to follow POSIX shell globbing plus the conventions used
by Go `path.Match` (BSD-3-Clause), Rust `globset` (MIT/Apache-2.0), Python
`fnmatch` (PSF-2.0), and the MIT licensed `sys_glob` package in this repository,
as recorded in `rb.toml`. This remains an original pure Redblue implementation
with no copied upstream source and no FFI shims.
