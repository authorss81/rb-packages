test "parse_ip parses ordinary dotted-decimal addresses"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("192.168.1.10") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("0.0.0.0") to be [0, 0, 0, 0]
    expect net_ipv4_cidr.parse_ip("255.255.255.255") to be [255, 255, 255, 255]
    expect net_ipv4_cidr.parse_ip("8.8.4.4") to be [8, 8, 4, 4]
    expect net_ipv4_cidr.parse_ip("1.22.100.255") to be [1, 22, 100, 255]
end

test "parse_ip trims whitespace and accepts cidr suffixes"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip(" 127.0.0.1 ") to be [127, 0, 0, 1]
    expect net_ipv4_cidr.parse_ip("10.20.30.40/12") to be [10, 20, 30, 40]
    expect net_ipv4_cidr.parse_ip("192.168.1.10/255.255.255.0") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("203.0.113.7/32") to be [203, 0, 113, 7]
end

test "parse_ip accepts octet lists and unsigned integers"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip([10, 0, 0, 1]) to be [10, 0, 0, 1]
    expect net_ipv4_cidr.parse_ip(3232235786) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip(0) to be [0, 0, 0, 0]
    expect net_ipv4_cidr.parse_ip(4294967295) to be [255, 255, 255, 255]
end

test "parse_ip rejects malformed addresses"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("") to be nothing
    expect net_ipv4_cidr.parse_ip("   ") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4.5") to be nothing
    expect net_ipv4_cidr.parse_ip("1..2.3") to be nothing
    expect net_ipv4_cidr.parse_ip(".1.2.3") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.") to be nothing
    expect net_ipv4_cidr.parse_ip("256.1.1.1") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.256") to be nothing
    expect net_ipv4_cidr.parse_ip("-1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.a") to be nothing
    expect net_ipv4_cidr.parse_ip("01.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.04") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4\n") to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip("1.2\t.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("::1") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/33") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4//24") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/abc") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/024") to be nothing
end

test "parse_ip rejects invalid non-text values"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip(nothing) to be nothing
    expect net_ipv4_cidr.parse_ip(1.5) to be nothing
    expect net_ipv4_cidr.parse_ip(-1) to be nothing
    expect net_ipv4_cidr.parse_ip(4294967296) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3]) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3, 4, 5]) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3, 256]) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3, "4"]) to be nothing
    expect net_ipv4_cidr.parse_ip([1.5, 2, 3, 4]) to be nothing
end

test "parse_ip accepts cidr records and record forms"
    import net_ipv4_cidr
    set block to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
    expect net_ipv4_cidr.parse_ip(block) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({ip: [1, 2, 3, 4]}) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip({ip: "10.20.30.40/12"}) to be [10, 20, 30, 40]
    expect net_ipv4_cidr.parse_ip({octets: [5, 6, 7, 8]}) to be [5, 6, 7, 8]
    expect net_ipv4_cidr.parse_ip({address: "10.0.0.1"}) to be [10, 0, 0, 1]
    expect net_ipv4_cidr.parse_ip({network: "172.16.5.4/12"}) to be [172, 16, 5, 4]
    expect net_ipv4_cidr.parse_ip({network_u32: 167772161}) to be nothing
    expect net_ipv4_cidr.parse_ip({dir: "x"}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "bad"}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: [1, 2, 3]}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "10.0.0.1/33"}) to be nothing
end

test "parse_ip validates an optional prefix without changing the address"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", "24") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 0) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 32) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 33) to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10", -1) to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10", "024") to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10", "x") to be nothing
end

