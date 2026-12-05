# cli_arg_parse

Pure Redblue helpers for parsing command-line arguments. The package classifies
option tokens, reads option values, collects positional arguments, and parses a
full argument vector into flags, options and positionals.

Concept id: `cli_cli_arg_parse`

## Import

```redblue
import cli_arg_parse as args
```

The package entry point is `src/cli_arg_parse.rb`. The module directory contains
a relative link named `cli_arg_parse.rb` so the Redblue module loader can resolve
the import from the package root.

## Public functions

### `is_flag_token(token, options)`

Reports whether a token is option-shaped. The bare `-` (standard input), the
bare `--` terminator, empty text, plain values and negative numbers such as
`-5` return `no`. Short and long options return `yes`.

```redblue
expect args.is_flag_token("-v") to be yes
expect args.is_flag_token("--output=file") to be yes
expect args.is_flag_token("-") to be no
expect args.is_flag_token("--") to be no
expect args.is_flag_token("file.txt") to be no
expect args.is_flag_token("-5") to be no
```

Pass `{negative_numbers: yes}` when a caller wants negative numbers treated as
option-shaped.

### `get_option_value(argv, index, options)`

Reads the value of an option. `index` may be the position of the option token,
the position of an already-detached value token, or an option name such as
`"--output"`, `"-o"` or `"output"`.

Both `--name=value` and `--name value` forms are supported. A missing value,
an out-of-range index, or a value followed immediately by another flag raises a
Redblue runtime error.

```redblue
set argv to ["--name", "alice", "--count=3", "-o", "out.txt"]
expect args.get_option_value(argv, 0) to be "alice"
expect args.get_option_value(argv, 2) to be "3"
expect args.get_option_value(argv, 3) to be "out.txt"
expect args.get_option_value(argv, "--count") to be "3"
```

When `{with_index: yes}` is passed, the result is a record with `value` and
`index` fields, where `index` is the token that supplied the value.

### `collect_positionals(argv, spec)`

Returns the non-option tokens in order. Everything after `--` is treated as a
positional, even when it starts with a dash. With no specification, every
option token is skipped without consuming a following value; pass a spec that
declares value-taking options to skip their detached values as well.

```redblue
expect args.collect_positionals(["one", "-v", "two"]) to be ["one", "two"]
expect args.collect_positionals(["one", "--", "-v"]) to be ["one", "-v"]

set spec to {flags: ["-v"], options: [{short: "-o", long: "--output"}]}
expect args.collect_positionals(["-v", "--output", "file.txt", "a.txt"], spec) to be ["a.txt"]
```

### `parse_argv(argv, spec)`

Parses an argument vector. Without a specification it handles generic short
clusters, long flags, `--name=value` options, negative-number positionals and
the `--` terminator. With a specification it also applies defaults, typed
coercion, repeated options, counted flags and required checks.

```redblue
set result to args.parse_argv(["-vq", "--name=alice", "input.txt"])
expect result.flags.v to be yes
expect result.flags.q to be yes
expect result.options.name to be "alice"
expect result.positionals to be ["input.txt"]
```

```redblue
set spec to {
    program: "tool",
    flags: ["-v", "--verbose", {short: "-d", long: "--debug", action: "count"}],
    options: [
        {short: "-o", long: "--output", default: "out.txt"},
        {short: "-n", long: "--count", type: "int"},
        {long: "--tag", multiple: yes},
        {long: "--mode", choices: ["fast", "slow"]}
    ],
    positionals: [
        {name: "input", required: no},
        {name: "rest", multiple: yes, required: no}
    ]
}

set result to args.parse_argv(["-vd", "-n5", "--tag", "red", "--tag=blue", "a.txt", "b"], spec)
expect result.flags.verbose to be yes
expect result.flags.debug to be 1
expect result.options.output to be "out.txt"
expect result.options.count to be 5
expect result.options.tag to be ["red", "blue"]
expect result.positionals to be ["a.txt", "b"]
expect result.positional_values.input to be "a.txt"
expect result.positional_values.rest to be ["b"]
```

`parse_args` and `parse` are aliases for `parse_argv`.

## Specification format

A specification is a record. All fields are optional.

| Field | Meaning |
| :--- | :--- |
| `program` / `name` | Program name copied into the result. |
| `flags` | List of flag definitions. |
| `options` | List of option definitions that consume a value. |
| `positionals` | List of positional definitions assigned in order. |
| `allow_unknown` | When `yes`, unknown options are kept as positionals. |

A definition is either plain text such as `"-v"` or a record:

| Key | Meaning |
| :--- | :--- |
| `short`, `long`, `name`, `aliases` | Accepted spellings. |
| `dest` | Result field name; defaults to the long name. |
| `default` | Value used when absent. |
| `required` | When `yes`, parsing fails if the option or flag is absent. |
| `type` | `text`, `int`/`integer`, `number`/`float`, `bool`/`boolean`. |
| `multiple` | When `yes`, repeated option values collect into a list. |
| `action` | `count` for flags, `append` for options. |
| `choices` | List of accepted option values. |
| `description`, `help`, `metavar` | Retained for callers and help renderers. |

When a short definition is immediately followed by its long definition, such as
`["-v", "--verbose"]`, the two spellings are treated as one flag or option.

Positional definitions accept `name`, `dest`, `required`, `multiple` (or
`variadic`) and `default`.

## Result record

`parse_argv` returns:

| Field | Meaning |
| :--- | :--- |
| `program` | Program name from the specification. |
| `flags` | Named tuple of flag values. |
| `options` | Named tuple of option values. |
| `values` | Named tuple merging flags and options. |
| `positionals` | Raw positional list. |
| `args`, `rest`, `command_args` | Aliases of `positionals`. |
| `positional_values` | Named tuple of declared positional values. |
| `provided_flags`, `provided_options` | Names explicitly supplied. |
| `argv` | Original argument list. |

Long names are normalized to field names: `--dry-run` becomes
`result.flags.dry_run`.

## Errors

Unknown options, missing option values, values supplied to flags, invalid typed
values, choices outside the accepted list, missing required flags or options,
missing required positionals and non-list argument input raise a Redblue
runtime error. Tests exercise these paths with `try` / `catch`.

## Tests

```bash
rb test tests/cli_arg_parse_test.rb
```

From the repository root, the package verification gate is:

```bash
ops-core/verify.sh cli_arg_parse
```

## Attribution

The API is informed by the parsing conventions of Python `argparse`
(PSF-2.0), Go `flag` (BSD-3-Clause) and Rust `clap` (MIT/Apache-2.0). The
implementation is original pure Redblue with no host FFI or external
dependencies.
