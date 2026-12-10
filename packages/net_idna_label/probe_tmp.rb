import net_idna_label

to dbg(x)
    if x is nothing then
        give back "nothing"
    end
    if is_text(x) then
        give back x
    end
    if x is yes then
        give back "yes"
    end
    if x is no then
        give back "no"
    end
    give back "?"
end

set a63 to ""
set i to 0
while i < 63
    set a63 to a63 + "a"
    set i to i + 1
end
set a64 to a63 + "a"
set u57 to ""
set j to 0
while j < 57
    set u57 to u57 + "ü"
    set j to j + 1
end
set u58 to u57 + "ü"

set cases to [
    "xn--0ca", "xn--1ca", "xn--2ca", "xn--a", "xn--b", "xn--zca", "xn--ZCA",
    "xn--mnchen-3ya.", "xn--mnchen-3ya..", ".xn--mnchen-3ya",
    "a.b.c.d.e", "0.0.0.0", "255.255.255.255", "127.0.0.1",
    "a--b", "ab--c", "a\u30FC", "\u30FC", "\u30FCa", "a\u30FCb",
    "\u0660", "\u0661\u0662", "\u06F0", "\u06F0\u06F1",
    "\u0627\u0661", "\u0627\u06F1", "\u06271", "\u0627\u0031",
    "\u05D0\u05D1", "\u05D01", "\u05D0\u0661",
    "\u0301", "a\u0301", "\u00C0", "\u0344",
    "\u200D", "\u200C", "\u2060", "\uFEFF",
    "\uFFFD", "\uFFFE", "\uFDD0",
    "\u0000", "\u007F", "\u0080", "\u009F", "\u00A0",
    "\u2460\u2461", "\u2160\u2161",
    "😀",
    "xn--99999999999999", "xn--zzzzzzzzzz", "xn--0099",
    a63, a64, u57, u58,
    "", ".", "..", "...", "a.", ".a", "a..b",
    "-", "--", "---", "a-", "-a", "a--b", "ab--c", "0--0"
]

for each c in cases
    set a to net_idna_label.to_ascii(c)
    set u to net_idna_label.to_unicode(c)
    set v to net_idna_label.validate_label(c)
    set n to net_idna_label.normalize_label(c)
    print c + " => A=" + dbg(a) + " U=" + dbg(u) + " V=" + dbg(v) + " N=" + dbg(n)
end
