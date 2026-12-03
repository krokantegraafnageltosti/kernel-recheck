#!/usr/bin/env bash
# kernelcheck-sunflower-3344da5 (run 2): onafhankelijke kernelcontrole van de build
# van openai/math @ 3344da5 (OAI.Combinatorics.Sunflower.FixedBase).
# Draait in de bouwer. Voert geen code van openai/math of de pakketten uit:
# de .olean-bestanden van de oude build worden alleen als gegevens gelezen
# (leanchecker en KernelAudit importeren met loadExts := false, dus zonder
# initializers). Toolchain en Mathlib komen vers en los van de oude build.
set -uo pipefail

# ---- instellingen ----------------------------------------------------------
OLD=/work/sunflower-3344da5/proj          # werkmap van de oude build (alleen lezen)
KC=/work/kc-sunflower-3344da5             # alles van deze controle
TC_URL=https://github.com/leanprover/lean4/releases/download/v4.34.1/lean-4.34.1-linux.tar.zst
TC_SHA256=47bf4bbd78f70c2e9670598ab7124d92b6efb7330ff33e5fbb4030f6fd72e4e4   # GitHub-digest van het release-asset, opgevraagd 2026-12-02
MATHLIB_REV=d13f23b723b8a846827a245b89c10fc7d3f11612
TARGET=OAI.Combinatorics.Sunflower.FixedBase
THEOREM=OAI.Combinatorics.Sunflower.erdosRadoSunflower
CHECK_TIMEOUT=16h       # leanchecker --fresh, single-threaded
FULL_MATHLIB=0          # 1 = daarna ook `leanchecker --fresh Mathlib` (heel Mathlib, ±15-40 min)
EXTRA_FREE_GB=25        # bovenop de grootte van de gekopieerde .olean-bestanden

TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted          # vertrouwde Lake-werkmap: alleen Mathlib + eigen bestanden
UT=$KC/untrusted        # gekopieerde .olean-bestanden van de oude build

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $*"; exit "${2:-1}"; }
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done; echo; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1; du -sh "$KC" 2>/dev/null || true' EXIT

# Schone omgeving: geen elan, geen oude HOME of caches, alleen de verse toolchain.
mkdir -p "$KC/home" "$KC/dl" "$KC/toolchain"
# Alleen `run` (de stappen die iets ophalen) krijgt de proxyvariabelen van de
# bouwer mee; de env -i-aanroepen van stap 4-6 blijven zonder netwerk.
PROXY_ENV=()
for v in HTTPS_PROXY HTTP_PROXY https_proxy http_proxy NO_PROXY; do
  [[ -n ${!v:-} ]] && PROXY_ENV+=("$v=${!v}")
done
echo "proxyvariabelen voor run: ${PROXY_ENV[*]%%=*}"
run() { env -i HOME="$KC/home" PATH="$TC/bin:/usr/local/bin:/usr/bin:/bin" \
          LANG=C.UTF-8 MATHLIB_CACHE_DIR="$KC/mathlib-cache" LEAN_PATH="${LEAN_PATH_KC:-}" \
          LEAN_ABORT_ON_PANIC=1 "${PROXY_ENV[@]}" "$@"; }
timed() { if [[ -x /usr/bin/time ]]; then /usr/bin/time -v "$@"; else time "$@"; fi; }

# ---- 0. omgeving -----------------------------------------------------------
stamp "0 omgeving"
uname -srm; echo "cpu: $(nproc)"; mem
grep -E 'MemTotal|MemAvailable' /proc/meminfo
df -h /work | tail -1
git --version; curl --version | head -1; command -v zstd unzip || true
[[ -d $OLD/.lake/build/lib/lean/OAI ]] || fail "oude build niet gevonden in $OLD" 23
old_kb=$(du -sk "$OLD/.lake/build/lib/lean" | cut -f1)
echo "oude build-uitvoer (.lake/build/lib/lean): $(( old_kb / 1048576 )) GB"
free_gb=$(df -BG --output=avail /work | tail -1 | tr -dc 0-9)
need_gb=$(( old_kb / 1048576 + EXTRA_FREE_GB ))
(( free_gb >= need_gb )) || fail "$free_gb GB vrij, $need_gb GB nodig" 21

