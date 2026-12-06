# cli_esc_seq

Pure Redblue tools for inspecting and splitting ANSI terminal escape
sequences. The package recognises the ECMA-48 families terminals actually emit:
CSI (SGR colours, cursor movement, erase), OSC (hyperlinks and titles), DCS,
SOS, PM and APC strings, SS3 sequences, character-set designations,
two-character escapes, and their 8-bit C1 forms. It strips every C1 control in
`U+0080`-`U+009F`, not only the C1 introducers. No host FFI, dependencies, or
bytecode shims are used.

Concept id: `cli_cli_esc_seq`

## Installation and imports

The package exposes the module `cli_esc_seq`:

```redblue
import cli_esc_seq as E
```

Redblue resolves the module through `modules/cli_esc_seq.rb`, which points at
the canonical implementation in `src/cli_esc_seq.rb`.

## Functions

### `strip_ansi(text)`

Removes every recognised escape sequence and returns the remaining visible
text. Plain text, newlines, tabs, and Unicode characters are preserved, even
when a stray ESC is followed by one of them rather than by a valid final byte.

```redblue
set esc to "\u001b"
expect E.strip_ansi(esc + "[31mred" + esc + "[0m") to be "red"
expect E.strip_ansi("café 世界") to be "café 世界"
```

### `has_ansi(text)`

Returns `yes` when the text contains at least one escape sequence, otherwise
`no`. A lone trailing ESC is treated as an escape start, matching `strip_ansi`,
which removes it.

```redblue
set esc to "\u001b"
expect E.has_ansi(esc + "[1mbold" + esc + "[0m") to be yes
expect E.has_ansi("plain text") to be no
```

### `split_ansi(text)`

Splits text into a list that alternates plain text and ANSI escape runs. Even
indexes are text; odd indexes are escapes. The list always starts and ends with
a text token, which may be empty when the input starts or ends with an escape.
Consecutive escape sequences are grouped into one token. Joining the list with
an empty separator reconstructs the original input.

```redblue
set esc to "\u001b"
expect E.split_ansi(esc + "[31mred" + esc + "[0m") to be ["", esc + "[31m", "red", esc + "[0m", ""]
expect E.split_ansi("plain") to be ["plain"]
expect E.split_ansi("") to be [""]
```

### `ansi_length(text)`

Returns the number of Redblue characters after stripping escape sequences.
Redblue `length` counts Unicode code points, so multibyte Unicode is measured
correctly, but this is not a terminal-column width: combining marks count
separately, grapheme clusters such as ZWJ emoji count per code point, and CJK
or emoji width is ignored. Alignment code should apply its own width rules.

```redblue
set esc to "\u001b"
expect E.ansi_length(esc + "[31mhello" + esc + "[0m") to be 5
expect E.ansi_length(esc + "[1m世界" + esc + "[0m") to be 2
expect E.ansi_length("café") to be 4
```

## Error behavior

All four functions require text input. Passing a number, `nothing`, list, or
record raises a Redblue runtime error whose message starts with
`cli_esc_seq:`. Tests exercise these paths with typed `try`/`catch` and assert
the validation message.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_esc_seq_test.rb
```

The suite covers SGR and truecolor stripping (including colon subparameters),
cursor/erase CSI, private-mode and intermediate CSI such as `?1049h`, `1 q` and
`1;2$p`, SS3 (ESC O and C1 `U+008F`), OSC hyperlinks and titles terminated by ST
or BEL (including OSC 8 parameters and C1 forms), BEL inside DCS/SOS/PM/APC
remaining payload data, every residual C1 control, the boundary between
`U+0080`-`U+009F` C1 controls and Latin-1 text, character-set designations,
two-character escapes, malformed and trailing escapes (including C0/Unicode
preservation after ESC), split token invariants with adjacent escapes and mixed
Unicode, round-tripping, large-input performance, Unicode code-point lengths,
and failure paths with message assertions.
