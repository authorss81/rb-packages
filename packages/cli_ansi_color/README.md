# cli_ansi_color

Pure Redblue helpers for ANSI terminal colour styling, truecolor conversion,
escape-sequence stripping and colour support detection. The package emits
standard ECMA-48 SGR sequences, always resets styles, and removes ANSI/VT
sequences without host FFI or dependencies.

Concept id: `cli_cli_ansi_color`

## Installation and imports

The package exposes the module `cli_ansi_color`:

```redblue
import cli_ansi_color as A
```

Redblue resolves the module through `modules/cli_ansi_color.rb`, which points at
the canonical implementation in `src/cli_ansi_color.rb`.

## Styling

### `colorize(text, color)`

Wraps text in a foreground colour and ends with a reset. Colours may be:

- A named colour: `black`, `red`, `green`, `yellow`, `blue`, `magenta`,
  `cyan`, `white`, `default`, `gray`/`grey`, or any `bright_*` variant.
- A 256-colour palette index from `0` to `255`.
- A hexadecimal text such as `"#f00"` or `"#00ff80"`.
- An `[r, g, b]` list, or a record with `r`/`g`/`b`, `red`/`green`/`blue`, or
  `hex` fields.

Names are case-insensitive; spaces and hyphens are treated as underscores, so
`"BRIGHT-RED"` and `"bright_red"` are the same colour.

```redblue
expect A.colorize("ok", "green") to be "\u001b[32mok\u001b[0m"
expect A.colorize("warn", "bright-yellow") to be "\u001b[93mwarn\u001b[0m"
expect A.colorize("palette", 196) to be "\u001b[38;5;196mpalette\u001b[0m"
expect A.colorize("rgb", [255, 128, 0]) to be "\u001b[38;2;255;128;0mrgb\u001b[0m"
```

### `style_bold(text)`

Wraps text in SGR code `1` (bold) and ends with a reset. `bold(text)` is an
alias.

```redblue
expect A.style_bold("warning") to be "\u001b[1mwarning\u001b[0m"
expect A.bold("warning") to be A.style_bold("warning")
```

### `hex_to_ansi(hex, options?)`

Converts a hexadecimal colour into a truecolor SGR prefix. It accepts three- or
six-digit hexadecimal text with an optional `#` or `0x` prefix. By default the
prefix is a foreground colour (`38;2;r;g;b`); pass `yes`, `"bg"`,
`"background"` or `{background: yes}` to produce a background prefix
(`48;2;r;g;b`).

```redblue
expect A.hex_to_ansi("#f00") to be "\u001b[38;2;255;0;0m"
expect A.hex_to_ansi("#00ff80") to be "\u001b[38;2;0;255;128m"
expect A.hex_to_ansi("#102030", yes) to be "\u001b[48;2;16;32;48m"
expect A.hex_to_ansi("#102030", {background: yes}) to be "\u001b[48;2;16;32;48m"
```

### `dim(text)`, `fg_rgb(text, ...)`, `reset()`

`dim` uses SGR code `2`. `fg_rgb` accepts three channels, an `[r, g, b]` list, a
record, or a hexadecimal text. `reset` returns the standard reset sequence.

```redblue
expect A.dim("hint") to be "\u001b[2mhint\u001b[0m"
expect A.fg_rgb("hot", 255, 64, 0) to be "\u001b[38;2;255;64;0mhot\u001b[0m"
expect A.fg_rgb("hot", [255, 64, 0]) to be "\u001b[38;2;255;64;0mhot\u001b[0m"
expect A.reset() to be "\u001b[0m"
```

## Stripping and measuring

### `strip_ansi(text)`

Removes ANSI escape sequences from text. It handles SGR/CSI sequences, cursor
and erase commands, OSC hyperlinks and titles terminated by ST or BEL, DCS and
other string controls, character-set designations, C1 CSI/OSC forms, and
malformed or trailing escapes. Plain text and Unicode characters are preserved.

```redblue
set coloured to A.style_bold(A.colorize("done", "green"))
expect A.strip_ansi(coloured) to be "done"
expect A.strip_ansi("\u001b]8;;https://example.com\u001b\\link\u001b]8;;\u001b\\") to be "link"
```

### `visible_len(text)`

Returns the number of visible characters after stripping escape sequences.
Redblue `length` counts characters, so multibyte text is measured correctly.

```redblue
expect A.visible_len("\u001b[31mred\u001b[0m") to be 3
expect A.visible_len("café") to be 4
expect A.visible_len(A.style_bold("世界")) to be 2
```

## Colour support detection

### `supports_color(options?)`

Reports whether colour output is expected to be supported. It follows the
common `FORCE_COLOR` / `NO_COLOR` / `CLICOLOR` / `CLICOLOR_FORCE` conventions,
recognises `TERM=dumb`, and treats `TERM`, `COLORTERM` and `TERM_PROGRAM` as
positive hints. `FORCE_COLOR` takes precedence over `NO_COLOR`. Following the
NO_COLOR standard, `NO_COLOR` only disables colour when it is present with a
non-empty value; `NO_COLOR=""` is ignored and other positive hints still apply.

The optional record can carry an explicit environment and terminal state:

```redblue
expect A.supports_color({env: {FORCE_COLOR: "1"}}) to be yes
expect A.supports_color({env: {NO_COLOR: "1"}}) to be no
expect A.supports_color({env: {TERM: "xterm-256color"}}) to be yes
expect A.supports_color({env: {}, is_tty: no}) to be no
```

`env` may be a record of names to values or a list of `{name, value}` records
or `"NAME=value"` texts. When `env` is omitted the package reads the process
environment from `/proc/self/environ` on hosts that expose it. When `is_tty` is
omitted, detection relies on the environment hints and defaults to `no` if no
hint is present.

## Error behaviour

Non-text values passed to styling, stripping or measuring functions raise a
Redblue runtime error. Unknown colour names, empty colour names, fractional or
out-of-range palette indexes, malformed hexadecimal colours, RGB lists without
exactly three channels, incomplete RGB records, and RGB channels outside `0` to
`255` also raise a runtime error. Tests exercise these paths with `try`/`catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_ansi_color_test.rb
```

The suite covers named and truecolor styling, palette colours, hexadecimal
conversion, background prefixes, SGR/CSI/OSC/C1 stripping, malformed escapes,
Unicode visible lengths, colour-support environment precedence, and failure
paths.
