// web_mime_sniff - pure Redblue MIME type detection from extensions and paths.
//
// The registry follows the public mime-db dataset (MIT), Python's mimetypes
// module (PSF-2.0), Go's net/http/mime package (BSD-3-Clause), and the
// jshttp/mime-types package (MIT). The implementation is original pure Redblue.
//
// Every non-parameter local carries the module prefix `wms_` because Redblue
// assignment searches live scopes for an existing binding before creating one.
module web_mime_sniff
    set MEDIA_TYPES to [
        {media_type: "text/html", ext: "html"},
        {media_type: "text/plain", ext: "txt"},
        {media_type: "text/css", ext: "css"},
        {media_type: "text/csv", ext: "csv"},
        {media_type: "text/tab-separated-values", ext: "tsv"},
        {media_type: "text/javascript", ext: "js"},
        {media_type: "text/markdown", ext: "md"},
        {media_type: "text/calendar", ext: "ics"},
        {media_type: "text/vcard", ext: "vcf"},
        {media_type: "application/rtf", ext: "rtf"},
        {media_type: "text/rtf", ext: "rtf"},
        {media_type: "text/x-shellscript", ext: "sh"},
        {media_type: "text/x-c", ext: "c"},
        {media_type: "text/x-c++", ext: "cpp"},
        {media_type: "text/x-python", ext: "py"},
        {media_type: "text/x-ruby", ext: "rb"},
        {media_type: "text/x-java-source", ext: "java"},
        {media_type: "text/x-perl", ext: "pl"},
        {media_type: "text/x-php", ext: "php"},
        {media_type: "text/x-go", ext: "go"},
        {media_type: "text/x-rust", ext: "rs"},
        {media_type: "text/x-lua", ext: "lua"},
        {media_type: "application/yaml", ext: "yaml"},
        {media_type: "text/x-yaml", ext: "yaml"},
        {media_type: "application/toml", ext: "toml"},
        {media_type: "text/x-toml", ext: "toml"},
        {media_type: "text/x-ini", ext: "ini"},
        {media_type: "text/x-diff", ext: "diff"},
        {media_type: "text/x-patch", ext: "patch"},
        {media_type: "text/x-tex", ext: "tex"},
        {media_type: "text/x-rst", ext: "rst"},
        {media_type: "text/x-vcard", ext: "vcf"},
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
        {media_type: "application/vnd.rar", ext: "rar"},
        {media_type: "application/x-bzip2", ext: "bz2"},
        {media_type: "application/x-xz", ext: "xz"},
        {media_type: "application/zstd", ext: "zst"},
        {media_type: "application/x-lzma", ext: "lzma"},
        {media_type: "application/x-compress", ext: "z"},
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
        {media_type: "application/vnd.oasis.opendocument.graphics", ext: "odg"},
        {media_type: "application/epub+zip", ext: "epub"},
        {media_type: "application/graphql", ext: "graphql"},
        {media_type: "application/x-yaml", ext: "yaml"},
        {media_type: "application/sql", ext: "sql"},
        {media_type: "application/atom+xml", ext: "atom"},
        {media_type: "application/rss+xml", ext: "rss"},
        {media_type: "application/manifest+json", ext: "webmanifest"},
        {media_type: "application/vnd.api+json", ext: "json"},
        {media_type: "application/geo+json", ext: "geojson"},
        {media_type: "application/topo+json", ext: "topojson"},
        {media_type: "application/x-ndjson", ext: "ndjson"},
        {media_type: "application/x-httpd-php", ext: "php"},
        {media_type: "application/x-shockwave-flash", ext: "swf"},
        {media_type: "application/java-archive", ext: "jar"},
        {media_type: "application/vnd.android.package-archive", ext: "apk"},
        {media_type: "application/x-msdownload", ext: "exe"},
        {media_type: "application/x-iso9660-image", ext: "iso"},
        {media_type: "application/x-apple-diskimage", ext: "dmg"},
        {media_type: "application/vnd.microsoft.portable-executable", ext: "exe"},
        {media_type: "application/x-msi", ext: "msi"},
        {media_type: "application/x-debian-package", ext: "deb"},
        {media_type: "application/x-rpm", ext: "rpm"},
        {media_type: "application/vnd.apple.installer+xml", ext: "mpkg"},
        {media_type: "application/x-httpd-php-source", ext: "phps"},
        {media_type: "application/x-latex", ext: "latex"},
        {media_type: "application/x-tex", ext: "tex"},
        {media_type: "application/x-sh", ext: "sh"},
        {media_type: "application/x-csh", ext: "csh"},
        {media_type: "application/x-perl", ext: "pl"},
        {media_type: "application/x-python", ext: "py"},
        {media_type: "application/x-ruby", ext: "rb"},
        {media_type: "application/x-javascript", ext: "js"},
        {media_type: "application/x-www-form-urlencoded", ext: "form"},
        {media_type: "application/x-ipynb+json", ext: "ipynb"},
        {media_type: "application/vnd.google-earth.kml+xml", ext: "kml"},
        {media_type: "application/vnd.google-earth.kmz", ext: "kmz"},
        {media_type: "font/woff", ext: "woff"},
        {media_type: "font/woff2", ext: "woff2"},
        {media_type: "font/ttf", ext: "ttf"},
        {media_type: "font/otf", ext: "otf"},
        {media_type: "application/vnd.ms-fontobject", ext: "eot"},
        {media_type: "application/font-sfnt", ext: "sfnt"},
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
        {media_type: "image/psd", ext: "psd"},
        {media_type: "image/x-xcf", ext: "xcf"},
        {media_type: "audio/mpeg", ext: "mp3"},
        {media_type: "audio/ogg", ext: "ogg"},
        {media_type: "audio/wav", ext: "wav"},
        {media_type: "audio/webm", ext: "weba"},
        {media_type: "audio/aac", ext: "aac"},
        {media_type: "audio/flac", ext: "flac"},
        {media_type: "audio/mp4", ext: "m4a"},
        {media_type: "audio/midi", ext: "mid"},
        {media_type: "audio/opus", ext: "opus"},
        {media_type: "audio/x-ms-wma", ext: "wma"},
        {media_type: "audio/x-aiff", ext: "aiff"},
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
        {media_type: "video/x-ms-wmv", ext: "wmv"},
        {media_type: "video/x-m4v", ext: "m4v"},
        {media_type: "application/vnd.apple.mpegurl", ext: "m3u8"},
        {media_type: "application/x-mpegurl", ext: "m3u8"},
        {media_type: "text/html", ext: "htm"},
        {media_type: "text/plain", ext: "text"},
        {media_type: "text/plain", ext: "log"},
        {media_type: "text/plain", ext: "conf"},
        {media_type: "text/plain", ext: "cfg"},
        {media_type: "text/plain", ext: "properties"},
        {media_type: "text/plain", ext: "env"},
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
        {media_type: "text/x-c++", ext: "cxx"},
        {media_type: "text/x-c", ext: "hh"},
        {media_type: "application/x-httpd-php", ext: "phtml"},
        {media_type: "video/mpeg", ext: "mpg"},
        {media_type: "audio/wav", ext: "wave"},
        {media_type: "audio/midi", ext: "midi"},
        {media_type: "image/x-icon", ext: "cur"},
        {media_type: "application/x-font-woff", ext: "woff"},
        {media_type: "application/font-woff", ext: "woff"},
        {media_type: "application/font-woff2", ext: "woff2"},
        {media_type: "application/x-font-ttf", ext: "ttf"},
        {media_type: "application/x-font-otf", ext: "otf"},
        {media_type: "application/x-font-truetype", ext: "ttf"},
        {media_type: "application/x-font-opentype", ext: "otf"},
        {media_type: "application/vnd.ms-opentype", ext: "otf"},
        {media_type: "application/x-rar", ext: "rar"},
        {media_type: "application/x-zip-compressed", ext: "zip"},
        {media_type: "application/x-gzip", ext: "gz"},
        {media_type: "application/x-bzip", ext: "bz"},
        {media_type: "application/gzip", ext: "tgz"},
        {media_type: "application/x-compressed-tar", ext: "tgz"},
        {media_type: "application/x-gtar", ext: "gtar"},
        {media_type: "application/x-ustar", ext: "ustar"},
        {media_type: "image/jpeg", ext: "jfif"},
        {media_type: "image/jpeg", ext: "pjpeg"},
        {media_type: "image/jpeg", ext: "pjp"},
        {media_type: "image/svg+xml", ext: "svgz"},
        {media_type: "audio/ogg", ext: "oga"},
        {media_type: "audio/ogg", ext: "spx"},
        {media_type: "application/ogg", ext: "ogx"},
        {media_type: "audio/mp4", ext: "m4p"},
        {media_type: "audio/x-mpegurl", ext: "m3u"},
        {media_type: "video/quicktime", ext: "qt"},
        {media_type: "video/3gpp2", ext: "3g2"},
        {media_type: "video/mpeg", ext: "mpe"},
        {media_type: "video/mpeg", ext: "m1v"},
        {media_type: "video/mpeg", ext: "m2v"},
        {media_type: "application/java-archive", ext: "war"},
        {media_type: "application/java-archive", ext: "ear"},
        {media_type: "application/postscript", ext: "ps"},
        {media_type: "application/postscript", ext: "eps"},
        {media_type: "application/postscript", ext: "ai"},
        {media_type: "application/x-dvi", ext: "dvi"},
        {media_type: "application/x-httpd-php", ext: "php3"},
        {media_type: "application/x-httpd-php", ext: "php4"},
        {media_type: "application/x-httpd-php", ext: "php5"}
    ]

    export mime_from_extension
    export mime_from_path
    export extension_from_mime
    export is_text_mime

    to strip_query_and_fragment(value)
        set wms_v to value
        set wms_question to text.index_of(wms_v, "?")
        set wms_hash to text.index_of(wms_v, "#")
        set wms_cut to nothing
        if wms_question is not nothing then
            set wms_cut to wms_question
        end
        if wms_hash is not nothing then
            if wms_cut is nothing then
                set wms_cut to wms_hash
            else if wms_hash < wms_cut then
                set wms_cut to wms_hash
            end
        end
        if wms_cut is not nothing then
            set wms_v to text.slice(wms_v, 0, wms_cut)
        end
        give back wms_v
    end

    to strip_url_authority(value)
        set wms_marker to text.index_of(value, "://")
        if wms_marker is not nothing then
            set wms_after to wms_marker + 3
            if wms_after is greater than or equal to length(value) then
                give back ""
            end
            set wms_rest to text.slice(value, wms_after, length(value) - wms_after)
            set wms_slash to text.index_of(wms_rest, "/")
            if wms_slash is nothing then
                give back ""
            end
            give back text.slice(wms_rest, wms_slash, length(wms_rest) - wms_slash)
        end
        if starts_with(value, "//") then
            if length(value) is 2 then
                give back ""
            end
            set wms_rest to text.slice(value, 2, length(value) - 2)
            set wms_slash to text.index_of(wms_rest, "/")
            if wms_slash is nothing then
                give back ""
            end
            give back text.slice(wms_rest, wms_slash, length(wms_rest) - wms_slash)
        end
        give back value
    end

    to strip_path_parameters(value)
        set wms_semi to text.index_of(value, ";")
        if wms_semi is nothing then
            give back value
        end
        set wms_dot to text.last_index_of(value, ".")
        if wms_dot is not nothing then
            if wms_semi < wms_dot then
                set wms_tail to text.slice(value, wms_semi, length(value) - wms_semi)
                if text.index_of(wms_tail, "=") is nothing then
                    give back value
                end
            end
        end
        give back text.slice(value, 0, wms_semi)
    end

    to basename(value)
        set wms_slash to text.last_index_of(value, "/")
        set wms_backslash to text.last_index_of(value, "\\")
        set wms_separator to wms_slash
        if wms_backslash is not nothing then
            if wms_separator is nothing then
                set wms_separator to wms_backslash
            else if wms_backslash > wms_separator then
                set wms_separator to wms_backslash
            end
        end
        if wms_separator is nothing then
            give back value
        end
        give back text.slice(value, wms_separator + 1, length(value) - wms_separator - 1)
    end

    to normalize_extension(value)
        if type_of(value) is not "text" then
            give back ""
        end
        set wms_v to trim(value)
        if wms_v is "" then
            give back ""
        end
        set wms_v to strip_query_and_fragment(wms_v)
        set wms_has_authority to no
        if text.index_of(wms_v, "://") is not nothing then
            set wms_has_authority to yes
        end
        if starts_with(wms_v, "//") then
            set wms_has_authority to yes
        end
        set wms_has_separator to no
        if text.index_of(wms_v, "/") is not nothing then
            set wms_has_separator to yes
        end
        if text.index_of(wms_v, "\\") is not nothing then
            set wms_has_separator to yes
        end
        set wms_v to strip_url_authority(wms_v)
        set wms_base to basename(wms_v)
        set wms_base to strip_path_parameters(wms_base)
        if wms_base is "" or wms_base is "." or wms_base is ".." then
            give back ""
        end
        set wms_dot to text.last_index_of(wms_base, ".")
        if wms_dot is nothing then
            if wms_has_authority or wms_has_separator then
                give back ""
            end
            give back lowercase(wms_base)
        end
        if wms_dot is 0 then
            if length(wms_base) is 1 then
                give back ""
            end
            give back lowercase(text.slice(wms_base, 1, length(wms_base) - 1))
        end
        if wms_dot is length(wms_base) - 1 then
            give back ""
        end
        give back lowercase(text.slice(wms_base, wms_dot + 1, length(wms_base) - wms_dot - 1))
    end

    to extension_from_path(value)
        if type_of(value) is not "text" then
            give back nothing
        end
        set wms_v to trim(value)
        if wms_v is "" then
            give back nothing
        end
        set wms_v to strip_query_and_fragment(wms_v)
        set wms_v to strip_url_authority(wms_v)
        set wms_base to basename(wms_v)
        set wms_base to strip_path_parameters(wms_base)
        if wms_base is "" or wms_base is "." or wms_base is ".." then
            give back nothing
        end
        set wms_dot to text.last_index_of(wms_base, ".")
        if wms_dot is nothing then
            give back nothing
        end
        if wms_dot is 0 then
            give back nothing
        end
        if wms_dot is length(wms_base) - 1 then
            give back nothing
        end
        give back lowercase(text.slice(wms_base, wms_dot + 1, length(wms_base) - wms_dot - 1))
    end

    to media_for_extension(extension)
        for each wms_row in MEDIA_TYPES
            if wms_row.ext is extension then
                give back wms_row.media_type
            end
        end
        give back nothing
    end

    to split_semicolons(value)
        set wms_out to []
        set wms_current to ""
        set wms_quoted to no
        set wms_escaped to no
        set wms_i to 0
        while wms_i < length(value)
            set wms_ch to text.slice(value, wms_i, 1)
            if wms_quoted then
                if wms_escaped then
                    set wms_escaped to no
                    set wms_current to wms_current + wms_ch
                else
                    if wms_ch is "\\" then
                        set wms_escaped to yes
                        set wms_current to wms_current + wms_ch
                    else
                        if wms_ch is "\"" then
                            set wms_quoted to no
                            set wms_current to wms_current + wms_ch
                        else
                            set wms_current to wms_current + wms_ch
                        end
                    end
                end
            else
                if wms_ch is "\"" then
                    set wms_quoted to yes
                    set wms_current to wms_current + wms_ch
                else
                    if wms_ch is ";" then
                        set wms_out to push(wms_out, wms_current)
                        set wms_current to ""
                    else
                        set wms_current to wms_current + wms_ch
                    end
                end
            end
            set wms_i to wms_i + 1
        end
        set wms_out to push(wms_out, wms_current)
        give back wms_out
    end

    to is_media_token(value)
        if type_of(value) is not "text" then
            give back no
        end
        if value is "" then
            give back no
        end
        set wms_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!#$%&'+-.^_`|~"
        set wms_index to 0
        while wms_index < length(value)
            set wms_character to text.slice(value, wms_index, 1)
            if text.index_of(wms_allowed, wms_character) is nothing then
                give back no
            end
            set wms_index to wms_index + 1
        end
        give back yes
    end

    to normalize_media_type(value)
        if type_of(value) is not "text" then
            give back nothing
        end
        set wms_v to trim(value)
        if wms_v is "" then
            give back nothing
        end
        set wms_chunks to split_semicolons(wms_v)
        set wms_v to lowercase(trim(wms_chunks[0]))
        if wms_v is "" then
            give back nothing
        end
        set wms_slash to text.index_of(wms_v, "/")
        if wms_slash is nothing then
            give back nothing
        end
        set wms_kind to text.slice(wms_v, 0, wms_slash)
        set wms_start to wms_slash + 1
        set wms_rest to length(wms_v) - wms_start
        if wms_rest < 1 then
            give back nothing
        end
        set wms_subtype to text.slice(wms_v, wms_start, wms_rest)
        if starts_with(wms_subtype, "+") then
            give back nothing
        end
        if not is_media_token(wms_kind) then
            give back nothing
        end
        if not is_media_token(wms_subtype) then
            give back nothing
        end
        give back wms_kind + "/" + wms_subtype
    end

    to is_textual(media_type)
        if media_type is nothing then
            give back no
        end
        set wms_slash to text.index_of(media_type, "/")
        if wms_slash is nothing then
            give back no
        end
        set wms_kind to text.slice(media_type, 0, wms_slash)
        set wms_subtype to text.slice(media_type, wms_slash + 1, length(media_type) - wms_slash - 1)
        if wms_kind is "text" then
            give back yes
        end
        if media_type is "application/json" then
            give back yes
        end
        if media_type is "application/ld+json" then
            give back yes
        end
        if media_type is "application/xml" then
            give back yes
        end
        if media_type is "application/xhtml+xml" then
            give back yes
        end
        if media_type is "application/javascript" then
            give back yes
        end
        if media_type is "application/ecmascript" then
            give back yes
        end
        if media_type is "application/x-javascript" then
            give back yes
        end
        if media_type is "application/graphql" then
            give back yes
        end
        if media_type is "application/yaml" then
            give back yes
        end
        if media_type is "application/x-yaml" then
            give back yes
        end
        if media_type is "application/toml" then
            give back yes
        end
        if media_type is "application/sql" then
            give back yes
        end
        if media_type is "application/rtf" then
            give back yes
        end
        if media_type is "application/atom+xml" then
            give back yes
        end
        if media_type is "application/rss+xml" then
            give back yes
        end
        if media_type is "application/manifest+json" then
            give back yes
        end
        if media_type is "application/vnd.api+json" then
            give back yes
        end
        if media_type is "application/x-www-form-urlencoded" then
            give back yes
        end
        if media_type is "application/x-httpd-php" then
            give back yes
        end
        if media_type is "application/x-httpd-php-source" then
            give back yes
        end
        if media_type is "application/x-ndjson" then
            give back yes
        end
        if media_type is "application/x-sh" then
            give back yes
        end
        if media_type is "application/x-csh" then
            give back yes
        end
        if media_type is "application/x-perl" then
            give back yes
        end
        if media_type is "application/x-python" then
            give back yes
        end
        if media_type is "application/x-ruby" then
            give back yes
        end
        if media_type is "application/x-latex" then
            give back yes
        end
        if media_type is "application/x-tex" then
            give back yes
        end
        if media_type is "image/svg+xml" then
            give back yes
        end
        if ends_with(wms_subtype, "+json") then
            give back yes
        end
        if ends_with(wms_subtype, "+xml") then
            give back yes
        end
        if ends_with(wms_subtype, "+yaml") then
            give back yes
        end
        if ends_with(wms_subtype, "+toml") then
            give back yes
        end
        give back no
    end

    to mime_from_extension(value)
        set wms_ext to normalize_extension(value)
        if wms_ext is "" then
            give back nothing
        end
        give back media_for_extension(wms_ext)
    end

    to mime_from_path(value)
        set wms_ext to extension_from_path(value)
        if wms_ext is nothing then
            give back nothing
        end
        give back media_for_extension(wms_ext)
    end

    to extension_from_mime(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back nothing
        end
        for each wms_row in MEDIA_TYPES
            if wms_row.media_type is wms_media_type then
                give back wms_row.ext
            end
        end
        set wms_slash to text.index_of(wms_media_type, "/")
        set wms_subtype to text.slice(wms_media_type, wms_slash + 1, length(wms_media_type) - wms_slash - 1)
        if ends_with(wms_subtype, "+json") then
            give back "json"
        end
        if ends_with(wms_subtype, "+xml") then
            give back "xml"
        end
        if ends_with(wms_subtype, "+yaml") then
            give back "yaml"
        end
        if ends_with(wms_subtype, "+toml") then
            give back "toml"
        end
        give back nothing
    end

    to is_text_mime(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back no
        end
        give back is_textual(wms_media_type)
    end
end
