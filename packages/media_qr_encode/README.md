# media_qr_encode

Pure Redblue QR Code Model 2 encoder. It produces byte-mode QR symbols for
versions 1 through 10 with error-correction levels `L`, `M`, `Q`, and `H`, all
eight data masks, automatic version selection, and automatic or forced mask
selection. No C or Rust FFI is used.

## Layout

```
packages/media_qr_encode/
  package.json
  rb.toml
  README.md
  src/media_qr_encode.rb
  modules/media_qr_encode.rb
  tests/media_qr_encode_test.rb
  tests/_dump_test.rb
```

## API

```redblue
import media_qr_encode to Q
```

### `Q.qr_encode(data, options)`

Encodes `data` and returns a record:

- `version` - chosen QR version, 1 through 10
- `mask` - chosen or forced data mask, 0 through 7
- `ecc` - normalized error-correction level (`L`, `M`, `Q`, or `H`)
- `size` - matrix width and height in modules
- `matrix` / `modules` - square list of rows; each cell is `0` or `1`
- `text` - deterministic ASCII-art rendering (`##` for dark modules)
- `svg` - deterministic SVG document
- `quiet` - quiet-zone width in modules

`data` may be text or a list of whole-number byte values from 0 to 255.
`options` may be an ECC string (`"L"`, `"M"`, `"Q"`, `"H"`) or a record with
any of these optional fields:

| Field     | Default | Meaning                                  |
|-----------|---------|------------------------------------------|
| `ecc`     | `"M"`   | Error-correction level                   |
| `version` | auto    | Forced version, 1 through 10             |
| `mask`    | auto    | Forced mask, 0 through 7                 |
| `quiet`   | `4`     | Quiet-zone width in modules              |

Automatic version selection chooses the smallest version whose byte-mode
capacity fits the payload at the requested ECC level. Automatic mask selection
evaluates all eight masks with the ISO/IEC 18004 penalty rules and picks the
lowest score.

### `Q.qr_matrix(data, options)`

Convenience wrapper that returns only the `matrix` field of `qr_encode`.

### `Q.qr_version(data, options)`

Returns the selected (or forced) version number without building the matrix.

### `Q.qr_mask(data, options)`

Returns the forced mask when one is supplied, otherwise computes the best mask.

## Example

```redblue
import media_qr_encode to Q

set result to Q.qr_encode("HELLO WORLD", {ecc: "M", quiet: 4})
say result.version
say result.mask
say result.text

set modules to Q.qr_matrix([72, 73], {ecc: "H", version: 2, mask: 3})
say length(modules)
```

Invalid input raises an assertion error. This includes unsupported ECC names,
versions outside 1-10, masks outside 0-7, unknown option keys, negative quiet
zones, non-byte list entries, and payloads that exceed the version 10 capacity.

## Compatibility

- Java, Python, and other ISO/IEC 18004 byte-mode encoders produce the same
  module matrix for the same payload, version, ECC level, and mask.
- Golden matrices for versions 1, 7, and 10 are covered by
  `tests/_dump_test.rb`.

## Attribution

This is an original pure-Redblue implementation based on the public QR Code
Model 2 specification and the algorithms documented by these permissively
licensed projects:

- Project Nayuki, `qrcodegen` (MIT) -
  <https://www.nayuki.io/page/qr-code-generator-library>
- Kazuhiko Arase, `qrcode-generator` (MIT) -
  <https://github.com/kazuhikoarase/qrcode-generator>

The package itself is released under the MIT license.
