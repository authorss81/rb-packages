test "from_rows builds a header-indexed table"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "active"], ["Ada", 36, yes], ["Bob", 40, no]], {source: "unit"})
    expect table.kind to be "data_csv_table.table"
    expect table.header to be ["name", "age", "active"]
    expect table.columns to be ["name", "age", "active"]
    expect table.headers to be table.header
    expect table.names to be table.header
    expect table.rows to be [["Ada", "36", "true"], ["Bob", "40", "false"]]
    expect table.data to be table.rows
    expect table.index.name to be 0
    expect table.index.age to be 1
    expect table.index.active to be 2
    expect C.headers(table) to be ["name", "age", "active"]
    expect C.columns(table) to be ["name", "age", "active"]
    expect C.column_names(table) to be ["name", "age", "active"]
    expect C.rows(table) to be table.rows
    expect C.row_count(table) to be 2
    expect C.column_count(table) to be 3
    expect C.has_column(table, "age") to be yes
    expect C.has_column(table, 2) to be yes
    expect C.has_column(table, 3) to be no
    expect C.has_column(table, "missing") to be no
    expect C.has_column(table, 0.5) to be no
    expect C.has_column(table, 1.5) to be no
    expect C.has_column(table, 1) to be yes
    expect table.options.source to be "unit"
    set selected to C.select_columns(table, ["name"])
    expect selected.options.source to be "unit"
    set filtered to C.filter_eq(table, "name", "Ada")
    expect filtered.options.source to be "unit"
    set contains_filtered to C.filter_contains(table, "name", "Ad")
    expect contains_filtered.options.source to be "unit"
    set changed to C.set_cell(table, 0, "age", 1)
    expect changed.options.source to be "unit"
end
test "from_rows handles empty tables, header-only tables, and generated headers"
    import data_csv_table to C
    set empty_table to C.from_rows([])
    expect empty_table.header to be []
    expect empty_table.rows to be []
    expect C.row_count(empty_table) to be 0
    expect C.column_count(empty_table) to be 0
    expect C.to_csv(empty_table) to be ""
    set header_only to C.from_rows([["a", "b"]])
    expect header_only.header to be ["a", "b"]
    expect header_only.rows to be []
    set generated to C.from_rows([["Ada", "36"], ["Bob", "40"]], {has_header: no})
    expect generated.header to be ["column_1", "column_2"]
    expect generated.rows to be [["Ada", "36"], ["Bob", "40"]]
    set explicit to C.from_rows([["Ada", "36"]], {has_header: no, header: ["name", "age"]})
    expect explicit.header to be ["name", "age"]
    expect explicit.rows to be [["Ada", "36"]]
    set overridden to C.from_rows([["ignored", "header"], ["Ada", "36"]], {header: ["name", "age"]})
    expect overridden.header to be ["name", "age"]
    expect overridden.rows to be [["ignored", "header"], ["Ada", "36"]]
end
test "from_rows validates rows, duplicate headers, widths, and ragged data"
    import data_csv_table to C
    set non_list_rejected to no
    try
        C.from_rows("not rows")
    catch problem
        set non_list_rejected to yes
    end
    expect non_list_rejected to be yes
    set bad_row_rejected to no
    try
        C.from_rows([["a"], "not a row"])
    catch problem
        set bad_row_rejected to yes
    end
    expect bad_row_rejected to be yes
    set duplicate_rejected to no
    try
        C.from_rows([["a", "a"], ["1", "2"]])
    catch problem
        set duplicate_rejected to yes
    end
    expect duplicate_rejected to be yes
    set duplicate_table to C.from_rows([["a", "a"], ["1", "2"]], {allow_duplicate_headers: yes})
    expect duplicate_table.header to be ["a", "a"]
    expect C.select_col(duplicate_table, "a") to be ["1"]
    expect keys(duplicate_table.index) to be ["a"]
    set width_rejected to no
    try
        C.from_rows([["a", "b"], ["1"]], {strict_width: yes})
    catch problem
        set width_rejected to yes
    end
    expect width_rejected to be yes
    set ragged to C.from_rows([["a", "b"], ["1"], ["2", "3", "4"]])
    expect C.select_col(ragged, "a") to be ["1", "2"]
    expect C.select_col(ragged, "b") to be ["", "3"]
