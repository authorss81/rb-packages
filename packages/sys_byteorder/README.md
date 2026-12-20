# sys_byteorder

Pure Redblue endian read/write primitives for signed and unsigned integers.

## Features

- Unsigned and two's-complement signed values at 8, 16, 32, and 64 bits.
- Explicit little-endian and big-endian functions plus native-order aliases.
- Reads preflight bounds before touching any byte in both list and text slices,
  so empty, short, or out-of-range slices fail with a catchable
  `sys_byteorder: bounds error: ...` message even when they also contain
  invalid byte values, and never access out of bounds. Large text inputs
  reject provably impossible offsets in O(1) via the UTF-8 4-bytes-per-char
  upper bound before any chunk scanning; text targets do the same before
  materializing output.
- Unaligned offsets and text inputs (read as UTF-8 bytes) are supported.
- Writes return byte lists and can replace bytes inside a target slice at a
  checked offset, returning a new slice.
- Exact decimal arithmetic for the full 64-bit range. Values above the safe
  host integer range should be passed as decimals.
- No FFI, native extensions, external processes, placeholders, or TODOs.

## Reads

```redblue
import sys_byteorder to B

B.read_u16_le([0x34, 0x12])                  // 0x1234
B.read_u32_be([0x00, 0x00, 0x01, 0x00])      // 256
B.read_i32_be([0xFF, 0xFF, 0xFF, 0xFF])      // -1
B.read_u16_le([0xAA, 0x34, 0x12, 0xBB], 1)   // 0x1234
B.read_u64_be(bytes, 3)                      // exact value or decimal
```

Every read accepts an optional zero-based byte offset. A read whose width would
cross the end of the slice fails through the normal Redblue try/catch path.

## Writes

```redblue
import sys_byteorder to B

B.write_i16_le(-1)                           // [255, 255]
B.write_u64_le(1)                            // [1, 0, 0, 0, 0, 0, 0, 0]
B.write_u16_be(0x1234, [0, 0, 0, 0], 1)      // [0, 0x12, 0x34, 0]
B.write_u64_le(decimal.from_text("18446744073709551615"))
```

Each write takes the value first, followed by an optional target slice and
optional offset. For convenience, a target-first call such as
`B.write_u16_le(buffer, offset, value)` is also accepted; buffer-first calls
require all three positions explicitly (target, offset, value) so an explicit
`nothing` value is rejected instead of being reinterpreted. Target writes with
a missing or `nothing` offset are rejected rather than silently writing at
offset 0. Unambiguous explicit forms are also exported for every width and
order: `B.write_u16_le_into(value, target, offset)` writes into a buffer, and
`B.write_u16_le_at(value, offset)` returns a zero-padded slice at an offset;
both reject `nothing` targets/offsets. No-target writes that pad with leading
zero bytes are capped at 65,536 bytes of padding to keep huge offsets bounded.

## Native order

`*_native` functions detect the process byte order at runtime from
kernel-generated architecture evidence and never from mutable rootfs
loader/marker paths or process mapping pathnames. The Windows
path-separator runtime contract selects little-endian. On Linux the running
kernel's `/proc/version` machine token and `/proc/cpuinfo` machine fields are
parsed with anchored, validated architecture-triplet matching and cross-checked
against each other. Attacker-created mmap paths cannot spoof or block detection,
but runtime native detection requires positive architecture-token corroboration
from a trusted loader/library mapping: token-less executable paths (including
renamed emulators or static guests in `/usr/bin` or `/opt`) fail closed instead
of establishing proof, so use the explicit `_le`/`_be` APIs when no tokenized
mapping is available.
Real-world ELF triplet forms (for example `x86_64-pc-linux-gnu`,
`aarch64-unknown-linux-gnu`, `arm-linux-gnueabihf`, `mips64-linux-gnuabi64`,
and `gcc-13.2.0`) are anchored and validated. Emulated/translated platform
scenarios and user-mode emulator mappings fail closed instead of guessing from
host kernel text. Input size, line count, token count, and line length are
bounded before parsing (line caps are enforced before splitting). Missing,
oversized, ambiguous, or conflicting evidence fails closed
with a catchable `sys_byteorder:` error rather than guessing; a successful
probe result is cached per process so repeated native calls cannot re-read or
reparse kernel evidence, while a transient failure (for example maps briefly
unreadable) is retried on the next call instead of permanently disabling
native APIs. Darwin/BSD hosts without these
kernel interfaces also fail closed at runtime instead of guessing from rootfs
paths.

