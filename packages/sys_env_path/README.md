# sys_env_path

Pure Redblue implementation of POSIX `PATH` list handling, lexical path
normalization, environment variable expansion, and absolute path detection.
The package uses only Redblue text, list, record, and collection primitives; it
contains no host FFI, compiler extensions, or external dependencies.

Concept id: `sys.posix.env_path`

## Installation and imports

The package exposes the module `sys_env_path`:

```redblue
import sys_env_path

set entries to sys_env_path.split_path("/usr/bin:/bin")
expect entries to be ["/usr/bin", "/bin"]
```

Redblue resolves the module through the package's `modules/sys_env_path.rb`
entry point, which points at the canonical implementation in
`src/sys_env_path.rb`.

## PATH list semantics

A POSIX `PATH` value is a colon-separated list. Empty fields are meaningful and
represent the current directory, so empty fields are preserved rather than
silently dropped:

```redblue
expect sys_env_path.split_path("") to be [""]
expect sys_env_path.split_path(":") to be ["", ""]
expect sys_env_path.split_path("/usr/bin::/bin:") to be ["/usr/bin", "", "/bin", ""]
```

`split_path` and `join_path` are exact inverses for every text value, including
values with leading, trailing, and repeated separators.

## API

### `split_path(value)`

Splits a `PATH`-style text value on `:` and returns a list of text entries.
Empty fields are preserved. `value` must be text without NUL bytes; any other
value raises a runtime error.

```redblue
expect sys_env_path.split_path("/usr/bin:/bin") to be ["/usr/bin", "/bin"]
```

### `split_path_with(value, separator)`

Same as `split_path`, but uses an explicit non-empty separator. This is useful
for non-POSIX path lists and for round-trip tests.

```redblue
expect sys_env_path.split_path_with("a|b||c", "|") to be ["a", "b", "", "c"]
```

### `join_path(entries)`

Joins a list of text entries with `:`. An empty list produces `""`. Empty
entries are preserved. Every entry must be text without NUL bytes; non-list
values, non-text entries, and NUL bytes raise a runtime error.

```redblue
expect sys_env_path.join_path(["/usr/bin", "/bin"]) to be "/usr/bin:/bin"
expect sys_env_path.join_path(["a", "", "b"]) to be "a::b"
expect sys_env_path.join_path([]) to be ""
```

### `join_path_with(entries, separator)`

Same as `join_path`, but uses an explicit non-empty separator.

```redblue
expect sys_env_path.join_path_with(["a", "b"], "|") to be "a|b"
```

### `normalize(path)`

Performs lexical POSIX pathname normalization:

- repeated `/` characters collapse to one;
- `.` components are removed;
- `..` components remove the previous ordinary component;
- `..` at an absolute root is ignored, so `/..` becomes `/`;
- leading `..` components in relative paths are preserved;
- trailing slashes are removed, except for the root path;
- the empty path and a path that reduces to no components become `.`.

```redblue
expect sys_env_path.normalize("") to be "."
expect sys_env_path.normalize("a//b/./c/../d/") to be "a/b/d"
expect sys_env_path.normalize("/a/b/../../c") to be "/c"
expect sys_env_path.normalize("a/../../b") to be "../b"
expect sys_env_path.normalize("/../../a") to be "/a"
```

Normalization is lexical only: it never touches the filesystem and never
resolves symbolic links. `path` must be text without NUL bytes.

### `expand_vars(value, environment)`

Expands POSIX-style environment references in text. `environment` may be a
record whose values are text or numbers, a list of `NAME=VALUE` text entries,
or `nothing` for an empty environment.

Supported forms:

| Form | Meaning |
| :--- | :--- |
| `$NAME` | Value of `NAME`, or `""` when unset. |
| `${NAME}` | Braced value of `NAME`. |
| `${NAME:-word}` | `word` when `NAME` is unset or empty. |
| `${NAME-word}` | `word` when `NAME` is unset. |
| `${NAME:+word}` | `word` when `NAME` is set and non-empty. |
| `${NAME+word}` | `word` when `NAME` is set, even if empty. |
| `${NAME:=word}` | Assign and return `word` when `NAME` is unset or empty. |
| `${NAME=word}` | Assign and return `word` when `NAME` is unset. |
| `${NAME:?word}` | Raise an error when `NAME` is unset or empty. |
| `${NAME?word}` | Raise an error when `NAME` is unset. |
| `${#NAME}` | Decimal length of the value of `NAME`. |
| `$$` | A literal `$`. |
| `\$`, `\\`, `\{`, `\}` | The escaped literal character. |

Default, alternate, and assignment words are themselves expanded, so nested
forms such as `${MISSING:-${HOME}/bin}` work. An unmatched `${` or a malformed
operator raises a runtime error. A `$` that is not followed by a valid variable
name, `{`, or `$` is preserved literally, so shell positional parameters such as
`$1` and prices such as `$5` are unchanged.

```redblue
set environment to {HOME: "/home/u", EMPTY: ""}
expect sys_env_path.expand_vars("${HOME}/bin", environment) to be "/home/u/bin"
expect sys_env_path.expand_vars("${MISSING:-fallback}", environment) to be "fallback"
expect sys_env_path.expand_vars("${EMPTY:+alt}", environment) to be ""
expect sys_env_path.expand_vars("${NEW:=value}-$NEW", environment) to be "value-value"
```

Assignment operators update only the local expansion environment for the
duration of the call; the caller's record or list is never mutated.

### `is_absolute(path)`

Answers `yes` when `path` starts with `/`, otherwise `no`. Empty text, relative
paths, dot paths, and paths with leading whitespace are not absolute.

```redblue
expect sys_env_path.is_absolute("/usr/bin") to be yes
expect sys_env_path.is_absolute("//server/share") to be yes
expect sys_env_path.is_absolute("usr/bin") to be no
expect sys_env_path.is_absolute("") to be no
```

`path` must be text without NUL bytes.

## Error behavior

Invalid types, NUL bytes, empty separators, non-text list entries, malformed
environment values, invalid variable names, unterminated expansions, and
malformed expansion operators raise a Redblue runtime error. Tests exercise
these cases with `try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_env_path_test.rb
```

The suite covers nominal PATH splitting and joining, round-trip invariants,
relative and absolute normalization, idempotence, POSIX parameter expansion
operators, list and record environments, malformed inputs, and stress cases
with large path lists, deep dot chains, and many substitutions.
