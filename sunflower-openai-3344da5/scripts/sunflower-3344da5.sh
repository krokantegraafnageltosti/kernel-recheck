#!/usr/bin/env bash
# Bouwt OpenAI's zonnebloembewijs (openai/math @ 3344da5) los, in een eigen
# Lake-werkmap, en drukt aan het eind het axiomarapport af.
# Bedoeld voor de bouwer (/buildq). Draait in /work van de bouwer.
# Herstartbaar: elke stap slaat over wat al klaarstaat.
set -euo pipefail
exec 2>&1

# ---- vastgelegd: wat er gebouwd wordt ------------------------------------
OAI_URL=https://github.com/openai/math.git
OAI_COMMIT=3344da59991ed94f9ba711217b29c1d760badfa6
TOOLCHAIN=leanprover/lean4:v4.34.1
MATHLIB_COMMIT=d13f23b723b8a846827a245b89c10fc7d3f11612
LEMMATA_URL=https://github.com/ZIB-IOL/lemmata.git
LEMMATA_COMMIT=a2dd430f283febd755a6ee6932d0b0fdabfb330c
FPT_URL=https://github.com/harfe/fixed-point-theorems-lean4.git
FPT_COMMIT=770940ddf9878cf61952ed53d910b92bca841838
MODULE=OAI.Combinatorics.Sunflower.FixedBase
THEOREM=OAI.Combinatorics.Sunflower.erdosRadoSunflower

# ---- instellingen ---------------------------------------------------------
# cache.mathlib.org is de standaardbron van de Mathlib-cache. Is die
# geblokkeerd, dan stopt het script. Zet dit alleen op 1 na een uitdrukkelijk
# ja van de eigenaar: dan leest `cache get` uit de officiële Azure-opslag van
# Mathlib (lakecache.blob.core.windows.net), via de eigen schakelaar van Mathlib.
USE_LEGACY_CACHE=0
MIN_FREE_GB=35          # schatting, zie bouwplan
BUILD_TIMEOUT=20h       # daarna SIGTERM; opnieuw starten gaat verder
GB_PER_JOB=4            # geheugen per parallelle Lean-job (schatting)

ROOT=/work/sunflower-3344da5
SRC=$ROOT/src
PROJ=$ROOT/proj
export MATHLIB_CACHE_DIR=$ROOT/mathlib-cache
export ELAN_HOME=${ELAN_HOME:-$HOME/.elan}
export PATH=$ELAN_HOME/bin:$PATH

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $*"; exit "${2:-1}"; }
trap 'rc=$?; stamp "einde (exit $rc)"; df -h /work | tail -1; du -sh "$ROOT" 2>/dev/null || true' EXIT

# ---- 0. omgeving ----------------------------------------------------------
stamp "0 omgeving"
uname -srm
echo "cpu: $(nproc)"
grep -E 'MemTotal|MemAvailable|SwapTotal' /proc/meminfo
echo "vm.max_map_count: $(cat /proc/sys/vm/max_map_count 2>/dev/null || echo onbekend)"
df -h /work | tail -1
elan --version; git --version; curl --version | head -1
mkdir -p "$ROOT" "$SRC"
free_gb=$(df -BG --output=avail /work | tail -1 | tr -dc 0-9)
(( free_gb >= MIN_FREE_GB )) || fail "$free_gb GB vrij op /work, minstens $MIN_FREE_GB nodig" 10

mem_gb=$(( $(awk '/MemTotal/{print $2}' /proc/meminfo) / 1048576 ))
jobs=$(( mem_gb / GB_PER_JOB )); (( jobs >= 1 )) || jobs=1
(( jobs <= $(nproc) )) || jobs=$(nproc)
export LEAN_NUM_THREADS=$jobs
echo "LEAN_NUM_THREADS=$LEAN_NUM_THREADS (geheugen ${mem_gb} GB / ${GB_PER_JOB} GB per job, max nproc)"

# ---- 1. domeinen ----------------------------------------------------------
stamp "1 domeinen"
probe() { curl -s -o /dev/null -I -m 20 -w '%{http_code}' "$1" 2>/dev/null || true; }
for u in https://github.com https://release-assets.githubusercontent.com \
         https://cache.mathlib.org https://lakecache.blob.core.windows.net; do
  echo "$u -> $(probe "$u")"
