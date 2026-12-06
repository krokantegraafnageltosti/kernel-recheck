#!/usr/bin/env bash
# p4r2.sh: herstelronde poincare4 (2026-12-05), in de BOUWER, op de bestaande build in /work/p4 (231fff3,
# Lean 4.34.1, Mathlib d13f23b). Ja van de eigenaar op stap 2 en 3 van de herstelopdracht. Niets openbaars, haalt NIETS op.
#   2  brug a, bouwerkant: alleen de ontbrekende negatieve controle (koppeling aan N1 en N2 moet falen)
#   3  brug b (opg): echte formulering, bewijs uit OAI.Yamabe.exotic_four_sphere_exists, N1/N2 (directe koppeling
#      moet falen; tactiekbewijs op N1 moet falen; tactiekbewijs op N2 alleen ter informatie), KernelAudit, nanoda gericht
# Elke afwijking: STOP (geen omweg, geen herhaling). Tijd met date (geen /usr/bin/time).
# Exitcodes: 0 zoals verwacht | 8 programma ontbreekt | 20 omgeving | 30 hash | 31 Lean | 36 werkmap | 41 restprocessen
#   46 N1/N2 compileren niet als formulering | 50 brug a negatief | 60 nanoda-binary | 62 invoer | 63 rooktest nanoda
#   70 opg-formulering | 71 opg-bewijs | 72 opg negatief | 73 KernelAudit | 75 nanoda gericht | 80 eindhashes
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
Z0D=$KC/z0
F0=/buildq/files/z0
I=/buildq/files/p4r2
B=/work/p4; P=$B/proj; M=$B/src/math
W0=$B/k3
W=$W0/r2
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
SHA_SRCLIST=6c98e096f0a74d6f5a3da63c7de1e2705aec38b3ae6e898a38fec5dddee4f205
SHA_OAI_BEGIN=dfdd71046072852a6c89615eb126aaa2c63536e1a0dc87a21d9bf8299becdedd
SHA_PKG_BEGIN=ac03249ad16d996206917e382962a0e61d52a646ee366b60561ffd85df96cd50
SHA_COPY=54739180aae669fa36a02f89dd2e1748142bb8bfab8d85ae3743a08605d8bbff
SHA_OPG=257f72c72bc3b628063c7c06aa838b7cba9c54400dcf7e67ec19e788f7ff1918
SHA_FOURSPHERE=d96c74d7fa6eeeeedc76a894c37a7c466f350995e4c9149f7a85e7ed17c5b20a
I_LIST_SHA=5219839bbc08fe98a13d2875c8936c274849a64b372467e6b23da78a8a065d70
THM=OAI.Geometry.SmoothPoincare.smooth_dimension_four_false
EXO=OAI.Yamabe.exotic_four_sphere_exists
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'
ACCEPT_SKIP=''; CFG_MODE=''
declare -a SUMMARY
declare -A R; KEYS=(a-N1-formulering a-N2-formulering a-N1-koppeling a-N2-koppeling opg-formulering opg-N1-formulering opg-N2-formulering
  opg-stmt opg-bewijs opg-axioms opg-N1-koppeling opg-N2-koppeling opg-N1-tactiek opg-N2-tactiek-info KernelAudit nanoda eindhashes)
for k in "${KEYS[@]}"; do R[$k]="NIET GEDRAAID"; done
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
MEMMAX=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
mem()   { for f in memory.max memory.peak memory.current; do printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done
          printf 'oom_kill=%s\n' "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
summary() { echo; echo "=== samenvatting (alleen wat werkelijk gedraaid heeft; anders NIET GEDRAAID)"
  for k in "${KEYS[@]}"; do printf '  %-20s %s\n' "$k" "${R[$k]}"; done; printf '%s\n' "${SUMMARY[@]}"; }
HASH_BEGIN_DONE=0
trap 'rc=$?; if (( HASH_BEGIN_DONE && rc != 0 )); then stamp "eindhashes na afwijking"; ( hash_snapshot eind-na-stop ) && R[eindhashes]="gelijk aan begin (na stop)" || R[eindhashes]="AFWIJKING of niet gelukt (na stop)"; fi
  summary; stamp "einde (exit $rc)"; mem; df -h /work | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)