test "parse_cidr builds a complete record for a host block"
    import net_ipv4_cidr
    set block to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
    expect block.ip to be [192, 168, 1, 10]
    expect block.octets to be [192, 168, 1, 10]
    expect block.address to be "192.168.1.10"
    expect block.prefix to be 24
    expect block.prefix_len to be 24
    expect block.network to be "192.168.1.0"
    expect block.network_addr to be "192.168.1.0"
    expect block.network_octets to be [192, 168, 1, 0]
    expect block.network_u32 to be 3232235776
    expect block.broadcast to be "192.168.1.255"
    expect block.broadcast_addr to be "192.168.1.255"
    expect block.broadcast_octets to be [192, 168, 1, 255]
    expect block.broadcast_u32 to be 3232236031
    expect block.mask to be "255.255.255.0"
    expect block.netmask to be "255.255.255.0"
    expect block.mask_u32 to be 4294967040
    expect block.host_mask to be "0.0.0.255"
    expect block.host_mask_u32 to be 255
    expect block.size to be 256
    expect block.num_addresses to be 256
    expect block.canonical to be no
    expect block.cidr to be "192.168.1.0/24"
end

test "parse_cidr handles zero, slash-31, slash-32, and non-canonical hosts"
    import net_ipv4_cidr
    set all to net_ipv4_cidr.parse_cidr("0.0.0.0/0")
    expect all.network to be "0.0.0.0"
    expect all.broadcast to be "255.255.255.255"
    expect all.mask to be "0.0.0.0"
    expect all.host_mask to be "255.255.255.255"
    expect all.size to be 4294967296
    set pair to net_ipv4_cidr.parse_cidr("203.0.113.6/31")
    expect pair.network to be "203.0.113.6"
    expect pair.broadcast to be "203.0.113.7"
    expect pair.size to be 2
    set single to net_ipv4_cidr.parse_cidr("203.0.113.7/32")
    expect single.network to be "203.0.113.7"
    expect single.broadcast to be "203.0.113.7"
    expect single.size to be 1
    expect single.canonical to be yes
    set quad to net_ipv4_cidr.parse_cidr("192.0.2.5/30")
    expect quad.network to be "192.0.2.4"
    expect quad.broadcast to be "192.0.2.7"
    expect quad.size to be 4
    expect quad.canonical to be no
end

test "parse_cidr accepts bare addresses, optional prefixes, and alternate forms"
    import net_ipv4_cidr
    set bare to net_ipv4_cidr.parse_cidr("198.51.100.9")
    expect bare.prefix to be 32
    expect bare.network to be "198.51.100.9"
    set separate to net_ipv4_cidr.parse_cidr("192.168.1.77", 24)
    expect separate.prefix to be 24
    expect separate.network to be "192.168.1.0"
    set spaced to net_ipv4_cidr.parse_cidr(" 192.168.0.0 / 24 ")
    expect spaced.prefix to be 24
    expect spaced.network to be "192.168.0.0"
    set netmasked to net_ipv4_cidr.parse_cidr("192.168.1.10/255.255.255.0")
    expect netmasked.prefix to be 24
    expect netmasked.network to be "192.168.1.0"
    set hostmasked to net_ipv4_cidr.parse_cidr("192.168.1.10/0.0.0.255")
    expect hostmasked.prefix to be 24
    expect hostmasked.network to be "192.168.1.0"
    set wide_hostmask to net_ipv4_cidr.parse_cidr("192.168.1.10/0.0.1.255")
    expect wide_hostmask.prefix to be 23
    expect wide_hostmask.network to be "192.168.0.0"
    set full_mask to net_ipv4_cidr.parse_cidr("192.168.1.10/255.255.255.255")
    expect full_mask.prefix to be 32
    set zero_mask to net_ipv4_cidr.parse_cidr("192.168.1.10/0.0.0.0")
    expect zero_mask.prefix to be 0
end

test "parse_cidr accepts records, lists, and integers"
    import net_ipv4_cidr
    set original to net_ipv4_cidr.parse_cidr("10.20.30.40/12")
    set rebuilt to net_ipv4_cidr.parse_cidr(original)
    expect rebuilt.network to be "10.16.0.0"
    expect rebuilt.broadcast to be "10.31.255.255"
    set list_form to net_ipv4_cidr.parse_cidr([[10, 0, 0, 0], 8])
    expect list_form.prefix to be 8
    expect list_form.network to be "10.0.0.0"
    set octets_only to net_ipv4_cidr.parse_cidr([192, 0, 2, 1])
    expect octets_only.prefix to be 32
    set integer_form to net_ipv4_cidr.parse_cidr(3232235786)
    expect integer_form.prefix to be 32
    expect integer_form.address to be "192.168.1.10"
    set embedded_cidr to net_ipv4_cidr.parse_cidr({ip: "10.20.30.40/12"})
    expect embedded_cidr.prefix to be 12
    expect embedded_cidr.network to be "10.16.0.0"
    set record_octets to net_ipv4_cidr.parse_cidr({octets: [192, 0, 2, 5]})
    expect record_octets.prefix to be 32
    set explicit_record to net_ipv4_cidr.parse_cidr({ip: "192.168.1.10", prefix: 24})
    expect explicit_record.network to be "192.168.1.0"
