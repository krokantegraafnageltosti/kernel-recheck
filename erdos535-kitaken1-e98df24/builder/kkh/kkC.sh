#!/usr/bin/env bash
# kkC.sh: HOOFDSTAP herkeuring KitaKen1/erdos535 @ e98df24, verzoek C, in de BOUWER (na B, niet tegelijk):
# gerichte export van KoppelKK535.{strong,main,first}, expscan, rooktest en negatieve export (NegKK535.neg,
# sorry), daarna nanoda 0.4.33 (7aa17cf) met alleen propext/Classical.choice/Quot.sound en
# unpermitted_axiom_hard_error: true. Hashcontrole vooraf en na afloop. Haalt NIETS op.
# Functies measure/mline/classify/show_full/mkcfg/run/progress letterlijk uit n535.sh (2149d06d…).
# Wacht eerst tot verzoek B (kkB2) klaar is; stopt als B niet GEACCEPTEERD is (afwijking -> stoppen).
# Exit: 0 klaar (uitslag in het log) | 20 omgeving | 21 ruimte | 23 A/B niet in orde of B duurt te lang
#   | 30-36 hash vooraf | 63 rooktest | 64 negatieve controle | 72 export mislukt | 73 vreemd axioma
#   | 74 expscan niet in orde | 80 hashes na afloop
set -uo pipefail
# Poging 2: restprocessen via /proc (ps ontbreekt in de bouwer; kkB eindigde daarop met exit 20).
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; UT=$KC/untrusted
W=/work/kk535-e98df24
H=$W/hoofd-a2
N=$W/hoofd-c
Z=$N
F=/buildq/files/kkh
F0=/buildq/files/z0
NBSRC=/buildq/out/kchk/nanoda_bin-7aa17cf
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_PINS=837a05640cc0d60a5a3539877ce9d3d3ca28fa0ab791734f9088a80a0167d55c
SHA_EIGEN=c422bcfd5bba37eefaf23c281d47a2660aa1da7689803b83837e215e929500e5
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
Z0_LIST_SHA=01ac35164e22f32e39236d0b773b92708ceb887aadfea653de8fa1d41bdd71ee
NANODA_LIMIT_MS=7200000
B_WAIT_S=43200   # hoogstens 12 uur op B wachten
MIN_FREE_GB=60
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
oomk()  { sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?; }
mem()   { printf 'memory.max=%s memory.peak=%s memory.current=%s oom_kill=%s\n' "$(cg memory.max)" "$(cg memory.peak)" \
            "$(cg memory.current)" "$(oomk)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1; du -sh "$N" 2>/dev/null' EXIT
LEANENV=(env -i HOME=/nonexistent PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY
procs() {  # lean-, leanchecker-, lean4export- en nanoda-processen via /proc (ps/pgrep ontbreken in de bouwer)
  local d a
  for d in /proc/[0-9]*; do
    [[ ${d#/proc/} == "$$" || ${d#/proc/} == "$BASHPID" ]] && continue
    a=$( { tr '\0' ' ' < "$d/cmdline"; } 2>/dev/null ) || continue
    case $a in *bin/lean\ *|*bin/leanchecker*|*lean4export*|*nanoda_bin*) echo "pid ${d#/proc/}: ${a:0:200}";; esac
  done
}
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
measure() {
  local label=$1 lim=$2 out=$3 err=$4; shift 4
  local flag=$Z/tmp/$label.killed mf=$Z/tmp/$label.mem t0 t1 pid poller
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
mline() {  # <label>: regel met tijd en geheugen na measure
  printf '%-24s exit %-3s %9d ms  VmHWM %6d MB  RssAnon-max %6d MB  cgroup.current-max %6d MB' "$1" "$MEAS_RC" \
    "$MEAS_MS" $(( MEAS_KB / 1024 )) $(( MEAS_ANON / 1024 )) $(( MEAS_CG / 1024 ))
}
classify() {
  local rc=$1 out=$2 err=$3 last p
  CLS=GEWEIGERD; CLS_WHY="geen herkende uitkomst (exit $rc)"; CLS_N=""
  last=$(grep -v '^[[:space:]]*$' "$out" | tail -1)
  if (( rc == 0 )); then
    if [[ $last =~ ^Checked\ ([0-9]+)\ declarations\ with\ no\ errors$ ]] && ! grep -q 'panicked' "$out" "$err"; then
      CLS=GEACCEPTEERD; CLS_N=${BASH_REMATCH[1]}; CLS_WHY="succesregel, N=$CLS_N"
    else
      CLS_WHY="exit 0 zonder de succesregel (laatste regel: ${last:0:200})"
    fi
  elif (( rc == 1 )) && grep -q '^Error: export file declares unpermitted axiom ' "$err"; then
    CLS=AFGEWEZEN; CLS_WHY="niet-toegestaan axioma: $(grep -m1 '^Error: export file declares unpermitted axiom ' "$err")"
  elif (( rc == 101 )); then
    p=$(grep -m1 'panicked at ' "$err")
    if [[ $p =~ panicked\ at\ src/(tc|inductive|quot)\.rs:[0-9]+:[0-9]+: ]] && ! grep -Eqi "$SIGS" "$out" "$err"; then
      CLS=AFGEWEZEN; CLS_WHY="typechecker: ${p#*panicked at }"
    else
      CLS_WHY="exit 101 zonder herkende typecheckermelding (${p:-geen panic-regel})"
    fi
  elif (( rc == 124 )); then CLS_WHY="tijdslimiet bereikt"
  elif (( rc == 2 )); then CLS_WHY="nanoda weigert (exit 2): $(head -c 300 "$err")"
  elif (( rc > 128 )); then CLS_WHY="signaal $(( rc - 128 ))"
  fi
}
show_full() {
  local f=$1 n; n=$(wc -l < "$f")
  echo "    --- $2 ($n regels, $(stat -c %s "$f") B)"
  if (( n <= 200 )); then sed 's/^/    | /' "$f"
  else head -120 "$f" | sed 's/^/    | /'; echo "    | … ($(( n - 170 )) regels weggelaten; volledig in $f)"; tail -50 "$f" | sed 's/^/    | /'; fi
}
mkcfg() {  # <bestand> <export> <threads>
  cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
}
run() {
  local label=$1 f=$2 th=$3 lim=$4 want=$5; shift 5
  local cfg=$Z/cfg/$label.json out=$Z/out/$label.out err=$Z/out/$label.err line ok
  mkcfg "$cfg" "$f" "$th"
  measure "$label" "$lim" "$out" "$err" "$@" "${RUNENV[@]}" "$NB" "$cfg"
  classify "$MEAS_RC" "$out" "$err"
  ok=AFWIJKING; [[ $CLS == "$want" ]] && ok=ok; [[ $want == INFO ]] && ok=info
  line=$(printf '%-22s exit %-3s %-12s verwacht %-12s %9d ms  VmHWM %6d MB  %s' "$label" "$MEAS_RC" "$CLS" "$want" \
         "$MEAS_MS" $(( MEAS_KB / 1024 )) "$ok")
  echo "$line"; SUMMARY+=("$line"); echo "    reden: $CLS_WHY"
  if [[ $CLS != GEACCEPTEERD || $want == INFO ]]; then show_full "$out" stdout; show_full "$err" stderr; fi
  RUN_OK=0; [[ $ok != AFWIJKING ]] && RUN_OK=1
  return 0
}
progress() {
  local pid=$1 t0=$2 rchar st hwm anon thr names busy
  rchar=$(sed -n 's/^rchar: //p' "/proc/$pid/io" 2>/dev/null)
  st=$(cat "/proc/$pid/status" 2>/dev/null)
  hwm=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  anon=$(sed -n 's/^RssAnon:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  thr=$(sed -n 's/^Threads:[[:space:]]*//p' <<<"$st")
  # workers thread_i: naam, toestand, CPU-seconden (utime+stime)
  busy=""
  for t in /proc/$pid/task/*; do
    names=$(cat "$t/comm" 2>/dev/null) || continue
    [[ $names == thread_* ]] || continue
    busy+=" ${names#thread_}:$(awk '{sub(/^.*\) /,""); printf "%s/%d", $1, ($12+$13)/100}' "$t/stat" 2>/dev/null)"
  done
  printf '[voortgang +%6ds] gelezen %s/%s B (%s%%) | threads %s | workers(id:toestand/cpu-s)%s | RssAnon %d MB VmHWM %d MB | cgroup %d MB oom_kill %s\n' \
    $(( ($(date +%s%3N) - t0) / 1000 )) "${rchar:-?}" "$EXP_BYTES" \
    "$( [[ -n $rchar ]] && echo $(( rchar * 100 / EXP_BYTES )) || echo ?)" "${thr:-?}" "${busy:- geen}" \
    $(( ${anon:-0} / 1024 )) $(( ${hwm:-0} / 1024 )) $(( $(cg memory.current) / 1048576 )) "$(oomk)"
}
werkmap_check() {  # <exitcode bij afwijking>
  local x=$1 s; s=$(date +%s)
  need_sha "$TC/bin/lean" "$SHA_LEAN" "$x"
  need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" "$x"
  need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" "$x"
  (cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" "$x"
  echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" "$x"
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" "$x"
  echo "vertrouwde bestanden: ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$KC/run3/KernelAudit.lean" "$SHA_KA" "$x"
  need_sha "$F/kk-pins.sha256" "$SHA_PINS" "$x"
  (cd "$W" && sha256sum --quiet --strict -c "$F/kk-pins.sha256") || fail "bronnen of .olean's van KitaKen1 veranderd" "$x"
  echo "KitaKen1: 7 bronnen en 7 .olean's ongewijzigd"
  need_sha "$H/logs/eigen-na3.sha256" "$SHA_EIGEN" "$x"
  (cd "$H" && sha256sum --quiet --strict -c logs/eigen-na3.sha256) || fail "eigen bestanden uit A veranderd" "$x"
  echo "eigen bestanden uit A: ongewijzigd"
  need_sha "$NBSRC" "$BIN_SHA" "$x"
  need_sha "$KC/z0/bin/nanoda_bin" "$BIN_SHA" "$x"
  need_sha "$KC/z0/l4e/.lake/build/bin/lean4export" "$L4E_SHA" "$x"
  echo "($(( $(date +%s) - s )) s)"
}

# ---- 0. op B wachten, omgeving -------------------------------------------------------------------
stamp "0a wachten op verzoek B (kkB2)"
w0=$(date +%s)
until [[ -e /buildq/out/kkB2.exit ]]; do
  (( $(date +%s) - w0 > B_WAIT_S )) && fail "B na $B_WAIT_S s nog niet klaar" 23
  sleep 60
done
echo "kkB.exit gevonden na $(( $(date +%s) - w0 )) s: exit $(cat /buildq/out/kkB2.exit)"
[[ $(cat /buildq/out/kkB2.exit) == 0 ]] || fail "verzoek B eindigde met exit $(cat /buildq/out/kkB2.exit)" 23
grep -q '^VERZOEK B KLAAR: GEACCEPTEERD$' /buildq/out/kkB2.log || fail "verzoek B niet GEACCEPTEERD (zie kkB.log)" 23
sleep 30
stamp "0b omgeving"
uname -srm; echo "cpu.max=$(cg cpu.max)"; mem
df -h /work /buildq 2>&1
wsrc=$(df -P /work | tail -1 | tr -s ' ' | cut -d' ' -f1); echo "bron van /work: $wsrc"
AV=$(df --output=avail -B1G /work | tail -1 | tr -d ' '); echo "vrij op /work: ${AV} GiB (minimum $MIN_FREE_GB)"
(( AV >= MIN_FREE_GB )) || fail "te weinig ruimte op /work" 21
for c in python3 sha256sum df awk sed grep tr; do command -v $c >/dev/null || fail "$c ontbreekt" 20; done
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
left=$(procs)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }
[[ -e $N ]] && fail "$N bestaat al" 20

# ---- 1. hashes -----------------------------------------------------------------------------------
stamp "1 hashes vooraf"
werkmap_check 30
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
hv=$("${RUNENV[@]}" "$KC/z0/bin/nanoda_bin" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "--help: '$hv'" 36; echo "--help: $hv"
need_sha "$F0/z0.sha256" "$Z0_LIST_SHA" 33
(cd "$F0" && sha256sum --quiet --strict -c z0.sha256) || fail "invoer Z0 (tests, expscan) wijkt af" 33
mkdir -p "$N"/{tmp,cfg,out,logs,exp} || fail "kan $N niet aanmaken" 20
cp "$F0/expscan.py" "$N/"; cp -r "$F0/tests" "$N/tests"
NB=$N/nanoda_bin; cp "$KC/z0/bin/nanoda_bin" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 36
L4E=$KC/z0/l4e/.lake/build/bin/lean4export
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
KLP="$LP:$H/trusted-out:$W/out:$UT/lib:$H/out"

# ---- 2. rooktest ---------------------------------------------------------------------------------
stamp "2 rooktest (indeling als Z0/n535)"
T=$N/tests; bad=0
run smoke-accept       "$T/pos-def.ndjson"          1 60000 GEACCEPTEERD; (( RUN_OK )) || bad=1
run smoke-reject-type  "$T/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN;    (( RUN_OK )) || bad=1
run smoke-unpermitted  "$T/neg-axiom.ndjson"        1 60000 AFGEWEZEN;    (( RUN_OK )) || bad=1
run smoke-decline      "$T/decline-backref.ndjson"  1 60000 GEWEIGERD;    (( RUN_OK )) || bad=1
run smoke-dup-panic    "$T/smoke-dup.ndjson"        1 60000 GEWEIGERD;    (( RUN_OK )) || bad=1
run smoke-timeout      "$T/pos-def.ndjson"          1 1000  GEWEIGERD bash -c 'sleep 30; exec "$@"' _; (( RUN_OK )) || bad=1
run smoke-signal       "$T/pos-def.ndjson"          1 60000 GEWEIGERD bash -c 'kill -KILL $$' _; (( RUN_OK )) || bad=1
run info-spoof94       "$T/info-spoof94.ndjson"     1 60000 INFO
python3 -I "$N/expscan.py" "$T/info-spoof94.ndjson" > "$N/logs/expscan-spoof.txt"; e=$?
(( e == 3 )) && echo "    expscan op spoof94: exit 3, zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; bad=1; }
(( bad )) && fail "rooktest wijkt af" 63

# ---- 2b. negatieve controles ---------------------------------------------------------------------
stamp "2b negatieve controles"
nbad=0
run neg-projfromprop "$T/ProjFromProp.ndjson" 1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
measure export-neg 600000 "$N/exp/neg.ndjson" "$N/logs/export-neg.err" "${LEANENV[@]}" LEAN_PATH="$LP:$H/trusted-out:$H/neg-out" \
  "$L4E" NegKK535 -- NegKK535.neg
mline export-neg; echo; (( MEAS_RC == 0 )) || { head -20 "$N/logs/export-neg.err"; fail "export NegKK535.neg mislukt" 64; }
echo "neg.ndjson: $(stat -c %s "$N/exp/neg.ndjson") B, sha256 $(sha "$N/exp/neg.ndjson")"
python3 -I "$N/expscan.py" "$N/exp/neg.ndjson" > "$N/logs/expscan-neg.txt"; e=$?
grep -E '^NANODA_VERWACHT|^axioma|^UITSLAG' "$N/logs/expscan-neg.txt" | sed 's/^/    /'
(( e == 3 )) && echo "    expscan op neg: exit 3 (vreemd axioma), zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; nbad=1; }
run neg-kk535-sorry "$N/exp/neg.ndjson" 8 600000 AFGEWEZEN; (( RUN_OK )) || nbad=1
grep -q 'unpermitted axiom "sorryAx"' "$N/out/neg-kk535-sorry.err" && echo "    neg: afgewezen wegens sorryAx" || nbad=1
(( nbad )) && fail "negatieve controle wijkt af" 64

# ---- 3. gerichte export --------------------------------------------------------------------------
stamp "3 export van de gerichte afsluiting: KoppelKK535.strong, .main, .first"
mem; df -h /work | tail -1
measure export-kk 1800000 "$N/exp/kk535.ndjson" "$N/logs/export-kk.err" "${LEANENV[@]}" LEAN_PATH="$KLP" \
  "$L4E" KoppelKK535 -- KoppelKK535.strong KoppelKK535.main KoppelKK535.first
rcE=$MEAS_RC; line=$(mline export-kk); echo "$line"; SUMMARY+=("$line"); mem
[[ -s $N/logs/export-kk.err ]] && { echo "--- stderr export:"; head -40 "$N/logs/export-kk.err"; }
(( rcE == 0 )) || fail "gerichte export mislukt (exit $rcE)" 72
EXP=$N/exp/kk535.ndjson; EXP_BYTES=$(stat -c %s "$EXP")
echo "grootte $EXP_BYTES B; regels $(wc -l < "$EXP")"
s=$(date +%s); EXP_SHA=$(sha "$EXP"); echo "sha256 $EXP_SHA ($(( $(date +%s) - s )) s)"
head -1 "$EXP"
head -1 "$EXP" | grep -q '"format":{"version":"3.1.0"}' || fail "formaat niet 3.1.0" 72
head -1 "$EXP" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || fail "githash niet $LEAN_COMMIT" 72

# ---- 4. expscan ----------------------------------------------------------------------------------
stamp "4 expscan vóór nanoda"
measure expscan-kk 1800000 "$N/logs/expscan-kk.txt" "$N/logs/expscan-kk.err" python3 -I "$N/expscan.py" "$EXP" \
  --require KoppelKK535.strong --require KoppelKK535.main --require KoppelKK535.first \
  --require Lts535K.StatementStrong --require Lts535K.Statement --require Lts535K.StatementFirst \
  --require Lts535K.AllBigOmega --require Lts535K.NoConstantPairwiseGcdCoprimeSubsets --require Lts535K.f \
  --require Erdos535.erdos_535.variants.sunflower_strong --require Erdos535.erdos_535 \
  --require Erdos535.erdos_535.variants.first_open_case --require OAI.Combinatorics.Sunflower.erdosRadoSunflower \
  --link KoppelKK535.strong=Lts535K.StatementStrong=Erdos535.erdos_535.variants.sunflower_strong \
  --link KoppelKK535.main=Lts535K.Statement=Erdos535.erdos_535 \
  --link KoppelKK535.first=Lts535K.StatementFirst=Erdos535.erdos_535.variants.first_open_case \
  --namespace KoppelKK535=3
es=$MEAS_RC; line=$(mline expscan-kk); echo "$line"; SUMMARY+=("$line")
grep -v '^eerste sleutels' "$N/logs/expscan-kk.txt"; cat "$N/logs/expscan-kk.err"
(( es == 3 )) && { grep -E '^axioma|^UITSLAG' "$N/logs/expscan-kk.txt"; fail "vreemd axioma in de gerichte export" 73; }
(( es == 0 )) || fail "expscan op de gerichte export: exit $es" 74
EXP_N=$(sed -n 's/^NANODA_VERWACHT //p' "$N/logs/expscan-kk.txt"); echo "verwachte telling voor nanoda: $EXP_N"
[[ -n $EXP_N ]] || fail "geen NANODA_VERWACHT" 74

# ---- 5. nanoda -----------------------------------------------------------------------------------
stamp "5 hashcontrole vlak vóór nanoda"
need_sha "$NB" "$BIN_SHA" 36; need_sha "$EXP" "$EXP_SHA" 35
cfg=$N/cfg/kk535-8threads.json; out=$N/out/kk535.out; err=$N/out/kk535.err
mkcfg "$cfg" "$EXP" 8
stamp "5b nanoda op de gerichte export, 8 threads, limiet $(( NANODA_LIMIT_MS / 1000 )) s"
cat "$cfg"; mem
peak0=$(cg memory.peak); oom0=$(oomk)
flag=$N/killed; hwm=0; anon=0; cur=0; last=0; rm -f "$flag"
t0=$(date +%s%3N)
"${RUNENV[@]}" "$NB" "$cfg" > "$out" 2> "$err" &
pid=$!; echo "nanoda pid $pid, start $(date -u +%FT%TZ)"
while kill -0 "$pid" 2>/dev/null; do
  st=$(cat "/proc/$pid/status" 2>/dev/null)
  h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  a=$(sed -n 's/^RssAnon:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  c=$(( $(cg memory.current) / 1024 ))
  [[ -n $h ]] && (( h > hwm )) && hwm=$h
  [[ -n $a ]] && (( a > anon )) && anon=$a
  (( c > cur )) && cur=$c
  el=$(( $(date +%s%3N) - t0 ))
  if (( el >= NANODA_LIMIT_MS )) && [[ ! -e $flag ]]; then
    : > "$flag"; echo "LIMIET bereikt na $el ms; laatste stand:"; progress "$pid" "$t0"; kill -KILL "$pid" 2>/dev/null
  fi
  if (( (el < 60000 && el - last >= 10000) || el - last >= 60000 )); then progress "$pid" "$t0"; last=$el; fi
  sleep 0.2
done
wait "$pid"; rc=$?
t1=$(date +%s%3N); [[ -e $flag ]] && rc=124
ms=$(( t1 - t0 ))
stamp "5c nanoda klaar"
printf 'nanoda exit %s, wandklok %d ms (%.1f min)\n' "$rc" "$ms" "$(awk -v m="$ms" 'BEGIN{print m/60000}')"
printf 'nanoda: VmHWM-piek %d MB, RssAnon-piek %d MB\n' $(( hwm / 1024 )) $(( anon / 1024 ))
printf 'cgroup: memory.current-max tijdens nanoda %d MB; memory.peak vóór %s, na %s\n' $(( cur / 1024 )) "$peak0" "$(cg memory.peak)"
echo "oom_kill vóór $oom0, na $(oomk)"
classify "$rc" "$out" "$err"
if [[ $CLS == GEACCEPTEERD && $CLS_N != "$EXP_N" ]]; then
  CLS=GEWEIGERD; CLS_WHY="succesregel met N=$CLS_N, maar de export heeft $EXP_N declaraties"
fi
UITSLAG=$CLS
stamp "UITSLAG nanoda: $CLS"
echo "reden: $CLS_WHY"
show_full "$out" stdout; show_full "$err" stderr
echo "sha256 stdout $(sha "$out"), stderr $(sha "$err")"

# ---- 6. hashes na afloop -------------------------------------------------------------------------
stamp "6 hashes na afloop"
werkmap_check 80
need_sha "$NB" "$BIN_SHA" 80
need_sha "$EXP" "$EXP_SHA" 80
left=$(procs); echo "restprocessen: ${left:-geen}"
stamp "samenvatting"
printf '%s\n' "${SUMMARY[@]}"
echo "export: $EXP_BYTES B, sha256 $EXP_SHA, $EXP_N declaraties; nanoda: $UITSLAG"
echo "VERZOEK C KLAAR: $UITSLAG"
