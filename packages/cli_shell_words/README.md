# cli_shell_words

Pure Redblue helpers for parsing and rendering POSIX-style shell command
lines. The package tokenizes command text into words and turns words back into
a safely quoted command line without host FFI, compiler extensions, or
external dependencies. It never expands variables, globs, or command
substitutions; it only understands quoting and escaping.

Concept id: `cli_cli_shell_words`

## Import

```redblue
import cli_shell_words as shell
```

The package entry point is `src/cli_shell_words.rb`. The `modules/` directory
contains a relative link named `cli_shell_words.rb` so the Redblue module
loader can resolve the import from the package root.

## Word splitting rules

`split_command` follows the POSIX shell rules that matter for command lines:

| Input | Result |
| :--- | :--- |
| Runs of space, tab, newline and carriage return | Separate words; leading and trailing runs are ignored. |
| `'text'` | Everything between single quotes is literal. |
| `"text"` | Text is literal except for the escapes below. |
| `\c` outside quotes | The next character is literal, even whitespace or a quote. |
| `\` followed by newline | Line continuation, removed from the word. |
| `"\\$"`, `"\\`"`, `"\\\""`, `"\\\\"` | Produce the escaped character inside double quotes. |
| `\` before any other character inside double quotes | The backslash is retained literally. |
| Adjacent quoted and unquoted parts | Concatenated into one word, as in `a'b'c` → `abc`. |

An unterminated quote or a dangling backslash raises a Redblue runtime error.

## Public functions

### `split_command(command)`

Splits a command string into a list of words.

```redblue
expect shell.split_command("echo hello world") to be ["echo", "hello", "world"]
expect shell.split_command("echo 'hello world'") to be ["echo", "hello world"]
expect shell.split_command("echo a\\ b") to be ["echo", "a b"]
expect shell.split_command("a'b'c") to be ["abc"]
expect shell.split_command("") to be []
```

### `quote_arg(argument)`

Returns one argument quoted for a POSIX-style shell. Arguments made entirely of
safe characters (`A-Z`, `a-z`, `0-9`, `_@%+=:,./-`) are returned unchanged.
Empty arguments and arguments containing whitespace or shell metacharacters are
wrapped in single quotes. Embedded single quotes use the portable `'\''`
sequence.

```redblue
expect shell.quote_arg("file.txt") to be "file.txt"
expect shell.quote_arg("") to be "''"
expect shell.quote_arg("hello world") to be "'hello world'"
expect shell.quote_arg("it's") to be "'it'\\''s'"
```

### `join_command(words)`

Quotes every word with `quote_arg` and joins them with a single space.

```redblue
expect shell.join_command(["echo", "hello"]) to be "echo hello"
expect shell.join_command(["echo", "hello world"]) to be "echo 'hello world'"
expect shell.join_command([]) to be ""
```

### `unquote_arg(argument)`

Removes shell quoting from a single argument, the inverse of `quote_arg`.
Unquoted whitespace inside the argument is kept because the function operates
on one already-tokenized argument. Quotes and backslash escapes are processed
with the same rules as `split_command`.

```redblue
expect shell.unquote_arg("'hello world'") to be "hello world"
expect shell.unquote_arg("\"hello world\"") to be "hello world"
expect shell.unquote_arg("'it'\\''s'") to be "it's"
expect shell.unquote_arg("a\\ b") to be "a b"
```

## Round-tripping

`quote_arg` and `unquote_arg` are inverses for arbitrary text, and
`join_command` followed by `split_command` reproduces the original word list.

```redblue
set words to ["echo", "hello world", "it's", "", "$HOME", "*.rb"]
expect shell.split_command(shell.join_command(words)) to be words
```

## Attribution

Behavior and API design are informed by battle-tested MIT, Apache-2.0, BSD and
PSF-licensed implementations: Python `shlex`, Ruby `Shellwords`, Rust
`shell-words`, Go `go-shellquote`, and Go `shellwords`. The implementation here
is original pure Redblue.
