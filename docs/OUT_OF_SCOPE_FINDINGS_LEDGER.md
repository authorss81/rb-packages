# Out-of-Scope Findings & Upstream Core Blockers Ledger

Entries logged here follow `AGENTS.md` Section "Out-of-Scope Findings & Defect Protocol"
and `docs/FUTURE_ROADMAP_AND_DEFERRED.md` Section 31.1 (`[BLOCKED_BY_CORE]` / `[COMPILER_REGRESSION]`).

| ID | Status | Target Component | Summary | Reproduction Snippet | Upstream Link |
|---|---|---|---|---|---|
| OOS-001 | Open (`[BLOCKED_BY_CORE]`) | Redblue `text.slice` | Constant-index `text.slice` is O(n) in this runtime, so per-character slicing makes scanning quadratic. `cli_ansi_color` avoids it by materialising `bytes.from_text` and scanning integer byte code units in bounded chunks. | `set s to text.repeat("x", 160000)` then `text.slice(s, 80000, 1)` takes far longer than a constant-time index. | - |
| OOS-002 | Open (`[BLOCKED_BY_CORE]`) | Redblue VM step budget / `data_crc32_checksum` | The fixed 32,000,000-step VM budget is exhausted by heavy linear CRC work at roughly 80,000 bytes because Redblue has no bitwise operators and each byte costs several arithmetic XOR loops. `data_crc32_checksum` now rejects inputs over 32,768 bytes with a catchable package error and validates lists in place, but raising the cap for legitimate bulk hashing requires a cheaper core XOR/bitwise path. | `import data_crc32_checksum to C` then `set t to ...80000 chars...`; `C.crc32_ieee(t)` aborts with `RuntimeError: Step budget of 32000000 reached`. | - |