end
test "parse_csv reads RFC 4180 fields, quotes, empty cells, and CRLF"
    import data_csv_table to C
    set source to "name,note,empty\r\nAda,\"hello, world\",\r\nBob,\"say \"\"hi\"\"\",\"\"\r\n"
    set table to C.parse_csv(source)
    expect table.header to be ["name", "note", "empty"]
    expect table.rows to be [["Ada", "hello, world", ""], ["Bob", "say \"hi\"", ""]]
    expect C.select_col(table, "note") to be ["hello, world", "say \"hi\""]
    expect C.to_csv(table) to be "name,note,empty\r\nAda,\"hello, world\",\r\nBob,\"say \"\"hi\"\"\",\r\n"
end
test "parse_csv handles BOM, LF, CR, trailing newlines, and blank lines"
    import data_csv_table to C
    set bom to "﻿"
    set source to bom + "a,b\r\n1,2\r\n\r\n3,4\n5,6\r7,8\n"
    set rows to C.parse_rows(source)
    expect rows to be [["a", "b"], ["1", "2"], [""], ["3", "4"], ["5", "6"], ["7", "8"]]
    set skipped to C.parse_rows(source, {skip_empty_lines: yes})
    expect skipped to be [["a", "b"], ["1", "2"], ["3", "4"], ["5", "6"], ["7", "8"]]
    expect C.parse_rows("") to be []
    expect C.parse_rows(bom) to be []
    expect C.parse_rows("\n") to be [[""]]
    expect C.parse_rows("\n", {skip_empty_lines: yes}) to be []
    expect C.parse_rows("a,b\n") to be [["a", "b"]]
    expect C.parse_rows("a,b\n\n") to be [["a", "b"], [""]]
    expect C.parse_rows("a,b\r") to be [["a", "b"]]
    expect C.parse_rows(",,") to be [["", "", ""]]
    expect C.parse_rows("a,b,") to be [["a", "b", ""]]
end
test "parse_csv keeps embedded newlines and delimiters inside quotes"
    import data_csv_table to C
    set source to "id,body\r\n1,\"first\r\nsecond\"\r\n2,\"a,b,c\"\r\n3,\"one\ntwo\"\r\n"
    set table to C.parse_csv(source)
    expect table.rows[0][1] to be "first\r\nsecond"
    expect table.rows[1][1] to be "a,b,c"
    expect table.rows[2][1] to be "one\ntwo"
    set again to C.parse_csv(C.to_csv(table))
    expect again.rows to be table.rows
    expect C.to_csv(again) to be C.to_csv(table)
end
test "parse_csv supports custom delimiters, quotes, escapes, comments, and trimming"
    import data_csv_table to C
    set table to C.parse_csv("name;note\nAda;'a;b'\nBob;'it''s fine'\n", {delimiter: ";", quote: "'"})
    expect table.header to be ["name", "note"]
    expect table.rows to be [["Ada", "a;b"], ["Bob", "it's fine"]]
    expect C.to_csv(table, {delimiter: ";", quote: "'", line_ending: "lf"}) to be "name;note\nAda;'a;b'\nBob;'it''s fine'\n"
    set escaped to C.parse_csv("a,b\n1,\"x\\\"y\"\n", {escape: "\\"})
    expect escaped.rows to be [["1", "x\"y"]]
    set commented to C.parse_csv("# generated\nname,value\n# ignored\nAda, 36 \n", {comment: "#", trim_fields: yes})
    expect commented.header to be ["name", "value"]
    expect commented.rows to be [["Ada", "36"]]
    set aliased to C.parse_csv("a|b\n1|2\n", {separator: "|", quote_char: "'"})
    expect aliased.header to be ["a", "b"]
    expect aliased.rows to be [["1", "2"]]
