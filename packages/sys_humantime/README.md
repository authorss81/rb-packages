# sys_humantime

Pure Redblue human duration parsing and formatting with exact whole-nanosecond
arithmetic.

## API

```redblue
import sys_humantime to H

H.parse_duration("1h 30m")      // 5400000000000
H.format_duration(90000000000)  // "1m 30s"
H.parse_secs("1h 30m")          // 5400
H.format_secs(5400)             // "1h 30m"
H.duration_nanos(1.5)           // 1500000000
```

- `parse_duration(text)` parses a non-negative duration into whole nanoseconds.
- `format_duration(nanos)` emits a canonical, round-trippable string using the
  largest applicable units and omitting zero components.
- `parse_secs(text_or_seconds)` returns canonical seconds from a duration
  string, or validates and returns a canonical numeric seconds value (so `-0`
  becomes `0` and near-identical floats round to the same whole-nanosecond
  value).
- `format_secs(text_or_seconds)` formats a duration string or numeric seconds.
- Validation failures raise catchable typed `Runtime` errors prefixed with
  `sys_humantime:`.
- `duration_nanos(text_or_seconds)` converts a duration string or numeric
  seconds to whole nanoseconds.

## Grammar

Units: `ns`, `us`, `ms`, `s`, `m`, `h`, `d`, `w` plus common aliases such as
`nsec`, `usec`, `msec`, `sec`, `min`, `hr`, `day`, `week` and their plural or
long forms (`nanoseconds`, `microseconds`, `milliseconds`, `seconds`,
`minutes`, `hours`, `days`, `weeks`). `µs` and `μs` are accepted.

Components may be adjacent (`1h30m`) or separated by ASCII whitespace
(`1h 30m`). Components can be fractional (`1.5h`, `.5s`, `0.000001s`), may
appear in any order, and repeated units are summed. Negative durations, bare
numbers without a unit, unknown units, malformed numbers, and signed components
are rejected. A leading `+` must be followed immediately by a value (no
whitespace). Text longer than 4096 codepoints is rejected. Case folding is
pinned to ASCII plus the explicit `µ`/`μ`/`Μ` aliases, and whitespace is limited
to ASCII space, tab, CR, and LF; Unicode case-folding or whitespace characters
are rejected rather than silently normalized.

Formatting uses `w d h m s ms us ns`, for example `"1h 30m"`, `"1m 30s"`,
`"1s 500ms"`, `"1us"` and `"0s"`.

## Exact range

Redblue numbers are IEEE-754 doubles. The package therefore guarantees exact
integer nanoseconds only in the safe range `0..9007199254740991` (2^53 - 1).
Larger values, including the example overflow `9999999999999d`, raise a range
error. Fractions that cannot be represented as a whole number of nanoseconds
(for example `0.1ns`) are rejected rather than rounded.

## Attribution

The duration grammar and unit semantics are modelled on Go
`time.ParseDuration` (BSD-3-Clause), Rust `humantime` (MIT OR Apache-2.0), and
Python `pytimeparse` (MIT). This implementation is original pure Redblue with
no C or Rust FFI shims.
