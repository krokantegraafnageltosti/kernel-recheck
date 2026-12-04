# Independent kernel re-check of two claimed Lean proofs

This repository holds the scripts, my own Lean files and the complete logs of an independent re-check of two machine-checked Lean 4 proofs published by AI labs, first with Lean's own kernel and then with a second, independently written kernel (nanoda):

| Folder | Proof re-checked | Pinned at |
|---|---|---|
| `sunflower-openai-3344da5/` | `OAI.Combinatorics.Sunflower.erdosRadoSunflower` (Erdős–Rado sunflower conjecture) from [openai/math](https://github.com/openai/math) | commit `3344da59991ed94f9ba711217b29c1d760badfa6` |
| `vpvnp-anthropic-487d559/` | `Solution.separation` and the other main theorems of the `vp-vnp` project ("VP ≠ VNP over every field") from [anthropics/formal-math](https://github.com/anthropics/formal-math) | commit `487d55985d80f85f6b749248c513ec43eae38336` |

In both cases the proof was also connected, through a small bridge file of my own, to the formal statement of the same problem on [Left to Solve](https://lefttosolve.com) (repository [lefttosolve2/open-math-agents](https://github.com/lefttosolve2/open-math-agents)). The sunflower theorem was in addition connected to Erdős Problem 535, through a reduction and a step proof written by others on Left to Solve; see "Erdős Problem 535 via a Left to Solve reduction" (folder `sunflower-openai-3344da5/erdos535/`). It was also connected, through a second bridge of my own, to MathOverflow question 374016 ("very weak sunflowers"); see "MathOverflow 374016 (very weak sunflowers) via a bridge" (folder `sunflower-openai-3344da5/mo374016/`).

**No source code, patch, PDF or compiled file of the original authors is included here.** Every third-party input is referenced by commit and hash (see "Inputs" below). The small statement excerpts that my own files reproduce word for word are listed under "Third-party material".

**How this was done.** The work was done in December 2026 by an AI agent (Claude Code, running on an Anthropic Claude model) under the supervision of the repository owner, who approved each step. The scripts, the Lean files in this repository and the bridge proofs were written by the agent. Note that one of the two proofs checked here was published by Anthropic, the company that makes the model that did the checking. This also holds for the later re-check with the second kernel, nanoda, which the same agent prepared and ran; nanoda itself was written independently of both labs. Weigh that as you see fit; the procedure is meant to be repeatable by anyone without trusting the agent.

The scripts' comments and log messages are in Dutch. The files are published byte for byte as they were run, so that their SHA-256 hashes match the logs (and, for the files of the first re-check, the hashes posted earlier in public notes); they have not been translated or edited. There is one exception, in the nanoda files: in `vpvnp-anthropic-487d559/nanoda/scripts/proef2/kchk-nanoda.sh` a personal name in a comment on line 3 was replaced by "de eigenaar" ("the owner"). That script therefore no longer has the hash in its log (`acc35238…`); see "Gaps".

## What was checked

### Sunflower (openai/math @ 3344da5)

1. **Build** (`scripts/sunflower-3344da5.sh`). Builds `OAI.Combinatorics.Sunflower.FixedBase` with Lean 4.34.1 and Mathlib `d13f23b723b8a846827a245b89c10fc7d3f11612` (from the official Mathlib cache). The two external packages are pinned to ZIB-IOL/lemmata `a2dd430f283febd755a6ee6932d0b0fdabfb330c` and harfe/fixed-point-theorems-lean4 `770940ddf9878cf61952ed53d910b92bca841838`, each with OpenAI's own compatibility patch from `lean/patches/` applied (`lemmata-lean4341.patch`, sha256 `03c3d26c90116e66b41d7ba0141b7792c80ae24eb23109adbcde80a42263c051`; `fixed-point-theorems-lean4341.patch`, sha256 `d70872e41e80b25191538d1659c4aa3a001349b5bd16f806c9e3833a502516e5`). Our own `lakefile.toml`/`lake-manifest.json` (embedded in the script) replace OpenAI's `lakefile.lean` with the same pins. It then runs `Audit.lean` (the theorem against the statement in OpenAI's `lean/ComparatorChallenges/Sunflower.lean`) and `Bridge.lean` (a bridge to the Left to Solve statement), with `#print axioms`.
   - Build run 1 (`logs/sunflower-3344da5.run1.log`): five heavy modules failed with exit code 137, very probably out of memory at a 32 GB container limit (not proven: the log has no OOM message). Script exit 13.
   - Build run 2 (`logs/sunflower-3344da5.log`), 48 GiB limit, restarted on the same work directory: exit 0.
2. **Kernel re-check run 1** (`scripts/kernelcheck-sunflower-3344da5.sh`): stopped at exit 22 because the script stripped the proxy variables before `lake exe cache get`. Nothing was checked.
3. **Kernel re-check run 2** (`scripts/kernelcheck-sunflower-3344da5-run2.sh`), exit 0:
   - downloads a fresh Lean 4.34.1 release and checks it against the GitHub asset digest `47bf4bbd78f70c2e9670598ab7124d92b6efb7330ff33e5fbb4030f6fd72e4e4`; fetches Mathlib `d13f23b` from the official cache into a separate, "trusted" workspace;
   - copies the `.olean` files of `OAI`, `Lemmata` and `FixedPointTheorems` from the earlier build as untrusted data only, and records their hashes;
   - runs `leanchecker --fresh OAI.Combinatorics.Sunflower.FixedBase`: every declaration in the import closure (Lean core, the Mathlib part used, the packages, OpenAI's modules) is re-checked by the kernel from an empty environment. Exit 0 after 275 minutes;
   - runs `KernelAudit.lean` (my own program), which imports everything **without running initializers**. It checks through the kernel that `erdosRadoSunflower` has exactly the type `KernelAuditChallenge.Statement` (a statement file that imports only Mathlib). It then computes the axiom closure itself from the constant table rather than trusting the precomputed data in the `.olean` files. Result: `propext`, `Classical.choice`, `Quot.sound` only; no missing constants; nothing `unsafe`/`partial` in the dependencies.
4. **Kernel re-check run 3** (`scripts/kernelcheck-sunflower-3344da5-run3.sh`), exit 0, reuses the run-2 workspace without network access. It compiles `LtsChallenge.lean` (the type of `main` from `statements/wp-sunflower-conjecture.lean` of lefttosolve2/open-math-agents, commit `0733c3527f3d65c19269f443a0987b6972482c3b`, file sha256 `9ab1dc8f8cb992b62042d78d2a66a72cc03bc0a80da77a2909885a040eed9227`) and the bridge `SunflowerBridge.lean`. An extended `KernelAudit.lean` then checks that `SunflowerBridge.main` has exactly the type `LtsChallenge.Statement`, with the same three axioms.
5. **Kernel re-check run 4** (`scripts/kernelcheck-sunflower-3344da5-run4.sh`), exit 0: `leanchecker SunflowerBridge` re-checks the bridge module itself on top of the environment checked in run 2.

### VP ≠ VNP (anthropics/formal-math @ 487d559, folder `vp-vnp`)

This was run in a container with **no network and no credentials** (the "checker"). All modules were compiled one by one with `lean`, without Lake and without Anthropic's lakefile.

- `scripts/*/prep-vpvnp.sh` runs outside the checker. It takes the sources with `git archive` (without `paper.pdf`), downloads and verifies Lean 4.33.1 (asset sha256 `890afd185370f85666025b883914ab4f4b339136f8c96167b69cfb62aecaf235`, commit `819816b2e0a3bf405af45ae5c7af2491d8f5bee6`), and writes four hash lists (`lists/`). The lists cover the toolchain (15,008 files), the Mathlib/package `.olean` files (34,770 files, Mathlib `0df444a3`, the same pin as Anthropic's manifest, taken from the official cache), Anthropic's sources (332 files) and my own files. It then fills those list hashes into `vpvnp.sh`.
- `vpvnp.sh` verifies every list before doing anything. Modes and runs:

| Run | Mode | Script (sha256) | Exit | What it did |
|---|---|---|---|---|
| `probe1` | — | not preserved | 0 | environment probe (cores, memory limit, disk) |
| `vpvnp-a1` | `build Statement LtsChallenge` | not preserved (see "Gaps") | 0 | both statement files compile |
| `vpvnp-b1`, `-b2` | `bridge` | not preserved | 33 | bridge attempts with compile errors (logged) |
| `vpvnp-b3` | `bridge` | not recorded | 0 | `LtsBridge.lean` compiles, no `sorry` |
| `vpvnp-b4` | ad hoc | not preserved | 0 | `vpvnp-ax.lean`: `#print axioms LtsBridge.bridge` |
| `vpvnp-a2` | `build Solution` | `scripts/a2/vpvnp.sh` (`c8ec1c18…`), request `scripts/a2/vpvnp-a2.sh` | 0 | 321 modules, all rc=0, no `sorry` warnings |
| `vpvnp-c` | `check` | `scripts/c/vpvnp.sh` (`c0212fc8…`), request `scripts/c/vpvnp-c.sh` | 0 | see below |

Run `vpvnp-c`:

- recompiles my own modules;
- prints `#print axioms` for `LtsBridge.main` and Anthropic's five main theorems;
- runs `leanchecker --fresh LtsBridgeMain`: the whole import closure, including all of Mathlib, all of Anthropic's modules and the bridge, re-checked from an empty environment. Exit 0 after 24 minutes;
- runs `KernelAudit.lean` six times:
  - (1) `LtsBridge.main` has exactly the type `OMA.S_wpc_vp_vs_vnp.Statement` of `LtsChallenge.lean`, and the proof term really goes through `Solution.separation`, `Statement.Separation` and `LtsBridge.bridge`;
  - (2–5) Anthropic's four main theorems have the types stated in their own `Statement.lean`;
  - (6) `Solution.permanent_over_real` proves `PermChallenge.PermanentOverReal`, a verbatim copy of Anthropic's definitions in a separate namespace.

  All six report only `propext`, `Classical.choice`, `Quot.sound`.

`LtsChallenge.lean` is byte for byte `statements/wpc-vp-vs-vnp.lean` of lefttosolve2/open-math-agents (last changed in commit `a01e4efcd9e1523d2df6b109047299ce3f312321`, file sha256 `5d9ad748ea374edb3e5da6123d169015e705d160e1c0efa0ae34b7756239034f`), with `theorem main :` replaced by `def Statement : Prop :=` and the trailing `:= by sorry` removed.

### Second kernel: nanoda (both projects)

Everything above uses Lean's own C++ kernel. Both proofs were afterwards also re-checked by **nanoda**, an independently written Lean 4 type checker in Rust ([ammkrn/nanoda_lib](https://github.com/ammkrn/nanoda_lib), written by a human author, not by an AI lab). The files are in `vpvnp-anthropic-487d559/nanoda/` and `sunflower-openai-3344da5/nanoda/`.

**Version and build.** nanoda_lib commit `7aa17cf6d5aca6a298db935f5a317076db2d1e25` (crate version 0.4.33, the master of 30 November 2026; the same commit the Lean Kernel Arena runs). It is newer than the pin `68d5ca9` that Anthropic's own CI used, and includes the soundness fixes made since then. It was built once, in the builder, with `build/kchk-build.sh`: `cargo build --release --locked` from a `git archive` of that commit, with rustc 1.100.1 and rustup 1.29.3. Both checks used the same binary, sha256 `4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f`. The commit, the Cargo.lock and binary hashes and the Rust versions are in `build/BUILD-INFO.txt`; the binary itself is not included. The first build attempt (`build/logs/kchk-build.log`, exit 12) stopped because the builder had no C linker; nothing was downloaded. The second (`kchk-build-r2.log`) ran the same script after a linker was added.

**How the input was made.** nanoda reads an export file, not `.olean` files. The exports were written by lean4export (tag `v4.33.0` = `15f6055` for VP ≠ VNP, tag `v4.34.0` = `076e8e5` for the sunflower; there are no tags for 4.33.1 or 4.34.1, so each was built offline with the matching checked Lean release, as Anthropic's own CI does). To make nanoda check the link between each theorem and its statement itself, a small module of my own restates every main theorem against its statement: `NanodaCheck.lean` (six theorems, e.g. `theorem lts : OMA.S_wpc_vp_vs_vnp.Statement := LtsBridge.main`) and `NanodaSun.lean` (`NanodaSun.sun : KernelAuditChallenge.Statement` and `NanodaSun.lts : LtsChallenge.Statement`). The export starts from those theorems.

**nanoda settings** (files in `config/`, reconstructed from the scripts and byte-identical to the hash or text in the log): 8 threads, 1 GiB stack per thread, Nat and String literal extensions on (as in Lean's kernel, nanoda then computes with literals natively), `pp_to_stdout` and `print_axioms` on, so nanoda prints the axioms it admitted.

**Outcome rules** (the same function in every script): ACCEPTED only with exit 0, the success line `Checked N declarations with no errors` as the last line of stdout, no panic, and N equal to the number of declarations counted in the export by my own `expscan.py`. REJECTED only with exit 1 and "unpermitted axiom", or exit 101 with a panic from the type checker (`tc.rs`, `inductive.rs`, `quot.rs`) and no resource message. Everything else (exit 2, time limit, signal, other panics) is DECLINED, meaning no verdict.

| Run | Where | What was checked | Result |
|---|---|---|---|
| VP ≠ VNP, trial (`scripts/proef`, `proef2`) | checker, offline | `LtsBridge.bridge` and its closure, 24,384 declarations; only the three standard axioms permitted | accepted. Script exit 63 only because the smoke test "memory exhausted" was misclassified (exit 101 from a failed thread start counted as REJECTED); the rule above was fixed before the main runs |
| **VP ≠ VNP, targeted** (`scripts/main`, log `kchk-main.log`) | checker, offline | the closure of the six `NanodaCheck` theorems: **63,313 declarations**, equal to the count in the export. Only `propext`, `Classical.choice` and `Quot.sound` permitted, any other axiom a hard error | **accepted**, 13.1 s, 835 MB |
| VP ≠ VNP, full, run 1 (`scripts/full-run1`, `kchk-full.log`) | checker, offline | as below, but without `Lean.trustCompiler` | rejected on Lean's own `Init`: `Lean.reduceNat` and `Lean.reduceBool` depend on `Lean.trustCompiler`. Expected in hindsight; says nothing about the proof |
| **VP ≠ VNP, full** (`scripts/full-run2`, `kchk-full2.log`) | checker, offline | the whole export of the import closure of `NanodaCheck`: 10,823 modules, **719,961 declarations** (see "full" below). Permitted: the three standard axioms plus `Lean.trustCompiler`; its type was checked in the export itself to be `True` (`trustcheck.py`) | **accepted**, 195.6 s, 7.5 GB |
| sunflower, Z0 (`scripts/z0`, `z0.log`) | builder | smoke tests and negative controls; the two statements alone (2,096 declarations, accepted); compiling `NanodaSun` and writing the export of its closure. nanoda did not see that export in Z0 | as expected |
| **sunflower, targeted** (`scripts/z1`, `z1.log`) | builder, network reachable through the proxy | the closure of `NanodaSun.sun` and `NanodaSun.lts`: **178,480 declarations**, equal to the count in the export, of which at least 58,492 come from OpenAI's `BorderVNP` modules. Only the three standard axioms permitted, hard error. **The full import closure was not checked** | **accepted**, 22.2 min, 9.4 GB |

**What "full" means for VP ≠ VNP.** lean4export without a list of constants exports every non-internal constant of the environment (501,842 of 784,768) and everything those refer to. It skips `unsafe` declarations (714, including 8 unsafe compiler axioms such as `lcProof`) and does not start from internal names (`_private…`, `_proof_…`, `_unsafe_rec`); internal constants that nothing refers to are therefore not in the file. The file holds 719,964 declarations. `sorryAx`, `Lean.ofReduceBool` and `Lean.ofReduceNat` were in the file but not permitted; nanoda skipped them (`unpermitted_axiom_hard_error: false`) and reported exactly that list, so any declaration that used one of them (`sorry`, `native_decide`) would have failed. 719,964 − 3 = 719,961, the number nanoda reported. The export was byte-identical in both runs. lean4export v4.33.0 does not filter `partial` definitions; a probe (`scripts/probe`, `lean/Probe.lean`) found 3,800 of them, all internal.

**Negative controls and smoke test**, run in the same script before each VP ≠ VNP run and in Z0 for the sunflower, all as expected (see the logs): a one-line ill-typed definition (`def bad : Prop := Prop`) and nanoda's own test file `ProjFromProp` are rejected with a type-checker panic; a file declaring `sorryAx`, and the real export of `theorem neg_sorry : False := sorry`, are rejected as "unpermitted axiom" (with the skip setting of the full run: "depends on sorryAx which was not found"); a well-typed file is accepted; a malformed file is declined (exit 2); a duplicate declaration (parser panic) is declined; a time limit (exit 124) and SIGKILL (exit 137) are declined. In the sunflower run, timeout and signal were simulated with wrappers, so they test the classification only. **Running out of memory was not tested**: `/sys/fs/cgroup` was read-only in both containers.

**nanoda issue #94** (open). nanoda compares permitted axiom names as flattened strings, so a one-component name `«Quot.sound»` with any type, for example `False`, passes as `Quot.sound`. A fix is proposed in PR #38 but not merged at `7aa17cf`. It was ruled out separately: `expscan.py` (and in the VP ≠ VNP runs also `axscan.sh`) rebuilds every axiom name from its components and permits only `[propext]`, `[Classical, choice]`, `[Quot, sound]` (plus `[Lean, trustCompiler]` in the full run). The targeted exports contain no name with a dot inside a component; the full export contains 27 such names, all notation, none an axiom. The smoke test includes the reproducer from the issue: nanoda accepts it, as the issue says, and `expscan.py` rejects it (exit 3).

**Rebuilding with rustup: an expected warning.** `rustup-init` 1.29.3 prints 18 lines like `cargo:rerun-if-env-changed=CC` and `CFLAGS = None` after "Rust is installed now. Great!". These come from rustup itself (it calls the `cc` crate to look for a default linker without turning off its build-script output; rust-lang/rustup#5059, fixed on rustup's main branch but not in 1.29.3). `build/kchk-rustupcheck.sh` confirmed this: the strings are in the `rustup-init` binary, and a fresh install produced the same lines and byte-identical `rustc`, `cargo`, `libLLVM` and `librustc_driver` (`build/logs/kchk-rustupcheck.log`). That check accidentally created an empty `~/.rustup` in the builder, removed again with `kchk-rmrustup.sh`. Note also that the build script installs whatever `stable` is on the day; to get rustc 1.100.1 again, use `--default-toolchain 1.100.1` (which changes the script's hash).

**The rustup-init hash only rules out a damaged download.** The script checks `rustup-init` against the `.sha256` file next to it on `static.rust-lang.org`, fetched over the same connection. That catches a truncated or corrupted file. It does not protect against a compromised server or proxy, which could serve a matching pair. The same goes for the toolchain rustup then downloads. The crates are checked by cargo against the hashes in `Cargo.lock` from the nanoda repository.

**What the nanoda runs add, and their limits.** A second kernel, written independently, in another language and runtime, re-typed every declaration in the closure of each main theorem, including the links to the statements, and accepted them all, with only the three standard axioms. For VP ≠ VNP it also accepted the whole exported import closure. That makes it much less likely that a bug in Lean's C++ kernel let either proof through. It does not remove:

- **the shared front end.** lean4export runs on Lean and reads the `.olean` files with Lean's own reader. A fault or manipulation that Lean's reader passes on reaches both kernels in the same form;
- **the shared design.** nanoda deliberately follows the rules of Lean's kernel (literal arithmetic, proof irrelevance and so on). A mistake in that design, as opposed to a coding error, would most likely be shared;
- **the build environment.** The binary was built in the builder, where the build scripts of crates and `rustup-init` ran with network access, and copied to the checker by the repository owner, where its hash was checked;
- **for the sunflower: where it ran.** nanoda ran in the builder, a container with network access through the proxy (it was started under `env -i` without the proxy variables, and no credentials are present), not offline in the checker. The `.olean` files were not moved, for lack of disk space. A malicious builder or proxy could in principle have influenced the result. The builder had earlier compiled `NanodaSun` against OpenAI's modules, which runs their initializers; hashes of the toolchain, the trusted files and the OpenAI `.olean` files were taken before and after and were unchanged;
- **for the sunflower: targeted only.** Declarations of Mathlib or openai/math outside the closure of the two theorems were not checked by nanoda. That is not needed for the theorem, but it is less than for VP ≠ VNP;
- **the open nanoda issues #95 and #96**, which need a hand-crafted export file; ours were written by lean4export;
- everything listed under "What this shows, and what it does not" about statements, mathematics, logs and Mathlib.

### Erdős Problem 535 via a Left to Solve reduction (sunflower)

Files in `sunflower-openai-3344da5/erdos535/`. This uses the sunflower theorem as a lemma for another problem: Erdős Problem 535 asks for the largest subset of {1,…,N} in which no r elements have the same pairwise gcd. The formal statement checked is `Erdos535.erdos_535` and its case r = 3, `Erdos535.erdos_535.variants.first_open_case`, in google-deepmind/formal-conjectures `FormalConjectures/ErdosProblems/535.lean` at commit `9097e2f90e66d2f6244209cb1c07f7120d17ec53` (the commit Left to Solve pins), file sha256 `cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591`.

**The chain.** Four pieces, of which only the last is mine:

1. `OAI.Combinatorics.Sunflower.erdosRadoSunflower` (openai/math `3344da5`), checked as above;
2. the reduction `reductions/Erdos535.erdos_535.R2.lean` of Left to Solve (PR #3194, commit `687d0d611e4de719c00092a1045203b57a304013`, sha256 `825303cb…3efe`): from H1 (the sunflower bound for families of k-sets of naturals) and H2 (a coding of integers by sets) it proves `erdos_535`;
3. the proof of H2, `proofs/Erdos535.erdos_535.R2.H2.lean` (PR #5264, commit `a9b955dfc84389622013b4d5ba07a40467853f76`, sha256 `bac05596…32b2`);
4. `src/Bridge535.lean`, about ten lines: H1 is `erdosRadoSunflower.{0}` with α = ℕ (up to the `DecidableEq` instance behind `∩`, closed by `convert`), and `main` applies the reduction to it and to the H2 proof; `first_open_case` is `main 3`.

Files 2 and 3 were used byte for byte; they are not included here (full hashes in `erdos535/HASHES.txt` and `scripts/e535/SHA256SUMS`, which the script checks). They compile against Mathlib alone, but the reduction imports the formal-conjectures module, which is not present in the builder's workspace. So `src/FormalConjectures/ErdosProblems/535.lean` is a **substitute module** of my own with that module name: the `open` lines and the two theorem types copied word for word, with `sorry` as upstream, and `f` taken from `src/Lts535.lean`. `Lts535.lean` imports only Mathlib and states the two types as `def Statement : Prop` and `def StatementFirst : Prop`. `scripts/e535/mk.py` generated both files from the formal-conjectures file and asserts that each copied fragment occurs exactly once in the source and in the result. The reduction uses `erdos_535` only for its type (`type_of%`), so the `sorry` of the substitute is not in the proof; the checks below confirm that.

| Run | Where | What was checked | Result |
|---|---|---|---|
| `e535-r1` (`scripts/e535/e535.sh`, phase 2) | builder | hashes of toolchain, trusted files and OpenAI `.olean` files; compiles `Lts535`, the substitute, the reduction and the H2 proof against Mathlib only (no OpenAI code on the path) | exit 0, no errors, only the two expected `sorry` warnings of the substitute |
| `e535-r2` (same script, phase 3) | builder | as r1, then compiles `Bridge535` (loads OpenAI's modules, with initializers); `KernelAudit.lean` of run 3, without initializers: (9a) `Bridge535.main` has exactly the type `Erdos535.Statement`, (9b) `Bridge535.first_open_case` has exactly the type `Erdos535.StatementFirst`, (9c, negative) the substitute's `erdos_535` against `Statement` must fail; then `leanchecker` on `Bridge535`, the reduction module and the H2 module | 9a, 9b accepted, axioms computed from the constant table `propext`, `Classical.choice`, `Quot.sound`; 176,685 constants in the closure, none missing; 9c rejected (`sorryAx`) as it should; all three `leanchecker` runs exit 0; hashes before and after unchanged |
| `e535eq` (`scripts/eq/eq.sh`) | checker, offline, Lean 4.33.1, Mathlib `0df444a3` | the real formal-conjectures module at `9097e2f` against a copy of `Lts535` in another namespace (`lean/Eq535.lean`): `(type_of% @Erdos535.erdos_535) = Lts535Copy.Statement := rfl`, the same for `first_open_case`. Negative controls `Neg535r2.lean` (`r ≥ 2`) and `Neg535f4.lean` (`f 4`) differ in one line | both equalities proved by `rfl`; both negative controls fail with "Not a definitional equality" |
| `n535` (`scripts/n535/n535.sh`) | builder, network reachable through the proxy | nanoda as in Z1, on the closure of `lean/NanodaE535.lean` (`theorem main : Erdos535.Statement := Bridge535.main` and the same for `first`): **178,544 declarations**, equal to the count of `expscan.py`. Before nanoda: `sorryAx` 0 times in the export and in the closure, 0 constants from a `FormalConjectures.*` module. New negative control `lean/NegE535.lean` puts the substitute's `sorry` in the closure on purpose | **accepted**, 22.2 min, 9.4 GB; the negative control rejected (`unpermitted axiom "sorryAx"`); smoke test as in Z0; hashes before and after unchanged |

The nanoda configuration (`config/e535-8threads.json`) is the text printed in `n535.log`, written by the script's `mkcfg`.

**What this adds, and its limits.** Lean's C++ kernel (KernelAudit, leanchecker) and nanoda both accept a proof, using only the three standard axioms, of the statement `Statement`/`StatementFirst`, whose type Lean shows to be definitionally equal to that of `erdos_535`/`first_open_case` in the real formal-conjectures file. Beyond the limits listed for the sunflower and for nanoda above:

- **Two Mathlib versions.** The equality with the real file was shown under Mathlib `0df444a3` (the checker, where formal-conjectures lives); the proof was checked under `d13f23b` (the builder, where OpenAI's files live). The text of the statement is identical in all files (`mk.py` asserts it, and `Eq535.lean` contains `Lts535.lean` with only the namespace changed), but that the Mathlib notions it uses (`Finset.Icc`, `sSup` on ℕ, `Set.Pairwise`, `Nat.gcd`, `Real.log`, real powers, `Filter.atTop`) mean the same in both versions was not checked;
- **nanoda ran in the builder**, not offline, as for Z1; code of others (OpenAI's initializers when compiling `Bridge535` and `NanodaE535`, the formal-conjectures module in the checker) ran in the containers that wrote the logs;
- **the substitute module** is my own work and replaces the real module, which contains more (other variants, attributes). The real module was not loaded in the builder;
- **whether the statement says what Erdős asked** is a matter of reading. In particular, Erdős asked to "estimate" f_r(N); the formal statement takes the conjectured upper bound N^{c/log log N}. Everything rests on openai/math's unreviewed sunflower preprint.

### MathOverflow 374016 (very weak sunflowers) via a bridge (sunflower)

Files in `sunflower-openai-3344da5/mo374016/`. This also uses the sunflower theorem as a lemma. [MathOverflow question 374016](https://mathoverflow.net/questions/374016) (domotorp, 2020) asks whether every k-uniform family in which any r ≥ 3 members are *diverse* (for each 0 ≤ i ≤ r some point lies in exactly i of them) has at most C_r^k members; the question calls this "a special case of the sunflower conjecture". The formal statement checked is `OMA.S_mo_374016.main` in lefttosolve2/open-math-agents `statements/mo-374016.lean`, last changed in `4a3d0d0ed7594320c7c212c1099a85336542b8d9` (unchanged on main up to `0f5492f2c7`), sha256 `34c46d518a78d87ffd2e79c956bcf3741cbc62d5a03141f0b34714808e0dbc4b`. It imports only Mathlib.

**The chain.** `erdosRadoSunflower` (checked as above) and `src/Bridge374016.lean`, about 30 lines of my own: a sunflower with r ≥ 3 petals is never diverse, because a point in exactly two members lies in the core and hence in all members (only the case i = 2 of diversity is used). `Diverse` and the type of `main` are copied byte for byte from the statement file into the bridge and into `src/Lts374016.lean` (Mathlib only, the type as `def Statement : Prop`). No other Left to Solve file is involved.

| Run | Where | What was checked | Result |
|---|---|---|---|
| `mo374016-bridge-r1` | builder | — | exit 2 before anything ran: the queue starts scripts with `sh`, which rejects `set -o pipefail` |
| `mo374016-bridge-r2` (`scripts/bridge/mo374016-bridge-r2.sh`) | builder | hashes of toolchain, trusted files and OpenAI `.olean` files; compiles `Lts374016` (Mathlib only) and `Bridge374016` (loads OpenAI's modules, with initializers); hashes before and after | exit 0; `#print axioms`: `propext`, `Classical.choice`, `Quot.sound` |
| `mo374016-bridge-r3` (`scripts/bridge/mo374016-bridge-r3.sh`) | builder | as r2 (the bridge `.olean` is byte-identical), then `KernelAudit.lean` of run 3 without initializers: `Bridge374016.main` has exactly the type `Lts374016.Statement`; `leanchecker Bridge374016` | accepted; axioms computed from the constant table: the three above; 176,625 constants, none missing; `leanchecker` exit 0; hashes unchanged |
| `mo374eq` (`scripts/eq/eq.sh`) | checker, offline, Lean 4.33.1, Mathlib `0df444a3` | the real statement file, compiled as module `Stmt374016`, against a copy of `Lts374016` in another namespace (`lean/Eq374016.lean`): `(type_of% @OMA.S_mo_374016.main) = Lts374016Copy.Statement := rfl`. Negative controls `NegR2.lean` (`2 ≤ r`) and `NegI2.lean` (`2 ≤ i` in `Diverse`) differ in one line | proved by `rfl` (axioms `propext`, `Classical.choice`, `Quot.sound`); both negative controls fail with "Not a definitional equality" |
| `n374016` (`scripts/n374016/n374016.sh`) | builder, network reachable through the proxy | nanoda as in `n535`, on the closure of `lean/NanodaM374016.lean`: `main : Lts374016.Statement := Bridge374016.main` and `real : type_of% @OMA.S_mo_374016.main := Bridge374016.main`, where `Stmt374016` is the unchanged statement file compiled against the builder's Mathlib `d13f23b`. Before nanoda: `sorryAx` and `OMA.S_mo_374016.main` (which is `sorry`) not in the export or the closure. Negative control `lean/NegM374016.lean` puts that `sorry` in the closure on purpose | **accepted**: `Checked 178485 declarations with no errors`, equal to the count of `expscan.py`; 22.6 min, 9.3 GB; the negative control rejected (`unpermitted axiom "sorryAx"`); smoke test as in Z0; hashes before and after unchanged |

The nanoda configuration (`config/m374016-8threads.json`) is the text printed in `n374016.log`, written by the script's `mkcfg`.

**What this adds, and its limits.** Lean's C++ kernel and nanoda both accept a proof, using only the three standard axioms, of `Statement`, whose type is definitionally equal to that of `main` in the real statement file: shown by `rfl` in the checker, and in the builder under the same Mathlib as the proof (nanoda type-checks `real`, whose type is taken from the real file). So, unlike Erdős 535, the equality does not rest on two Mathlib versions. Beyond the limits listed for the sunflower and for nanoda above:

- **nanoda ran in the builder**, not offline; code of others ran in the containers that wrote the logs (OpenAI's initializers when compiling `Bridge374016` and `NanodaM374016`; the statement file in the checker and the builder);
- **the bridge is my own derivation**, not a published one;
- **whether the statement says what the question asks** is a matter of reading. Everything rests on openai/math's unreviewed sunflower preprint.

## What this shows, and what it does not

It shows, for each project, that a fresh, checksum-verified Lean kernel accepts every declaration the proof depends on, starting from an empty environment. It also shows that the main theorem has exactly the type of a statement file that imports only Mathlib (one of mine and the Left to Solve statement), and that the proof uses only the three standard axioms. These axioms were computed independently of the data stored in the `.olean` files. No initializer code from the checked projects ran during these steps (for the nanoda runs, see the previous section). That rules out declarations smuggled past the kernel during compilation (e.g. via `run_cmd`, `addDecl` or `debug.skipKernelTC`) and changes to the meaning of Mathlib notions by the checked code.

It does **not** show:

- **that the mathematics or the statements are right.** Whether these formal statements say what the sunflower conjecture or VP ≠ VNP say is a matter for human reading. So is whether a proof relies on a quirk of the formal statement;
- **anything independent of Lean's own kernel, in the steps above.** `leanchecker` and `KernelAudit` use the same C++ kernel as the compiler. A second kernel, nanoda, was run afterwards: see "Second kernel: nanoda" for what it checked and what it still shares with Lean;
- **that the logs are genuine.** The logs were written inside containers in which third-party code had run (the sunflower build compiled OpenAI's code in the same container, and the VP/VNP builds compiled Anthropic's code in the checker). The toolchain, package files, sources and my own files were verified by hash, but the system tools in those containers (bash, sha256sum) were not. Treat the logs as a record of what happened, and re-run the scripts if you need certainty;
- **that Mathlib's `.olean` files match its source.** They came from the official cache. They were re-checked by the kernel, but they were not rebuilt from source;
- **that the sunflower `.olean` files come from the source at 3344da5.** That rests on the build log. The kernel re-check reads them as data;
- **anything about priority, novelty, or the status of these results anywhere.**

## How to repeat it

The scripts were written for one particular three-container setup and contain fixed paths. To rerun them elsewhere, recreate the paths or edit copies of the scripts (which will then have different hashes).

**Sunflower: a "builder" container** with network access through an HTTP(S) proxy, and no credentials:

- Needs `bash`, `git`, `curl`, `zstd`, `unzip` and `elan`. Only the build script uses `elan`. The kernel-check scripts download their own toolchain and run it under `env -i`.
- Reachable hosts: `github.com`, `release-assets.githubusercontent.com` and `cache.mathlib.org`.
- Disk: about 55 GB for the build and 20 GB for the check.
- Memory: 48 GiB was enough for the build. 32 GB was not with 15 parallel jobs.
- The scripts read inputs from `/buildq/files/` and work in `/work`:
  - the build writes to `/work/sunflower-3344da5`;
  - the kernel checks write to `/work/kc-sunflower-3344da5` and read the build's `.olean` files from `/work/sunflower-3344da5/proj`;
  - run 3 expects `KernelAudit-run3.lean`, `LtsChallenge.lean` and `SunflowerBridge.lean` in `/buildq/files/` (here under `lean/run3/`, where `KernelAudit.lean` is the file the run 3 script copies in from `KernelAudit-run3.lean`).
- Order: build → kernel check run 2 → run 3 → run 4. Runs 3 and 4 refuse to start if the run-2 workspace has changed.
- Expected exit codes are documented at the top of each script.

**VP ≠ VNP: a "checker" container** with no network:

- Needs `bash` and coreutils; `python3` is not needed.
- Disk: about 3 GB in `/checkq/files/vpvnp` plus 0.3 GB of build output.
- Memory: the 40 GB limit was far more than needed (peak below 6 GB).
- `prep-vpvnp.sh` runs on a host with network. It expects:
  - a clone of anthropics/formal-math at `487d559` in `/work/ext/anthropic-formal-math`;
  - a Mathlib `0df444a3` package tree with built `.olean` files at `/work/open-math-agents/.oma/formal-conjectures/.lake/packages`. That is the formal-conjectures workspace of the Left to Solve tooling. Any Lake workspace pinned to Mathlib `0df444a3` with the cache fetched will do, as long as its files match `lists/deps.sha256`.
- `prep-vpvnp.sh` writes everything to `/checkq/files/vpvnp`.
- The checker must see the same package tree at the same path, and `/scratch` must be writable.
- Each run is started by a three-line request script (`scripts/*/vpvnp-*.sh`) that checks the hash of `vpvnp.sh` and then calls it.

**nanoda (both projects).**

- Build: `build/kchk-build.sh` in the builder, with network access to `static.rust-lang.org`, `index.crates.io` and `static.crates.io`, a C linker (`cc`) and at least 5 GB free on `/work`. It reads the `git archive` of nanoda_lib `7aa17cf` and the test files from `/buildq/files/kchk/` and keeps all Rust files under `/work/kchk-nanoda`. `build/prep-kchk.sh` made those inputs (and those of the VP ≠ VNP trial) on a host with network, from clones in `/work/tmp/kchk-src`. Expect the rustup lines described above.
- VP ≠ VNP: the request scripts `scripts/*/req-*.sh` start the runs in the checker. The scripts expect the binary at `/scratch/kchk/nanoda_bin-7aa17cf`, the inputs in `/checkq/files/kchk{,2,3,4}/` (lists `kchk.sha256`, `tests.sha256`, `kchk3.sha256`), the VP ≠ VNP build of `vpvnp-c` under `/scratch/vpvnp-487d559`, and Python 3 for `expscan.py`. Order: `proef` → `proef2` → `main` → `full-run2` (`full-run1` is the rejected first attempt). Disk: about 7 GB on `/scratch` for the full export.
- Sunflower: `scripts/z0/z0.sh` then `scripts/z1/z1.sh` in the builder, on the workspace of kernel check runs 2–3 (`/work/kc-sunflower-3344da5`), with inputs in `/buildq/files/z0/` (list `z0.sha256`). Each refuses to start if that workspace has changed. Disk: about 4 GB for the export; memory: nanoda used 9.4 GB.
- `ProjFromProp.ndjson` (from nanoda's `test_resources/ProjFromProp/export`) and `info-spoof94.ndjson` (the reproducer in nanoda issue #94) are not included; their hashes are in `nanoda/HASHES.txt`.

**Erdős 535 (in the builder and the checker).**

- `scripts/e535/e535.sh <round> <phase>` in the builder, on the workspace of kernel check runs 2–3 and Z0 (`/work/kc-sunflower-3344da5`); it refuses to start if that workspace, the toolchain or the OpenAI `.olean` files have changed. Inputs in `/buildq/files/e535/r<round>/`: `SHA256SUMS` and `src/` as here, plus the two Left to Solve files at the commits above, placed as `src/OMAReductions/R_Erdos535_erdos_535_R2.lean` and `src/OMAProofs/Erdos535_R2_H2.lean`. Phase 3 includes phase 2. It needs no network; KernelAudit took about 7 minutes per call.
- `scripts/eq/eq.sh` in the checker, in a formal-conjectures workspace at `9097e2f` with its Mathlib cache, with `Eq535.lean`, `Neg535r2.lean` and `Neg535f4.lean` in `/checkq/files/e535eq/`. Expected: `Eq535` exit 0, both negative files exit 1.
- `scripts/n535/n535.sh` in the builder after `e535-r2` and Z0, started by `req-n535.sh`, with `NanodaE535.lean`, `NegE535.lean` and `n535.sha256` in `/buildq/files/n535/`. Disk about 4 GB; memory: nanoda 9.4 GB, but the container's cgroup reached 90 % of its 32 GiB limit, mostly page cache.

**MathOverflow 374016 (in the builder and the checker).**

- `scripts/bridge/mo374016-bridge-r3.sh` in the builder, on the workspace of kernel check runs 2–3 (`/work/kc-sunflower-3344da5`), with `mo374016-r3-Lts374016.lean` and `mo374016-r3-Bridge374016.lean` (the files in `src/`) in `/buildq/files/`. It must be started with `bash` (see "Gaps"). No network needed; KernelAudit took about 5.5 minutes.
- `scripts/eq/eq.sh` in the checker, in the formal-conjectures workspace of the Left to Solve tooling (Lean 4.33.1, Mathlib `0df444a3`), with `Eq374016.lean`, `NegR2.lean`, `NegI2.lean`, `SUMS` and the Left to Solve file `statements/mo-374016.lean` saved as `Stmt374016.lean` in `/checkq/files/mo374eq/`; `/scratch` must be writable. Expected: `Eq374016` exit 0, both negative files exit 1.
- `scripts/n374016/n374016.sh` in the builder after `mo374016-bridge-r3`, Z0 and `e535-r2` (it checks their snapshots), started by `req-n374016.sh`, with `NanodaM374016.lean`, `NegM374016.lean`, `Stmt374016.lean` (as above) and `n374016.sha256` in `/buildq/files/n374016/`. Disk about 4 GB; memory: nanoda 9.3 GB, the container's cgroup 14.7 GB at most (29 % of its limit, which was 48 GiB in this run).

To check that the files here are the ones that ran: `sha256sum -c SHA256SUMS`. The script hashes also appear at the top of each log (`… vpvnp.sh: OK` / `Script sha256: …`).

## Inputs (referenced, not included)

| Input | Identifier |
|---|---|
| openai/math | commit `3344da59991ed94f9ba711217b29c1d760badfa6`; `lean/ComparatorChallenges/Sunflower.lean` (git blob `705241df317c3a20d8725a669973b94e5e5ac9af`); patches in `lean/patches/` (sha256 above) |
| ZIB-IOL/lemmata | commit `a2dd430f283febd755a6ee6932d0b0fdabfb330c` |
| harfe/fixed-point-theorems-lean4 | commit `770940ddf9878cf61952ed53d910b92bca841838` |
| anthropics/formal-math | commit `487d55985d80f85f6b749248c513ec43eae38336`, tree of `vp-vnp` `b076b4b081298c4e909bac3f87f0e4462d1fb2cb`; per-file sha256 in `vpvnp-anthropic-487d559/lists/src.sha256` (e.g. `Statement.lean` `f090345d…6ffd`, `Solution.lean` `97bdfbf8…4c85`) |
| lefttosolve2/open-math-agents | `statements/wp-sunflower-conjecture.lean` @ `0733c3527f3d65c19269f443a0987b6972482c3b`; `statements/wpc-vp-vs-vnp.lean` @ `a01e4efcd9e1523d2df6b109047299ce3f312321` (sha256 above); `reductions/Erdos535.erdos_535.R2.lean` @ `687d0d611e4de719c00092a1045203b57a304013`, sha256 `825303cb51b0ca376795d9fa879310fd5e1be8ab670915b4a8403fac45de3efe`; `proofs/Erdos535.erdos_535.R2.H2.lean` @ `a9b955dfc84389622013b4d5ba07a40467853f76`, sha256 `bac05596fcda984150328aa69b4ead2568553edfea233a298e7f18d8dd8532b2`; `statements/mo-374016.lean` @ `4a3d0d0ed7594320c7c212c1099a85336542b8d9` (unchanged up to `0f5492f2c7`), sha256 `34c46d518a78d87ffd2e79c956bcf3741cbc62d5a03141f0b34714808e0dbc4b` |
| google-deepmind/formal-conjectures | commit `9097e2f90e66d2f6244209cb1c07f7120d17ec53`; `FormalConjectures/ErdosProblems/535.lean`, sha256 `cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591` |
| Lean 4.34.1 | release asset `lean-4.34.1-linux.tar.zst`, sha256 `47bf4bbd78f70c2e9670598ab7124d92b6efb7330ff33e5fbb4030f6fd72e4e4`, commit `5045d0056413266e57c625dcd7c365b10e377c52` |
| Lean 4.33.1 | release asset `lean-4.33.1-linux.tar.zst`, sha256 `890afd185370f85666025b883914ab4f4b339136f8c96167b69cfb62aecaf235`, commit `819816b2e0a3bf405af45ae5c7af2491d8f5bee6`; per-file list `lists/toolchain.sha256` |
| Mathlib | `d13f23b723b8a846827a245b89c10fc7d3f11612` (sunflower), `0df444a3` (VP/VNP; per-file list `lists/deps.sha256`) |
| ammkrn/nanoda_lib | commit `7aa17cf6d5aca6a298db935f5a317076db2d1e25`; `git archive` sha256 `721efe379752d8e90583e0a32a150c421306932b1b7d211d81d4193b19ec577c`; `Cargo.lock` sha256 `b5e760944612c80f23247460dbbdfc76974274644e15aed2689652877f4ee8f2`; binary sha256 `4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f` (see `nanoda/build/BUILD-INFO.txt`) |
| leanprover/lean4export | tag `v4.33.0` = `15f6055e299ad5b89345e533cc2192f4cc00f659` (VP/VNP), tag `v4.34.0` = `076e8e57707e813375e8f9da8bf989799ace9680` (sunflower); archive and binary hashes in `nanoda/HASHES.txt` |
| Rust | rustup-init 1.29.3 (sha256 `b1c8cb14e30889e7e2999e6b69e62d9e9b9ffc0f4df8180564d306d9680e6c55`), rustc and cargo 1.100.1 |

## Files

| Path | What it is | Origin |
|---|---|---|
| `sunflower-openai-3344da5/scripts/sunflower-3344da5.sh` | build script (both build runs) | own |
| `sunflower-openai-3344da5/scripts/kernelcheck-sunflower-3344da5.sh` | kernel check, run 1 | own |
| `sunflower-openai-3344da5/scripts/kernelcheck-sunflower-3344da5-run{2,3,4}.sh` | kernel check, runs 2–4 | own |
| `sunflower-openai-3344da5/lean/build/Audit.lean`, `Bridge.lean` | statement check and bridge of the build; written to disk by the build script | own; extracted from the build script's here-documents, hash equal to the one in the build log |
| `sunflower-openai-3344da5/lean/run1-run2/KernelAudit.lean`, `KernelAuditChallenge.lean` | audit program and trusted statement, kernel check runs 1–2 | own (the challenge reproduces OpenAI's statement, see below) |
| `sunflower-openai-3344da5/lean/run3/KernelAudit.lean`, `LtsChallenge.lean`, `SunflowerBridge.lean` | extended audit program, Left to Solve statement, bridge, run 3 | own (`LtsChallenge` reproduces the Left to Solve statement) |
| `sunflower-openai-3344da5/logs/*` | complete logs and exit codes of both build runs and kernel check runs 1–4 | written by the builder |
| `vpvnp-anthropic-487d559/scripts/a2/` | `vpvnp.sh` and request as run for A2 (probably also B3, see "Gaps"); `prep-vpvnp.sh` version for A1/B/A2 | own; reconstructed (see "Gaps") |
| `vpvnp-anthropic-487d559/scripts/c/` | `vpvnp.sh`, request and `prep-vpvnp.sh` as run for C | own |
| `vpvnp-anthropic-487d559/scripts/templates/` | the three unfilled versions of `vpvnp.sh` (`f6ef0cf3`: A1; `368a0807`: B/A2; `c1d997cf`: C) | own |
| `vpvnp-anthropic-487d559/lean/` | `LtsChallenge`, `LtsBridge`, `LtsBridgeMain`, `PermChallenge`, `AxiomsReport`, `KernelAudit` (as used in C), `KernelAudit.lean.a41bcacc` (the version in the own-file list of A2; present there, not used by A2), `vpvnp-ax.lean` (B4) | own (`LtsChallenge` and `PermChallenge` reproduce third-party statements) |
| `vpvnp-anthropic-487d559/lists/` | hash lists; `own.sha256` is the own-file list of C, `own-a2.sha256` that of A2 (reconstructed) | own |
| `vpvnp-anthropic-487d559/logs/*` | complete logs and exit codes of all checker runs | written by the checker |
| `*/nanoda/build/` | nanoda build script, rustup check and clean-up scripts, `prep-kchk.sh`, request scripts, own smoke-test files, `BUILD-INFO.txt`, build logs. Identical in both folders | own; logs written by the builder |
| `*/nanoda/HASHES.txt` | hashes of the binary, lean4export, exports and own `.olean` files, with the log each value comes from | own |
| `*/nanoda/config/` | nanoda configuration of the main runs | own; reconstructed from the scripts, hash or text equal to the log |
| `*/nanoda/tests/` | own small export files for the smoke test and negative controls; `vpvnp…/nanoda/tests/trustcheck/` tests `trustcheck.py` | own |
| `*/nanoda/tools/` | `expscan.py` (counts declarations, checks axioms per name component and the links to the statements), `axscan.sh`, `trustcheck.py`, `zcount.py` | own |
| `vpvnp-anthropic-487d559/nanoda/lean/` | `NanodaCheck.lean` (links the six theorems to their statements), `Neg.lean` (negative control), `Probe.lean` (counts constants, axioms, `partial`) | own |
| `vpvnp-anthropic-487d559/nanoda/scripts/` | checker scripts per run, with request scripts and input lists | own |
| `vpvnp-anthropic-487d559/nanoda/logs/` | logs and exit codes of the trial, main and full runs and of the probes | written by the checker |
| `sunflower-openai-3344da5/nanoda/lean/` | `NanodaSun.lean` (links the theorem and the bridge to their statements), `Neg.lean`, `ZClosure.lean` (computes the closure from the constant table, for counting per module group) | own |
| `sunflower-openai-3344da5/nanoda/scripts/` | `z0/` and `z1/` with request scripts and the input list | own |
| `sunflower-openai-3344da5/nanoda/logs/` | logs and exit codes of Z0 and Z1 | written by the builder |
| `sunflower-openai-3344da5/erdos535/src/` | `Bridge535.lean` (the bridge), `Lts535.lean` (the statement, Mathlib only), `FormalConjectures/ErdosProblems/535.lean` (the substitute module) | own (`Lts535` and the substitute reproduce the formal-conjectures statement) |
| `sunflower-openai-3344da5/erdos535/lean/` | `NanodaE535.lean` (links the bridge to the statements for nanoda), `NegE535.lean` (negative control), `Eq535.lean`, `Neg535r2.lean`, `Neg535f4.lean` (equality with the real module, checker) | own (the last three reproduce the formal-conjectures statement) |
| `sunflower-openai-3344da5/erdos535/scripts/` | `e535/` (builder script, input list, `mk.py`), `eq/` (checker script), `n535/` (nanoda script, request, input list) | own |
| `sunflower-openai-3344da5/erdos535/config/` | nanoda configuration of `n535` | own; text as printed in the log |
| `sunflower-openai-3344da5/erdos535/logs/` | logs and exit codes of `e535-r1`, `e535-r2`, `n535` (builder) and `e535eq` (checker) | written by the builder and the checker |
| `sunflower-openai-3344da5/erdos535/HASHES.txt` | hashes of the third-party inputs, `.olean` files and exports, with the log each value comes from | own |
| `sunflower-openai-3344da5/mo374016/src/` | `Bridge374016.lean` (the bridge), `Lts374016.lean` (the statement, Mathlib only) | own (both reproduce the Left to Solve statement) |
| `sunflower-openai-3344da5/mo374016/lean/` | `NanodaM374016.lean` (links the bridge to the own and the real statement for nanoda), `NegM374016.lean` (negative control), `Eq374016.lean`, `NegR2.lean`, `NegI2.lean` (equality with the real statement file, checker) | own (the last three reproduce the Left to Solve statement) |
| `sunflower-openai-3344da5/mo374016/scripts/` | `bridge/` (builder scripts of rounds 2 and 3), `eq/` (checker script and input list), `n374016/` (nanoda script, request, input list) | own |
| `sunflower-openai-3344da5/mo374016/config/` | nanoda configuration of `n374016` | own; text as printed in the log |
| `sunflower-openai-3344da5/mo374016/logs/` | logs and exit codes of `mo374016-bridge-r1`–`r3`, `n374016` (builder) and `mo374eq` (checker) | written by the builder and the checker |
| `sunflower-openai-3344da5/mo374016/HASHES.txt` | hashes of the third-party inputs, `.olean` files and exports, with the log each value comes from | own |

## Gaps

- The `vpvnp.sh` actually run by A1, B1, B2 and B3, and the B-round and B4 request scripts, were overwritten and are not included. A1's log lost its first lines to a script bug (`tee /dev/stderr` reopened the log), so its script hash was never recorded. B3 very probably ran the same file as A2 (`c8ec1c18…`), but no log or note records its hash. The intermediate `LtsBridge.lean` versions of B1 and B2 were not kept; their compile errors are in the logs.
- Four files were overwritten after use and **reconstructed** from the template and the hash lists: `scripts/a2/vpvnp.sh`, `scripts/a2/vpvnp-a2.sh`, `scripts/a2/prep-vpvnp.sh` and `lists/own-a2.sha256`. Each matches the SHA-256 recorded at the time: `c8ec1c18…f3b7` in full, `7beb03c4…`, `cc078b90…` in full, and the value of `OWN_LIST_SHA` inside `c8ec1c18…`. They are therefore byte-identical to the originals.
- The sunflower request scripts (the two-line wrappers in the build queue) were not kept; each log starts with the hash check they performed.
- The list of `.olean` checksums for the sunflower check (`untrusted-oleans.sha256`, sha256 `37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d`) stayed inside the builder and is not included.
- nanoda: `scripts/proef2/kchk-nanoda.sh` is the script that ran (`acc3523807141cf29cfeccd37a68fc858d802ef7637f38ebe489c9d6afba3c79`) with one change: a personal name in the comment on line 3 was replaced. All other lines are unchanged, but that cannot be checked by hash here.
- nanoda: the request scripts of the full runs and the probes were not kept, and neither was the script of the failed probe `kchk-probe2` (`/usr/bin/time` missing; `scripts/probe/probe.sh` is the version of `kchk-probe3`). An earlier probe attempt failed because the queue runs `sh`; no log of it is present. Run 1 of the full check used a script that was overwritten in the queue by run 2; the copy here is the one kept on the preparing host, with the hash in the log (`b8e707ee…`).
- nanoda: the hash of the 4.34.1 export of `neg_sorry` in Z0 was not logged. Which declaration took the last four minutes of the sunflower run is not known: nanoda does not report progress.
- nanoda: the exports themselves (up to 6.4 GB) are not included; the hashes are.
- Erdős 535: the request scripts of `e535-r1`, `e535-r2` and `e535eq` were not kept (each log starts with the hash checks the script itself performed). The hash of `mk.py` at the time it ran was not recorded; its output files are checked by `SHA256SUMS`. One earlier version of `mk.py` stopped on an over-strict assertion (it required the block with `f` also in the substitute); only the assertion changed. The first versions of `Neg535r2.lean` and `Neg535f4.lean` were identical to `Eq535.lean` because of a broken `sed`; this was seen before sending, and the checker saw only the files here.
- MathOverflow 374016: the script of round 1 (`mo374016-bridge-r1`) was overwritten and is not included; it failed before running anything, because the queue starts scripts with `sh`, which rejects `set -o pipefail` (its whole log is that one error line). Rounds 2 and 3 were started through a small wrapper that checked the script's hash and called `bash`; those wrappers and the request scripts of `mo374eq` were not kept (each log starts with the hash checks the script performed). The round-2 script differs from round 3 only in its round number and in skipping the audit phase.

## Third-party material

Several of my files reproduce formal statements of others word for word. All sources are licensed under the Apache License 2.0. Each excerpt is attributed and its change described here, as section 4 of that licence requires; see also `NOTICE`.

| File | Reproduces | Change |
|---|---|---|
| `sunflower-openai-3344da5/lean/run1-run2/KernelAuditChallenge.lean`, and the same text inside `scripts/sunflower-3344da5.sh` (`Audit.lean`) and `scripts/kernelcheck-sunflower-3344da5{,-run2}.sh` | the statement in openai/math `lean/ComparatorChallenges/Sunflower.lean` @ `3344da5` (Copyright OpenAI, Apache-2.0) | stated as a `def … : Prop` over all `r` in a new namespace |
| `sunflower-openai-3344da5/lean/run3/LtsChallenge.lean`; the theorem type in `SunflowerBridge.lean` and `lean/build/Bridge.lean` | the type of `main` in lefttosolve2/open-math-agents `statements/wp-sunflower-conjecture.lean` @ `0733c352` (Apache-2.0) | `theorem … := by sorry` turned into `def Statement : Prop`; new namespace |
| `vpvnp-anthropic-487d559/lean/LtsChallenge.lean` | the whole of `statements/wpc-vp-vs-vnp.lean` @ `a01e4efc` (Apache-2.0), itself adapted from openai/math `lean/ComparatorChallenges/VPVNP.lean` @ `3344da5` (Copyright OpenAI, Apache-2.0) as its header states | `theorem main :` → `def Statement : Prop :=`, `:= by sorry` removed |
| `sunflower-openai-3344da5/erdos535/src/Lts535.lean`, `src/FormalConjectures/ErdosProblems/535.lean`, `lean/Eq535.lean`, `lean/Neg535r2.lean`, `lean/Neg535f4.lean` | the `open` lines, the definition of `f` with its docstring, and the types of `erdos_535` and `erdos_535.variants.first_open_case` from google-deepmind/formal-conjectures `FormalConjectures/ErdosProblems/535.lean` @ `9097e2f` (Copyright 2026 The Formal Conjectures Authors, Apache-2.0) | `theorem … := by sorry` turned into `def Statement : Prop` / `def StatementFirst : Prop` (substitute: kept as theorems with `sorry`, without `f`); new namespace in `Eq535`; the two negative files change one line each |
| `sunflower-openai-3344da5/mo374016/src/Lts374016.lean`, the definition `Diverse` and the theorem type in `src/Bridge374016.lean`, `lean/Eq374016.lean`, `lean/NegR2.lean`, `lean/NegI2.lean` | the definition `Diverse` with its docstring and the type of `main` in lefttosolve2/open-math-agents `statements/mo-374016.lean` @ `4a3d0d0e` (Apache-2.0) | `theorem … := by sorry` turned into `def Statement : Prop` (in the bridge: proved as `theorem main`); new namespaces; the two negative files change one line each |
| `vpvnp-anthropic-487d559/lean/PermChallenge.lean` | `Computes`, `perm`, `Beyond` from anthropics/formal-math `vp-vnp/Statement.lean` and the type of `permanent_over_real` from `vp-vnp/Solution.lean` @ `487d559` (Copyright 2026 Anthropic, PBC, Apache-2.0) | new namespace; `PermanentOverReal` stated as a `def` |

The scripts also embed a `lake-manifest.json` listing the package pins of openai/math's `lean/lake-manifest.json`. The logs quote the names of third-party modules and the compiler messages produced while building them. The nanoda folders contain no third-party source, export or binary: nanoda_lib (including its `Cargo.lock` and test file), lean4export and the nanoda binary are referenced by commit and hash only. The build log lists the crate names and versions cargo downloaded and the names of nanoda's own unit tests.

## License

My own files in this repository (scripts, Lean files, hash lists) are licensed under the Apache License, Version 2.0 (see `LICENSE`); the excerpts listed above remain under the terms of their sources. The logs are machine output and are provided under the same terms.