end
test "parse_csv rejects malformed input and invalid options"
    import data_csv_table to C
    set bad_sources to ["a,\"unterminated", "a,\"x\"y", "a,b\"c", "a,\"x\\"]
    set all_rejected to yes
    for each bad_source in bad_sources
        set rejected to no
        try
            if bad_source is "a,\"x\\" then
                C.parse_csv(bad_source, {escape: "\\"})
            else
                C.parse_csv(bad_source)
            end
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set non_text_rejected to no
    try
        C.parse_csv(42)
    catch problem
        set non_text_rejected to yes
    end
    expect non_text_rejected to be yes
    set bad_options to [{delimiter: ""}, {delimiter: "ab"}, {delimiter: "\n"}, {quote: "ab"}, {escape: "ab"}, {line_ending: "sideways"}, {header: "not a list"}, {comment: "#", delimiter: "#"}, {comment: "#", quote: "#"}, {comment: "#", escape: "#"}, {comment: "\n"}, {comment: "x\ny"}]
    set all_options_rejected to yes
    for each bad_option in bad_options
        set rejected to no
        try
            C.parse_csv("a,b\n1,2\n", bad_option)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_options_rejected to no
        end
    end
    expect all_options_rejected to be yes
    set non_record_rejected to no
    try
        C.parse_csv("a,b\n", "not options")
    catch problem
        set non_record_rejected to yes
    end
    expect non_record_rejected to be yes
    set filter_non_record_rejected to no
    try
        C.filter_eq(C.from_rows([["a"], ["1"]]), "a", "1", "not options")
    catch problem
        set filter_non_record_rejected to yes
    end
    expect filter_non_record_rejected to be yes
    set contains_non_record_rejected to no
    try
        C.filter_contains(C.from_rows([["a"], ["1"]]), "a", "1", "not options")
    catch problem
        set contains_non_record_rejected to yes
    end
    expect contains_non_record_rejected to be yes
end
test "select_col reads names, indexes, missing cells, and rejects bad columns"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob"], ["Cy", "40", "Paris"]])
    expect C.select_col(table, "name") to be ["Ada", "Bob", "Cy"]
    expect C.select_col(table, 1) to be ["36", "", "40"]
    expect C.column_values(table, "city") to be ["London", "", "Paris"]
    expect C.select_col(C.from_rows([["a"]]), "a") to be []
    set missing_rejected to no
    try
        C.select_col(table, "missing")
    catch problem
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
    set range_rejected to no
    try
        C.select_col(table, 9)
    catch problem
        set range_rejected to yes
    end
    expect range_rejected to be yes
    set negative_rejected to no
    try
        C.select_col(table, -1)
    catch problem
        set negative_rejected to yes
    end
    expect negative_rejected to be yes
    set fractional_rejected to no
    try
        C.select_col(table, 1.5)
    catch problem
        set fractional_rejected to yes
    end
    expect fractional_rejected to be yes
end
test "filter_eq matches exact text and preserves table shape"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob", "40", "Paris"], ["Ada", "36", "Paris"], ["Eve", "", "Paris"]])
    set paris to C.filter_eq(table, "city", "Paris")
    expect paris.header to be table.header
    expect paris.rows to be [["Bob", "40", "Paris"], ["Ada", "36", "Paris"], ["Eve", "", "Paris"]]
    expect C.filter_eq(table, "name", "Ada").rows to be [["Ada", "36", "London"], ["Ada", "36", "Paris"]]
    expect C.filter_eq(table, "name", nothing).rows to be []
    expect C.filter_eq(table, "age", "").rows to be [["Eve", "", "Paris"]]
    expect C.filter_eq(table, "name", "ada").rows to be []
    expect C.filter_eq(table, "name", "ada", {case_sensitive: no}).rows to be [["Ada", "36", "London"], ["Ada", "36", "Paris"]]
    expect C.filter_eq(table, "age", 36).rows to be [["Ada", "36", "London"], ["Ada", "36", "Paris"]]
    set missing_rejected to no
    try
        C.filter_eq(table, "missing", "x")
    catch problem
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
end
test "filter_contains supports substring matching and case folding"
    import data_csv_table to C
    set table to C.from_rows([["name", "city"], ["Ada", "London"], ["Bob", "Paris"], ["Ada", "Londonderry"]])
    expect C.filter_contains(table, "city", "London").rows to be [["Ada", "London"], ["Ada", "Londonderry"]]
    expect C.filter_contains(table, "city", "LONDON", {case_sensitive: no}).rows to be [["Ada", "London"], ["Ada", "Londonderry"]]
    expect C.filter_contains(table, "city", "Berlin").rows to be []
