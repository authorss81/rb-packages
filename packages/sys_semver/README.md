# sys_semver

Pure Redblue implementation of [Semantic Versioning 2.0.0](https://semver.org/).
The package parses versions into structured records, compares precedence,
checks compatibility ranges, and bumps version components without host FFI or
external dependencies.

Concept id: `sys_sys_semver`

## Installation and imports

```redblue
import sys_semver
```

The module is resolved from `src/sys_semver.rb` and exports `parse_semver`,
`compare_semver`, `is_semver_compatible`, and `bump_semver`.

## Parsed version records

`parse_semver(version)` returns an ordinary record with these fields:

| Field | Kind | Meaning |
| :--- | :--- | :--- |
| `major` | number | Major component |
| `minor` | number | Minor component |
| `patch` | number | Patch component |
| `prerelease` | list of text | Pre-release identifiers in source order |
| `prerelease_ids` | list | Pre-release identifiers with numeric ones as numbers |
| `prerelease_text` | text | Raw pre-release text, or `""` |
| `build` | list of text | Build metadata identifiers |
| `build_text` | text | Raw build metadata, or `""` |
| `original` | text | The input text exactly as supplied |
| `text` / `version` | text | Canonical `major.minor.patch[-pre][+build]` text |

Build metadata is preserved but never participates in comparison, as required
by the specification.

## API

### `parse_semver(version)`

Parses a SemVer 2.0.0 text into a version record. Surrounding whitespace is
ignored, and a leading `v`, `V`, or `=` is accepted for convenience.

```redblue
set release to sys_semver.parse_semver("1.2.3")
expect release.major to be 1
expect release.minor to be 2
expect release.patch to be 3
expect release.prerelease to be []
expect release.build to be []

set preview to sys_semver.parse_semver("v2.0.0-rc.1+build.007")
expect preview.prerelease to be ["rc", "1"]
expect preview.prerelease_ids to be ["rc", 1]
expect preview.build to be ["build", "007"]
expect preview.text to be "2.0.0-rc.1+build.007"
```

The parser enforces the specification's structural rules: exactly three core
components, no leading zeros in numeric core or numeric pre-release identifiers,
non-empty dot-separated identifiers, and only ASCII letters, digits, and hyphens
inside identifiers. Invalid types and malformed text raise a catchable runtime
error. A version record may also be passed back in, and is normalized through
the same validation path.

### `compare_semver(first, second)`

Returns `-1` when `first` has lower precedence, `0` when both versions have
equal precedence, and `1` when `first` has higher precedence. Both arguments may
be text or parsed records. Build metadata is ignored.

```redblue
expect sys_semver.compare_semver("1.0.0", "2.0.0") to be -1
expect sys_semver.compare_semver("1.2.3", "1.2.3") to be 0
expect sys_semver.compare_semver("1.10.0", "1.9.9") to be 1
expect sys_semver.compare_semver("1.0.0-alpha", "1.0.0") to be -1
expect sys_semver.compare_semver("1.0.0-alpha.1", "1.0.0-alpha.beta") to be -1
expect sys_semver.compare_semver("1.0.0+build.1", "1.0.0+build.2") to be 0
```

Numeric pre-release identifiers compare numerically, numeric identifiers always
rank below non-numeric identifiers, non-numeric identifiers compare in ASCII
order, and a shorter identifier list ranks below a longer list with the same
prefix.

### `is_semver_compatible(required, candidate, mode)`

Answers `yes` or `no` for whether `candidate` stays on the compatibility line
of `required`. The optional `mode` defaults to caret compatibility:

- `"caret"` (default): `^1.2.3` accepts `>=1.2.3` and `<2.0.0`; `^0.2.3`
  accepts `>=0.2.3` and `<0.3.0`; `^0.0.3` accepts only `0.0.3`.
- `"tilde"`: `~1.2.3` accepts `>=1.2.3` and `<1.3.0`.
- `"exact"`: accepts only the same core and pre-release precedence.
- `"major"`: accepts any version with the same major component.
- `"minor"`: accepts any version with the same major and minor components.

A leading `^`, `~`, or `=` on `required` selects the matching mode. A bare
`*`, `x`, or `X` accepts any valid candidate.

```redblue
expect sys_semver.is_semver_compatible("1.2.3", "1.9.0") to be yes
expect sys_semver.is_semver_compatible("1.2.3", "2.0.0") to be no
expect sys_semver.is_semver_compatible("^1.2.3", "1.5.0") to be yes
expect sys_semver.is_semver_compatible("~1.2.3", "1.3.0") to be no
expect sys_semver.is_semver_compatible("1.2.3", "1.2.0") to be no
expect sys_semver.is_semver_compatible("1.2.3", "1.2.0", "major") to be yes
expect sys_semver.is_semver_compatible("*", "9.9.9") to be yes
```

An unknown mode, invalid required version, or invalid candidate raises a
catchable runtime error.

### `bump_semver(version, part)`

Returns the next canonical version text for the requested component. The `part`
argument is case-insensitive and accepts `"major"`, `"minor"`, `"patch"`, plus
the aliases `"breaking"`, `"feature"`, and `"fix"`. Pre-release and build
metadata are cleared on a normal bump. `"release"` keeps the core version and
clears pre-release and build metadata.

```redblue
expect sys_semver.bump_semver("1.2.3", "major") to be "2.0.0"
expect sys_semver.bump_semver("1.2.3", "minor") to be "1.3.0"
expect sys_semver.bump_semver("1.2.3", "patch") to be "1.2.4"
expect sys_semver.bump_semver("1.2.3-alpha.1+build.5", "patch") to be "1.2.4"
expect sys_semver.bump_semver("1.2.3-alpha.1+build.5", "release") to be "1.2.3"
expect sys_semver.bump_semver("1.2.3", "FEATURE") to be "1.3.0"
```

An unknown part, non-text part, invalid version, or invalid version record
raises a catchable runtime error.

## Error behavior

Malformed versions and invalid arguments raise Redblue runtime errors. The
tests exercise failure paths with `try` / `catch` assertions, alongside nominal
parsing, ordering, compatibility, and bump scenarios.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_semver_test.rb
```
