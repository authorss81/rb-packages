# sys_env_path — Slice 3 Hardening Ledger

Package: `packages/sys_env_path` (pkg-sys.posix.env-148)
Concept: `sys.posix.env_path`
Scope: Slice 3 hardening. Every public function, constant, signature, return
shape, and the original 26-test suite are preserved unchanged. The source was
extended with bounded, catchable resource limits and linear-time scanning, and
the test suite gained 24 new edge-case, malformed-input, specification, and
stress tests in the existing file plus 8 boundary-limit and accepted near-limit
tests in a canonical `.rbl` file. The package now has 58 passing tests across
two test files.

## Source changes

`src/sys_env_path.rb` (exposed through `modules/sys_env_path.rb`):

- Added `MAX_TEXT_LENGTH` (8,388,608 characters), `MAX_ENVIRONMENT_ENTRIES`
  (100,000), `MAX_PATH_ENTRIES` (1,000,000), and `MAX_EXPANSION_OPERATIONS`
  (100,000). The previous inline expansion-operation value was replaced by the
  named constant.
- `_require_text` now rejects over-limit path lists and paths before any
  splitting or scanning work. `_require_separator` applies the same text bound.
  Added `_require_text_length` for values that are already known to be text.
- `_normalize_environment` now rejects over-limit record/list environments and
  over-limit environment keys, values, and list entries. Numeric record values
  are still converted with `to_text`, and list entries with multiple `=` signs
  still keep the complete value after the first `=`.
- `_checked_split` centralizes split-result bounds for `split_path` and
  `split_path_with`, so a pathological separator cannot return an unbounded
  entry list.
- `join_path_with` rejects over-limit entry lists and over-limit individual
  entries before joining.
- `normalize` rejects path inputs that would produce more than the component
  limit or more than `MAX_PATH_ENTRIES` slash-separated segments, bounding
  segment and component storage for adversarial slash runs. It now splits the
  path once and processes segments linearly instead of slicing the source
  character by character.
- Name validation and expansion parsing now use linear token and text scans.
  `_name_end_in_text` scans short names directly and filters long names in a
  bounded number of passes, avoiding per-character `text.slice` work.
- Expansion input is tokenized once with a NUL sentinel, and the matching brace
  map is built in a single token pass. Brace depth is checked before stack
  state is allocated, and matched brace pairs are stored as sorted open/close
  lists rather than an unbounded namedtuple.
- `MAX_EXPANSION_OPERATIONS` now counts expansion syntax events, variable
  substitutions, escapes, brace opens, and frame work. Excessive syntax is
  rejected before tokenization, so ordinary substitutions are bounded just like
  nested default, alternate, and assignment frames.
- Existing behavior for values below the limits is unchanged: NUL rejection,
  empty-field preservation, lexical normalization, POSIX parameter-expansion
  operators, assignment scoping, and absolute-path detection all remain the
  same. No upstream source code, generated bindings, FFI, or placeholders were
  introduced.

## API preservation

No exported name or behavior was removed or renamed. The exported surface is
still `split_path`, `split_path_with`, `join_path`, `join_path_with`,
`normalize`, `expand_vars`, and `is_absolute`, plus the existing
`DEFAULT_SEPARATOR` constant. The original 26 tests pass without modification.

## Tests

`tests/sys_env_path_test.rb` — 50 total, all passing.
`tests/sys_env_path_hardening_test.rbl` — 8 total, all passing.

New Slice 3 tests:

- PATH boundary empties (`:a`, `a:`, `::a::`, `::::`) and an extended exact
  split/join round trip including tab, newline, and repeated-separator values.
- Multi-character, full-span (`"abc"` over `"abc"`), repeated, whitespace, and
  Unicode separators, including trailing-empty preservation and joined
  round trips.
- Additional malformed split/join arguments: booleans, list/number values,
  `nothing`, records, non-text separators, and non-text entries.
- `normalize` dot/dot-dot edges (`..`, `./..`, `a/../`, deep over-popping,
  absolute-root clamping, `...`, `..hidden`, `.. `, leading/trailing spaces)
  and non-separator preservation for Unicode, tabs, spaces, and backslashes.
- Extended idempotence and additional malformed `normalize` type rejection.
- `is_absolute` POSIX boundary spellings, tab/newline prefixes, Windows-like
  and URL-like values, fullwidth slash, and additional type rejection.
- Empty-word default/alternate operators (`:-`, `-`, `:+`, `+`) across set,
  empty, unset, numeric-zero, and whitespace values.
