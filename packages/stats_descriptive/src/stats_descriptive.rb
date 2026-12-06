// stats_descriptive — pure Redblue descriptive statistics.
//
// Every public function accepts a flat list of finite numbers and works on a
// defensive copy, so the caller's list is never reordered or modified. Empty
// inputs and non-numeric members fail through Redblue's normal try/catch path.
//
// variance, stddev, and their population_*/sample_* aliases use the two-pass
// formula: subtract the compensated arithmetic mean from each observation,
// scale the deviations, square them, then average. The default variance and
// stddev are population statistics. median and quantile use the
// linear-interpolation definitions used by NumPy and R type 7, while min_max
// answers a {min, max} record.
//
// Sums use Neumaier compensated summation plus a magnitude-partitioned
// residual, so order and cancellation do not silently lose low-order bits and
// a tiny term survives next to huge opposite terms. Mean normalizes by the
// largest magnitude before dividing, and variance scales deviations before
// squaring, so finite inputs with finite results do not overflow or underflow
// merely because an intermediate value would.
module stats_descriptive
    constant SD_GUARD to math.pow(10, 308)
    constant SD_SPLIT to math.pow(2, 0 - 600)
    to _sd_fail(message)
        assert(no, "stats_descriptive: " + message)
        give back nothing
    end
    to _sd_values(values, label)
        if not is_list(values) then
            give back _sd_fail(label + " must receive a list of numbers")
        end
        set sd_vals to []
        for each sd_item in values
            if not is_number(sd_item) then
                give back _sd_fail(label + " requires every value to be a number")
            end
            set sd_vals to push(sd_vals, sd_item)
        end
        give back sd_vals
    end
    to _sd_non_empty(values, label)
        set sd_vals to _sd_values(values, label)
        if length(sd_vals) is 0 then
            give back _sd_fail(label + " requires at least one value")
        end
        give back sd_vals
    end
    to _sd_compensated_add(state, value)
        set sd_total to state.sum
        set sd_next to sd_total + value
        set sd_comp to state.comp
        if math.abs(sd_total) >= math.abs(value) then
            set sd_low to sd_total - sd_next
            set sd_correction to sd_low + value
        else
            set sd_low to value - sd_next
            set sd_correction to sd_low + sd_total
        end
        set sd_comp to sd_comp + sd_correction
        give back {sum: sd_next, comp: sd_comp}
    end
    to _sd_max_abs(values)
        set sd_max to 0
        for each sd_item in values
            set sd_magnitude to math.abs(sd_item)
            if sd_magnitude > sd_max then
                set sd_max to sd_magnitude
            end
        end
        give back sd_max
    end
    to _sd_scaled_sum_state(values, scale)
        set sd_state to {sum: 0, comp: 0}
        for each sd_item in values
            set sd_state to _sd_compensated_add(sd_state, sd_item / scale)
        end
        give back sd_state
    end
    to _sd_partition_by_scale(values, scale)
        set sd_threshold to scale * SD_SPLIT
        set sd_high to []
        set sd_low to []
        for each sd_item in values
            if math.abs(sd_item) >= sd_threshold then
                set sd_high to push(sd_high, sd_item)
            else
                set sd_low to push(sd_low, sd_item)
            end
        end
        give back {high: sd_high, low: sd_low}
    end
    to _sd_partitioned_sum_of(values)
        set sd_scale to _sd_max_abs(values)
        if sd_scale is 0 then
            give back 0
        end
        set sd_parts to _sd_partition_by_scale(values, sd_scale)
        set sd_state to _sd_scaled_sum_state(sd_parts.high, sd_scale)
        set sd_total to (sd_state.sum + sd_state.comp) * sd_scale
        if length(sd_parts.low) is 0 then
            give back sd_total
        end
        give back sd_total + _sd_partitioned_sum_of(sd_parts.low)
    end
    to _sd_sum_of(values)
        set sd_state to {sum: 0, comp: 0}
        for each sd_item in values
            if math.abs(sd_item) > SD_GUARD - math.abs(sd_state.sum) then
                give back _sd_partitioned_sum_of(values)
            end
            set sd_state to _sd_compensated_add(sd_state, sd_item)
        end
        give back sd_state.sum + sd_state.comp
    end
    to _sd_mean_needs_scaling(values, size)
        for each sd_item in values
            if sd_item is not 0 and sd_item / size is 0 then
                give back yes
            end
        end
        give back no
    end
    to _sd_mean_of(values)
        set sd_size to length(values)
        if _sd_mean_needs_scaling(values, sd_size) then
            set sd_scale to _sd_max_abs(values)
            if sd_scale is 0 then
                give back 0
            end
            set sd_parts to _sd_partition_by_scale(values, sd_scale)
            set sd_state to _sd_scaled_sum_state(sd_parts.high, sd_scale)
            set sd_total to (sd_state.sum + sd_state.comp) / sd_size * sd_scale
            if length(sd_parts.low) is 0 then
                give back sd_total
            end
            give back sd_total + _sd_partitioned_sum_of(sd_parts.low) / sd_size
        end
        set sd_state to {sum: 0, comp: 0}
        for each sd_item in values
            set sd_state to _sd_compensated_add(sd_state, sd_item / sd_size)
        end
        give back sd_state.sum + sd_state.comp
    end
    to _sd_squared_deviations(values, center)
        set sd_max_dev to 0
        for each sd_item in values
            set sd_deviation to math.abs(sd_item - center)
            if sd_deviation > sd_max_dev then
                set sd_max_dev to sd_deviation
            end
        end
        if sd_max_dev is 0 then
            give back {scale: 0, total: 0}
        end
        set sd_state to {sum: 0, comp: 0}
        for each sd_item in values
            set sd_scaled_deviation to (sd_item - center) / sd_max_dev
            set sd_state to _sd_compensated_add(sd_state, sd_scaled_deviation * sd_scaled_deviation)
        end
        give back {scale: sd_max_dev, total: sd_state.sum + sd_state.comp}
    end
    to _sd_squared_deviation_sum(values, center)
        set sd_parts to _sd_squared_deviations(values, center)
        if sd_parts.scale is 0 then
            give back 0
        end
        give back sd_parts.total * sd_parts.scale * sd_parts.scale
    end
    to _sd_variance_of(values, denominator)
        set sd_center to _sd_mean_of(values)
        set sd_parts to _sd_squared_deviations(values, sd_center)
        if sd_parts.scale is 0 then
            give back 0
        end
        give back sd_parts.total / denominator * sd_parts.scale * sd_parts.scale
    end
    to _sd_sorted(values, label)
        set sd_vals to _sd_non_empty(values, label)
        give back sort(sd_vals)
    end
    to _sd_probability(value, label)
        if not is_number(value) then
            give back _sd_fail(label + " must be a number between 0 and 1")
        end
        if value < 0 or value > 1 then
            give back _sd_fail(label + " must be between 0 and 1")
        end
        give back value
    end
    to sum_values(values)
        set sd_vals to _sd_values(values, "sum_values")
        give back _sd_sum_of(sd_vals)
    end
    to mean(values)
        set sd_vals to _sd_non_empty(values, "mean")
        give back _sd_mean_of(sd_vals)
    end
    to population_variance(values)
        set sd_vals to _sd_non_empty(values, "population_variance")
        give back _sd_variance_of(sd_vals, length(sd_vals))
    end
    to variance(values)
        give back population_variance(values)
    end
    to sample_variance(values)
        set sd_vals to _sd_non_empty(values, "sample_variance")
        if length(sd_vals) < 2 then
            give back _sd_fail("sample_variance requires at least two values")
        end
        give back _sd_variance_of(sd_vals, length(sd_vals) - 1)
    end
    to population_stddev(values)
        give back math.sqrt(population_variance(values))
    end
    to stddev(values)
        give back population_stddev(values)
    end
    to sample_stddev(values)
        give back math.sqrt(sample_variance(values))
    end
    to _sd_interpolate(low, high, fraction)
        set sd_scale to math.abs(low)
        if math.abs(high) > sd_scale then
            set sd_scale to math.abs(high)
        end
        if sd_scale is 0 then
            give back 0
        end
        set sd_low_part to low / sd_scale * (1 - fraction)
        set sd_high_part to high / sd_scale * fraction
        give back (sd_low_part + sd_high_part) * sd_scale
    end
    to _sd_median_of(values)
        set sd_vals to _sd_sorted(values, "median")
        set sd_size to length(sd_vals)
        set sd_middle to math.floor(sd_size / 2)
        if sd_size % 2 is 1 then
            give back sd_vals[sd_middle]
        end
        set sd_low to sd_vals[sd_middle - 1]
        set sd_high to sd_vals[sd_middle]
        give back _sd_interpolate(sd_low, sd_high, 0.5)
    end
    to median(values)
        give back _sd_median_of(values)
    end
    to min_max(values)
        set sd_vals to _sd_non_empty(values, "min_max")
        set sd_low to sd_vals[0]
        set sd_high to sd_vals[0]
        for each sd_item in sd_vals
            if sd_item < sd_low then
                set sd_low to sd_item
            end
            if sd_item > sd_high then
                set sd_high to sd_item
            end
        end
        give back {min: sd_low, max: sd_high}
    end
    to minimum(values)
        give back min_max(values).min
    end
    to maximum(values)
        give back min_max(values).max
    end
    to value_range(values)
        set sd_bounds to min_max(values)
        give back sd_bounds.max - sd_bounds.min
    end
    to quantile(values, probability)
        set sd_vals to _sd_non_empty(values, "quantile")
        set sd_p to _sd_probability(probability, "quantile probability")
        set sd_ordered to sort(sd_vals)
        set sd_size to length(sd_ordered)
        if sd_size is 1 then
            give back sd_ordered[0]
        end
        set sd_position to sd_p * (sd_size - 1)
        set sd_lower to math.floor(sd_position)
        set sd_upper to sd_lower
        if sd_upper < sd_position then
            set sd_upper to sd_upper + 1
        end
        if sd_lower is sd_upper then
            give back sd_ordered[sd_lower]
        end
        set sd_fraction to sd_position - sd_lower
        set sd_low to sd_ordered[sd_lower]
        set sd_high to sd_ordered[sd_upper]
        give back _sd_interpolate(sd_low, sd_high, sd_fraction)
    end
    to percentile(values, percent)
        if not is_number(percent) then
            give back _sd_fail("percentile requires a numeric percent between 0 and 100")
        end
        if percent < 0 or percent > 100 then
            give back _sd_fail("percentile must be between 0 and 100")
        end
        give back quantile(values, percent / 100)
    end
    to quantiles(values, probabilities)
        if not is_list(probabilities) then
            give back _sd_fail("quantiles requires a list of probabilities")
        end
        if length(probabilities) is 0 then
            set sd_vals to _sd_values(values, "quantiles")
            give back []
        end
        set sd_vals to _sd_non_empty(values, "quantiles")
        set sd_out to []
        for each sd_probability_value in probabilities
            set sd_out to push(sd_out, quantile(sd_vals, sd_probability_value))
        end
        give back sd_out
    end
    to summary(values)
        set sd_vals to _sd_non_empty(values, "summary")
        set sd_bounds to min_max(sd_vals)
        set sd_avg to _sd_mean_of(sd_vals)
        set sd_var to _sd_variance_of(sd_vals, length(sd_vals))
        give back {count: length(sd_vals), sum: sum_values(sd_vals), mean: sd_avg, variance: sd_var, stddev: math.sqrt(sd_var), median: _sd_median_of(sd_vals), min: sd_bounds.min, max: sd_bounds.max, range: sd_bounds.max - sd_bounds.min}
    end
    export all
end
