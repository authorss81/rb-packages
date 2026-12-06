# net_email_validate

Pure-Redblue email address validation, splitting, and normalization. The package
implements the RFC 5321 / RFC 5322 `addr-spec` rules directly in Redblue, with
no C, Rust, or other FFI shims.

Concept id: `net_net_email_validate`

## Scope

- An address is `local-part "@" domain`.
- The local part is either a dot-atom or a quoted-string. Dot-atoms use the
  RFC 5322 `atext` characters and may not start or end with a dot or contain
  consecutive dots. Quoted strings support `\` quoted-pairs, spaces, `@`, and
  embedded dots.
- The domain is a DNS hostname of LDH labels (`A-Z`, `a-z`, `0-9`, `-`). Labels
  are 1 to 63 octets, cannot begin or end with a hyphen, and the domain is at
  most 253 octets. A single-label domain such as `localhost` is accepted.
- Addresses are limited to 254 octets and local parts to 64 octets, following
  RFC 5321 path limits.
- Validation is ASCII-only. SMTPUTF8 local parts, Unicode U-labels, domain
  address literals such as `[127.0.0.1]`, and display-name forms such as
  `Name <user@example.com>` are intentionally out of scope. Use an IDNA
  converter such as `net_hostname_validate` before validating an
  internationalized domain.

## Import

```redblue
import net_email_validate
```

The package ships `modules/net_email_validate.rb`, which resolves
`import net_email_validate` when tests or programs run from the package root.

## API

### `is_email(address)`

Returns `yes` when `address` is a valid ASCII email address and `no` otherwise.
Surrounding ASCII spaces are ignored, but control characters anywhere in the
input are rejected. Non-ASCII characters, including Unicode whitespace at the
edges, are rejected before trimming.

```redblue
net_email_validate.is_email("User.Name+tag@Example.COM")  // yes
net_email_validate.is_email("user@example..com")          // no
```

### `normalize_email(address)`

Returns the address with surrounding spaces removed, the domain lowercased, and
the local part preserved, or `nothing` when the address is invalid. The local
part is kept verbatim because RFC 5321 permits it to be case-sensitive.

```redblue
net_email_validate.normalize_email("  User@Example.COM  ")  // "User@example.com"
net_email_validate.normalize_email("\"John.Doe\"@EXAMPLE.COM")  // "\"John.Doe\"@example.com"
net_email_validate.normalize_email("not-an-email")  // nothing
```

### `split_email(address)`

Splits an address at the last `@` that is outside a quoted local part and
returns `{local: ..., domain: ...}`, or `nothing` when there is no local part
or no domain. This is a structural split; use `is_email` for validation.
Surrounding whitespace is trimmed with Redblue's Unicode-aware `text.trim`, so
`split_email` is intentionally more permissive than `is_email`: it does not
enforce ASCII-only input or reject control characters.

```redblue
net_email_validate.split_email("user@example.com")  // {local: "user", domain: "example.com"}
net_email_validate.split_email("\"john@doe\"@example.com")  // {local: "\"john@doe\"", domain: "example.com"}
net_email_validate.split_email("user")  // nothing
```

### `local_part_valid(local)`

Returns `yes` when `local` is a valid dot-atom or quoted-string of at most 64
ASCII octets, and `no` otherwise.

```redblue
net_email_validate.local_part_valid("user+tag")      // yes
net_email_validate.local_part_valid("\"john doe\"")  // yes
net_email_validate.local_part_valid("us..er")        // no
```

### `domain_part_valid(domain)`

Returns `yes` when `domain` is a valid LDH hostname of at most 253 octets and
`no` otherwise. This helper is exported for callers that need to validate the
domain separately.

```redblue
net_email_validate.domain_part_valid("sub.example.com")  // yes
net_email_validate.domain_part_valid("-example.com")     // no
```

## Attribution

The rules follow RFC 5321 and RFC 5322. Validation behavior was informed by Go
`net/mail` (BSD-3-Clause), `validator.js` `isEmail` (MIT), and Apache Commons
Validator `EmailValidator` (Apache-2.0). The implementation is original pure
Redblue.