end

test "parse_cidr rejects malformed prefixes and addresses"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_cidr("") to be nothing
    expect net_ipv4_cidr.parse_cidr("   ") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/") to be nothing
    expect net_ipv4_cidr.parse_cidr("/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/33") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/-1") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/+24") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/024") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/00") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/24/25") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/abc") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/255.255.255.1") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/255.255.0.255") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/0.0.2.255") to be nothing
    expect net_ipv4_cidr.parse_cidr("999.1.1.1/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("::1/128") to be nothing
    expect net_ipv4_cidr.parse_cidr("2001:db8::/32") to be nothing
    expect net_ipv4_cidr.parse_cidr(nothing) to be nothing
    expect net_ipv4_cidr.parse_cidr(1.5) to be nothing
    expect net_ipv4_cidr.parse_cidr(-1) to be nothing
    expect net_ipv4_cidr.parse_cidr(4294967296) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3]) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3, 4, 5]) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3, 256]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], 33]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], "x"]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], 8, 9]) to be nothing
end

test "parse_cidr rejects invalid explicit prefixes"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", 33) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", -1) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", 1.5) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", "024") to be nothing
    expect net_ipv4_cidr.parse_cidr("not-an-address", 24) to be nothing
end

test "network_addr and broadcast_addr compute block boundaries"
    import net_ipv4_cidr
    expect net_ipv4_cidr.network_addr("192.168.1.10/24") to be "192.168.1.0"
    expect net_ipv4_cidr.broadcast_addr("192.168.1.10/24") to be "192.168.1.255"
    expect net_ipv4_cidr.network_addr("10.20.30.40/12") to be "10.16.0.0"
    expect net_ipv4_cidr.broadcast_addr("10.20.30.40/12") to be "10.31.255.255"
    expect net_ipv4_cidr.network_addr("172.16.5.4/12") to be "172.16.0.0"
    expect net_ipv4_cidr.broadcast_addr("172.16.5.4/12") to be "172.31.255.255"
    expect net_ipv4_cidr.network_addr("192.0.2.5/30") to be "192.0.2.4"
    expect net_ipv4_cidr.broadcast_addr("192.0.2.5/30") to be "192.0.2.7"
    expect net_ipv4_cidr.network_addr("198.51.100.9/31") to be "198.51.100.8"
    expect net_ipv4_cidr.broadcast_addr("198.51.100.9/31") to be "198.51.100.9"
    expect net_ipv4_cidr.network_addr("203.0.113.7/32") to be "203.0.113.7"
    expect net_ipv4_cidr.broadcast_addr("203.0.113.7/32") to be "203.0.113.7"
    expect net_ipv4_cidr.network_addr("0.0.0.0/0") to be "0.0.0.0"
    expect net_ipv4_cidr.broadcast_addr("0.0.0.0/0") to be "255.255.255.255"
end

test "network_addr and broadcast_addr accept records and optional prefixes"
    import net_ipv4_cidr
    set block to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
    expect net_ipv4_cidr.network_addr(block) to be "192.168.1.0"
    expect net_ipv4_cidr.broadcast_addr(block) to be "192.168.1.255"
    expect net_ipv4_cidr.network_addr("192.168.1.77", 24) to be "192.168.1.0"
    expect net_ipv4_cidr.broadcast_addr("192.168.1.77", 24) to be "192.168.1.255"
    expect net_ipv4_cidr.network_addr([10, 1, 2, 3], 8) to be "10.0.0.0"
    expect net_ipv4_cidr.broadcast_addr(3232235786, 24) to be "192.168.1.255"