end
test "group_count counts first-seen groups and handles empty values"
    import data_csv_table to C
    set table to C.from_rows([["name", "city"], ["Ada", "London"], ["Bob", "Paris"], ["Ada", "Paris"], ["Eve", ""], ["Cy", ""]])
    set counts to C.group_count(table, "name")
    expect counts to be {Ada: 2, Bob: 1, Eve: 1, Cy: 1}
    expect keys(counts) to be ["Ada", "Bob", "Eve", "Cy"]
    set city_counts to C.group_count(table, "city")
    expect keys(city_counts) to be ["London", "Paris", ""]
    expect collections.field(city_counts, "London") to be 1
    expect collections.field(city_counts, "Paris") to be 2
    expect collections.field(city_counts, "") to be 2
    expect C.group_count(C.from_rows([["a"]]), "a") to be {}
    expect length(keys(C.group_count(C.from_rows([["a"]]), "a"))) to be 0
    expect C.group_counts(table, "city") to be [{value: "London", count: 1}, {value: "Paris", count: 2}, {value: "", count: 2}]
    expect C.value_counts(table, "city") to be C.group_counts(table, "city")
    set missing_rejected to no
    try
        C.group_count(table, "missing")
    catch problem
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
end
test "to_csv quotes special fields and round-trips unicode data"
    import data_csv_table to C
    set table to C.from_rows([["name", "note"], ["Ada", "a,b"], ["Bob", "say \"hi\""], ["Cy", "line1\r\nline2"], ["Dee", " padded "], ["Eve", "tab\there"], ["Fay", "café 😀"]])
    set rendered to C.to_csv(table)
    expect rendered to be "name,note\r\nAda,\"a,b\"\r\nBob,\"say \"\"hi\"\"\"\r\nCy,\"line1\r\nline2\"\r\nDee,\" padded \"\r\nEve,tab\there\r\nFay,café 😀\r\n"
    set again to C.parse_csv(rendered)
    expect again.header to be table.header
    expect again.rows to be table.rows
    expect C.to_csv(again) to be rendered
end
test "to_csv honors line endings, trailing newlines, headers, delimiters, and quoting options"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"], ["3", "4"]])
    expect C.to_csv(table, {line_ending: "lf"}) to be "a,b\n1,2\n3,4\n"
    expect C.to_csv(table, {line_ending: "\n", trailing_newline: no}) to be "a,b\n1,2\n3,4"
    expect C.to_csv(table, {line_ending: "cr"}) to be "a,b\r1,2\r3,4\r"
    expect C.to_csv(table, {include_header: no}) to be "1,2\r\n3,4\r\n"
    expect C.to_csv(table, {delimiter: "\t", line_ending: "lf"}) to be "a\tb\n1\t2\n3\t4\n"
    expect C.to_csv(table, {quote_all: yes, line_ending: "lf"}) to be "\"a\",\"b\"\n\"1\",\"2\"\n\"3\",\"4\"\n"
    expect C.to_csv([["x", "y"], ["1", "2"]], {line_ending: "lf"}) to be "x,y\n1,2\n"
    expect C.stringify(table, {line_ending: "lf"}) to be C.to_csv(table, {line_ending: "lf"})
    expect C.serialize(table, {line_ending: "lf"}) to be C.to_csv(table, {line_ending: "lf"})
    expect C.format_csv(table, {line_ending: "lf"}) to be C.to_csv(table, {line_ending: "lf"})
end
test "to_csv rejects fields that require quoting when quoting is disabled"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["x,y", "z"]])
    set rejected to no
    try
        C.to_csv(table, {quote: nothing})
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
    set newline_rejected to no
    try
        C.to_csv(C.from_rows([["a"], ["x\ny"]]), {quote: ""})
    catch problem
        set newline_rejected to yes
    end
    expect newline_rejected to be yes
