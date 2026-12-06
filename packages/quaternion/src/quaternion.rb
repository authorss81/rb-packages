module quaternion
    to _q_fail()
        set q_impossible to [][0]
        give back q_impossible
    end

    to _q_number(value)
        if not is_number(value) then
            give back _q_fail()
        end
        give back value
    end

    to _q_is_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 4 then
            give back no
        end
        if not is_number(value[0]) then
            give back no
        end
        if not is_number(value[1]) then
            give back no
        end
        if not is_number(value[2]) then
            give back no
        end
        if not is_number(value[3]) then
            give back no
        end
        give back yes
    end

    to _q_is_record(value)
        if not is_record(value) then
            give back no
        end
        if not is_number(value.w) then
            give back no
        end
        if not is_number(value.x) then
            give back no
        end
        if not is_number(value.y) then
            give back no
        end
        if not is_number(value.z) then
            give back no
        end
        give back yes
    end

    to _q_quaternion(value)
        if _q_is_record(value) then
            give back {w: value.w, x: value.x, y: value.y, z: value.z}
        end
        if _q_is_list(value) then
            give back {w: value[0], x: value[1], y: value[2], z: value[3]}
        end
        give back _q_fail()
    end

    to _q_is_vector_record(value)
        if not is_record(value) then
            give back no
        end
        if not is_number(value.x) then
            give back no
        end
        if not is_number(value.y) then
            give back no
        end
        if not is_number(value.z) then
            give back no
        end
        give back yes
    end

    to _q_vector(value)
        if _q_is_vector_record(value) then
            give back {x: value.x, y: value.y, z: value.z}
        end
        if not is_list(value) then
            give back _q_fail()
        end
        if length(value) is not 3 then
            give back _q_fail()
        end
        if not is_number(value[0]) then
            give back _q_fail()
        end
        if not is_number(value[1]) then
            give back _q_fail()
        end
        if not is_number(value[2]) then
            give back _q_fail()
        end
        give back {x: value[0], y: value[1], z: value[2]}
    end

    to _q_max_abs(first, second, third, fourth)
        set q_max to math.abs(first)
        set q_candidate to math.abs(second)
        if q_candidate > q_max then
            set q_max to q_candidate
        end
        set q_candidate to math.abs(third)
        if q_candidate > q_max then
            set q_max to q_candidate
        end
        set q_candidate to math.abs(fourth)
        if q_candidate > q_max then
            set q_max to q_candidate
        end
        give back q_max
    end

    to _q_scaled(value)
        set q_a to _q_quaternion(value)
        set q_max to _q_max_abs(q_a.w, q_a.x, q_a.y, q_a.z)
        if q_max is 0 then
            give back {scale: 0, w: 0, x: 0, y: 0, z: 0}
        end
        give back {
            scale: q_max,
            w: q_a.w / q_max,
            x: q_a.x / q_max,
            y: q_a.y / q_max,
            z: q_a.z / q_max
        }
    end

    to _q_scaled_length(q_a)
        give back math.sqrt(q_a.w * q_a.w + q_a.x * q_a.x + q_a.y * q_a.y + q_a.z * q_a.z)
    end

    to _q_magnitude(value)
        set q_a to _q_scaled(value)
        if q_a.scale is 0 then
            give back 0
        end
        give back q_a.scale * _q_scaled_length(q_a)
    end

    to _q_scaled_vector(value)
        set q_v to _q_vector(value)
        set q_max to _q_max_abs(q_v.x, q_v.y, q_v.z, 0)
        if q_max is 0 then
            give back {scale: 0, x: 0, y: 0, z: 0}
        end
        give back {
            scale: q_max,
            x: q_v.x / q_max,
            y: q_v.y / q_max,
            z: q_v.z / q_max
        }
    end

    to new(w, x, y, z)
        set q_w to _q_number(w)
        set q_x to _q_number(x)
        set q_y to _q_number(y)
        set q_z to _q_number(z)
        give back {w: q_w, x: q_x, y: q_y, z: q_z}
    end

    to identity()
        give back {w: 1, x: 0, y: 0, z: 0}
    end

    to conjugate(value)
        set q_a to _q_quaternion(value)
        give back {w: q_a.w, x: 0 - q_a.x, y: 0 - q_a.y, z: 0 - q_a.z}
    end

    to add(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        give back {
            w: q_a.w + q_b.w,
            x: q_a.x + q_b.x,
            y: q_a.y + q_b.y,
            z: q_a.z + q_b.z
        }
    end

    to subtract(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        give back {
            w: q_a.w - q_b.w,
            x: q_a.x - q_b.x,
            y: q_a.y - q_b.y,
            z: q_a.z - q_b.z
        }
    end

    to multiply(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        give back {
            w: q_a.w * q_b.w - q_a.x * q_b.x - q_a.y * q_b.y - q_a.z * q_b.z,
            x: q_a.w * q_b.x + q_a.x * q_b.w + q_a.y * q_b.z - q_a.z * q_b.y,
            y: q_a.w * q_b.y - q_a.x * q_b.z + q_a.y * q_b.w + q_a.z * q_b.x,
            z: q_a.w * q_b.z + q_a.x * q_b.y - q_a.y * q_b.x + q_a.z * q_b.w
        }
    end

    to scale(value, factor)
        set q_a to _q_quaternion(value)
        set q_factor to _q_number(factor)
        give back {
            w: q_a.w * q_factor,
            x: q_a.x * q_factor,
            y: q_a.y * q_factor,
            z: q_a.z * q_factor
        }
    end

    to dot(first, second)
        set q_a to _q_quaternion(first)
        set q_b to _q_quaternion(second)
        give back q_a.w * q_b.w + q_a.x * q_b.x + q_a.y * q_b.y + q_a.z * q_b.z
    end

    to norm_squared(value)
        set q_a to _q_quaternion(value)
        give back q_a.w * q_a.w + q_a.x * q_a.x + q_a.y * q_a.y + q_a.z * q_a.z
    end

    to norm(value)
        give back _q_magnitude(value)
    end

    to normalize(value)
        set q_a to _q_scaled(value)
        if q_a.scale is 0 then
            give back _q_fail()
        end
        set q_length to _q_scaled_length(q_a)
        give back {
            w: q_a.w / q_length,
            x: q_a.x / q_length,
            y: q_a.y / q_length,
            z: q_a.z / q_length
        }
    end

    to inverse(value)
        set q_a to _q_scaled(value)
        if q_a.scale is 0 then
            give back _q_fail()
        end
        set q_length to _q_scaled_length(q_a)
        give back {
            w: q_a.w / q_a.scale / (q_length * q_length),
            x: (0 - q_a.x) / q_a.scale / (q_length * q_length),
            y: (0 - q_a.y) / q_a.scale / (q_length * q_length),
            z: (0 - q_a.z) / q_a.scale / (q_length * q_length)
        }
    end

    to from_axis_angle(axis, angle)
        set q_axis to _q_scaled_vector(axis)
        set q_angle to _q_number(angle)
        if q_axis.scale is 0 then
            give back _q_fail()
        end
        set q_length to math.sqrt(q_axis.x * q_axis.x + q_axis.y * q_axis.y + q_axis.z * q_axis.z)
        set q_half to q_angle / 2
        set q_sine to math.sin(q_half)
        set q_cosine to math.cos(q_half)
        give back {
            w: q_cosine,
            x: (q_axis.x / q_length) * q_sine,
            y: (q_axis.y / q_length) * q_sine,
            z: (q_axis.z / q_length) * q_sine
        }
    end

    to rotate(vector, rotation)
        set q_v to _q_vector(vector)
        set q_q to normalize(rotation)
        set q_tx to 2 * (q_q.y * q_v.z - q_q.z * q_v.y)
        set q_ty to 2 * (q_q.z * q_v.x - q_q.x * q_v.z)
        set q_tz to 2 * (q_q.x * q_v.y - q_q.y * q_v.x)
        give back {
            x: q_v.x + q_q.w * q_tx + (q_q.y * q_tz - q_q.z * q_ty),
            y: q_v.y + q_q.w * q_ty + (q_q.z * q_tx - q_q.x * q_tz),
            z: q_v.z + q_q.w * q_tz + (q_q.x * q_ty - q_q.y * q_tx)
        }
    end

    to same(left, right)
        set q_a to _q_quaternion(left)
        set q_b to _q_quaternion(right)
        if q_a.w is not q_b.w then
            give back no
        end
        if q_a.x is not q_b.x then
            give back no
        end
        if q_a.y is not q_b.y then
            give back no
        end
        if q_a.z is not q_b.z then
            give back no
        end
        give back yes
    end

    to close(left, right, tolerance)
        set q_a to _q_quaternion(left)
        set q_b to _q_quaternion(right)
        set q_tolerance to _q_number(tolerance)
        if q_tolerance < 0 then
            give back _q_fail()
        end
        if math.abs(q_a.w - q_b.w) > q_tolerance then
            give back no
        end
        if math.abs(q_a.x - q_b.x) > q_tolerance then
            give back no
        end
        if math.abs(q_a.y - q_b.y) > q_tolerance then
            give back no
        end
        if math.abs(q_a.z - q_b.z) > q_tolerance then
            give back no
        end
        give back yes
    end

    export all
end
