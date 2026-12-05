// web_mime_type - pure Redblue MIME type lookup and extension resolution.
//
// The registry is derived from the public mime-db dataset (MIT) and the
// behaviour of Python's mimetypes module (PSF-2.0) and Go's net/http/mime
// package (BSD-3-Clause). The implementation itself is original pure Redblue.
module web_mime_type
    set TYPES to [
        {media_type: "text/html", ext: "html"},
        {media_type: "text/plain", ext: "txt"},
        {media_type: "text/css", ext: "css"},
        {media_type: "text/csv", ext: "csv"},
        {media_type: "text/javascript", ext: "js"},
        {media_type: "text/markdown", ext: "md"},
        {media_type: "text/calendar", ext: "ics"},
        {media_type: "text/vcard", ext: "vcf"},
        {media_type: "text/rtf", ext: "rtf"},
        {media_type: "text/x-shellscript", ext: "sh"},
        {media_type: "text/x-c", ext: "c"},
        {media_type: "text/x-c++", ext: "cpp"},
        {media_type: "application/json", ext: "json"},
        {media_type: "application/ld+json", ext: "jsonld"},
        {media_type: "application/xml", ext: "xml"},
        {media_type: "text/xml", ext: "xml"},
        {media_type: "application/xhtml+xml", ext: "xhtml"},
        {media_type: "application/javascript", ext: "js"},
        {media_type: "application/ecmascript", ext: "es"},
        {media_type: "application/pdf", ext: "pdf"},
        {media_type: "application/zip", ext: "zip"},
        {media_type: "application/gzip", ext: "gz"},
        {media_type: "application/x-tar", ext: "tar"},
        {media_type: "application/x-7z-compressed", ext: "7z"},
        {media_type: "application/x-rar-compressed", ext: "rar"},
        {media_type: "application/x-bzip2", ext: "bz2"},
        {media_type: "application/x-xz", ext: "xz"},
        {media_type: "application/zstd", ext: "zst"},
        {media_type: "application/wasm", ext: "wasm"},
        {media_type: "application/octet-stream", ext: "bin"},
        {media_type: "application/msword", ext: "doc"},
        {media_type: "application/vnd.openxmlformats-officedocument.wordprocessingml.document", ext: "docx"},
        {media_type: "application/vnd.ms-excel", ext: "xls"},
        {media_type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", ext: "xlsx"},
        {media_type: "application/vnd.ms-powerpoint", ext: "ppt"},
        {media_type: "application/vnd.openxmlformats-officedocument.presentationml.presentation", ext: "pptx"},
        {media_type: "application/vnd.oasis.opendocument.text", ext: "odt"},
        {media_type: "application/vnd.oasis.opendocument.spreadsheet", ext: "ods"},
        {media_type: "application/vnd.oasis.opendocument.presentation", ext: "odp"},
        {media_type: "application/epub+zip", ext: "epub"},
        {media_type: "application/graphql", ext: "graphql"},
        {media_type: "application/yaml", ext: "yaml"},
        {media_type: "application/toml", ext: "toml"},
        {media_type: "application/sql", ext: "sql"},
        {media_type: "application/rtf", ext: "rtf"},
        {media_type: "application/atom+xml", ext: "atom"},
        {media_type: "application/rss+xml", ext: "rss"},
        {media_type: "application/manifest+json", ext: "webmanifest"},
        {media_type: "application/vnd.api+json", ext: "json"},
        {media_type: "application/x-httpd-php", ext: "php"},
        {media_type: "application/x-shockwave-flash", ext: "swf"},
        {media_type: "application/java-archive", ext: "jar"},
        {media_type: "application/x-ndjson", ext: "ndjson"},
        {media_type: "font/woff", ext: "woff"},
        {media_type: "font/woff2", ext: "woff2"},
        {media_type: "font/ttf", ext: "ttf"},
        {media_type: "font/otf", ext: "otf"},
        {media_type: "image/png", ext: "png"},
        {media_type: "image/jpeg", ext: "jpg"},
        {media_type: "image/gif", ext: "gif"},
        {media_type: "image/webp", ext: "webp"},
        {media_type: "image/svg+xml", ext: "svg"},
        {media_type: "image/bmp", ext: "bmp"},
        {media_type: "image/tiff", ext: "tiff"},
        {media_type: "image/x-icon", ext: "ico"},
        {media_type: "image/vnd.microsoft.icon", ext: "ico"},
        {media_type: "image/avif", ext: "avif"},
        {media_type: "image/heic", ext: "heic"},
        {media_type: "image/heif", ext: "heif"},
        {media_type: "image/apng", ext: "apng"},
        {media_type: "image/jxl", ext: "jxl"},
        {media_type: "audio/mpeg", ext: "mp3"},
        {media_type: "audio/ogg", ext: "ogg"},
        {media_type: "audio/wav", ext: "wav"},
        {media_type: "audio/webm", ext: "weba"},
        {media_type: "audio/aac", ext: "aac"},
        {media_type: "audio/flac", ext: "flac"},
        {media_type: "audio/mp4", ext: "m4a"},
        {media_type: "audio/midi", ext: "mid"},
        {media_type: "audio/opus", ext: "opus"},
        {media_type: "video/mp4", ext: "mp4"},
        {media_type: "video/webm", ext: "webm"},
        {media_type: "video/ogg", ext: "ogv"},
        {media_type: "video/mpeg", ext: "mpeg"},
        {media_type: "video/quicktime", ext: "mov"},
        {media_type: "video/x-msvideo", ext: "avi"},
        {media_type: "video/x-matroska", ext: "mkv"},
        {media_type: "video/3gpp", ext: "3gp"},
        {media_type: "video/x-flv", ext: "flv"},
        {media_type: "video/mp2t", ext: "ts"},
        {media_type: "text/html", ext: "htm"},
        {media_type: "text/plain", ext: "text"},
        {media_type: "text/plain", ext: "log"},
        {media_type: "image/jpeg", ext: "jpeg"},
        {media_type: "image/jpeg", ext: "jpe"},
        {media_type: "image/tiff", ext: "tif"},
        {media_type: "application/yaml", ext: "yml"},
        {media_type: "text/javascript", ext: "mjs"},
        {media_type: "text/javascript", ext: "cjs"},
        {media_type: "text/markdown", ext: "markdown"},
        {media_type: "application/json", ext: "map"},
        {media_type: "text/x-c", ext: "h"},
        {media_type: "text/x-c++", ext: "hpp"},
        {media_type: "text/x-c++", ext: "cc"},
        {media_type: "application/x-httpd-php", ext: "phtml"}
    ]

    export lookup_type
    export extensions_for
    export charset_for
    export is_text
    export normalize_type

    to strip_quotes(wm_value)
        set wm_n to length(wm_value)
        if wm_n < 2 then
            return wm_value
        end
        if starts_with(wm_value, "\"") and ends_with(wm_value, "\"") then
            if wm_n is 2 then
                return ""
            end
            set wm_inner to text.slice(wm_value, 1, wm_n - 2)
            set wm_out to ""
            set wm_i to 0
            while wm_i < length(wm_inner)
                set wm_ch to text.slice(wm_inner, wm_i, 1)
                if wm_ch is "\\" and wm_i + 1 < length(wm_inner) then
                    set wm_i to wm_i + 1
                    set wm_out to wm_out + text.slice(wm_inner, wm_i, 1)
                else
                    set wm_out to wm_out + wm_ch
                end
                set wm_i to wm_i + 1
            end
            return wm_out
        end
        return wm_value
    end

    to split_semicolons(wm_value)
        set wm_out to []
        set wm_current to ""
        set wm_quoted to no
        set wm_escaped to no
        set wm_i to 0
        while wm_i < length(wm_value)
            set wm_ch to text.slice(wm_value, wm_i, 1)
            if wm_quoted then
                if wm_escaped then
                    set wm_escaped to no
                    set wm_current to wm_current + wm_ch
                else
                    if wm_ch is "\\" then
                        set wm_escaped to yes
                        set wm_current to wm_current + wm_ch
                    else
                        if wm_ch is "\"" then
                            set wm_quoted to no
                            set wm_current to wm_current + wm_ch
                        else
                            set wm_current to wm_current + wm_ch
                        end
                    end
                end
            else
                if wm_ch is "\"" then
                    set wm_quoted to yes
                    set wm_current to wm_current + wm_ch
                else
                    if wm_ch is ";" then
                        set wm_out to push(wm_out, wm_current)
                        set wm_current to ""
                    else
                        set wm_current to wm_current + wm_ch
                    end
                end
            end
            set wm_i to wm_i + 1
        end
        set wm_out to push(wm_out, wm_current)
        return wm_out
    end

    to find_charset(wm_value)
        set wm_chunks to split_semicolons(wm_value)
        set wm_i to 1
        while wm_i < length(wm_chunks)
            set wm_item to trim(wm_chunks[wm_i])
            if wm_item is not "" then
                set wm_eq to text.index_of(wm_item, "=")
                if wm_eq is not nothing then
                    set wm_name to lowercase(trim(text.slice(wm_item, 0, wm_eq)))
                    if wm_name is "charset" then
                        set wm_raw to trim(text.slice(wm_item, wm_eq + 1, length(wm_item) - wm_eq - 1))
                        return strip_quotes(wm_raw)
                    end
                end
            end
            set wm_i to wm_i + 1
        end
        return nothing
    end

    to normalize_type(wm_value)
        if type_of(wm_value) is not "text" then
            return nothing
        end
        set wm_v to trim(wm_value)
        if wm_v is "" then
            return nothing
        end
        set wm_semi to text.index_of(wm_v, ";")
        if wm_semi is not nothing then
            set wm_v to trim(text.slice(wm_v, 0, wm_semi))
        end
        set wm_v to lowercase(wm_v)
        if wm_v is "" then
            return nothing
        end
        set wm_slash to text.index_of(wm_v, "/")
        if wm_slash is nothing then
            return nothing
        end
        set wm_kind to trim(text.slice(wm_v, 0, wm_slash))
        set wm_rest to length(wm_v) - wm_slash - 1
        if wm_rest < 1 then
            return nothing
        end
        set wm_subtype to trim(text.slice(wm_v, wm_slash + 1, wm_rest))
        if wm_kind is "" or wm_subtype is "" then
            return nothing
        end
        if contains(wm_kind, "/") or contains(wm_subtype, "/") then
            return nothing
        end
        if contains(wm_kind, " ") or contains(wm_subtype, " ") then
            return nothing
        end
        return wm_kind + "/" + wm_subtype
    end

    to normalize_ext(wm_value)
        if type_of(wm_value) is not "text" then
            return ""
        end
        set wm_v to lowercase(trim(wm_value))
        if wm_v is "" then
            return ""
        end
        set wm_semi to text.index_of(wm_v, ";")
        if wm_semi is not nothing then
            set wm_v to text.slice(wm_v, 0, wm_semi)
        end
        set wm_q to text.index_of(wm_v, "?")
        if wm_q is not nothing then
            set wm_v to text.slice(wm_v, 0, wm_q)
        end
        set wm_h to text.index_of(wm_v, "#")
        if wm_h is not nothing then
            set wm_v to text.slice(wm_v, 0, wm_h)
        end
        set wm_slash to text.last_index_of(wm_v, "/")
        if wm_slash is not nothing then
            set wm_v to text.slice(wm_v, wm_slash + 1, length(wm_v) - wm_slash - 1)
        end
        set wm_dot to text.last_index_of(wm_v, ".")
        if wm_dot is not nothing then
            set wm_v to text.slice(wm_v, wm_dot + 1, length(wm_v) - wm_dot - 1)
        end
        return wm_v
    end

    to is_textual(wm_media_type)
        if wm_media_type is nothing then
            return no
        end
        set wm_slash to text.index_of(wm_media_type, "/")
        if wm_slash is nothing then
            return no
        end
        set wm_kind to text.slice(wm_media_type, 0, wm_slash)
        set wm_subtype to text.slice(wm_media_type, wm_slash + 1, length(wm_media_type) - wm_slash - 1)
        if wm_kind is "text" then
            return yes
        end
        if wm_media_type is "application/json" then
            return yes
        end
        if wm_media_type is "application/ld+json" then
            return yes
        end
        if wm_media_type is "application/xml" then
            return yes
        end
        if wm_media_type is "application/xhtml+xml" then
            return yes
        end
        if wm_media_type is "application/javascript" then
            return yes
        end
        if wm_media_type is "application/ecmascript" then
            return yes
        end
        if wm_media_type is "application/graphql" then
            return yes
        end
        if wm_media_type is "application/yaml" then
            return yes
        end
        if wm_media_type is "application/toml" then
            return yes
        end
        if wm_media_type is "application/sql" then
            return yes
        end
        if wm_media_type is "application/rtf" then
            return yes
        end
        if wm_media_type is "application/atom+xml" then
            return yes
        end
        if wm_media_type is "application/rss+xml" then
            return yes
        end
        if wm_media_type is "application/manifest+json" then
            return yes
        end
        if wm_media_type is "application/vnd.api+json" then
            return yes
        end
        if wm_media_type is "application/x-www-form-urlencoded" then
            return yes
        end
        if wm_media_type is "application/x-httpd-php" then
            return yes
        end
        if wm_media_type is "application/x-ndjson" then
            return yes
        end
        if wm_media_type is "image/svg+xml" then
            return yes
        end
        if ends_with(wm_subtype, "+json") then
            return yes
        end
        if ends_with(wm_subtype, "+xml") then
            return yes
        end
        if ends_with(wm_subtype, "+yaml") then
            return yes
        end
        if ends_with(wm_subtype, "+toml") then
            return yes
        end
        return no
    end

    to append_unique(wm_list, wm_value)
        for each wm_item in wm_list
            if wm_item is wm_value then
                return wm_list
            end
        end
        return push(wm_list, wm_value)
    end

    to lookup_type(wm_value)
        if type_of(wm_value) is not "text" then
            return nothing
        end
        set wm_ext to normalize_ext(wm_value)
        if wm_ext is not "" then
            for each wm_row in TYPES
                if wm_row.ext is wm_ext then
                    return wm_row.media_type
                end
            end
        end
        set wm_type to normalize_type(wm_value)
        if wm_type is not nothing then
            for each wm_row in TYPES
                if wm_row.media_type is wm_type then
                    return wm_row.media_type
                end
            end
        end
        return nothing
    end

    to extensions_for(wm_value)
        set wm_type to normalize_type(wm_value)
        if wm_type is nothing then
            return []
        end
        set wm_out to []
        for each wm_row in TYPES
            if wm_row.media_type is wm_type then
                set wm_out to append_unique(wm_out, wm_row.ext)
            end
        end
        return wm_out
    end

    to charset_for(wm_value)
        set wm_type to normalize_type(wm_value)
        if wm_type is nothing then
            return nothing
        end
        set wm_charset to find_charset(wm_value)
        if wm_charset is not nothing then
            set wm_charset to lowercase(trim(wm_charset))
            if wm_charset is not "" then
                return wm_charset
            end
        end
        if is_textual(wm_type) then
            return "utf-8"
        end
        return nothing
    end

    to is_text(wm_value)
        set wm_type to normalize_type(wm_value)
        if wm_type is nothing then
            return no
        end
        return is_textual(wm_type)
    end
end