end
test "get_cell, set_cell, add_row, and add_column are immutable"
    import data_csv_table to C
    set base to C.from_rows([["name", "age"], ["Ada", "36"], ["Bob", "40"]])
    expect C.get_cell(base, 0, "name") to be "Ada"
    expect C.get_cell(base, 1, 1) to be "40"
    set changed to C.set_cell(base, 0, "age", 37)
    expect C.get_cell(changed, 0, "age") to be "37"
    expect C.get_cell(base, 0, "age") to be "36"
    set padded to C.set_cell(C.from_rows([["a", "b", "c"], ["1"]]), 0, 2, "3")
    expect padded.rows to be [["1", "", "3"]]
    set appended to C.add_row(base, ["Cy", 42])
    expect C.row_count(appended) to be 3
    expect appended.rows[2] to be ["Cy", "42"]
    expect C.row_count(base) to be 2
    set wider to C.add_column(base, "city", ["London"], "Unknown")
    expect wider.header to be ["name", "age", "city"]
    expect wider.rows to be [["Ada", "36", "London"], ["Bob", "40", "Unknown"]]
    set out_of_range_rejected to no
    try
        C.get_cell(base, 9, "name")
    catch problem
        set out_of_range_rejected to yes
    end
    expect out_of_range_rejected to be yes
    set duplicate_column_rejected to no
    try
        C.add_column(base, "name", ["x", "y"], "")
    catch problem
        set duplicate_column_rejected to yes
    end
    expect duplicate_column_rejected to be yes
    set duplicate_base to C.from_rows([["a"], ["1"]], {allow_duplicate_headers: yes})
    set duplicate_added to C.add_column(duplicate_base, "a", ["2"], "")
    expect duplicate_added.header to be ["a", "a"]
    expect duplicate_added.index.a to be 0
    expect C.select_col(duplicate_added, "a") to be ["1"]
    set extra_values_rejected to no
    try
        C.add_column(C.from_rows([["a"], ["1"]]), "b", [1, 2, 3], "")
    catch problem
        set extra_values_rejected to yes
    end
    expect extra_values_rejected to be yes
end
test "to_records and from_records round-trip record-shaped data"
    import data_csv_table to C
    set table to C.from_rows([["name", "age"], ["Ada", "36"], ["Bob", "40"]])
    set records to C.to_records(table)
    expect records[0].name to be "Ada"
    expect records[0].age to be "36"
    expect records[1].name to be "Bob"
    set rebuilt to C.from_records(records)
    expect rebuilt.header to be ["name", "age"]
    expect rebuilt.rows to be table.rows
    set sparse to C.from_records([{name: "Ada"}, {name: "Bob", age: 40}])
    expect sparse.header to be ["name", "age"]
    expect sparse.rows to be [["Ada", ""], ["Bob", "40"]]
    set empty_records to C.from_records([])
    expect empty_records.header to be []
    expect empty_records.rows to be []
    set empty_headered to C.from_records([], {header: ["a", "b"]})
    expect empty_headered.header to be ["a", "b"]
    expect empty_headered.rows to be []
    expect C.to_csv(empty_headered, {line_ending: "lf"}) to be "a,b\n"
    set duplicate_rejected to no
    try
        C.to_records(C.from_rows([["a", "a"], ["1", "2"]], {allow_duplicate_headers: yes}))
    catch problem
        set duplicate_rejected to yes
    end
    expect duplicate_rejected to be yes
    set from_duplicate_rejected to no
    try
        C.from_records([{a: "1", b: "2"}], {header: ["a", "a"]})
    catch problem
        set from_duplicate_rejected to yes
    end
    expect from_duplicate_rejected to be yes
    set from_duplicate_allowed to C.from_records([{a: "1", b: "2"}], {header: ["a", "a"], allow_duplicate_headers: yes})
    expect from_duplicate_allowed.header to be ["a", "a"]
    expect from_duplicate_allowed.index.a to be 0
    expect from_duplicate_allowed.rows to be [["1", "1"]]
end
test "select_columns keeps requested order and rejects unknown columns"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob", "40", "Paris"]])
    set subset to C.select_columns(table, ["city", "name"])
    expect subset.header to be ["city", "name"]
    expect subset.rows to be [["London", "Ada"], ["Paris", "Bob"]]
    set rejected to no
    try
        C.select_columns(table, ["name", "missing"])
    catch problem
        set rejected to yes
    end
    expect rejected to be yes
end
test "helpers tolerate raw row lists where a table is expected"
    import data_csv_table to C
    set raw to [["name", "age"], ["Ada", "36"], ["Bob", "40"]]
    expect C.headers(raw) to be ["name", "age"]
    expect C.rows(raw) to be [["Ada", "36"], ["Bob", "40"]]
    expect C.select_col(raw, "name") to be ["Ada", "Bob"]
    expect C.filter_eq(raw, "age", "40").rows to be [["Bob", "40"]]
    set raw_counts to C.group_count(raw, "age")
    expect keys(raw_counts) to be ["36", "40"]
    expect collections.field(raw_counts, "36") to be 1
    expect collections.field(raw_counts, "40") to be 1
    set reject to no
    try
        C.row_count("not a table")
    catch problem
        set reject to yes
    end
    expect reject to be yes
