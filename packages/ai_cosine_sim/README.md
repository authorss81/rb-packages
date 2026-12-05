# ai_cosine_sim

Pure Redblue cosine similarity scorer for embedding-style workloads. The package
provides the dot product, vector L2 norm, cosine similarity, and a stable
score-ranked search over a flat list of candidate vectors. It has no FFI, C
shim, or host dependency.

Concept id: `ai_ai_cosine_sim`

The math follows the conventions of NumPy `dot` / `linalg.norm` (BSD-3-Clause)
and scikit-learn `cosine_similarity` (BSD-3-Clause).

## Install and import

The package exposes the module `ai_cosine_sim` from `src/ai_cosine_sim.rb`.

```redblue
import ai_cosine_sim to C

set score to C.cosine_similarity([1, 0], [1, 0])
```

## Representation

A vector is a non-empty list of numbers. Every public function validates the
input and raises a Redblue runtime error for malformed vectors. Functions never
modify their arguments.

## API

### `dot_product(first, second)`

Returns the scalar dot product of two equal-length vectors.

```redblue
expect C.dot_product([1, 2, 3], [4, 5, 6]) to be 32
expect C.dot_product([1, 0], [0, 1]) to be 0
```

### `vector_norm(vector)`

Returns the Euclidean (L2) length of a vector.

```redblue
expect C.vector_norm([3, 4]) to be 5
expect C.vector_norm([0, 0]) to be 0
```

### `cosine_similarity(first, second)`

Returns the cosine similarity in the range `-1` to `1`. The result is `1` for
parallel vectors, `0` for orthogonal vectors, and `-1` for opposite vectors.
The similarity of a zero vector is undefined and raises a runtime error.

```redblue
expect C.cosine_similarity([1, 2, 3], [1, 2, 3]) to be 1
expect C.cosine_similarity([1, 0], [0, 1]) to be 0
expect C.cosine_similarity([1, 0], [-1, 0]) to be -1
```

### `rank_by_score(query, vectors, limit)`

Returns candidates sorted by cosine similarity to `query`, most similar first.
Each record has:

- `index` — the position of the vector in the input corpus
- `score` — the cosine similarity to the query
- `vector` — a copy of the candidate vector

`limit` is optional. When omitted, every candidate is returned. When present it
must be a whole number greater than or equal to zero. A limit larger than the
corpus returns the whole corpus. Ties keep their original corpus order.

```redblue
set results to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]])
expect results[0].index to be 1
expect results[0].score to be 1
expect results[1].index to be 2

set best to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]], 2)
expect length(best) to be 2
```

## Error behavior

The following conditions raise a Redblue runtime error:

- a non-list or empty vector
- a list containing a non-number element
- paired vectors of different lengths
- cosine similarity of a zero vector
- a negative, fractional, or non-number `limit`
- a non-list candidate corpus or an invalid candidate vector

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_cosine_sim_test.rb
```
