module sys_semver
    to ss_fail(reason)
        set ss_fail_ignored to to_number("sys_semver: " + reason)
        give back ss_fail_ignored
    end

    to ss_is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end

    to ss_is_identifier_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-", character) is nothing then
            give back no
        end
        give back yes
    end

    to ss_is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set ss_digits_index to 0
        while ss_digits_index < length(value)
            if not ss_is_digit(text.slice(value, ss_digits_index, 1)) then
                give back no
            end
            set ss_digits_index to ss_digits_index + 1
        end
        give back yes
    end

    to ss_require_text(value, label)
        if not is_text(value) then
            ss_fail(label + " must be text")
        end
        give back value
    end

    to ss_require_whole(value, label)
        if not is_number(value) then
            ss_fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            ss_fail(label + " must be a whole number")
        end
        if value < 0 then
            ss_fail(label + " must not be negative")
        end
        give back value
    end

    to ss_parse_numeric_component(value, label)
        if not ss_is_all_digits(value) then
            ss_fail(label + " must be a non-negative integer")
        end
        if length(value) > 1 then
            if text.slice(value, 0, 1) is "0" then
                ss_fail(label + " must not have leading zeros")
            end
        end
        give back to_number(value)
    end

    to ss_validate_identifier(value, label)
        set ss_identifier_index to 0
        while ss_identifier_index < length(value)
            if not ss_is_identifier_character(text.slice(value, ss_identifier_index, 1)) then
                ss_fail(label + " must contain only ASCII letters, digits, or hyphens")
            end
            set ss_identifier_index to ss_identifier_index + 1
        end
        give back value
    end

    to ss_parse_prerelease(value)
        set ss_prerelease_parts to text.split(value, ".")
        set ss_prerelease_texts to []
        set ss_prerelease_values to []
        for each ss_prerelease_part in ss_prerelease_parts
            if ss_prerelease_part is "" then
                ss_fail("prerelease identifiers must not be empty")
            end
            ss_validate_identifier(ss_prerelease_part, "prerelease identifier")
            if ss_is_all_digits(ss_prerelease_part) then
                if length(ss_prerelease_part) > 1 then
                    if text.slice(ss_prerelease_part, 0, 1) is "0" then
                        ss_fail("numeric prerelease identifiers must not have leading zeros")
                    end
                end
                set ss_prerelease_texts to push(ss_prerelease_texts, ss_prerelease_part)
                set ss_prerelease_values to push(ss_prerelease_values, to_number(ss_prerelease_part))
            else
                set ss_prerelease_texts to push(ss_prerelease_texts, ss_prerelease_part)
                set ss_prerelease_values to push(ss_prerelease_values, ss_prerelease_part)
            end
        end
        give back {texts: ss_prerelease_texts, values: ss_prerelease_values}
    end

    to ss_parse_build(value)
        set ss_build_parts to text.split(value, ".")
        set ss_build_texts to []
        for each ss_build_part in ss_build_parts
            if ss_build_part is "" then
                ss_fail("build identifiers must not be empty")
            end
            ss_validate_identifier(ss_build_part, "build identifier")
            set ss_build_texts to push(ss_build_texts, ss_build_part)
        end
        give back ss_build_texts
    end

    to ss_core_text(version)
        set ss_core_result to to_text(version.major) + "." + to_text(version.minor) + "." + to_text(version.patch)
        if version.prerelease_text is not "" then
            set ss_core_result to ss_core_result + "-" + version.prerelease_text
        end
        if version.build_text is not "" then
            set ss_core_result to ss_core_result + "+" + version.build_text
        end
        give back ss_core_result
    end

    to ss_parse_text(version)
        set ss_parse_source to ss_require_text(version, "version")
        set ss_parse_work to text.trim(ss_parse_source)
        while starts_with(ss_parse_work, "=")
            set ss_parse_work to text.trim(text.slice(ss_parse_work, 1, length(ss_parse_work) - 1))
        end
        if starts_with(ss_parse_work, "v") or starts_with(ss_parse_work, "V") then
            set ss_parse_work to text.trim(text.slice(ss_parse_work, 1, length(ss_parse_work) - 1))
        end
        while starts_with(ss_parse_work, "=")
            set ss_parse_work to text.trim(text.slice(ss_parse_work, 1, length(ss_parse_work) - 1))
        end
        if length(ss_parse_work) is 0 then
            ss_fail("version must not be empty")
        end
        set ss_parse_core_and_prerelease to ss_parse_work
        set ss_parse_build_text to ""
        set ss_parse_plus to text.index_of(ss_parse_work, "+")
        if ss_parse_plus is not nothing then
            set ss_parse_build_text to text.slice(ss_parse_work, ss_parse_plus + 1, length(ss_parse_work) - ss_parse_plus - 1)
            set ss_parse_core_and_prerelease to text.slice(ss_parse_work, 0, ss_parse_plus)
            if ss_parse_build_text is "" then
                ss_fail("build metadata must not be empty")
            end
        end
        set ss_parse_core_text to ss_parse_core_and_prerelease
        set ss_parse_prerelease_text to ""
        set ss_parse_dash to text.index_of(ss_parse_core_and_prerelease, "-")
        if ss_parse_dash is not nothing then
            set ss_parse_core_text to text.slice(ss_parse_core_and_prerelease, 0, ss_parse_dash)
            set ss_parse_prerelease_text to text.slice(ss_parse_core_and_prerelease, ss_parse_dash + 1, length(ss_parse_core_and_prerelease) - ss_parse_dash - 1)
            if ss_parse_prerelease_text is "" then
                ss_fail("prerelease identifiers must not be empty")
            end
        end
        set ss_parse_core_parts to text.split(ss_parse_core_text, ".")
        if length(ss_parse_core_parts) is not 3 then
            ss_fail("version must have major, minor, and patch components")
        end
        set ss_parse_major to ss_parse_numeric_component(ss_parse_core_parts[0], "major version")
        set ss_parse_minor to ss_parse_numeric_component(ss_parse_core_parts[1], "minor version")
        set ss_parse_patch to ss_parse_numeric_component(ss_parse_core_parts[2], "patch version")
        set ss_parse_prerelease_texts to []
        set ss_parse_prerelease_values to []
        if ss_parse_prerelease_text is not "" then
            set ss_parse_prerelease_info to ss_parse_prerelease(ss_parse_prerelease_text)
            set ss_parse_prerelease_texts to ss_parse_prerelease_info.texts
            set ss_parse_prerelease_values to ss_parse_prerelease_info.values
        end
        set ss_parse_build_texts to []
        if ss_parse_build_text is not "" then
            set ss_parse_build_texts to ss_parse_build(ss_parse_build_text)
        end
        set ss_parse_canonical to to_text(ss_parse_major) + "." + to_text(ss_parse_minor) + "." + to_text(ss_parse_patch)
        if ss_parse_prerelease_text is not "" then
            set ss_parse_canonical to ss_parse_canonical + "-" + ss_parse_prerelease_text
        end
        if ss_parse_build_text is not "" then
            set ss_parse_canonical to ss_parse_canonical + "+" + ss_parse_build_text
        end
        give back {
            major: ss_parse_major,
            minor: ss_parse_minor,
            patch: ss_parse_patch,
            prerelease: ss_parse_prerelease_texts,
            prerelease_ids: ss_parse_prerelease_values,
            prerelease_text: ss_parse_prerelease_text,
            build: ss_parse_build_texts,
            build_text: ss_parse_build_text,
            original: ss_parse_source,
            text: ss_parse_canonical,
            version: ss_parse_canonical
        }
    end

    to ss_record_to_version(value)
        if not ("major" is in keys(value)) then
            ss_fail("version record must have a major field")
        end
        if not ("minor" is in keys(value)) then
            ss_fail("version record must have a minor field")
        end
        if not ("patch" is in keys(value)) then
            ss_fail("version record must have a patch field")
        end
        set ss_record_major to ss_require_whole(value.major, "version major")
        set ss_record_minor to ss_require_whole(value.minor, "version minor")
        set ss_record_patch to ss_require_whole(value.patch, "version patch")
        set ss_record_prerelease to ""
        if "prerelease_text" is in keys(value) then
            if value.prerelease_text is not nothing and value.prerelease_text is not "" then
                set ss_record_prerelease to ss_require_text(value.prerelease_text, "version prerelease_text")
            end
        else if "prerelease" is in keys(value) then
            if is_text(value.prerelease) then
                set ss_record_prerelease to value.prerelease
            else if is_list(value.prerelease) then
                set ss_record_prerelease_parts to []
                for each ss_record_prerelease_item in value.prerelease
                    set ss_record_prerelease_parts to push(ss_record_prerelease_parts, to_text(ss_record_prerelease_item))
                end
                set ss_record_prerelease to text.join(ss_record_prerelease_parts, ".")
            end
        end
        set ss_record_build to ""
        if "build_text" is in keys(value) then
            if value.build_text is not nothing and value.build_text is not "" then
                set ss_record_build to ss_require_text(value.build_text, "version build_text")
            end
        else if "build" is in keys(value) then
            if is_text(value.build) then
                set ss_record_build to value.build
            else if is_list(value.build) then
                set ss_record_build_parts to []
                for each ss_record_build_item in value.build
                    set ss_record_build_parts to push(ss_record_build_parts, to_text(ss_record_build_item))
                end
                set ss_record_build to text.join(ss_record_build_parts, ".")
            end
        end
        set ss_record_text to to_text(ss_record_major) + "." + to_text(ss_record_minor) + "." + to_text(ss_record_patch)
        if ss_record_prerelease is not "" then
            set ss_record_text to ss_record_text + "-" + ss_record_prerelease
        end
        if ss_record_build is not "" then
            set ss_record_text to ss_record_text + "+" + ss_record_build
        end
        give back ss_parse_text(ss_record_text)
    end

    to ss_as_version(value)
        if is_record(value) then
            give back ss_record_to_version(value)
        end
        give back ss_parse_text(value)
    end

    to ss_compare_numbers(left, right)
        if left < right then
            give back -1
        end
        if left > right then
            give back 1
        end
        give back 0
    end

    to ss_character_rank(character)
        set ss_character_result to text.index_of("-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", character)
        if ss_character_result is nothing then
            give back -1
        end
        give back ss_character_result
    end

    to ss_compare_text(left, right)
        set ss_compare_text_index to 0
        set ss_compare_text_limit to length(left)
        if length(right) < ss_compare_text_limit then
            set ss_compare_text_limit to length(right)
        end
        while ss_compare_text_index < ss_compare_text_limit
            set ss_compare_text_left to ss_character_rank(text.slice(left, ss_compare_text_index, 1))
            set ss_compare_text_right to ss_character_rank(text.slice(right, ss_compare_text_index, 1))
            if ss_compare_text_left < ss_compare_text_right then
                give back -1
            end
            if ss_compare_text_left > ss_compare_text_right then
                give back 1
            end
            set ss_compare_text_index to ss_compare_text_index + 1
        end
        give back ss_compare_numbers(length(left), length(right))
    end

    to ss_compare_prerelease(left, right)
        set ss_compare_prerelease_limit to length(left)
        if length(right) < ss_compare_prerelease_limit then
            set ss_compare_prerelease_limit to length(right)
        end
        set ss_compare_prerelease_index to 0
        while ss_compare_prerelease_index < ss_compare_prerelease_limit
            set ss_compare_prerelease_left to left[ss_compare_prerelease_index]
            set ss_compare_prerelease_right to right[ss_compare_prerelease_index]
            set ss_compare_prerelease_left_number to is_number(ss_compare_prerelease_left)
            set ss_compare_prerelease_right_number to is_number(ss_compare_prerelease_right)
            if ss_compare_prerelease_left_number and ss_compare_prerelease_right_number then
                set ss_compare_prerelease_order to ss_compare_numbers(ss_compare_prerelease_left, ss_compare_prerelease_right)
                if ss_compare_prerelease_order is not 0 then
                    give back ss_compare_prerelease_order
                end
            else if ss_compare_prerelease_left_number then
                give back -1
            else if ss_compare_prerelease_right_number then
                give back 1
            else
                set ss_compare_prerelease_order to ss_compare_text(to_text(ss_compare_prerelease_left), to_text(ss_compare_prerelease_right))
                if ss_compare_prerelease_order is not 0 then
                    give back ss_compare_prerelease_order
                end
            end
            set ss_compare_prerelease_index to ss_compare_prerelease_index + 1
        end
        give back ss_compare_numbers(length(left), length(right))
    end

    to compare_semver(first, second)
        set ss_compare_first_version to ss_as_version(first)
        set ss_compare_second_version to ss_as_version(second)
        set ss_compare_core to ss_compare_numbers(ss_compare_first_version.major, ss_compare_second_version.major)
        if ss_compare_core is not 0 then
            give back ss_compare_core
        end
        set ss_compare_core to ss_compare_numbers(ss_compare_first_version.minor, ss_compare_second_version.minor)
        if ss_compare_core is not 0 then
            give back ss_compare_core
        end
        set ss_compare_core to ss_compare_numbers(ss_compare_first_version.patch, ss_compare_second_version.patch)
        if ss_compare_core is not 0 then
            give back ss_compare_core
        end
        set ss_compare_first_has_prerelease to length(ss_compare_first_version.prerelease_ids) > 0
        set ss_compare_second_has_prerelease to length(ss_compare_second_version.prerelease_ids) > 0
        if not ss_compare_first_has_prerelease and not ss_compare_second_has_prerelease then
            give back 0
        end
        if not ss_compare_first_has_prerelease then
            give back 1
        end
        if not ss_compare_second_has_prerelease then
            give back -1
        end
        give back ss_compare_prerelease(ss_compare_first_version.prerelease_ids, ss_compare_second_version.prerelease_ids)
    end

    to is_semver_compatible(required, candidate, mode)
        set ss_compat_mode to ""
        if mode is not nothing then
            if is_text(mode) then
                set ss_compat_mode to text.lowercase(text.trim(mode))
            else
                ss_fail("compatibility mode must be text")
            end
        end
        set ss_compat_base to required
        if is_text(ss_compat_base) then
            set ss_compat_trimmed to text.trim(ss_compat_base)
            if starts_with(ss_compat_trimmed, "^") then
                if ss_compat_mode is "" then
                    set ss_compat_mode to "caret"
                end
                set ss_compat_base to text.trim(text.slice(ss_compat_trimmed, 1, length(ss_compat_trimmed) - 1))
            else if starts_with(ss_compat_trimmed, "~") then
                if ss_compat_mode is "" then
                    set ss_compat_mode to "tilde"
                end
                set ss_compat_base to text.trim(text.slice(ss_compat_trimmed, 1, length(ss_compat_trimmed) - 1))
            else if starts_with(ss_compat_trimmed, "=") then
                if ss_compat_mode is "" then
                    set ss_compat_mode to "exact"
                end
                while starts_with(ss_compat_trimmed, "=")
                    set ss_compat_trimmed to text.trim(text.slice(ss_compat_trimmed, 1, length(ss_compat_trimmed) - 1))
                end
                set ss_compat_base to ss_compat_trimmed
            else if ss_compat_trimmed is "*" or ss_compat_trimmed is "x" or ss_compat_trimmed is "X" then
                set ss_compat_base to ss_compat_trimmed
            end
        end
        if ss_compat_mode is "" then
            set ss_compat_mode to "caret"
        end
        if ss_compat_mode is not "caret" and ss_compat_mode is not "tilde" and ss_compat_mode is not "exact" and ss_compat_mode is not "major" and ss_compat_mode is not "minor" then
            ss_fail("unknown compatibility mode '" + ss_compat_mode + "'")
        end
        if is_text(ss_compat_base) then
            if text.trim(ss_compat_base) is "*" or text.trim(ss_compat_base) is "x" or text.trim(ss_compat_base) is "X" then
                set ss_compat_wildcard to ss_as_version(candidate)
                if ss_compat_wildcard is not nothing then
                    give back yes
                end
            end
        end
        set ss_compat_required to ss_as_version(ss_compat_base)
        set ss_compat_candidate to ss_as_version(candidate)
        set ss_compat_order to compare_semver(ss_compat_required, ss_compat_candidate)
        if ss_compat_mode is "exact" then
            if ss_compat_order is 0 then
                give back yes
            end
            give back no
        end
        if ss_compat_mode is "major" then
            if ss_compat_required.major is ss_compat_candidate.major then
                give back yes
            end
            give back no
        end
        if ss_compat_mode is "minor" then
            if ss_compat_required.major is ss_compat_candidate.major and ss_compat_required.minor is ss_compat_candidate.minor then
                give back yes
            end
            give back no
        end
        if ss_compat_mode is "tilde" then
            if ss_compat_order > 0 then
                give back no
            end
            if ss_compat_required.major is 0 then
                if ss_compat_candidate.major is 0 and ss_compat_candidate.minor is ss_compat_required.minor then
                    give back yes
                end
                give back no
            end
            if ss_compat_candidate.major is ss_compat_required.major and ss_compat_candidate.minor is ss_compat_required.minor then
                give back yes
            end
            give back no
        end
        if ss_compat_mode is "caret" then
            if ss_compat_order > 0 then
                give back no
            end
            if ss_compat_required.major > 0 then
                if ss_compat_candidate.major is ss_compat_required.major then
                    give back yes
                end
                give back no
            end
            if ss_compat_required.minor > 0 then
                if ss_compat_candidate.major is 0 and ss_compat_candidate.minor is ss_compat_required.minor then
                    give back yes
                end
                give back no
            end
            if ss_compat_candidate.major is 0 and ss_compat_candidate.minor is 0 and ss_compat_candidate.patch is ss_compat_required.patch then
                give back yes
            end
            give back no
        end
        ss_fail("unknown compatibility mode '" + ss_compat_mode + "'")
        give back no
    end

    to bump_semver(version, part)
        set ss_bump_version to ss_as_version(version)
        if not is_text(part) then
            ss_fail("bump part must be text")
        end
        set ss_bump_part to text.lowercase(text.trim(part))
        if ss_bump_part is "major" or ss_bump_part is "breaking" or ss_bump_part is "break" then
            give back to_text(ss_bump_version.major + 1) + ".0.0"
        end
        if ss_bump_part is "minor" or ss_bump_part is "feature" or ss_bump_part is "feat" then
            give back to_text(ss_bump_version.major) + "." + to_text(ss_bump_version.minor + 1) + ".0"
        end
        if ss_bump_part is "patch" or ss_bump_part is "fix" or ss_bump_part is "bugfix" then
            give back to_text(ss_bump_version.major) + "." + to_text(ss_bump_version.minor) + "." + to_text(ss_bump_version.patch + 1)
        end
        if ss_bump_part is "release" or ss_bump_part is "none" then
            give back to_text(ss_bump_version.major) + "." + to_text(ss_bump_version.minor) + "." + to_text(ss_bump_version.patch)
        end
        ss_fail("unknown bump part '" + part + "'")
        give back ""
    end

    to parse_semver(version)
        if is_record(version) then
            give back ss_record_to_version(version)
        end
        give back ss_parse_text(version)
    end

    export parse_semver, compare_semver, is_semver_compatible, bump_semver
end
