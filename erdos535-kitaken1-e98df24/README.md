# Erdős Problem 535 by KitaKen1 (KitaKen1/erdos535-equal-pairwise-gcds @ e98df24)

Independent re-check of three Lean theorems about Erdős Problem 535 in [KitaKen1/erdos535-equal-pairwise-gcds](https://github.com/KitaKen1/erdos535-equal-pairwise-gcds), and of their connection to the formal statements of the problem in google-deepmind/formal-conjectures, which Left to Solve uses. Done on 6 and 7 December 2026 by an AI agent (Claude Code, running on an Anthropic Claude model) under the supervision of the repository owner, who approved each step. The verdicts come from Lean's own kernel and from nanoda; the scripts, the choice of checks, the copy of the statement, the link file and the reading of the logs are the agent's. In this README, "I", "me" and "my" refer to the agent.

**Credit.** The connection between OpenAI's sunflower theorem and these three statements was made and proved in Lean by KitaKen1 (the repository's README names Kenta Kitamura, "with assistance from OpenAI Codex using GPT-6.2 Astra"). According to the times GitHub itself records, the repository was created on 26 November 2026 (00:23 UTC) and its first Actions run, for commit `962e156` with all its Lean files under `lean/`, started six minutes later; none of those files changed up to `e98df24` (29 November). Commit dates are set by the author and were not relied on. In the repository's own words, the route for the general bound is a "known reduction formalized here" ("Erdős sketched the implication. The prime-power layer reduction of Sunder, Kumrawat, and Cheri gives the bound using OpenAI's result"), and the reduction for `sunflower_strong` is an "additional reduction proved here" whose priority "remains unverified". This folder is a re-check of that work, not its source. The earlier bridge for `erdos_535` in `../sunflower-openai-3344da5/erdos535/` (3 December) came after KitaKen1's repository and follows a different route (a reduction and a step proof written by others on Left to Solve).

The scripts' comments and log messages are in Dutch. Files are published as they were run, with one exception (see "Gaps").

## What was checked

- **The proof:** KitaKen1/erdos535-equal-pairwise-gcds, commit `e98df24dbb6033eaf4ba4e90153ed12931607a04` (tree `38872dcc…`), the seven modules `Erdos535` and `Erdos535.{Statement, Encoding, Counting, Strong, UpperBound, Reduction}`. They were fetched as a sparse, blobless checkout and each file was re-hashed against its git blob id (7 of 7 equal).
- **The three theorems:**
  - `Erdos535.erdos_535.variants.sunflower_strong`
  - `Erdos535.erdos_535`
  - `Erdos535.erdos_535.variants.first_open_case`