end

test "network_addr and broadcast_addr reject invalid input"
    import net_ipv4_cidr
    expect net_ipv4_cidr.network_addr(nothing) to be nothing
    expect net_ipv4_cidr.broadcast_addr(nothing) to be nothing
    expect net_ipv4_cidr.network_addr("not-an-address") to be nothing
    expect net_ipv4_cidr.broadcast_addr("not-an-address") to be nothing
    expect net_ipv4_cidr.network_addr("1.2.3.4", 33) to be nothing
    expect net_ipv4_cidr.broadcast_addr("1.2.3.4", -1) to be nothing
    expect net_ipv4_cidr.network_addr("1.2.3.4/24/25") to be nothing
    expect net_ipv4_cidr.broadcast_addr("1.2.3.4/255.0.255.0") to be nothing
end

test "integer and octet boundary helpers agree with text helpers"
    import net_ipv4_cidr
    expect net_ipv4_cidr.network_addr_u32("192.168.1.10/24") to be 3232235776
    expect net_ipv4_cidr.broadcast_addr_u32("192.168.1.10/24") to be 3232236031
    expect net_ipv4_cidr.network_addr_octets("192.168.1.10/24") to be [192, 168, 1, 0]
    expect net_ipv4_cidr.broadcast_addr_octets("192.168.1.10/24") to be [192, 168, 1, 255]
    expect net_ipv4_cidr.network_addr_u32("10.20.30.40/12") to be 168820736
    expect net_ipv4_cidr.broadcast_addr_u32("10.20.30.40/12") to be 169869311
    expect net_ipv4_cidr.network_addr_octets("10.20.30.40/12") to be [10, 16, 0, 0]
    expect net_ipv4_cidr.broadcast_addr_octets("10.20.30.40/12") to be [10, 31, 255, 255]
    expect net_ipv4_cidr.network_addr_u32("bad") to be nothing
    expect net_ipv4_cidr.broadcast_addr_octets("bad") to be nothing
end

test "contains recognizes addresses at block boundaries"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.0") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.1") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.254") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.255") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.0.255") to be no
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.2.0") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.0") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.255.255.255") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "11.0.0.0") to be no
    expect net_ipv4_cidr.contains("0.0.0.0/0", "0.0.0.0") to be yes
    expect net_ipv4_cidr.contains("0.0.0.0/0", "255.255.255.255") to be yes
    expect net_ipv4_cidr.contains("203.0.113.7/32", "203.0.113.7") to be yes
    expect net_ipv4_cidr.contains("203.0.113.7/32", "203.0.113.6") to be no
end

test "contains accepts records, octets, integers, and nested blocks"
    import net_ipv4_cidr
    set outer to net_ipv4_cidr.parse_cidr("10.0.0.0/8")
    expect net_ipv4_cidr.contains(outer, "10.1.2.3") to be yes
    expect net_ipv4_cidr.contains(outer, [10, 1, 2, 3]) to be yes
    expect net_ipv4_cidr.contains(outer, 167772161) to be yes
    expect net_ipv4_cidr.contains(outer, 184549376) to be no
    expect net_ipv4_cidr.contains(outer, "10.20.0.0/16") to be yes
    expect net_ipv4_cidr.contains(outer, net_ipv4_cidr.parse_cidr("10.20.0.0/16")) to be yes
    expect net_ipv4_cidr.contains(outer, "11.0.0.0/8") to be no
    expect net_ipv4_cidr.contains(outer, "10.0.0.0/7") to be no
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.1/32") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.1/33") to be no
    expect net_ipv4_cidr.contains("192.168.1.10", "192.168.1.99", 24) to be yes
    expect net_ipv4_cidr.contains("192.168.1.10", "192.168.1.200", 24) to be yes
    expect net_ipv4_cidr.contains("192.168.1.10", "192.168.2.1", 24) to be no
end

