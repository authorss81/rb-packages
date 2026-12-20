module ai_bm25_rank
    constant DEFAULT_K1 to 1.5
    constant DEFAULT_B to 0.75
    constant SPLIT_PATTERN to "[^\\pL\\pN\\pM]+"
    constant NUMBER_PATTERN to "\\A\\pN+\\z"
    constant CONTENT_CHAR_PATTERN to "\\A[\\pL\\pN]\\z"
    constant ASCII_ALNUM_PATTERN to "[A-Za-z0-9]"
    constant ASCII_LETTER_PATTERN to "[A-Za-z]"
    constant ASCII_DIGITS_PATTERN to "\\A[0-9]+\\z"
    constant BM25_MAX_INPUT_CHARS to 200000
    constant BM25_MAX_TOKEN_CHARS to 4096
    constant BM25_MAX_TOKENS to 20000
    constant BM25_MAX_QUERY_TOKENS to 1024
    constant BM25_MAX_DOCUMENTS to 20000
    constant BM25_MAX_CORPUS_TOKENS to 200000
    constant BM25_MAX_CORPUS_RAW_TOKENS to 200000
    constant BM25_MAX_CORPUS_CHARS to 2000000
    constant BM25_MAX_TOKEN_CACHE_FIELDS to 200000
    constant BM25_MAX_STOPWORDS to 10000
    constant BM25_MAX_K1 to 1000000
    constant BM25_MAX_WORK_CELLS to 4000000
    // Byte-aware comparison budget: string comparisons scan UTF-8 bytes, so
    // long shared-prefix tokens can multiply cell costs by their byte length.
    constant BM25_MAX_COMPARE_CHARS to 64000000
    // Normalization performs a bounded constant amount of host work per input
    // character (trimming, UTF-8 decoding, compatibility folding, lowercasing,
    // mark scanning/reordering, and composition). Charge 4 host operations per
    // raw character so adversarial mark clusters and compatibility folds cannot
    // hide work behind the token caps. The 8,000,000 operation budget admits
    // the documented 2,000,000-character corpus ceiling exactly (4 * 2,000,000)
    // while rejecting superlinear or oversized normalization work early.
    constant BM25_MAX_NORMALIZE_CHARS to 8000000
    constant BM25_NORMALIZE_OPS_PER_CHAR to 4
    // Escaped fallback field names are ASCII hex: at most two characters per
    // input byte plus the injective "x" prefix. Cap per-name and total work.
    constant BM25_MAX_FIELD_NAME_CHARS to 32769
    constant BM25_MAX_ESCAPED_FIELD_CHARS to 8000000
    // 2^52 - 1: largest integer where n + 0.5 and n + 1 are exactly
    // representable as IEEE-754 doubles, keeping smoothed IDF precise.
    constant BM25_MAX_COUNT to 4503599627370495

    set _bm25_fail to to(reason)
        assert(no, "ai_bm25_rank: " + reason)
        // Defense in depth: still raise even if assertions are disabled.
        set bm25_f_impossible to [][0]
        give back bm25_f_impossible
    end

    set _bm25_options to to(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _bm25_fail("options must be a record when provided")
        end
        give back value
    end

    set _bm25_option to to(options, names, fallback)
        set bm25_o_found to no
        set bm25_o_value to nothing
        if is_record(options) then
            set bm25_o_keys to keys(options)
            for each bm25_o_name in names
                if bm25_o_name is in bm25_o_keys then
                    set bm25_o_candidate to collections.field(options, bm25_o_name)
                    if bm25_o_candidate is nothing then
                        _bm25_fail(bm25_o_name + " must not be nothing")
                    end
                    if bm25_o_found is no then
                        set bm25_o_value to bm25_o_candidate
                        set bm25_o_found to yes
                    end
                end
            end
        end
        if bm25_o_found then
            give back bm25_o_value
        end
        give back fallback
    end

    set _bm25_guard_chars to to(value, label)
        if length(value) > BM25_MAX_INPUT_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
        end
        // Validate the entire raw text before any regex splitting or token
        // scanning can discard/reinterpret malformed bytes (for example an
        // invalid byte sitting on a delimiter boundary).
        _bm25_validate_utf8(value)
        give back nothing
    end

    set _bm25_guard_token_chars to to(value, label)
        if length(value) > BM25_MAX_TOKEN_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
        end
        give back nothing
    end

    set _bm25_is_finite to to(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    set _bm25_yes_no to to(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _bm25_fail(label + " must be yes or no")
        give back no
    end

    set _bm25_utf8_append to to(out, cp)
        if cp < 128 then
            append("out", cp)
        else if cp < 2048 then
            append("out", 192 + math.floor(cp / 64))
            append("out", 128 + cp % 64)
        else if cp < 65536 then
            append("out", 224 + math.floor(cp / 4096))
            append("out", 128 + math.floor(cp / 64) % 64)
            append("out", 128 + cp % 64)
        else
            append("out", 240 + math.floor(cp / 262144))
            append("out", 128 + math.floor(cp / 4096) % 64)
            append("out", 128 + math.floor(cp / 64) % 64)
            append("out", 128 + cp % 64)
        end
        give back out
    end

    set _bm25_utf8_cont to to(byte)
        if byte < 128 then
            give back no
        end
        if byte > 191 then
            give back no
        end
        give back yes
    end

    set _bm25_validate_utf8_list to to(value)
        set bm25_vu_bytes to value
        set bm25_vu_i to 0
        set bm25_vu_n to length(bm25_vu_bytes)
        while bm25_vu_i < bm25_vu_n
            set bm25_vu_b0 to bm25_vu_bytes[bm25_vu_i]
            if bm25_vu_b0 < 128 then
                set bm25_vu_i to bm25_vu_i + 1
            else if bm25_vu_b0 >= 194 and bm25_vu_b0 <= 223 then
                if bm25_vu_i + 1 >= bm25_vu_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_bytes[bm25_vu_i + 1]) then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_i to bm25_vu_i + 2
            else if bm25_vu_b0 >= 224 and bm25_vu_b0 <= 239 then
                if bm25_vu_i + 2 >= bm25_vu_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_b1 to bm25_vu_bytes[bm25_vu_i + 1]
                set bm25_vu_b2 to bm25_vu_bytes[bm25_vu_i + 2]
                if not _bm25_utf8_cont(bm25_vu_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 224 and bm25_vu_b1 < 160 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 237 and bm25_vu_b1 > 159 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_i to bm25_vu_i + 3
            else if bm25_vu_b0 >= 240 and bm25_vu_b0 <= 244 then
                if bm25_vu_i + 3 >= bm25_vu_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_b1 to bm25_vu_bytes[bm25_vu_i + 1]
                set bm25_vu_b2 to bm25_vu_bytes[bm25_vu_i + 2]
                set bm25_vu_b3 to bm25_vu_bytes[bm25_vu_i + 3]
                if not _bm25_utf8_cont(bm25_vu_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_vu_b3) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 240 and bm25_vu_b1 < 144 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_vu_b0 is 244 and bm25_vu_b1 > 143 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_vu_i to bm25_vu_i + 4
            else
                _bm25_fail("text must be valid UTF-8")
            end
        end
        give back bm25_vu_bytes
    end

    set _bm25_validate_utf8 to to(value)
        if length(value) is 0 then
            give back nothing
        end
        // Pure ASCII is valid UTF-8: byte length equals character length only
        // when every character occupies a single byte. Non-ASCII text falls
        // through to the explicit byte validator.
        set bm25_vu_bytes to bytes.from_text(value)
        if length(bm25_vu_bytes) is length(value) then
            give back nothing
        end
        _bm25_validate_utf8_list(bm25_vu_bytes)
        give back nothing
    end

    set _bm25_compat_fold to to(value)
        set bm25_cf_bytes to bytes.from_text(value)
        set bm25_cf_out to []
        set bm25_cf_i to 0
        set bm25_cf_n to length(bm25_cf_bytes)
        while bm25_cf_i < bm25_cf_n
            set bm25_cf_b0 to bm25_cf_bytes[bm25_cf_i]
            set bm25_cf_cp to 0
            if bm25_cf_b0 < 128 then
                set bm25_cf_cp to bm25_cf_b0
                set bm25_cf_i to bm25_cf_i + 1
            else if bm25_cf_b0 >= 194 and bm25_cf_b0 <= 223 then
                if bm25_cf_i + 1 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 192) * 64 + (bm25_cf_b1 - 128)
                set bm25_cf_i to bm25_cf_i + 2
            else if bm25_cf_b0 >= 224 and bm25_cf_b0 <= 239 then
                if bm25_cf_i + 2 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                set bm25_cf_b2 to bm25_cf_bytes[bm25_cf_i + 2]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 224 and bm25_cf_b1 < 160 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 237 and bm25_cf_b1 > 159 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 224) * 4096 + (bm25_cf_b1 - 128) * 64 + (bm25_cf_b2 - 128)
                set bm25_cf_i to bm25_cf_i + 3
            else if bm25_cf_b0 >= 240 and bm25_cf_b0 <= 244 then
                if bm25_cf_i + 3 >= bm25_cf_n then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_b1 to bm25_cf_bytes[bm25_cf_i + 1]
                set bm25_cf_b2 to bm25_cf_bytes[bm25_cf_i + 2]
                set bm25_cf_b3 to bm25_cf_bytes[bm25_cf_i + 3]
                if not _bm25_utf8_cont(bm25_cf_b1) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b2) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if not _bm25_utf8_cont(bm25_cf_b3) then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 240 and bm25_cf_b1 < 144 then
                    _bm25_fail("text must be valid UTF-8")
                end
                if bm25_cf_b0 is 244 and bm25_cf_b1 > 143 then
                    _bm25_fail("text must be valid UTF-8")
                end
                set bm25_cf_cp to (bm25_cf_b0 - 240) * 262144 + (bm25_cf_b1 - 128) * 4096 + (bm25_cf_b2 - 128) * 64 + (bm25_cf_b3 - 128)
                set bm25_cf_i to bm25_cf_i + 4
            else
                _bm25_fail("text must be valid UTF-8")
            end
            // NFKC compatibility folding subset: fullwidth ASCII forms,
            // ideographic space, and the standard Latin ligatures.
            if bm25_cf_cp >= 65281 and bm25_cf_cp <= 65374 then
                set bm25_cf_cp to bm25_cf_cp - 65248
            else if bm25_cf_cp is 12288 then
                set bm25_cf_cp to 32
            else if bm25_cf_cp is 8490 then
                // KELVIN SIGN compatibility-folds to K.
                set bm25_cf_cp to 75
            else if bm25_cf_cp is 8491 then
                // ANGSTROM SIGN compatibility-folds to Å.
                set bm25_cf_cp to 197
            else if bm25_cf_cp is 8486 then
                // OHM SIGN compatibility-folds to Ω.
                set bm25_cf_cp to 937
            else if bm25_cf_cp is 181 then
                // MICRO SIGN compatibility-folds to μ.
                set bm25_cf_cp to 956
            end
            if bm25_cf_cp is 64256 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
            else if bm25_cf_cp is 64257 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 105)
            else if bm25_cf_cp is 64258 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 108)
            else if bm25_cf_cp is 64259 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 105)
            else if bm25_cf_cp is 64260 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 102)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 108)
            else if bm25_cf_cp is 64261 or bm25_cf_cp is 64262 then
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 115)
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, 116)
            else
                set bm25_cf_out to _bm25_utf8_append(bm25_cf_out, bm25_cf_cp)
            end
        end
        give back bytes.text(bm25_cf_out)
    end

    // Lowercase with the documented casefold addition for final sigma: ς and
    // σ represent the same Greek letter, so both map to σ while lowercase is
    // enabled. Other multi-character casefold expansions are intentionally not
    // applied (ß stays ß), matching the package's lowercase-based policy.
    set _bm25_lowercase_text to to(value)
        set bm25_lt_out to lowercase(value)
        if length(bytes.from_text(bm25_lt_out)) is length(bm25_lt_out) then
            give back bm25_lt_out
        end
        give back regex.replace(bm25_lt_out, "ς", "σ")
    end

    set _bm25_is_mark to to(ch)
        give back regex.is_match(ch, "\\A\\pM\\z")
    end

    // A token is kept only when at least one character is a letter or number;
    // mark-only runs are discarded. Checking per character (instead of an unanchored regex
    // search) prevents format characters such as U+200E from being reported as
    // content merely because the host regex engine rewrote the subject.
    set _bm25_has_content to to(token)
        set bm25_hc_ascii to regex.is_match(token, ASCII_ALNUM_PATTERN)
        if bm25_hc_ascii then
            give back yes
        end
        if length(bytes.from_text(token)) is length(token) then
            give back no
        end
        set bm25_hc_index to 0
        while bm25_hc_index < length(token)
            if regex.is_match(text.slice(token, bm25_hc_index, 1), CONTENT_CHAR_PATTERN) then
                give back yes
            end
            set bm25_hc_index to bm25_hc_index + 1
        end
        give back no
    end

    // Full Unicode canonical combining class (ccc) table for every Unicode
    // mark (\pM), grouped by class. Class 0 marks are starter-like and
    // block reordering across them; every other mark uses its exact ccc.
    set _bm25_ccc_groups to [
        {ccc: 0, chars: "͏҈҉ަާިީުޫެޭޮޯްऀँंःऺऻािीुूृॄॅॆेैॉॊोौॎॏॕॖॗॢॣঁংঃািীুূৃৄেৈোৌৗৢৣਁਂਃਾਿੀੁੂੇੈੋੌੑੰੱੵઁંઃાિીુૂૃૄૅેૈૉોૌૢૣૺૻૼ૽૾૿ଁଂଃାିୀୁୂୃୄେୈୋୌ୕ୖୗୢୣஂாிீுூெேைொோௌௗఀఁంఃఄాిీుూృౄెేైొోౌౢౣಁಂಃಾಿೀುೂೃೄೆೇೈೊೋೌೕೖೢೣೳഀഁംഃാിീുൂൃൄെേൈൊോൌൗൢൣඁංඃාැෑිීුූෘෙේෛොෝෞෟෲෳัิีึื็์ํ๎ັິີຶືົຼ໌ໍ໎༾༿ཱཱིུྲྀཷླྀཹཾཿཱྀྍྎྏྐྑྒྒྷྔྕྖྗྙྚྛྜྜྷྞྟྠྡྡྷྣྤྥྦྦྷྨྩྪྫྫྷྭྮྯྰྱྲླྴྵྶྷྸྐྵྺྻྼါာိီုူေဲဳဴဵံးျြွှၖၗၘၙၞၟၠၢၣၤၧၨၩၪၫၬၭၱၲၳၴႂႃႄႅႆႇႈႉႊႋႌႏႚႛႜႝᜒᜓᜲᜳᝒᝓᝲᝳ឴឵ាិីឹឺុូួើឿៀេែៃោៅំះៈ៉៊់៌៍៎៏័៑៓᠋᠌᠍᠏ᢅᢆᤠᤡᤢᤣᤤᤥᤦᤧᤨᤩᤪᤫᤰᤱᤲᤳᤴᤵᤶᤷᤸᨙᨚᨛᩕᩖᩗᩘᩙᩚᩛᩜᩝᩞᩡᩢᩣᩤᩥᩦᩧᩨᩩᩪᩫᩬᩭᩮᩯᩰᩱᩲᩳᩴ᪾ᬀᬁᬂᬃᬄᬵᬶᬷᬸᬹᬺᬻᬼᬽᬾᬿᭀᭁᭂᭃᮀᮁᮂᮡᮢᮣᮤᮥᮦᮧᮨᮩᮬᮭᯧᯨᯩᯪᯫᯬᯭᯮᯯᯰᯱᰤᰥᰦᰧᰨᰩᰪᰫᰬᰭᰮᰯᰰᰱᰲᰳᰴᰵᰶ᳡᳷⃝⃞⃟⃠⃢⃣⃤꙰꙱꙲ꠂꠋꠣꠤꠥꠦꠧꢀꢁꢴꢵꢶꢷꢸꢹꢺꢻꢼꢽꢾꢿꣀꣁꣂꣃꣅꣿꤦꤧꤨꤩꤪꥇꥈꥉꥊꥋꥌꥍꥎꥏꥐꥑꥒꦀꦁꦂꦃꦴꦵꦶꦷꦸꦹꦺꦻꦼꦽꦾꦿꧥꨩꨪꨫꨬꨭꨮꨯꨰꨱꨲꨳꨴꨵꨶꩃꩌꩍꩻꩼꩽꫫꫬꫭꫮꫯꫵꯣꯤꯥꯦꯧꯨꯩꯪ꯬︀︁︂︃︄︅︆︇︈︉︊︋︌︍︎️𐨁𐨂𐨃𐨅𐨆𐨌𐨎𐻼𑀀𑀁𑀂𑀸𑀹𑀺𑀻𑀼𑀽𑀾𑀿𑁀𑁁𑁂𑁃𑁄𑁅𑁳𑁴𑂀𑂁𑂂𑂰𑂱𑂲𑂳𑂴𑂵𑂶𑂷𑂸𑃂𑄧𑄨𑄩𑄪𑄫𑄬𑄭𑄮𑄯𑄰𑄱𑄲𑅅𑅆𑆀𑆁𑆂𑆳𑆴𑆵𑆶𑆷𑆸𑆹𑆺𑆻𑆼𑆽𑆾𑆿𑇉𑇋𑇌𑇎𑇏𑈬𑈭𑈮𑈯𑈰𑈱𑈲𑈳𑈴𑈷𑈾𑉁𑋟𑋠𑋡𑋢𑋣𑋤𑋥𑋦𑋧𑋨𑌀𑌁𑌂𑌃𑌾𑌿𑍀𑍁𑍂𑍃𑍄𑍇𑍈𑍋𑍌𑍗𑍢𑍣𑎸𑎹𑎺𑎻𑎼𑎽𑎾𑎿𑏀𑏅𑏅𑎸𑏈𑏉𑏊𑏌𑏍𑏒𑏡𑏢𑐵𑐶𑐷𑐸𑐹𑐺𑐻𑐼𑐽𑐾𑐿𑑀𑑁𑑃𑑄𑑅𑒰𑒱𑒲𑒳𑒴𑒵𑒶𑒷𑒸𑒻𑒻𑒼𑒽𑒾𑒿𑓀𑓁𑖯𑖰𑖱𑖲𑖳𑖴𑖵𑖸𑖹𑖺𑖻𑖼𑖽𑖾𑗜𑗝𑘰𑘱𑘲𑘳𑘴𑘵𑘶𑘷𑘸𑘹𑘺𑘻𑘼𑘽𑘾𑙀𑚫𑚬𑚭𑚮𑚯𑚰𑚱𑚲𑚳𑚴𑚵𑜝𑜞𑜟𑜠𑜡𑜢𑜣𑜤𑜥𑜦𑜧𑜨𑜩𑜪𑠬𑠭𑠮𑠯𑠰𑠱𑠲𑠳𑠴𑠵𑠶𑠷𑠸𑤰𑤱𑤲𑤳𑤴𑤵𑤷𑤸𑤻𑤼𑥀𑥂𑧑𑧒𑧓𑧔𑧕𑧖𑧗𑧚𑧛𑧜𑧝𑧞𑧟𑧤𑨁𑨂𑨃𑨄𑨅𑨆𑨇𑨈𑨉𑨊𑨳𑨵𑨶𑨷𑨸𑨹𑨻𑨼𑨽𑨾𑩑𑩒𑩓𑩔𑩕𑩖𑩗𑩘𑩙𑩚𑩛𑪊𑪋𑪌𑪍𑪎𑪏𑪐𑪑𑪒𑪓𑪔𑪕𑪖𑪗𑪘𑰯𑰰𑰱𑰲𑰳𑰴𑰵𑰶𑰸𑰹𑰺𑰻𑰼𑰽𑰾𑲒𑲓𑲔𑲕𑲖𑲗𑲘𑲙𑲚𑲛𑲜𑲝𑲞𑲟𑲠𑲡𑲢𑲣𑲤𑲥𑲦𑲧𑲩𑲪𑲫𑲬𑲭𑲮𑲯𑲰𑲱𑲲𑲳𑲴𑲵𑲶𑴱𑴲𑴳𑴴𑴵𑴶𑴺𑴼𑴽𑴿𑵀𑵁𑵃𑵇𑶊𑶋𑶌𑶍𑶎𑶐𑶑𑶓𑶔𑶕𑶖𑻳𑻴𑻵𑻶𑼀𑼁𑼃𑼴𑼵𑼶𑼷𑼸𑼹𑼺𑼾𑼿𑽀𑽚𓑀𓑇𓑈𓑉𓑊𓑋𓑌𓑍𓑎𓑏𓑐𓑑𓑒𓑓𓑔𓑕𖄣𖄠𖄡𖄢𖄣𖄤𖄥𖄦𖄧𖄨𖄩𖄪𖄫𖄬𖄭𖄮𖽏𖽑𖽒𖽓𖽔𖽕𖽖𖽗𖽘𖽙𖽚𖽛𖽜𖽝𖽞𖽟𖽠𖽡𖽢𖽣𖽤𖽥𖽦𖽧𖽨𖽩𖽪𖽫𖽬𖽭𖽮𖽯𖽰𖽱𖽲𖽳𖽴𖽵𖽶𖽷𖽸𖽹𖽺𖽻𖽼𖽽𖽾𖽿𖾀𖾁𖾂𖾃𖾄𖾅𖾆𖾇𖾏𖾐𖾑𖾒𖿤𛲝𜼀𜼁𜼂𜼃𜼄𜼅𜼆𜼇𜼈𜼉𜼊𜼋𜼌𜼍𜼎𜼏𜼐𜼑𜼒𜼓𜼔𜼕𜼖𜼗𜼘𜼙𜼚𜼛𜼜𜼝𜼞𜼟𜼠𜼡𜼢𜼣𜼤𜼥𜼦𜼧𜼨𜼩𜼪𜼫𜼬𜼭𜼰𜼱𜼲𜼳𜼴𜼵𜼶𜼷𜼸𜼹𜼺𜼻𜼼𜼽𜼾𜼿𜽀𜽁𜽂𜽃𜽄𜽅𜽆𝨀𝨁𝨂𝨃𝨄𝨅𝨆𝨇𝨈𝨉𝨊𝨋𝨌𝨍𝨎𝨏𝨐𝨑𝨒𝨓𝨔𝨕𝨖𝨗𝨘𝨙𝨚𝨛𝨜𝨝𝨞𝨟𝨠𝨡𝨢𝨣𝨤𝨥𝨦𝨧𝨨𝨩𝨪𝨫𝨬𝨭𝨮𝨯𝨰𝨱𝨲𝨳𝨴𝨵𝨶𝨻𝨼𝨽𝨾𝨿𝩀𝩁𝩂𝩃𝩄𝩅𝩆𝩇𝩈𝩉𝩊𝩋𝩌𝩍𝩎𝩏𝩐𝩑𝩒𝩓𝩔𝩕𝩖𝩗𝩘𝩙𝩚𝩛𝩜𝩝𝩞𝩟𝩠𝩡𝩢𝩣𝩤𝩥𝩦𝩧𝩨𝩩𝩪𝩫𝩬𝩵𝪄𝪛𝪜𝪝𝪞𝪟𝪡𝪢𝪣𝪤𝪥𝪦𝪧𝪨𝪩𝪪𝪫𝪬𝪭𝪮𝪯󠄀󠄁󠄂󠄃󠄄󠄅󠄆󠄇󠄈󠄉󠄊󠄋󠄌󠄍󠄎󠄏󠄐󠄑󠄒󠄓󠄔󠄕󠄖󠄗󠄘󠄙󠄚󠄛󠄜󠄝󠄞󠄟󠄠󠄡󠄢󠄣󠄤󠄥󠄦󠄧󠄨󠄩󠄪󠄫󠄬󠄭󠄮󠄯󠄰󠄱󠄲󠄳󠄴󠄵󠄶󠄷󠄸󠄹󠄺󠄻󠄼󠄽󠄾󠄿󠅀󠅁󠅂󠅃󠅄󠅅󠅆󠅇󠅈󠅉󠅊󠅋󠅌󠅍󠅎󠅏󠅐󠅑󠅒󠅓󠅔󠅕󠅖󠅗󠅘󠅙󠅚󠅛󠅜󠅝󠅞󠅟󠅠󠅡󠅢󠅣󠅤󠅥󠅦󠅧󠅨󠅩󠅪󠅫󠅬󠅭󠅮󠅯󠅰󠅱󠅲󠅳󠅴󠅵󠅶󠅷󠅸󠅹󠅺󠅻󠅼󠅽󠅾󠅿󠆀󠆁󠆂󠆃󠆄󠆅󠆆󠆇󠆈󠆉󠆊󠆋󠆌󠆍󠆎󠆏󠆐󠆑󠆒󠆓󠆔󠆕󠆖󠆗󠆘󠆙󠆚󠆛󠆜󠆝󠆞󠆟󠆠󠆡󠆢󠆣󠆤󠆥󠆦󠆧󠆨󠆩󠆪󠆫󠆬󠆭󠆮󠆯󠆰󠆱󠆲󠆳󠆴󠆵󠆶󠆷󠆸󠆹󠆺󠆻󠆼󠆽󠆾󠆿󠇀󠇁󠇂󠇃󠇄󠇅󠇆󠇇󠇈󠇉󠇊󠇋󠇌󠇍󠇎󠇏󠇐󠇑󠇒󠇓󠇔󠇕󠇖󠇗󠇘󠇙󠇚󠇛󠇜󠇝󠇞󠇟󠇠󠇡󠇢󠇣󠇤󠇥󠇦󠇧󠇨󠇩󠇪󠇫󠇬󠇭󠇮󠇯"},
        {ccc: 1, chars: "̴̵̶̷̸᳔᳢᳣᳤᳥᳦᳧᳨⃒⃓⃘⃙⃚⃥⃦⃪⃫𐨹𖫰𖫱𖫲𖫳𖫴𛲞𝅧𝅨𝅩"},
        {ccc: 6, chars: "𖿰𖿱"},
        {ccc: 7, chars: "़়਼઼଼఼಼့᬴᯦᰷꦳𑂺𑅳𑇊𑈶𑋩𑌻𑌼𑑆𑓃𑗀𑚷𑠺𑥃𑵂𞥊"},
        {ccc: 8, chars: "゙゚"},
        {ccc: 9, chars: "्্੍્୍்్್഻഼്්ฺ຺྄္်᜔᜕᜴្᩠᭄᮪᮫᯲᯳⵿꠆꠬꣄꥓꧀꫶꯭𐨿𑁆𑁰𑁿𑂹𑄳𑄴𑇀𑈵𑋪𑍍𑏎𑏏𑏐𑑂𑓂𑖿𑘿𑚶𑜫𑠹𑤽𑤾𑧠𑨴𑩇𑪙𑰿𑵄𑵅𑶗𑽁𑽂𖄯"},
        {ccc: 10, chars: "ְ"},
        {ccc: 11, chars: "ֱ"},
        {ccc: 12, chars: "ֲ"},
        {ccc: 13, chars: "ֳ"},
        {ccc: 14, chars: "ִ"},
        {ccc: 15, chars: "ֵ"},
        {ccc: 16, chars: "ֶ"},
        {ccc: 17, chars: "ַ"},
        {ccc: 18, chars: "ָׇ"},
        {ccc: 19, chars: "ֹֺ"},
        {ccc: 20, chars: "ֻ"},
        {ccc: 21, chars: "ּ"},
        {ccc: 22, chars: "ֽ"},
        {ccc: 23, chars: "ֿ"},
        {ccc: 24, chars: "ׁ"},
        {ccc: 25, chars: "ׂ"},
        {ccc: 26, chars: "ﬞ"},
        {ccc: 27, chars: "ًࣰ"},
        {ccc: 28, chars: "ٌࣱ"},
        {ccc: 29, chars: "ٍࣲ"},
        {ccc: 30, chars: "ؘَ"},
        {ccc: 31, chars: "ؙُ"},
        {ccc: 32, chars: "ؚِ"},
        {ccc: 33, chars: "ّ"},
        {ccc: 34, chars: "ْ"},
        {ccc: 35, chars: "ٰ"},
        {ccc: 36, chars: "ܑ"},
        {ccc: 84, chars: "ౕ"},
        {ccc: 91, chars: "ౖ"},
        {ccc: 103, chars: "ุู"},
        {ccc: 107, chars: "่้๊๋"},
        {ccc: 118, chars: "ຸູ"},
        {ccc: 122, chars: "່້໊໋"},
        {ccc: 129, chars: "ཱ"},
        {ccc: 130, chars: "ིེཻོཽྀ"},
        {ccc: 132, chars: "ུ"},
        {ccc: 202, chars: "̡̢̧̨᷐"},
        {ccc: 214, chars: "᷎"},
        {ccc: 216, chars: "̛༹𝅥𝅦𝅮𝅯𝅰𝅱𝅲"},
        {ccc: 218, chars: "᷺〪"},
        {ccc: 220, chars: "̖̗̘̙̜̝̞̟̠̣̤̥̦̩̪̫̬̭̮̯̰̱̲̳̹̺̻̼͇͈͉͍͎͓͔͕͖͙͚֑֖֛֢֣֤֥֦֧֪ׅٕٖٜٟۣ۪ۭܱܴܷܸܹܻܼܾ݂݄݆݈߲߽࡙࡚࡛࢙࢚࢛࣏࣐࣑࣒࣓ࣣࣦࣩ࣭࣮࣯ࣶࣹࣺ॒༘༙༵༷࿆ႍ᤻ᨘ᩿᪵᪶᪷᪸᪹᪺᪽ᪿᫀ᫃᫄᫊᭬᳕᳖᳗᳘᳙᳜᳝᳞᳟᳭᷂᷊᷏᷹᷽᷿⃨⃬⃭⃮⃯꤫꤬꤭ꪴ︧︨︩︪︫︬︭𐇽𐋠𐨍𐨺𐫦𐻽𐻾𐻿𐽆𐽇𐽋𐽍𐽎𐽏𐽐𐾃𐾅𝅻𝅼𝅽𝅾𝅿𝆀𝆁𝆂𝆊𝆋𞓮𞗯𞣐𞣑𞣒𞣓𞣔𞣕𞣖"},
        {ccc: 222, chars: "֚֭᤹〭"},
        {ccc: 224, chars: "〮〯"},
        {ccc: 226, chars: "𝅭"},
        {ccc: 228, chars: "֮ᢩ᷷᷸〫"},
        {ccc: 230, chars: "̀́̂̃̄̅̆̇̈̉̊̋̌̍̎̏̐̑̒̓̔̽̾̿̀́͂̓̈́͆͊͋͌͐͑͒͗͛ͣͤͥͦͧͨͩͪͫͬͭͮͯ҃҄҅҆҇֒֓֔֕֗֘֙֜֝֞֟֠֡֨֩֫֬֯ׄؐؑؒؓؔؕؖؗٓٔٗ٘ٙٚٛٝٞۖۗۘۙۚۛۜ۟۠ۡۢۤۧۨ۫۬ܰܲܳܵܶܺܽܿ݀݁݃݅݇݉݊߫߬߭߮߯߰߱߳ࠖࠗ࠘࠙ࠛࠜࠝࠞࠟࠠࠡࠢࠣࠥࠦࠧࠩࠪࠫࠬ࠭ࢗ࢘࢜࢝࢞࢟࣊࣋࣌࣍࣎ࣔࣕࣖࣗࣘࣙࣚࣛࣜࣝࣞࣟ࣠࣡ࣤࣥࣧࣨ࣪࣫࣬ࣳࣴࣵࣷࣸࣻࣼࣽࣾࣿ॑॓॔৾ྂྃ྆྇፝፞፟៝᤺ᨗ᩵᩶᩷᩸᩹᩺᩻᩼᪰᪱᪲᪳᪴᪻᪼᫁᫂᫅᫆᫇᫈᫉᫋ᫌᫍᫎ᭫᭭᭮᭯᭰᭱᭲᭳᳐᳑᳒᳚᳛᳠᳴᳸᳹᷀᷁᷃᷄᷅᷆᷇᷈᷉᷋᷌᷑᷒ᷓᷔᷕᷖᷗᷘᷙᷚᷛᷜᷝᷞᷟᷠᷡᷢᷣᷤᷥᷦᷧᷨᷩᷪᷫᷬᷭᷮᷯᷰᷱᷲᷳᷴ᷵᷻᷾⃐⃑⃔⃕⃖⃗⃛⃜⃡⃧⃩⃰⳯⳰⳱ⷠⷡⷢⷣⷤⷥⷦⷧⷨⷩⷪⷫⷬⷭⷮⷯⷰⷱⷲⷳⷴⷵⷶⷷⷸⷹⷺⷻⷼⷽⷾⷿ꙯ꙴꙵꙶꙷꙸꙹꙺꙻ꙼꙽ꚞꚟ꛰꛱꣠꣡꣢꣣꣤꣥꣦꣧꣨꣩꣪꣫꣬꣭꣮꣯꣰꣱ꪰꪲꪳꪷꪸꪾ꪿꫁︠︡︢︣︤︥︦︮︯𐍶𐍷𐍸𐍹𐍺𐨏𐨸𐫥𐴤𐴥𐴦𐴧𐵩𐵪𐵫𐵬𐵭𐺫𐺬𐽈𐽉𐽊𐽌𐾂𐾄𑄀𑄁𑄂𑍦𑍧𑍨𑍩𑍪𑍫𑍬𑍰𑍱𑍲𑍳𑍴𑑞𖬰𖬱𖬲𖬳𖬴𖬵𖬶𝆅𝆆𝆇𝆈𝆉𝆪𝆫𝆬𝆭𝉂𝉃𝉄𞀀𞀁𞀂𞀃𞀄𞀅𞀆𞀈𞀉𞀊𞀋𞀌𞀍𞀎𞀏𞀐𞀑𞀒𞀓𞀔𞀕𞀖𞀗𞀘𞀛𞀜𞀝𞀞𞀟𞀠𞀡𞀣𞀤𞀦𞀧𞀨𞀩𞀪𞂏𞄰𞄱𞄲𞄳𞄴𞄵𞄶𞊮𞋬𞋭𞋮𞋯𞓯𞗮𞥄𞥅𞥆𞥇𞥈𞥉"},
        {ccc: 232, chars: "̕̚͘᷶〬𞓬𞓭"},
        {ccc: 233, chars: "͜͟͢᷼"},
        {ccc: 234, chars: "͝͞͠͡᷍"},
        {ccc: 240, chars: "ͅ"}
    ]

    set _bm25_build_ccc_table to to()
        set bm25_bct_table to collections.defaultdict(nothing)
        for each bm25_bct_group in _bm25_ccc_groups
            set bm25_bct_chars to bm25_bct_group.chars
            set bm25_bct_index to 0
            while bm25_bct_index < length(bm25_bct_chars)
                set bm25_bct_table to collections.put(bm25_bct_table, text.slice(bm25_bct_chars, bm25_bct_index, 1), bm25_bct_group.ccc)
                set bm25_bct_index to bm25_bct_index + 1
            end
        end
        give back bm25_bct_table
    end

    set _bm25_ccc_table to _bm25_build_ccc_table()

    set _bm25_mark_class to to(ch)
        set bm25_mc_found to collections.get(_bm25_ccc_table, ch)
        if bm25_mc_found.value is not nothing then
            give back bm25_mc_found.value
        end
        // Fail closed for combining marks missing from the explicit ccc table
        // rather than silently defaulting to 230, which would misorder marks
        // whose true canonical class is not 230 (e.g. nukta/virama/other scripts).
        if _bm25_is_mark(ch) then
            _bm25_fail("unsupported combining mark in text")
        end
        give back 0
    end

    // Stable linear bucket ordering by true ccc. Class 0 marks delimit
    // runs and are emitted in place so ordering never crosses a starter.
    set _bm25_sort_marks to to(marks)
        set bm25_sm_out to []
        set bm25_sm_buckets to collections.defaultdict(nothing)
        set bm25_sm_classes to []
        for each bm25_sm_mark in marks
            set bm25_sm_class to _bm25_mark_class(bm25_sm_mark)
            if bm25_sm_class is 0 then
                if length(bm25_sm_classes) > 0 then
                    set bm25_sm_sorted_classes to sort(bm25_sm_classes)
                    for each bm25_sm_c in bm25_sm_sorted_classes
                        for each bm25_sm_item in collections.get(bm25_sm_buckets, to_text(bm25_sm_c)).value
                            append("bm25_sm_out", bm25_sm_item)
                        end
                    end
                    set bm25_sm_buckets to collections.defaultdict(nothing)
                    set bm25_sm_classes to []
                end
                append("bm25_sm_out", bm25_sm_mark)
            else
                set bm25_sm_key to to_text(bm25_sm_class)
                set bm25_sm_found to collections.get(bm25_sm_buckets, bm25_sm_key)
                set bm25_sm_bucket to bm25_sm_found.value
                if bm25_sm_bucket is nothing then
                    set bm25_sm_bucket to []
                    set bm25_sm_buckets to collections.put(bm25_sm_buckets, bm25_sm_key, bm25_sm_bucket)
                    append("bm25_sm_classes", bm25_sm_class)
                end
                append("bm25_sm_bucket", bm25_sm_mark)
                set bm25_sm_buckets to collections.put(bm25_sm_buckets, bm25_sm_key, bm25_sm_bucket)
            end
        end
        if length(bm25_sm_classes) > 0 then
            set bm25_sm_sorted_classes to sort(bm25_sm_classes)
            for each bm25_sm_c in bm25_sm_sorted_classes
                for each bm25_sm_item in collections.get(bm25_sm_buckets, to_text(bm25_sm_c)).value
                    append("bm25_sm_out", bm25_sm_item)
                end
            end
        end
        give back bm25_sm_out
    end

    // Full canonical decomposition (NFD, non-Hangul) and canonical
    // composition pair tables generated from Unicode data. Precomposed
    // characters decompose before mark reordering so equivalent spellings
    // share one canonical form; unsupported marks still fail closed through
    // the combining-class table.
    // Hangul syllables use algorithmic NFD/NFC rather than table entries.
    constant BM25_HANGUL_L_JAMO to "ᄀᄁᄂᄃᄄᄅᄆᄇᄈᄉᄊᄋᄌᄍᄎᄏᄐᄑᄒ"
    constant BM25_HANGUL_V_JAMO to "ᅡᅢᅣᅤᅥᅦᅧᅨᅩᅪᅫᅬᅭᅮᅯᅰᅱᅲᅳᅴᅵ"
    constant BM25_HANGUL_T_JAMO to "ᆨᆩᆪᆫᆬᆭᆮᆯᆰᆱᆲᆳᆴᆵᆶᆷᆸᆹᆺᆻᆼᆽᆾᆿᇀᇁᇂ"
    constant BM25_CANONICAL_DECOMP_CHUNKS to [
        "ÀÀ|ÁÁ|ÂÂ|ÃÃ|ÄÄ|ÅÅ|ÇÇ|ÈÈ|ÉÉ|ÊÊ|ËË|ÌÌ|ÍÍ|ÎÎ|ÏÏ|ÑÑ|ÒÒ|ÓÓ|ÔÔ|ÕÕ|ÖÖ|ÙÙ|ÚÚ|ÛÛ|ÜÜ|ÝÝ|àà|áá|ââ|ãã|ää|åå|çç|èè|éé|êê|ëë|ìì|íí|îî|ïï|ññ|òò|óó|ôô|õõ|öö|ùù|úú|ûû|üü|ýý|ÿÿ|ĀĀ|āā|ĂĂ|ăă|ĄĄ|ąą|ĆĆ|ćć|ĈĈ|ĉĉ|ĊĊ|ċċ|ČČ|čč|ĎĎ|ďď|ĒĒ|ēē|ĔĔ|ĕĕ|ĖĖ|ėė|ĘĘ|ęę|ĚĚ|ěě|ĜĜ|ĝĝ|ĞĞ|ğğ|ĠĠ|ġġ|ĢĢ|ģģ|ĤĤ|ĥĥ|ĨĨ|ĩĩ|ĪĪ|īī|ĬĬ|ĭĭ|ĮĮ|įį|İİ|ĴĴ|ĵĵ|ĶĶ|ķķ|ĹĹ|ĺĺ|ĻĻ|ļļ|ĽĽ|ľľ|ŃŃ|ńń|ŅŅ|ņņ|ŇŇ|ňň|ŌŌ|ōō|ŎŎ|ŏŏ|ŐŐ|őő|ŔŔ|ŕŕ|ŖŖ|ŗŗ|ŘŘ|řř|ŚŚ|śś|ŜŜ|ŝŝ|ŞŞ|şş|ŠŠ|šš|ŢŢ|ţţ|ŤŤ|ťť|ŨŨ|ũũ|ŪŪ|ūū|ŬŬ|ŭŭ|ŮŮ|ůů|ŰŰ|űű|ŲŲ|ųų|ŴŴ|ŵŵ|ŶŶ|ŷŷ|ŸŸ|ŹŹ|źź|ŻŻ|żż|ŽŽ|žž|ƠƠ|ơơ|ƯƯ|ưư|ǍǍ|ǎǎ|ǏǏ|ǐǐ|ǑǑ|ǒǒ|ǓǓ|ǔǔ|ǕǕ|ǖǖ|ǗǗ|ǘǘ|ǙǙ|ǚǚ|ǛǛ|ǜǜ|ǞǞ|ǟǟ|ǠǠ|ǡǡ|ǢǢ|ǣǣ|ǦǦ|ǧǧ|ǨǨ|ǩǩ|ǪǪ|ǫǫ|ǬǬ|ǭǭ|ǮǮ|ǯǯ|ǰǰ|ǴǴ|ǵǵ|ǸǸ|ǹǹ|ǺǺ|ǻǻ|ǼǼ|ǽǽ|ǾǾ|ǿǿ|ȀȀ|ȁȁ|ȂȂ|ȃȃ|ȄȄ|ȅȅ|ȆȆ|ȇȇ|ȈȈ|ȉȉ|ȊȊ|ȋȋ|ȌȌ|",
        "ȍȍ|ȎȎ|ȏȏ|ȐȐ|ȑȑ|ȒȒ|ȓȓ|ȔȔ|ȕȕ|ȖȖ|ȗȗ|ȘȘ|șș|ȚȚ|țț|ȞȞ|ȟȟ|ȦȦ|ȧȧ|ȨȨ|ȩȩ|ȪȪ|ȫȫ|ȬȬ|ȭȭ|ȮȮ|ȯȯ|ȰȰ|ȱȱ|ȲȲ|ȳȳ|̀̀|́́|̓̓|̈́̈́|ʹʹ|;;|΅΅|ΆΆ|··|ΈΈ|ΉΉ|ΊΊ|ΌΌ|ΎΎ|ΏΏ|ΐΐ|ΪΪ|ΫΫ|άά|έέ|ήή|ίί|ΰΰ|ϊϊ|ϋϋ|όό|ύύ|ώώ|ϓϓ|ϔϔ|ЀЀ|ЁЁ|ЃЃ|ЇЇ|ЌЌ|ЍЍ|ЎЎ|ЙЙ|йй|ѐѐ|ёё|ѓѓ|її|ќќ|ѝѝ|ўў|ѶѶ|ѷѷ|ӁӁ|ӂӂ|ӐӐ|ӑӑ|ӒӒ|ӓӓ|ӖӖ|ӗӗ|ӚӚ|ӛӛ|ӜӜ|ӝӝ|ӞӞ|ӟӟ|ӢӢ|ӣӣ|ӤӤ|ӥӥ|ӦӦ|ӧӧ|ӪӪ|ӫӫ|ӬӬ|ӭӭ|ӮӮ|ӯӯ|ӰӰ|ӱӱ|ӲӲ|ӳӳ|ӴӴ|ӵӵ|ӸӸ|ӹӹ|آآ|أأ|ؤؤ|إإ|ئئ|ۀۀ|ۂۂ|ۓۓ|ऩऩ|ऱऱ|ऴऴ|क़क़|ख़ख़|ग़ग़|ज़ज़|ड़ड़|ढ़ढ़|फ़फ़|य़य़|োো|ৌৌ|ড়ড়|ঢ়ঢ়|য়য়|ਲ਼ਲ਼|ਸ਼ਸ਼|ਖ਼ਖ਼|ਗ਼ਗ਼|ਜ਼ਜ਼|ਫ਼ਫ਼|ୈୈ|ୋୋ|ୌୌ|ଡ଼ଡ଼|ଢ଼ଢ଼|ஔஔ|ொொ|ோோ|ௌௌ|ైై|ೀೀ|ೇೇ|ೈೈ|ೊೊ|ೋೋ|ൊൊ|ോോ|ൌൌ|ේේ|ොො|ෝෝ|ෞෞ|གྷགྷ|ཌྷཌྷ|དྷདྷ|བྷབྷ|ཛྷཛྷ|ཀྵཀྵ|ཱཱིི|ཱཱུུ|ྲྀྲྀ|ླྀླྀ|ཱཱྀྀ|ྒྷྒྷ|ྜྷྜྷ|ྡྷྡྷ|ྦྷྦྷ|ྫྷྫྷ|ྐྵྐྵ|ဦဦ|ᬆᬆ|ᬈᬈ|ᬊᬊ|ᬌᬌ|ᬎᬎ|ᬒᬒ|ᬻᬻ|ᬽᬽ|ᭀᭀ|ᭁᭁ|ᭃᭃ|ḀḀ|ḁḁ|ḂḂ|ḃḃ|ḄḄ|ḅḅ|ḆḆ|ḇḇ|ḈḈ|ḉḉ|ḊḊ|ḋḋ|ḌḌ|ḍḍ|ḎḎ|ḏḏ|ḐḐ|ḑḑ|ḒḒ|ḓḓ|ḔḔ|ḕḕ|ḖḖ|ḗḗ|ḘḘ|ḙḙ|ḚḚ|ḛḛ|",
        "ḜḜ|ḝḝ|ḞḞ|ḟḟ|ḠḠ|ḡḡ|ḢḢ|ḣḣ|ḤḤ|ḥḥ|ḦḦ|ḧḧ|ḨḨ|ḩḩ|ḪḪ|ḫḫ|ḬḬ|ḭḭ|ḮḮ|ḯḯ|ḰḰ|ḱḱ|ḲḲ|ḳḳ|ḴḴ|ḵḵ|ḶḶ|ḷḷ|ḸḸ|ḹḹ|ḺḺ|ḻḻ|ḼḼ|ḽḽ|ḾḾ|ḿḿ|ṀṀ|ṁṁ|ṂṂ|ṃṃ|ṄṄ|ṅṅ|ṆṆ|ṇṇ|ṈṈ|ṉṉ|ṊṊ|ṋṋ|ṌṌ|ṍṍ|ṎṎ|ṏṏ|ṐṐ|ṑṑ|ṒṒ|ṓṓ|ṔṔ|ṕṕ|ṖṖ|ṗṗ|ṘṘ|ṙṙ|ṚṚ|ṛṛ|ṜṜ|ṝṝ|ṞṞ|ṟṟ|ṠṠ|ṡṡ|ṢṢ|ṣṣ|ṤṤ|ṥṥ|ṦṦ|ṧṧ|ṨṨ|ṩṩ|ṪṪ|ṫṫ|ṬṬ|ṭṭ|ṮṮ|ṯṯ|ṰṰ|ṱṱ|ṲṲ|ṳṳ|ṴṴ|ṵṵ|ṶṶ|ṷṷ|ṸṸ|ṹṹ|ṺṺ|ṻṻ|ṼṼ|ṽṽ|ṾṾ|ṿṿ|ẀẀ|ẁẁ|ẂẂ|ẃẃ|ẄẄ|ẅẅ|ẆẆ|ẇẇ|ẈẈ|ẉẉ|ẊẊ|ẋẋ|ẌẌ|ẍẍ|ẎẎ|ẏẏ|ẐẐ|ẑẑ|ẒẒ|ẓẓ|ẔẔ|ẕẕ|ẖẖ|ẗẗ|ẘẘ|ẙẙ|ẛẛ|ẠẠ|ạạ|ẢẢ|ảả|ẤẤ|ấấ|ẦẦ|ầầ|ẨẨ|ẩẩ|ẪẪ|ẫẫ|ẬẬ|ậậ|ẮẮ|ắắ|ẰẰ|ằằ|ẲẲ|ẳẳ|ẴẴ|ẵẵ|ẶẶ|ặặ|ẸẸ|ẹẹ|ẺẺ|ẻẻ|ẼẼ|ẽẽ|ẾẾ|ếế|ỀỀ|ềề|ỂỂ|ểể|ỄỄ|ễễ|ỆỆ|ệệ|ỈỈ|ỉỉ|ỊỊ|ịị|ỌỌ|ọọ|ỎỎ|ỏỏ|ỐỐ|ốố|ỒỒ|ồồ|ỔỔ|ổổ|ỖỖ|ỗỗ|ỘỘ|ộộ|ỚỚ|ớớ|ỜỜ|ờờ|ỞỞ|ởở|ỠỠ|ỡỡ|ỢỢ|ợợ|ỤỤ|ụụ|ỦỦ|ủủ|ỨỨ|ứứ|ỪỪ|ừừ|ỬỬ|",
        "ửử|ỮỮ|ữữ|ỰỰ|ựự|ỲỲ|ỳỳ|ỴỴ|ỵỵ|ỶỶ|ỷỷ|ỸỸ|ỹỹ|ἀἀ|ἁἁ|ἂἂ|ἃἃ|ἄἄ|ἅἅ|ἆἆ|ἇἇ|ἈἈ|ἉἉ|ἊἊ|ἋἋ|ἌἌ|ἍἍ|ἎἎ|ἏἏ|ἐἐ|ἑἑ|ἒἒ|ἓἓ|ἔἔ|ἕἕ|ἘἘ|ἙἙ|ἚἚ|ἛἛ|ἜἜ|ἝἝ|ἠἠ|ἡἡ|ἢἢ|ἣἣ|ἤἤ|ἥἥ|ἦἦ|ἧἧ|ἨἨ|ἩἩ|ἪἪ|ἫἫ|ἬἬ|ἭἭ|ἮἮ|ἯἯ|ἰἰ|ἱἱ|ἲἲ|ἳἳ|ἴἴ|ἵἵ|ἶἶ|ἷἷ|ἸἸ|ἹἹ|ἺἺ|ἻἻ|ἼἼ|ἽἽ|ἾἾ|ἿἿ|ὀὀ|ὁὁ|ὂὂ|ὃὃ|ὄὄ|ὅὅ|ὈὈ|ὉὉ|ὊὊ|ὋὋ|ὌὌ|ὍὍ|ὐὐ|ὑὑ|ὒὒ|ὓὓ|ὔὔ|ὕὕ|ὖὖ|ὗὗ|ὙὙ|ὛὛ|ὝὝ|ὟὟ|ὠὠ|ὡὡ|ὢὢ|ὣὣ|ὤὤ|ὥὥ|ὦὦ|ὧὧ|ὨὨ|ὩὩ|ὪὪ|ὫὫ|ὬὬ|ὭὭ|ὮὮ|ὯὯ|ὰὰ|άά|ὲὲ|έέ|ὴὴ|ήή|ὶὶ|ίί|ὸὸ|όό|ὺὺ|ύύ|ὼὼ|ώώ|ᾀᾀ|ᾁᾁ|ᾂᾂ|ᾃᾃ|ᾄᾄ|ᾅᾅ|ᾆᾆ|ᾇᾇ|ᾈᾈ|ᾉᾉ|ᾊᾊ|ᾋᾋ|ᾌᾌ|ᾍᾍ|ᾎᾎ|ᾏᾏ|ᾐᾐ|ᾑᾑ|ᾒᾒ|ᾓᾓ|ᾔᾔ|ᾕᾕ|ᾖᾖ|ᾗᾗ|ᾘᾘ|ᾙᾙ|ᾚᾚ|ᾛᾛ|ᾜᾜ|ᾝᾝ|ᾞᾞ|ᾟᾟ|ᾠᾠ|ᾡᾡ|ᾢᾢ|ᾣᾣ|ᾤᾤ|ᾥᾥ|ᾦᾦ|ᾧᾧ|ᾨᾨ|ᾩᾩ|ᾪᾪ|ᾫᾫ|ᾬᾬ|ᾭᾭ|ᾮᾮ|ᾯᾯ|ᾰᾰ|ᾱᾱ|ᾲᾲ|ᾳᾳ|ᾴᾴ|ᾶᾶ|ᾷᾷ|ᾸᾸ|",
        "ᾹᾹ|ᾺᾺ|ΆΆ|ᾼᾼ|ιι|῁῁|ῂῂ|ῃῃ|ῄῄ|ῆῆ|ῇῇ|ῈῈ|ΈΈ|ῊῊ|ΉΉ|ῌῌ|῍῍|῎῎|῏῏|ῐῐ|ῑῑ|ῒῒ|ΐΐ|ῖῖ|ῗῗ|ῘῘ|ῙῙ|ῚῚ|ΊΊ|῝῝|῞῞|῟῟|ῠῠ|ῡῡ|ῢῢ|ΰΰ|ῤῤ|ῥῥ|ῦῦ|ῧῧ|ῨῨ|ῩῩ|ῪῪ|ΎΎ|ῬῬ|῭῭|΅΅|``|ῲῲ|ῳῳ|ῴῴ|ῶῶ|ῷῷ|ῸῸ|ΌΌ|ῺῺ|ΏΏ|ῼῼ|´´|  |  |ΩΩ|KK|ÅÅ|↚↚|↛↛|↮↮|⇍⇍|⇎⇎|⇏⇏|∄∄|∉∉|∌∌|∤∤|∦∦|≁≁|≄≄|≇≇|≉≉|≠≠|≢≢|≭≭|≮≮|≯≯|≰≰|≱≱|≴≴|≵≵|≸≸|≹≹|⊀⊀|⊁⊁|⊄⊄|⊅⊅|⊈⊈|⊉⊉|⊬⊬|⊭⊭|⊮⊮|⊯⊯|⋠⋠|⋡⋡|⋢⋢|⋣⋣|⋪⋪|⋫⋫|⋬⋬|⋭⋭|〈〈|〉〉|⫝̸⫝̸|がが|ぎぎ|ぐぐ|げげ|ごご|ざざ|じじ|ずず|ぜぜ|ぞぞ|だだ|ぢぢ|づづ|でで|どど|ばば|ぱぱ|びび|ぴぴ|ぶぶ|ぷぷ|べべ|ぺぺ|ぼぼ|ぽぽ|ゔゔ|ゞゞ|ガガ|ギギ|ググ|ゲゲ|ゴゴ|ザザ|ジジ|ズズ|ゼゼ|ゾゾ|ダダ|ヂヂ|ヅヅ|デデ|ドド|ババ|パパ|ビビ|ピピ|ブブ|ププ|ベベ|ペペ|ボボ|ポポ|ヴヴ|ヷヷ|ヸヸ|ヹヹ|ヺヺ|ヾヾ|豈豈|更更|車車|賈賈|滑滑|串串|句句|龜龜|龜龜|契契|金金|喇喇|奈奈|懶懶|癩癩|羅羅|蘿蘿|螺螺|裸裸|邏邏|樂樂|洛洛|烙烙|珞珞|落落|酪酪|駱駱|亂亂|卵卵|欄欄|爛爛|蘭蘭|鸞鸞|嵐嵐|濫濫|藍藍|襤襤|拉拉|臘臘|蠟蠟|廊廊|朗朗|浪浪|狼狼|郎郎|來來|冷冷|勞勞|擄擄|櫓櫓|爐爐|盧盧|老老|蘆蘆|虜虜|路路|露露|魯魯|鷺鷺|碌碌|祿祿|綠綠|菉菉|錄錄|鹿鹿|論論|壟壟|弄弄|籠籠|聾聾|牢牢|磊磊|賂賂|",
        "雷雷|壘壘|屢屢|樓樓|淚淚|漏漏|累累|縷縷|陋陋|勒勒|肋肋|凜凜|凌凌|稜稜|綾綾|菱菱|陵陵|讀讀|拏拏|樂樂|諾諾|丹丹|寧寧|怒怒|率率|異異|北北|磻磻|便便|復復|不不|泌泌|數數|索索|參參|塞塞|省省|葉葉|說說|殺殺|辰辰|沈沈|拾拾|若若|掠掠|略略|亮亮|兩兩|凉凉|梁梁|糧糧|良良|諒諒|量量|勵勵|呂呂|女女|廬廬|旅旅|濾濾|礪礪|閭閭|驪驪|麗麗|黎黎|力力|曆曆|歷歷|轢轢|年年|憐憐|戀戀|撚撚|漣漣|煉煉|璉璉|秊秊|練練|聯聯|輦輦|蓮蓮|連連|鍊鍊|列列|劣劣|咽咽|烈烈|裂裂|說說|廉廉|念念|捻捻|殮殮|簾簾|獵獵|令令|囹囹|寧寧|嶺嶺|怜怜|玲玲|瑩瑩|羚羚|聆聆|鈴鈴|零零|靈靈|領領|例例|禮禮|醴醴|隸隸|惡惡|了了|僚僚|寮寮|尿尿|料料|樂樂|燎燎|療療|蓼蓼|遼遼|龍龍|暈暈|阮阮|劉劉|杻杻|柳柳|流流|溜溜|琉琉|留留|硫硫|紐紐|類類|六六|戮戮|陸陸|倫倫|崙崙|淪淪|輪輪|律律|慄慄|栗栗|率率|隆隆|利利|吏吏|履履|易易|李李|梨梨|泥泥|理理|痢痢|罹罹|裏裏|裡裡|里里|離離|匿匿|溺溺|吝吝|燐燐|璘璘|藺藺|隣隣|鱗鱗|麟麟|林林|淋淋|臨臨|立立|笠笠|粒粒|狀狀|炙炙|識識|什什|茶茶|刺刺|切切|度度|拓拓|糖糖|宅宅|洞洞|暴暴|輻輻|行行|降降|見見|廓廓|兀兀|嗀嗀|塚塚|晴晴|凞凞|猪猪|益益|礼礼|神神|祥祥|福福|靖靖|精精|羽羽|蘒蘒|諸諸|逸逸|都都|飯飯|飼飼|館館|鶴鶴|郞郞|隷隷|侮侮|僧僧|免免|勉勉|勤勤|卑卑|喝喝|嘆嘆|器器|塀塀|墨墨|層層|屮屮|悔悔|慨慨|憎憎|懲懲|敏敏|既既|暑暑|梅梅|海海|渚渚|漢漢|煮煮|爫爫|琢琢|碑碑|社社|祉祉|祈祈|祐祐|祖祖|祝祝|禍禍|禎禎|穀穀|突突|節節|練練|縉縉|繁繁|署署|者者|臭臭|艹艹|艹艹|著著|褐褐|視視|謁謁|謹謹|賓賓|贈贈|辶辶|逸逸|難難|響響|頻頻|恵恵|𤋮𤋮|舘舘|並並|况况|全全|侀侀|充充|冀冀|勇勇|勺勺|喝喝|啕啕|喙喙|嗢嗢|塚塚|墳墳|奄奄|奔奔|婢婢|嬨嬨|廒廒|",
        "廙廙|彩彩|徭徭|惘惘|慎慎|愈愈|憎憎|慠慠|懲懲|戴戴|揄揄|搜搜|摒摒|敖敖|晴晴|朗朗|望望|杖杖|歹歹|殺殺|流流|滛滛|滋滋|漢漢|瀞瀞|煮煮|瞧瞧|爵爵|犯犯|猪猪|瑱瑱|甆甆|画画|瘝瘝|瘟瘟|益益|盛盛|直直|睊睊|着着|磌磌|窱窱|節節|类类|絛絛|練練|缾缾|者者|荒荒|華華|蝹蝹|襁襁|覆覆|視視|調調|諸諸|請請|謁謁|諾諾|諭諭|謹謹|變變|贈贈|輸輸|遲遲|醙醙|鉶鉶|陼陼|難難|靖靖|韛韛|響響|頋頋|頻頻|鬒鬒|龜龜|𢡊𢡊|𢡄𢡄|𣏕𣏕|㮝㮝|䀘䀘|䀹䀹|𥉉𥉉|𥳐𥳐|𧻓𧻓|齃齃|龎龎|יִיִ|ײַײַ|שׁשׁ|שׂשׂ|שּׁשּׁ|שּׂשּׂ|אַאַ|אָאָ|אּאּ|בּבּ|גּגּ|דּדּ|הּהּ|וּוּ|זּזּ|טּטּ|יּיּ|ךּךּ|כּכּ|לּלּ|מּמּ|נּנּ|סּסּ|ףּףּ|פּפּ|צּצּ|קּקּ|רּרּ|שּשּ|תּתּ|וֹוֹ|בֿבֿ|כֿכֿ|פֿפֿ|𐗉𐗉|𐗤𐗤|𑂚𑂚|𑂜𑂜|𑂫𑂫|𑄮𑄮|𑄯𑄯|𑍋𑍋|𑍌𑍌|𑎃𑎃|𑎅𑎅|𑎎𑎎|𑎑𑎑|𑏅𑏅|𑏇𑏇|𑏈𑏈|𑒻𑒻|𑒼𑒼|𑒾𑒾|𑖺𑖺|𑖻𑖻|𑤸𑤸|𖄡𖄡|𖄢𖄢|𖄣𖄣|𖄤𖄤|𖄥𖄥|𖄦𖄦|𖄧𖄧|𖄨𖄨|𖵨𖵨|𖵩𖵩|𖵪𖵪|𝅗𝅥𝅗𝅥|𝅘𝅥𝅘𝅥|𝅘𝅥𝅮𝅘𝅥𝅮|𝅘𝅥𝅯𝅘𝅥𝅯|𝅘𝅥𝅰𝅘𝅥𝅰|𝅘𝅥𝅱𝅘𝅥𝅱|𝅘𝅥𝅲𝅘𝅥𝅲|𝆹𝅥𝆹𝅥|𝆺𝅥𝆺𝅥|𝆹𝅥𝅮𝆹𝅥𝅮|𝆺𝅥𝅮𝆺𝅥𝅮|𝆹𝅥𝅯𝆹𝅥𝅯|𝆺𝅥𝅯𝆺𝅥𝅯|丽丽|丸丸|乁乁|𠄢𠄢|你你|侮侮|侻侻|倂倂|偺偺|備備|僧僧|像像|㒞㒞|𠘺𠘺|免免|兔兔|兤兤|具具|𠔜𠔜|㒹㒹|內內|再再|𠕋𠕋|冗冗|冤冤|仌仌|冬冬|况况|𩇟𩇟|凵凵|刃刃|㓟㓟|刻刻|剆剆|割割|剷剷|㔕㔕|勇勇|勉勉|勤勤|勺勺|包包|匆匆|北北|卉卉|卑卑|博博|即即|卽卽|卿卿|卿卿|卿卿|𠨬𠨬|灰灰|及及|叟叟|𠭣𠭣|叫叫|叱叱|吆吆|咞咞|吸吸|呈呈|周周|咢咢|哶哶|唐唐|啓啓|啣啣|善善|善善|喙喙|喫喫|喳喳|嗂嗂|圖圖|嘆嘆|圗圗|噑噑|噴噴|切切|壮壮|城城|埴埴|堍堍|型型|堲堲|報報|墬墬|𡓤𡓤|売売|壷壷|夆夆|多多|夢夢|奢奢|𡚨𡚨|𡛪𡛪|姬姬|娛娛|娧娧|",
        "姘姘|婦婦|㛮㛮|㛼㛼|嬈嬈|嬾嬾|嬾嬾|𡧈𡧈|寃寃|寘寘|寧寧|寳寳|𡬘𡬘|寿寿|将将|当当|尢尢|㞁㞁|屠屠|屮屮|峀峀|岍岍|𡷤𡷤|嵃嵃|𡷦𡷦|嵮嵮|嵫嵫|嵼嵼|巡巡|巢巢|㠯㠯|巽巽|帨帨|帽帽|幩幩|㡢㡢|𢆃𢆃|㡼㡼|庰庰|庳庳|庶庶|廊廊|𪎒𪎒|廾廾|𢌱𢌱|𢌱𢌱|舁舁|弢弢|弢弢|㣇㣇|𣊸𣊸|𦇚𦇚|形形|彫彫|㣣㣣|徚徚|忍忍|志志|忹忹|悁悁|㤺㤺|㤜㤜|悔悔|𢛔𢛔|惇惇|慈慈|慌慌|慎慎|慌慌|慺慺|憎憎|憲憲|憤憤|憯憯|懞懞|懲懲|懶懶|成成|戛戛|扝扝|抱抱|拔拔|捐捐|𢬌𢬌|挽挽|拼拼|捨捨|掃掃|揤揤|𢯱𢯱|搢搢|揅揅|掩掩|㨮㨮|摩摩|摾摾|撝撝|摷摷|㩬㩬|敏敏|敬敬|𣀊𣀊|旣旣|書書|晉晉|㬙㬙|暑暑|㬈㬈|㫤㫤|冒冒|冕冕|最最|暜暜|肭肭|䏙䏙|朗朗|望望|朡朡|杞杞|杓杓|𣏃𣏃|㭉㭉|柺柺|枅枅|桒桒|梅梅|𣑭𣑭|梎梎|栟栟|椔椔|㮝㮝|楂楂|榣榣|槪槪|檨檨|𣚣𣚣|櫛櫛|㰘㰘|次次|𣢧𣢧|歔歔|㱎㱎|歲歲|殟殟|殺殺|殻殻|𣪍𣪍|𡴋𡴋|𣫺𣫺|汎汎|𣲼𣲼|沿沿|泍泍|汧汧|洖洖|派派|海海|流流|浩浩|浸浸|涅涅|𣴞𣴞|洴洴|港港|湮湮|㴳㴳|滋滋|滇滇|𣻑𣻑|淹淹|潮潮|𣽞𣽞|𣾎𣾎|濆濆|瀹瀹|瀞瀞|瀛瀛|㶖㶖|灊灊|災災|灷灷|炭炭|𠔥𠔥|煅煅|𤉣𤉣|熜熜|𤎫𤎫|爨爨|爵爵|牐牐|𤘈𤘈|犀犀|犕犕|𤜵𤜵|𤠔𤠔|獺獺|王王|㺬㺬|玥玥|㺸㺸|㺸㺸|瑇瑇|瑜瑜|瑱瑱|璅璅|瓊瓊|㼛㼛|甤甤|𤰶𤰶|甾甾|𤲒𤲒|異異|𢆟𢆟|瘐瘐|𤾡𤾡|𤾸𤾸|𥁄𥁄|㿼㿼|䀈䀈|直直|𥃳𥃳|𥃲𥃲|𥄙𥄙|𥄳𥄳|眞眞|真真|真真|睊睊|䀹䀹|瞋瞋|䁆䁆|䂖䂖|𥐝𥐝|硎硎|碌碌|磌磌|䃣䃣|𥘦𥘦|祖祖|𥚚𥚚|𥛅𥛅|福福|秫秫|䄯䄯|穀穀|穊穊|穏穏|𥥼𥥼|𥪧𥪧|𥪧𥪧|竮竮|䈂䈂|𥮫𥮫|篆篆|築築|䈧䈧|𥲀𥲀|糒糒|䊠䊠|糨糨|糣糣|紀紀|𥾆𥾆|絣絣|䌁䌁|緇緇|縂縂|繅繅|䌴䌴|𦈨𦈨|𦉇𦉇|䍙䍙|𦋙𦋙|罺罺|𦌾𦌾|羕羕|翺翺|者者|𦓚𦓚|𦔣𦔣|聠聠|𦖨𦖨|聰聰|𣍟𣍟|䏕䏕|育育|脃脃|䐋䐋|脾脾|媵媵|𦞧𦞧|𦞵𦞵|𣎓𣎓|𣎜𣎜|舁舁|舄舄|辞辞|䑫䑫|芑芑|芋芋|",
        "芝芝|劳劳|花花|芳芳|芽芽|苦苦|𦬼𦬼|若若|茝茝|荣荣|莭莭|茣茣|莽莽|菧菧|著著|荓荓|菊菊|菌菌|菜菜|𦰶𦰶|𦵫𦵫|𦳕𦳕|䔫䔫|蓱蓱|蓳蓳|蔖蔖|𧏊𧏊|蕤蕤|𦼬𦼬|䕝䕝|䕡䕡|𦾱𦾱|𧃒𧃒|䕫䕫|虐虐|虜虜|虧虧|虩虩|蚩蚩|蚈蚈|蜎蜎|蛢蛢|蝹蝹|蜨蜨|蝫蝫|螆螆|䗗䗗|蟡蟡|蠁蠁|䗹䗹|衠衠|衣衣|𧙧𧙧|裗裗|裞裞|䘵䘵|裺裺|㒻㒻|𧢮𧢮|𧥦𧥦|䚾䚾|䛇䛇|誠誠|諭諭|變變|豕豕|𧲨𧲨|貫貫|賁賁|贛贛|起起|𧼯𧼯|𠠄𠠄|跋跋|趼趼|跰跰|𠣞𠣞|軔軔|輸輸|𨗒𨗒|𨗭𨗭|邔邔|郱郱|鄑鄑|𨜮𨜮|鄛鄛|鈸鈸|鋗鋗|鋘鋘|鉼鉼|鏹鏹|鐕鐕|𨯺𨯺|開開|䦕䦕|閷閷|𨵷𨵷|䧦䧦|雃雃|嶲嶲|霣霣|𩅅𩅅|𩈚𩈚|䩮䩮|䩶䩶|韠韠|𩐊𩐊|䪲䪲|𩒖𩒖|頋頋|頋頋|頩頩|𩖶𩖶|飢飢|䬳䬳|餩餩|馧馧|駂駂|駾駾|䯎䯎|𩬰𩬰|鬒鬒|鱀鱀|鳽鳽|䳎䳎|䳭䳭|鵧鵧|𪃎𪃎|䳸䳸|𪄅𪄅|𪈎𪈎|𪊑𪊑|麻麻|䵖䵖|黹黹|黾黾|鼅鼅|鼏鼏|鼖鼖|鼻鼻|𪘀𪘀|",
    ]
    constant BM25_CANONICAL_COMPOSE_CHUNKS to [
        "ÀÀ|ÁÁ|ÂÂ|ÃÃ|ÄÄ|ÅÅ|ÇÇ|ÈÈ|ÉÉ|ÊÊ|ËË|ÌÌ|ÍÍ|ÎÎ|ÏÏ|ÑÑ|ÒÒ|ÓÓ|ÔÔ|ÕÕ|ÖÖ|ÙÙ|ÚÚ|ÛÛ|ÜÜ|ÝÝ|àà|áá|ââ|ãã|ää|åå|çç|èè|éé|êê|ëë|ìì|íí|îî|ïï|ññ|òò|óó|ôô|õõ|öö|ùù|úú|ûû|üü|ýý|ÿÿ|ĀĀ|āā|ĂĂ|ăă|ĄĄ|ąą|ĆĆ|ćć|ĈĈ|ĉĉ|ĊĊ|ċċ|ČČ|čč|ĎĎ|ďď|ĒĒ|ēē|ĔĔ|ĕĕ|ĖĖ|ėė|ĘĘ|ęę|ĚĚ|ěě|ĜĜ|ĝĝ|ĞĞ|ğğ|ĠĠ|ġġ|ĢĢ|ģģ|ĤĤ|ĥĥ|ĨĨ|ĩĩ|ĪĪ|īī|ĬĬ|ĭĭ|ĮĮ|įį|İİ|ĴĴ|ĵĵ|ĶĶ|ķķ|ĹĹ|ĺĺ|ĻĻ|ļļ|ĽĽ|ľľ|ŃŃ|ńń|ŅŅ|ņņ|ŇŇ|ňň|ŌŌ|ōō|ŎŎ|ŏŏ|ŐŐ|őő|ŔŔ|ŕŕ|ŖŖ|ŗŗ|ŘŘ|řř|ŚŚ|śś|ŜŜ|ŝŝ|ŞŞ|şş|ŠŠ|šš|ŢŢ|ţţ|ŤŤ|ťť|ŨŨ|ũũ|ŪŪ|ūū|ŬŬ|ŭŭ|ŮŮ|ůů|ŰŰ|űű|ŲŲ|ųų|ŴŴ|ŵŵ|ŶŶ|ŷŷ|ŸŸ|ŹŹ|źź|ŻŻ|żż|ŽŽ|žž|ƠƠ|ơơ|ƯƯ|ưư|ǍǍ|ǎǎ|ǏǏ|ǐǐ|ǑǑ|ǒǒ|ǓǓ|ǔǔ|ǕǕ|ǖǖ|ǗǗ|ǘǘ|ǙǙ|ǚǚ|ǛǛ|ǜǜ|ǞǞ|ǟǟ|ǠǠ|ǡǡ|ǢǢ|ǣǣ|ǦǦ|ǧǧ|ǨǨ|ǩǩ|ǪǪ|ǫǫ|ǬǬ|ǭǭ|ǮǮ|ǯǯ|ǰǰ|ǴǴ|ǵǵ|ǸǸ|ǹǹ|ǺǺ|ǻǻ|ǼǼ|ǽǽ|ǾǾ|ǿǿ|ȀȀ|ȁȁ|ȂȂ|ȃȃ|ȄȄ|ȅȅ|ȆȆ|ȇȇ|ȈȈ|ȉȉ|ȊȊ|ȋȋ|ȌȌ|ȍȍ|ȎȎ|ȏȏ|ȐȐ|",
        "ȑȑ|ȒȒ|ȓȓ|ȔȔ|ȕȕ|ȖȖ|ȗȗ|ȘȘ|șș|ȚȚ|țț|ȞȞ|ȟȟ|ȦȦ|ȧȧ|ȨȨ|ȩȩ|ȪȪ|ȫȫ|ȬȬ|ȭȭ|ȮȮ|ȯȯ|ȰȰ|ȱȱ|ȲȲ|ȳȳ|΅΅|ΆΆ|ΈΈ|ΉΉ|ΊΊ|ΌΌ|ΎΎ|ΏΏ|ΐΐ|ΪΪ|ΫΫ|άά|έέ|ήή|ίί|ΰΰ|ϊϊ|ϋϋ|όό|ύύ|ώώ|ϓϓ|ϔϔ|ЀЀ|ЁЁ|ЃЃ|ЇЇ|ЌЌ|ЍЍ|ЎЎ|ЙЙ|йй|ѐѐ|ёё|ѓѓ|її|ќќ|ѝѝ|ўў|ѶѶ|ѷѷ|ӁӁ|ӂӂ|ӐӐ|ӑӑ|ӒӒ|ӓӓ|ӖӖ|ӗӗ|ӚӚ|ӛӛ|ӜӜ|ӝӝ|ӞӞ|ӟӟ|ӢӢ|ӣӣ|ӤӤ|ӥӥ|ӦӦ|ӧӧ|ӪӪ|ӫӫ|ӬӬ|ӭӭ|ӮӮ|ӯӯ|ӰӰ|ӱӱ|ӲӲ|ӳӳ|ӴӴ|ӵӵ|ӸӸ|ӹӹ|آآ|أأ|ؤؤ|إإ|ئئ|ۀۀ|ۂۂ|ۓۓ|ऩऩ|ऱऱ|ऴऴ|োো|ৌৌ|ୈୈ|ୋୋ|ୌୌ|ஔஔ|ொொ|ோோ|ௌௌ|ైై|ೀೀ|ೇೇ|ೈೈ|ೊೊ|ೋೋ|ൊൊ|ോോ|ൌൌ|ේේ|ොො|ෝෝ|ෞෞ|ဦဦ|ᬆᬆ|ᬈᬈ|ᬊᬊ|ᬌᬌ|ᬎᬎ|ᬒᬒ|ᬻᬻ|ᬽᬽ|ᭀᭀ|ᭁᭁ|ᭃᭃ|ḀḀ|ḁḁ|ḂḂ|ḃḃ|ḄḄ|ḅḅ|ḆḆ|ḇḇ|ḈḈ|ḉḉ|ḊḊ|ḋḋ|ḌḌ|ḍḍ|ḎḎ|ḏḏ|ḐḐ|ḑḑ|ḒḒ|ḓḓ|ḔḔ|ḕḕ|ḖḖ|ḗḗ|ḘḘ|ḙḙ|ḚḚ|ḛḛ|ḜḜ|ḝḝ|ḞḞ|ḟḟ|ḠḠ|ḡḡ|ḢḢ|ḣḣ|ḤḤ|ḥḥ|ḦḦ|ḧḧ|ḨḨ|ḩḩ|ḪḪ|ḫḫ|ḬḬ|ḭḭ|ḮḮ|ḯḯ|ḰḰ|ḱḱ|ḲḲ|ḳḳ|ḴḴ|ḵḵ|ḶḶ|ḷḷ|ḸḸ|ḹḹ|ḺḺ|ḻḻ|ḼḼ|ḽḽ|ḾḾ|ḿḿ|ṀṀ|ṁṁ|ṂṂ|ṃṃ|ṄṄ|ṅṅ|ṆṆ|ṇṇ|ṈṈ|ṉṉ|ṊṊ|ṋṋ|ṌṌ|ṍṍ|",
        "ṎṎ|ṏṏ|ṐṐ|ṑṑ|ṒṒ|ṓṓ|ṔṔ|ṕṕ|ṖṖ|ṗṗ|ṘṘ|ṙṙ|ṚṚ|ṛṛ|ṜṜ|ṝṝ|ṞṞ|ṟṟ|ṠṠ|ṡṡ|ṢṢ|ṣṣ|ṤṤ|ṥṥ|ṦṦ|ṧṧ|ṨṨ|ṩṩ|ṪṪ|ṫṫ|ṬṬ|ṭṭ|ṮṮ|ṯṯ|ṰṰ|ṱṱ|ṲṲ|ṳṳ|ṴṴ|ṵṵ|ṶṶ|ṷṷ|ṸṸ|ṹṹ|ṺṺ|ṻṻ|ṼṼ|ṽṽ|ṾṾ|ṿṿ|ẀẀ|ẁẁ|ẂẂ|ẃẃ|ẄẄ|ẅẅ|ẆẆ|ẇẇ|ẈẈ|ẉẉ|ẊẊ|ẋẋ|ẌẌ|ẍẍ|ẎẎ|ẏẏ|ẐẐ|ẑẑ|ẒẒ|ẓẓ|ẔẔ|ẕẕ|ẖẖ|ẗẗ|ẘẘ|ẙẙ|ẛẛ|ẠẠ|ạạ|ẢẢ|ảả|ẤẤ|ấấ|ẦẦ|ầầ|ẨẨ|ẩẩ|ẪẪ|ẫẫ|ẬẬ|ậậ|ẮẮ|ắắ|ẰẰ|ằằ|ẲẲ|ẳẳ|ẴẴ|ẵẵ|ẶẶ|ặặ|ẸẸ|ẹẹ|ẺẺ|ẻẻ|ẼẼ|ẽẽ|ẾẾ|ếế|ỀỀ|ềề|ỂỂ|ểể|ỄỄ|ễễ|ỆỆ|ệệ|ỈỈ|ỉỉ|ỊỊ|ịị|ỌỌ|ọọ|ỎỎ|ỏỏ|ỐỐ|ốố|ỒỒ|ồồ|ỔỔ|ổổ|ỖỖ|ỗỗ|ỘỘ|ộộ|ỚỚ|ớớ|ỜỜ|ờờ|ỞỞ|ởở|ỠỠ|ỡỡ|ỢỢ|ợợ|ỤỤ|ụụ|ỦỦ|ủủ|ỨỨ|ứứ|ỪỪ|ừừ|ỬỬ|ửử|ỮỮ|ữữ|ỰỰ|ựự|ỲỲ|ỳỳ|ỴỴ|ỵỵ|ỶỶ|ỷỷ|ỸỸ|ỹỹ|ἀἀ|ἁἁ|ἂἂ|ἃἃ|ἄἄ|ἅἅ|ἆἆ|ἇἇ|ἈἈ|ἉἉ|ἊἊ|ἋἋ|ἌἌ|ἍἍ|ἎἎ|ἏἏ|ἐἐ|ἑἑ|ἒἒ|ἓἓ|ἔἔ|ἕἕ|ἘἘ|ἙἙ|ἚἚ|ἛἛ|ἜἜ|ἝἝ|ἠἠ|ἡἡ|ἢἢ|ἣἣ|ἤἤ|ἥἥ|ἦἦ|ἧἧ|ἨἨ|ἩἩ|ἪἪ|ἫἫ|ἬἬ|ἭἭ|ἮἮ|ἯἯ|ἰἰ|ἱἱ|ἲἲ|ἳἳ|ἴἴ|ἵἵ|ἶἶ|ἷἷ|ἸἸ|ἹἹ|ἺἺ|ἻἻ|ἼἼ|ἽἽ|",
        "ἾἾ|ἿἿ|ὀὀ|ὁὁ|ὂὂ|ὃὃ|ὄὄ|ὅὅ|ὈὈ|ὉὉ|ὊὊ|ὋὋ|ὌὌ|ὍὍ|ὐὐ|ὑὑ|ὒὒ|ὓὓ|ὔὔ|ὕὕ|ὖὖ|ὗὗ|ὙὙ|ὛὛ|ὝὝ|ὟὟ|ὠὠ|ὡὡ|ὢὢ|ὣὣ|ὤὤ|ὥὥ|ὦὦ|ὧὧ|ὨὨ|ὩὩ|ὪὪ|ὫὫ|ὬὬ|ὭὭ|ὮὮ|ὯὯ|ὰὰ|ὲὲ|ὴὴ|ὶὶ|ὸὸ|ὺὺ|ὼὼ|ᾀᾀ|ᾁᾁ|ᾂᾂ|ᾃᾃ|ᾄᾄ|ᾅᾅ|ᾆᾆ|ᾇᾇ|ᾈᾈ|ᾉᾉ|ᾊᾊ|ᾋᾋ|ᾌᾌ|ᾍᾍ|ᾎᾎ|ᾏᾏ|ᾐᾐ|ᾑᾑ|ᾒᾒ|ᾓᾓ|ᾔᾔ|ᾕᾕ|ᾖᾖ|ᾗᾗ|ᾘᾘ|ᾙᾙ|ᾚᾚ|ᾛᾛ|ᾜᾜ|ᾝᾝ|ᾞᾞ|ᾟᾟ|ᾠᾠ|ᾡᾡ|ᾢᾢ|ᾣᾣ|ᾤᾤ|ᾥᾥ|ᾦᾦ|ᾧᾧ|ᾨᾨ|ᾩᾩ|ᾪᾪ|ᾫᾫ|ᾬᾬ|ᾭᾭ|ᾮᾮ|ᾯᾯ|ᾰᾰ|ᾱᾱ|ᾲᾲ|ᾳᾳ|ᾴᾴ|ᾶᾶ|ᾷᾷ|ᾸᾸ|ᾹᾹ|ᾺᾺ|ᾼᾼ|῁῁|ῂῂ|ῃῃ|ῄῄ|ῆῆ|ῇῇ|ῈῈ|ῊῊ|ῌῌ|῍῍|῎῎|῏῏|ῐῐ|ῑῑ|ῒῒ|ῖῖ|ῗῗ|ῘῘ|ῙῙ|ῚῚ|῝῝|῞῞|῟῟|ῠῠ|ῡῡ|ῢῢ|ῤῤ|ῥῥ|ῦῦ|ῧῧ|ῨῨ|ῩῩ|ῪῪ|ῬῬ|῭῭|ῲῲ|ῳῳ|ῴῴ|ῶῶ|ῷῷ|ῸῸ|ῺῺ|ῼῼ|↚↚|↛↛|↮↮|⇍⇍|⇎⇎|⇏⇏|∄∄|∉∉|∌∌|∤∤|∦∦|≁≁|≄≄|≇≇|≉≉|≠≠|≢≢|≭≭|≮≮|≯≯|≰≰|≱≱|≴≴|≵≵|≸≸|≹≹|⊀⊀|⊁⊁|⊄⊄|⊅⊅|⊈⊈|⊉⊉|⊬⊬|⊭⊭|⊮⊮|⊯⊯|⋠⋠|⋡⋡|⋢⋢|⋣⋣|⋪⋪|⋫⋫|⋬⋬|⋭⋭|がが|ぎぎ|ぐぐ|げげ|ごご|ざざ|じじ|ずず|ぜぜ|ぞぞ|だだ|ぢぢ|づづ|でで|どど|ばば|ぱぱ|びび|ぴぴ|ぶぶ|ぷぷ|べべ|ぺぺ|ぼぼ|ぽぽ|ゔゔ|ゞゞ|ガガ|ギギ|ググ|",
        "ゲゲ|ゴゴ|ザザ|ジジ|ズズ|ゼゼ|ゾゾ|ダダ|ヂヂ|ヅヅ|デデ|ドド|ババ|パパ|ビビ|ピピ|ブブ|ププ|ベベ|ペペ|ボボ|ポポ|ヴヴ|ヷヷ|ヸヸ|ヹヹ|ヺヺ|ヾヾ|𐗉𐗉|𐗤𐗤|𑂚𑂚|𑂜𑂜|𑂫𑂫|𑄮𑄮|𑄯𑄯|𑍋𑍋|𑍌𑍌|𑎃𑎃|𑎅𑎅|𑎎𑎎|𑎑𑎑|𑏅𑏅|𑏇𑏇|𑏈𑏈|𑒻𑒻|𑒼𑒼|𑒾𑒾|𑖺𑖺|𑖻𑖻|𑤸𑤸|𖄡𖄡|𖄢𖄢|𖄣𖄣|𖄤𖄤|𖄥𖄥|𖄦𖄦|𖄧𖄧|𖄨𖄨|𖵨𖵨|𖵩𖵩|𖵪𖵪|",
    ]

    set _bm25_build_canonical_decomp_table to to()
        set bm25_bcd_data to text.join(BM25_CANONICAL_DECOMP_CHUNKS, "")
        set bm25_bcd_table to collections.defaultdict(nothing)
        set bm25_bcd_i to 0
        set bm25_bcd_n to length(bm25_bcd_data)
        while bm25_bcd_i < bm25_bcd_n
            set bm25_bcd_key to text.slice(bm25_bcd_data, bm25_bcd_i, 1)
            set bm25_bcd_i to bm25_bcd_i + 1
            set bm25_bcd_start to bm25_bcd_i
            while bm25_bcd_i < bm25_bcd_n
                if text.slice(bm25_bcd_data, bm25_bcd_i, 1) is "|" then
                    break
                end
                set bm25_bcd_i to bm25_bcd_i + 1
            end
            set bm25_bcd_table to collections.put(bm25_bcd_table, bm25_bcd_key, text.slice(bm25_bcd_data, bm25_bcd_start, bm25_bcd_i - bm25_bcd_start))
            set bm25_bcd_i to bm25_bcd_i + 1
        end
        give back bm25_bcd_table
    end

    set _bm25_build_canonical_compose_table to to()
        set bm25_bcc_data to text.join(BM25_CANONICAL_COMPOSE_CHUNKS, "")
        set bm25_bcc_table to collections.defaultdict(nothing)
        set bm25_bcc_i to 0
        set bm25_bcc_n to length(bm25_bcc_data)
        while bm25_bcc_i + 3 < bm25_bcc_n
            set bm25_bcc_base to text.slice(bm25_bcc_data, bm25_bcc_i, 1)
            set bm25_bcc_mark to text.slice(bm25_bcc_data, bm25_bcc_i + 1, 1)
            set bm25_bcc_comp to text.slice(bm25_bcc_data, bm25_bcc_i + 2, 1)
            set bm25_bcc_table to collections.put(bm25_bcc_table, bm25_bcc_base + bm25_bcc_mark, bm25_bcc_comp)
            set bm25_bcc_i to bm25_bcc_i + 4
        end
        give back bm25_bcc_table
    end

    set _bm25_canonical_decomp_table to _bm25_build_canonical_decomp_table()
    set _bm25_canonical_compose_table to _bm25_build_canonical_compose_table()

    set _bm25_char_codepoint to to(ch)
        set bm25_ccp_bytes to bytes.from_text(ch)
        set bm25_ccp_n to length(bm25_ccp_bytes)
        if bm25_ccp_n is 1 then
            give back bm25_ccp_bytes[0]
        end
        if bm25_ccp_n is 2 then
            give back (bm25_ccp_bytes[0] - 192) * 64 + (bm25_ccp_bytes[1] - 128)
        end
        if bm25_ccp_n is 3 then
            give back (bm25_ccp_bytes[0] - 224) * 4096 + (bm25_ccp_bytes[1] - 128) * 64 + (bm25_ccp_bytes[2] - 128)
        end
        if bm25_ccp_n is 4 then
            give back (bm25_ccp_bytes[0] - 240) * 262144 + (bm25_ccp_bytes[1] - 128) * 4096 + (bm25_ccp_bytes[2] - 128) * 64 + (bm25_ccp_bytes[3] - 128)
        end
        _bm25_fail("text must be valid UTF-8")
        give back 0
    end

    set _bm25_codepoint_char to to(cp)
        set bm25_cpc_bytes to _bm25_utf8_append([], cp)
        give back bytes.text(bm25_cpc_bytes)
    end

    set _bm25_compose_canonical_pair to to(base, mark)
        set bm25_ccp_found to collections.get(_bm25_canonical_compose_table, base + mark)
        if bm25_ccp_found.value is not nothing then
            give back bm25_ccp_found.value
        end
        // Algorithmic Hangul composition: L + V -> LV, LV + T -> LVT.
        set bm25_ccp_base_cp to _bm25_char_codepoint(base)
        set bm25_ccp_mark_cp to _bm25_char_codepoint(mark)
        if bm25_ccp_base_cp >= 4352 and bm25_ccp_base_cp <= 4370 then
            if bm25_ccp_mark_cp >= 4449 and bm25_ccp_mark_cp <= 4469 then
                set bm25_ccp_index to (bm25_ccp_base_cp - 4352) * 21 + (bm25_ccp_mark_cp - 4449)
                give back _bm25_codepoint_char(44032 + bm25_ccp_index * 28)
            end
        end
        if bm25_ccp_base_cp >= 44032 and bm25_ccp_base_cp <= 55203 then
            if (bm25_ccp_base_cp - 44032) % 28 is 0 then
                if bm25_ccp_mark_cp >= 4520 and bm25_ccp_mark_cp <= 4546 then
                    give back _bm25_codepoint_char(bm25_ccp_base_cp + (bm25_ccp_mark_cp - 4519))
                end
            end
        end
        give back ""
    end

    set _bm25_canonical_compose to to(value)
        // Pure ASCII has no canonical decompositions, Hangul, or combining marks.
        if length(bytes.from_text(value)) is length(value) then
            give back value
        end
        set bm25_cc_chars to []
        set bm25_cc_in_i to 0
        set bm25_cc_in_n to length(value)
        while bm25_cc_in_i < bm25_cc_in_n
            set bm25_cc_ch to text.slice(value, bm25_cc_in_i, 1)
            set bm25_cc_cp to _bm25_char_codepoint(bm25_cc_ch)
            if bm25_cc_cp >= 44032 and bm25_cc_cp <= 55203 then
                set bm25_cc_sindex to bm25_cc_cp - 44032
                set bm25_cc_lindex to math.floor(bm25_cc_sindex / 588)
                set bm25_cc_vindex to math.floor((bm25_cc_sindex % 588) / 28)
                set bm25_cc_tindex to bm25_cc_sindex % 28
                append("bm25_cc_chars", text.slice(BM25_HANGUL_L_JAMO, bm25_cc_lindex, 1))
                append("bm25_cc_chars", text.slice(BM25_HANGUL_V_JAMO, bm25_cc_vindex, 1))
                if bm25_cc_tindex > 0 then
                    append("bm25_cc_chars", text.slice(BM25_HANGUL_T_JAMO, bm25_cc_tindex - 1, 1))
                end
            else
                set bm25_cc_found to collections.get(_bm25_canonical_decomp_table, bm25_cc_ch)
                if bm25_cc_found.value is not nothing then
                    set bm25_cc_seq to bm25_cc_found.value
                    set bm25_cc_seq_i to 0
                    while bm25_cc_seq_i < length(bm25_cc_seq)
                        append("bm25_cc_chars", text.slice(bm25_cc_seq, bm25_cc_seq_i, 1))
                        set bm25_cc_seq_i to bm25_cc_seq_i + 1
                    end
                else
                    append("bm25_cc_chars", bm25_cc_ch)
                end
            end
            set bm25_cc_in_i to bm25_cc_in_i + 1
        end
        set bm25_cc_n to length(bm25_cc_chars)
        set bm25_cc_out to []
        set bm25_cc_i to 0
        while bm25_cc_i < bm25_cc_n
            set bm25_cc_ch to bm25_cc_chars[bm25_cc_i]
            if _bm25_mark_class(bm25_cc_ch) > 0 then
                // Leading non-starters: canonical ordering only.
                set bm25_cc_lead to []
                set bm25_cc_j to bm25_cc_i
                while bm25_cc_j < bm25_cc_n
                    set bm25_cc_next to bm25_cc_chars[bm25_cc_j]
                    if _bm25_mark_class(bm25_cc_next) is 0 then
                        break
                    end
                    append("bm25_cc_lead", bm25_cc_next)
                    set bm25_cc_j to bm25_cc_j + 1
                end
                for each bm25_cc_sorted_mark in _bm25_sort_marks(bm25_cc_lead)
                    append("bm25_cc_out", bm25_cc_sorted_mark)
                end
                set bm25_cc_i to bm25_cc_j
            else
                set bm25_cc_base to bm25_cc_ch
                set bm25_cc_blocked to no
                set bm25_cc_i to bm25_cc_i + 1
                while bm25_cc_i < bm25_cc_n
                    set bm25_cc_next to bm25_cc_chars[bm25_cc_i]
                    if _bm25_mark_class(bm25_cc_next) > 0 then
                        set bm25_cc_marks to []
                        set bm25_cc_j to bm25_cc_i
                        while bm25_cc_j < bm25_cc_n
                            set bm25_cc_mark to bm25_cc_chars[bm25_cc_j]
                            if _bm25_mark_class(bm25_cc_mark) is 0 then
                                break
                            end
                            append("bm25_cc_marks", bm25_cc_mark)
                            set bm25_cc_j to bm25_cc_j + 1
                        end
                        set bm25_cc_i to bm25_cc_j
                        set bm25_cc_sorted to _bm25_sort_marks(bm25_cc_marks)
                        for each bm25_cc_mark2 in bm25_cc_sorted
                            if bm25_cc_blocked then
                                append("bm25_cc_out", bm25_cc_mark2)
                            else
                                set bm25_cc_joined to _bm25_compose_canonical_pair(bm25_cc_base, bm25_cc_mark2)
                                if bm25_cc_joined is not "" then
                                    set bm25_cc_base to bm25_cc_joined
                                else
                                    append("bm25_cc_out", bm25_cc_base)
                                    append("bm25_cc_out", bm25_cc_mark2)
                                    set bm25_cc_blocked to yes
                                end
                            end
                        end
                    else
                        if bm25_cc_blocked then
                            break
                        end
                        set bm25_cc_joined to _bm25_compose_canonical_pair(bm25_cc_base, bm25_cc_next)
                        if bm25_cc_joined is "" then
                            break
                        end
                        set bm25_cc_base to bm25_cc_joined
                        set bm25_cc_i to bm25_cc_i + 1
                    end
                end
                if not bm25_cc_blocked then
                    append("bm25_cc_out", bm25_cc_base)
                end
            end
        end
        give back text.join(bm25_cc_out, "")
    end

    set _bm25_normalize_token to to(raw, lower)
        set bm25_nt_value to text.trim(raw)
        if bm25_nt_value is "" then
            // A whitespace-only raw token still validates as UTF-8 before
            // returning the empty normalized token.
            if length(raw) > 0 then
                _bm25_validate_utf8(raw)
            end
            give back ""
        end
        // If trimming dropped edge characters, validate the entire raw token
        // so an invalid byte stripped at an edge cannot bypass validation.
        if length(bm25_nt_value) is not length(raw) then
            _bm25_validate_utf8(raw)
        end
        // UTF-8 is byte-length-preserving for ASCII; any non-ASCII character
        // expands to two or more bytes. Pure ASCII validates the byte list
        // already fetched for this length check. Non-ASCII tokens fall through
        // to compatibility folding, whose decoder validates UTF-8 in the same
        // pass instead of scanning the token twice.
        set bm25_nt_bytes to bytes.from_text(bm25_nt_value)
        if length(bm25_nt_bytes) is length(bm25_nt_value) then
            // Callers validate the complete input before normalization runs;
            // this path stays fast for large pure-ASCII list corpora.
            if lower then
                give back lowercase(bm25_nt_value)
            end
            give back bm25_nt_value
        end
        set bm25_nt_value to _bm25_compat_fold(bm25_nt_value)
        if lower then
            set bm25_nt_value to _bm25_lowercase_text(bm25_nt_value)
        end
        give back _bm25_canonical_compose(bm25_nt_value)
    end

    set _bm25_lowercase to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["lowercase", "lower"], yes), "lowercase")
    end

    set _bm25_keep_numbers to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["keep_numbers", "keep_numeric"], yes), "keep_numbers")
    end

    set _bm25_min_length to to(options)
        set bm25_ml_value to _bm25_option(options, ["min_length", "min_len"], 1)
        if bm25_ml_value is yes then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value is no then
            _bm25_fail("min_length must be a whole number")
        end
        if not _bm25_is_finite(bm25_ml_value) then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value % 1 is not 0 then
            _bm25_fail("min_length must be a whole number")
        end
        if bm25_ml_value < 0 then
            _bm25_fail("min_length must not be negative")
        end
        if bm25_ml_value > BM25_MAX_COUNT then
            _bm25_fail("min_length must be at most " + to_text(BM25_MAX_COUNT))
        end
        give back bm25_ml_value
    end

    set _bm25_stopwords to to(options, lower)
        set bm25_sw_raw to []
        set bm25_sw_found to no
        if is_record(options) then
            set bm25_sw_option_keys to keys(options)
            for each bm25_sw_name in ["stopwords", "stop_words", "stop"]
                if bm25_sw_name is in bm25_sw_option_keys then
                    set bm25_sw_candidate to collections.field(options, bm25_sw_name)
                    if bm25_sw_candidate is nothing then
                        _bm25_fail("stopwords must be text or a list of text")
                    end
                    if bm25_sw_found is no then
                        set bm25_sw_raw to bm25_sw_candidate
                        set bm25_sw_found to yes
                    end
                end
            end
        end
        if is_text(bm25_sw_raw) then
            _bm25_guard_chars(bm25_sw_raw, "stopwords")
            if text.count(bm25_sw_raw, ",") + 1 > BM25_MAX_STOPWORDS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_STOPWORDS) + " terms")
            end
            set bm25_sw_raw to text.split(bm25_sw_raw, ",")
        end
        if not is_list(bm25_sw_raw) then
            _bm25_fail("stopwords must be text or a list of text")
        end
        if length(bm25_sw_raw) > BM25_MAX_STOPWORDS then
            _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_STOPWORDS) + " terms")
        end
        // Validate every raw stopword entry before any join so a list of many
        // large (or non-text) entries cannot force an unbounded aggregate
        // string allocation ahead of the per-entry budgets below.
        set bm25_sw_pre_chars to 0
        for each bm25_sw_pre_item in bm25_sw_raw
            if not is_text(bm25_sw_pre_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            _bm25_guard_token_chars(bm25_sw_pre_item, "stopwords")
            set bm25_sw_pre_chars to bm25_sw_pre_chars + length(bm25_sw_pre_item)
            if bm25_sw_pre_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            _bm25_validate_utf8(bm25_sw_pre_item)
        end
        set bm25_sw_out to []
        set bm25_sw_chars to 0
        set bm25_sw_raw_chars to 0
        set bm25_sw_norm_chars to 0
        for each bm25_sw_item in bm25_sw_raw
            if not is_text(bm25_sw_item) then
                _bm25_fail("stopwords must be text or a list of text")
            end
            _bm25_guard_token_chars(bm25_sw_item, "stopwords")
            set bm25_sw_raw_chars to bm25_sw_raw_chars + length(bm25_sw_item)
            if bm25_sw_raw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            set bm25_sw_norm_chars to bm25_sw_norm_chars + _bm25_normalize_token_work(length(bm25_sw_item))
            _bm25_guard_normalize_work(bm25_sw_norm_chars)
            set bm25_sw_word to _bm25_normalize_token(bm25_sw_item, lower)
            _bm25_guard_token_chars(bm25_sw_word, "stopwords")
            set bm25_sw_chars to bm25_sw_chars + length(bm25_sw_word)
            if bm25_sw_chars > BM25_MAX_INPUT_CHARS then
                _bm25_fail("stopwords must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
            end
            if bm25_sw_word is not "" then
                set bm25_sw_has_content to regex.is_match(bm25_sw_word, ASCII_ALNUM_PATTERN)
                if bm25_sw_has_content is no then
                    set bm25_sw_has_content to _bm25_has_content(bm25_sw_word)
                end
                if bm25_sw_has_content then
                    append("bm25_sw_out", bm25_sw_word)
                end
            end
        end
        give back bm25_sw_out
    end

    set _bm25_nonempty_tokens to to(parts)
        set bm25_ne_out to []
        for each bm25_ne_part in parts
            if bm25_ne_part is not "" then
                append("bm25_ne_out", bm25_ne_part)
            end
        end
        give back bm25_ne_out
    end

    set _bm25_guard_text_token_count to to(value, label)
        set bm25_gtt_norm to text.trim(regex.replace(value, SPLIT_PATTERN, " "))
        if bm25_gtt_norm is "" then
            give back 0
        end
        set bm25_gtt_count to text.count(bm25_gtt_norm, " ") + 1
        if bm25_gtt_count > BM25_MAX_TOKENS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
        end
        give back bm25_gtt_count
    end

    set _bm25_raw_terms to to(value, label)
        if is_text(value) then
            _bm25_guard_chars(value, label)
            _bm25_validate_utf8(value)
            _bm25_guard_text_token_count(value, label)
            set bm25_rt_split to _bm25_nonempty_tokens(regex.split(value, SPLIT_PATTERN))
            if length(bm25_rt_split) > BM25_MAX_TOKENS then
                _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
            end
            give back bm25_rt_split
        end
        if is_list(value) then
            if length(value) > BM25_MAX_TOKENS then
                _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
            end
            // Validate every raw list token before trimming or normalization.
            set bm25_rt_raw_chars to 0
            for each bm25_rt_item in value
                if not is_text(bm25_rt_item) then
                    _bm25_fail(label + " must be text or a list of text tokens")
                end
                _bm25_guard_token_chars(bm25_rt_item, label + " token")
                _bm25_validate_utf8(bm25_rt_item)
                set bm25_rt_raw_chars to bm25_rt_raw_chars + length(bm25_rt_item)
                if bm25_rt_raw_chars > BM25_MAX_INPUT_CHARS then
                    _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
            end
            set bm25_rt_out to []
            set bm25_rt_chars to 0
            for each bm25_rt_item in value
                set bm25_rt_token to text.trim(bm25_rt_item)
                _bm25_guard_token_chars(bm25_rt_token, label + " token")
                set bm25_rt_chars to bm25_rt_chars + length(bm25_rt_token)
                if bm25_rt_chars > BM25_MAX_INPUT_CHARS then
                    _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                append("bm25_rt_out", bm25_rt_token)
            end
            give back bm25_rt_out
        end
        _bm25_fail(label + " must be text or a list of text tokens")
        give back []
    end

    // Bounded byte-order sort. Inputs are already capped by the caller, and
    // a conservative merge-sort upper bound (ceil(log2 n) * (n + total
    // bytes)) is checked before invoking the native sorter, so adversarial
    // shared-prefix lists fail closed before any comparison work is paid while
    // benign long tokens remain accepted.
    set _bm25_sort_values_budgeted to to(values, label, budget)
        set bm25_svb_n to length(values)
        set bm25_svb_limit to BM25_MAX_COMPARE_CHARS
        if budget is not nothing then
            set bm25_svb_limit to budget
        end
        if bm25_svb_n < 2 then
            give back values
        end
        set bm25_svb_levels to 0
        set bm25_svb_span to 1
        while bm25_svb_span < bm25_svb_n
            set bm25_svb_span to bm25_svb_span * 2
            set bm25_svb_levels to bm25_svb_levels + 1
        end
        set bm25_svb_total_bytes to 0
        for each bm25_svb_value in values
            set bm25_svb_total_bytes to bm25_svb_total_bytes + length(bytes.from_text(bm25_svb_value))
        end
        set bm25_svb_used to bm25_svb_levels * (bm25_svb_n + bm25_svb_total_bytes)
        if bm25_svb_used > bm25_svb_limit then
            _bm25_fail(label + " requires more than " + to_text(bm25_svb_limit) + " byte comparisons")
        end
        give back sort(values)
    end

    set _bm25_sorted_unique to to(values)
        set bm25_su_sorted to _bm25_sort_values_budgeted(values, "stopword sorting", nothing)
        // Linear dedup compares adjacent equal-prefix strings; charge the
        // observed byte lengths so equality scans stay inside the same budget.
        set bm25_su_checks to 0
        set bm25_su_out to []
        for each bm25_su_item in bm25_su_sorted
            set bm25_su_len to length(bm25_su_out)
            if bm25_su_len is 0 then
                append("bm25_su_out", bm25_su_item)
            else
                set bm25_su_prev to bm25_su_out[bm25_su_len - 1]
                set bm25_su_a_len to length(bytes.from_text(bm25_su_prev))
                set bm25_su_b_len to length(bytes.from_text(bm25_su_item))
                set bm25_su_min to bm25_su_a_len
                if bm25_su_b_len < bm25_su_min then
                    set bm25_su_min to bm25_su_b_len
                end
                set bm25_su_checks to bm25_su_checks + 1 + bm25_su_min
                if bm25_su_checks > BM25_MAX_COMPARE_CHARS then
                    _bm25_fail("stopword sorting requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
                end
                if bm25_su_prev is not bm25_su_item then
                    append("bm25_su_out", bm25_su_item)
                end
            end
        end
        give back bm25_su_out
    end

    set _bm25_stop_lookup_cost to to(count)
        if count <= 0 then
            give back 0
        end
        set bm25_slc_cost to 1
        set bm25_slc_span to count
        while bm25_slc_span > 1
            set bm25_slc_span to math.floor((bm25_slc_span + 1) / 2)
            set bm25_slc_cost to bm25_slc_cost + 1
        end
        give back bm25_slc_cost
    end

    // Per-lookup character cost: the binary search charges one comparison per
    // probe, each scanning min(token, stopword) bytes, plus the two endpoint
    // equality checks and two sorted-range comparisons that precede it.
    set _bm25_stop_token_work to to(prepared, token_len)
        if prepared.stop_count is 0 then
            give back 0
        end
        set bm25_stw_len to token_len
        if prepared.stop_max_len < bm25_stw_len then
            set bm25_stw_len to prepared.stop_max_len
        end
        give back (prepared.stop_cost + 4) * (1 + bm25_stw_len)
    end

    // Compatibility folding, lowercasing, and canonical composition run a
    // bounded number of host operations per raw character. Charge that exact
    // per-character rate instead of a token-count or worst-token bound.
    set _bm25_normalized_len_bound to to(raw_len)
        give back raw_len * BM25_NORMALIZE_OPS_PER_CHAR
    end

    // UTF-8 byte bound for normalized comparison budgets: at most 3 normalized
    // code points per raw code point, each at most 4 bytes.
    set _bm25_normalized_byte_bound to to(raw_len)
        give back raw_len * 12
    end

    // Charge normalization work before tokens are accepted: the bounded host
    // operation rate per raw character. Empty tokens skip normalization
    // entirely in list corpus paths, so they cost zero. Each token is charged
    // individually so callers can enforce the budget incrementally.
    set _bm25_normalize_token_work to to(token_len)
        if token_len is 0 then
            give back 0
        end
        give back _bm25_normalized_len_bound(token_len)
    end

    set _bm25_normalize_work to to(raw)
        set bm25_nw_total to 0
        for each bm25_nw_token in raw
            set bm25_nw_len to length(bm25_nw_token)
            if bm25_nw_len > 0 then
                set bm25_nw_total to bm25_nw_total + bm25_nw_len * BM25_NORMALIZE_OPS_PER_CHAR
            end
        end
        give back bm25_nw_total
    end

    set _bm25_guard_normalize_work to to(work)
        if work > BM25_MAX_NORMALIZE_CHARS then
            _bm25_fail("text normalization requires more than " + to_text(BM25_MAX_NORMALIZE_CHARS) + " character operations")
        end
        give back nothing
    end

    set _bm25_stop_work to to(raw, prepared)
        if prepared.stop_count is 0 then
            give back 0
        end
        set bm25_swk_total to 0
        for each bm25_swk_token in raw
            set bm25_swk_total to bm25_swk_total + _bm25_stop_token_work(prepared, _bm25_normalized_byte_bound(length(bm25_swk_token)))
        end
        give back bm25_swk_total
    end

    // Enforce stopword filtering budgets incrementally so an adversarial
    // document cannot perform up to a full document of extra comparisons
    // before the end-of-document check rejects it.
    set _bm25_guard_stop_budget to to(checks, chars, cost)
        if checks * cost > BM25_MAX_WORK_CELLS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
        end
        if chars > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
        end
        give back nothing
    end

    set _bm25_prepare to to(options)
        set bm25_p_opts to _bm25_options(options)
        set bm25_p_lower to _bm25_lowercase(bm25_p_opts)
        set bm25_p_min to _bm25_min_length(bm25_p_opts)
        set bm25_p_numbers to _bm25_keep_numbers(bm25_p_opts)
        set bm25_p_stopwords to _bm25_sorted_unique(_bm25_stopwords(bm25_p_opts, bm25_p_lower))
        set bm25_p_stop_bytes to []
        for each bm25_p_stopword in bm25_p_stopwords
            // Explicit empty guard: byte-range probes index [0] below, so the
            // prepared stopword set must never contain an empty string.
            if bm25_p_stopword is "" then
                _bm25_fail("stopwords must not contain empty terms")
            end
            set bm25_p_stop_bytes_item to bytes.from_text(bm25_p_stopword)
            if length(bm25_p_stop_bytes_item) is 0 then
                _bm25_fail("stopwords must not contain empty terms")
            end
            append("bm25_p_stop_bytes", bm25_p_stop_bytes_item)
        end
        set bm25_p_stop_min_first to 0
        set bm25_p_stop_max_first to 0
        set bm25_p_stop_max_len to 0
        if length(bm25_p_stop_bytes) > 0 then
            if length(bm25_p_stop_bytes[0]) is 0 then
                _bm25_fail("stopwords must not contain empty terms")
            end
            if length(bm25_p_stop_bytes[length(bm25_p_stop_bytes) - 1]) is 0 then
                _bm25_fail("stopwords must not contain empty terms")
            end
            set bm25_p_stop_min_first to bm25_p_stop_bytes[0][0]
            set bm25_p_stop_max_first to bm25_p_stop_bytes[length(bm25_p_stop_bytes) - 1][0]
        end
        for each bm25_p_stopword_len in bm25_p_stop_bytes
            set bm25_p_stop_len to length(bm25_p_stopword_len)
            if bm25_p_stop_len > bm25_p_stop_max_len then
                set bm25_p_stop_max_len to bm25_p_stop_len
            end
        end
        give back {
            options: bm25_p_opts,
            lower: bm25_p_lower,
            min_length: bm25_p_min,
            keep_numbers: bm25_p_numbers,
            stopwords: bm25_p_stopwords,
            stop_bytes: bm25_p_stop_bytes,
            stop_min_first: bm25_p_stop_min_first,
            stop_max_first: bm25_p_stop_max_first,
            stop_count: length(bm25_p_stopwords),
            stop_cost: _bm25_stop_lookup_cost(length(bm25_p_stopwords)),
            stop_max_len: bm25_p_stop_max_len
        }
    end

    // Native string comparator: Redblue has no relational operator for text,
    // so two-element host sort gives deterministic code-point/UTF-8 order
    // without a per-byte interpreter loop.
    set _bm25_compare_text to to(a, b)
        if a is b then
            give back 0
        end
        set bm25_ct_pair to sort([a, b])
        if bm25_ct_pair[0] is a then
            give back -1
        end
        give back 1
    end

    set _bm25_compare_bytes to to(a, b)
        set bm25_cb_a_len to length(a)
        set bm25_cb_b_len to length(b)
        set bm25_cb_limit to bm25_cb_a_len
        if bm25_cb_b_len < bm25_cb_limit then
            set bm25_cb_limit to bm25_cb_b_len
        end
        set bm25_cb_index to 0
        while bm25_cb_index < bm25_cb_limit
            set bm25_cb_a_byte to a[bm25_cb_index]
            set bm25_cb_b_byte to b[bm25_cb_index]
            if bm25_cb_a_byte < bm25_cb_b_byte then
                give back -1
            end
            if bm25_cb_a_byte > bm25_cb_b_byte then
                give back 1
            end
            set bm25_cb_index to bm25_cb_index + 1
        end
        if bm25_cb_a_len < bm25_cb_b_len then
            give back -1
        end
        if bm25_cb_a_len > bm25_cb_b_len then
            give back 1
        end
        give back 0
    end

    // Bounded O(log n) membership check over sorted unique stopwords using a
    // comparator/lexicographic byte search with no per-probe allocations.
    // Sorted-range early exits keep out-of-range tokens cheap.
    set _bm25_sorted_contains to to(values, value_bytes, target, target_bytes)
        set bm25_sc_hi to length(values)
        if bm25_sc_hi is 0 then
            give back no
        end
        if length(target_bytes) is 0 then
            give back no
        end
        if target is values[0] then
            give back yes
        end
        if target is values[bm25_sc_hi - 1] then
            give back yes
        end
        if _bm25_compare_text(target, values[0]) < 0 then
            give back no
        end
        if _bm25_compare_text(values[bm25_sc_hi - 1], target) < 0 then
            give back no
        end
        set bm25_sc_lo to 0
        while bm25_sc_lo < bm25_sc_hi
            set bm25_sc_mid to math.floor((bm25_sc_lo + bm25_sc_hi) / 2)
            set bm25_sc_cmp to _bm25_compare_text(target, values[bm25_sc_mid])
            if bm25_sc_cmp is 0 then
                give back yes
            end
            if bm25_sc_cmp < 0 then
                set bm25_sc_hi to bm25_sc_mid
            else
                set bm25_sc_lo to bm25_sc_mid + 1
            end
        end
        give back no
    end

    set _bm25_is_stopword to to(prepared, token)
        if prepared.stop_count is 0 then
            give back no
        end
        // Explicit empty guard before the first-byte range probe below.
        if token is "" then
            give back no
        end
        set bm25_is_bytes to bytes.from_text(token)
        if length(bm25_is_bytes) is 0 then
            give back no
        end
        // O(1) first-byte range exit rejects most non-stopwords before the
        // comparator search without allocating per-probe lists.
        if bm25_is_bytes[0] < prepared.stop_min_first then
            give back no
        end
        if bm25_is_bytes[0] > prepared.stop_max_first then
            give back no
        end
        give back _bm25_sorted_contains(prepared.stopwords, prepared.stop_bytes, token, bm25_is_bytes)
    end

    // Prefix memo-map keys so attacker-controlled token text can never collide
    // with host collection/prototype property names (for example __proto__ or
    // constructor) in runtimes implementing maps as prototype-backed objects.
    set _bm25_cache_key to to(value)
        give back "k:" + value
    end

    set _bm25_hex_encode_name to to(name)
        set bm25_hen_bytes to bytes.from_text(name)
        if length(bm25_hen_bytes) * 2 + 1 > BM25_MAX_FIELD_NAME_CHARS then
            _bm25_fail("term frequency field name is too long to escape")
        end
        set bm25_hen_chunks to ["x"]
        for each bm25_hen_byte in bm25_hen_bytes
            append("bm25_hen_chunks", _bm25_hex_byte(bm25_hen_byte))
        end
        give back text.join(bm25_hen_chunks, "")
    end

    // Evaluate one raw token against the prepared normalization, content,
    // numeric, length, and stopword policy. Returns a reusable record so the
    // same token never needs to be normalized more than once per call.
    set _bm25_evaluate_token to to(raw, prepared, label)
        set bm25_et_token to _bm25_normalize_token(raw, prepared.lower)
        set bm25_et_len to length(bm25_et_token)
        if bm25_et_len > BM25_MAX_TOKEN_CHARS then
            _bm25_fail(label + " must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
        end
        set bm25_et_keep to no
        if bm25_et_len > 0 then
            if bm25_et_len >= prepared.min_length then
                set bm25_et_has_content to regex.is_match(bm25_et_token, ASCII_ALNUM_PATTERN)
                if bm25_et_has_content is no then
                    set bm25_et_has_content to _bm25_has_content(bm25_et_token)
                end
                if bm25_et_has_content then
                    set bm25_et_keep to yes
                    if prepared.keep_numbers is no then
                        set bm25_et_is_number to no
                        if not regex.is_match(bm25_et_token, ASCII_LETTER_PATTERN) then
                            if regex.is_match(bm25_et_token, ASCII_DIGITS_PATTERN) then
                                set bm25_et_is_number to yes
                            else if regex.is_match(bm25_et_token, NUMBER_PATTERN) then
                                set bm25_et_is_number to yes
                            end
                        end
                        if bm25_et_is_number then
                            set bm25_et_keep to no
                        end
                    end
                    if bm25_et_keep then
                        if _bm25_is_stopword(prepared, bm25_et_token) then
                            set bm25_et_keep to no
                        end
                    end
                end
            end
        end
        give back {clean: bm25_et_token, keep: bm25_et_keep}
    end

    // Escape cache field names as injective ASCII identifiers when raw token
    // names cannot safely be passed directly to collections.namedtuple.
    set _bm25_token_cache_escaped_names to to(names)
        set bm25_tcen_out to []
        set bm25_tcen_total to 0
        for each bm25_tcen_name in names
            set bm25_tcen_encoded to _bm25_hex_encode_name(bm25_tcen_name)
            set bm25_tcen_total to bm25_tcen_total + length(bm25_tcen_encoded)
            if bm25_tcen_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                _bm25_fail("token cache field names require more than " + to_text(BM25_MAX_ESCAPED_FIELD_CHARS) + " escaped characters")
            end
            append("bm25_tcen_out", bm25_tcen_encoded)
        end
        give back bm25_tcen_out
    end

    // Build a verified record-backed token cache. Unique raw tokens become
    // fields, falling back to injective ASCII field names when raw names are
    // unsafe; construction and record integrity are verified and fail closed.
    set _bm25_build_token_cache to to(raw_tokens, prepared, label)
        set bm25_btc_unique to []
        if length(raw_tokens) > 0 then
            set bm25_btc_counts to collections.counter(raw_tokens).counts
            if length(bm25_btc_counts) > BM25_MAX_TOKEN_CACHE_FIELDS then
                _bm25_fail("token cache requires at most " + to_text(BM25_MAX_TOKEN_CACHE_FIELDS) + " unique tokens")
            end
            for each bm25_btc_entry in bm25_btc_counts
                append("bm25_btc_unique", bm25_btc_entry[0])
            end
        end
        set bm25_btc_values to []
        for each bm25_btc_raw in bm25_btc_unique
            append("bm25_btc_values", _bm25_evaluate_token(bm25_btc_raw, prepared, label))
        end
        set bm25_btc_record to nothing
        set bm25_btc_escaped to no
        if _bm25_field_names_ok(bm25_btc_unique) then
            set bm25_btc_record to _bm25_verified_frequency_record(bm25_btc_unique, bm25_btc_values)
        end
        if bm25_btc_record is nothing then
            set bm25_btc_escaped_names to nothing
            try
                set bm25_btc_escaped_names to _bm25_token_cache_escaped_names(bm25_btc_unique)
            catch problem
                set bm25_btc_escaped_names to nothing
            end
            if bm25_btc_escaped_names is not nothing then
                set bm25_btc_record to _bm25_verified_frequency_record(bm25_btc_escaped_names, bm25_btc_values)
                if bm25_btc_record is not nothing then
                    set bm25_btc_escaped to yes
                end
            end
        end
        if bm25_btc_record is nothing then
            _bm25_fail("token cache records could not be represented safely")
        end
        give back {record: bm25_btc_record, escaped: bm25_btc_escaped}
    end

    set _bm25_token_cache_lookup to to(cache, raw)
        set bm25_tcl_key to raw
        if cache.escaped then
            set bm25_tcl_key to _bm25_hex_encode_name(raw)
        end
        set bm25_tcl_entry to nothing
        try
            set bm25_tcl_entry to collections.field(cache.record, bm25_tcl_key)
        catch problem
            _bm25_fail("token cache entry could not be represented safely")
        end
        if not is_record(bm25_tcl_entry) then
            _bm25_fail("token cache entry could not be represented safely")
        end
        give back bm25_tcl_entry
    end

    set _bm25_terms_from_raw to to(raw, prepared)
        set bm25_tp_cache to _bm25_build_token_cache(raw, prepared, "text token")
        set bm25_tp_out to []
        for each bm25_tp_item in raw
            set bm25_tp_cached_result to _bm25_token_cache_lookup(bm25_tp_cache, bm25_tp_item)
            if bm25_tp_cached_result.keep then
                append("bm25_tp_out", bm25_tp_cached_result.clean)
            end
        end
        give back bm25_tp_out
    end

    set _bm25_terms_prepared to to(value, prepared)
        set bm25_tprep_raw to _bm25_raw_terms(value, "text")
        set bm25_tprep_norm to 0
        for each bm25_tprep_token in bm25_tprep_raw
            set bm25_tprep_len to length(bm25_tprep_token)
            if bm25_tprep_len > 0 then
                set bm25_tprep_norm to bm25_tprep_norm + bm25_tprep_len * BM25_NORMALIZE_OPS_PER_CHAR
                if bm25_tprep_norm > BM25_MAX_NORMALIZE_CHARS then
                    _bm25_fail("text normalization requires more than " + to_text(BM25_MAX_NORMALIZE_CHARS) + " character operations")
                end
            end
        end
        if length(bm25_tprep_raw) * prepared.stop_cost > BM25_MAX_WORK_CELLS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_WORK_CELLS) + " comparisons")
        end
        if _bm25_stop_work(bm25_tprep_raw, prepared) > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("stopword filtering requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
        end
        give back _bm25_terms_from_raw(bm25_tprep_raw, prepared)
    end

    set _bm25_terms to to(value, options)
        give back _bm25_terms_prepared(value, _bm25_prepare(options))
    end

    // Order-preserving deduplication backed by the built-in counter, which
    // preserves first-appearance order in linear time.
    set _bm25_unique to to(values)
        set bm25_u_out to []
        if length(values) > 0 then
            set bm25_u_counts to collections.counter(values).counts
            for each bm25_u_entry in bm25_u_counts
                append("bm25_u_out", bm25_u_entry[0])
            end
        end
        give back bm25_u_out
    end

    set _bm25_tf_entries to to(terms)
        set bm25_te_groups to []
        if length(terms) > 0 then
            set bm25_te_counts to collections.counter(terms).counts
            for each bm25_te_entry in bm25_te_counts
                append("bm25_te_groups", {
                    term: bm25_te_entry[0],
                    count: bm25_te_entry[1],
                    first: 0
                })
            end
        end
        give back bm25_te_groups
    end

    set _bm25_documents to to(corpus, prepared)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        if length(corpus) > BM25_MAX_DOCUMENTS then
            _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_DOCUMENTS) + " documents")
        end
        // Type-only prepass: malformed document/token types fail before any
        // per-document size budgeting or normalization work on earlier docs.
        for each bm25_d_type_item in corpus
            if is_list(bm25_d_type_item) then
                for each bm25_d_type_token in bm25_d_type_item
                    if not is_text(bm25_d_type_token) then
                        _bm25_fail("corpus must be a list of documents")
                    end
                end
            else if not is_text(bm25_d_type_item) then
                _bm25_fail("corpus must be a list of documents")
            end
        end
        set bm25_d_pre_raw to 0
        set bm25_d_pre_tokens to []
        set bm25_d_pre_chars to 0
        set bm25_d_pre_norm to 0
        set bm25_d_pre_stop_checks to 0
        set bm25_d_pre_stop_chars to 0
        set bm25_d_pre_stop_cost to prepared.stop_cost
        set bm25_d_pre_stop_factor to prepared.stop_cost + 4
        set bm25_d_pre_stop_max_len to prepared.stop_max_len
        for each bm25_d_pre_item in corpus
            if is_list(bm25_d_pre_item) then
                if length(bm25_d_pre_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                // Validate nested token types and charge all documented corpus,
                // normalization, and stopword budgets before any token cache
                // normalization work is started.
                set bm25_d_pre_doc_chars to 0
                for each bm25_d_pre_token in bm25_d_pre_item
                    if not is_text(bm25_d_pre_token) then
                        _bm25_fail("corpus must be a list of documents")
                    end
                    set bm25_d_pre_token_len to length(bm25_d_pre_token)
                    if bm25_d_pre_token_len > BM25_MAX_TOKEN_CHARS then
                        _bm25_fail("corpus token must contain at most " + to_text(BM25_MAX_TOKEN_CHARS) + " characters")
                    end
                    _bm25_validate_utf8(bm25_d_pre_token)
                    append("bm25_d_pre_tokens", bm25_d_pre_token)
                    set bm25_d_pre_doc_chars to bm25_d_pre_doc_chars + bm25_d_pre_token_len
                    if bm25_d_pre_doc_chars > BM25_MAX_INPUT_CHARS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                    end
                    set bm25_d_pre_chars to bm25_d_pre_chars + bm25_d_pre_token_len
                    if bm25_d_pre_chars > BM25_MAX_CORPUS_CHARS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                    end
                    if bm25_d_pre_token_len > 0 then
                        set bm25_d_pre_norm to bm25_d_pre_norm + bm25_d_pre_token_len * BM25_NORMALIZE_OPS_PER_CHAR
                        _bm25_guard_normalize_work(bm25_d_pre_norm)
                    end
                    if prepared.stop_count > 0 then
                        set bm25_d_pre_stop_bound to bm25_d_pre_token_len * 12
                        if bm25_d_pre_stop_max_len < bm25_d_pre_stop_bound then
                            set bm25_d_pre_stop_bound to bm25_d_pre_stop_max_len
                        end
                        set bm25_d_pre_stop_checks to bm25_d_pre_stop_checks + 1
                        set bm25_d_pre_stop_chars to bm25_d_pre_stop_chars + bm25_d_pre_stop_factor * (1 + bm25_d_pre_stop_bound)
                        _bm25_guard_stop_budget(bm25_d_pre_stop_checks, bm25_d_pre_stop_chars, bm25_d_pre_stop_cost)
                    end
                end
                set bm25_d_pre_raw to bm25_d_pre_raw + length(bm25_d_pre_item)
                if bm25_d_pre_raw > BM25_MAX_CORPUS_RAW_TOKENS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                end
            else if is_text(bm25_d_pre_item) then
                set bm25_d_pre_item_len to length(bm25_d_pre_item)
                if bm25_d_pre_item_len > BM25_MAX_INPUT_CHARS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                set bm25_d_pre_chars to bm25_d_pre_chars + bm25_d_pre_item_len
                if bm25_d_pre_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
                if bm25_d_pre_item_len > 0 then
                    _bm25_validate_utf8(bm25_d_pre_item)
                    _bm25_guard_text_token_count(bm25_d_pre_item, "corpus document")
                    set bm25_d_pre_text_raw to _bm25_nonempty_tokens(regex.split(bm25_d_pre_item, SPLIT_PATTERN))
                    if length(bm25_d_pre_text_raw) > BM25_MAX_TOKENS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                    end
                    set bm25_d_pre_raw to bm25_d_pre_raw + length(bm25_d_pre_text_raw)
                    if bm25_d_pre_raw > BM25_MAX_CORPUS_RAW_TOKENS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                    end
                    set bm25_d_pre_norm to bm25_d_pre_norm + _bm25_normalize_work(bm25_d_pre_text_raw)
                    _bm25_guard_normalize_work(bm25_d_pre_norm)
                    if prepared.stop_count > 0 then
                        set bm25_d_pre_stop_checks to bm25_d_pre_stop_checks + length(bm25_d_pre_text_raw)
                        set bm25_d_pre_stop_chars to bm25_d_pre_stop_chars + _bm25_stop_work(bm25_d_pre_text_raw, prepared)
                        _bm25_guard_stop_budget(bm25_d_pre_stop_checks, bm25_d_pre_stop_chars, bm25_d_pre_stop_cost)
                    end
                end
            else
                _bm25_fail("corpus must be a list of documents")
            end
        end
        set bm25_d_token_cache to _bm25_build_token_cache(bm25_d_pre_tokens, prepared, "corpus token")
        set bm25_d_out to []
        set bm25_d_total to 0
        set bm25_d_raw_total to 0
        set bm25_d_chars to 0
        set bm25_d_stop_checks to 0
        set bm25_d_stop_chars to 0
        set bm25_d_norm_chars to 0
        set bm25_d_stop_count to prepared.stop_count
        set bm25_d_stop_cost to prepared.stop_cost
        set bm25_d_stop_max_len to prepared.stop_max_len
        set bm25_d_stop_factor to prepared.stop_cost + 4
        set bm25_d_last_stop_len to nothing
        set bm25_d_last_stop_cost to 0
        for each bm25_d_item in corpus
            set bm25_d_raw to []
            set bm25_d_empty_doc to no
            if is_text(bm25_d_item) then
                set bm25_d_item_len to length(bm25_d_item)
                if bm25_d_item_len > BM25_MAX_INPUT_CHARS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                end
                set bm25_d_chars to bm25_d_chars + bm25_d_item_len
                if bm25_d_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
                if bm25_d_item_len is 0 then
                    set bm25_d_terms to []
                    set bm25_d_empty_doc to yes
                else
                    _bm25_validate_utf8(bm25_d_item)
                    _bm25_guard_text_token_count(bm25_d_item, "corpus document")
                    set bm25_d_raw to _bm25_nonempty_tokens(regex.split(bm25_d_item, SPLIT_PATTERN))
                    if length(bm25_d_raw) > BM25_MAX_TOKENS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                    end
                    set bm25_d_norm_chars to bm25_d_norm_chars + _bm25_normalize_work(bm25_d_raw)
                    _bm25_guard_normalize_work(bm25_d_norm_chars)
                    if bm25_d_stop_count > 0 then
                        set bm25_d_stop_checks to bm25_d_stop_checks + length(bm25_d_raw)
                        set bm25_d_stop_chars to bm25_d_stop_chars + _bm25_stop_work(bm25_d_raw, prepared)
                        _bm25_guard_stop_budget(bm25_d_stop_checks, bm25_d_stop_chars, bm25_d_stop_cost)
                    end
                    set bm25_d_empty_doc to no
                end
            else if is_list(bm25_d_item) then
                if length(bm25_d_item) > BM25_MAX_TOKENS then
                    _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_TOKENS) + " tokens")
                end
                set bm25_d_raw_total to bm25_d_raw_total + length(bm25_d_item)
                if bm25_d_raw_total > BM25_MAX_CORPUS_RAW_TOKENS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                end
                set bm25_d_item_chars to 0
                set bm25_d_terms to []
                for each bm25_d_token in bm25_d_item
                    if not is_text(bm25_d_token) then
                        _bm25_fail("corpus must be a list of documents")
                    end
                    set bm25_d_token_raw_len to length(bm25_d_token)
                    // Guard normalization work incrementally before the token
                    // is normalized, matching the incremental stopword budget.
                    // Empty tokens skip normalization entirely and cost zero.
                    if bm25_d_token_raw_len > 0 then
                        set bm25_d_norm_chars to bm25_d_norm_chars + bm25_d_token_raw_len * BM25_NORMALIZE_OPS_PER_CHAR
                        if bm25_d_norm_chars > BM25_MAX_NORMALIZE_CHARS then
                            _bm25_fail("text normalization requires more than " + to_text(BM25_MAX_NORMALIZE_CHARS) + " character operations")
                        end
                    end
                    set bm25_d_item_chars to bm25_d_item_chars + bm25_d_token_raw_len
                    if bm25_d_item_chars > BM25_MAX_INPUT_CHARS then
                        _bm25_fail("corpus document must contain at most " + to_text(BM25_MAX_INPUT_CHARS) + " characters")
                    end
                    if bm25_d_stop_count > 0 then
                        if bm25_d_token_raw_len is bm25_d_last_stop_len then
                            set bm25_d_stop_checks to bm25_d_stop_checks + 1
                            set bm25_d_stop_chars to bm25_d_stop_chars + bm25_d_last_stop_cost
                        else
                            set bm25_d_stop_bound to bm25_d_token_raw_len * 12
                            if bm25_d_stop_max_len < bm25_d_stop_bound then
                                set bm25_d_stop_bound to bm25_d_stop_max_len
                            end
                            set bm25_d_last_stop_len to bm25_d_token_raw_len
                            set bm25_d_last_stop_cost to bm25_d_stop_factor * (1 + bm25_d_stop_bound)
                            set bm25_d_stop_checks to bm25_d_stop_checks + 1
                            set bm25_d_stop_chars to bm25_d_stop_chars + bm25_d_last_stop_cost
                        end
                    end
                    set bm25_d_token_result to _bm25_token_cache_lookup(bm25_d_token_cache, bm25_d_token)
                    if bm25_d_token_result.keep then
                        append("bm25_d_terms", bm25_d_token_result.clean)
                    end
                end
                // Every raw list token was UTF-8 validated up front in the
                // preflight pass, before any trim/normalize/regex work.
                if bm25_d_stop_count > 0 then
                    _bm25_guard_stop_budget(bm25_d_stop_checks, bm25_d_stop_chars, bm25_d_stop_cost)
                end
                _bm25_guard_normalize_work(bm25_d_norm_chars)
                set bm25_d_chars to bm25_d_chars + bm25_d_item_chars
                if bm25_d_chars > BM25_MAX_CORPUS_CHARS then
                    _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_CHARS) + " characters")
                end
            else
                _bm25_fail("corpus must be a list of documents")
            end
            if is_list(bm25_d_item) is no then
                if bm25_d_empty_doc is no then
                    set bm25_d_raw_total to bm25_d_raw_total + length(bm25_d_raw)
                    if bm25_d_raw_total > BM25_MAX_CORPUS_RAW_TOKENS then
                        _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_RAW_TOKENS) + " raw tokens")
                    end
                    set bm25_d_terms to _bm25_terms_from_raw(bm25_d_raw, prepared)
                end
            end
            set bm25_d_total to bm25_d_total + length(bm25_d_terms)
            if bm25_d_total > BM25_MAX_CORPUS_TOKENS then
                _bm25_fail("corpus must contain at most " + to_text(BM25_MAX_CORPUS_TOKENS) + " tokens")
            end
            _bm25_guard_stop_budget(bm25_d_stop_checks, bm25_d_stop_chars, prepared.stop_cost)
            append("bm25_d_out", bm25_d_terms)
        end
        give back bm25_d_out
    end

    set _bm25_raw_token_count to to(value)
        _bm25_validate_utf8(value)
        set bm25_rtc_norm to text.trim(regex.replace(value, SPLIT_PATTERN, " "))
        if bm25_rtc_norm is "" then
            give back 0
        end
        give back text.count(bm25_rtc_norm, " ") + 1
    end

    set _bm25_query_unique to to(query, prepared)
        // Enforce the query token cap before normalization/tokenization so an
        // over-cap list or text query cannot force up to BM25_MAX_TOKENS
        // normalizations, stopword scans, or deduplication work first.
        if is_list(query) then
            if length(query) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        else if is_text(query) then
            _bm25_guard_chars(query, "query")
            if _bm25_raw_token_count(query) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        end
        set bm25_qu_terms to _bm25_terms_prepared(query, prepared)
        if length(bm25_qu_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        set bm25_qu_chars to 0
        for each bm25_qu_term in bm25_qu_terms
            set bm25_qu_chars to bm25_qu_chars + length(bytes.from_text(bm25_qu_term))
        end
        if bm25_qu_chars * 2 > BM25_MAX_COMPARE_CHARS then
            _bm25_fail("query requires more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
        end
        set bm25_qu_unique to _bm25_unique(bm25_qu_terms)
        if length(bm25_qu_unique) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("query must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        give back bm25_qu_unique
    end

    set _bm25_guard_work to to(unique_terms, documents, extra_terms, prepared, scan_passes)
        set bm25_gw_doc_count to length(documents)
        set bm25_gw_corpus_tokens to 0
        set bm25_gw_doc_max to 0
        set bm25_gw_term_count to length(unique_terms)
        // Byte lengths are only consulted by the character-comparison budget
        // when the query has terms. For an empty query, the work-cell budget
        // only needs the corpus token count (plus stopword cost), which avoids
        // per-token UTF-8 allocations on large corpora.
        if bm25_gw_term_count is 0 and prepared.stop_cost is 0 then
            give back nothing
        end
        for each bm25_gw_doc in documents
            for each bm25_gw_tok in bm25_gw_doc
                set bm25_gw_corpus_tokens to bm25_gw_corpus_tokens + 1
                if bm25_gw_term_count > 0 then
                    set bm25_gw_len to length(bytes.from_text(bm25_gw_tok))
                    if bm25_gw_len > bm25_gw_doc_max then
                        set bm25_gw_doc_max to bm25_gw_len
                    end
                end
            end
        end
        set bm25_gw_extra_count to 0
        set bm25_gw_extra_max to 0
        if extra_terms is not nothing then
            for each bm25_gw_extra in extra_terms
                set bm25_gw_extra_count to bm25_gw_extra_count + 1
                if bm25_gw_term_count > 0 then
                    set bm25_gw_len to length(bytes.from_text(bm25_gw_extra))
                    if bm25_gw_len > bm25_gw_extra_max then
                        set bm25_gw_extra_max to bm25_gw_len
                    end
                end
            end
        end
        // Charge one cell per scanned corpus document even when it has no
        // tokens, so empty and short-document corpora cannot bypass the
        // per-document scan cost. rank_corpus charges every document; the
        // score_doc extra-document path keeps its single-document exact
        // boundary contract.
        set bm25_gw_doc_overhead to 0
        if extra_terms is nothing then
            set bm25_gw_doc_overhead to bm25_gw_doc_count
        else if bm25_gw_doc_count > 1 then
            set bm25_gw_doc_overhead to bm25_gw_doc_count - 1
        end
        set bm25_gw_corpus_charge to bm25_gw_corpus_tokens + bm25_gw_doc_overhead
        // Both the document-frequency scan (term in each corpus document) and
        // the term-frequency scan (each corpus document token compared to the
        // term) are charged, so scan_passes is 2 for rank_corpus where both
        // passes walk the corpus. The score_doc extra document is only
        // term-frequency scanned once.
        set bm25_gw_work to bm25_gw_term_count * bm25_gw_corpus_charge * scan_passes + bm25_gw_term_count * bm25_gw_extra_count
        if prepared.stop_cost > 0 then
            set bm25_gw_work to bm25_gw_work + (bm25_gw_corpus_charge + bm25_gw_extra_count) * prepared.stop_cost
        end
        if bm25_gw_work > BM25_MAX_WORK_CELLS then
            _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_WORK_CELLS) + " term comparisons")
        end
        // Character-aware budget over normalized token lengths: each DF/TF
        // scan comparison walks min(query token bytes, corpus token bytes), so
        // long shared-prefix tokens can blow up runtime while token cells stay
        // under the cap.
        if bm25_gw_term_count > 0 then
            set bm25_gw_chars to 0
            for each bm25_gw_qterm in unique_terms
                set bm25_gw_qlen to length(bytes.from_text(bm25_gw_qterm))
                if bm25_gw_doc_max > 0 then
                    set bm25_gw_cmp to bm25_gw_qlen
                    if bm25_gw_doc_max < bm25_gw_cmp then
                        set bm25_gw_cmp to bm25_gw_doc_max
                    end
                    set bm25_gw_chars to bm25_gw_chars + bm25_gw_cmp * bm25_gw_corpus_charge * scan_passes
                end
                if bm25_gw_extra_max > 0 then
                    set bm25_gw_cmp to bm25_gw_qlen
                    if bm25_gw_extra_max < bm25_gw_cmp then
                        set bm25_gw_cmp to bm25_gw_extra_max
                    end
                    set bm25_gw_chars to bm25_gw_chars + bm25_gw_cmp * bm25_gw_extra_count
                end
                if bm25_gw_chars > BM25_MAX_COMPARE_CHARS then
                    _bm25_fail("query and corpus require more than " + to_text(BM25_MAX_COMPARE_CHARS) + " byte comparisons")
                end
            end
        end
        give back nothing
    end

    set _bm25_term_document_frequency to to(term, documents)
        set bm25_tdf_count to 0
        for each bm25_tdf_doc in documents
            if term is in bm25_tdf_doc then
                set bm25_tdf_count to bm25_tdf_count + 1
            end
        end
        give back bm25_tdf_count
    end

    set _bm25_query_weights to to(unique_terms, documents, document_count, use_idf)
        set bm25_qw_out to []
        for each bm25_qw_term in unique_terms
            set bm25_qw_weight to 1
            if use_idf then
                set bm25_qw_df to _bm25_term_document_frequency(bm25_qw_term, documents)
                set bm25_qw_weight to _bm25_idf_value(bm25_qw_df, document_count)
            end
            append("bm25_qw_out", bm25_qw_weight)
        end
        give back bm25_qw_out
    end

    set _bm25_average_length to to(documents)
        if length(documents) is 0 then
            give back 0
        end
        set bm25_al_total to 0
        for each bm25_al_doc in documents
            set bm25_al_total to bm25_al_total + length(bm25_al_doc)
        end
        give back bm25_al_total / length(documents)
    end

    set _bm25_int to to(value, label)
        if value is yes then
            _bm25_fail(label + " must be a whole number")
        end
        if value is no then
            _bm25_fail(label + " must be a whole number")
        end
        if not _bm25_is_finite(value) then
            _bm25_fail(label + " must be a whole number")
        end
        if value % 1 is not 0 then
            _bm25_fail(label + " must be a whole number")
        end
        give back value
    end

    set _bm25_count to to(value, label)
        set bm25_c_value to _bm25_int(value, label)
        if bm25_c_value < 0 then
            _bm25_fail(label + " must not be negative")
        end
        if bm25_c_value > BM25_MAX_COUNT then
            _bm25_fail(label + " must be at most " + to_text(BM25_MAX_COUNT))
        end
        give back bm25_c_value
    end

    set _bm25_idf_value to to(document_frequency, document_count)
        if document_count <= 0 then
            give back 0
        end
        set bm25_iv_d to document_frequency + 0.5
        set bm25_iv_delta to document_count - document_frequency + 0.5
        if bm25_iv_delta <= 0 then
            give back 0
        end
        // Stable log1p-style evaluation for tiny ratios near the count cap,
        // where log(n+1) - log(df+0.5) can cancel to zero in floating point.
        set bm25_iv_ratio to bm25_iv_delta / bm25_iv_d
        if bm25_iv_ratio < 0.000001 then
            set bm25_iv_r2 to bm25_iv_ratio * bm25_iv_ratio
            set bm25_iv_r3 to bm25_iv_r2 * bm25_iv_ratio
            set bm25_iv_r4 to bm25_iv_r2 * bm25_iv_r2
            set bm25_iv_r5 to bm25_iv_r4 * bm25_iv_ratio
            set bm25_iv_value to bm25_iv_ratio - bm25_iv_r2 / 2 + bm25_iv_r3 / 3 - bm25_iv_r4 / 4 + bm25_iv_r5 / 5
            if bm25_iv_value < 0 then
                give back 0
            end
            give back bm25_iv_value
        end
        // delta / d is computed directly (not n / d) so precision does not
        // collapse when n and d are both near the 2^52 count ceiling.
        set bm25_iv_value to math.log(1 + bm25_iv_ratio)
        if bm25_iv_value < 0 then
            give back 0
        end
        give back bm25_iv_value
    end

    set _bm25_k1 to to(options)
        set bm25_k1_value to _bm25_option(options, ["k1"], DEFAULT_K1)
        if bm25_k1_value is yes then
            _bm25_fail("k1 must be a number")
        end
        if bm25_k1_value is no then
            _bm25_fail("k1 must be a number")
        end
        if not is_number(bm25_k1_value) then
            _bm25_fail("k1 must be a number")
        end
        if not _bm25_is_finite(bm25_k1_value) then
            _bm25_fail("k1 must be a finite number")
        end
        if bm25_k1_value < 0 then
            _bm25_fail("k1 must not be negative")
        end
        if bm25_k1_value > BM25_MAX_K1 then
            _bm25_fail("k1 must be at most " + to_text(BM25_MAX_K1))
        end
        give back bm25_k1_value
    end

    set _bm25_b to to(options)
        set bm25_b_value to _bm25_option(options, ["b", "b_param"], DEFAULT_B)
        if bm25_b_value is yes then
            _bm25_fail("b must be a number")
        end
        if bm25_b_value is no then
            _bm25_fail("b must be a number")
        end
        if not is_number(bm25_b_value) then
            _bm25_fail("b must be a number")
        end
        if not _bm25_is_finite(bm25_b_value) then
            _bm25_fail("b must be a finite number")
        end
        if bm25_b_value < 0 then
            _bm25_fail("b must be between 0 and 1")
        end
        if bm25_b_value > 1 then
            _bm25_fail("b must be between 0 and 1")
        end
        give back bm25_b_value
    end

    set _bm25_use_idf to to(options)
        give back _bm25_yes_no(_bm25_option(options, ["use_idf", "idf"], yes), "use_idf")
    end

    set _bm25_limit to to(options)
        set bm25_l_names to ["limit", "top_k", "topk"]
        set bm25_l_found to no
        set bm25_l_value to nothing
        if is_record(options) then
            set bm25_l_keys to keys(options)
            for each bm25_l_name in bm25_l_names
                if bm25_l_name is in bm25_l_keys then
                    set bm25_l_candidate to collections.field(options, bm25_l_name)
                    if bm25_l_candidate is nothing then
                        _bm25_fail("limit must be a whole number")
                    end
                    if bm25_l_found is no then
                        set bm25_l_value to bm25_l_candidate
                        set bm25_l_found to yes
                    end
                end
            end
        end
        if bm25_l_found is no then
            give back nothing
        end
        set bm25_l_int to _bm25_count(bm25_l_value, "limit")
        give back bm25_l_int
    end

    set _bm25_tf_component to to(term_frequency, k1, base)
        if term_frequency <= 0 then
            give back 0
        end
        if k1 is 0 then
            give back 1
        end
        set bm25_tc_denominator to term_frequency / (k1 + 1) + (k1 / (k1 + 1)) * base
        if bm25_tc_denominator <= 0 then
            give back 0
        end
        give back term_frequency / bm25_tc_denominator
    end

    set _bm25_copy_document to to(value)
        if is_list(value) then
            set bm25_cd_out to []
            for each bm25_cd_item in value
                append("bm25_cd_out", bm25_cd_item)
            end
            give back bm25_cd_out
        end
        give back value
    end

    set _bm25_term_frequency to to(terms, target)
        set bm25_tfq_count to 0
        for each bm25_tfq_term in terms
            if bm25_tfq_term is target then
                set bm25_tfq_count to bm25_tfq_count + 1
            end
        end
        give back bm25_tfq_count
    end

    set _bm25_score_terms to to(unique_terms, weights, document_terms, average_length, k1, b)
        set bm25_st_length to length(document_terms)
        set bm25_st_norm to 0
        if average_length > 0 then
            set bm25_st_norm to bm25_st_length / average_length
        end
        set bm25_st_base to 1 - b + b * bm25_st_norm
        set bm25_st_score to 0
        set bm25_st_index to 0
        while bm25_st_index < length(unique_terms)
            set bm25_st_tf_value to _bm25_term_frequency(document_terms, unique_terms[bm25_st_index])
            if bm25_st_tf_value > 0 then
                set bm25_st_component to _bm25_tf_component(bm25_st_tf_value, k1, bm25_st_base)
                set bm25_st_score to bm25_st_score + weights[bm25_st_index] * bm25_st_component
            end
            set bm25_st_index to bm25_st_index + 1
        end
        if not _bm25_is_finite(bm25_st_score) then
            _bm25_fail("score must be finite")
        end
        give back bm25_st_score
    end

    to tokenize(value, options)
        give back _bm25_terms(value, options)
    end

    set _bm25_hex_byte to to(byte)
        set bm25_hb_digits to "0123456789abcdef"
        give back text.slice(bm25_hb_digits, math.floor(byte / 16), 1) + text.slice(bm25_hb_digits, byte % 16, 1)
    end

    // Names that can shadow record/collection APIs or prototype-like object
    // plumbing on hostile or JavaScript-like runtimes. These never take the
    // primary namedtuple path; they are routed through injective ASCII escaping
    // so record APIs/prototypes cannot be shadowed by attacker-controlled terms.
    constant BM25_PROTO_API_FIELD_NAMES to [
        "__proto__", "prototype", "constructor", "hasOwnProperty", "toString",
        "valueOf", "isPrototypeOf", "propertyIsEnumerable", "toLocaleString",
        "__defineGetter__", "__defineSetter__", "__lookupGetter__",
        "__lookupSetter__", "hasownproperty", "tostring", "valueof",
        "isprototypeof", "propertyisenumerable", "tolocalestring",
        "__class__", "__dict__", "__parent__", "_fields",
        "_field_defaults", "_asdict", "_replace", "_make", "keys", "values",
        "items", "field", "fields", "get", "set", "put", "count", "index",
        "length", "score", "class", "if", "to", "nothing", "yes", "no",
        "type", "name", "message", "stack", "then", "catch", "finally",
        "call", "apply", "bind", "arguments", "caller", "callee", "eval",
        "undefined", "null", "true", "false", "nan", "infinity", "in", "is",
        "not", "and", "or", "else", "while", "for", "each", "give", "back",
        "import", "test", "expect", "append", "break", "continue", "try",
        "problem", "error", "runtime", "math", "text", "regex", "bytes",
        "collections", "list", "record", "module", "constant", "function",
        "var", "let", "const", "new", "delete", "typeof", "instanceof",
        "void", "with", "yield", "async", "await", "this", "super",
        "extends", "static", "enum", "export", "default", "switch",
        "throw", "debugger", "do", "return", "require", "global", "window",
        "document", "console", "self",
        // Package exports and aliases.
        "rank", "idf", "tokenize", "term_freq", "score_doc", "rank_corpus",
        "idf_from_counts", "bm25_score", "rank_documents", "score_document",
        "term_frequencies", "inverse_document_frequency", "tokenise",
        // Builtins invoked on the tokenization/normalization/ranking path.
        "sort", "to_text", "is_text", "is_list", "is_record", "is_number",
        "lowercase", "contains", "join", "split", "trim", "replace",
        "starts_with", "namedtuple", "defaultdict", "from_text", "floor",
        "log", "abs", "is_match", "assert",
        // Array/prototype members that Object.prototype lacks.
        "push", "pop", "slice", "map", "filter", "reduce", "find",
        "includes", "indexOf", "forEach", "concat", "reverse", "shift",
        "unshift", "splice", "at", "every", "some", "flat",
        "limit", "offset", "size"
    ]

    set _bm25_name_is_reserved to to(name)
        if name is in BM25_PROTO_API_FIELD_NAMES then
            give back yes
        end
        // Conservative: underscore-prefixed/internal names are never exposed as
        // direct record fields from attacker-controlled corpus tokens.
        if text.starts_with(name, "_") then
            give back yes
        end
        give back no
    end

    // Field names are deduplicated token strings; validate that they are
    // nonempty, NUL-free, unique, and not reserved/prototype-shadowing before
    // handing attacker-controlled text to collections.namedtuple. Unsafe names
    // always take the injective ASCII escaped fallback.
    set _bm25_field_names_ok to to(names)
        set bm25_fno_total to 0
        for each bm25_fno_name in names
            if not is_text(bm25_fno_name) then
                give back no
            end
            if bm25_fno_name is "" then
                give back no
            end
            set bm25_fno_total to bm25_fno_total + length(bm25_fno_name)
            if bm25_fno_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                give back no
            end
            if text.count(bm25_fno_name, "\u0000") > 0 then
                give back no
            end
            if _bm25_name_is_reserved(bm25_fno_name) then
                give back no
            end
        end
        if length(names) > 1 then
            if length(collections.counter(names).counts) is not length(names) then
                give back no
            end
        end
        give back yes
    end

    set _bm25_field_names_escaped to to(names)
        set bm25_fen_out to []
        set bm25_fen_seen to collections.defaultdict(no)
        set bm25_fen_index to 0
        set bm25_fen_total to 0
        for each bm25_fen_name in names
            set bm25_fen_bytes to bytes.from_text(bm25_fen_name)
            if length(bm25_fen_bytes) * 2 + 1 > BM25_MAX_FIELD_NAME_CHARS then
                _bm25_fail("term frequency field name is too long to escape")
            end
            // Build escaped names with list/join so assembling each name is
            // linear in its byte length instead of O(L^2) string copying.
            set bm25_fen_chunks to ["x"]
            for each bm25_fen_byte in bm25_fen_bytes
                append("bm25_fen_chunks", _bm25_hex_byte(bm25_fen_byte))
            end
            set bm25_fen_encoded to text.join(bm25_fen_chunks, "")
            set bm25_fen_found to collections.get(bm25_fen_seen, _bm25_cache_key(bm25_fen_encoded))
            if bm25_fen_found.value is yes then
                // Hex encodings contain no underscore, and the global index
                // makes suffixed names unique in one pass: a suffixed name can
                // never collide with an unsuffixed hex name, and each suffix
                // value is emitted at most once.
                set bm25_fen_encoded to bm25_fen_encoded + "_" + to_text(bm25_fen_index)
                set bm25_fen_index to bm25_fen_index + 1
                if collections.get(bm25_fen_seen, _bm25_cache_key(bm25_fen_encoded)).value is yes then
                    _bm25_fail("term frequency field names could not be escaped uniquely")
                end
            end
            set bm25_fen_total to bm25_fen_total + length(bm25_fen_encoded)
            if bm25_fen_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                _bm25_fail("term frequency field names require more than " + to_text(BM25_MAX_ESCAPED_FIELD_CHARS) + " escaped characters")
            end
            set bm25_fen_seen to collections.put(bm25_fen_seen, _bm25_cache_key(bm25_fen_encoded), yes)
            append("bm25_fen_out", bm25_fen_encoded)
        end
        give back bm25_fen_out
    end

    // Unconditional record-integrity check: every field must exist in exact
    // name order with the exact value, re-enumeration must be stable, and
    // field lookups after API calls must still return the exact values.
    // Exported for direct hostile-record regression testing.
    set _bm25_record_integrity_ok to to(record, names, values)
        if is_record(record) is no then
            give back no
        end
        set bm25_ri_names_len to length(names)
        if length(values) is not bm25_ri_names_len then
            give back no
        end
        set bm25_ri_keys to keys(record)
        if length(bm25_ri_keys) is not bm25_ri_names_len then
            give back no
        end
        set bm25_ri_index to 0
        while bm25_ri_index < bm25_ri_names_len
            if bm25_ri_keys[bm25_ri_index] is not names[bm25_ri_index] then
                give back no
            end
            if collections.field(record, names[bm25_ri_index]) is not values[bm25_ri_index] then
                give back no
            end
            set bm25_ri_index to bm25_ri_index + 1
        end
        set bm25_ri_keys_again to keys(record)
        if length(bm25_ri_keys_again) is not bm25_ri_names_len then
            give back no
        end
        set bm25_ri_index to 0
        while bm25_ri_index < bm25_ri_names_len
            if bm25_ri_keys_again[bm25_ri_index] is not names[bm25_ri_index] then
                give back no
            end
            if collections.field(record, bm25_ri_keys_again[bm25_ri_index]) is not values[bm25_ri_index] then
                give back no
            end
            set bm25_ri_index to bm25_ri_index + 1
        end
        give back yes
    end

    // Build a record (through collections.namedtuple by default or through an
    // injected factory for hostile-runtime regression tests) and verify it
    // unconditionally. The empty-record probe always runs: a runtime that
    // leaks inherited/prototype keys into records is rejected and the caller
    // falls back to the injective ASCII path or fails closed.
    set _bm25_verified_frequency_record to to(names, values, factory)
        set bm25_vfr_record to nothing
        try
            if factory is nothing then
                set bm25_vfr_record to collections.namedtuple(names, values)
            else
                set bm25_vfr_record to factory(names, values)
            end
        catch problem
            give back nothing
        end
        try
            if _bm25_record_integrity_ok(bm25_vfr_record, names, values) is no then
                give back nothing
            end
        catch problem
            give back nothing
        end
        try
            set bm25_vfr_empty to nothing
            if factory is nothing then
                set bm25_vfr_empty to collections.namedtuple([], [])
            else
                set bm25_vfr_empty to factory([], [])
            end
            if is_record(bm25_vfr_empty) is no then
                give back nothing
            end
            if length(keys(bm25_vfr_empty)) is not 0 then
                give back nothing
            end
            // Re-enumerate and re-read after the empty-record probe.
            if _bm25_record_integrity_ok(bm25_vfr_record, names, values) is no then
                give back nothing
            end
        catch problem
            give back nothing
        end
        give back bm25_vfr_record
    end

    set _bm25_build_frequency_record to to(names, values)
        set bm25_bfr_raw_names to names
        set bm25_bfr_record to nothing
        // Enforce the aggregate field-name character budget before either
        // namedtuple path. Primary names skip escaping, so without this check
        // the primary path could hand an unbounded aggregate of attacker
        // controlled names to collections.namedtuple even though the escaped
        // fallback is bounded.
        set bm25_bfr_name_total to 0
        for each bm25_bfr_name in names
            if is_text(bm25_bfr_name) then
                set bm25_bfr_name_total to bm25_bfr_name_total + length(bm25_bfr_name)
                if bm25_bfr_name_total > BM25_MAX_ESCAPED_FIELD_CHARS then
                    _bm25_fail("term frequency field names require more than " + to_text(BM25_MAX_ESCAPED_FIELD_CHARS) + " characters")
                end
            end
        end
        if _bm25_field_names_ok(names) then
            set bm25_bfr_record to _bm25_verified_frequency_record(names, values)
        end
        if bm25_bfr_record is not nothing then
            give back bm25_bfr_record
        end
        // Fallback strictly ASCII injective field names ordered by bytes. The
        // whole fallback, including namedtuple creation, is wrapped and its
        // values are verified exactly like the primary path.
        set bm25_bfr_escaped to nothing
        try
            set bm25_bfr_escaped to _bm25_field_names_escaped(bm25_bfr_raw_names)
        catch problem
            set bm25_bfr_escaped to nothing
        end
        if bm25_bfr_escaped is not nothing then
            set bm25_bfr_record to _bm25_verified_frequency_record(bm25_bfr_escaped, values)
        end
        if bm25_bfr_record is nothing then
            _bm25_fail("term frequency field names could not be represented safely")
        end
        give back bm25_bfr_record
    end

    to term_freq(value, options)
        set bm25_tf_terms to _bm25_terms(value, options)
        set bm25_tf_entries to _bm25_tf_entries(bm25_tf_terms)
        set bm25_tf_names to []
        set bm25_tf_values to []
        for each bm25_tf_entry in bm25_tf_entries
            append("bm25_tf_names", bm25_tf_entry.term)
            append("bm25_tf_values", bm25_tf_entry.count)
        end
        give back _bm25_build_frequency_record(bm25_tf_names, bm25_tf_values)
    end

    to idf_from_counts(document_frequency, document_count)
        set bm25_ifc_df to _bm25_count(document_frequency, "document_frequency")
        set bm25_ifc_n to _bm25_count(document_count, "document_count")
        if bm25_ifc_df > bm25_ifc_n then
            _bm25_fail("document_frequency must not exceed document_count")
        end
        give back _bm25_idf_value(bm25_ifc_df, bm25_ifc_n)
    end

    to idf(term, documents, options)
        set bm25_i_opts to _bm25_options(options)
        set bm25_i_prepared to _bm25_prepare(bm25_i_opts)
        if is_number(term) and is_number(documents) then
            give back idf_from_counts(term, documents)
        end
        if is_list(term) then
            if length(term) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        else if is_text(term) then
            _bm25_guard_chars(term, "idf term")
            if _bm25_raw_token_count(term) > BM25_MAX_QUERY_TOKENS then
                _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
            end
        end
        set bm25_i_terms to _bm25_terms_prepared(term, bm25_i_prepared)
        if length(bm25_i_terms) > BM25_MAX_QUERY_TOKENS then
            _bm25_fail("idf term must contain at most " + to_text(BM25_MAX_QUERY_TOKENS) + " tokens")
        end
        if not is_list(documents) then
            _bm25_fail("documents must be a list of documents")
        end
        if length(bm25_i_terms) is not 0 then
            if length(bm25_i_terms) is not 1 then
                _bm25_fail("idf term must contain exactly one token")
            end
        end
        set bm25_i_docs to _bm25_documents(documents, bm25_i_prepared)
        if length(bm25_i_terms) is 0 then
            give back 0
        end
        set bm25_i_count to length(bm25_i_docs)
        if bm25_i_count is 0 then
            give back 0
        end
        _bm25_guard_work(bm25_i_terms, bm25_i_docs, nothing, bm25_i_prepared, 1)
        set bm25_i_df_value to _bm25_term_document_frequency(bm25_i_terms[0], bm25_i_docs)
        give back _bm25_idf_value(bm25_i_df_value, bm25_i_count)
    end

    to score_doc(query, document, corpus, options)
        set bm25_s_opts to _bm25_options(options)
        set bm25_s_k1 to _bm25_k1(bm25_s_opts)
        set bm25_s_b to _bm25_b(bm25_s_opts)
        set bm25_s_use_idf to _bm25_use_idf(bm25_s_opts)
        set bm25_s_prepared to _bm25_prepare(bm25_s_opts)
        set bm25_s_query to _bm25_query_unique(query, bm25_s_prepared)
        set bm25_s_document to _bm25_terms_prepared(document, bm25_s_prepared)
        set bm25_s_docs to _bm25_documents(corpus, bm25_s_prepared)
        set bm25_s_count to length(bm25_s_docs)
        if bm25_s_count is 0 then
            give back 0
        end
        _bm25_guard_work(bm25_s_query, bm25_s_docs, bm25_s_document, bm25_s_prepared, 1)
        set bm25_s_weights to _bm25_query_weights(bm25_s_query, bm25_s_docs, bm25_s_count, bm25_s_use_idf)
        set bm25_s_average to _bm25_average_length(bm25_s_docs)
        give back _bm25_score_terms(bm25_s_query, bm25_s_weights, bm25_s_document, bm25_s_average, bm25_s_k1, bm25_s_b)
    end

    to rank_corpus(query, corpus, options)
        set bm25_r_opts to _bm25_options(options)
        if not is_list(corpus) then
            _bm25_fail("corpus must be a list of documents")
        end
        set bm25_r_k1 to _bm25_k1(bm25_r_opts)
        set bm25_r_b to _bm25_b(bm25_r_opts)
        set bm25_r_use_idf to _bm25_use_idf(bm25_r_opts)
        set bm25_r_limit to _bm25_limit(bm25_r_opts)
        set bm25_r_prepared to _bm25_prepare(bm25_r_opts)
        set bm25_r_query to _bm25_query_unique(query, bm25_r_prepared)
        set bm25_r_docs to _bm25_documents(corpus, bm25_r_prepared)
        set bm25_r_count to length(bm25_r_docs)
        if bm25_r_count is 0 then
            give back []
        end
        _bm25_guard_work(bm25_r_query, bm25_r_docs, nothing, bm25_r_prepared, 2)
        set bm25_r_weights to _bm25_query_weights(bm25_r_query, bm25_r_docs, bm25_r_count, bm25_r_use_idf)
        set bm25_r_average to _bm25_average_length(bm25_r_docs)
        set bm25_r_candidates to []
        set bm25_r_index to 0
        while bm25_r_index < bm25_r_count
            set bm25_r_score to _bm25_score_terms(bm25_r_query, bm25_r_weights, bm25_r_docs[bm25_r_index], bm25_r_average, bm25_r_k1, bm25_r_b)
            if not _bm25_is_finite(bm25_r_score) then
                _bm25_fail("score must be finite")
            end
            set bm25_r_candidate to {index: bm25_r_index, score: bm25_r_score, neg: 0 - bm25_r_score, document: _bm25_copy_document(corpus[bm25_r_index])}
            append("bm25_r_candidates", bm25_r_candidate)
            set bm25_r_index to bm25_r_index + 1
        end
        set bm25_r_ranked to []
        set bm25_r_sorted_all to sort(bm25_r_candidates, "neg")
        if length(bm25_r_sorted_all) is not bm25_r_count then
            _bm25_fail("ranking invariant violated")
        end
        set bm25_r_pos to 0
        while bm25_r_pos < length(bm25_r_sorted_all)
            set bm25_r_group_start to bm25_r_pos
            set bm25_r_group_key to bm25_r_sorted_all[bm25_r_pos].neg
            set bm25_r_group to []
            while bm25_r_pos < length(bm25_r_sorted_all)
                if bm25_r_sorted_all[bm25_r_pos].neg is not bm25_r_group_key then
                    break
                end
                append("bm25_r_group", bm25_r_sorted_all[bm25_r_pos])
                set bm25_r_pos to bm25_r_pos + 1
            end
            if bm25_r_pos is bm25_r_group_start then
                _bm25_fail("ranking invariant violated")
            end
            for each bm25_r_tied in sort(bm25_r_group, "index")
                // Candidate documents are already copied once per corpus entry,
                // so each ranked result reuses its private copy without a
                // second deep copy on the hot path.
                set bm25_r_item to {index: bm25_r_tied.index, score: bm25_r_tied.score, document: bm25_r_tied.document}
                append("bm25_r_ranked", bm25_r_item)
            end
        end
        if bm25_r_limit is nothing then
            give back bm25_r_ranked
        end
        if bm25_r_limit >= length(bm25_r_ranked) then
            give back bm25_r_ranked
        end
        set bm25_r_out to []
        set bm25_r_position to 0
        while bm25_r_position < bm25_r_limit
            append("bm25_r_out", bm25_r_ranked[bm25_r_position])
            set bm25_r_position to bm25_r_position + 1
        end
        give back bm25_r_out
    end

    to tokenise(value, options)
        give back tokenize(value, options)
    end

    to term_frequencies(value, options)
        give back term_freq(value, options)
    end

    to inverse_document_frequency(term, documents, options)
        give back idf(term, documents, options)
    end

    to score_document(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to bm25_score(query, document, corpus, options)
        give back score_doc(query, document, corpus, options)
    end

    to rank_documents(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    to rank(query, corpus, options)
        give back rank_corpus(query, corpus, options)
    end

    export tokenize, term_freq, idf_from_counts, idf, score_doc, rank_corpus
    export tokenise, term_frequencies, inverse_document_frequency, score_document, bm25_score, rank_documents, rank
end
