# data_ipv4_parse

Pure-Redblue strict parser, formatter, and classifier for IPv4 dotted-quad
addresses. The package implements RFC 791 notation with no native
dependencies, FFI shims, or external processes.

An address is represented as a list of four decimal octets, each from `0` to
`255`, in network order. Parsing is intentionally strict: text must contain
exactly four dot-separated octets with ASCII decimal digits and no leading
zeros, signs, or surrounding whitespace.

## API

### `ipv4_parse(text)`

Parses canonical dotted-quad text into a four-element octet list.

```redblue
say data_ipv4_parse.ipv4_parse("192.168.1.1")
// [192, 168, 1, 1]

say data_ipv4_parse.ipv4_parse("0.0.0.0")
// [0, 0, 0, 0]
```

Invalid input raises a catchable package error whose message names the failing
octet. This example leaves the current test or caller without a panic:

```redblue
try
    data_ipv4_parse.ipv4_parse("192.168.01.1")
catch problem of Runtime
    say problem.message
    // data_ipv4_parse: octet 3 must not have leading zeros
end
```

### `ipv4_format(value)`

Formats a parsed octet list, or re-canonicalizes valid text, as dotted-quad
text.

```redblue
say data_ipv4_parse.ipv4_format([192, 168, 1, 1]) // 192.168.1.1
say data_ipv4_parse.ipv4_format("10.0.0.1")       // 10.0.0.1
```

### `ipv4_to_int(value)`

Converts canonical text, a four-octet list, or an existing 32-bit integer to an
unsigned 32-bit big-endian integer.

```redblue
say data_ipv4_parse.ipv4_to_int("0.0.0.0")         // 0
say data_ipv4_parse.ipv4_to_int("255.255.255.255") // 4294967295
say data_ipv4_parse.ipv4_to_int("192.168.1.1")     // 3232235777
```

### `ipv4_from_int(value)`

Renders an unsigned 32-bit integer as canonical dotted-quad text.

```redblue
say data_ipv4_parse.ipv4_from_int(0)           // 0.0.0.0
say data_ipv4_parse.ipv4_from_int(3232235777)  // 192.168.1.1
say data_ipv4_parse.ipv4_from_int(4294967295)  // 255.255.255.255
```

### `ipv4_is_valid(text)`

Returns `yes` only for canonical dotted-quad text and `no` for every other
value.

```redblue
say data_ipv4_parse.ipv4_is_valid("192.168.1.1") // yes
say data_ipv4_parse.ipv4_is_valid("192.168.01.1") // no
say data_ipv4_parse.ipv4_is_valid(" 1.2.3.4 ")    // no
```

### `ipv4_is_private(value)`

Returns `yes` for RFC 1918 private ranges (`10.0.0.0/8`, `172.16.0.0/12`, and
`192.168.0.0/16`) and for loopback (`127.0.0.0/8`) and link-local
(`169.254.0.0/16`) addresses. It returns `no` for public addresses and invalid
input.

```redblue
say data_ipv4_parse.ipv4_is_private("10.0.0.1")    // yes
say data_ipv4_parse.ipv4_is_private("172.16.5.4")  // yes
say data_ipv4_parse.ipv4_is_private("192.168.0.1") // yes
say data_ipv4_parse.ipv4_is_private("8.8.8.8")     // no
```

### Additional classifiers

`ipv4_is_loopback`, `ipv4_is_link_local`, `ipv4_is_multicast`,
`ipv4_is_broadcast`, and `ipv4_is_unspecified` accept the same address forms
and return `yes` or `no`.

```redblue
say data_ipv4_parse.ipv4_is_loopback("127.0.0.1")    // yes
say data_ipv4_parse.ipv4_is_link_local("169.254.1.1") // yes
say data_ipv4_parse.ipv4_is_multicast("224.0.0.1")   // yes
say data_ipv4_parse.ipv4_is_broadcast("255.255.255.255") // yes
say data_ipv4_parse.ipv4_is_unspecified("0.0.0.0")   // yes
```

## Behaviour and edge cases

- Exactly four dot-separated octets are required.
- Each octet must be one to three ASCII decimal digits, with no leading zeros
  except for the single digit `0`.
- Every octet must be in the inclusive range `0` through `255`.
- Signs, spaces, tabs, newlines, hexadecimal forms, CIDR suffixes, and Unicode
  digits are rejected.
- Parsing errors are catchable and identify the one-based octet position.
- `ipv4_format`, `ipv4_to_int`, and `ipv4_from_int` raise for invalid values.
- `ipv4_is_valid` and the classifiers never raise; they return `yes` or `no`.
- All 32-bit conversions are exact because every intermediate value is below
  `2^32`, well within the interpreter's exact integer range.

## Tests

Run from the package directory:

```bash
rb test tests/data_ipv4_parse_test.rb
```

## Attribution

The notation and range definitions follow RFC 791, RFC 1918, RFC 3927, and RFC
1112. The API and validation behaviour are informed by Go's `net/netip`
(BSD-3-Clause), Python's `ipaddress` module (PSF-2.0), Rust's
`std::net::Ipv4Addr` and the `ipnet` crate (MIT OR Apache-2.0), and POSIX
`inet_pton`. This package is an independent pure-Redblue reimplementation and
contains no upstream source code, FFI, or native shim.

## License

MIT
