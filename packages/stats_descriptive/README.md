# stats_descriptive

Pure Redblue descriptive statistics. Every function accepts a flat list of
numbers, validates each member, and never mutates the caller's list. Invalid
inputs, empty samples where a value is required, and out-of-range probabilities
raise through Redblue's normal `try` / `catch` path.

## API

| Function | Result |
| --- | --- |
| `sum_values(values)` | Sum of the sample (`0` for an empty list). |
| `mean(values)` | Arithmetic mean. |
| `variance(values)` | Population variance (default). |
| `population_variance(values)` | Population variance, divided by `n`. |
| `sample_variance(values)` | Unbiased sample variance, divided by `n - 1`; needs at least two values. |
| `stddev(values)` | Population standard deviation (default). |
| `population_stddev(values)` | Population standard deviation. |
| `sample_stddev(values)` | Sample standard deviation. |
| `median(values)` | Middle value, or the mean of the two middle values for even-sized samples. |
| `min_max(values)` | Record `{min, max}`. |
| `minimum(values)` / `maximum(values)` | Smallest / largest value. |
| `value_range(values)` | `max - min`. |
| `quantile(values, p)` | Linearly interpolated quantile for `0 <= p <= 1`. |
| `percentile(values, p)` | Linearly interpolated percentile for `0 <= p <= 100`. |
| `quantiles(values, probabilities)` | List of quantiles for a list of probabilities. |
| `summary(values)` | Record with `count`, `sum`, `mean`, `variance`, `stddev`, `median`, `min`, `max`, and `range`. |

Sums use Neumaier compensated summation with a magnitude-partitioned residual,
so thin low-order terms survive cancellation next to huge operands. The mean,
median, and quantile interpolation normalize operands by their largest
magnitude before combining them, and variance scales deviations before
squaring, so valid finite inputs with finite results neither overflow nor
underflow merely because an intermediate value would. A genuinely
unrepresentable result still raises; for example `value_range([-1e308, 1e308])`
asks for a difference larger than the finite number range, and a `summary` whose
`sum` or `range` field would be unrepresentable raises for the same reason.

## Example

```redblue
import stats_descriptive to S

set sample to [2, 4, 4, 4, 5, 5, 7, 9]
set stats to S.summary(sample)
say stats.mean          // 5
say stats.stddev        // 2
say S.median(sample)    // 4.5
say S.quantile(sample, 0.75) // 5.5
```

## Attribution

The two-pass variance formula and the `p*(n-1)` linear-interpolation quantile
definition follow the battle-proven semantics of NumPy statistics
(BSD-3-Clause) and Python's `statistics` module (PSF-2.0). Neumaier compensated
summation and the finite-input scaling strategy are original additions. The
implementation is original pure Redblue with no C/Rust FFI, vendored source, or
shims.
