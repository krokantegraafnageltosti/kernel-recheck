#!/usr/bin/env bash
# p4proef2.sh: poincare4 fase 2 opnieuw (proefstap), in de BOUWER. Opdracht 2026-12-05 (tweede ja). Niets openbaars.
# Verschil met p4proef.sh: (1) P4NegStmt importeert Mathlib (Mathlib.Logic.Basic bestaat niet in d13f23b;
#   vastgesteld met p4diag); (2) stap 0 haalt de oude /work/p4 weg (ja van de eigenaar), na een du-overzicht;
#   (3) invoer in /buildq/files/p4b; (4) sampler schrijft ook de som van VmRSS van de lean-processen;
#   (5) samenvatting van de cgroup-reeks per kolom correct; uitvoerkopieën heten p4proef2-*.
#  A  omgeving meten (df /work, memory.max, cpu's); toolchain + vertrouwde Mathlib van de zonnebloemmap
#     tegen run3-na.sha256; metadata-lijst van de hele zonnebloemmap als referentie
#  B  gedeeltelijke kloon openai/math @ 231fff3 (blobloos, ondiep, sparse: 2.545 paden + 5), blobs gebundeld
#     (partijen van 500); boom tegen paths.tsv; elk bestand (git hash-object) tegen paths.tsv; bij 1 verschil stop
#  C  eigen Lake-werkmap (eigen lakefile.toml met alleen Mathlib; OpenAI's lakefile.lean wordt NIET gelezen,
#     want die bevat een run_cmd die repositories kloont); Mathlib + 8 pakketten gekopieerd (cp -a) uit de
#     zonnebloemmap; `lake build --no-build Mathlib` moet slagen, anders stop
#  N  negatieve controles (eigen modules, alleen Mathlib): sorry en axiom moeten opvallen in #print axioms en
#     KernelAudit; een positieve controle moet slagen. Vóór de bouw (skill: rooktest vóór de echte run)
#  D  lake build OAI.Geometry.SmoothPoincare, LEAN_NUM_THREADS=8, env -i, harde grens 45 min wandklok;
#     per module wandklok (lake) en VmHWM / cgroup memory.peak (sampler) per regel
#  E  hashes na: zonnebloemmap, bronnen, eigen invoer; geen restprocessen
# Netwerk alleen in B (git, met de proxy van de bouwer). Lean en lake altijd onder env -i zonder proxy.
# Exitcodes: 0 zoals verwacht (ook als de tijdgrens de bouw stopte) | 20 omgeving | 30 hash/zonnebloemmap
#   31 verkeerde Lean/lake | 40 kloon | 41 bron wijkt af | 50 werkmap | 51 Mathlib zou gebouwd worden
#   60 negatieve/positieve controle wijkt af | 70 bouwfout (geen tijdgrens) | 71 restprocessen
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted
I=/buildq/files/p4b
W=/work/p4
M=$W/src/math
P=$W/proj
OAI_URL=https://github.com/openai/math.git
OAI_COMMIT=231fff3d84657fd4e36282e32c099d048bbe6b68
MATHLIB_COMMIT=d13f23b723b8a846827a245b89c10fc7d3f11612
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_LAKE=6f53827dab18010d6c690d14c8401cacabc1db958edb3552a877ed4cf1dd995d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
I_LIST_SHA=6425eb4878835cff6127d263fb544ed51cf7a461edec4a86f0049eed8c2a03a2
MODULE=OAI.Geometry.SmoothPoincare
THREADS=8
LIMIT_S=2700
MIN_FREE_GB=60
EXPECT_MEMMAX=51539607552

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
sha()   { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
mem()   { for f in memory.max memory.peak memory.current; do printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done
          printf 'oom_kill=%s\n' "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
kc_meta() { (cd "$KC" && find . -printf '%P\t%y\t%s\t%T@\n' | LC_ALL=C sort) > "$1"; echo "zonnebloemmap: $(wc -l < "$1") items, lijst-sha256 $(sha "$1")"; }
src_check() {  # <label>: elk bronbestand tegen paths.tsv (git hash-object, buiten git om gelezen)
  local bad
  bad=$(cd "$M" && cut -f2 "$I/paths.tsv" | git -c core.fsmonitor=false hash-object --no-filters --stdin-paths | paste - "$I/paths.tsv" | awk -F'\t' '$1!=$2{print $3}')
  [[ -z $bad ]] || { echo "$bad" | head -20; fail "bronbestanden wijken af van paths.tsv ($1)" 41; }
  local n; n=$(cd "$M" && find lean -type f | wc -l)
  echo "bronnen ($1): $(wc -l < "$I/paths.tsv") bestanden gelijk aan de blob-id's uit closure.json/boom; uitgecheckt: $n"
  (( n == $(wc -l < "$I/paths.tsv") )) || fail "aantal uitgecheckte bestanden wijkt af ($n)" 41
}
kc_check() {  # <label>
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "toolchain of vertrouwde Mathlib veranderd ($1)" 30
  echo "toolchain + vertrouwde Mathlib (run3-na, $(wc -l < "$KC/run3-na.sha256") bestanden): ongewijzigd ($1)"
  kc_meta "$W/state/kc-meta-$1.txt"
  cmp -s "$W/state/kc-meta-ref.txt" "$W/state/kc-meta-$1.txt" && echo "zonnebloemmap ($1): gelijk aan de referentie (pad, soort, grootte, mtime)" \
    || { diff "$W/state/kc-meta-ref.txt" "$W/state/kc-meta-$1.txt" | head -40; fail "zonnebloemmap gewijzigd ($1)" 30; }
}

# ---- 0 oude /work/p4 weg (ja van de eigenaar, na verklaring) ---------------------------------------------
stamp "0 oude $W"
if [[ -e $W ]]; then
  du -xh -d1 "$W" | sort -h | sed 's/^/oud: /'
  got=$(cd "$W" && ls -A | LC_ALL=C sort | tr '\n' ' ')
  [[ $got == "home logs olean own proj src state " ]] || fail "$W bevat iets anders dan verwacht: $got" 50
  [[ -z $(find "$W" -xdev -type l -lname '/*' -print -quit) ]] || fail "$W bevat absolute symlinks; niets verwijderd" 50
  s=$(date +%s); rm -rf --one-file-system -- "$W" || fail "verwijderen van $W mislukt" 50
  [[ ! -e $W ]] || fail "$W bestaat nog" 50
  echo "oude $W verwijderd in $(( $(date +%s) - s )) s"
else
  echo "$W bestond niet"
fi

# ---- A omgeving --------------------------------------------------------------------------------------
stamp "A omgeving"
uname -srm
echo "cpu's (nproc): $(nproc)"; echo "cpu.max: $(cat /sys/fs/cgroup/cpu.max 2>/dev/null || echo ?)"
echo "memory.max: $(cat /sys/fs/cgroup/memory.max)"; mem
df -h /work /buildq | sed 's/^/df: /'
echo "proxyvariabelen in de bouwer: $(env | grep -ic proxy) (alleen aan git in stap B doorgegeven)"
free_gb=$(df -BG --output=avail /work | tail -1 | tr -dc 0-9)
(( free_gb >= MIN_FREE_GB )) || fail "$free_gb GB vrij op /work, minstens $MIN_FREE_GB nodig" 20
[[ $(cat /sys/fs/cgroup/memory.max) == "$EXPECT_MEMMAX" ]] || fail "memory.max is niet 48 GiB" 20
(( $(nproc) >= THREADS )) || fail "minder dan $THREADS cpu's" 20
need_sha "$I/SUMS" "$I_LIST_SHA" 30
(cd "$I" && sha256sum --quiet --strict -c SUMS) || fail "invoer wijkt af van SUMS" 30
echo "invoer: $(wc -l < "$I/SUMS") bestanden kloppen met SUMS"
need_sha "$TC/bin/lean" "$SHA_LEAN" 31
need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" 31
need_sha "$TC/bin/lake" "$SHA_LAKE" 31
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
"${LEANENV[@]}" "$TC/bin/lake" --version
need_sha "$KC/run3/KernelAudit.lean" "$SHA_KA" 30
need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 30
mh=$(cat "$TR/.lake/packages/mathlib/.git/HEAD"); echo "Mathlib .git/HEAD (zonnebloemmap): $mh"
[[ $mh == "$MATHLIB_COMMIT" ]] || fail "Mathlib niet op $MATHLIB_COMMIT" 30
[[ -e $W ]] && fail "$W bestaat al; niets overschreven" 50
mkdir -p "$W"/{home,state,logs,own,olean,src} || fail "kan $W niet aanmaken" 50
s=$(date +%s); (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "toolchain of vertrouwde Mathlib veranderd sinds run 3" 30
echo "toolchain + vertrouwde Mathlib (run3-na): ongewijzigd ($(wc -l < "$KC/run3-na.sha256") bestanden, $(( $(date +%s) - s )) s)"
kc_meta "$W/state/kc-meta-ref.txt"

# ---- B kloon -----------------------------------------------------------------------------------------
stamp "B gedeeltelijke kloon openai/math @ $OAI_COMMIT"
git --version
git init -q "$M" || fail "git init" 40
git -C "$M" remote add origin "$OAI_URL"
s=$(date +%s)
git -C "$M" fetch -q --depth=1 --filter=blob:none --no-tags origin "$OAI_COMMIT" || fail "fetch van de commit mislukt" 40
[[ $(git -C "$M" rev-parse FETCH_HEAD) == "$OAI_COMMIT" ]] || fail "FETCH_HEAD is niet $OAI_COMMIT" 40
echo "commit opgehaald in $(( $(date +%s) - s )) s; boom lean/: $(git -C "$M" rev-parse "$OAI_COMMIT:lean")"
# boom tegen paths.tsv (ls-tree ZONDER -l: geen losse blobverzoeken)
cut -f2 "$I/paths.tsv" > "$W/state/paths.txt"
git -C "$M" -c core.quotePath=false ls-tree -r "$OAI_COMMIT" --format='%(objectname)%x09%(path)' -- lean/ 2>/dev/null > "$W/state/tree-lean.tsv" \
  || git -C "$M" -c core.quotePath=false ls-tree -r "$OAI_COMMIT" -- lean/ | awk -F'\t' '{split($1,a," "); print a[3]"\t"$2}' > "$W/state/tree-lean.tsv"
awk -F'\t' 'NR==FNR{want[$2]=$1; next} ($2 in want){ if (want[$2]!=$1) bad++; n++ } END{print n+0, bad+0}' \
  "$I/paths.tsv" "$W/state/tree-lean.tsv" > "$W/state/treecmp.txt"
read -r tn tbad < "$W/state/treecmp.txt"
echo "boom: $tn van $(wc -l < "$I/paths.tsv") paden gevonden, $tbad met een andere blob-id"
(( tn == $(wc -l < "$I/paths.tsv") && tbad == 0 )) || fail "boom van $OAI_COMMIT wijkt af van paths.tsv" 41
# blobs gebundeld ophalen, partijen van 500
s=$(date +%s); nb=0
cut -f1 "$I/paths.tsv" | sort -u > "$W/state/blobs.txt"
split -l 500 "$W/state/blobs.txt" "$W/state/blobpart."
for part in "$W"/state/blobpart.*; do
  git -C "$M" -c fetch.negotiationAlgorithm=noop fetch -q origin --no-tags --no-write-fetch-head \
     --recurse-submodules=no --filter=blob:none --stdin < "$part" || fail "blobs ophalen mislukt ($part)" 40
  nb=$((nb+1))
done
echo "blobs: $(wc -l < "$W/state/blobs.txt") in $nb verzoeken, $(( $(date +%s) - s )) s"
missing=$(git -C "$M" -c protocol.allow=never cat-file --batch-check='%(objectname) %(objecttype)' < "$W/state/blobs.txt" | grep -vc ' blob$')
(( missing == 0 )) || fail "$missing blobs ontbreken na het ophalen" 40
# sparse checkout van precies deze paden, zonder verdere netwerktoegang
git -C "$M" config core.sparseCheckout true
git -C "$M" config core.sparseCheckoutCone false
sed 's|^|/|' "$W/state/paths.txt" > "$M/.git/info/sparse-checkout"
git -C "$M" -c protocol.allow=never checkout -q --detach "$OAI_COMMIT" || fail "checkout mislukt" 40
[[ $(git -C "$M" rev-parse HEAD) == "$OAI_COMMIT" ]] || fail "HEAD is niet $OAI_COMMIT" 40
du -sh "$M/.git" "$M/lean" | sed 's/^/grootte: /'
src_check na-kloon
[[ $(tr -d '[:space:]' < "$M/lean/lean-toolchain") == "leanprover/lean4:v4.34.1" ]] || fail "lean-toolchain wijkt af" 41
grep -q "\"rev\": \"$MATHLIB_COMMIT\"" "$M/lean/lake-manifest.json" || fail "Mathlib-pin in OpenAI's manifest wijkt af" 41
python3 -I - "$I/lake-manifest.json" "$M/lean/lake-manifest.json" <<'PY' || fail "eigen manifest wijkt af van OpenAI's manifest" 41
import json, sys
a = {p["name"]: p["rev"] for p in json.load(open(sys.argv[1]))["packages"]}
b = {p["name"]: p["rev"] for p in json.load(open(sys.argv[2]))["packages"]}
bad = [k for k, v in a.items() if b.get(k) != v]
for k, v in a.items(): print(f"  {k:18} eigen {v}  OpenAI {b.get(k)}")
sys.exit(1 if bad else 0)
PY
(cd "$M" && sha256sum lean/lakefile.lean lean/lake-manifest.json lean/lean-toolchain lean/ComparatorChallenges/SmoothPoincare.json \
   lean/ComparatorChallenges/SmoothPoincare.lean lean/OAI/Geometry/SmoothPoincare.lean)
(cd "$M" && find lean -type f -name '*.lean' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/src.sha256"
echo "bron-sha256-lijst: $(wc -l < "$W/state/src.sha256") bestanden, lijst-sha256 $(sha "$W/state/src.sha256")"

# ---- C eigen Lake-werkmap ----------------------------------------------------------------------------
stamp "C werkmap $P (eigen lakefile.toml; Mathlib gekopieerd uit de zonnebloemmap)"
mkdir -p "$P/.lake" || fail "werkmap" 50
cp "$I/lakefile.toml" "$I/lake-manifest.json" "$P/" && echo "leanprover/lean4:v4.34.1" > "$P/lean-toolchain"
sha256sum "$P/lakefile.toml" "$P/lake-manifest.json"
cat "$P/lakefile.toml"
s=$(date +%s)
cp -a "$TR/.lake/packages" "$P/.lake/packages" || fail "kopiëren van de pakketten mislukt" 50
echo "pakketten gekopieerd in $(( $(date +%s) - s )) s: $(du -sh "$P/.lake/packages" | cut -f1)"
python3 -I - "$P/lake-manifest.json" "$P/.lake/packages" <<'PY' || fail "pakketten wijken af van de manifest" 50
import json, sys, os, subprocess
m = json.load(open(sys.argv[1])); bad = 0
for p in m["packages"]:
    d = os.path.join(sys.argv[2], p["name"])
    have = subprocess.run(["git", "-c", "protocol.allow=never", "-C", d, "rev-parse", "HEAD"], capture_output=True, text=True,
                          env={"PATH": "/usr/bin:/bin", "HOME": "/nonexistent"}).stdout.strip()
    ok = have == p["rev"]; bad += not ok
    print(f"  {p['name']:18} manifest {p['rev']}  kopie {have}  {'ok' if ok else 'AFWIJKING'}")
sys.exit(1 if bad else 0)
PY
s=$(date +%s)
(cd "$P" && "${LEANENV[@]}" "$TC/bin/lake" build --no-build Mathlib) > "$W/logs/nobuild.log" 2>&1; rc=$?
tail -5 "$W/logs/nobuild.log"
echo "lake build --no-build Mathlib: exit $rc in $(( $(date +%s) - s )) s"
(( rc == 0 )) || { grep -m20 -iE 'error|would|need' "$W/logs/nobuild.log"; fail "Mathlib is niet up-to-date; zou van bron gebouwd worden" 51; }
kc_check na-C

# ---- N negatieve en positieve controles (eigen modules, alleen Mathlib) ------------------------------
stamp "N negatieve controles: sorry en axiom moeten opvallen in #print axioms en KernelAudit"
cp "$I"/own/*.lean "$W/own/"; cp "$KC/run3/KernelAudit.lean" "$W/own/KernelAudit.lean"; need_sha "$W/own/KernelAudit.lean" "$SHA_KA" 30
LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
LPW=$LP:$W/olean
ncomp() {  # <Module>
  (cd "$W/own" && "${LEANENV[@]}" LEAN_PATH="$LPW" "$TC/bin/lean" -DautoImplicit=false -R . -o "$W/olean/$1.olean" "$1.lean") \
     > "$W/logs/lean-$1.out" 2>&1
  local rc=$?; echo "--- $1: exit $rc"; cat "$W/logs/lean-$1.out"; return $rc
}
kaud() {  # <label> <Oplossingsmodule> <stelling>
  (cd "$W/own" && "${LEANENV[@]}" LEAN_PATH="$LPW" "$TC/bin/lean" --run KernelAudit.lean P4NegStmt "$2" P4Neg.Stmt "$3" "$2" \
     --has sorryAx) > "$W/logs/ka-$1.out" 2>&1
  local rc=$?; echo "--- KernelAudit $1: exit $rc"; cat "$W/logs/ka-$1.out"; return $rc
}
ncomp P4NegStmt || fail "P4NegStmt compileert niet" 60
ncomp P4PosOk || fail "P4PosOk compileert niet" 60
grep -q "'P4PosOk.thm' does not depend on any axioms" "$W/logs/lean-P4PosOk.out" || fail "positieve controle: #print axioms onverwacht" 60
ncomp P4NegSorry || fail "P4NegSorry compileert niet (sorry hoort alleen een waarschuwing te geven)" 60
grep -q 'declaration uses `sorry`' "$W/logs/lean-P4NegSorry.out" || fail "sorry-waarschuwing ontbreekt" 60
grep -q "'P4NegSorry.thm' depends on axioms: \[sorryAx\]" "$W/logs/lean-P4NegSorry.out" || fail "#print axioms toont sorryAx niet" 60
ncomp P4NegAxiom || fail "P4NegAxiom compileert niet" 60
grep -q "'P4NegAxiom.thm' depends on axioms: \[P4NegAxiom.cheat\]" "$W/logs/lean-P4NegAxiom.out" || fail "#print axioms toont het eigen axioma niet" 60
kaud pos P4PosOk P4PosOk.thm; r=$?
(( r == 0 )) && grep -qx 'KERNELAUDIT: OK' "$W/logs/ka-pos.out" && grep -qx "AXIOMA'S (eigen berekening): #\[\]" "$W/logs/ka-pos.out" \
  || fail "KernelAudit positieve controle slaagt niet" 60
kaud sorry P4NegSorry P4NegSorry.thm; r=$?
(( r != 0 )) && ! grep -q 'KERNELAUDIT: OK' "$W/logs/ka-sorry.out" && grep -qx "AXIOMA'S (eigen berekening): #\[sorryAx\]" "$W/logs/ka-sorry.out" \
  || fail "KernelAudit laat de sorry door of meldt hem niet" 60
kaud axiom P4NegAxiom P4NegAxiom.thm; r=$?
(( r != 0 )) && ! grep -q 'KERNELAUDIT: OK' "$W/logs/ka-axiom.out" && grep -qx "AXIOMA'S (eigen berekening): #\[P4NegAxiom.cheat\]" "$W/logs/ka-axiom.out" \
  || fail "KernelAudit laat het axioma door of meldt het niet" 60
echo "N: positief GEACCEPTEERD; sorry en axiom AFGEWEZEN in #print axioms en KernelAudit, zoals verwacht"
kc_check na-N

# ---- D proefbouw -------------------------------------------------------------------------------------
stamp "D lake build $MODULE (LEAN_NUM_THREADS=$THREADS, env -i, grens $LIMIT_S s)"
"${LEANENV[@]}" "$TC/bin/lake" build --help 2>&1 | grep -iE -- '-j|jobs|threads' | sed 's/^/lake help: /' || echo "lake help: geen optie voor jobs"
mem
rm -f "$W/state/sampler.stop"
python3 -I "$I/sampler.py" "$W/logs/permod-proc.tsv" "$W/state/sampler.stop" "$TC/bin/lean" &
spid=$!
t0=$(date +%s)
(cd "$P" && timeout --signal=TERM --kill-after=120 "$LIMIT_S" \
   "${LEANENV[@]}" LEAN_NUM_THREADS=$THREADS "$TC/bin/lake" build "$MODULE") > "$W/logs/build.log" 2>&1
brc=$?
t1=$(date +%s)
: > "$W/state/sampler.stop"; wait "$spid"
echo "lake build: exit $brc na $(( t1 - t0 )) s ($(( (t1 - t0) / 60 )) min)"
mem
sleep 5
left=$(pgrep -f "$TC/bin/lean" | wc -l); echo "restprocessen lean/lake na de stop: $left"
if (( left > 0 )); then pkill -KILL -f "$TC/bin/" ; sleep 2; fi
tail -15 "$W/logs/build.log"
nb=$(grep -cE '^✔ \[[0-9]+/[0-9]+\] Built ' "$W/logs/build.log")
nr=$(grep -cE '^✔ \[[0-9]+/[0-9]+\] Replayed ' "$W/logs/build.log")
nf=$(grep -cE '^✖ ' "$W/logs/build.log")
tot=$(grep -oE '^[✔✖⣿] \[[0-9]+/[0-9]+\]' "$W/logs/build.log" | tail -1 | sed -E 's/.*\/([0-9]+)\]/\1/')
noai=$(grep -E '^✔ \[[0-9]+/[0-9]+\] Built OAI\.' "$W/logs/build.log" | wc -l)
echo "Built: $nb (waarvan OAI.*: $noai), Replayed: $nr, mislukt (✖): $nf, laatst gemelde totaal: ${tot:-?}"
grep -E '^✔ \[[0-9]+/[0-9]+\] (Built|Replayed) ' "$W/logs/build.log" | grep -vE ' OAI\.' | head -10 | sed 's/^/niet-OAI: /'
echo "waarschuwingen: $(grep -c 'warning:' "$W/logs/build.log"), waarvan sorry: $(grep -c 'declaration uses .sorry.' "$W/logs/build.log"); errors: $(grep -c 'error:' "$W/logs/build.log")"
# per module: wandklok volgens lake, plus sampler
python3 -I - "$W/logs/build.log" "$W/logs/permod-proc.tsv" "$W/logs/permod.tsv" "$M/lean" <<'PY'
import re, sys, os
log, proc, out, root = sys.argv[1:5]
pat = re.compile(r'^✔ \[(\d+)/(\d+)\] Built (\S+)(?: \(([^)]*)\))?')
def dur(t):
    if t is None: return None
    tot = 0.0; ok = False
    for v, u in re.findall(r'([\d.]+)\s*(ms|min|h|m|s)', t):
        tot += float(v) * {'ms': 0.001, 's': 1, 'm': 60, 'min': 60, 'h': 3600}[u]; ok = True
    return tot if ok else None
lake = {}
for line in open(log, encoding='utf-8', errors='replace'):
    m = pat.match(line)
    if m:
        secs = dur(m.group(4)); name = m.group(3).split(':')[0]
        old = lake.get(name)
        if old and old[1] is not None and secs is not None: secs += old[1]
        lake[name] = (int(m.group(1)), secs if secs is not None else (old[1] if old else None))
samp = {}
rows = [l.rstrip('\n').split('\t') for l in open(proc)][1:]
for src, first, last, hwm, cgp in rows:
    if src.startswith(root + '/'):
        mod = src[len(root) + 1:-5].replace('/', '.')
    else:
        mod = os.path.basename(src)
    a = samp.setdefault(mod, [float(first), float(last), 0, 0])
    a[0] = min(a[0], float(first)); a[1] = max(a[1], float(last)); a[2] = max(a[2], int(hwm)); a[3] = max(a[3], int(cgp))
with open(out, 'w') as f:
    f.write('module\tvolgnr_lake\twandklok_lake_s\tgezien_van_s\tgezien_tot_s\tVmHWM_MB\tcgroup_memory.peak_GB_bij_eind\tstatus\n')
    names = sorted(set(lake) | set(samp), key=lambda n: (samp.get(n, [1e9])[0], n))
    for n in names:
        i, secs = lake.get(n, (None, None)); s = samp.get(n)
        f.write('%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' % (n, i if i else '', '' if secs is None else '%.1f' % secs,
                '' if not s else '%.1f' % s[0], '' if not s else '%.1f' % s[1],
                '' if not s else '%.0f' % (s[2] / 1024), '' if not s else '%.2f' % (s[3] / 2**30),
                'klaar' if n in lake else 'onderbroken/niet gemeld'))
built = [(v[1], k) for k, v in lake.items() if v[1] is not None]
built.sort(reverse=True)
print('zwaarste modules (wandklok volgens lake):')
for secs, k in built[:15]:
    s = samp.get(k); print('  %8.1f s  %s  VmHWM %s MB' % (secs, k, '?' if not s else '%.0f' % (s[2] / 1024)))
hw = sorted(((v[2], k) for k, v in samp.items()), reverse=True)[:10]
print('hoogste VmHWM per lean-proces (sampler, 0,5 s):')
for h, k in hw: print('  %6.0f MB  %s' % (h / 1024, k))
print('onderbroken bij de stop (gezien door de sampler, niet als Built gemeld):', sorted(k for k in samp if k not in lake and k.startswith('OAI.'))[:20])
tot = sum(v[1] for v in lake.values() if v[1] is not None)
print('som van de wandklok per module (lake): %.0f s; modules klaar: %d' % (tot, len(lake)))
PY
awk -F'\t' 'NR==1{a=$4} {if($4>m)m=$4} END{printf "cgroup memory.peak (levensduur container; begin bouw %.2f GB, eind %.2f GB)\n", a/2^30, m/2^30}' "$W/logs/permod-proc.tsv.cgroup"
awk -F'\t' '$3>m{m=$3} END{printf "cgroup memory.current max tijdens de bouw (incl. page cache): %.2f GB\n", m/2^30}' "$W/logs/permod-proc.tsv.cgroup"
awk -F'\t' '$5>m{m=$5;t=$1} END{printf "som VmRSS lean-processen max: %.2f GB (t=%s s)\n", m/2^30, t}' "$W/logs/permod-proc.tsv.cgroup"
awk -F'\t' '$2>m{m=$2} END{print "max gelijktijdige lean-processen (sampler): " m}' "$W/logs/permod-proc.tsv.cgroup"
cp "$W/logs/permod-proc.tsv.cgroup" /buildq/out/p4proef2-mem.tsv
du -sh "$P/.lake/build" "$P/.lake/packages" "$W" 2>/dev/null | sed 's/^/schijf: /'
find "$P/.lake/build/lib/lean/OAI" -name '*.olean' 2>/dev/null | wc -l | sed 's/^/OAI-.olean-bestanden: /'
du -sch $(find "$P/.lake/build" -maxdepth 4 -type d \( -name ir -o -name lean \) 2>/dev/null) 2>/dev/null | sed 's/^/schijf-detail: /'
df -h /work | tail -1
cp "$W/logs/permod.tsv" /buildq/out/p4proef2-permod.tsv
cp "$W/logs/build.log" /buildq/out/p4proef2-build.log
echo "kopieën: p4proef2-permod.tsv $(sha /buildq/out/p4proef2-permod.tsv), p4proef2-build.log $(sha /buildq/out/p4proef2-build.log), p4proef2-mem.tsv $(sha /buildq/out/p4proef2-mem.tsv)"

# ---- E hashes na -------------------------------------------------------------------------------------
stamp "E hashes na de bouw"
kc_check na-D
(cd "$M" && find lean -type f -name '*.lean' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) | cmp -s - "$W/state/src.sha256" \
  && echo "bron-sha256-lijst: ongewijzigd" || fail "bron-sha256-lijst gewijzigd" 41
(cd "$I" && sha256sum --quiet --strict -c SUMS) || fail "invoer gewijzigd" 30; echo "invoer: ongewijzigd"
need_sha "$TC/bin/lean" "$SHA_LEAN" 31
need_sha "$TC/bin/lake" "$SHA_LAKE" 31
if (( brc == 0 )); then stamp "KLAAR: bouw binnen de tijdgrens voltooid"
elif (( brc == 124 || brc == 137 )) && (( nf == 0 )); then stamp "KLAAR: tijdgrens bereikt na $(( t1 - t0 )) s, bouw netjes gestopt; uitvoer blijft staan"
else fail "lake build gaf exit $brc met $nf mislukte doelen (geen tijdgrens)" 70; fi
exit 0