- Assignment (`:=`, `=`) and query (`:?`, `?`) set-versus-empty rules,
  including errors for empty/unset query operands and custom messages.
- Length expansion over ASCII, empty, missing, Unicode, numeric, and
  underscore-prefixed names.
- Escape matrix (`\$`, `\\`, `\{`, `\}`, unknown escapes, trailing backslash),
  literal dollar forms (`$$`, `$1`, `$?`, `$-`, `$#`), literal braces, and a
  doubled closing brace.
- Nested defaults, nested assignments, and escaped braces inside expansion
  words.
- Numeric record values (zero, negative, float), duplicate list entries
  (last wins), `=` inside values, empty values, and empty/nothing environments.
- Malformed environment matrix (booleans, numbers, text, non-text entries,
  missing/empty/invalid names, NUL names and values, invalid record values, and
  non-text namedtuple keys).
- Malformed expansion matrix (empty, invalid names, incomplete operators,
  unterminated nested forms, invalid length forms, and unsupported
  pattern-removal operators).
- Caller record/list non-mutation after assignment operators.
- Stress: 2,000-entry PATH round trip, 1,500-entry multi-character-separator
  round trip, 1,000-deep dot/dot-dot normalization, 2,000 substitutions,
  100 nested defaults, a 500-entry environment, a 4,096-character variable
  name, 200 escaped dollars, and 300 repeated malformed expansions.

Additional canonical `.rbl` boundary tests:

- Exact `MAX_TEXT_LENGTH` text splits successfully and is also accepted by
  `normalize` and `expand_vars` with a bounded wall-clock check, while one
  character over the limit is rejected by `split_path`, `normalize`,
  `is_absolute`, and `expand_vars`.
- PATH lists with more than `MAX_PATH_ENTRIES` fields are rejected by both
  `split_path` and `split_path_with`; joined output at the exact text limit
  succeeds, while one character over is rejected by `join_path` and
  `join_path_with`.
- Environment lists over `MAX_ENVIRONMENT_ENTRIES` are rejected before lookup;
  exactly `MAX_ENVIRONMENT_ENTRIES` entries are accepted and resolve correctly.
- Exactly `MAX_PATH_ENTRIES` split fields are accepted, and a path with
  `MAX_PATH_ENTRIES` plus one slash-separated segment is rejected before
  segment allocation.
- Near-limit normalization (100,000 segments) and substitution (100,000
  `$NAME` forms) are accepted with wall-clock checks, proving the scans remain
  bounded on large accepted input.
- Excessive expansion syntax (800,000 characters of unclosed `${`) and
  over-limit substitutions (100,001 `$NAME` forms) are rejected promptly before
  quadratic scanning or unbounded stack growth.
- Assignment-overlay folding at `ENVIRONMENT_OVERLAY_LIMIT` preserves the base
  environment, earlier assignments, the assignment that crosses the fold, and
  empty assignments after the fold.
- Deterministic last-wins behavior for 200 duplicate list entries, mixed-key
  duplicates, `=` inside values, empty values, and zero-padded values.
- Underscore-prefixed, single-underscore, and digit-bearing variable names in
  record and list environments, plus rejection of names starting with a digit,
  `-`, or `.`.
- End-to-end expand, split, normalize, and join workflow over a PATH containing
  default values, empty fields, dot segments, and dot-dot segments.

## Verification

- `rb test tests/sys_env_path_test.rb`: 50/50 passing, exit 0.
- `rb test tests/sys_env_path_hardening_test.rbl`: 8/8 passing, exit 0.
- `rb lint src/sys_env_path.rb`: exit 0.
- `rb lint tests/sys_env_path_test.rb`: exit 0.
- `rb lint tests/sys_env_path_hardening_test.rbl`: exit 0.
- `ops-core/verify.sh sys_env_path target-repo`: exit 0,
  `[PASS] Package 'sys_env_path' passed delta verification (2 test file(s)).`
- No `[BLOCKED_BY_CORE]` items.

## Attribution

Semantics continue to follow POSIX.1-2017 pathname resolution and shell
parameter expansion plus the conventions used by Python `posixpath`
(PSF-2.0), Rust `path-clean` (MIT), Node `path` (MIT), and Go `path/filepath`
(BSD-3-Clause), as recorded in `rb.toml`. This remains an original pure
Redblue implementation with no copied upstream source and no FFI shims.