**Unsupported environments (explicit contract):** native-order detection
requires at least one readable kernel evidence file, `/proc/version` or
`/proc/cpuinfo`. Containers, chroots, or static sandboxes that hide both files
are unsupported for `*_native` calls: detection fails closed with the catchable
error `sys_byteorder: native byte order cannot be determined on this runtime`
instead of guessing from rootfs, maps, environment, or caller text. The same
fail-closed result applies to MIPS/MIPS64 and other architectures when neither
kernel file carries a recognized anchored machine field. There is deliberately
no environment-variable, uname, or map-path fallback because those signals are
spoofable or describe a different execution domain (for example user-mode
emulation). Callers that need a static-binary guarantee in a no-`/proc` sandbox
must use the explicit `_le`/`_be` APIs.

`native_is_little_endian()` reports the detected order as `yes` or `no`, and
`endian_name()` reports `"little"` or `"big"`. Neither query accepts a
caller-supplied order override, so untrusted text cannot spoof native byte
order. `native_order_from_evidence(version_text, cpuinfo_text, maps_text)` is a
pure I/O-free diagnostic that applies the anchored kernel-field parser to
supplied evidence and returns `"little"`, `"big"`, `"conflict"`, or `"unknown"`;
any source-level conflict, ambiguity, or overflow propagates as `"conflict"`
and cannot be masked by other evidence. ARM64 `CPU architecture : 8` is not
authoritative because big-endian `aarch64_be` shares it. The third argument is
ignored so callers and tests can verify map-path spoof resistance.
`native_order_from_platform(platform, version_text, cpuinfo_text, maps_text)`
classifies emulated cross-platform scenarios: Windows is little-endian, Linux
and Darwin/BSD use the evidence classifier with conflict propagation and no
OS-only fallback, and unknown platforms return `"unknown"`.
`native_order_from_process_maps(maps_text)` is a pure, non-authoritative
diagnostic that is never consulted by runtime detection; it applies anchored
markers only inside standard system loader/library/emulator paths and rejects
line floods before splitting.
`native_order_from_process_probe(version_text, cpuinfo_text, maps_text)` is a
pure end-to-end proof classifier: kernel evidence must resolve an order and
process maps must positively corroborate it with a matching trusted
loader/library architecture token. Missing maps, token-less/static executable
mappings, renamed or tokenized emulator mappings at any path, conflicting mapped
tokens, and ambiguous kernel evidence fail closed as `"unknown"` or
`"conflict"`.

## Validation hardening

- Decimal inputs are validated with bounded arithmetic without materializing
  arbitrary canonical text first (exponent forms are rejected); the supported
  64-bit range, canonical character cap, and 18-digit fractional scale are
  enforced before floor/multiplication work. Trailing-zero and high-scale valid
  decimals still round-trip correctly.
- All text-to-byte conversions are wrapped so any UTF-8 conversion failure is
  reported as a `sys_byteorder:` package error. Bounds errors for short text
  (up to 4096 characters) report the exact remaining UTF-8 byte count; for
  larger text an O(1) early reject reports the remaining byte upper bound
  (maximum 4 bytes per character minus offset) instead of scanning the input.
- Non-finite numeric values (NaN, infinities) and values outside the exact
  safe-integer range are rejected before arithmetic or conversion. Decimal
  validation and every decimal range/modulo/division path is guarded so
  malformed or non-finite values fail with a `sys_byteorder:` error.
- Failure paths use a message-prefixed assertion plus several independent
  unconditional runtime-failure guards (text parse, arithmetic, math domain,
  bounds, and call depth), and every caller returns directly through
  `_sbo_fail`, so validation cannot become a silent no-op in optimized hosts
  where assertions are disabled.

## API

Reads: `read_u8`, `read_i8`, and `read_{u,i}{16,32,64}_{le,be,native}`.

Writes: `write_u8`, `write_i8`, and `write_{u,i}{16,32,64}_{le,be,native}`.

Only the public read, write, and native-order functions (including the pure
`native_order_from_evidence` and `native_order_from_process_maps` diagnostics)
are exported; internal helpers and lookup tables remain private module state.

## Attribution

The API is modelled on the Rust `byteorder` crate (MIT OR Apache-2.0), Go
`encoding/binary` (BSD-3-Clause), and Python `int.from_bytes` / `int.to_bytes`
(PSF-2.0). The implementation is original pure Redblue.
