#!/usr/bin/env bash
# p4k.sh: poincare4 fase 3 (keuring), in de BOUWER, op de bestaande build in /work/p4 (231fff3, Lean 4.34.1,
# Mathlib d13f23b). Opdracht 2026-12-05, ja van de eigenaar op stap 1-8. Niets openbaars. Haalt NIETS op.
# Alle Lean/lean4export/nanoda-aanroepen onder env -i zonder proxyvariabelen. Eigen werkmap /work/p4/k3.
# De build (/work/p4/proj/.lake/build) en de pakketkopie worden alleen gelezen.
#   p4k.sh A   0 omgeving  1 hashes (begin)  2 #print axioms (+ challenge-module compileren)
#              N rooktest KernelAuditP4 (eigen, nieuw) en TypeEq onder 4.34.1, positief en negatief
#              3 KernelAuditP4 op smooth_dimension_four_false (met challenge) en exotic_four_sphere_exists; TypeEq
#   p4k.sh B   (alleen na A geslaagd) 4 leanchecker --fresh (achtergrond, 4 u)  5 nanoda gericht (4 u)
#              6 bruggen (bouwerkant)  1' hashes (eind) en vergelijking
# Exitcodes: 0 zoals verwacht | 20 omgeving | 30 hash wijkt af | 31 verkeerde Lean | 36 werkmap | 41 restprocessen
#   60 nanoda-binary | 62 invoer | 63 rooktest nanoda | 64 negatieve controle nanoda | 65 rooktest KernelAuditP4/TypeEq
#   66 challenge-module | 67 #print axioms | 70 eigen module | 71 export | 72 export niet schoon
#   73 KernelAuditP4/TypeEq op de echte stellingen | 74 leanchecker | 75 nanoda gericht | 76 brug | 80 hashes eind
set -uo pipefail
MODE=${1:?modus}
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted; Z0D=$KC/z0
I=/buildq/files/p4k
F0=/buildq/files/z0
B=/work/p4
P=$B/proj
M=$B/src/math
W=$B/k3
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_LAKE=6f53827dab18010d6c690d14c8401cacabc1db958edb3552a877ed4cf1dd995d
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
MATHLIB_COMMIT=d13f23b723b8a846827a245b89c10fc7d3f11612
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_EXPSCAN=376ad34e0db81736f25a0fb6eb908625c3142a03cef0aff962e4c0f88d656bd9
Z0_LIST_SHA=01ac35164e22f32e39236d0b773b92708ceb887aadfea653de8fa1d41bdd71ee
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_CHAL=4d225bf90f2a537dea6251463f1545e423ca1bb40525828a15451dc45a2a8822
SHA_SMOOTH=d909326c381f58e9dc98af149c671a64337ceb4c81608723654e8d20929b147a
SHA_SRCLIST=6c98e096f0a74d6f5a3da63c7de1e2705aec38b3ae6e898a38fec5dddee4f205
I_LIST_SHA=9d05789d2c5fba247f2f854c9ba886dd6c3105db98816e9f1663a02009bb74de
THM=OAI.Geometry.SmoothPoincare.smooth_dimension_four_false
EXO=OAI.Yamabe.exotic_four_sphere_exists
OPQ=(representation signTorsor orient selectDen selectVolume)
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'
ACCEPT_SKIP=''; CFG_MODE=''

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
MEMMAX=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done
          printf 'oom_kill=%s\n' "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
trap 'rc=$?; stamp "einde $MODE (exit $rc)"; mem; df -h /work | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY
# shellcheck source=/dev/null
. "$I/funcs.sh"   # measure mline classify show_full mkcfg run sha need_sha count_msgs msgs_ok ax_ok (letterlijk uit spoor A)