# ---- 1. verse toolchain, met controle van de checksum ----------------------
stamp "1 toolchain Lean 4.34.1 (zonder elan)"
if [[ ! -x $TC/bin/leanchecker ]]; then
  curl -fsSL --retry 3 -o "$KC/dl/lean.tar.zst" "$TC_URL" || fail "download toolchain mislukt" 20
  echo "$TC_SHA256  $KC/dl/lean.tar.zst" | sha256sum -c - || fail "checksum toolchain klopt niet" 20
  command -v zstd >/dev/null || fail "zstd ontbreekt in de bouwer" 20
  tar --use-compress-program=zstd -xf "$KC/dl/lean.tar.zst" -C "$KC/toolchain" || fail "uitpakken mislukt" 20
fi
run lean --version; run lake --version
ls -l "$TC/bin/leanchecker" || fail "leanchecker zit niet in de toolchain" 20
sha256sum "$TC/bin/lean" "$TC/bin/leanchecker" "$TC/bin/lake"

# ---- 2. vertrouwde werkmap: Mathlib vers uit de officiële cache ------------
stamp "2 vertrouwde werkmap $TR"
mkdir -p "$TR"
cd "$TR" || fail "cd $TR" 1
echo "leanprover/lean4:v4.34.1" > lean-toolchain
cat > lakefile.toml <<'EOF'
name = "kernelaudit"
fixedToolchain = true

[[require]]
name = "mathlib"
git = "https://github.com/leanprover-community/mathlib4.git"
rev = "d13f23b723b8a846827a245b89c10fc7d3f11612"

[[lean_lib]]
name = "KernelAuditChallenge"
roots = ["KernelAuditChallenge"]
EOF
cat > lake-manifest.json <<'EOF'
{
 "version": "1.2.0",
 "packagesDir": ".lake/packages",
 "packages": [
  {
   "url": "https://github.com/leanprover-community/mathlib4.git",
   "type": "git",
   "subDir": null,
   "scope": "",
   "rev": "d13f23b723b8a846827a245b89c10fc7d3f11612",
   "name": "mathlib",
   "manifestFile": "lake-manifest.json",
   "inputRev": "d13f23b723b8a846827a245b89c10fc7d3f11612",
   "inherited": false,
   "configFile": "lakefile.lean"
  },
  {
   "url": "https://github.com/leanprover-community/plausible",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "118aa17ee84656b8bd727fef7c458ee8c833385c",
   "name": "plausible",
   "manifestFile": "lake-manifest.json",
   "inputRev": "main",
   "inherited": true,
   "configFile": "lakefile.toml"
  },
  {
   "url": "https://github.com/leanprover-community/LeanSearchClient",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "ddf04cf3949fa556442341e87d47f9f6e6074707",
   "name": "LeanSearchClient",
   "manifestFile": "lake-manifest.json",
   "inputRev": "main",
   "inherited": true,
   "configFile": "lakefile.toml"
  },
  {
   "url": "https://github.com/leanprover-community/import-graph",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "e928b72544873815af278d38681b31c0293588e3",
   "name": "importGraph",
   "manifestFile": "lake-manifest.json",
   "inputRev": "main",
   "inherited": true,
   "configFile": "lakefile.toml"
  },
  {
   "url": "https://github.com/leanprover-community/ProofWidgets4",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "106ff4fafc74ef4ac99d81dbf3ab399118f497a5",
   "name": "proofwidgets",
   "manifestFile": "lake-manifest.json",
   "inputRev": "main",
   "inherited": true,
   "configFile": "lakefile.lean"
  },
  {
   "url": "https://github.com/leanprover-community/aesop",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "355695d523e41d0554926416cba2a2b3544fbbc9",
   "name": "aesop",
   "manifestFile": "lake-manifest.json",
   "inputRev": "master",
   "inherited": true,
   "configFile": "lakefile.toml"
  },
  {
   "url": "https://github.com/leanprover-community/quote4",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "6a489d9af5d0c47e5b259e2e8bcdfc1811b5a259",
   "name": "Qq",
   "manifestFile": "lake-manifest.json",
   "inputRev": "master",
   "inherited": true,
   "configFile": "lakefile.toml"
  },
  {
   "url": "https://github.com/leanprover-community/batteries",
   "type": "git",
   "subDir": null,
   "scope": "leanprover-community",
   "rev": "f2effa3d803fda822b1f97b806c47cf2adfbcbc2",
   "name": "batteries",
   "manifestFile": "lake-manifest.json",
   "inputRev": "main",
   "inherited": true,
   "configFile": "lakefile.toml"
  },
  {
   "url": "https://github.com/leanprover/lean4-cli",
   "type": "git",
   "subDir": null,
   "scope": "leanprover",
   "rev": "e92c9f15fdfacc8536f31cfb3b7ad26c3c8cd204",
   "name": "Cli",
   "manifestFile": "lake-manifest.json",
   "inputRev": "v4.34.0",
   "inherited": true,
   "configFile": "lakefile.toml"
  }
 ],
 "name": "kernelaudit",
 "lakeDir": ".lake",
 "fixedToolchain": true
}
EOF
cat > KernelAuditChallenge.lean <<'EOF'
import Mathlib

