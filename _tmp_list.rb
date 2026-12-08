import data_crc32_checksum to C
set n to 80000
set a to []
set i to 0
while i < n
    set a to push(a, i % 256)
    set i to i + 1
end
print C.crc32_ieee(a)