done
if [[ "$(probe https://cache.mathlib.org)" == 000 ]]; then
  if [[ $USE_LEGACY_CACHE == 1 ]]; then
    export MATHLIB_CACHE_DEBUG_USE_LEGACY=1
    echo "cache.mathlib.org geblokkeerd; MATHLIB_CACHE_DEBUG_USE_LEGACY=1 (akkoord eigenaar)"
  else
    fail "cache.mathlib.org niet bereikbaar en USE_LEGACY_CACHE=0" 11
  fi
fi

# ---- 2. toolchain ---------------------------------------------------------
stamp "2 toolchain $TOOLCHAIN"
elan toolchain install "$TOOLCHAIN"
elan run "$TOOLCHAIN" lean --version
elan run "$TOOLCHAIN" lake --version

# ---- 3. openai/math (alleen lean/OAI, lean/patches, lean/ComparatorChallenges)
stamp "3 openai/math @ $OAI_COMMIT"
M=$SRC/math
if [[ ! -d $M/.git ]]; then
  git init -q "$M"
  git -C "$M" remote add origin "$OAI_URL"
  git -C "$M" sparse-checkout set lean/OAI lean/patches lean/ComparatorChallenges
  git -C "$M" fetch -q --depth=1 --filter=blob:none origin "$OAI_COMMIT"
  git -C "$M" checkout -q --detach FETCH_HEAD
fi
[[ "$(git -C "$M" rev-parse HEAD)" == "$OAI_COMMIT" ]] || fail "openai/math staat niet op $OAI_COMMIT"
[[ "$(tr -d '[:space:]' < "$M/lean/lean-toolchain")" == "$TOOLCHAIN" ]] || fail "lean-toolchain wijkt af"
grep -q "$MATHLIB_COMMIT" "$M/lean/lake-manifest.json" || fail "Mathlib-pin wijkt af"
grep -q "$LEMMATA_COMMIT" "$M/lean/lake-manifest.json" || fail "lemmata-pin wijkt af"
grep -q "$FPT_COMMIT" "$M/lean/lake-manifest.json" || fail "fixed-point-theorems-pin wijkt af"
echo "boom lean/OAI: $(git -C "$M" rev-parse HEAD:lean/OAI)"
# OpenAI's lakefile.lean staat in de checkout maar wordt nooit gelezen:
# de werkmap hieronder heeft een eigen lakefile.toml zonder run_cmd.

# ---- 4. de twee externe pakketten, met OpenAI's patches -------------------
stamp "4 lemmata en fixed-point-theorems"
fetch_pkg() {  # naam url commit
  local d=$SRC/$1 p=$M/lean/patches/$1-lean4341.patch
  if [[ ! -d $d/.git ]]; then
    git init -q "$d"
    git -C "$d" fetch -q --depth=1 "$2" "$3"
    git -C "$d" checkout -q --detach FETCH_HEAD
  fi
  [[ "$(git -C "$d" rev-parse HEAD)" == "$3" ]] || fail "$1 staat niet op $3"
  if git -C "$d" apply --check --reverse "$p" 2>/dev/null; then
    echo "$1: patch was al toegepast"
  else
    git -C "$d" apply "$p"
    git -C "$d" apply --check --reverse "$p"
    echo "$1: patch toegepast"
  fi
  sha256sum "$p"
}
fetch_pkg lemmata "$LEMMATA_URL" "$LEMMATA_COMMIT"
fetch_pkg fixed-point-theorems "$FPT_URL" "$FPT_COMMIT"

# ---- 5. eigen Lake-werkmap --------------------------------------------------
stamp "5 werkmap $PROJ"
mkdir -p "$PROJ"
echo "$TOOLCHAIN" > "$PROJ/lean-toolchain"
cat > "$PROJ/lakefile.toml" <<'EOF'
name = "sunfloweraudit"
fixedToolchain = true

[[require]]
name = "mathlib"
git = "https://github.com/leanprover-community/mathlib4.git"
rev = "d13f23b723b8a846827a245b89c10fc7d3f11612"

[[lean_lib]]
name = "OAI"
srcDir = "../src/math/lean"
[lean_lib.leanOptions]
autoImplicit = false

[[lean_lib]]
name = "Lemmata"
srcDir = "../src/lemmata/lean"

[[lean_lib]]
name = "FixedPointTheorems"
srcDir = "../src/fixed-point-theorems"
[lean_lib.leanOptions]
autoImplicit = false
EOF
# Mathlib en zijn acht afhankelijkheden, met precies de pins uit OpenAI's
# lake-manifest.json (die zijn gelijk aan de manifest van Mathlib zelf).
cat > "$PROJ/lake-manifest.json" <<'EOF'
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
 "name": "sunfloweraudit",
 "lakeDir": ".lake",
 "fixedToolchain": true
}
EOF
sha256sum "$PROJ/lakefile.toml" "$PROJ/lake-manifest.json"
cd "$PROJ"

