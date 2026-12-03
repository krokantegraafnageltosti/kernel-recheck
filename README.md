# Independent kernel re-check of two claimed Lean proofs

This repository holds the scripts, my own Lean files and the complete logs of an independent re-check of two machine-checked Lean 4 proofs published by AI labs:

| Folder | Proof re-checked | Pinned at |
|---|---|---|
| `sunflower-openai-3344da5/` | `OAI.Combinatorics.Sunflower.erdosRadoSunflower` (Erdős–Rado sunflower conjecture) from [openai/math](https://github.com/openai/math) | commit `3344da59991ed94f9ba711217b29c1d760badfa6` |
| `vpvnp-anthropic-487d559/` | `Solution.separation` and the other main theorems of the `vp-vnp` project ("VP ≠ VNP over every field") from [anthropics/formal-math](https://github.com/anthropics/formal-math) | commit `487d55985d80f85f6b749248c513ec43eae38336` |

In both cases the proof was also connected, through a small bridge file of my own, to the formal statement of the same problem on [Left to Solve](https://lefttosolve.com) (repository [lefttosolve2/open-math-agents](https://github.com/lefttosolve2/open-math-agents)).

**No source code, patch, PDF or compiled file of the original authors is included here.** Every third-party input is referenced by commit and hash (see "Inputs" below). The small statement excerpts that my own files reproduce word for word are listed under "Third-party material".

**How this was done.** The work was done in December 2026 by an AI agent (Claude Code, running on an Anthropic Claude model) under the supervision of the repository owner, who approved each step. The scripts, the Lean files in this repository and the bridge proofs were written by the agent. Note that one of the two proofs checked here was published by Anthropic, the company that makes the model that did the checking. Weigh that as you see fit; the procedure is meant to be repeatable by anyone without trusting the agent.

The scripts' comments and log messages are in Dutch. The files are published byte for byte as they were run, because their SHA-256 hashes were posted earlier in public notes; they have not been translated or edited.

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

## What this shows, and what it does not

It shows, for each project, that a fresh, checksum-verified Lean kernel accepts every declaration the proof depends on, starting from an empty environment. It also shows that the main theorem has exactly the type of a statement file that imports only Mathlib (one of mine and the Left to Solve statement), and that the proof uses only the three standard axioms. These axioms were computed independently of the data stored in the `.olean` files. No initializer code from the checked projects ran during these steps. That rules out declarations smuggled past the kernel during compilation (e.g. via `run_cmd`, `addDecl` or `debug.skipKernelTC`) and changes to the meaning of Mathlib notions by the checked code.

It does **not** show:

- **that the mathematics or the statements are right.** Whether these formal statements say what the sunflower conjecture or VP ≠ VNP say is a matter for human reading. So is whether a proof relies on a quirk of the formal statement;
- **anything independent of Lean's own kernel.** `leanchecker` and `KernelAudit` use the same C++ kernel as the compiler. No second kernel (e.g. nanoda) was run;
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

To check that the files here are the ones that ran: `sha256sum -c SHA256SUMS`. The script hashes also appear at the top of each log (`… vpvnp.sh: OK` / `Script sha256: …`).

## Inputs (referenced, not included)

| Input | Identifier |
|---|---|
| openai/math | commit `3344da59991ed94f9ba711217b29c1d760badfa6`; `lean/ComparatorChallenges/Sunflower.lean` (git blob `705241df317c3a20d8725a669973b94e5e5ac9af`); patches in `lean/patches/` (sha256 above) |
| ZIB-IOL/lemmata | commit `a2dd430f283febd755a6ee6932d0b0fdabfb330c` |
| harfe/fixed-point-theorems-lean4 | commit `770940ddf9878cf61952ed53d910b92bca841838` |
| anthropics/formal-math | commit `487d55985d80f85f6b749248c513ec43eae38336`, tree of `vp-vnp` `b076b4b081298c4e909bac3f87f0e4462d1fb2cb`; per-file sha256 in `vpvnp-anthropic-487d559/lists/src.sha256` (e.g. `Statement.lean` `f090345d…6ffd`, `Solution.lean` `97bdfbf8…4c85`) |
| lefttosolve2/open-math-agents | `statements/wp-sunflower-conjecture.lean` @ `0733c3527f3d65c19269f443a0987b6972482c3b`; `statements/wpc-vp-vs-vnp.lean` @ `a01e4efcd9e1523d2df6b109047299ce3f312321` (sha256 above) |
| Lean 4.34.1 | release asset `lean-4.34.1-linux.tar.zst`, sha256 `47bf4bbd78f70c2e9670598ab7124d92b6efb7330ff33e5fbb4030f6fd72e4e4`, commit `5045d0056413266e57c625dcd7c365b10e377c52` |
| Lean 4.33.1 | release asset `lean-4.33.1-linux.tar.zst`, sha256 `890afd185370f85666025b883914ab4f4b339136f8c96167b69cfb62aecaf235`, commit `819816b2e0a3bf405af45ae5c7af2491d8f5bee6`; per-file list `lists/toolchain.sha256` |
| Mathlib | `d13f23b723b8a846827a245b89c10fc7d3f11612` (sunflower), `0df444a3` (VP/VNP; per-file list `lists/deps.sha256`) |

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

## Gaps

- The `vpvnp.sh` actually run by A1, B1, B2 and B3, and the B-round and B4 request scripts, were overwritten and are not included. A1's log lost its first lines to a script bug (`tee /dev/stderr` reopened the log), so its script hash was never recorded. B3 very probably ran the same file as A2 (`c8ec1c18…`), but no log or note records its hash. The intermediate `LtsBridge.lean` versions of B1 and B2 were not kept; their compile errors are in the logs.
- Four files were overwritten after use and **reconstructed** from the template and the hash lists: `scripts/a2/vpvnp.sh`, `scripts/a2/vpvnp-a2.sh`, `scripts/a2/prep-vpvnp.sh` and `lists/own-a2.sha256`. Each matches the SHA-256 recorded at the time: `c8ec1c18…f3b7` in full, `7beb03c4…`, `cc078b90…` in full, and the value of `OWN_LIST_SHA` inside `c8ec1c18…`. They are therefore byte-identical to the originals.
- The sunflower request scripts (the two-line wrappers in the build queue) were not kept; each log starts with the hash check they performed.
- The list of `.olean` checksums for the sunflower check (`untrusted-oleans.sha256`, sha256 `37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d`) stayed inside the builder and is not included.

## Third-party material

Three of my files reproduce formal statements of others word for word. All three sources are licensed under the Apache License 2.0. Each excerpt is attributed and its change described here, as section 4 of that licence requires; see also `NOTICE`.

| File | Reproduces | Change |
|---|---|---|
| `sunflower-openai-3344da5/lean/run1-run2/KernelAuditChallenge.lean`, and the same text inside `scripts/sunflower-3344da5.sh` (`Audit.lean`) and `scripts/kernelcheck-sunflower-3344da5{,-run2}.sh` | the statement in openai/math `lean/ComparatorChallenges/Sunflower.lean` @ `3344da5` (Copyright OpenAI, Apache-2.0) | stated as a `def … : Prop` over all `r` in a new namespace |
| `sunflower-openai-3344da5/lean/run3/LtsChallenge.lean`; the theorem type in `SunflowerBridge.lean` and `lean/build/Bridge.lean` | the type of `main` in lefttosolve2/open-math-agents `statements/wp-sunflower-conjecture.lean` @ `0733c352` (Apache-2.0) | `theorem … := by sorry` turned into `def Statement : Prop`; new namespace |
| `vpvnp-anthropic-487d559/lean/LtsChallenge.lean` | the whole of `statements/wpc-vp-vs-vnp.lean` @ `a01e4efc` (Apache-2.0), itself adapted from openai/math `lean/ComparatorChallenges/VPVNP.lean` @ `3344da5` (Copyright OpenAI, Apache-2.0) as its header states | `theorem main :` → `def Statement : Prop :=`, `:= by sorry` removed |
| `vpvnp-anthropic-487d559/lean/PermChallenge.lean` | `Computes`, `perm`, `Beyond` from anthropics/formal-math `vp-vnp/Statement.lean` and the type of `permanent_over_real` from `vp-vnp/Solution.lean` @ `487d559` (Copyright 2026 Anthropic, PBC, Apache-2.0) | new namespace; `PermanentOverReal` stated as a `def` |

The scripts also embed a `lake-manifest.json` listing the package pins of openai/math's `lean/lake-manifest.json`. The logs quote the names of third-party modules and the compiler messages produced while building them.

## License

My own files in this repository (scripts, Lean files, hash lists) are licensed under the Apache License, Version 2.0 (see `LICENSE`); the excerpts listed above remain under the terms of their sources. The logs are machine output and are provided under the same terms.