end
test "parse_csv produces tables ready for filtering and grouping"
    import data_csv_table to C
    set source to "region,product,units\r\nNorth,Widget,10\r\nSouth,Widget,5\r\nNorth,Gadget,7\r\nSouth,Widget,3\r\nEast,Gadget,1\r\n"
    set table to C.parse_csv(source)
    expect C.group_count(table, "region") to be {North: 2, South: 2, East: 1}
    expect C.group_count(table, "product") to be {Widget: 3, Gadget: 2}
    expect C.select_col(C.filter_eq(table, "product", "Widget"), "units") to be ["10", "5", "3"]
    expect C.to_csv(C.filter_eq(table, "region", "North"), {line_ending: "lf"}) to be "region,product,units\nNorth,Widget,10\nNorth,Gadget,7\n"
end
test "parse_csv handles malformed-looking but valid quoted content"
    import data_csv_table to C
    set source to "a,b,c\r\n\"\"\"quoted\"\"\",\",\",\"line\r\nbreak\"\r\n,\" \",\"\t\"\r\n"
    set rows to C.parse_rows(source)
    expect rows[0] to be ["a", "b", "c"]
    expect rows[1] to be ["\"quoted\"", ",", "line\r\nbreak"]
    expect rows[2] to be ["", " ", "\t"]
    set table to C.from_rows(rows)
    expect C.to_csv(table) to be source
end
test "parser and writer handle large deterministic tables"
    import data_csv_table to C
    set source_lines to ["id,group,note,value"]
    set group_names to ["alpha", "beta", "gamma", "delta"]
    set index to 0
    while index < 400
        set group to group_names[index % 4]
        set note to "row " + to_text(index)
        if index % 37 is 0 then
            set note to note + ", \"quoted\""
        end
        if index % 53 is 0 then
            set note to note + "\r\ncontinued"
        end
        set source_lines to push(source_lines, to_text(index) + "," + group + ",\"" + text.replace(note, "\"", "\"\"") + "\"," + to_text(index * 7))
        set index to index + 1
    end
    set source to text.join(source_lines, "\r\n") + "\r\n"
    set table to C.parse_csv(source)
    expect C.row_count(table) to be 400
    expect C.column_count(table) to be 4
    expect length(C.select_col(table, "id")) to be 400
    expect C.group_count(table, "group") to be {alpha: 100, beta: 100, gamma: 100, delta: 100}
    expect C.select_col(table, "id")[0] to be "0"
    expect C.select_col(table, "id")[399] to be "399"
    set rendered to C.to_csv(table)
    set again to C.parse_csv(rendered)
    expect again.rows to be table.rows
    expect C.to_csv(again) to be rendered
end
test "parser handles a very large quoted field without truncation"
    import data_csv_table to C
    set pieces to []
    set index to 0
    while index < 5000
        set pieces to push(pieces, "x")
        set index to index + 1
    end
    set big to text.join(pieces, "")
    set table to C.parse_csv("id,payload\r\n1,\"" + big + "\"\r\n")
    expect length(table.rows[0][1]) to be 5000
    expect table.rows[0][1] to be big
    expect C.to_csv(table, {line_ending: "lf"}) to be "id,payload\n1," + big + "\n"
end
test "parse_csv handles comment-only input, comments at EOF, and disabled quoting"
    import data_csv_table to C
    expect C.parse_rows("# one\n# two\n", {comment: "#"}) to be []
    expect C.parse_rows("# one", {comment: "#"}) to be []
    expect C.parse_rows("a,b\n# ignored\n1,2\n", {comment: "#"}) to be [["a", "b"], ["1", "2"]]
    set literal to C.parse_csv("a,b\n\"x\",y\n", {quote: nothing})
    expect literal.rows to be [["\"x\"", "y"]]
    expect C.to_csv(literal, {quote: nothing, line_ending: "lf"}) to be "a,b\n\"x\",y\n"
