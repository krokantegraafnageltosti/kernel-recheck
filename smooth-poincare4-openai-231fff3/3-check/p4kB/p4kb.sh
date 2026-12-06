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


# ===================================================================================================
# B: stap 4 (leanchecker, achtergrond), 5 (nanoda gericht), 6 (bruggen, bouwerkant), eindhashes.
# Afwijkingen in 5 en 6 worden vastgelegd (AFWIJKING) en slaan de rest van dat onderdeel over; leanchecker
# loopt door en wordt afgewacht. Geen omwegen, geen herhaling met andere instellingen.
IB=/buildq/files/p4kb
IB_LIST_SHA=b82a704a7a9ee921d85c91abacf7ab546fba648e4df483bd1d3a7834bf3725a2
SHA_OPG=257f72c72bc3b628063c7c06aa838b7cba9c54400dcf7e67ec19e788f7ff1918
[[ $MODE == B ]] || fail "onbekende modus $MODE" 2
[[ -f $W/state/A-ok ]] || fail "A niet (geslaagd) gedraaid" 36
[[ -e $W/state/B-started ]] && fail "B is al eens gestart; niets overschreven" 36
: > "$W/state/B-started"
need_sha "$IB/SUMS" "$IB_LIST_SHA" 62
(cd "$IB" && sha256sum --quiet --strict -c SUMS) || fail "invoer B wijkt af van SUMS" 62
echo "invoer B: $(wc -l < "$IB/SUMS") bestanden kloppen met SUMS"
BW=$W/b; mkdir -p "$BW"/{own,olean} || fail "kan $BW niet aanmaken" 36
cp "$IB"/own/*.lean "$BW/own/"; cp "$KC/run3/KernelAudit.lean" "$BW/own/KernelAudit.lean"; need_sha "$BW/own/KernelAudit.lean" "$SHA_KA" 30
need_sha "$BW/own/OpgStmt.lean" "$SHA_OPG" 62
LPB=$LPW:$BW/olean
declare -a DEV
dev() { echo "AFWIJKING: $1"; DEV+=("$1"); }
LC_PID=''
kill_rest() { local p c; for p in /proc/[0-9]*; do [[ ${p#/proc/} == "$$" ]] && continue
  c=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null) || continue
  case $c in *"$TC/bin/"*|*nanoda_bin*|*lean4export*) echo "  stop: pid ${p#/proc/}: ${c:0:120}"; kill -KILL "${p#/proc/}" 2>/dev/null ;; esac; done; }
trap 'rc=$?; if [[ -n $LC_PID ]] && kill -0 "$LC_PID" 2>/dev/null; then echo "leanchecker liep nog bij het einde van het script: gestopt (geen uitspraak)"; kill_rest; fi; stamp "einde $MODE (exit $rc)"; mem; df -h /work | tail -1; du -sh "$W" 2>/dev/null' EXIT

stamp "B0 hashes vóór B, vergeleken met het begin (A)"
hash_snapshot voorB
cmp -s "$W/state/oai-oleans-begin.sha256" "$W/state/oai-oleans-voorB.sha256" && cmp -s "$W/state/pkg-lib-begin.sha256" "$W/state/pkg-lib-voorB.sha256" \
  || fail "hashes vóór B wijken af van het begin" 30
echo "gelijk aan het begin"

# ---- 4 leanchecker (achtergrond) ------------------------------------------------------------------------
stamp "4 leanchecker --fresh OAI.Geometry.SmoothPoincare (achtergrond, grens 4 u)"
( measure leanchecker $((4*3600*1000)) "$W/logs/leanchecker.out" "$W/logs/leanchecker.err" \
    "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/leanchecker" --fresh OAI.Geometry.SmoothPoincare
  echo "$MEAS_RC $MEAS_MS $MEAS_KB $MEAS_CGKB" > "$W/state/lc.res" ) &
LC_PID=$!
LC_T0=$(date +%s); echo "leanchecker gestart (subshell pid $LC_PID) om $(date -u +%T)"

export_() {  # <label> <Module> [-- namen…]: lean4export naar $W/exp/<label>.ndjson; 0 als het lukte
  local label=$1 m=$2; shift 2
  measure "export-$label" $((2*3600*1000)) "$W/exp/$label.ndjson" "$W/logs/export-$label.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPB" "$L4E" "$m" "$@"
  mline "export-$label"; head -20 "$W/logs/export-$label.err"
  (( MEAS_RC == 0 )) || { dev "export $label: exit $MEAS_RC"; return 1; }
  local f=$W/exp/$label.ndjson
  echo "$label.ndjson: $(stat -c %s "$f") B, $(wc -l < "$f") regels, sha256 $(sha "$f")"
  head -1 "$f" | grep -q '"format":{"version":"3.1.0"}' || { dev "export $label: formaat niet 3.1.0"; return 1; }
  head -1 "$f" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || { dev "export $label: githash niet $LEAN_COMMIT"; return 1; }
}
sorry_names() { grep -c '"str":"sorryAx"' "$1"; }
target_nanoda() {  # <label> <Module> <stelling> <extra --require…>: export, sorry 0, expscan exit 0, nanoda GEACCEPTEERD met N = export
  local label=$1 m=$2 t=$3; shift 3
  export_ "$label" "$m" -- "$t" || return 1
  local f=$W/exp/$label.ndjson sn
  sn=$(sorry_names "$f"); echo "naam sorryAx in de export $label: $sn keer"
  (( sn == 0 )) || { dev "$label: sorryAx staat in de export"; return 1; }
  measure "expscan-$label" 3600000 "$W/logs/expscan-$label.txt" "$W/logs/expscan-$label.err" python3 -I "$W/expscan.py" "$f" --require "$t" "$@"
  local es=$MEAS_RC; mline "expscan-$label"; grep -v '^eerste sleutels' "$W/logs/expscan-$label.txt"; cat "$W/logs/expscan-$label.err"
  (( es == 0 )) || { dev "$label: export niet schoon (expscan exit $es)"; return 1; }
  local n; n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-$label.txt")
  run "nanoda-$label" "$f" 8 $((4*3600*1000)) GEACCEPTEERD
  cat "$W/cfg/nanoda-$label.json"; show_full "$W/out/nanoda-$label.out" stdout; show_full "$W/out/nanoda-$label.err" stderr
  echo "telling $label: nanoda ${CLS_N:-—}, export $n; uitkomst $CLS ($CLS_WHY)"
  NANODA_RES[$label]="$CLS N=${CLS_N:-—} export=$n"
  [[ $CLS == GEACCEPTEERD && $CLS_N == "$n" ]] || { dev "$label: nanoda $CLS, N=${CLS_N:-—}, export $n"; return 1; }
}
declare -A NANODA_RES

# ---- 5 nanoda gericht ---------------------------------------------------------------------------------------
stamp "5a rooktest nanoda 0.4.33 (binary $BIN_SHA)"
need_sha "$NB" "$BIN_SHA" 60
step5() {
  local T=$W/tests bad=0
  run b-smoke-accept       "$T/pos-def.ndjson"          1 60000 GEACCEPTEERD;  (( RUN_OK )) || bad=1
  run b-smoke-reject-type  "$T/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
  run b-smoke-unpermitted  "$T/neg-axiom.ndjson"        1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
  run b-smoke-decline      "$T/decline-backref.ndjson"  1 60000 GEWEIGERD;     (( RUN_OK )) || bad=1
  run b-smoke-dup-panic    "$T/smoke-dup.ndjson"        1 60000 GEWEIGERD;     (( RUN_OK )) || bad=1
  run b-smoke-timeout      "$T/pos-def.ndjson"          1 1000  GEWEIGERD bash -c 'sleep 30; exec "$@"' _; (( RUN_OK )) || bad=1
  run b-smoke-signal       "$T/pos-def.ndjson"          1 60000 GEWEIGERD bash -c 'kill -KILL $$' _; (( RUN_OK )) || bad=1
  run b-info-spoof94       "$T/info-spoof94.ndjson"     1 60000 INFO
  python3 -I "$W/expscan.py" "$T/info-spoof94.ndjson" > /dev/null; local e=$?
  (( e == 3 )) && echo "    expscan op spoof94: exit 3, zoals verwacht" || { echo "    expscan exit $e, verwacht 3"; bad=1; }
  run b-neg-projfromprop   "$T/ProjFromProp.ndjson"     1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
  (( bad )) && { dev "rooktest nanoda wijkt af"; return 1; }
  stamp "5b negatieve controle met echte export: de challenge-stelling (sorry van OpenAI)"
  export_ chal ComparatorChallenges.SmoothPoincare -- "$THM" || return 1
  echo "naam sorryAx in de export: $(sorry_names "$W/exp/chal.ndjson") keer"
  python3 -I "$W/expscan.py" "$W/exp/chal.ndjson" > "$W/logs/expscan-chal.txt"; e=$?
  grep -E '^axioma|^NANODA|^UITSLAG' "$W/logs/expscan-chal.txt"
  (( e == 3 )) || { dev "expscan challenge: exit $e, verwacht 3"; return 1; }
  run b-neg-chal-hard "$W/exp/chal.ndjson" 8 600000 AFGEWEZEN
  (( RUN_OK )) && grep -q 'unpermitted axiom "sorryAx"' "$W/out/b-neg-chal-hard.err" || { dev "negatieve controle challenge (hard) wijkt af"; return 1; }
  run b-neg-chal-skip "$W/exp/chal.ndjson" 8 600000 NIET-GEACCEPTEERD
  (( RUN_OK )) || { dev "negatieve controle challenge (sorryAx overgeslagen maar gebruikt) wijkt af"; return 1; }
  stamp "5c nanoda gericht op $THM (alleen propext, Classical.choice, Quot.sound; hard error; grens 4 u)"
  target_nanoda thm OAI.Geometry.SmoothPoincare "$THM" --require OAI.Geometry.SmoothPoincare.SmoothConjectureFor --require "$EXO"
}
step5; S5=$?

# ---- 6 bruggen, bouwerkant -----------------------------------------------------------------------------------
bcomp() {  # <Module>: eigen module compileren naar $BW/olean; zet BC_RC, NE, NS, NW, NL
  local m=$1
  measure "lean-$m" 3600000 "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPB" bash -c 'cd "$1" && shift && exec "$@"' _ "$BW/own" \
    "$TC/bin/lean" -DautoImplicit=false -R . -o "$BW/olean/$m.olean" "$m.lean"
  BC_RC=$MEAS_RC; mline "lean-$m"; cat "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" | cut -c1-300 | head -60
  count_msgs "$W/logs/lean-$m.out" "$W/logs/lean-$m.err"
  echo "module $m: exit $BC_RC, errors $NE, sorry $NS, waarschuwingen $NW (stijl $NL)"
}
own_ok() { bcomp "$1"; (( BC_RC == 0 && NE == 0 && NS == 0 && NW - NS == NL )) || { dev "$1: compileert niet schoon (exit $BC_RC, errors $NE, sorry $NS, waarschuwingen $NW, stijl $NL)"; return 1; }; }
must_fail() {  # <Module>: negatieve controle; moet afgewezen worden met een fout van Lean (geen kill/tijd)
  bcomp "$1"
  if (( BC_RC != 0 && BC_RC < 124 && NE > 0 )); then echo "$1: AFGEWEZEN zoals verwacht ($(grep -m1 -E 'error' "$W/logs/lean-$1.out" "$W/logs/lean-$1.err" | cut -c1-200))"
  else dev "negatieve controle $1: niet afgewezen zoals verwacht (exit $BC_RC, errors $NE)"; return 1; fi
}
ax_soft() {  # <naam> <log>
  local t=$1 axl a
  if grep -q "'$t' does not depend on any axioms" "$2"; then echo "#print axioms $t: geen"; return 0; fi
  axl=$(grep -o "'$t' depends on axioms: \[[^]]*\]" "$2" | sed 's/.*\[//; s/\]$//' | sed 's/\.{[^}]*}//g' | tr -d ' ' | tr ',' '\n' | grep -v '^$' | LC_ALL=C sort | tr '\n' ' ')
  echo "#print axioms $t: [$axl]"
  [[ -n $axl ]] || { dev "#print axioms $t ontbreekt"; return 1; }
  for a in $axl; do [[ $a == propext || $a == Classical.choice || $a == Quot.sound ]] || { dev "#print axioms $t: $a"; return 1; }; done
}
ka() {  # <label> <formuleringsmodule> <oplossingsmodule> <formulering> <stelling>: KernelAudit 31727c75
  measure "ka-$1" 3600000 "$W/logs/ka-$1.out" "$W/logs/ka-$1.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPB" bash -c 'cd "$1" && shift && exec "$@"' _ "$BW/own" \
    "$TC/bin/lean" --run KernelAudit.lean "$2" "$3" "$4" "$5" OAI "$3" \
    --groups Brug="$3" Formulering="$2" OAI=OAI Mathlib=Mathlib Lean-kern=Init,Std,Lean \
    --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler
  mline "ka-$1"; grep -v '^  [0-9]' "$W/logs/ka-$1.out" | head -40; cat "$W/logs/ka-$1.err" | head
  local o=$W/logs/ka-$1.out
  (( MEAS_RC == 0 )) && grep -qx 'KERNELAUDIT: OK' "$o" && grep -qxF "KERNEL: $5 heeft het type $4 (geaccepteerd)" "$o" \
    && grep -qE "^formulering gebruikt [0-9]+ constanten; ontbrekend: \[\]; uit niet-vertrouwde modules: \[\]$" "$o" \
    && grep -qE "^AXIOMA'S \(eigen berekening\): #\[(propext|Classical.choice|Quot.sound)?(, (propext|Classical.choice|Quot.sound))*\]$" "$o" \
    && grep -qx 'ontbrekende constanten: \[\]' "$o" && grep -qx 'unsafe/partial in afhankelijkheden: \[\]' "$o" \
    || { dev "KernelAudit $1 keurt af of mist een verwachte regel"; return 1; }
  for a in sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler; do
    grep -q "^NIET IN AFSLUITING: $a " "$o" || { dev "KernelAudit $1: $a in de afsluiting"; return 1; }; done
  echo "KernelAudit $1: OK"
}
step6a() {
  stamp "6a brug a, bouwerkant: kopie (alleen Mathlib) -> smooth_dimension_four_false"
  own_ok LtsP4 || return 1
  own_ok LtsP4Stmt || return 1
  own_ok LtsP4Link || return 1
  ax_soft LtsP4Link.link "$W/logs/lean-LtsP4Link.out" || return 1
  ax_soft LtsP4Link.linkDirect "$W/logs/lean-LtsP4Link.out" || return 1
  must_fail LtsP4NegT2 || return 1
  must_fail LtsP4NegFin || return 1
  ka linka LtsP4Stmt LtsP4Link LtsP4Stmt.NotSC4 LtsP4Link.link || return 1
  target_nanoda linka LtsP4Link LtsP4Link.link --require LtsP4.SmoothConjectureFor --require LtsP4Stmt.NotSC4 --require "$THM" || return 1
}
OPG_NOTE=''
step6b() {
  stamp "6b brug b, opg: echte formulering (sha256 $SHA_OPG) onder d13f23b, bewijs uit exotic_four_sphere_exists"
  bcomp OpgStmt; (( BC_RC == 0 && NE == 0 && NS == 1 )) || { dev "OpgStmt compileert niet met precies 1 sorry"; return 1; }
  bcomp OpgStmtNegD; (( BC_RC == 0 && NE == 0 && NS == 1 )) || { dev "OpgStmtNegD compileert niet met precies 1 sorry"; return 1; }
  bcomp OpgStmtNegH; (( BC_RC == 0 && NE == 0 && NS == 1 )) || { dev "OpgStmtNegH compileert niet met precies 1 sorry"; return 1; }
  own_ok LtsOpgStmt || return 1
  bcomp LtsOpgLink
  if (( BC_RC != 0 || NE > 0 || NS > 0 )); then
    OPG_NOTE="bewijs compileert niet (exit $BC_RC, errors $NE, sorry $NS); zie lean-LtsOpgLink.out"
    echo "BRUG B: $OPG_NOTE (volgens de opdracht: opschrijven waar het vastloopt en laten rusten)"; return 2
  fi
  (( NW - NS == NL )) || dev "LtsOpgLink: waarschuwingen die niet van een stijllinter komen ($NW)"
  ax_soft LtsOpgLink.disproof "$W/logs/lean-LtsOpgLink.out" || return 1
  must_fail LtsOpgLinkNegD || return 1
  must_fail LtsOpgLinkNegH || return 1
  ka opg LtsOpgStmt LtsOpgLink LtsOpgStmt.Stmt LtsOpgLink.disproof || return 1
  target_nanoda opg LtsOpgLink LtsOpgLink.disproof --require "$EXO" --require OMA.S_opg_smooth_4_dimensional_poincare_conjecture.main || true
}
step6a; S6A=$?
step6b; S6B=$?
procs_left

# ---- 7 leanchecker afwachten ---------------------------------------------------------------------------------
stamp "7 leanchecker afwachten (gestart $(( $(date +%s) - LC_T0 )) s geleden)"
wait "$LC_PID"; LC_PID=''
read -r lc_rc lc_ms lc_kb lc_cg < "$W/state/lc.res"
printf 'leanchecker               exit %-3s %9d ms  VmHWM %6d MB  cgroup-piek %6d MB (%s van memory.max)\n' "$lc_rc" "$lc_ms" $(( lc_kb / 1024 )) $(( lc_cg / 1024 )) "$(pct "$lc_cg")"
show_full "$W/logs/leanchecker.out" stdout; show_full "$W/logs/leanchecker.err" stderr
if (( lc_rc == 0 )) && [[ ! -s $W/logs/leanchecker.out && ! -s $W/logs/leanchecker.err ]]; then LC_CLS="GEACCEPTEERD (exit 0, geen uitvoer)"
elif (( lc_rc == 124 )); then LC_CLS="GEWEIGERD, geen uitspraak (tijdgrens 4 u)"
elif (( lc_rc > 128 )); then LC_CLS="GEWEIGERD, geen uitspraak (signaal $(( lc_rc - 128 )))"
elif grep -qiE 'kernel|type mismatch|declaration' "$W/logs/leanchecker.out" "$W/logs/leanchecker.err"; then LC_CLS="AFGEWEZEN? exit $lc_rc met een kernelmelding (zie uitvoer)"
else LC_CLS="GEWEIGERD, geen uitspraak (exit $lc_rc, onbekende uitvoer)"; fi
echo "leanchecker: $LC_CLS"
[[ $LC_CLS == GEACCEPTEERD* ]] || dev "leanchecker: $LC_CLS"

# ---- 1' hashes eind -------------------------------------------------------------------------------------------
stamp "1' hashes EIND, vergeleken met het begin"
procs_left; (( PROCS_LEFT == 0 )) || dev "restprocessen aan het eind"
hash_snapshot eind
if cmp -s "$W/state/oai-oleans-begin.sha256" "$W/state/oai-oleans-eind.sha256"; then echo "OAI-.olean's: eind = begin (2.545)"; else diff "$W/state/oai-oleans-begin.sha256" "$W/state/oai-oleans-eind.sha256" | head; dev "OAI-.olean's gewijzigd"; fi
if cmp -s "$W/state/pkg-lib-begin.sha256" "$W/state/pkg-lib-eind.sha256"; then echo "pakketten (lib): eind = begin"; else diff "$W/state/pkg-lib-begin.sha256" "$W/state/pkg-lib-eind.sha256" | head; dev "pakketten gewijzigd"; fi
cp "$W/state/oai-oleans-eind.sha256" /buildq/out/p4k-oai-oleans-eind.sha256
bins_check 80; inputs_check 80
(cd "$IB" && sha256sum --quiet --strict -c SUMS) || dev "invoer B gewijzigd"
sha256sum "$BW"/olean/*.olean
stamp "samenvatting B"; printf '%s\n' "${SUMMARY[@]}"
echo "stap 5 (nanoda gericht): status $S5; ${NANODA_RES[thm]:-geen uitkomst}"
echo "stap 6a (brug a, bouwerkant): status $S6A; nanoda ${NANODA_RES[linka]:-geen uitkomst}"
echo "stap 6b (brug b, opg): status $S6B; nanoda ${NANODA_RES[opg]:-geen uitkomst}; ${OPG_NOTE:-bewijs compileert}"
echo "stap 4 (leanchecker): $LC_CLS"
if (( ${#DEV[@]} )); then printf 'AFWIJKING: %s\n' "${DEV[@]}"; fail "B met ${#DEV[@]} afwijking(en)" 77; fi
stamp "B KLAAR: alles zoals verwacht"
exit 0
