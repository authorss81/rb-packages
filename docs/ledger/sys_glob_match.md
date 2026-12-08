# sys_glob_match — Hardening Ledger

Package: `packages/sys_glob_match` (pkg-sys-106)
Scope: Slice 2 hardening plus review round 2. Public function names and return
shapes are preserved. Two unsafe compatibility behaviours were intentionally
removed: subject-as-pattern argument reversal and raw-regex compiled records.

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

## Tests

`tests/sys_glob_match_test.rb` — 51 total, all passing. The suite includes the
original coverage plus 20 hardening/stress tests added across Slice 2 and review
round 2:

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

## Verification

- `rb test tests/sys_glob_match_test.rb`: 51/51 passing, exit 0.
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
