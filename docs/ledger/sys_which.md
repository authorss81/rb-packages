# sys_which hardening ledger

Concept id: `sys_sys_which`

## Slice 2 hardening

The existing `src/sys_which.rb` implementation and `tests/sys_which_test.rb`
suite were preserved unchanged in behaviour and coverage. The public API
(`find_in_path`, `which`, `is_executable`) and module entry point remain the
same.

### Source change

- Explicit null metadata is now rejected consistently. Previously an entry such
  as `{path: "/bin/tool", kind: nothing}` silently fell back to the default
  `file` kind even though `mode: nothing`, `executable: nothing`,
  `exists: nothing`, `directory: nothing`, and a null symlink target already
  raised catchable errors. `_sw_normalize_entry` now rejects a present
  `kind`/`type` field whose value is `nothing`; only an absent kind field
  defaults to `file`.

No other implementation change was required. The Slice 2 audit exercised mode
boundaries, textual booleans, every kind alias, field precedence, record maps,
wrapper records, duplicate entries, lexical normalization, root clamping,
relative and absolute symlink targets, final `.`/`..` and trailing-separator
targets, `ENOTDIR` intermediate components, symlink loops, malformed argument
and snapshot shapes, environment aliases, empty-command short-circuiting, and
large/wide/deep stress inputs. The existing resolver already handled those cases
according to the documented POSIX/`shutil.which`/`which`-style semantics.

### New canonical test suites

- `tests/sys_which_slice2_hardening_test.rbl` — 12 tests covering explicit-null
  rejection, numeric and text mode boundaries, boolean spellings, kind aliases,
  field and map-key precedence, wrapper precedence, duplicate-entry first-wins,
  lexical normalization edges, root clamping, symlink target dot segments,
  intermediate non-directories, symlink loops, malformed arguments and
  snapshots, empty-command short-circuiting, `PATH`/`Path`/`path` precedence,
  direct-path environment isolation, and wide/long/deep stress cases.
- `tests/sys_which_slice2_spec_test.rbl` — 4 tests holding 240 deterministic
  differential vectors generated offline from a Python model of POSIX lexical
  normalization plus `ENOTDIR` handling. Each vector pins `is_executable` and
  direct-path `find_in_path` over a one-entry snapshot, with no runtime
  randomness or external dependency.
- `tests/sys_which_edge_test.rbl` — 6 tests adding whitespace-significant
  command names, root and separator-only commands, execute-flag precedence with
  validation of overridden modes and kinds, whitespace and empty record-map
  keys, empty PATH alias values, normalized duplicate entries, and direct-path
  snapshot validation.
- `tests/sys_which_slice2_extra_test.rbl` — 4 supplemental tests pinning high
  permission bits (sticky/setuid/setgid), textual `exists` spellings,
  relative-path symbolic links and chains, PATH trailing and duplicate
  separators, and wrapper/single-entry snapshot interaction with symlinks.

The original `tests/sys_which_test.rb` suite and all public APIs were kept.

### Verification

- `rb test tests/sys_which_test.rb`: 34/34 passing, exit 0.
- `rb test tests/sys_which_slice2_hardening_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/sys_which_slice2_spec_test.rbl`: 4/4 passing, exit 0.
- `rb test tests/sys_which_edge_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/sys_which_slice2_extra_test.rbl`: 4/4 passing, exit 0.
- `rb lint src/sys_which.rb`: exit 0.
- `rb lint tests/sys_which_slice2_hardening_test.rbl`: exit 0.
- `rb lint tests/sys_which_slice2_spec_test.rbl`: exit 0.
- `rb lint tests/sys_which_edge_test.rbl`: exit 0.
- `rb lint tests/sys_which_slice2_extra_test.rbl`: exit 0.
- `rb format --check` on the source and all new test suites: exit 0.
- `ops-core/verify.sh sys_which`: exit 0,
  `[PASS] Package 'sys_which' passed delta verification (5 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.