end
test "comment-like and BOM-like fields are quoted and round-trip"
    import data_csv_table to C
    set opts to {comment: "#", line_ending: "lf"}
    set table to C.from_rows([["#id", "note"], ["#tag", "x"], ["id", "#other"]])
    set rendered to C.to_csv(table, opts)
    set again to C.parse_csv(rendered, opts)
    expect again.header to be ["#id", "note"]
    expect again.rows to be [["#tag", "x"], ["id", "#other"]]
    expect C.to_csv(again, opts) to be rendered
    set bom to "﻿"
    set bom_table to C.from_rows([["id", "note"], [bom + "keep", "x"]])
    set bom_rendered to C.to_csv(bom_table, {line_ending: "lf"})
    set bom_again to C.parse_csv(bom_rendered)
    expect bom_again.rows to be [[bom + "keep", "x"]]
    expect C.to_csv(bom_again, {line_ending: "lf"}) to be bom_rendered
end
test "parse_csv supports lenient recovery and optional space after a closing quote"
    import data_csv_table to C
    set lenient to C.parse_csv("a,b\"c\n", {strict: no})
    expect lenient.header to be ["a", "b\"c"]
    set spaced to C.parse_csv("a,b\n\"x\" ,y\n", {allow_space_after_quote: yes})
    expect spaced.rows to be [["x", "y"]]
    set strict_rejected to no
    try
        C.parse_csv("a,b\n\"x\" ,y\n")
    catch problem
        set strict_rejected to yes
    end
    expect strict_rejected to be yes
end
test "escaped quoted fields round-trip through the writer"
    import data_csv_table to C
    set table to C.from_rows([["id", "note"], ["1", "x\"y\\z"]])
    set rendered to C.to_csv(table, {escape: "\\", line_ending: "lf"})
    expect rendered to be "id,note\n1,\"x\\\"y\\\\z\"\n"
    set again to C.parse_csv(rendered, {escape: "\\"})
    expect again.rows to be table.rows
end
test "from_records honors explicit header order and from_rows uses the widest row"
    import data_csv_table to C
    set table to C.from_records([{name: "Ada", age: 36, city: "London"}], {header: ["city", "name"]})
    expect table.header to be ["city", "name"]
    expect table.rows to be [["London", "Ada"]]
    set generated to C.from_rows([["Ada"], ["Bob", "40", "Paris"]], {has_header: no})
    expect generated.header to be ["column_1", "column_2", "column_3"]
    expect generated.rows to be [["Ada"], ["Bob", "40", "Paris"]]
end
test "header-only and empty tables serialize consistently"
    import data_csv_table to C
    set header_only to C.from_rows([["a", "b"]])
    expect C.to_csv(header_only, {line_ending: "lf"}) to be "a,b\n"
    expect C.to_csv(header_only, {include_header: no}) to be ""
    set empty_table to C.from_rows([])
    expect C.to_csv(empty_table, {line_ending: "lf", include_header: yes}) to be ""
end
test "immutable mutations reject invalid tables, indexes, and widths"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]], {strict_width: yes})
    set width_rejected to no
    try
        C.add_row(table, ["3"])
    catch problem
        set width_rejected to yes
    end
    expect width_rejected to be yes
    set non_table_rejected to no
    try
        C.set_cell([["a"], ["1"]], 0, "a", "x")
    catch problem
        set non_table_rejected to yes
    end
    expect non_table_rejected to be yes
    set fractional_rejected to no
    try
        C.get_cell(table, 0.5, "a")
    catch problem
        set fractional_rejected to yes
    end
    expect fractional_rejected to be yes
    set negative_rejected to no
    try
        C.get_cell(table, -1, "a")
    catch problem
        set negative_rejected to yes
    end
    expect negative_rejected to be yes
end
test "duplicate headers and ragged selections use the first matching column"
    import data_csv_table to C
    set table to C.from_rows([["a", "b", "a"], ["1", "2", "3"]], {allow_duplicate_headers: yes})
    expect C.select_col(table, "a") to be ["1"]
    expect C.filter_eq(table, "a", "1").rows to be [["1", "2", "3"]]
    set duplicate_counts to C.group_count(table, "a")
    expect keys(duplicate_counts) to be ["1"]
    expect collections.field(duplicate_counts, "1") to be 1
    expect C.select_col(table, 2) to be ["3"]
    expect C.select_columns(table, ["a", "b"]).rows to be [["1", "2"]]
