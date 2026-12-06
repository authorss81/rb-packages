# ai_cosine_similarity

Pure Redblue vector cosine similarity primitives. The package provides the dot
product, the L2 vector norm, vector normalization, and cosine similarity for
embedding-style workloads. It has no FFI, C/Rust shim, or host dependency.

Concept id: `ai_ai_cosine_similarity`

## Install and import

The package exposes the module `ai_cosine_similarity` from
`src/ai_cosine_similarity.rb`.

```redblue
import ai_cosine_similarity to C

set score to C.cosine_similarity([1, 0], [1, 0])
```

## Representation

A vector is a non-empty list of numbers. Every public function validates the
input and raises a Redblue runtime error for malformed vectors. Functions never
modify their arguments.

## API

### `dot_product(first, second)`

Returns the scalar dot product of two equal-length vectors. Unlike norm and
cosine calculations, a true dot product whose intermediate products or sum
exceed the representable number range cannot be rescaled and may overflow.

```redblue
expect C.dot_product([1, 2, 3], [4, 5, 6]) to be 32
expect C.dot_product([1, 0], [0, 1]) to be 0
```

### `vector_norm(vector)`

Returns the Euclidean (L2) norm of a vector. The computation scales by the
largest component magnitude first, so very large and very small finite inputs
do not overflow or underflow prematurely.

```redblue
expect C.vector_norm([3, 4]) to be 5
expect C.vector_norm([0, 0, 0]) to be 0
```

### `normalize_vector(vector)`

Returns a unit-length copy of the vector. Normalizing the zero vector raises a
runtime error because it has no direction.

```redblue
set unit to C.normalize_vector([3, 4])
expect unit[0] to be 0.6
expect unit[1] to be 0.8
```

### `cosine_similarity(first, second)`

Returns the cosine similarity in the range `-1` to `1`. The result is `1` for
parallel vectors, `0` for orthogonal vectors, and `-1` for opposite vectors.
The similarity of a zero vector is undefined and raises a runtime error. The
result is clamped to `[-1, 1]` to absorb floating-point rounding.

```redblue
expect C.cosine_similarity([1, 2, 3], [1, 2, 3]) to be 1
expect C.cosine_similarity([1, 0], [0, 1]) to be 0
expect C.cosine_similarity([1, 0], [-1, 0]) to be -1
```

### Aliases

For convenience, `dot`, `norm`, `normalize`, and `cosine` delegate to the
canonical functions above.

## Error behavior

Vectors must be non-empty lists of numbers, and paired vectors must have the
same length. The following conditions raise a Redblue runtime error:

- a non-list or empty vector
- a list containing a non-number element
- paired vectors of different lengths
- cosine similarity or normalization of a zero vector

Tests exercise these paths with `try` / `catch`.

## Attribution

Cosine similarity, L2 norm, and normalization conventions follow NumPy
(BSD-3-Clause, https://numpy.org) and scikit-learn `cosine_similarity`
(BSD-3-Clause, https://scikit-learn.org).

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_cosine_similarity_test.rb
```

The suite covers nominal metric values, normalization behavior, aliases, and
failure paths for every public function.
