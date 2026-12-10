# sys_cron_parse — Slice 2 Hardening Ledger

Package: `packages/sys_cron_parse` (pkg-sys-203)

Scope: Slice 2 hardening. The existing public API (`parse_cron`,
`validate_cron`, `matches_time`, `next_after`, `next_after_components`, and the
`parse` / `validate` / `matches_cron` aliases) is preserved. All pre-existing
`.rb` and `.rbl` tests remain in place and pass unchanged.

## Source changes

`src/sys_cron_parse.rb` (mirrored byte-for-byte to
`modules/sys_cron_parse.rb`):

- Parsed cron records now validate the shape of the optional `fields` list.
  When `fields` is present it must contain exactly five field records for a
  five-field expression and six for a six-field expression, matching
  `has_seconds`. A forged record can no longer claim a second field while
  presenting a five-entry field list, or vice versa.
- The existing range, ordering, wildcard, star, restriction, offset, and alias
  checks for canonical and secondary arrays are retained. Alias arrays remain
  independently range checked, so callers that intentionally keep a reduced
  convenience view (for example `minutes`) still validate as before.

No public signatures, return shapes, or documented valid inputs were removed or
renamed.

The prior hardening already in the tree is preserved:

- ASCII-only surrounding whitespace trimming, with control and Unicode
  separator/format code points rejected at token edges.
- Sanitised error fragments that escape control, separator, quote, apostrophe,
  and backslash code points.
- Explicit expression, field, list-item, time-text, numeric, offset, epoch, and
  calendar bounds.
- Vixie star-prefixed day-field intersection and unstarred union semantics,
  Sunday `0`/`7` normalisation, and full Gregorian leap-cycle search.

## Tests

`tests/sys_cron_parse_test.rbl` (new canonical suite, 13 tests):

- nominal five-field and six-field parsing, validation, matching, and
  `next_after` behavior through every public alias;
- macro expansion for every documented alias, including mixed-case and
  surrounding-whitespace forms;
- full/abbreviated month and weekday names, ranges, steps, lists, deduplication,
  and the Sunday `0`/`7` alias;
- question-mark wildcard behavior and Vixie day-field intersection/union rules;
- malformed expressions and every public entry point that must reject them;
- forged parsed records with mistyped aliases or inconsistent `fields` /
  `has_seconds` metadata;
- expression, field, list-item, numeric overflow, and oversized-input limits;
- ISO 8601 valid/invalid forms, leap-year and century rules, and offset bounds;
- malformed time records, conflicting aliases, impossible calendar dates,
  fractional epochs, and out-of-range values;
- epoch and calendar boundary behavior, including the largest supported epoch;
- impossible month/day schedules that validate as syntax but fail the
  occurrence search;
- escaping of control, separator, quote, apostrophe, and backslash fragments in
  parser errors;
- generated expressions, repeated `next_after` progression, and leap-day stress
  sweeps.

## Verification

- `rb test tests/sys_cron_parse_test.rbl`: 13/13 passing.
- `bash ops-core/verify.sh sys_cron_parse target-repo`: exit 0,
  `[PASS] Package 'sys_cron_parse' passed delta verification (11 test file(s)).`