/-!
Vertrouwde formulering voor KernelAudit. Importeert alleen Mathlib.
Letterlijk de uitspraak uit openai/math `lean/ComparatorChallenges/Sunflower.lean`
(zoals in `Audit.lean` van de build), maar als `def` over alle r.
-/

open scoped Classical

universe u

namespace KernelAuditChallenge

def Statement.{v} : Prop :=
  ∀ r : ℕ, 3 ≤ r →
    ∃ C : ℕ, 1 ≤ C ∧ ∀ (k : ℕ) (α : Type v) (F : Finset (Finset α)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
      ∃ G ⊆ F, G.card = r ∧ ∃ K : Finset α,
        ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = K

end KernelAuditChallenge

EOF
cat > KernelAudit.lean <<'EOF'
/-
KernelAudit: onafhankelijke controle van één stelling, zonder initializers
van geïmporteerde modules uit te voeren (`loadExts := false`).

Gebruik: lean --run KernelAudit.lean <ChallengeModule> <SolutionModule>
           <StatementDef> <TheoremName> <niet-vertrouwd-prefix>...

1. Importeert ChallengeModule (vertrouwd) en SolutionModule (niet vertrouwd).
2. Laat de kernel `KernelAudit.check : StatementDef.{u} := TheoremName.{u}`
   toevoegen: de stelling heeft dus het type van de vertrouwde formulering.
3. Loopt zelf de afhankelijkheden van TheoremName af via de constanten-tabel
   en somt de axioma's op. De voorberekende axiomalijsten in de .olean-bestanden
   (`#print axioms` gebruikt die) worden niet gebruikt.
4. Controleert dat geen constante in de formulering uit een niet-vertrouwd
   prefix komt.
Exitcode 0 alleen als alles klopt en de axioma's binnen de toegestane drie vallen.
-/
import Lean
open Lean

def allowed : List Name := [``propext, ``Classical.choice, ``Quot.sound]

/-- Alle constanten die `c` (transitief) gebruikt, via de constanten-tabel. -/
partial def closure (env : Environment) (root : Name) : IO (NameSet × NameSet) := do
  let mut seen : NameSet := {}
  let mut missing : NameSet := {}
  let mut todo : Array Name := #[root]
  while h : todo.size > 0 do
    let c := todo.back
    todo := todo.pop
    if seen.contains c then continue
    seen := seen.insert c
    let some ci := env.constants.find? c | missing := missing.insert c; continue
    let mut es : Array Expr := #[ci.type]
    match ci with
    | .defnInfo v   => es := es.push v.value
    | .thmInfo v    => es := es.push v.value
    | .opaqueInfo v => es := es.push v.value
    | .inductInfo v => todo := todo ++ v.ctors.toArray
    | .ctorInfo v   => todo := todo.push v.induct
    | .recInfo v    => for r in v.rules do es := es.push r.rhs
    | _ => pure ()
    for e in es do
      todo := todo ++ e.getUsedConstants
  return (seen, missing)

def moduleOf (env : Environment) (c : Name) : Name :=
  match env.getModuleIdxFor? c with
  | some i => env.header.moduleNames[i.toNat]!
  | none => `«(geen module)»

unsafe def main (args : List String) : IO UInt32 := do
  let challenge :: solution :: stmt :: thm :: untrusted := args
    | IO.eprintln "gebruik: <Challenge> <Solution> <StatementDef> <Theorem> <prefix>..."; return 2
  let (challenge, solution, stmt, thm) :=
    (challenge.toName, solution.toName, stmt.toName, thm.toName)
  let untrusted := untrusted.map String.toName
  initSearchPath (← findSysroot)
  Lean.withImportModules #[{module := challenge}, {module := solution}] {} fun env => do
    IO.println s!"modules geïmporteerd: {env.header.moduleNames.size}"
    -- 2. formulering
    let some sci := env.constants.find? stmt | throw <| .userError s!"{stmt} niet gevonden"
    let some tci := env.constants.find? thm | throw <| .userError s!"{thm} niet gevonden"
    IO.println s!"formulering {stmt} uit module {moduleOf env stmt}, universes {sci.levelParams}"
    IO.println s!"stelling {thm} uit module {moduleOf env thm}, universes {tci.levelParams}"
    let us := sci.levelParams
    if us.length != tci.levelParams.length then
      throw <| .userError "aantal universe-parameters verschilt"
    let lvls := us.map Level.param
    let decl := Declaration.thmDecl {
      name := `KernelAudit.check, levelParams := us
      type := mkConst stmt lvls, value := mkConst thm lvls }
    match env.toKernelEnv.addDeclCore 0 0 decl (cancelTk? := none) with
    | .ok _ => IO.println s!"KERNEL: {thm} heeft het type {stmt} (geaccepteerd)"
    | .error e =>
      IO.println s!"KERNEL WEIGERT: {(← (e.toMessageData {}).toString)}"
      throw <| .userError "formulering komt niet overeen"
    -- 4. formulering alleen uit vertrouwde modules
    let (sClos, sMiss) ← closure env stmt
    let mut bad := #[]
    for c in sClos do
      let m := moduleOf env c
      if untrusted.any (·.isPrefixOf m) then bad := bad.push (c, m)
    IO.println s!"formulering gebruikt {sClos.size} constanten; ontbrekend: {sMiss.toList}; uit niet-vertrouwde modules: {bad.toList}"
    unless bad.isEmpty && sMiss.isEmpty do throw <| .userError "formulering niet zuiver"
    -- 3. eigen axiomaberekening
    let (clos, miss) ← closure env thm
    let axs := clos.toList.filter fun c => match env.constants.find? c with
      | some (.axiomInfo _) => true | _ => false
    let fromSol := clos.toList.filter fun c => untrusted.any (·.isPrefixOf (moduleOf env c))
    IO.println s!"stelling gebruikt {clos.size} constanten, waarvan {fromSol.length} uit niet-vertrouwde modules"
    IO.println s!"ontbrekende constanten: {miss.toList}"
    IO.println s!"AXIOMA'S (eigen berekening): {axs.toArray.qsort Name.lt}"
    -- ter vergelijking: wat de .olean-bestanden zelf zeggen
    let (viaExt, _) ← (Lean.collectAxioms thm : CoreM (Array Name)).toIO
      {fileName := "<kernelaudit>", fileMap := default} {env := env}
    IO.println s!"axioma's volgens .olean-gegevens (#print axioms): {viaExt}"
    let unsafeOrPartial := clos.toList.filter fun c => match env.constants.find? c with
      | some ci => ci.isUnsafe || ci.isPartial | none => false
    IO.println s!"unsafe/partial in afhankelijkheden: {unsafeOrPartial}"
    unless miss.isEmpty && unsafeOrPartial.isEmpty && axs.all allowed.contains do
      throw <| .userError "axioma's of afhankelijkheden niet in orde"
    unless (viaExt.toList.mergeSort (·.lt ·)) == (axs.mergeSort (·.lt ·)) do
      IO.println "LET OP: .olean-axiomagegevens wijken af van eigen berekening"
  IO.println "KERNELAUDIT: OK"
  return 0
