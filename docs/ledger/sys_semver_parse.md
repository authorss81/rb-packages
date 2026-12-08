# sys_semver_parse — Slice 2 Hardening Ledger

Package: `packages/sys_semver_parse` (pkg-sys-114)

Scope: Slice 2 hardening. The existing public API (`semver_parse`,
`semver_compare`, `semver_satisfies`, `semver_bump`) and all 34 original tests
are preserved unchanged. New malformed-input, edge-case, spec-compliance, and
bounded-stress coverage was added.

## Source changes

`src/sys_semver_parse.rb` (mirrored automatically by the
`modules/sys_semver_parse.rb` symlink):

- Added `_ssp_trim_ascii`, so only ASCII space, tab, carriage return, and
  newline are trimmed at version and range boundaries. Non-ASCII whitespace
  (for example NBSP) and control bytes such as vertical tab and form feed are
  no longer silently accepted around versions.
- Added `_ssp_is_operator_character` and a comparator-body check that rejects
  doubled or stacked operators (`<==1.2.3`, `>==1.2.3`, `===1.2.3`, `<<1.2.3`,
  `<>1.2.3`, `~~1.2.3`, `~=1.2.3`, and similar) instead of reinterpreting them
  as a different comparator.
- Added explicit resource bounds: versions are capped at 4096 characters,
  ranges at 16384 characters, comparator sets at 1024 comparators, and record
  pre-release/build lists at 1024 identifiers with at most 4096 characters of
  joined metadata. Bounds fail early with package-prefixed errors.
- Record core fields are still validated as non-negative whole numbers within
  the safe integer range; oversized list metadata and control bytes in
  identifiers now fail before unbounded joining or scanning.
- Bump-part trimming uses the same ASCII-only rules.

No public signatures, return shapes, constants, or documented valid inputs were
removed or renamed. Existing safe-integer ceiling behavior is unchanged.

## Tests

`tests/sys_semver_parse_test.rb`:

- Existing 34 tests (unchanged, passing).
- 11 new tests:
  - doubled/invalid operator rejection and valid-operator preservation;
  - non-ASCII surrounding whitespace rejection with ASCII whitespace retained;
  - zero-major caret behavior, partial hyphen ranges, and build-metadata
    invisibility;
  - long valid identifiers and 500-identifier pre-release/build round trips;
  - oversized version and record identifier-list rejection;
  - oversized and adversarial range rejection with an in-budget 500-comparator
    acceptance case;
  - invalid record core component types and out-of-range numbers;
  - a 300-version parse/compare/satisfies stress sweep;
  - empty union branches and spaced operators;
  - the full SemVer 2.0.0 precedence chain;
  - control-byte and non-ASCII identifier rejection.

## Verification

- `rb test tests/sys_semver_parse_test.rb`: 45/45 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (1 test file(s))`.
- `rb lint` and `rb format --check` on the source and test file: clean.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 review fixes

Addressed the delta-verification review findings without removing any existing
behaviour.

- Record-supplied `prerelease_text`, text-form `prerelease`, `build_text`, and
  text-form `build` are now length-checked before parsing. `_ssp_parse_prerelease`
  and `_ssp_parse_build` reject text over 4096 characters before splitting and
  reject more than 1024 identifiers, closing the text-form bypass around the
  existing list caps.
- Added `_ssp_error_token`, which restricts attacker-controlled fragments to
  printable ASCII, replaces quote/backslash bytes, and truncates to 80 bytes
  with an ellipsis. Range comparator tokens and unknown bump parts now use it,
  and `semver_bump` caps `part` at 4096 characters before lowercasing.
- Added regression tests for oversized record text metadata (all four text
  paths plus the identifier-count cap), sanitized/truncated error messages from
  bump parts and range comparator tokens, and contradictory comparator sets
  returning `no`.
- README and `rb.toml` notes now state that text and list metadata share the
  same bounds and that error fragments are sanitized.

### Slice 3 verification

- `rb test tests/sys_semver_parse_test.rb`: 49/49 passing.
- `bash ops-core/verify.sh sys_semver_parse target-repo`: exit 0,
  `[PASS] Package 'sys_semver_parse' passed delta verification (1 test file(s))`.
- `rb lint` and `rb format --check` on the source and test file: clean.