test "contains accepts list-form cidr block queries"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 1, 0, 0], 16]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 8]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 0]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[11, 0, 0, 0], 8]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 7]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 33]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 256], 16]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0], 16]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], "x"]) to be no
    expect net_ipv4_cidr.contains([[10, 0, 0, 0], 8], [[10, 1, 0, 0], 16]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 1, 2, 3], 32]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [10, 1, 2, 3]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [11, 1, 2, 3]) to be no
end

test "contains treats malformed input as not contained"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("not-a-cidr", "10.0.0.1") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/33", "10.0.0.1") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "not-an-address") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", nothing) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", 1.5) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", -1) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", 4294967296) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.1/33") to be no
    expect net_ipv4_cidr.contains(nothing, "10.0.0.1") to be no
end

test "format and integer conversion helpers round-trip"
    import net_ipv4_cidr
    expect net_ipv4_cidr.format_ip("192.168.1.10") to be "192.168.1.10"
    expect net_ipv4_cidr.format_ip([192, 168, 1, 10]) to be "192.168.1.10"
    expect net_ipv4_cidr.format_ip(3232235786) to be "192.168.1.10"
    expect net_ipv4_cidr.format_ip(0) to be "0.0.0.0"
    expect net_ipv4_cidr.format_ip(4294967295) to be "255.255.255.255"
    expect net_ipv4_cidr.ip_to_u32("192.168.1.10") to be 3232235786
    expect net_ipv4_cidr.ip_to_u32([10, 0, 0, 1]) to be 167772161
    expect net_ipv4_cidr.ip_to_u32(167772161) to be 167772161
    expect net_ipv4_cidr.u32_to_ip(0) to be "0.0.0.0"
    expect net_ipv4_cidr.u32_to_ip(1) to be "0.0.0.1"
    expect net_ipv4_cidr.u32_to_ip(3232235786) to be "192.168.1.10"
    expect net_ipv4_cidr.u32_to_ip(4294967295) to be "255.255.255.255"
    expect net_ipv4_cidr.format_ip(nothing) to be nothing
    expect net_ipv4_cidr.format_ip("bad") to be nothing
    expect net_ipv4_cidr.ip_to_u32([1, 2, 3]) to be nothing
    expect net_ipv4_cidr.ip_to_u32(4294967296) to be nothing
    expect net_ipv4_cidr.u32_to_ip(-1) to be nothing
    expect net_ipv4_cidr.u32_to_ip(1.5) to be nothing
    expect net_ipv4_cidr.u32_to_ip("10.0.0.1") to be nothing
end

test "prefix and mask helpers cover every prefix length"
    import net_ipv4_cidr
    expect net_ipv4_cidr.prefix_to_mask(0) to be "0.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(1) to be "128.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(8) to be "255.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(12) to be "255.240.0.0"
    expect net_ipv4_cidr.prefix_to_mask(16) to be "255.255.0.0"
    expect net_ipv4_cidr.prefix_to_mask(24) to be "255.255.255.0"
    expect net_ipv4_cidr.prefix_to_mask(30) to be "255.255.255.252"
    expect net_ipv4_cidr.prefix_to_mask(31) to be "255.255.255.254"
    expect net_ipv4_cidr.prefix_to_mask(32) to be "255.255.255.255"
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.0") to be 0
    expect net_ipv4_cidr.mask_to_prefix("255.0.0.0") to be 8
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.0") to be 24
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.252") to be 30
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.254") to be 31
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.255") to be 32
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.255") to be 24
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.3") to be 30
    expect net_ipv4_cidr.prefix_to_mask(33) to be nothing
    expect net_ipv4_cidr.prefix_to_mask(-1) to be nothing
    expect net_ipv4_cidr.prefix_to_mask("024") to be nothing
    expect net_ipv4_cidr.prefix_to_mask(1.5) to be nothing
    expect net_ipv4_cidr.mask_to_prefix("255.0.255.0") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.1") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("bad") to be nothing
    expect net_ipv4_cidr.mask_to_prefix(nothing) to be nothing
end

