# sys_glob_match

Pure Redblue glob pattern compiler and matcher. The package supports shell
wildcards, character classes, path aware matching, globstars, brace
alternatives, and literal escaping. It uses only Redblue code and the standard
`regex` module; there is no host FFI, external process, or third-party runtime
dependency.

Concept id: `sys_sys_glob_match`

## Installation and imports

The package exposes the module `sys_glob_match`.

```redblue
import sys_glob_match

expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
```

## Pattern syntax

| Pattern | Meaning |
| :--- | :--- |
| `*` | Any run of characters. When the pattern contains `/`, a single `*` stays inside one path segment. |
| `?` | Exactly one character. When the pattern contains `/`, `?` does not match `/`. |
| `**` | Any run of characters including `/`. The form `**/` also matches zero directories. |
| `[abc]` | One character from the set. Ranges such as `[a-z]` are supported. |
| `[!abc]`, `[^abc]` | One character outside the set. |
| `{a,b}` | One of the comma-separated alternatives. Braces may nest. |
| `\*`, `\?`, `\[` | Escaped literal metacharacter. A backslash escapes the next character. |

A pattern with no `/` is treated as a basename pattern, so `*.rb` matches both
`main.rb` and `src/main.rb`. A pattern containing `/` is path aware, so
`src/*.rb` does not cross into `src/lib/main.rb`; use `src/**/*.rb` for that.

Malformed bracket expressions and brace groups are treated as literal text
instead of raising or producing an invalid regular expression. A trailing
backslash matches a literal backslash. Brace expansion is capped at 10000
alternatives; patterns that would produce more raise a catchable runtime error.

## API

### `glob_compile(pattern)`

Compiles a glob pattern into a reusable record with these fields:

- `pattern`: the original pattern text.
- `regex`: the anchored regular expression used by the matcher.
- `path_mode`: `yes` when the pattern contains `/`, otherwise `no`.
- `alternatives`: the brace-expanded pattern texts.

```redblue
set matcher to sys_glob_match.glob_compile("src/*.{rb,txt}")
expect matcher.regex to be "^(?:src/[^/]*\\.rb|src/[^/]*\\.txt)$"
expect sys_glob_match.glob_is_match(matcher, "src/main.rb") to be yes
```

Passing an already compiled record back to `glob_compile` validates its
`regex` field and returns it unchanged.

### `glob_is_match(pattern, text)`

Answers `yes` when `text` matches `pattern`, otherwise `no`. The first argument
may be a pattern text or a record returned by `glob_compile`.

```redblue
expect sys_glob_match.glob_is_match("*.rb", "main.rb") to be yes
expect sys_glob_match.glob_is_match("file?.txt", "file1.txt") to be yes
expect sys_glob_match.glob_is_match("src/**/*.rb", "src/lib/main.rb") to be yes
expect sys_glob_match.glob_is_match("src/*.rb", "src/lib/main.rb") to be no
expect sys_glob_match.glob_is_match("[!a-z]*.txt", "report.txt") to be no
```

The canonical order is pattern first, text second. For convenience the reverse
order is accepted when only the second argument contains glob syntax, so
`glob_is_match("main.rb", "*.rb")` is also `yes`.

Both arguments must be text. Non-text arguments and text containing a NUL
character raise a catchable runtime error.

### `glob_match_list(pattern, items)`

Returns a new list containing the items that match `pattern`, preserving input
order and duplicates.

```redblue
set names to ["main.rb", "main.txt", "lib/util.rb", "README.md"]
expect sys_glob_match.glob_match_list("*.rb", names) to be ["main.rb", "lib/util.rb"]
expect sys_glob_match.glob_match_list("lib/*.rb", names) to be ["lib/util.rb"]
```

`pattern` may be a single pattern, a compiled record, or a list of patterns. A
list of patterns matches an item when any pattern matches. The arguments may
also be reversed when the first argument is the item list and the second is a
single pattern or compiled record.

`items` must be a list of text values. Non-list items, non-text entries, and NUL
characters raise a catchable runtime error.

### `glob_escape(text)`

Escapes `\`, `*`, `?`, `[`, `]`, `{`, and `}` with backslashes so the result can
be used as a glob pattern that matches `text` literally.

```redblue
expect sys_glob_match.glob_escape("*.rb") to be "\\*.rb"
set literal to "some/path?/**file**{}.txt"
expect sys_glob_match.glob_is_match(sys_glob_match.glob_escape(literal), literal) to be yes
```

The argument must be text. Non-text values and NUL characters raise a catchable
runtime error.

### Additional helpers

`glob_to_regex(pattern)` returns the anchored regular expression text directly.
It accepts a pattern text or a compiled record.

`glob_is_pattern(pattern)` answers `yes` when the text contains unescaped glob
syntax, otherwise `no`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_glob_match_test.rb
```

The suite covers wildcards, embedded newlines, path separators, globstars,
character classes, reversed ranges, escaped metacharacters, brace
alternatives, unbalanced braces, compiled records, list filtering, escaping
round trips, malformed patterns, expansion limits, Unicode, failure paths, and
stress cases.