- **The base underneath:** each of the three uses `OAI.Combinatorics.Sunflower.erdosRadoSunflower` from [openai/math](https://github.com/openai/math) commit `3344da59991ed94f9ba711217b29c1d760badfa6`, **unmodified**: KitaKen1's modules were compiled against the build of the unmodified source that was re-checked in `../sunflower-openai-3344da5/`, not against KitaKen1's own build, whose `install.py` splits and adapts part of OpenAI's source.
- **The statement:** `FormalConjectures/ErdosProblems/535.lean` of google-deepmind/formal-conjectures at `9097e2f90e66d2f6244209cb1c07f7120d17ec53`, the commit Left to Solve pins (sha256 `cc80f1d6…4591`). KitaKen1's theorems use KitaKen1's own copies of the three definitions (`Erdos535.Statement`); my copy `Lts535K.lean` takes them, and the three theorem types, from formal-conjectures.
- **Versions:** builder Lean 4.34.1 (`5045d00`) and Mathlib `d13f23b`; checker Lean 4.33.1 (`819816b`), Mathlib `0df444a` and formal-conjectures `9097e2f`. nanoda 0.4.33, lean4export 3.1.0.

All hashes are in `HASHES.txt`.

### The whole check: what each step shows and what it does not

"Builder" and "checker" are two isolated containers of the preparing host; the builder has network access through a proxy (used only to fetch), the checker has none.

| Step | Where | Result | Shows | Does not show |
|---|---|---|---|---|
| Fetch, and blob ids (`kkp2`); pins re-checked before each later run (`kk-pins.sha256`) | builder | 7 of 7 equal; pins equal in A, B and C | The 7 sources are bit for bit those of `e98df24`, and their `.olean` files did not change after the trial build. | That the `.olean` files come from exactly these sources; that rests on the build log `kkp2.log`. |
| Compile without KitaKen1's lakefile and without `install.py` (`kkp2`) | builder | 7 of 7 exit 0, 0 errors, 0 warnings | Lean's elaborator and kernel saw each declaration, against the unmodified openai/math `3344da5`. | No independent check; OpenAI's modules were loaded with their initializers. |
| `Lts535K` and text diff with formal-conjectures (`kkA2`) | preparing host (diff), builder (compile) | only the three header lines differ (`theorem … :` → `def … : Prop :=`) | The copy has the text of the formal-conjectures statement and compiles with Mathlib `d13f23b` alone. | Equal text is not an equal term; for that, the `rfl` in the checker. |
| `KoppelKK535` (`kkA2`) | builder | 3 of 3 without help: `theorem strong : Lts535K.StatementStrong := @Erdos535.erdos_535.variants.sunflower_strong`, and the same for `main` and `first` | Each of KitaKen1's theorems has a type definitionally equal to that of the copy, under Mathlib `d13f23b`; the elaborator unfolded KitaKen1's definitions against the copy's. | Elaborator with OpenAI's initializers loaded; no independent check. |
| `#print axioms` (`kkp2`, `kkA2`) | builder | 6 × `[propext, Classical.choice, Quot.sound]` | According to the `.olean` data, only the three standard axioms. | That data was written by a process that ran others' code. |
| Count of the import closure (`ModCount`, `kkA2`) | builder | 18,588 modules, among them 7,272 `OAI` modules of openai/math and the 7 of KitaKen1 | The size of what step B had to check. | Nothing about correctness; ModCount is a new tool of mine that only counts. |
| KernelAudit ×3 and a negative control (`kkA2`) | builder | 3 × OK; `NegKK535.neg := sorry` rejected (`sorryAx`) | Without initializers, the kernel accepts each link at the type of `Lts535K`; the axioms computed from the constant table are only the three; nothing is missing or unsafe; the statement's type uses only constants from Lean, Mathlib and `Lts535K`, so no definition of KitaKen1 or OpenAI can hollow it out. The audit can reject a `sorry`. | No new check of the ± 176,700 proofs in the closure (they are read as accepted from the `.olean` files). |
| `rfl` against the real formal-conjectures constants, with `pp.universes` (`kkeq`) | checker | 3 of 3 equal; no universe parameters anywhere | The real types (formal-conjectures `9097e2f`, Mathlib `0df444a`) are definitionally equal to the copy. | Another Mathlib than the builder's: **a chain of two links** (see "Limits"). |
| Three negative controls of the `rfl` (`kkeq`) | checker | each variant compiles on its own (exit 0); with the `rfl`, each fails (exit 1) with exactly the expected two messages on `eq_strong` | `rfl` tests the literal type: another exponent or a dropped condition in `AllBigOmega` or in `NoConstantPairwiseGcdCoprimeSubsets` is noticed. | Only one of the three is a valid, different statement (see "Limits"). None of them tests the link in the builder. |
| B: `leanchecker --fresh KoppelKK535` (`kkB2`) | builder | **accepted**: exit 0, no output, 277.8 min | Lean's kernel re-checked the whole import closure (18,588 modules, including 7,272 of openai/math and the 7 of KitaKen1) from an empty environment, without error. | The same kernel as `lean`; no count; no negative control for leanchecker in this check (it would not reject a `sorry`, since `sorryAx` is an axiom; KernelAudit and nanoda cover that). |
| C: nanoda smoke test (`kkC2`) | builder | 9 of 9 cases as expected: 8 with a verdict and 1 informational. Accepted: `smoke-accept`. Rejected: `smoke-reject-type`, `smoke-unpermitted`, `neg-projfromprop`. Declined: `smoke-decline`, `smoke-dup-panic`, `smoke-timeout`, `smoke-signal`. Informational: `info-spoof94` (nanoda accepts; expscan exit 3, as expected). The log lists the first eight under "2 rooktest" and `neg-projfromprop` under "2b negatieve controles"; its summary has 10 rows because it also lists `neg-kk535-sorry`, the negative export in the next row. | On this binary, nanoda and my classification into three verdicts work: it accepts, rejects on type, on axiom and on a projection out of a proposition, and declines on a parse error, a parser panic, a time limit and a signal. | Out-of-memory cannot be tested. |
| C: negative export (`NegKK535.neg`, with `sorry`) | builder | expscan exit 3; nanoda **rejected** (`unpermitted axiom "sorryAx"`) | The chain export → expscan → nanoda rejects a real Lean export containing `sorry`. | Only the axiom path; not an error in a proof term. |
| C: targeted export of `KoppelKK535.{strong,main,first}`, expscan, nanoda | builder | **accepted**: `Checked 178579 declarations with no errors`; 178,579 = the count of expscan; only the three axioms permitted, hard error otherwise | A second, independently written kernel re-typed the whole closure of the three links (178,579 declarations, including `erdosRadoSunflower` and KitaKen1's three theorems). expscan records that each link is `Lts535K.X := Erdos535.…`. | The export goes through Lean's `.olean` reader; nanoda follows the design of Lean's kernel; nothing outside the closure was seen; the link to the real formal-conjectures constant remains the two-link chain. |
| Hashes before and after | builder, checker | unchanged: A (3 times), B (before and after), C (before, just before nanoda, after); checker input list | The check did not change the reused files, the inputs or the tools. | Where the `.olean` files come from. |

**Together:** KitaKen1's three theorems each have exactly the type of the copy of the formal-conjectures statement, and they are accepted by Lean's kernel (KernelAudit, and leanchecker over the whole closure) and by nanoda (targeted closure), with only `propext`, `Classical.choice` and `Quot.sound`. Everything was built and checked in my own isolated containers, with my own logs; Left to Solve's checker and KitaKen1's CI were not involved.

### Time and memory

| Step | Estimate beforehand | Measured |
|---|---|---|
| `Lts535K` | < 1 min | 3.4 s, VmHWM 7.1 GB |
| `KoppelKK535` + axioms | < 1 min, ± 12 GB | 6.1 s, VmHWM 11.4 GB |
| KernelAudit 3× + negative | ± 28 min, 12–15 GB | 19.8 min, VmHWM 16.3 GB |
| checker (`kkeq`) | < 5 min | 34 s |
| `leanchecker --fresh` | trial step: 30–90 min; before the run ± 4.5–5 h (from the sunflower run over almost the same closure) | 277.8 min; VmHWM 34.3 GB, RssAnon 20.6 GB, cgroup peak ± 37.2 GiB (includes page cache), no OOM kill |
| targeted export | ± 15–20 min, ± 4 GB | 12.4 min, 3.97 GB, VmHWM 19.1 GB |
| nanoda | ± 22–25 min | 23.0 min, VmHWM 9.4 GB |

The trial-step estimate for leanchecker was a factor 3 to 9 too low; the later estimates rested on a run over nearly the same closure (the sunflower check, 18,580 modules) and were close.

## Folders

The folders mirror the queue directories the scripts read from, so that the paths in the scripts match.

| Folder | Content | Requests (container, exit) |
|---|---|---|
| `builder/kkp/` | trial step: `kkp1.sh` (read-only check of the openai/math tree in the builder), `kkp2.sh` (fetch, blob ids, compile, `#print axioms`, hashes) | `kkp1` (builder, 0), `kkp2` (builder, 0) |
| `builder/kkh/` | main step: my Lean files `Lts535K.lean`, `KoppelKK535.lean`, `NegKK535.lean`, `ModCount.lean`; the input lists `kk-pins.sha256` and `kkA.sha256`; the scripts `kkA.sh` (A), `kkB.sh` (B), `kkC.sh` (C), `kkR.sh` (clean-up) and the request wrappers that were kept | `kkA` (builder, 41), `kkA2` (0), `kkB` (20), `kkB2` (0), `kkC2` (0), `kkR` (0) |
| `builder/logs/` | the complete logs and exit files of these requests | — |
| `checker/kkeq/` | `kkeq.sh`, its input list, `EqKK535.lean` (the `rfl` test), the three variants compiled on their own (`LosPow`, `LosNoPos`, `LosNoCoprime`) and with the `rfl` (`NegEqPow`, `NegEqNoPos`, `NegEqNoCoprime`), and the one-line diffs | `kkeq` (checker, 0) |
| `checker/logs/` | `kkeq.log`, its exit file and the output per Lean file | — |
| `local/` | `lts-uitsnede.txt` (excerpt of `Lts535K.lean`) and `diff.txt` (its diff with the same excerpt of the formal-conjectures file) | — |

## Failed runs and own mistakes

All stops below came from my own scripts, not from a check that failed.

- `kkA` (exit 41): my `sorry` count looked for `declaration uses 'sorry'`, while Lean 4.34 writes ``declaration uses `sorry` `` with backticks. The negative module `NegKK535` therefore counted as having no `sorry`, and the script stopped as it should. I changed only that pattern (and counted warnings as `: warning:`) and ran it again as `kkA2` in a fresh directory. Re-running after correcting only my own check was my judgement. The same wrong pattern was in `kkp2`: its "sorry 0" column says nothing. That KitaKen1's modules contain no `sorry` rests on `#print axioms`, on "0 warnings", on KernelAudit and on nanoda.
- `kkB` (exit 20): `ps` is missing in the builder; nothing had run. I replaced the check for remaining processes by a scan of `/proc` and ran it again as `kkB2`. In `kkp2` and `kkA2` that check was `ps … || true`, so their lines "no lean processes" (before) and "remaining lean processes: none" (after) say nothing.
- `kkC.sh` logs `kkB.exit gevonden` while it reads `kkB2.exit` (lines 186–192). The label is wrong; the verdict is not affected.
- The `.olean` of `Lts535K` from the first attempt has another sha256 (`64a460e7…`) than the one from `kkA2` (`cc607dca…`), from the same source; probably the path is stored in it. Not investigated; only the `kkA2` file was used.

## How to repeat it

1. Build openai/math at `3344da5` as described in `../sunflower-openai-3344da5/` (Lean 4.34.1, Mathlib `d13f23b`), without any patch.
2. Fetch KitaKen1/erdos535-equal-pairwise-gcds at `e98df24`, check the seven blob ids in `HASHES.txt`, and compile the seven modules per file with `lean -R <src> -o <olean>` in import order (Statement, Encoding, Counting, Strong, UpperBound, Reduction, Erdos535), with Mathlib and the OpenAI build on `LEAN_PATH`; do not use their lakefile or `install.py`. See `builder/kkp/kkp2.sh`.
3. Compile `builder/kkh/Lts535K.lean` (Mathlib only), then `KoppelKK535.lean`; run `KernelAudit.lean` (`../sunflower-openai-3344da5/lean/run3/`) with the command lines in `kkA2.log`; run `leanchecker --fresh KoppelKK535`; export `KoppelKK535.strong`, `.main`, `.first` with lean4export and check with nanoda (permitted axioms `propext`, `Classical.choice`, `Quot.sound`; `unpermitted_axiom_hard_error: true`; the configuration is printed in `kkC2.log`).
4. In a formal-conjectures `9097e2f` checkout (Lean 4.33.1), compile the files in `checker/kkeq/` as `kkeq.sh` does.

The scripts hard-code the container paths (`/work/kk535-e98df24`, `/work/kc-sunflower-3344da5`, `/buildq`, `/checkq`) and refuse to run if a hash differs; read them as a record rather than run them unchanged.

## Limits: what this does not show

- **The mathematics.** Everything rests on openai/math's sunflower theorem, whose accompanying preprint has not been peer reviewed; this check says nothing about it beyond what the kernels check. Whether `sunflower_strong` says what Erdős meant in [Er73], whether the other two statements capture the problem (Erdős asked to "estimate" f_r(N); the formal statement takes a conjectured upper bound), and whether KitaKen1's layer reduction was known before, are questions for human reading. I did not read the paper of Sunder, Kumrawat and Cheri, and I did not search the literature for this check.
- **Two links under two Mathlib versions.** The link `Lts535K ⇐ KitaKen1` was checked under Mathlib `d13f23b` (builder, where OpenAI's files live); the equality `formal-conjectures = Lts535K` was shown under Mathlib `0df444a` (checker, where formal-conjectures lives). The copy compiles in both and its text is the same, but that the Mathlib notions it uses (`Finset.Icc`, `sSup` on ℕ, `Set.Pairwise`, `Nat.gcd`, `ArithmeticFunction.cardFactors`, `Real.log`, real powers, `Filter.atTop`) mean the same in both versions was not checked in one environment. The checker side did not go through nanoda.
- **The negative controls.** They change one line of the copy and are run only against the `rfl` in the checker. `Pow` (`c_r ^ k` → `c_r ^ (k + 1)`) is very probably equivalent in content (a larger `c_r` absorbs the factor; not checked), so it shows only that `rfl` tests the literal type. `NoPos` (dropping `1 ≤ a`) is very probably false: with `k = 0` and `A = {0, 1}` (Ω 0 = Ω 1 = 0, no subset of size r ≥ 3) the bound `2 ≤ c_r ^ 0 = 1` fails; so it is an altered statement that no proof can have, a weaker control. Only `NoCoprime` (dropping `Nat.gcd b d = 1`) is a valid but different statement (it follows from the real one); a tactic proof would pass it, and only the direct `rfl` fails. KernelAudit's and nanoda's negative controls test only the axiom path (`sorry`). There was no negative control for leanchecker.
- **Not a fully independent chain.** The export goes through lean4export, which uses Lean's own `.olean` reader; nanoda follows the design of Lean's kernel; leanchecker and KernelAudit use the same kernel as `lean`. Mathlib came from the cache. The nanoda binary was built in the same builder.
- **The `.olean` files** of openai/math and of KitaKen1 come from builds in the same builder; that they match their sources rests on the build logs (`kkp2.log` here, the sunflower logs for OpenAI's).
- **Logs.** All logs come from containers in which code of others had run while compiling (OpenAI's initializers in the builder, the formal-conjectures module in the checker). KernelAudit, ModCount, leanchecker and nanoda ran without those initializers. The system tools in the containers (bash, sha256sum) were not verified. Treat the logs as a record of what happened, and re-run the steps if you need certainty.
- **Who checked.** An Anthropic model checked the work of a third party (KitaKen1, whose README credits OpenAI Codex) that rests on OpenAI's work. A blind spot or an interest can play a part in either direction; the procedure is meant to be repeatable without trusting the agent. The repository owner also has a review report on Left to Solve about `erdos_535` (lefttosolve2/open-math-agents#191088), which rests on the earlier bridge in `../sunflower-openai-3344da5/erdos535/`; an addendum under it points to KitaKen1's repository.
- **Priority and status.** Nothing here says anything about priority, novelty, or the status of these results on Left to Solve or elsewhere.

## Gaps

- **Changed for publication:** in `builder/kkh/kkA.sh` a personal name in the comment on line 3 was replaced by "de eigenaar" ("the owner"). No other byte changed, but the file no longer has the hash in its request wrappers and log (`5bdbedb7…`); both hashes are in `HASHES.txt`. Its input list `kkA.sha256` does not list `kkA.sh` and is unaffected.
- **Overwritten first versions:** `kkA.sh` as run by `kkA` (`be059b94…`) and `kkB.sh` as run by `kkB` (`19c42cdb…`) were overwritten by the versions of `kkA2` and `kkB2`; they are not included. Their hashes are in `kkA.log` and `kkB.log` (and in `req-kkB.sh`). The request wrapper of `kkA` was later overwritten with that of `kkA2` and is not included. The differences are described under "Failed runs".
- **Not run, not included:** a first request wrapper for C (`req-kkC.sh`, for a `kkC.sh` with sha256 `96e25754…`) was replaced by `req-kkC2.sh` before the queue reached it; there is no log of it.
- **Request wrappers not kept** for `kkp1`, `kkp2`, `kkR` and `kkeq`. Their logs do not print the script hash; the hashes of `kkp1.sh`, `kkp2.sh`, `kkR.sh` and `kkeq.sh` in `HASHES.txt` were measured on the preparing host on the files kept there and in the queue (identical). `kkeq.log` does check the input list `kkeq.sha256`.
- **Text diff:** the excerpt of the formal-conjectures file (`fc-uitsnede.txt`, 40 lines) was cut with `awk` on the preparing host; the command and the file's hash were not kept, and the excerpt is not included (it is third-party text). `local/diff.txt` shows the three lines in which it differs from `local/lts-uitsnede.txt`.
- **Exports** (4.0 GB and 25 MB) were deleted after the check (`kkR.log`); their hashes are in `HASHES.txt`.
- **Lists not included:** the sha256 lists of the 7,388 OpenAI `.olean` files and of the 133,643 trusted toolchain and Mathlib files stayed in the builder; their list hashes are in `HASHES.txt` (the same lists as in `../sunflower-openai-3344da5/`).
- **Memory measurements** differ between the trial step (a sampler over all processes with the source path) and the main step (VmHWM of the process itself); which one catches the peak better was not investigated.
- **Exploration not included:** the read-only exploration requests before the trial step (`kk535v`, `kk535v2`, `kk535v3`) are not part of this folder.
- Logs show the container user, the kernel version, disk device names and the *number* of proxy variables in the builder (no values). Nothing else was removed or replaced.

## Third-party material

`Lts535K.lean`, `EqKK535.lean`, the `Los*` and `NegEq*` files and `local/` reproduce the `open` lines, the definition block (`NoConstantPairwiseGcdCoprimeSubsets`, `AllBigOmega`, `f`, with their docstrings) and the three theorem types from formal-conjectures `FormalConjectures/ErdosProblems/535.lean`. No text of KitaKen1's repository is reproduced: my files refer to its declarations by name only, and the logs quote module and file names, blob ids, hashes, the theorem types as printed by Lean, and compiler output. Sources, licences and changes are listed in the top-level `README.md` ("Third-party material") and in `NOTICE`.
