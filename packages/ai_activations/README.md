# ai_activations

Pure Redblue neural network activation functions. The package provides ReLU,
Leaky ReLU, Sigmoid, Tanh, Softmax, and Argmax with no FFI, C/Rust shim, or
host dependency.

Concept id: `ai.inference.activations`

## Install and import

The package exposes the module `ai_activations` from
`src/ai_activations.rb`.

```redblue
import ai_activations to A

set scores to A.softmax([1, 2, 3])
say scores
say A.argmax([1, 2, 3])
```

## Representation

`relu`, `leaky_relu`, `sigmoid`, and `tanh` accept either a single finite number
or a non-empty list of finite numbers. A list is processed elementwise and a new
list of the same length is returned. `softmax` and `argmax` require a non-empty
list of finite numbers. No function modifies its arguments.

## API

### `relu(value)`

Returns `value` when it is positive and `0` otherwise. Applied elementwise to a
list.

```redblue
expect A.relu(3) to be 3
expect A.relu(-3) to be 0
expect A.relu([-2, 0, 4]) to be [0, 0, 4]
```

### `leaky_relu(value, alpha)`

Returns `value` when it is positive and `alpha * value` otherwise. `alpha`
defaults to `0.01` when omitted and must be a non-negative number. Applied
elementwise to a list.

```redblue
expect A.leaky_relu(2) to be 2
expect math.abs(A.leaky_relu(-2) - (-0.02)) < 0.000000001 to be yes
expect math.abs(A.leaky_relu(-2, 0.1) - (-0.2)) < 0.000000001 to be yes
```

### `sigmoid(value)`

Returns the logistic sigmoid `1 / (1 + exp(-value))` in the open interval
`(0, 1)`. The implementation only exponentiates non-positive arguments, so very
large finite inputs do not overflow. Applied elementwise to a list.

```redblue
expect A.sigmoid(0) to be 0.5
expect A.sigmoid(1000) to be 1
expect A.sigmoid(-1000) to be 0
```

### `tanh(value)`

Returns the hyperbolic tangent in the open interval `(-1, 1)`. The
implementation exponentiates `-abs(value)`, so very large finite inputs do not
overflow. Applied elementwise to a list.

```redblue
expect A.tanh(0) to be 0
expect A.tanh(1000) to be 1
expect A.tanh(-1000) to be -1
```

### `softmax(value)`

Returns a probability distribution with one entry per input score. The result is
non-negative and sums to `1` (within floating-point rounding). The maximum score
is subtracted before exponentiation, which keeps the calculation stable for
large finite scores.

```redblue
set probabilities to A.softmax([1, 2, 3])
expect math.abs(probabilities[0] - 0.09003057317038046) < 0.000000001 to be yes
expect math.abs(probabilities[1] - 0.24472847105479764) < 0.000000001 to be yes
expect math.abs(probabilities[2] - 0.6652409557748219) < 0.000000001 to be yes
```

### `argmax(value)`

Returns the zero-based index of the largest score. Ties resolve to the lowest
index.

```redblue
expect A.argmax([1, 3, 2]) to be 1
expect A.argmax([3, 3, 1]) to be 0
expect A.argmax([-5, -2, -9]) to be 1
```

## Error behavior

The following conditions raise a Redblue runtime error and can be recovered with
`try` / `catch`:

- a non-numeric scalar, list, or list element
- an empty list
- a negative or non-numeric `alpha` passed to `leaky_relu`

Tests exercise these paths with `try` / `catch`.

## Attribution

Activation semantics follow PyTorch (BSD-3-Clause, https://pytorch.org).
Softmax uses the max-subtraction formulation from SciPy `special.softmax`
(BSD-3-Clause, https://scipy.org). Argmax tie handling follows NumPy
(BSD-3-Clause, https://numpy.org).

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_activations_test.rb
```

The suite covers nominal values, elementwise vector behavior, numerical
stability for very large finite inputs, input immutability, ties, and failure
paths for every public function.
