// cli_shell_words - pure Redblue shell word parsing.
//
// The package exposes a small, predictable surface:
//
//   split_command(command)  parse a command line into words
//   join_command(words)     render words as a safely quoted command line
//   quote_arg(argument)     quote one argument for a POSIX-style shell
//   unquote_arg(argument)   remove shell quoting from one argument
//
// Parsing follows the POSIX shell word rules that matter for command lines:
// whitespace separates words, single quotes preserve everything literally,
// double quotes preserve text while allowing a small set of escapes, and a
// backslash outside quotes escapes the next character. The functions never
// expand variables, globs, or command substitutions; they only tokenize text.
module cli_shell_words
    constant VERSION to "0.1.0"
    constant WHITESPACE to " \t\n\r"
    constant SAFE_CHARS to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-"

    to _csw_fail(reason)
        assert(no, "cli_shell_words: " + reason)
        give back nothing
    end

    to _csw_require_text(value, label)
        if not is_text(value) then
            _csw_fail(label + " must be text")
        end
        give back value
    end

    to _csw_require_words(words)
        if not is_list(words) then
            _csw_fail("words must be a list")
        end
        give back words
    end

    to _csw_is_space(character)
        if character is not "" and text.index_of(WHITESPACE, character) is not nothing then
            give back yes
        end
        give back no
    end

    to _csw_is_safe_character(character)
        if character is not "" and text.index_of(SAFE_CHARS, character) is not nothing then
            give back yes
        end
        give back no
    end

    to _csw_is_double_escape(character)
        if character is "\"" or character is "\\" or character is "$" or character is "`" then
            give back yes
        end
        give back no
    end

    to _csw_needs_quoting(argument)
        if argument is "" then
            give back yes
        end
        set csw_nq_index to 0
        while csw_nq_index < length(argument)
            set csw_nq_character to text.slice(argument, csw_nq_index, 1)
            if not _csw_is_safe_character(csw_nq_character) then
                give back yes
            end
            set csw_nq_index to csw_nq_index + 1
        end
        give back no
    end

    to split_command(command)
        set csw_sc_command to _csw_require_text(command, "command")
        set csw_sc_total to length(csw_sc_command)
        set csw_sc_index to 0
        set csw_sc_words to []
        set csw_sc_current to ""
        set csw_sc_started to no
        set csw_sc_state to "plain"

        while csw_sc_index < csw_sc_total
            set csw_sc_character to text.slice(csw_sc_command, csw_sc_index, 1)

            if csw_sc_state is "single" then
                if csw_sc_character is "'" then
                    set csw_sc_state to "plain"
                else
                    set csw_sc_current to csw_sc_current + csw_sc_character
                end
                set csw_sc_index to csw_sc_index + 1
            else
                if csw_sc_state is "double" then
                    if csw_sc_character is "\"" then
                        set csw_sc_state to "plain"
                        set csw_sc_index to csw_sc_index + 1
                    else
                        if csw_sc_character is "\\" then
                            if csw_sc_index + 1 >= csw_sc_total then
                                _csw_fail("dangling backslash in double quotes")
                            end
                            set csw_sc_next to text.slice(csw_sc_command, csw_sc_index + 1, 1)
                            if csw_sc_next is "\n" then
                                set csw_sc_index to csw_sc_index + 2
                            else
                                if _csw_is_double_escape(csw_sc_next) then
                                    set csw_sc_current to csw_sc_current + csw_sc_next
                                    set csw_sc_index to csw_sc_index + 2
                                else
                                    set csw_sc_current to csw_sc_current + "\\"
                                    set csw_sc_index to csw_sc_index + 1
                                end
                            end
                        else
                            set csw_sc_current to csw_sc_current + csw_sc_character
                            set csw_sc_index to csw_sc_index + 1
                        end
                    end
                else
                    if _csw_is_space(csw_sc_character) then
                        if csw_sc_started then
                            set csw_sc_words to push(csw_sc_words, csw_sc_current)
                            set csw_sc_current to ""
                            set csw_sc_started to no
                        end
                        set csw_sc_index to csw_sc_index + 1
                    else
                        if csw_sc_character is "'" then
                            set csw_sc_state to "single"
                            set csw_sc_started to yes
                            set csw_sc_index to csw_sc_index + 1
                        else
                            if csw_sc_character is "\"" then
                                set csw_sc_state to "double"
                                set csw_sc_started to yes
                                set csw_sc_index to csw_sc_index + 1
                            else
                                if csw_sc_character is "\\" then
                                    if csw_sc_index + 1 >= csw_sc_total then
                                        _csw_fail("dangling backslash at end of command")
                                    end
                                    set csw_sc_next to text.slice(csw_sc_command, csw_sc_index + 1, 1)
                                    if csw_sc_next is "\n" then
                                        set csw_sc_index to csw_sc_index + 2
                                    else
                                        set csw_sc_current to csw_sc_current + csw_sc_next
                                        set csw_sc_started to yes
                                        set csw_sc_index to csw_sc_index + 2
                                    end
                                else
                                    set csw_sc_current to csw_sc_current + csw_sc_character
                                    set csw_sc_started to yes
                                    set csw_sc_index to csw_sc_index + 1
                                end
                            end
                        end
                    end
                end
            end
        end

        if csw_sc_state is not "plain" then
            _csw_fail("unterminated quote in command")
        end
        if csw_sc_started then
            set csw_sc_words to push(csw_sc_words, csw_sc_current)
        end
        give back csw_sc_words
    end

    to quote_arg(argument)
        set csw_qa_argument to _csw_require_text(argument, "argument")
        if not _csw_needs_quoting(csw_qa_argument) then
            give back csw_qa_argument
        end
        set csw_qa_quoted to "'"
        set csw_qa_index to 0
        while csw_qa_index < length(csw_qa_argument)
            set csw_qa_character to text.slice(csw_qa_argument, csw_qa_index, 1)
            if csw_qa_character is "'" then
                set csw_qa_quoted to csw_qa_quoted + "'\\''"
            else
                set csw_qa_quoted to csw_qa_quoted + csw_qa_character
            end
            set csw_qa_index to csw_qa_index + 1
        end
        set csw_qa_quoted to csw_qa_quoted + "'"
        give back csw_qa_quoted
    end

    to join_command(words)
        set csw_jc_words to _csw_require_words(words)
        set csw_jc_parts to []
        for each csw_jc_word in csw_jc_words
            set csw_jc_parts to push(csw_jc_parts, quote_arg(csw_jc_word))
        end
        give back text.join(csw_jc_parts, " ")
    end

    to unquote_arg(argument)
        set csw_ua_argument to _csw_require_text(argument, "argument")
        set csw_ua_total to length(csw_ua_argument)
        set csw_ua_index to 0
        set csw_ua_result to ""
        set csw_ua_state to "plain"

        while csw_ua_index < csw_ua_total
            set csw_ua_character to text.slice(csw_ua_argument, csw_ua_index, 1)

            if csw_ua_state is "single" then
                if csw_ua_character is "'" then
                    set csw_ua_state to "plain"
                else
                    set csw_ua_result to csw_ua_result + csw_ua_character
                end
                set csw_ua_index to csw_ua_index + 1
            else
                if csw_ua_state is "double" then
                    if csw_ua_character is "\"" then
                        set csw_ua_state to "plain"
                        set csw_ua_index to csw_ua_index + 1
                    else
                        if csw_ua_character is "\\" then
                            if csw_ua_index + 1 >= csw_ua_total then
                                _csw_fail("dangling backslash in double quotes")
                            end
                            set csw_ua_next to text.slice(csw_ua_argument, csw_ua_index + 1, 1)
                            if csw_ua_next is "\n" then
                                set csw_ua_index to csw_ua_index + 2
                            else
                                if _csw_is_double_escape(csw_ua_next) then
                                    set csw_ua_result to csw_ua_result + csw_ua_next
                                    set csw_ua_index to csw_ua_index + 2
                                else
                                    set csw_ua_result to csw_ua_result + "\\"
                                    set csw_ua_index to csw_ua_index + 1
                                end
                            end
                        else
                            set csw_ua_result to csw_ua_result + csw_ua_character
                            set csw_ua_index to csw_ua_index + 1
                        end
                    end
                else
                    if csw_ua_character is "'" then
                        set csw_ua_state to "single"
                        set csw_ua_index to csw_ua_index + 1
                    else
                        if csw_ua_character is "\"" then
                            set csw_ua_state to "double"
                            set csw_ua_index to csw_ua_index + 1
                        else
                            if csw_ua_character is "\\" then
                                if csw_ua_index + 1 >= csw_ua_total then
                                    _csw_fail("dangling backslash at end of argument")
                                end
                                set csw_ua_next to text.slice(csw_ua_argument, csw_ua_index + 1, 1)
                                if csw_ua_next is "\n" then
                                    set csw_ua_index to csw_ua_index + 2
                                else
                                    set csw_ua_result to csw_ua_result + csw_ua_next
                                    set csw_ua_index to csw_ua_index + 2
                                end
                            else
                                set csw_ua_result to csw_ua_result + csw_ua_character
                                set csw_ua_index to csw_ua_index + 1
                            end
                        end
                    end
                end
            end
        end

        if csw_ua_state is not "plain" then
            _csw_fail("unterminated quote in argument")
        end
        give back csw_ua_result
    end
end
