test "dump 1"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 1, mask: m})
            say "CASE 1 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 2"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 2, mask: m})
            say "CASE 2 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 3"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 3, mask: m})
            say "CASE 3 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 4"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 4, mask: m})
            say "CASE 4 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 5"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 5, mask: m})
            say "CASE 5 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 6"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 6, mask: m})
            say "CASE 6 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 7"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 7, mask: m})
            say "CASE 7 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 8"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 8, mask: m})
            say "CASE 8 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 9"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 9, mask: m})
            say "CASE 9 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
test "dump 10"
    import media_qr_encode to Q
    for each e in ["L", "M", "Q", "H"]
        for each m in [0, 1, 2, 3, 4, 5, 6, 7]
            set res to Q.qr_encode("HELLO", {ecc: e, version: 10, mask: m})
            say "CASE 10 " + e + " " + to_text(m)
            for each row in res.matrix
                set line to ""
                for each cell in row
                    set line to line + to_text(cell)
                end
                say line
            end
        end
    end
end