test "cidr_to_text and is_valid_cidr report canonical blocks"
    import net_ipv4_cidr
    expect net_ipv4_cidr.cidr_to_text("192.168.1.10/24") to be "192.168.1.0/24"
    expect net_ipv4_cidr.cidr_to_text("192.168.1.10", 24) to be "192.168.1.0/24"
    expect net_ipv4_cidr.cidr_to_text("198.51.100.9") to be "198.51.100.9/32"
    expect net_ipv4_cidr.cidr_to_text("0.0.0.0/0") to be "0.0.0.0/0"
    expect net_ipv4_cidr.cidr_to_text("bad") to be nothing
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.0/24") to be yes
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.0/33") to be no
    expect net_ipv4_cidr.is_valid_cidr("bad") to be no
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.10", 24) to be yes
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.10", 33) to be no
end

test "all prefix lengths produce consistent network arithmetic"
    import net_ipv4_cidr
    set prefix to 0
    while prefix <= 32
        set expected_size to 1
        set remaining to 32 - prefix
        while remaining > 0
            set expected_size to expected_size * 2
            set remaining to remaining - 1
        end
        set text to "10.20.30.40/" + to_text(prefix)
        set block to net_ipv4_cidr.parse_cidr(text)
        expect block.size to be expected_size
        expect block.prefix to be prefix
        expect net_ipv4_cidr.mask_to_prefix(block.mask) to be prefix
        expect net_ipv4_cidr.network_addr_u32(block) to be block.network_u32
        expect block.network_u32 <= block.broadcast_u32 to be yes
        expect block.broadcast_u32 - block.network_u32 + 1 to be expected_size
        expect net_ipv4_cidr.contains(block, block.network) to be yes
        expect net_ipv4_cidr.contains(block, block.broadcast) to be yes
        if block.network_u32 > 0 then
            expect net_ipv4_cidr.contains(block, block.network_u32 - 1) to be no
        end
        if block.broadcast_u32 < 4294967295 then
            expect net_ipv4_cidr.contains(block, block.broadcast_u32 + 1) to be no
        end
        set prefix to prefix + 1
    end
end

test "deterministic stress round-trips addresses and blocks"
    import net_ipv4_cidr
    set index to 0
    set state to 123456789
    while index < 400
        set state to (state * 48271) % 2147483647
        set value to (state * 2) % 4294967296
        set text to net_ipv4_cidr.u32_to_ip(value)
        expect net_ipv4_cidr.ip_to_u32(text) to be value
        expect net_ipv4_cidr.ip_to_u32(net_ipv4_cidr.parse_ip(text)) to be value
        set prefix to value % 33
        set block to net_ipv4_cidr.parse_cidr(text + "/" + to_text(prefix))
        expect block.prefix to be prefix
        expect net_ipv4_cidr.contains(block, value) to be yes
        expect block.network_u32 <= value to be yes
        expect value <= block.broadcast_u32 to be yes
        expect net_ipv4_cidr.network_addr(text + "/" + to_text(prefix)) to be block.network
        expect net_ipv4_cidr.broadcast_addr(text + "/" + to_text(prefix)) to be block.broadcast
        set index to index + 1
    end
end

test "stress membership across many generated ranges"
    import net_ipv4_cidr
    set ranges to ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "0.0.0.0/0", "203.0.113.0/24", "198.51.100.0/24"]
    for each range in ranges
        set block to net_ipv4_cidr.parse_cidr(range)
        expect net_ipv4_cidr.contains(block, block.network) to be yes
        expect net_ipv4_cidr.contains(block, block.broadcast) to be yes
        set step to 1
        while step <= 64
            set probe to block.network_u32 + step
            if probe <= block.broadcast_u32 then
                expect net_ipv4_cidr.contains(block, probe) to be yes
            end
            set step to step + 1
        end
        set outside_low to block.network_u32 - 1
        if outside_low >= 0 then
            expect net_ipv4_cidr.contains(block, outside_low) to be no
        end
        set outside_high to block.broadcast_u32 + 1
        if outside_high <= 4294967295 then
            expect net_ipv4_cidr.contains(block, outside_high) to be no
        end
    end
end