# ---- 6. Mathlib ophalen en de cache -----------------------------------------
stamp "6 Mathlib-cache"
lake exe cache get
lake build --no-build Mathlib || fail "Mathlib-cache onvolledig; Mathlib zou van bron gebouwd worden" 12
du -sh .lake/packages "$MATHLIB_CACHE_DIR" 2>/dev/null || true
df -h /work | tail -1

# ---- 7. de zonnebloemmodule bouwen -----------------------------------------
stamp "7 lake build $MODULE (timeout $BUILD_TIMEOUT)"
start=$(date +%s)
set +e
timeout --signal=TERM --kill-after=120 "$BUILD_TIMEOUT" lake build "$MODULE"
rc=$?
set -e
echo "lake build: exit $rc na $(( ($(date +%s) - start) / 60 )) minuten"
du -sh .lake/build 2>/dev/null || true
[[ $rc == 0 ]] || fail "bouw niet voltooid (exit $rc); opnieuw starten gaat verder" 13

# ---- 8. axiomarapport --------------------------------------------------------
stamp "8 axiomarapport"
cat > Audit.lean <<'EOF'
import OAI.Combinatorics.Sunflower.FixedBase

open scoped Classical

universe u

/-- De stelling letterlijk zoals in ComparatorChallenges/Sunflower.lean,
bewezen met OpenAI's bewijs: controleert dat de uitspraak is wat we lazen. -/
theorem sunflowerStatementCheck (r : ℕ) (hr : 3 ≤ r) :
    ∃ C : ℕ, 1 ≤ C ∧ ∀ (k : ℕ) (α : Type u) (F : Finset (Finset α)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
      ∃ G ⊆ F, G.card = r ∧ ∃ K : Finset α,
        ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = K :=
  OAI.Combinatorics.Sunflower.erdosRadoSunflower r hr

#check @OAI.Combinatorics.Sunflower.erdosRadoSunflower
#print axioms OAI.Combinatorics.Sunflower.erdosRadoSunflower
#print axioms sunflowerStatementCheck
EOF
sha256sum Audit.lean
lake env lean Audit.lean

# ---- 9. probeersel: brug naar Left to Solve (mag mislukken) ----------------
stamp "9 brug naar wp-sunflower-conjecture (niet getest, mag mislukken)"
cat > Bridge.lean <<'EOF'
import OAI.Combinatorics.Sunflower.FixedBase

namespace SunflowerBridge

/-- Letterlijk `main` uit statements/wp-sunflower-conjecture.lean. -/
theorem main :
    ∀ r : ℕ, 2 < r → ∃ C : ℕ, ∀ k n : ℕ, ∀ F : Finset (Finset (Fin n)),
      (∀ A ∈ F, A.card = k) → C ^ k < F.card →
        ∃ G : Finset (Finset (Fin n)), G ⊆ F ∧ G.card = r ∧
          ∃ Y : Finset (Fin n), ∀ A ∈ G, ∀ B ∈ G, A ≠ B → A ∩ B = Y := by
  intro r hr
  obtain ⟨C, -, hC⟩ := OAI.Combinatorics.Sunflower.erdosRadoSunflower.{0} r hr
  refine ⟨C, fun k n F hF hcard => ?_⟩
  obtain ⟨G, hGF, hGr, K, hK⟩ := hC k (Fin n) F hF hcard
  refine ⟨G, hGF, hGr, K, fun A hA B hB hAB => ?_⟩
  convert hK A hA B hB hAB

end SunflowerBridge

#print axioms SunflowerBridge.main
EOF
sha256sum Bridge.lean
lake env lean Bridge.lean || echo "brug: compileert niet (geen invloed op stap 8)"

# ---- 10. wat er gebouwd is ---------------------------------------------------
stamp "10 vastlegging"
echo "openai/math: $(git -C "$M" rev-parse HEAD)  boom lean/OAI: $(git -C "$M" rev-parse HEAD:lean/OAI)"
lake env lean --version
lake --version
for d in .lake/packages/*/; do
  echo "$(basename "$d"): $(git -C "$d" rev-parse HEAD 2>/dev/null || echo '?')"
done
echo "lemmata: $(git -C "$SRC/lemmata" rev-parse HEAD) (+ patch)"
echo "fixed-point-theorems: $(git -C "$SRC/fixed-point-theorems" rev-parse HEAD) (+ patch)"
echo "KLAAR"