procs_left() {  # telt lean/lake/leanchecker/lean4export/nanoda-processen via /proc (pgrep ontbreekt)
  local n=0 p c self=$$
  for p in /proc/[0-9]*; do
    [[ ${p#/proc/} == "$self" ]] && continue
    c=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null) || continue
    case $c in *"$TC/bin/"*|*nanoda_bin*|*lean4export*) echo "  rest: pid ${p#/proc/}: ${c:0:200}"; n=$((n+1)) ;; esac
  done
  PROCS_LEFT=$n; echo "lean/lake/lean4export/nanoda-processen (via /proc): $n"
}
inputs_check() {  # <exitcode>
  need_sha "$I/SUMS" "$I_LIST_SHA" "$1"
  (cd "$I" && sha256sum --quiet --strict -c SUMS) || fail "invoer wijkt af van SUMS" "$1"
  echo "invoer: $(wc -l < "$I/SUMS") bestanden kloppen met SUMS"
  need_sha "$F0/z0.sha256" "$Z0_LIST_SHA" "$1"
  (cd "$F0" && sha256sum --quiet --strict -c z0.sha256) || fail "invoer z0 (tests, expscan) wijkt af" "$1"
}
bins_check() {  # <exitcode>
  need_sha "$TC/bin/lean" "$SHA_LEAN" "$1"; need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" "$1"; need_sha "$TC/bin/lake" "$SHA_LAKE" "$1"
  need_sha "$Z0D/bin/nanoda_bin" "$BIN_SHA" "$1"; need_sha "$L4E" "$L4E_SHA" "$1"
}
LP=$P/.lake/build/lib/lean; for p in "$P"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
LPW=$LP:$W/olean
NB=$W/bin/nanoda_bin
L4E=$Z0D/l4e/.lake/build/bin/lean4export

# ---- stap 1: hashes ----------------------------------------------------------------------------------
hash_snapshot() {  # <label>: OAI-.olean's (2.545), alle bestanden in de lib-mappen van de 9 pakketten, toolchain
  local l=$1 s; s=$(date +%s)
  (cd "$P/.lake/build/lib/lean" && find OAI -type f -name '*.olean' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/oai-oleans-$l.sha256"
  local n; n=$(wc -l < "$W/state/oai-oleans-$l.sha256")
  echo "OAI-.olean's ($l): $n bestanden, lijst-sha256 $(sha "$W/state/oai-oleans-$l.sha256")"
  (( n == 2545 )) || fail "aantal OAI-.olean's is $n, niet 2545 ($l)" 30
  (cd "$P/.lake/packages" && find . -type f -path '*/.lake/build/lib/lean/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/pkg-lib-$l.sha256"
  echo "pakketten (Mathlib + 8), lib-mappen ($l): $(wc -l < "$W/state/pkg-lib-$l.sha256") bestanden, lijst-sha256 $(sha "$W/state/pkg-lib-$l.sha256")"
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "toolchain of vertrouwde Mathlib (zonnebloemmap) veranderd ($l)" 30
  echo "toolchain + vertrouwde Mathlib van de zonnebloemmap (run3-na, $(wc -l < "$KC/run3-na.sha256") bestanden): ongewijzigd ($l)"
  (cd "$M" && find lean -type f -name '*.lean' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/src-$l.sha256"
  [[ $(sha "$W/state/src-$l.sha256") == "$SHA_SRCLIST" ]] || fail "bron-sha256-lijst wijkt af van fase 2 ($l)" 30
  echo "bronnen: $(wc -l < "$W/state/src-$l.sha256") .lean-bestanden, lijst gelijk aan fase 2 ($SHA_SRCLIST)"
  echo "(hashes $l: $(( $(date +%s) - s )) s)"
}

# ---- 0 omgeving --------------------------------------------------------------------------------------
stamp "0 omgeving ($MODE)"
uname -srm; echo "cpu's (nproc): $(nproc), cpu.max: $(cat /sys/fs/cgroup/cpu.max 2>/dev/null)"
echo "memory.max: $MEMMAX"; mem
[[ $MEMMAX == 51539607552 ]] || fail "memory.max is niet 48 GiB" 20
df -h /work /buildq | sed 's/^/df: /'
free_gb=$(df -BG --output=avail /work | tail -1 | tr -dc 0-9); (( free_gb >= 60 )) || fail "minder dan 60 GB vrij op /work" 20
echo "proxyvariabelen in de bouwer: $(env | grep -ic proxy) (niet doorgegeven)"
command -v python3 >/dev/null || fail "geen python3" 20
procs_left; (( PROCS_LEFT == 0 )) || fail "er draaien al lean- of nanoda-processen" 41
inputs_check 62
bins_check 31
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
mh=$(cat "$P/.lake/packages/mathlib/.git/HEAD"); echo "Mathlib .git/HEAD (pakketkopie in $P): $mh"; [[ $mh == "$MATHLIB_COMMIT" ]] || fail "Mathlib niet op $MATHLIB_COMMIT" 30
need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 30
need_sha "$M/lean/ComparatorChallenges/SmoothPoincare.lean" "$SHA_CHAL" 30
need_sha "$M/lean/OAI/Geometry/SmoothPoincare.lean" "$SHA_SMOOTH" 30
[[ $(git -C "$M" -c protocol.allow=never rev-parse HEAD) == 231fff3d84657fd4e36282e32c099d048bbe6b68 ]] || fail "kloon niet op 231fff3" 30
echo "kloon: HEAD 231fff3d84657fd4e36282e32c099d048bbe6b68"

if [[ $MODE == A ]]; then
[[ -e $W ]] && fail "$W bestaat al; niets overschreven" 36
mkdir -p "$W"/{home,tmp,cfg,out,logs,own,olean,toy,toyol,exp,bin,state,tests} || fail "kan $W niet aanmaken" 36
cp "$I"/own/*.lean "$W/own/"; cp "$I"/toy/*.lean "$W/toy/"
cp "$F0/expscan.py" "$W/expscan.py"; need_sha "$W/expscan.py" "$SHA_EXPSCAN" 62
cp -r "$F0/tests/." "$W/tests/"
cp "$Z0D/bin/nanoda_bin" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 60
hv=$("${RUNENV[@]}" "$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "nanoda --help: '$hv'" 60; echo "nanoda --help: $hv"

stamp "0b lake build --no-build $THM-module (eigen lakefile.toml; niets mag opnieuw gebouwd worden)"
s=$(date +%s)
(cd "$P" && "${LEANENV[@]}" "$TC/bin/lake" build --no-build OAI.Geometry.SmoothPoincare) > "$W/logs/nobuild.log" 2>&1; rc=$?
tail -3 "$W/logs/nobuild.log"; echo "lake build --no-build: exit $rc in $(( $(date +%s) - s )) s"
(( rc == 0 )) || fail "build is niet up-to-date" 30

# ---- 1 hashes begin -------------------------------------------------------------------------------------
stamp "1 hashes van de build, de pakketten (Mathlib) en de toolchain: BEGIN"
hash_snapshot begin
# pakketkopie tegen de bekende lijst run3-na (paden trusted/.lake/packages/... -> ./...)
python3 -I - "$KC/run3-na.sha256" "$W/state/pkg-lib-begin.sha256" <<'PY' || fail "pakketkopie (lib-mappen) wijkt af van run3-na" 30
import sys
ref = {}
for l in open(sys.argv[1]):
    h, p = l.rstrip('\n').split('  ', 1)
    if p.startswith('trusted/.lake/packages/') and '/.lake/build/lib/lean/' in p:
        ref['./' + p[len('trusted/.lake/packages/'):]] = h
cur = {}
for l in open(sys.argv[2]):
    h, p = l.rstrip('\n').split('  ', 1); cur[p] = h
common = set(ref) & set(cur)
diff = [p for p in common if ref[p] != cur[p]]
print(f"run3-na: {len(ref)} bestanden in de lib-mappen van de pakketten; kopie: {len(cur)}; gemeenschappelijk {len(common)}, "
      f"verschillend {len(diff)}, alleen in run3-na {len(set(ref)-set(cur))}, alleen in de kopie {len(set(cur)-set(ref))}")
for p in sorted(set(cur)-set(ref))[:10]: print("  alleen in de kopie:", p)
for p in sorted(diff)[:10]: print("  verschillend:", p)
sys.exit(1 if diff or (set(ref) - set(cur)) or not ref else 0)
PY
# de 2.545 .olean's horen precies bij de 2.545 OAI-bronnen
diff <(sed 's/^[0-9a-f]*  //; s/\.olean$//' "$W/state/oai-oleans-begin.sha256") \
     <(sed 's/^[0-9a-f]*  lean\///; s/\.lean$//' "$W/state/src-begin.sha256" | grep '^OAI/') > "$W/tmp/olean-vs-src.diff" \
  || { head "$W/tmp/olean-vs-src.diff"; fail ".olean's en OAI-bronnen komen niet overeen" 30; }
echo "de 2.545 .olean's horen precies bij de 2.545 OAI-bronbestanden"
cp "$W/state/oai-oleans-begin.sha256" /buildq/out/p4k-oai-oleans-begin.sha256
cp "$W/state/pkg-lib-begin.sha256" /buildq/out/p4k-pkg-lib-begin.sha256

# ---- 2 #print axioms --------------------------------------------------------------------------------------
stamp "2a challenge-module ComparatorChallenges.SmoothPoincare (OpenAI, alleen Mathlib) compileren; verwacht 1 sorry"
mkdir -p "$W/olean/ComparatorChallenges"
measure lean-Challenge 1800000 "$W/logs/lean-Challenge.out" "$W/logs/lean-Challenge.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$M/lean" \
  "$TC/bin/lean" -DautoImplicit=false -R . -o "$W/olean/ComparatorChallenges/SmoothPoincare.olean" ComparatorChallenges/SmoothPoincare.lean
mline lean-Challenge; cat "$W/logs/lean-Challenge.out" "$W/logs/lean-Challenge.err"
count_msgs "$W/logs/lean-Challenge.out" "$W/logs/lean-Challenge.err"
echo "Challenge: exit $MEAS_RC, errors $NE, sorry $NS, waarschuwingen $NW"
(( MEAS_RC == 0 && NE == 0 && NS == 1 && NW == 1 )) || fail "challenge-module: niet precies 1 sorry en verder schoon" 66
echo "ComparatorChallenges/SmoothPoincare.olean sha256 $(sha "$W/olean/ComparatorChallenges/SmoothPoincare.olean")"

stamp "2b #print axioms (eigen module P4Ax, importeert OAI.Geometry.SmoothPoincare)"
measure lean-P4Ax 1800000 "$W/logs/lean-P4Ax.out" "$W/logs/lean-P4Ax.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/own" \
  "$TC/bin/lean" -DautoImplicit=false -R . P4Ax.lean
mline lean-P4Ax; cat "$W/logs/lean-P4Ax.out" "$W/logs/lean-P4Ax.err"
(( MEAS_RC == 0 )) || fail "P4Ax: exit $MEAS_RC" 67
msgs_ok P4Ax
ax_ok "$THM" "$W/logs/lean-P4Ax.out" 67
ax_ok "$EXO" "$W/logs/lean-P4Ax.out" 67
procs_left; (( PROCS_LEFT == 0 )) || fail "restprocessen na stap 2" 41

# ---- N rooktest KernelAuditP4 en TypeEq --------------------------------------------------------------------
stamp "N rooktest KernelAuditP4 (eigen, nieuw) en TypeEq onder 4.34.1"
for m in KToyChal KToyChalType KToyOpq KToySol KToySolBad KToySorry KToyAx KToyPartial KToyML; do
  (cd "$W/toy" && "${LEANENV[@]}" LEAN_PATH="$LP:$W/toyol" "$TC/bin/lean" -R . -o "$W/toyol/$m.olean" "$m.lean") > "$W/logs/toy-$m.out" 2>&1
  rc=$?; echo "toy $m: exit $rc $(tr '\n' ' ' < "$W/logs/toy-$m.out" | head -c 300)"; (( rc == 0 )) || fail "toy $m compileert niet" 65
done
kap() {  # <label> <limiet ms> <LEAN_PATH> <args…>: KernelAuditP4
  local label=$1 lim=$2 lp=$3; shift 3
  measure "kap-$label" "$lim" "$W/logs/kap-$label.out" "$W/logs/kap-$label.err" \
    "${LEANENV[@]}" LEAN_PATH="$lp" "$TC/bin/lean" --run "$W/own/KernelAuditP4.lean" "$@"
  KAP_RC=$MEAS_RC; mline "kap-$label"; head -c 2000 "$W/logs/kap-$label.err"
}
TL=$LP:$W/toyol; bad=0
kap pos 600000 "$TL" KToySol --thm Toy.t --untrusted KToySol --challenge KToyChal Toy.t --opaque-known o po
o=$W/logs/kap-pos.out; grep -v -e '^  waarde' -e '-DBG ' "$o" | grep -v 'OPAQUE-BEKEND .*: _private.Init' | head -60
(( KAP_RC == 0 )) && grep -qx 'KERNELAUDITP4: OK' "$o" && grep -q '^LETTERLIJK-TYPE GELIJK' "$o" \
  && grep -q '^KERNEL: Toy.t heeft het (hernoemde) type' "$o" && grep -q '^OPAQUE-BEKEND o: Toy.o .* in-afsluiting JA' "$o" \
  && grep -q '^OPAQUE-BEKEND po: _private.KToyOpq.0.po .* in-afsluiting JA' "$o" \
  && [[ $(grep -c '^TYPE-NIET-MATHLIB ' "$o") == 1 ]] && grep -q '^TYPE-NIET-MATHLIB Toy.S soort def module KToySol ' "$o" \
  && grep -qx "AXIOMA'S (eigen berekening): #\[\]" "$o" || { echo "AFWIJKING: kap pos"; bad=1; }
kap baddef 600000 "$TL" KToySolBad --thm Toy.t --challenge KToyChal Toy.t
o=$W/logs/kap-baddef.out; grep -E '^(LETTERLIJK|CHALLENGE-NIET|KERNEL|KERNELAUDITP4)' "$o"
(( KAP_RC == 1 )) && grep -qx 'KERNELAUDITP4: NIET OK' "$o" && grep -q '^CHALLENGE-NIET-MATHLIB Toy.S .*VERSCHILLEND' "$o" \
  && grep -q '^KERNEL WEIGERT' "$o" || { echo "AFWIJKING: kap baddef"; bad=1; }
kap badtype 600000 "$TL" KToySol --thm Toy.t --challenge KToyChalType Toy.t
o=$W/logs/kap-badtype.out; grep -E '^(LETTERLIJK|KERNEL|KERNELAUDITP4)' "$o"
(( KAP_RC == 1 )) && grep -q '^LETTERLIJK-TYPE VERSCHILLEND' "$o" && grep -q '^KERNEL WEIGERT' "$o" || { echo "AFWIJKING: kap badtype"; bad=1; }
kap sorry 600000 "$TL" KToySorry --thm Toy.t
o=$W/logs/kap-sorry.out; grep -E "^(AXIOMA|KERNELAUDITP4)" "$o"
(( KAP_RC == 1 )) && grep -qx "AXIOMA'S (eigen berekening): #\[sorryAx\]" "$o" || { echo "AFWIJKING: kap sorry"; bad=1; }
kap axiom 600000 "$TL" KToyAx --thm Toy.t
o=$W/logs/kap-axiom.out; grep -E "^(AXIOMA|KERNELAUDITP4)" "$o"
(( KAP_RC == 1 )) && grep -qx "AXIOMA'S (eigen berekening): #\[Toy.cheat\]" "$o" || { echo "AFWIJKING: kap axiom"; bad=1; }
kap partial 600000 "$TL" KToyPartial --thm Toy.t
o=$W/logs/kap-partial.out; grep -E "^(AXIOMA|UNSAFE|OPAQUE|KERNELAUDITP4)" "$o"
(( KAP_RC == 0 )) && grep -q '^OPAQUE Toy.loop module KToyOpq' "$o" || { echo "AFWIJKING: kap partial (verwacht: partial def verschijnt als opaque)"; bad=1; }
kap ml 600000 "$TL" KToyML --thm Toy.t
o=$W/logs/kap-ml.out; grep -E "^(AXIOMA|TYPE-NIET|UITGEVOUWEN \(|KERNELAUDITP4)" "$o"; grep -A1 '^UITGEVOUWEN (' "$o" | head -3
(( KAP_RC == 0 )) && grep -q '^UITGEVOUWEN (resterende niet-Mathlib-constanten: \[\])' "$o" && ! grep -q 'ppExpr faalde' "$o" \
  || { echo "AFWIJKING: kap ml"; bad=1; }
typeeq() {  # <label> <Module> <args…>
  local label=$1 m=$2; shift 2
  measure "typeeq-$label" 1800000 "$W/logs/typeeq-$label.out" "$W/logs/typeeq-$label.err" \
    "${LEANENV[@]}" LEAN_PATH="$TEP" "$TC/bin/lean" --run "$W/own/TypeEq.lean" "$m" "$@"
  mline "typeeq-$label"; cat "$W/logs/typeeq-$label.out" "$W/logs/typeeq-$label.err"; TE_RC=$MEAS_RC
}
TEP=$TL
typeeq toychal KToyChal --names Toy.t Toy.S; t1=$TE_RC
typeeq toychaltype KToyChalType --names Toy.t Toy.S; t2=$TE_RC
if (( t1 == 0 && t2 == 0 )) && ! diff <(grep '^TYPE Toy.t ' "$W/logs/typeeq-toychal.out") <(grep '^TYPE Toy.t ' "$W/logs/typeeq-toychaltype.out") >/dev/null; then
  echo "TypeEq ziet het verschil tussen KToyChal en KToyChalType"; else echo "AFWIJKING: TypeEq-rooktest"; bad=1; fi
(( bad )) && fail "rooktest KernelAuditP4/TypeEq wijkt af" 65
echo "N: alle rooktests zoals verwacht"
procs_left; (( PROCS_LEFT == 0 )) || fail "restprocessen na N" 41

# ---- 3 KernelAuditP4 en TypeEq op de echte stellingen ----------------------------------------------------
stamp "3a KernelAuditP4 op $THM, met de comparator-challenge"
kap thm 3600000 "$LPW" OAI.Geometry.SmoothPoincare --thm "$THM" --untrusted OAI ComparatorChallenges \
  --challenge ComparatorChallenges.SmoothPoincare "$THM" --opaque-known "${OPQ[@]}" \
  --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler --present ComparatorChallenges.SmoothPoincare
o=$W/logs/kap-thm.out; cp "$o" /buildq/out/p4k-kap-thm.txt
grep -v -e '-DBG ' "$o" | cut -c1-400 | head -150
stamp "3b KernelAuditP4 op $EXO"
kap exo 3600000 "$LPW" OAI.Geometry.SmoothPoincare --thm "$EXO" --untrusted OAI --opaque-known "${OPQ[@]}" \
  --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler
o2=$W/logs/kap-exo.out; cp "$o2" /buildq/out/p4k-kap-exo.txt
grep -v -e '-DBG ' "$o2" | cut -c1-400 | head -150
stamp "3c TypeEq: type van $THM in de oplossing en in de challenge (aparte processen)"
TEP=$LPW
typeeq sol OAI.Geometry.SmoothPoincare --names "$THM" OAI.Geometry.SmoothPoincare.SmoothConjectureFor "$EXO" OAI.Yamabe.ExoticFourSphereExists \
  --imports OAI.Geometry.SmoothPoincare OAI.Yamabe.FourSphere --present ComparatorChallenges.SmoothPoincare; te1=$TE_RC
typeeq chal ComparatorChallenges.SmoothPoincare --names "$THM" OAI.Geometry.SmoothPoincare.SmoothConjectureFor \
  --imports ComparatorChallenges.SmoothPoincare --present OAI.Geometry.SmoothPoincare; te2=$TE_RC
stamp "3d oordeel stap 3"
dev=0
chk() { if eval "$1"; then echo "ok: $2"; else echo "AFWIJKING: $2"; dev=1; fi; }
chk '(( te1 == 0 && te2 == 0 ))' "TypeEq beide exit 0"
chk 'diff <(grep "^TYPE $THM " "$W/logs/typeeq-sol.out") <(grep "^TYPE $THM " "$W/logs/typeeq-chal.out")' "TypeEq: type van $THM letterlijk gelijk in oplossing en challenge"
chk 'diff <(grep "^TYPE OAI.Geometry.SmoothPoincare.SmoothConjectureFor " "$W/logs/typeeq-sol.out") <(grep "^TYPE OAI.Geometry.SmoothPoincare.SmoothConjectureFor " "$W/logs/typeeq-chal.out")' "TypeEq: type van SmoothConjectureFor gelijk"
chk 'grep -qx "AANWEZIG ComparatorChallenges.SmoothPoincare nee" "$W/logs/typeeq-sol.out"' "challenge zit niet in de importsluiting van de oplossing"
for f in "$o" "$o2"; do
  chk 'grep -qx "KERNELAUDITP4: OK" "$f"' "$(basename "$f"): KERNELAUDITP4: OK"
  chk 'grep -qx "ONTBREKEND \[\]" "$f"' "$(basename "$f"): geen ontbrekende constanten"
  chk 'grep -qx "UNSAFE/PARTIAL \[\]" "$f"' "$(basename "$f"): niets unsafe/partial"
  chk 'grep -qE "^AXIOMA'"'"'S \(eigen berekening\): #\[(propext|Classical.choice|Quot.sound)?(, (propext|Classical.choice|Quot.sound))*\]$" "$f"' "$(basename "$f"): axioma's binnen de drie"
  for a in sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler; do
    chk 'grep -q "^NIET IN AFSLUITING: $a " "$f"' "$(basename "$f"): $a niet in de afsluiting"; done
  chk '! grep -q "ppExpr faalde" "$f"' "$(basename "$f"): pretty-printer werkte"
done
chk 'grep -q "^LETTERLIJK-TYPE GELIJK" "$o"' "KernelAuditP4: type letterlijk gelijk aan de challenge (Expr)"
chk 'grep -q "^KERNEL: $THM heeft het (hernoemde) type van $THM uit ComparatorChallenges.SmoothPoincare (geaccepteerd)" "$o"' "kernel aanvaardt de stelling bij het challengetype"
chk 'grep -q "^CHALLENGE-TYPEAFSLUITING .* waarvan niet gelijk of ontbrekend in de oplossing: 0 " "$o"' "Mathlib/Lean-deel van het challengetype gelijk in beide omgevingen"
chk '[[ $(grep "^TYPE-NIET-MATHLIB " "$o" | cut -d" " -f2 | tr "\n" " ") == "OAI.Geometry.SmoothPoincare.SmoothConjectureFor " ]]' "type van $THM: buiten Mathlib/Lean alleen SmoothConjectureFor"
chk '[[ $(grep "^TYPE-NIET-MATHLIB .* direct-in-type ja$" "$o2" | cut -d" " -f2 | tr "\n" " ") == "OAI.Yamabe.ExoticFourSphereExists " ]]' "type van $EXO: direct alleen ExoticFourSphereExists"
chk '[[ -z $(grep "^TYPE-NIET-MATHLIB " "$o2" | grep -v " module OAI.Yamabe.FourSphere groep overig ") ]]' "typeafsluiting van $EXO: alles buiten Mathlib/Lean komt uit OAI.Yamabe.FourSphere"
chk '[[ $(sed -n "s/^IMPORTS OAI.Yamabe.FourSphere := \[\(.*\)\]$/\1/p" "$o2" | tr -d " " | tr "," "\n" | grep -v "^Init$" | grep -vc "^Mathlib\.") == 0 ]]' "OAI.Yamabe.FourSphere importeert alleen Init en Mathlib"
for f in "$o" "$o2"; do grep -E '^(OPAQUE-BEKEND|OPAQUE-IN|OPAQUE )' "$f" | sed "s/^/$(basename "$f"): /"; done
(( dev )) && fail "stap 3 wijkt af (zie AFWIJKING-regels)" 73
procs_left; (( PROCS_LEFT == 0 )) || fail "restprocessen na stap 3" 41
stamp "hashes na A (tussentijds)"
hash_snapshot naA
cmp -s "$W/state/oai-oleans-begin.sha256" "$W/state/oai-oleans-naA.sha256" && cmp -s "$W/state/pkg-lib-begin.sha256" "$W/state/pkg-lib-naA.sha256" \
  || fail "hashes na A wijken af van het begin" 30
echo "hashes na A: gelijk aan het begin"
bins_check 30; inputs_check 62
: > "$W/state/A-ok"
stamp "samenvatting A"; printf '%s\n' "${SUMMARY[@]}"
stamp "A KLAAR: alles zoals verwacht"
exit 0
fi

fail "modus $MODE nog niet geschreven" 2