EOF
sha256sum lakefile.toml lake-manifest.json KernelAuditChallenge.lean KernelAudit.lean
# Geen `lake update`: dat zou de pins verschuiven. Lake haalt de pakketten op
# de revisies uit lake-manifest.json op bij de eerste opdracht.
run lake exe cache get 2>&1 | tail -5 || fail "cache get mislukt" 22
[[ $(git -C .lake/packages/mathlib rev-parse HEAD) == "$MATHLIB_REV" ]] || fail "Mathlib staat niet op $MATHLIB_REV" 22
run lake build --no-build Mathlib 2>&1 | tail -2 || fail "Mathlib-cache onvolledig; niet van bron bouwen" 22
run lake build KernelAuditChallenge 2>&1 | tail -3 || fail "eigen formulering compileert niet" 22
for p in .lake/packages/*; do echo "$(basename "$p") $(git -C "$p" rev-parse HEAD)"; done

# ---- 3. .olean-bestanden van de oude build kopiëren (alleen gegevens) ------
stamp "3 kopie .olean-bestanden uit $OLD"
src=$OLD/.lake/build/lib/lean
unexpected=$(find "$src" -mindepth 1 -maxdepth 1 \
   ! -name 'OAI' ! -name 'OAI.*' ! -name 'Lemmata' ! -name 'Lemmata.*' \
   ! -name 'FixedPointTheorems' ! -name 'FixedPointTheorems.*' -printf '%f\n')
[[ -z $unexpected ]] || { echo "$unexpected" | head; fail "onverwachte bestanden naast OAI/Lemmata/FixedPointTheorems" 24; }
links=$(find "$src" -type l | head)
[[ -z $links ]] || { echo "$links"; fail "symlinks in de oude build-uitvoer" 24; }
rm -rf "$UT"; mkdir -p "$UT/lib"
(cd "$src" && find . -type f \( -name '*.olean' -o -name '*.olean.server' -o -name '*.olean.private' \) -print0 \
   | xargs -0 cp --parents -t "$UT/lib") || fail "kopiëren mislukt" 24
echo "gekopieerd: $(find "$UT/lib" -name '*.olean' | wc -l) modules, $(du -sh "$UT/lib" | cut -f1)"
(cd "$UT/lib" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$KC/untrusted-oleans.sha256"
echo "sha256 van de lijst met checksums: $(sha256sum < "$KC/untrusted-oleans.sha256" | cut -c1-64)"
sha256sum "$UT/lib/OAI/Combinatorics/Sunflower/FixedBase.olean"

# Vertrouwde paden eerst; Init/Lean/Std komen via de sysroot van de verse toolchain.
LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
export LEAN_PATH_KC=$LP:$UT/lib

# ---- 4. leanchecker --fresh op het doel ------------------------------------
stamp "4 leanchecker --fresh $TARGET (alle constanten van Lean, Mathlib en OAI in de importsluiting)"
mem; start=$(date +%s)
timed timeout "$CHECK_TIMEOUT" env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
   LEAN_PATH="$LEAN_PATH_KC" "$TC/bin/leanchecker" --fresh "$TARGET"
rc=$?
echo "leanchecker: exit $rc na $(( ($(date +%s) - start) / 60 )) minuten"; mem
[[ $rc == 124 ]] && fail "leanchecker na $CHECK_TIMEOUT afgebroken" 26
[[ $rc == 0 ]] || fail "leanchecker keurt af (zie hierboven)" 25

# ---- 5. formulering en axioma's, zonder initializers ------------------------
stamp "5 KernelAudit: formulering via de kernel, axioma's zelf berekend"
start=$(date +%s)
(cd "$TR" && timed env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
   LEAN_PATH="$LEAN_PATH_KC" "$TC/bin/lean" --run KernelAudit.lean \
   KernelAuditChallenge "$TARGET" KernelAuditChallenge.Statement "$THEOREM" \
   OAI Lemmata FixedPointTheorems)
rc=$?
echo "KernelAudit: exit $rc na $(( ($(date +%s) - start) / 60 )) minuten"
[[ $rc == 0 ]] || fail "KernelAudit keurt af (zie hierboven)" 27

# ---- 6. optioneel: heel Mathlib ---------------------------------------------
if [[ $FULL_MATHLIB == 1 ]]; then
  stamp "6 leanchecker --fresh Mathlib (optioneel)"
  start=$(date +%s)
  timed timeout 4h env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
     LEAN_PATH="$LP" "$TC/bin/leanchecker" --fresh Mathlib
  echo "leanchecker Mathlib: exit $? na $(( ($(date +%s) - start) / 60 )) minuten"
fi

stamp "KLAAR"