stamp "0a programma's (command -v, in deze container)"
for p in bash env sha256sum find sort xargs python3 date grep sed head tail cat cp mv mkdir rm wc cut tr stat df du sleep git chmod; do
  w=$(command -v "$p") || fail "$p ontbreekt in de bouwer" 8; echo "  $p -> $w"; done
[[ -f $I/SUMS && $(sha256sum < "$I/SUMS" | cut -c1-64) == "$I_LIST_SHA" ]] || fail "SUMS van de invoer ontbreekt of wijkt af" 62
(cd "$I" && sha256sum --quiet --strict -c SUMS) || fail "invoer wijkt af van SUMS" 62
echo "invoer: $(wc -l < "$I/SUMS") bestanden kloppen met SUMS ($I_LIST_SHA)"
# shellcheck source=/dev/null
. "$I/funcs.sh"   # measure mline classify show_full mkcfg run sha need_sha count_msgs (letterlijk uit p4k, f88e1195…)

procs_left() { local n=0 p c self=$$
  for p in /proc/[0-9]*; do [[ ${p#/proc/} == "$self" ]] && continue
    c=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null) || continue
    case $c in *"$TC/bin/"*|*nanoda_bin*|*lean4export*) echo "  rest: pid ${p#/proc/}: ${c:0:200}"; n=$((n+1)) ;; esac
  done; PROCS_LEFT=$n; echo "lean/lake/lean4export/nanoda-processen (via /proc): $n"; }
L4E=$Z0D/l4e/.lake/build/bin/lean4export
bins_check() { need_sha "$TC/bin/lean" "$SHA_LEAN" "$1"; need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" "$1"; need_sha "$TC/bin/lake" "$SHA_LAKE" "$1"
  need_sha "$Z0D/bin/nanoda_bin" "$BIN_SHA" "$1"; need_sha "$L4E" "$L4E_SHA" "$1"; }
LP=$P/.lake/build/lib/lean; for p in "$P"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
BW=$W/b; LPB=$LP:$BW/olean
NB=$W/bin/nanoda_bin
hash_snapshot() {  # <label>: OAI-.olean's en pakket-lib-mappen, vergeleken met het begin van fase 3 (p4kA)
  local l=$1 s a b; s=$(date +%s)
  (cd "$P/.lake/build/lib/lean" && find OAI -type f -name '*.olean' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/oai-oleans-$l.sha256"
  a=$(sha "$W/state/oai-oleans-$l.sha256"); echo "OAI-.olean's ($l): $(wc -l < "$W/state/oai-oleans-$l.sha256"), lijst-sha256 $a"
  [[ $a == "$SHA_OAI_BEGIN" ]] || fail "OAI-.olean-lijst wijkt af van het begin van fase 3 ($l)" 30
  (cd "$P/.lake/packages" && find . -type f -path '*/.lake/build/lib/lean/*' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/pkg-lib-$l.sha256"
  b=$(sha "$W/state/pkg-lib-$l.sha256"); echo "pakket-lib-mappen ($l): $(wc -l < "$W/state/pkg-lib-$l.sha256"), lijst-sha256 $b"
  [[ $b == "$SHA_PKG_BEGIN" ]] || fail "pakketlijst wijkt af van het begin van fase 3 ($l)" 30
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "toolchain of vertrouwde Mathlib veranderd ($l)" 30
  (cd "$M" && find lean -type f -name '*.lean' -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/src-$l.sha256"
  [[ $(sha "$W/state/src-$l.sha256") == "$SHA_SRCLIST" ]] || fail "bron-sha256-lijst wijkt af ($l)" 30
  bins_check 30
  echo "hashes $l: alles gelijk aan het begin van fase 3 ($(( $(date +%s) - s )) s)"
}

stamp "0b omgeving"
uname -srm; echo "cpu's (nproc): $(nproc), cpu.max: $(cat /sys/fs/cgroup/cpu.max 2>/dev/null)"; mem
[[ $MEMMAX == 51539607552 ]] || fail "memory.max is niet 48 GiB" 20
df -h /work /buildq | sed 's/^/df: /'
free_gb=$(df -BG --output=avail /work | tail -1 | tr -dc 0-9); (( free_gb >= 30 )) || fail "minder dan 30 GB vrij op /work" 20
echo "proxyvariabelen in de bouwer: $(env | grep -ic proxy) (niet doorgegeven)"
procs_left; (( PROCS_LEFT == 0 )) || fail "er draaien al lean- of nanoda-processen" 41
[[ -e $W ]] && fail "$W bestaat al; niets overschreven" 36
mkdir -p "$W"/{home,tmp,cfg,out,logs,exp,bin,state,tests} "$BW"/{own,olean} || fail "kan $W niet aanmaken" 36
need_sha "$F0/z0.sha256" "$Z0_LIST_SHA" 62; (cd "$F0" && sha256sum --quiet --strict -c z0.sha256) || fail "z0 wijkt af" 62
bins_check 31
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
mh=$(cat "$P/.lake/packages/mathlib/.git/HEAD"); echo "Mathlib .git/HEAD: $mh"; [[ $mh == "$MATHLIB_COMMIT" ]] || fail "Mathlib niet op $MATHLIB_COMMIT" 30
need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 30
[[ $(git -C "$M" -c protocol.allow=never rev-parse HEAD) == 231fff3d84657fd4e36282e32c099d048bbe6b68 ]] || fail "kloon niet op 231fff3" 30
echo "kloon: HEAD 231fff3d84657fd4e36282e32c099d048bbe6b68"
need_sha "$M/lean/OAI/Yamabe/FourSphere.lean" "$SHA_FOURSPHERE" 30
echo "OAI/Yamabe/FourSphere.lean in de build is byte-gelijk aan de gelezen kopie ($SHA_FOURSPHERE)"
need_sha "$W0/b/own/LtsP4.lean" "$SHA_COPY" 30
echo "gekoppelde kopie uit p4kB ($W0/b/own/LtsP4.lean): $SHA_COPY"
cp "$I"/own/*.lean "$BW/own/"; cp "$KC/run3/KernelAudit.lean" "$BW/own/KernelAudit.lean"; need_sha "$BW/own/KernelAudit.lean" "$SHA_KA" 30
need_sha "$BW/own/LtsP4.lean" "$SHA_COPY" 62; need_sha "$BW/own/OpgStmt.lean" "$SHA_OPG" 62
cp "$F0/expscan.py" "$W/expscan.py"; need_sha "$W/expscan.py" "$SHA_EXPSCAN" 62
cp -r "$F0/tests/." "$W/tests/"
cp "$Z0D/bin/nanoda_bin" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 60
hv=$("${RUNENV[@]}" "$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "nanoda --help: '$hv'" 60; echo "nanoda --help: $hv"
stamp "1 hashes begin"
hash_snapshot begin; HASH_BEGIN_DONE=1

bcomp() {  # <Module>: compileren naar $BW/olean; zet BC_RC, NE, NS, NW, NL
  local m=$1
  measure "lean-$m" 3600000 "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPB" bash -c 'cd "$1" && shift && exec "$@"' _ "$BW/own" \
    "$TC/bin/lean" -DautoImplicit=false -R . -o "$BW/olean/$m.olean" "$m.lean"
  BC_RC=$MEAS_RC; mline "lean-$m"; cat "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" | cut -c1-400 | head -60
  count_msgs "$W/logs/lean-$m.out" "$W/logs/lean-$m.err"
  echo "module $m: exit $BC_RC, errors $NE, sorry $NS, waarschuwingen $NW (stijl $NL)"
}
must_compile() {  # <Module> <sleutel> <verwacht aantal sorry>: exit 0, 0 errors, precies zoveel sorry (overige waarschuwingen worden getoond en geteld)
  bcomp "$1"
  if (( BC_RC == 0 && NE == 0 && NS == $3 )); then R[$2]="compileert (exit 0, errors 0, sorry $NS, overige waarschuwingen $(( NW - NS )), ${MEAS_MS} ms)"; return 0; fi
  R[$2]="COMPILEERT NIET ZOALS VERWACHT (exit $BC_RC, errors $NE, sorry $NS, waarschuwingen $NW)"; return 1
}
must_fail() {  # <Module> <sleutel> <regel>: afgewezen door Lean met fout(en) alleen op die regel; geen kill of tijd
  bcomp "$1"; local f=$W/logs/lean-$1 other
  other=$(cat "$f.out" "$f.err" | grep -E ':[0-9]+:[0-9]+: error' | grep -vc "^$1.lean:$3:")
  if (( BC_RC != 0 && BC_RC < 124 && NE > 0 && other == 0 )) && ! grep -Eqi "$SIGS|heartbeat|maximum recursion|timeout" "$f.out" "$f.err"; then
    R[$2]="AFGEWEZEN zoals verwacht (exit $BC_RC, $NE fout(en) op r. $3, ${MEAS_MS} ms)"; return 0; fi
  R[$2]="AFWIJKING: niet afgewezen zoals verwacht (exit $BC_RC, errors $NE, buiten r. $3: $other)"; return 1
}
ax_ok() {  # <naam> <log>
  local t=$1 axl a
  axl=$(grep -o "'$t' depends on axioms: \[[^]]*\]" "$2" | sed 's/.*\[//; s/\]$//' | tr -d ' ' | tr ',' '\n' | grep -v '^$' | LC_ALL=C sort | tr '\n' ' ')
  echo "#print axioms $t: [$axl]"; [[ -n $axl ]] || return 1
  for a in $axl; do [[ $a == propext || $a == Classical.choice || $a == Quot.sound ]] || return 1; done
}

stamp "2 brug a, bouwerkant: N1 en N2 eerst als formulering, daarna de koppeling van $THM eraan (moet falen)"
bcomp LtsP4; (( BC_RC == 0 && NE == 0 && NW == 0 )) || fail "kopie LtsP4 compileert niet schoon" 50
must_compile LtsP4N1 a-N1-formulering 0 || fail "N1 compileert niet als formulering" 46
must_compile LtsP4N2 a-N2-formulering 0 || fail "N2 compileert niet als formulering" 46
must_fail LtsP4N1Link a-N1-koppeling 7 || fail "koppeling aan N1 faalt niet zoals verwacht" 50
must_fail LtsP4N2Link a-N2-koppeling 7 || fail "koppeling aan N2 faalt niet zoals verwacht" 50

stamp "3a brug b: echte opg-formulering ($SHA_OPG) en de N1/N2-formuleringen"
must_compile OpgStmt opg-formulering 1 || fail "OpgStmt compileert niet met precies 1 sorry" 70
must_compile OpgN1 opg-N1-formulering 1 || fail "opg-N1 compileert niet als formulering" 46
must_compile OpgN2 opg-N2-formulering 1 || fail "opg-N2 compileert niet als formulering" 46
must_compile LtsOpgStmt opg-stmt 0 || fail "LtsOpgStmt" 70
stamp "3b bewijs van ¬ (type_of% @main) uit $EXO"
must_compile LtsOpgLink opg-bewijs 0 || fail "LtsOpgLink compileert niet" 71
ax_ok LtsOpgLink.disproof "$W/logs/lean-LtsOpgLink.out" && R[opg-axioms]="binnen propext, Classical.choice, Quot.sound" \
  || { R[opg-axioms]="AFWIJKING"; fail "#print axioms LtsOpgLink.disproof onverwacht" 71; }
stamp "3c negatieve controles opg: directe koppeling aan N1 en N2 moet falen; tactiekbewijs op N1 moet falen"
must_fail LtsOpgN1Link opg-N1-koppeling 7 || fail "directe koppeling aan opg-N1 faalt niet" 72
must_fail LtsOpgN2Link opg-N2-koppeling 7 || fail "directe koppeling aan opg-N2 faalt niet" 72
bcomp LtsOpgTacN1
if (( BC_RC != 0 && BC_RC < 124 && NE > 0 )) && ! grep -Eqi "$SIGS|heartbeat|maximum recursion|timeout" "$W/logs/lean-LtsOpgTacN1.out" "$W/logs/lean-LtsOpgTacN1.err"; then
  R[opg-N1-tactiek]="AFGEWEZEN zoals verwacht (exit $BC_RC, errors $NE, ${MEAS_MS} ms)"; else R[opg-N1-tactiek]="AFWIJKING (exit $BC_RC, errors $NE)"; fail "tactiekbewijs op opg-N1 faalt niet" 72; fi
stamp "3d ter informatie (geen controle): tactiekbewijs op opg-N2; verwacht: compileert, want ¬N2 volgt ook uit de exotische S4"
bcomp LtsOpgTacN2; R[opg-N2-tactiek-info]="exit $BC_RC, errors $NE, sorry $NS, waarschuwingen $NW (${MEAS_MS} ms)"
(( BC_RC == 0 && NE == 0 )) && { ax_ok LtsOpgTacN2.disproof "$W/logs/lean-LtsOpgTacN2.out" || true; }

stamp "3e KernelAudit 31727c75 (zonder initializers): LtsOpgLink.disproof heeft het type LtsOpgStmt.Stmt"
measure ka-opg 3600000 "$W/logs/ka-opg.out" "$W/logs/ka-opg.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPB" bash -c 'cd "$1" && shift && exec "$@"' _ "$BW/own" \
  "$TC/bin/lean" --run KernelAudit.lean LtsOpgStmt LtsOpgLink LtsOpgStmt.Stmt LtsOpgLink.disproof OAI LtsOpgLink \
  --groups Brug=LtsOpgLink Formulering=LtsOpgStmt,OpgStmt OAI=OAI Mathlib=Mathlib Lean-kern=Init,Std,Lean \
  --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler "$EXO" OMA.S_opg_smooth_4_dimensional_poincare_conjecture.main
mline ka-opg; grep -v '^  [0-9]' "$W/logs/ka-opg.out" | head -60; head "$W/logs/ka-opg.err"
o=$W/logs/ka-opg.out
if (( MEAS_RC == 0 )) && grep -qx 'KERNELAUDIT: OK' "$o" && grep -qxF "KERNEL: LtsOpgLink.disproof heeft het type LtsOpgStmt.Stmt (geaccepteerd)" "$o" \
   && grep -qE "^formulering gebruikt [0-9]+ constanten; ontbrekend: \[\]; uit niet-vertrouwde modules: \[\]$" "$o" \
   && grep -qx 'ontbrekende constanten: \[\]' "$o" && grep -qx 'unsafe/partial in afhankelijkheden: \[\]' "$o"; then
  for a in sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler; do
    grep -q "^NIET IN AFSLUITING: $a " "$o" || { R[KernelAudit]="AFWIJKING: $a in de afsluiting"; fail "KernelAudit: $a in de afsluiting" 73; }; done
  R[KernelAudit]="OK (exit 0, ${MEAS_MS} ms)"
else R[KernelAudit]="KEURT AF of mist een verwachte regel (exit $MEAS_RC)"; fail "KernelAudit opg" 73; fi
grep -E "^(IN AFSLUITING|NIET IN AFSLUITING): ($EXO|OMA\.S_opg_smooth_4_dimensional_poincare_conjecture\.main) " "$o" || echo "(geen IN/NIET-regel voor $EXO of main gevonden)"

stamp "3f nanoda 0.4.33 gericht op LtsOpgLink.disproof (alleen de drie axioma's, hard error)"
T=$W/tests; bad=0
run r2-smoke-accept      "$T/pos-def.ndjson"          1 60000 GEACCEPTEERD; (( RUN_OK )) || bad=1
run r2-smoke-reject-type "$T/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN;    (( RUN_OK )) || bad=1
run r2-smoke-unpermitted "$T/neg-axiom.ndjson"        1 60000 AFGEWEZEN;    (( RUN_OK )) || bad=1
(( bad )) && { R[nanoda]="rooktest wijkt af"; fail "rooktest nanoda wijkt af" 63; }
measure export-opg $((2*3600*1000)) "$W/exp/opg.ndjson" "$W/logs/export-opg.err" "${LEANENV[@]}" LEAN_PATH="$LPB" "$L4E" LtsOpgLink -- LtsOpgLink.disproof
mline export-opg; head -20 "$W/logs/export-opg.err"
(( MEAS_RC == 0 )) || { R[nanoda]="export mislukt (exit $MEAS_RC)"; fail "export" 75; }
f=$W/exp/opg.ndjson; echo "opg.ndjson: $(stat -c %s "$f") B, $(wc -l < "$f") regels, sha256 $(sha "$f")"
head -1 "$f" | grep -q '"format":{"version":"3.1.0"}' && head -1 "$f" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || { R[nanoda]="exportkop onverwacht"; fail "exportkop" 75; }
sn=$(grep -c '"str":"sorryAx"' "$f"); echo "naam sorryAx in de export: $sn keer"; (( sn == 0 )) || { R[nanoda]="sorryAx in export"; fail "sorryAx in de export" 75; }
measure expscan-opg 3600000 "$W/logs/expscan-opg.txt" "$W/logs/expscan-opg.err" python3 -I "$W/expscan.py" "$f" \
  --require LtsOpgLink.disproof --require "$EXO" --require OAI.Yamabe.ExoticFourSphereExists
es=$MEAS_RC; mline expscan-opg; grep -v '^eerste sleutels' "$W/logs/expscan-opg.txt"; cat "$W/logs/expscan-opg.err"
(( es == 0 )) || { R[nanoda]="expscan exit $es"; fail "export niet schoon" 75; }
n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-opg.txt")
run nanoda-opg "$f" 8 $((4*3600*1000)) GEACCEPTEERD
cat "$W/cfg/nanoda-opg.json"; show_full "$W/out/nanoda-opg.out" stdout; show_full "$W/out/nanoda-opg.err" stderr
echo "telling: nanoda ${CLS_N:-—}, export $n; uitkomst $CLS ($CLS_WHY)"
if [[ $CLS == GEACCEPTEERD && $CLS_N == "$n" ]]; then R[nanoda]="GEACCEPTEERD, $CLS_N = $n (export $(sha "$f"))"
else R[nanoda]="$CLS, N=${CLS_N:-—}, export $n"; fail "nanoda gericht" 75; fi

stamp "4 hashes eind"
procs_left; (( PROCS_LEFT == 0 )) || fail "restprocessen" 41
HASH_BEGIN_DONE=0; hash_snapshot eind; R[eindhashes]="gelijk aan begin (OAI $SHA_OAI_BEGIN, pakketten $SHA_PKG_BEGIN, bronnen, binaries)"
sha256sum "$BW"/olean/*.olean "$W"/exp/*.ndjson 2>/dev/null
stamp "KLAAR: alles zoals verwacht"
