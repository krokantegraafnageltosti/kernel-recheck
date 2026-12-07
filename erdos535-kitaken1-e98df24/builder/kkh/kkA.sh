#!/usr/bin/env bash
# kkA.sh: HOOFDSTAP herkeuring KitaKen1/erdos535-equal-pairwise-gcds @ e98df24, verzoek A, in de BOUWER.
# Opdracht 2026-12-07 (de eigenaar): hashcontrole vooraf; importsluiting KoppelKK535 tellen; Lts535K (eigen kopie,
# alleen Mathlib); KoppelKK535 (drie koppelingen zonder omzetting) + #print axioms; KernelAudit op strong, main,
# first + negatieve controle met sorry; hashcontrole na. Haalt NIETS op (geen git, curl of lake).
# Alle Lean-aanroepen onder env -i zonder proxyvariabelen. Uitvoer onder /work/kk535-e98df24/hoofd; naar
# /buildq/out alleen het log.
# Poging 2 (a2): sorry-telling herkent nu ook `sorry` (Lean 4.34); warnings geteld als ": warning:".
# Exit: 0 ok | 20 omgeving | 21 ruimte | 22 werkmap hoofd bestaat al | 30-34 hash wijkt af vooraf
#   | 40 Lts535K compileert niet | 41 NegKK535 compileert niet | 50 KoppelKK535 (koppeling) compileert niet
#   | 51 onverwacht axioma in #print axioms | 52 ModCount mislukt | 60 KernelAudit positief niet OK
#   | 61 negatieve controle niet afgewezen | 70 hashes tussendoor/na wijken af
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; UT=$KC/untrusted
W=/work/kk535-e98df24
H=$W/hoofd-a2   # hoofd/ is van de eerste poging (exit 41, eigen telfout), blijft staan
F=/buildq/files/kkh
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_L4E=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
SHA_NANODA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
SHA_PINS=837a05640cc0d60a5a3539877ce9d3d3ca28fa0ab791734f9088a80a0167d55c
SHA_LIST=c74fa120c0bd866d924d699153ba363e561a4d41c2ac162a9b5e1b4d8476a08f
KA_LIMIT_MS=2700000   # 45 min per KernelAudit-aanroep
MIN_FREE_GB=60

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
oomk()  { sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?; }
mem()   { printf 'memory.max=%s memory.peak=%s memory.current=%s oom_kill=%s\n' "$(cg memory.max)" "$(cg memory.peak)" "$(cg memory.current)" "$(oomk)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1' EXIT
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
LEANENV=(env -i HOME=/nonexistent PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
declare -a SUMMARY

# measure <label> <limiet_ms> <stdout> <stderr> cmd...: wandklok, VmHWM en RssAnon van het proces, cgroup-max
measure() {
  local label=$1 lim=$2 out=$3 err=$4; shift 4
  local flag=$H/tmp/$label.killed mf=$H/tmp/$label.mem t0 t1 pid poller
  rm -f "$flag"; echo "0 0 0" > "$mf"
  t0=$(date +%s%3N)
  "$@" > "$out" 2> "$err" &
  pid=$!
  ( hwm=0; anon=0; cur=0
    while kill -0 "$pid" 2>/dev/null; do
      st=$(cat "/proc/$pid/status" 2>/dev/null)
      h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
      a=$(sed -n 's/^RssAnon:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
      c=$(( $(cg memory.current) / 1024 ))
      [[ -n $h ]] && (( h > hwm )) && hwm=$h
      [[ -n $a ]] && (( a > anon )) && anon=$a
      (( c > cur )) && cur=$c
      echo "$hwm $anon $cur" > "$mf.t" && mv -f "$mf.t" "$mf"
      if (( $(date +%s%3N) - t0 >= lim )) && [[ ! -e $flag ]]; then : > "$flag"; kill -KILL "$pid" 2>/dev/null; fi
      sleep 0.1
    done ) &
  poller=$!
  wait "$pid"; MEAS_RC=$?
  t1=$(date +%s%3N)
  kill "$poller" 2>/dev/null; wait "$poller" 2>/dev/null
  [[ -e $flag ]] && MEAS_RC=124
  MEAS_MS=$(( t1 - t0 )); read -r MEAS_KB MEAS_ANON MEAS_CG < "$mf"
}
mline() {
  printf '%-26s exit %-3s %9d ms  VmHWM %6d MB  RssAnon-max %6d MB  cgroup.current-max %6d MB' "$1" "$MEAS_RC" \
    "$MEAS_MS" $(( MEAS_KB / 1024 )) $(( MEAS_ANON / 1024 )) $(( MEAS_CG / 1024 ))
}
hergebruik_check() {
  local s; s=$(date +%s)
  need_sha "$TC/bin/lean" "$SHA_LEAN" "$1"
  need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" "$1"
  need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" "$1"
  (cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" "$1"
  echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" "$1"
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" "$1"
  echo "vertrouwde bestanden (toolchain, Mathlib d13f23b + pakketten): ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$KC/run3/KernelAudit.lean" "$SHA_KA" "$1"
  need_sha "$KC/z0/l4e/.lake/build/bin/lean4export" "$SHA_L4E" "$1"
  need_sha "$KC/z0/bin/nanoda_bin" "$SHA_NANODA" "$1"
  need_sha "$F/kk-pins.sha256" "$SHA_PINS" "$1"
  (cd "$W" && sha256sum --quiet --strict -c "$F/kk-pins.sha256") || fail "bronnen of .olean's van KitaKen1 (proefstap) veranderd" "$1"
  echo "KitaKen1: 7 bronnen en 7 .olean's uit de proefstap ongewijzigd"
  echo "($(( $(date +%s) - s )) s)"
}
eigen_snapshot() {  # <uitvoer>: alles wat dit verzoek zelf maakte (bronnen en .olean's)
  (cd "$H" && find src trusted-out out neg-out -type f -print0 2>/dev/null | sort -z | xargs -0 sha256sum) > "$1"
  echo "eigen snapshot $1: $(wc -l < "$1") bestanden, sha256 $(sha "$1")"
}

# ---- 0 omgeving ----------------------------------------------------------------------------------
stamp "0 omgeving"
for c in python3 sha256sum df find xargs awk sed grep sort; do command -v $c >/dev/null || fail "$c ontbreekt" 20; done
uname -srm; echo "cpu.max=$(cg cpu.max)"; mem
grep oom /sys/fs/cgroup/memory.events 2>/dev/null | sed 's/^/vooraf /'
df -h /work /buildq | sed 's/^/  /'
wsrc=$(df -P /work | tail -1 | tr -s ' ' | cut -d' ' -f1); echo "bron van /work: $wsrc"
AV=$(df --output=avail -B1G /work | tail -1 | tr -d ' '); echo "vrij op /work: ${AV} GiB (minimum $MIN_FREE_GB)"
(( AV >= MIN_FREE_GB )) || fail "te weinig ruimte op /work" 21
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }
[[ -d $W/out && -d $W/src ]] || fail "proefstapwerkmap $W ontbreekt" 20
[[ -e $H ]] && fail "$H bestaat al" 22

# ---- 1 hashes vooraf -----------------------------------------------------------------------------
stamp "1 hashcontrole vooraf"
need_sha "$F/kkA.sha256" "$SHA_LIST" 30
(cd "$F" && sha256sum --quiet --strict -c kkA.sha256) || fail "invoer wijkt af van kkA.sha256" 30
cat "$F/kkA.sha256"
hergebruik_check 31
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?) (HEAD-bestand gelezen)"
mkdir -p "$H"/{src,trusted-out,out,neg-out,logs,tmp,ka} || fail "kan $H niet aanmaken" 22
cp "$F/Lts535K.lean" "$F/KoppelKK535.lean" "$F/NegKK535.lean" "$F/ModCount.lean" "$H/src/"
cp "$KC/run3/KernelAudit.lean" "$H/ka/KernelAudit.lean"; need_sha "$H/ka/KernelAudit.lean" "$SHA_KA" 33
(cd "$H/src" && sha256sum *.lean)
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

# compileer <label> <LEAN_PATH> <olean-uit> <bron>: meet, telt errors/warnings/sorry
compileer() {
  local label=$1 lp=$2 o=$3 src=$4 out=$H/logs/$1.out err=$H/logs/$1.err
  measure "$label" 1800000 "$out" "$err" "${LEANENV[@]}" LEAN_PATH="$lp" LEAN_NUM_THREADS=8 \
     "$TC/bin/lean" -DautoImplicit=false -R "$H/src" -o "$o" "$src"
  local line; line=$(mline "$label"); echo "$line"; SUMMARY+=("$line")
  NE=$(cat "$out" "$err" | grep -c 'error:'); NW=$(cat "$out" "$err" | grep -c ': warning:'); NS=$(cat "$out" "$err" | grep -cE "declaration uses [\`']sorry[\`']")
  echo "    errors $NE, warnings $NW, sorry $NS"
  cat "$out" "$err" | grep -v '^$' | head -80 | sed 's/^/    | /'
  [[ -f $o ]] && echo "    olean $(sha "$o")  $(stat -c %s "$o") B"
  return 0
}

# ---- 2 Lts535K (alleen Mathlib op het pad) --------------------------------------------------------
stamp "2 Lts535K compileren (LEAN_PATH alleen vertrouwde Mathlib d13f23b)"
compileer lean-Lts535K "$LP" "$H/trusted-out/Lts535K.olean" "$H/src/Lts535K.lean"
(( MEAS_RC == 0 && NE == 0 && NS == 0 )) || fail "Lts535K compileert niet schoon" 40
# verwacht: 1 warning (ongebruikte variabele `hr`, letterlijk uit de FC-tekst overgenomen)
stamp "2b NegKK535 compileren (alleen Mathlib + Lts535K; verwacht: 1 sorry-waarschuwing)"
compileer lean-NegKK535 "$LP:$H/trusted-out" "$H/neg-out/NegKK535.olean" "$H/src/NegKK535.lean"
(( MEAS_RC == 0 && NE == 0 && NS == 1 )) || fail "NegKK535 niet zoals verwacht" 41

# ---- 3 KoppelKK535 (laadt OAI met initializers) ---------------------------------------------------
stamp "3 KoppelKK535 compileren: drie koppelingen zonder omzetting, + #print axioms"
eigen_snapshot "$H/logs/eigen-voor.sha256"
KLP="$LP:$H/trusted-out:$W/out:$UT/lib:$H/out"
compileer lean-KoppelKK535 "$KLP" "$H/out/KoppelKK535.olean" "$H/src/KoppelKK535.lean"
rcK=$MEAS_RC; nek=$NE; nwk=$NW; nsk=$NS
stamp "3b hashes na KoppelKK535 (er draaide code van anderen)"
hergebruik_check 70
eigen_snapshot "$H/logs/eigen-na3.sha256"
diff <(grep -v ' out/KoppelKK535' "$H/logs/eigen-voor.sha256") <(grep -v ' out/KoppelKK535' "$H/logs/eigen-na3.sha256") \
  && echo "eigen bestanden behalve de nieuwe KoppelKK535.olean: ongewijzigd" || fail "eigen bestanden veranderd" 70
if (( rcK != 0 || nek != 0 || nsk != 0 )); then
  stamp "STOP: een koppeling lukt niet zonder hulp (exit $rcK, errors $nek, sorry $nsk); geen omweg"
  cat "$H/logs/lean-KoppelKK535.out" "$H/logs/lean-KoppelKK535.err"
  exit 50
fi
(( nwk == 0 )) || echo "LET OP: $nwk warnings bij KoppelKK535"
ax=$(cat "$H/logs/lean-KoppelKK535.out" "$H/logs/lean-KoppelKK535.err" | grep -E "depends on axioms|does not depend")
n3=$(grep -c "depends on axioms: \[propext, Classical.choice, Quot.sound\]" <<<"$ax"); odd=$(grep -vc "depends on axioms: \[propext, Classical.choice, Quot.sound\]" <<<"$ax")
echo "#print axioms: $n3 van 6 met precies [propext, Classical.choice, Quot.sound]; anders: $odd"
(( n3 == 6 && odd == 0 )) || fail "onverwacht axioma in #print axioms" 51

# ---- 4 importsluiting tellen ---------------------------------------------------------------------
stamp "4 importsluiting van KoppelKK535 tellen (ModCount, zonder initializers)"
measure modcount 1800000 "$H/logs/modcount.out" "$H/logs/modcount.err" "${LEANENV[@]}" LEAN_PATH="$KLP" \
  "$TC/bin/lean" --run "$H/src/ModCount.lean" KoppelKK535
line=$(mline modcount); echo "$line"; SUMMARY+=("$line"); cat "$H/logs/modcount.out"; head -20 "$H/logs/modcount.err"
(( MEAS_RC == 0 )) || fail "ModCount mislukt" 52

# ---- 5 KernelAudit -------------------------------------------------------------------------------
stamp "5 KernelAudit (run3, zonder initializers), serieel"
UNTR=(OAI Lemmata FixedPointTheorems Erdos535 KoppelKK535 NegKK535)
GRP=(--groups KitaKen1=Erdos535 Koppel=KoppelKK535 Sunflower=OAI.Combinatorics.Sunflower OAI-overig=OAI
     Lemmata=Lemmata FixedPointTheorems=FixedPointTheorems)
HAS=(--has OAI.Combinatorics.Sunflower.erdosRadoSunflower Erdos535.erdos_535 Erdos535.erdos_535.variants.first_open_case
     Erdos535.erdos_535.variants.sunflower_strong Erdos535.AllBigOmega Erdos535.NoConstantPairwiseGcdCoprimeSubsets
     Erdos535.f Lts535K.AllBigOmega Lts535K.NoConstantPairwiseGcdCoprimeSubsets Lts535K.f sorryAx)
ka() {  # <label> <oplossingsmodule> <formulering> <stelling>
  local label=$1 out=$H/logs/$1.out err=$H/logs/$1.err
  measure "$label" "$KA_LIMIT_MS" "$out" "$err" "${LEANENV[@]}" LEAN_PATH="$KLP:$H/neg-out" \
    "$TC/bin/lean" --run "$H/ka/KernelAudit.lean" Lts535K "$2" "$3" "$4" "${UNTR[@]}" "${GRP[@]}" "${HAS[@]}"
  local line; line=$(mline "$label"); echo "$line"; SUMMARY+=("$line")
  sed 's/^/    | /' "$out"; sed 's/^/    E| /' "$err" | head -40
}
ka_ok() {  # <label> <stelling> <formulering>: positief oordeel op de tekst
  local o=$H/logs/$1.out
  (( MEAS_RC == 0 )) && grep -qxF "KERNEL: $2 heeft het type $3 (geaccepteerd)" "$o" \
    && grep -q "uit niet-vertrouwde modules: \[\]$" "$o" && grep -qxF "ontbrekende constanten: []" "$o" \
    && grep -qxF "unsafe/partial in afhankelijkheden: []" "$o" \
    && grep -qE "^AXIOMA'S \(eigen berekening\): #\[(propext|Classical\.choice|Quot\.sound)(, (propext|Classical\.choice|Quot\.sound)){2}\]$" "$o" \
    && grep -qxF "IN AFSLUITING: OAI.Combinatorics.Sunflower.erdosRadoSunflower (module OAI.Combinatorics.Sunflower.FixedBase)" "$o" \
    && grep -q "^NIET IN AFSLUITING: sorryAx" "$o" && ! grep -q "LET OP" "$o" && grep -qxF "KERNELAUDIT: OK" "$o"
}
ka ka-strong KoppelKK535 Lts535K.StatementStrong KoppelKK535.strong
ka_ok ka-strong KoppelKK535.strong Lts535K.StatementStrong; okS=$?; echo "ka-strong: $( ((okS==0)) && echo OK || echo NIET-OK )"
ka ka-main KoppelKK535 Lts535K.Statement KoppelKK535.main
ka_ok ka-main KoppelKK535.main Lts535K.Statement; okM=$?; echo "ka-main: $( ((okM==0)) && echo OK || echo NIET-OK )"
ka ka-first KoppelKK535 Lts535K.StatementFirst KoppelKK535.first
ka_ok ka-first KoppelKK535.first Lts535K.StatementFirst; okF=$?; echo "ka-first: $( ((okF==0)) && echo OK || echo NIET-OK )"
stamp "5b NEGATIEVE CONTROLE: NegKK535.neg (sorry) tegen Lts535K.StatementStrong; moet afgewezen worden"
ka ka-neg NegKK535 Lts535K.StatementStrong NegKK535.neg
o=$H/logs/ka-neg.out
if (( MEAS_RC == 1 )) && grep -q "^AXIOMA'S (eigen berekening): .*sorryAx" "$o" \
   && cat "$o" "$H/logs/ka-neg.err" | grep -qxF "uncaught exception: axioma's of afhankelijkheden niet in orde" \
   && ! grep -qxF "KERNELAUDIT: OK" "$o"; then
  okN=0; echo "ka-neg: AFGEWEZEN wegens sorryAx, zoals verwacht"
else okN=1; echo "ka-neg: NIET zoals verwacht"; fi

# ---- 6 hashes na ---------------------------------------------------------------------------------
stamp "6 hashcontrole na afloop"
hergebruik_check 70
(cd "$H" && sha256sum --quiet -c "$H/logs/eigen-na3.sha256") && echo "eigen bestanden sinds stap 3: ongewijzigd" || fail "eigen bestanden veranderd" 70
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker' || true); echo "restprocessen lean: ${left:-geen}"
du -sh "$H"; df -h /work | tail -1
stamp "samenvatting"
printf '%s\n' "${SUMMARY[@]}"
echo "KernelAudit: strong=$okS main=$okM first=$okF negatief=$okN (0 = zoals verwacht)"
(( okN == 0 )) || fail "negatieve controle niet afgewezen" 61
(( okS == 0 && okM == 0 && okF == 0 )) || fail "KernelAudit positief niet OK" 60
echo "VERZOEK A GESLAAGD"
