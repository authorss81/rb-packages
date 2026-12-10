# web_mime_sniff

## Slice 3 hardening (pkg-web-177)

- Inspected existing `src/web_mime_sniff.rbl` + mirrored `src/web_mime_sniff.rb` and all existing tests.
- Preserved all existing working code and tests (no deletions).
- Existing edge-case/error handling retained: NUL/C0/DEL/C1/Unicode line-separator rejection, URL authority/path-parameter stripping, quoted-parameter semicolon handling, structured suffix fallback (+json/+xml/+yaml/+toml/+zip), wildcard/malformed media-type rejection, deterministic bounded stress/fuzz coverage.
- Hardened two remaining ambiguity classes:
  - Opaque/non-hierarchical URI schemes (`data:`, `javascript:`, `vbscript:`, `mailto:`, `tel:`, `urn:`, `news:`, `sms:`, `cid:`, `mid:`, `blob:`, `about:`, `chrome:`, `magnet:`, `kerberos:`, plus authority schemes missing `//` such as `http:`, `https:`, `ftp:`, `ws:`, `wss:`, `file:`, `git:`, `ssh:`, `sftp:`) now fail closed in both extension and path helpers even when the opaque payload ends in a registered extension. Single-letter Windows drives, hierarchical URLs, protocol-relative URLs, and ordinary colon-bearing filenames are unaffected.
  - Matrix parameters attached to an extensionless name are no longer promoted to an extension (`html;v=1`, `json;v=1.txt` return `nothing`), while parameters after a real filename extension remain transparent (`report.pdf;v=1`, `file.txt;a.b=1`).
- Added `tests/web_mime_sniff_slice3_schemes_params_test.rbl` covering opaque schemes, smuggling attempts through whitespace/query/fragment, Windows/hierarchical regressions, and extensionless matrix-parameter boundaries.
- Verified: `rb test` on all package test files via `ops-core/verify.sh web_mime_sniff target-repo` → PASS (10 test files, 95 tests, 0 failed).

## Status

- No `[BLOCKED_BY_CORE]` items.
