# net_http_status — Implementation Ledger

Package: `packages/net_http_status` (pkg-fix-352)
Concept: `net_net_http_status`

## Canonical entry

- `src/net_http_status.rbl` is the canonical pure Redblue implementation.
- `src/net_http_status.rb` is kept as a byte-for-byte compatibility mirror for
  existing `.rb` consumers and the existing test file.
- `modules/net_http_status.rbl` and `modules/net_http_status.rb` resolve to the
  matching source files, and `tests/modules/` exposes both names to the Redblue
  test runner. Repository-root `modules/` symlinks are present for both names.

## Behavior

- `status_reason_phrase(code)` returns the IANA/RFC 9110 reason phrase for all
  registered codes (100 through 511, including 103, 208, 226, 305, 308, 422,
  425, 431, 451, 506, 508, 510, and 511), or `nothing` for unassigned or
  invalid codes.
- `is_status_code(code)` accepts finite integer values in `100..599`, including
  integral floats such as `200.0`; it rejects fractions, non-finite values,
  arbitrary-precision out-of-range integers, strings, records, lists, booleans,
  and `nothing` without raising.
- `is_success_status` classifies 2xx, `is_redirect_status` classifies 3xx, and
  `is_error_status` classifies 4xx and 5xx. All three validate the input first
  and fail closed with `no`.
- Validation checks finiteness and range before calling `math.floor`, avoiding
  lossy conversion of huge integers and any non-finite arithmetic edge cases.
- Lookup is stateless and returns primitive strings/nothing, so repeated calls
  cannot alias or mutate caller values.

## Tests

- Existing `tests/net_http_status_test.rb` remains unchanged and passes.
- Added `tests/net_http_status_hardening_test.rbl` covering rare registered
  phrases, boundaries, fractional/near-integer values, huge integers, invalid
  types, class consistency across all boundaries, and repeated-call isolation.
