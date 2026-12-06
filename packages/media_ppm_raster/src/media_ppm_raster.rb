module media_ppm_raster
    constant HEX_DIGITS to "0123456789abcdef"
    set _mpr_buffers to []
    set _mpr_next_id to 1
    to _mpr_fail(reason)
        assert(no, "media_ppm_raster: " + reason)
        give back nothing
    end
    to _mpr_is_whole(value)
        if not is_number(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mpr_int(value, label)
        if not is_number(value) then
            _mpr_fail(label + " must be a number")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail(label + " must be a whole number")
        end
        give back value
    end
    to _mpr_positive_int(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value <= 0 then
            _mpr_fail(label + " must be positive")
        end
        give back mpr_value
    end
    to _mpr_nonnegative_int(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value < 0 then
            _mpr_fail(label + " must not be negative")
        end
        give back mpr_value
    end
    to _mpr_channel(value, label)
        if not is_number(value) then
            _mpr_fail(label + " channel must be a number")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail(label + " channel must be a whole number")
        end
        if value < 0 or value > 255 then
            _mpr_fail(label + " channel must be between 0 and 255")
        end
        give back value
    end
    to _mpr_hex_digit(character)
        give back text.index_of(HEX_DIGITS, text.lowercase(character))
    end
    to _mpr_hex_color(value, label)
        set mpr_hex_text to text.trim(value)
        if starts_with(mpr_hex_text, "#") then
            set mpr_hex_text to text.slice(mpr_hex_text, 1, length(mpr_hex_text) - 1)
        else if length(mpr_hex_text) >= 2 and text.lowercase(text.slice(mpr_hex_text, 0, 2)) is "0x" then
            set mpr_hex_text to text.slice(mpr_hex_text, 2, length(mpr_hex_text) - 2)
        end
        if length(mpr_hex_text) is 3 then
            set mpr_red to _mpr_hex_digit(text.slice(mpr_hex_text, 0, 1))
            set mpr_green to _mpr_hex_digit(text.slice(mpr_hex_text, 1, 1))
            set mpr_blue to _mpr_hex_digit(text.slice(mpr_hex_text, 2, 1))
            if mpr_red is nothing or mpr_green is nothing or mpr_blue is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            give back [mpr_red * 17, mpr_green * 17, mpr_blue * 17]
        end
        if length(mpr_hex_text) is 6 then
            set mpr_red_high to _mpr_hex_digit(text.slice(mpr_hex_text, 0, 1))
            set mpr_red_low to _mpr_hex_digit(text.slice(mpr_hex_text, 1, 1))
            set mpr_green_high to _mpr_hex_digit(text.slice(mpr_hex_text, 2, 1))
            set mpr_green_low to _mpr_hex_digit(text.slice(mpr_hex_text, 3, 1))
            set mpr_blue_high to _mpr_hex_digit(text.slice(mpr_hex_text, 4, 1))
            set mpr_blue_low to _mpr_hex_digit(text.slice(mpr_hex_text, 5, 1))
            if mpr_red_high is nothing or mpr_red_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            if mpr_green_high is nothing or mpr_green_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            if mpr_blue_high is nothing or mpr_blue_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            give back [mpr_red_high * 16 + mpr_red_low, mpr_green_high * 16 + mpr_green_low, mpr_blue_high * 16 + mpr_blue_low]
        end
        _mpr_fail(label + " hex color must have 3 or 6 hexadecimal digits")
        give back [0, 0, 0]
    end
    to _mpr_color(value, label)
        if is_number(value) then
            set mpr_gray to _mpr_channel(value, label)
            give back [mpr_gray, mpr_gray, mpr_gray]
        end
        if is_text(value) then
            give back _mpr_hex_color(value, label)
        end
        if is_list(value) then
            if length(value) is 1 then
                set mpr_gray to _mpr_channel(value[0], label)
                give back [mpr_gray, mpr_gray, mpr_gray]
            end
            if length(value) is 3 or length(value) is 4 then
                give back [_mpr_channel(value[0], label), _mpr_channel(value[1], label), _mpr_channel(value[2], label)]
            end
            _mpr_fail(label + " must be an RGB color with 3 channels")
        end
        if is_record(value) then
            if "r" is in keys(value) and "g" is in keys(value) and "b" is in keys(value) then
                give back [_mpr_channel(value.r, label), _mpr_channel(value.g, label), _mpr_channel(value.b, label)]
            end
            if "red" is in keys(value) and "green" is in keys(value) and "blue" is in keys(value) then
                give back [_mpr_channel(value.red, label), _mpr_channel(value.green, label), _mpr_channel(value.blue, label)]
            end
            _mpr_fail(label + " record needs r/g/b or red/green/blue fields")
        end
        _mpr_fail(label + " must be a number, an RGB list, an RGB record, or hex text")
        give back [0, 0, 0]
    end
    to _mpr_find(buffer)
        if not is_record(buffer) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not ("id" is in keys(buffer)) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        for each item in _mpr_buffers
            if item.id is buffer.id then
                give back item
            end
        end
        _mpr_fail("unknown buffer")
        give back nothing
    end
    to _mpr_save(buffer)
        set mpr_kept to []
        set mpr_replaced to no
        for each item in _mpr_buffers
            if item.id is buffer.id then
                append("mpr_kept", buffer)
                set mpr_replaced to yes
            else
                append("mpr_kept", item)
            end
        end
        if mpr_replaced is no then
            append("mpr_kept", buffer)
        end
        set _mpr_buffers to mpr_kept
        give back buffer
    end
    to _mpr_inside(buffer, x, y)
        if x < 0 or y < 0 then
            give back no
        end
        if x >= buffer.width or y >= buffer.height then
            give back no
        end
        give back yes
    end
    to _mpr_plot(buffer, x, y, color)
        set mpr_buffer to _mpr_find(buffer)
        if not _mpr_inside(mpr_buffer, x, y) then
            give back mpr_buffer
        end
        set mpr_base to (y * mpr_buffer.width + x) * 3
        set mpr_buffer.pixels to chain(take(mpr_buffer.pixels, mpr_base), color, skip(mpr_buffer.pixels, mpr_base + 3))
        give back _mpr_save(mpr_buffer)
    end
    to _mpr_plot_many(buffer, indexes, color)
        set mpr_buffer to _mpr_find(buffer)
        if length(indexes) is 0 then
            give back mpr_buffer
        end
        set mpr_targets to sort(indexes)
        set mpr_target_count to length(mpr_targets)
        set mpr_pixels to mpr_buffer.pixels
        set mpr_pixel_count to length(mpr_pixels)
        set mpr_block_start to mpr_targets[0] - mpr_targets[0] % mpr_buffer.width
        set mpr_block_end to mpr_targets[mpr_target_count - 1] - mpr_targets[mpr_target_count - 1] % mpr_buffer.width + mpr_buffer.width
        set mpr_out to take(mpr_pixels, mpr_block_start * 3)
        set mpr_target to 0
        set mpr_row to math.floor(mpr_block_start / mpr_buffer.width)
        set mpr_last_row to math.floor((mpr_block_end - 1) / mpr_buffer.width)
        while mpr_row <= mpr_last_row
            set mpr_col to 0
            while mpr_col < mpr_buffer.width
                set mpr_pixel to mpr_row * mpr_buffer.width + mpr_col
                set mpr_hit to no
                if mpr_target < mpr_target_count then
                    if mpr_targets[mpr_target] is mpr_pixel then
                        set mpr_hit to yes
                    end
                end
                if mpr_hit is yes then
                    append("mpr_out", color[0])
                    append("mpr_out", color[1])
                    append("mpr_out", color[2])
                    while mpr_target < mpr_target_count
                        if mpr_targets[mpr_target] <= mpr_pixel then
                            set mpr_target to mpr_target + 1
                        else
                            break
                        end
                    end
                else
                    set mpr_base to mpr_pixel * 3
                    append("mpr_out", mpr_pixels[mpr_base])
                    append("mpr_out", mpr_pixels[mpr_base + 1])
                    append("mpr_out", mpr_pixels[mpr_base + 2])
                end
                set mpr_col to mpr_col + 1
            end
            set mpr_row to mpr_row + 1
        end
        set mpr_after to mpr_block_end * 3
        if mpr_after < mpr_pixel_count then
            set mpr_out to chain(mpr_out, skip(mpr_pixels, mpr_after))
        end
        set mpr_buffer.pixels to mpr_out
        give back _mpr_save(mpr_buffer)
    end
    to _mpr_plot_colors(buffer, updates)
        set mpr_buffer to _mpr_find(buffer)
        if length(updates) is 0 then
            give back mpr_buffer
        end
        set mpr_ordered to sort(updates, "index")
        set mpr_update_count to length(mpr_ordered)
        set mpr_pixels to mpr_buffer.pixels
        set mpr_pixel_count to math.floor(length(mpr_pixels) / 3)
        set mpr_out to []
        set mpr_target to 0
        set mpr_pixel to 0
        while mpr_pixel < mpr_pixel_count
            set mpr_hit to no
            set mpr_hit_color to [0, 0, 0]
            while mpr_target < mpr_update_count
                if mpr_ordered[mpr_target].index > mpr_pixel then
                    break
                end
                if mpr_ordered[mpr_target].index is mpr_pixel then
                    set mpr_hit to yes
                    set mpr_hit_color to mpr_ordered[mpr_target].color
                end
                set mpr_target to mpr_target + 1
            end
            if mpr_hit is yes then
                append("mpr_out", mpr_hit_color[0])
                append("mpr_out", mpr_hit_color[1])
                append("mpr_out", mpr_hit_color[2])
            else
                set mpr_base to mpr_pixel * 3
                append("mpr_out", mpr_pixels[mpr_base])
                append("mpr_out", mpr_pixels[mpr_base + 1])
                append("mpr_out", mpr_pixels[mpr_base + 2])
            end
            set mpr_pixel to mpr_pixel + 1
        end
        set mpr_buffer.pixels to mpr_out
        give back _mpr_save(mpr_buffer)
    end
    to _mpr_pixel_entry(entry)
        if is_list(entry) then
            if length(entry) >= 3 then
                give back {x: entry[0], y: entry[1], color: entry[2]}
            end
            _mpr_fail("pixel entry list must be [x, y, color]")
        end
        if is_record(entry) then
            if "x" is in keys(entry) and "y" is in keys(entry) and "color" is in keys(entry) then
                give back {x: entry.x, y: entry.y, color: entry.color}
            end
            _mpr_fail("pixel entry record needs x, y, and color fields")
        end
        _mpr_fail("pixel entry must be [x, y, color] or a record with x, y, and color")
        give back {x: 0, y: 0, color: [0, 0, 0]}
    end
    to new_buffer(width, height, background)
        set mpr_width to _mpr_positive_int(width, "buffer width")
        set mpr_height to _mpr_positive_int(height, "buffer height")
        set mpr_fill to [0, 0, 0]
        if background is not nothing then
            set mpr_fill to _mpr_color(background, "background color")
        end
        set mpr_pixels to []
        set mpr_row to 0
        while mpr_row < mpr_height
            set mpr_col to 0
            while mpr_col < mpr_width
                append("mpr_pixels", mpr_fill[0])
                append("mpr_pixels", mpr_fill[1])
                append("mpr_pixels", mpr_fill[2])
                set mpr_col to mpr_col + 1
            end
            set mpr_row to mpr_row + 1
        end
        set mpr_buffer to {id: _mpr_next_id, width: mpr_width, height: mpr_height, pixels: mpr_pixels, background: mpr_fill}
        set _mpr_next_id to _mpr_next_id + 1
        append("_mpr_buffers", mpr_buffer)
        give back mpr_buffer
    end
    to set_pixel(buffer, x, y, color)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_x to _mpr_int(x, "pixel x")
        set mpr_y to _mpr_int(y, "pixel y")
        set mpr_color_value to _mpr_color(color, "pixel color")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        give back _mpr_plot(mpr_buffer, mpr_x, mpr_y, mpr_color_value)
    end
    to set_pixels(buffer, entries)
        set mpr_buffer to _mpr_find(buffer)
        if not is_list(entries) then
            _mpr_fail("pixels must be a list of [x, y, color] entries")
        end
        set mpr_updates to []
        for each mpr_entry in entries
            set mpr_parsed to _mpr_pixel_entry(mpr_entry)
            set mpr_x to _mpr_int(mpr_parsed.x, "pixel x")
            set mpr_y to _mpr_int(mpr_parsed.y, "pixel y")
            set mpr_color_value to _mpr_color(mpr_parsed.color, "pixel color")
            if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
                _mpr_fail("pixel coordinate is outside the buffer")
            end
            append("mpr_updates", {index: mpr_y * mpr_buffer.width + mpr_x, color: mpr_color_value})
        end
        give back _mpr_plot_colors(mpr_buffer, mpr_updates)
    end
    to fill_rect(buffer, x, y, width, height, color)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_x to _mpr_int(x, "rect x")
        set mpr_y to _mpr_int(y, "rect y")
        set mpr_width to _mpr_nonnegative_int(width, "rect width")
        set mpr_height to _mpr_nonnegative_int(height, "rect height")
        set mpr_color_value to _mpr_color(color, "fill color")
        if mpr_width is 0 or mpr_height is 0 then
            give back mpr_buffer
        end
        set mpr_left to mpr_x
        if mpr_left < 0 then
            set mpr_left to 0
        end
        set mpr_top to mpr_y
        if mpr_top < 0 then
            set mpr_top to 0
        end
        set mpr_right to mpr_x + mpr_width
        if mpr_right > mpr_buffer.width then
            set mpr_right to mpr_buffer.width
        end
        set mpr_bottom to mpr_y + mpr_height
        if mpr_bottom > mpr_buffer.height then
            set mpr_bottom to mpr_buffer.height
        end
        if mpr_left >= mpr_right or mpr_top >= mpr_bottom then
            give back mpr_buffer
        end
        set mpr_out to []
        set mpr_row to 0
        while mpr_row < mpr_buffer.height
            set mpr_col to 0
            while mpr_col < mpr_buffer.width
                if mpr_col >= mpr_left and mpr_col < mpr_right and mpr_row >= mpr_top and mpr_row < mpr_bottom then
                    append("mpr_out", mpr_color_value[0])
                    append("mpr_out", mpr_color_value[1])
                    append("mpr_out", mpr_color_value[2])
                else
                    set mpr_base to (mpr_row * mpr_buffer.width + mpr_col) * 3
                    append("mpr_out", mpr_buffer.pixels[mpr_base])
                    append("mpr_out", mpr_buffer.pixels[mpr_base + 1])
                    append("mpr_out", mpr_buffer.pixels[mpr_base + 2])
                end
                set mpr_col to mpr_col + 1
            end
            set mpr_row to mpr_row + 1
        end
        set mpr_buffer.pixels to mpr_out
        give back _mpr_save(mpr_buffer)
    end
    to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        if x_major is yes then
            set mpr_px to x0 + sx * step
            set mpr_py to y0
            if dx > 0 then
                set mpr_py to y0 + sy * math.floor((2 * dy * step + dx - 1) / (2 * dx))
            end
            give back {x: mpr_px, y: mpr_py}
        end
        set mpr_py to y0 + sy * step
        set mpr_px to x0
        if dy > 0 then
            set mpr_px to x0 + sx * math.floor((2 * dx * step + dy - 1) / (2 * dy))
        end
        give back {x: mpr_px, y: mpr_py}
    end
    to _mpr_clip_edge(p, q, low, high)
        if p is 0 then
            if q < 0 then
                give back {hit: no, low: low, high: high}
            end
            give back {hit: yes, low: low, high: high}
        end
        set mpr_ratio to q / p
        if p < 0 then
            if mpr_ratio > high then
                give back {hit: no, low: low, high: high}
            end
            if mpr_ratio > low then
                set low to mpr_ratio
            end
        else
            if mpr_ratio < low then
                give back {hit: no, low: low, high: high}
            end
            if mpr_ratio < high then
                set high to mpr_ratio
            end
        end
        give back {hit: yes, low: low, high: high}
    end
    to _mpr_clip_steps(x0, y0, x1, y1, steps, width, height)
        set mpr_low to 0
        set mpr_high to steps
        set mpr_dx to x1 - x0
        set mpr_dy to y1 - y0
        set mpr_edges to [[-mpr_dx, x0 + 1], [mpr_dx, width - x0], [-mpr_dy, y0 + 1], [mpr_dy, height - y0]]
        for each mpr_edge in mpr_edges
            set mpr_clip to _mpr_clip_edge(mpr_edge[0], mpr_edge[1], mpr_low, mpr_high)
            if mpr_clip.hit is no then
                give back {hit: no, low: mpr_low, high: mpr_high}
            end
            set mpr_low to mpr_clip.low
            set mpr_high to mpr_clip.high
        end
        give back {hit: yes, low: mpr_low, high: mpr_high}
    end
    to draw_line(buffer, x0, y0, x1, y1, color)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_start_x to _mpr_int(x0, "line x0")
        set mpr_start_y to _mpr_int(y0, "line y0")
        set mpr_end_x to _mpr_int(x1, "line x1")
        set mpr_end_y to _mpr_int(y1, "line y1")
        set mpr_color_value to _mpr_color(color, "line color")
        set mpr_dx to math.abs(mpr_end_x - mpr_start_x)
        set mpr_dy to math.abs(mpr_end_y - mpr_start_y)
        set mpr_step_x to 1
        if mpr_start_x > mpr_end_x then
            set mpr_step_x to -1
        end
        set mpr_step_y to 1
        if mpr_start_y > mpr_end_y then
            set mpr_step_y to -1
        end
        set mpr_steps to mpr_dx
        if mpr_dy > mpr_steps then
            set mpr_steps to mpr_dy
        end
        set mpr_x_major to no
        if mpr_dx >= mpr_dy then
            set mpr_x_major to yes
        end
        set mpr_low to 0
        set mpr_high to mpr_steps
        set mpr_first to -1
        while mpr_low <= mpr_high
            set mpr_mid to math.floor((mpr_low + mpr_high) / 2)
            set mpr_point to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_mid)
            if _mpr_inside(mpr_buffer, mpr_point.x, mpr_point.y) then
                set mpr_first to mpr_mid
                set mpr_high to mpr_mid - 1
            else
                set mpr_low to mpr_mid + 1
            end
        end
        if mpr_first < 0 then
            give back mpr_buffer
        end
        set mpr_low to mpr_first
        set mpr_high to mpr_steps
        set mpr_last to mpr_first
        while mpr_low <= mpr_high
            set mpr_mid to math.floor((mpr_low + mpr_high) / 2)
            set mpr_point to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_mid)
            if _mpr_inside(mpr_buffer, mpr_point.x, mpr_point.y) then
                set mpr_last to mpr_mid
                set mpr_low to mpr_mid + 1
            else
                set mpr_high to mpr_mid - 1
            end
        end
        set mpr_points to []
        set mpr_step to mpr_first
        while mpr_step <= mpr_last
            set mpr_point to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_step)
            append("mpr_points", mpr_point.y * mpr_buffer.width + mpr_point.x)
            set mpr_step to mpr_step + 1
        end
        give back _mpr_plot_many(mpr_buffer, mpr_points, mpr_color_value)
    end
    to get_pixel(buffer, x, y)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_x to _mpr_int(x, "pixel x")
        set mpr_y to _mpr_int(y, "pixel y")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        set mpr_base to (mpr_y * mpr_buffer.width + mpr_x) * 3
        give back {r: mpr_buffer.pixels[mpr_base], g: mpr_buffer.pixels[mpr_base + 1], b: mpr_buffer.pixels[mpr_base + 2]}
    end
    to buffer_width(buffer)
        give back _mpr_find(buffer).width
    end
    to buffer_height(buffer)
        give back _mpr_find(buffer).height
    end
    to to_ppm(buffer)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_lines to []
        append("mpr_lines", "P3")
        append("mpr_lines", to_text(mpr_buffer.width) + " " + to_text(mpr_buffer.height))
        append("mpr_lines", "255")
        set mpr_y to 0
        while mpr_y < mpr_buffer.height
            set mpr_row_parts to []
            set mpr_x to 0
            while mpr_x < mpr_buffer.width
                set mpr_base to (mpr_y * mpr_buffer.width + mpr_x) * 3
                set mpr_pixel_text to to_text(mpr_buffer.pixels[mpr_base]) + " " + to_text(mpr_buffer.pixels[mpr_base + 1]) + " " + to_text(mpr_buffer.pixels[mpr_base + 2])
                append("mpr_row_parts", mpr_pixel_text)
                set mpr_x to mpr_x + 1
            end
            append("mpr_lines", join(mpr_row_parts, " "))
            set mpr_y to mpr_y + 1
        end
        give back join(mpr_lines, "\n") + "\n"
    end
    to delete_buffer(buffer)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_kept to []
        for each item in _mpr_buffers
            if item.id is not mpr_buffer.id then
                append("mpr_kept", item)
            end
        end
        set _mpr_buffers to mpr_kept
        give back nothing
    end
    to clear_buffers()
        set _mpr_buffers to []
        give back nothing
    end
    export new_buffer, set_pixel, fill_rect, draw_line, to_ppm, get_pixel, buffer_width, buffer_height, delete_buffer, clear_buffers
end
