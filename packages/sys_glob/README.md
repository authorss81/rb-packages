# sys_glob

Pure Redblue glob pattern matcher. The package translates shell-style glob
patterns into regular expressions and matches text or path strings without
host FFI, compiler extensions, or external dependencies.

Concept id: `sys_sys_glob`

## Installation and imports

The package exposes the module `sys_glob`. Redblue resolves it through the
package's `modules/sys_glob.rb` entry point, which points at the canonical
implementation in `src/sys_glob.rb`.

```redblue
import sys_glob

expect sys_glob.glob_match("*.rb", "main.rb") to be yes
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

## API

### `glob_match(pattern, text)`

Answers `yes` when `text` matches `pattern`, otherwise `no`.

```redblue
expect sys_glob.glob_match("*.rb", "main.rb") to be yes
expect sys_glob.glob_match("file?.txt", "file1.txt") to be yes
expect sys_glob.glob_match("[!a-z]*.txt", "report.txt") to be no
expect sys_glob.glob_match("src/**/*.rb", "src/lib/main.rb") to be yes
expect sys_glob.glob_match("*.{rb,txt}", "main.txt") to be yes
```

The canonical argument order is pattern first, text second. For convenience the
function also recognizes the reverse order when only one argument contains glob
syntax, so `glob_match("main.rb", "*.rb")` is accepted as well. If both
arguments contain glob syntax, the pattern-first interpretation is tried first.

Both arguments must be text. Non-text arguments raise a runtime error.

### `glob_to_regex(pattern)`

Converts a glob pattern into an anchored regular expression string. The result
is suitable for `regex.is_match`.

```redblue
expect sys_glob.glob_to_regex("*.txt") to be "^.*\\.txt$"
expect sys_glob.glob_to_regex("src/*.rb") to be "^src/[^/]*\\.rb$"
expect sys_glob.glob_to_regex("src/**/*.rb") to be "^src/(?:.*/)?[^/]*\\.rb$"
```

Literal regular-expression metacharacters are escaped. An unmatched `[` or a
brace group without a comma is treated as a literal character. `pattern` must be
text; any other value raises a runtime error.

### `is_glob_pattern(pattern)`

Answers `yes` when the text contains unescaped glob syntax, otherwise `no`.

```redblue
expect sys_glob.is_glob_pattern("*.rb") to be yes
expect sys_glob.is_glob_pattern("file?.txt") to be yes
expect sys_glob.is_glob_pattern("[abc]") to be yes
expect sys_glob.is_glob_pattern("{rb,txt}") to be yes
expect sys_glob.is_glob_pattern("plain.txt") to be no
expect sys_glob.is_glob_pattern("\\*") to be no
```

Escaped metacharacters and empty text are not glob patterns. The argument must
be text; any other value raises a runtime error.

## Error behavior

Every public function validates its text arguments and raises a Redblue runtime
error for non-text values. Malformed bracket expressions are handled literally
rather than producing an invalid regular expression.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_glob_test.rb
```

The suite covers wildcards, path separators, globstars, character classes,
escaped metacharacters, brace alternatives, exact regular-expression output,
argument-order convenience, and failure paths for every public function.
