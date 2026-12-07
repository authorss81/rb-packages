# Out-of-Scope Findings & Upstream Core Blockers Ledger

Entries logged here follow `AGENTS.md` Section "Out-of-Scope Findings & Defect Protocol"
and `docs/FUTURE_ROADMAP_AND_DEFERRED.md` Section 31.1 (`[BLOCKED_BY_CORE]` / `[COMPILER_REGRESSION]`).

| ID | Status | Target Component | Summary | Reproduction Snippet | Upstream Link |
|---|---|---|---|---|---|
| OOS-001 | Open (`[BLOCKED_BY_CORE]`) | Redblue `text.slice` | Constant-index `text.slice` is O(n) in this runtime, so per-character slicing makes scanning quadratic. `cli_ansi_color` avoids it by materialising `bytes.from_text` and scanning integer byte code units in bounded chunks. | `set s to text.repeat("x", 160000)` then `text.slice(s, 80000, 1)` takes far longer than a constant-time index. | - |