end
test "add_column pads short ragged rows and preserves wide-row extras"
    import data_csv_table to C
    set short_table to C.from_rows([["a", "b", "c"], ["1"]])
    set short_added to C.add_column(short_table, "d", ["x"], "F")
    expect short_added.header to be ["a", "b", "c", "d"]
    expect short_added.rows to be [["1", "", "", "x"]]
    expect C.select_col(short_added, "d") to be ["x"]
    expect C.select_col(short_added, "b") to be [""]
    set wide_table to C.from_rows([["a", "b"], ["1", "2", "extra"]])
    set wide_added to C.add_column(wide_table, "c", ["x"], "F")
    expect wide_added.header to be ["a", "b", "c"]
    expect wide_added.rows to be [["1", "2", "x", "extra"]]
    expect C.select_col(wide_added, "c") to be ["x"]
    expect C.select_col(wide_added, "b") to be ["2"]
end
test "add_column uses supplied values and the fill for remaining rows"
    import data_csv_table to C
    set table to C.from_rows([["a"], ["1"], ["2"], ["3"]])
    set added to C.add_column(table, "b", ["x"], "fallback")
    expect added.rows to be [["1", "x"], ["2", "fallback"], ["3", "fallback"]]
    set blank_fill to C.add_column(table, "b", [], nothing)
    expect blank_fill.rows to be [["1", ""], ["2", ""], ["3", ""]]
    set ragged to C.from_rows([["a", "b"], ["1"], ["2", "3", "extra"]])
    set mixed to C.add_column(ragged, "c", ["x"], "F")
    expect mixed.header to be ["a", "b", "c"]
    expect mixed.rows to be [["1", "", "x"], ["2", "3", "F", "extra"]]
    expect C.select_col(mixed, "c") to be ["x", "F"]
end
test "to_csv normalizes documented option aliases on existing tables"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]])
    expect C.to_csv(table, {separator: "|", newline: "lf"}) to be "a|b\n1|2\n"
    expect C.to_csv(table, {quote_char: "'", quote_all: yes, newline: "lf"}) to be "'a','b'\n'1','2'\n"
    set escaped to C.from_rows([["a", "b"], ["x\"y", "z"]])
    expect C.to_csv(escaped, {escape_char: "\\", newline: "lf"}) to be "a,b\n\"x\\\"y\",z\n"
    set comment_table to C.from_rows([["#id", "note"], ["#tag", "x"], ["id", "#other"]])
    set opts to {comment_prefix: "#", line_ending: "lf"}
    set rendered to C.to_csv(comment_table, opts)
    set again to C.parse_csv(rendered, opts)
    expect again.header to be ["#id", "note"]
    expect again.rows to be [["#tag", "x"], ["id", "#other"]]
    expect C.stringify(comment_table, opts) to be C.to_csv(comment_table, opts)
    expect C.serialize(comment_table, opts) to be C.to_csv(comment_table, opts)
    expect C.format_csv(comment_table, opts) to be C.to_csv(comment_table, opts)
    expect C.to_csv(table, {trim: yes, newline: "lf"}) to be "a,b\n1,2\n"
    expect C.to_csv(table, {newline: "lf", line_ending: "cr"}) to be "a,b\r1,2\r"
    expect C.to_csv(table, {separator: "|", delimiter: ";", newline: "lf"}) to be "a;b\n1;2\n"
end
test "to_csv rejects invalid alias option overrides"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]])
    set bad_options to [{separator: ""}, {separator: "ab"}, {quote_char: "ab"}, {escape_char: "ab"}, {comment_prefix: "\n"}, {newline: "sideways"}]
    set all_rejected to yes
    for each bad_option in bad_options
        set rejected to no
        try
            C.to_csv(table, bad_option)
        catch problem
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "to_csv and its aliases reject non-record options"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]])
    set raw to [["a", "b"], ["1", "2"]]
    set table_rejected to no
    try
        C.to_csv(table, "not options")
    catch problem
        set table_rejected to yes
    end
    expect table_rejected to be yes
    set raw_rejected to no
    try
        C.to_csv(raw, 42)
    catch problem
        set raw_rejected to yes
    end
    expect raw_rejected to be yes
    set stringify_rejected to no
    try
        C.stringify(table, "not options")
    catch problem
        set stringify_rejected to yes
    end
    expect stringify_rejected to be yes
    set serialize_rejected to no
    try
        C.serialize(raw, [1, 2])
    catch problem
        set serialize_rejected to yes
    end
    expect serialize_rejected to be yes
    set format_rejected to no
    try
        C.format_csv(table, 42)
    catch problem
        set format_rejected to yes
    end
    expect format_rejected to be yes
end
