#!/usr/bin/env bash
# n374016.sh: nanoda 0.4.33 (7aa17cf, sha256 4a1f4c00…204e3f) op de gerichte afsluiting van de brug voor
# mo-374016, in de BOUWER, recept van n535 (Z0/Z1). Opdracht 2026-12-04. Niets openbaars. Haalt NIETS op: geen
# curl, git of lake. Alle Lean/lean4export/nanoda-aanroepen onder env -i zonder proxyvariabelen. Groot onder
# /work; naar /buildq/out alleen het log.
#   0 omgeving | 1 hashes (werkmap, snapshot run 3, OAI-.olean's, snapshot na Z0, e535-r2, mo374016-r3: snapshot
#     en de .olean's van Lts374016 en Bridge374016, nanoda, lean4export, invoer) | 2 rooktest + negatieve
#     controles (als Z0) | 2b Stmt374016 (het echte statements/mo-374016.lean, alleen Mathlib) compileren; NegM374016
#     (sorry van het echte bestand bewust in de afsluiting: moet AFGEWEZEN met sorryAx) | 3 NanodaM374016
#     compileren, hashes voor/na | 4 gerichte export (NanodaM374016.main, NanodaM374016.real) | 5 VOOR nanoda:
#     expscan, ZClosure, constanten uit Stmt374016 in de afsluiting (OMA.S_mo_374016.main mag er niet in);
#     sorryAx of ander axioma -> STOP met pad | 6 zcount | 7 nanoda, 8 threads, limiet 2 uur | 8 hashes na afloop
# Indeling: classify letterlijk uit Z0; GEACCEPTEERD vraagt bovendien N = telling van expscan.
# Exitcodes: 0 klaar (uitslag in het log) | 20 omgeving | 30-36 hash wijkt af | 50 werkmap | 63 rooktest
#   64 negatieve controle | 65 Stmt374016 compileert niet | 70 NanodaM374016 compileert niet | 71 bestanden
#   veranderd | 72 export mislukt | 73 sorryAx of ander axioma in de export (pad gemeld) | 74 expscan niet in
#   orde | 75 ZClosure niet in orde | 76 OMA.S_mo_374016.main in de afsluiting | 80 hashes na afloop wijken af
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted; UT=$KC/untrusted; R3=$KC/run3
Z0D=$KC/z0
E=$KC/e535-r2
M=$KC/mo374016-r3
N=$KC/n374016
Z=$N     # de functies uit z0.sh schrijven onder $Z
F=/buildq/files/n374016
F0=/buildq/files/z0
NBSRC=/buildq/out/kchk/nanoda_bin-7aa17cf
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_SNAPZ0=1a0de5210ec0c2a51a7ee6832887db26c81b7fa0148aea10f4729f95a45090ca
SHA_SNAPE=2b77251e0e4b3905bfd15d39924d169e7dc735d02ee804f8b479c9b04086e7cb
SHA_LTS535=38694a8ae54421f1fae69b724d4d3b9644eea4d4ba172d610bdcda3b136ac54b
SHA_FC535=8b41001d93a50f5f8522ef48ccd28d9cda8f9a88c62fa624c1e18fc39911dc45
SHA_RED=6064a793d8699d7cd4dc5626f2350a31e4b6096d96193f9a843ad4aa1ca22b2d
SHA_H2=ae61c7d0979f4b0e246317feb47bc38e923a7ece4fd66defaf3650d82f262af2
SHA_BRIDGE=767749da6e26dfa15be7e2b7c3175e660d8c0d173ea0266d91df35b38c9af13c
SHA_SNAPM=59abc2703eb840469e4ec8b1c211543b54660da26783c4a7c03c297475e38a15
SHA_LTSM=f5283fb9316971f0868510077abd9deb49b511ee344b747a789c8d09d5a0a3c2
SHA_BRIDGEM=96cd82b921eedf3a16746ca821ef0e44171de72e1f6b3328f08628ce74345c80
SHA_LTSM_SRC=7a12addd8a72fd2b259317975694ae52b035583f66e5c02d497a5b7a289cafaa
SHA_BRIDGEM_SRC=2073be2895807855b15ccbda201c05fe3923c461496e4c0e9a4d7e8f49079d65
SHA_STMT=34c46d518a78d87ffd2e79c956bcf3741cbc62d5a03141f0b34714808e0dbc4b
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
Z0_LIST_SHA=01ac35164e22f32e39236d0b773b92708ceb887aadfea653de8fa1d41bdd71ee
N_LIST_SHA=14c578a540f33be41dcacb395c229ac842a576be92086e352191f68262206c9f
NANODA_LIMIT_MS=7200000
MIN_FREE_GB=20
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
oomk()  { sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?; }
mem()   { printf 'memory.max=%s memory.peak=%s memory.current=%s oom_kill=%s\n' "$(cg memory.max)" "$(cg memory.peak)" \
            "$(cg memory.current)" "$(oomk)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1; du -sh "$N" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$N/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY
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
  need_sha "$Z0D/logs/snap-na.sha256" "$SHA_SNAPZ0" "$x"
  (cd "$KC" && sha256sum -c --quiet "$Z0D/logs/snap-na.sha256") || fail "werkmap veranderd sinds het eind van Z0" "$x"
  echo "snapshot na Z0 (incl. z0/bin/nanoda_bin, lean4export): ongewijzigd ($(wc -l < "$Z0D/logs/snap-na.sha256") bestanden)"
  need_sha "$E/na3.sha256" "$SHA_SNAPE" "$x"
  (cd "$KC" && sha256sum -c --quiet "$E/na3.sha256") || fail "e535-r2: snapshot na de brug wijkt af" "$x"
  echo "snapshot e535-r2/na3: ongewijzigd ($(wc -l < "$E/na3.sha256") bestanden)"
  need_sha "$E/trusted-out/Lts535.olean" "$SHA_LTS535" "$x"
  need_sha "$E/out/FormalConjectures/ErdosProblems/535.olean" "$SHA_FC535" "$x"
  need_sha "$E/out/OMAReductions/R_Erdos535_erdos_535_R2.olean" "$SHA_RED" "$x"
  need_sha "$E/out/OMAProofs/Erdos535_R2_H2.olean" "$SHA_H2" "$x"
  need_sha "$E/out/Bridge535.olean" "$SHA_BRIDGE" "$x"
  need_sha "$KC/mo374016-r3-na.sha256" "$SHA_SNAPM" "$x"
  (cd "$KC" && sha256sum -c --quiet mo374016-r3-na.sha256) || fail "mo374016-r3: snapshot na de brug wijkt af" "$x"
  echo "snapshot mo374016-r3-na: ongewijzigd ($(wc -l < "$KC/mo374016-r3-na.sha256") bestanden)"
  need_sha "$M/trusted-out/Lts374016.olean" "$SHA_LTSM" "$x"
  need_sha "$M/bridge-out/Bridge374016.olean" "$SHA_BRIDGEM" "$x"
  need_sha "$M/Lts374016.lean" "$SHA_LTSM_SRC" "$x"
  need_sha "$M/bridge-out/Bridge374016.lean" "$SHA_BRIDGEM_SRC" "$x"
  need_sha "$NBSRC" "$BIN_SHA" "$x"
  need_sha "$Z0D/bin/nanoda_bin" "$BIN_SHA" "$x"
  need_sha "$Z0D/l4e/.lake/build/bin/lean4export" "$L4E_SHA" "$x"
  echo "($(( $(date +%s) - s )) s)"
}
snapshot() {  # <uitvoer>: toolchain, vertrouwd, run3, z0 (bin, lean4export, olean), e535-r2 (alles), mo374016-r3 (alles), n374016/olean en src
  (cd "$KC" && { find toolchain -type f -print0
                 find trusted/.lake/packages -path '*/.lake/build/lib/lean/*' -type f -print0
                 find trusted/.lake/build -type f -print0
                 find run3 -maxdepth 1 -type f -print0
                 find run3/trusted-out run3/bridge-out -type f -print0
                 find z0/bin z0/l4e/.lake/build/bin z0/olean -type f -print0
                 find e535-r2/trusted-out e535-r2/out e535-r2/src -type f -print0
                 find mo374016-r3 -type f -print0
                 find n374016/olean n374016/src -type f -print0; } | sort -z | xargs -0 sha256sum) > "$1"
  echo "snapshot $1: $(wc -l < "$1") bestanden, sha256 $(sha "$1")"
}

# ---- 0. omgeving ---------------------------------------------------------------------------------
stamp "0 omgeving"
id; uname -srm; echo "cpu: $(nproc)"
echo "geheugenlimiet /sys/fs/cgroup/memory.max: $(cg memory.max)"; mem
df -h /work /buildq 2>&1
wsrc=$(df -P /work | tail -1 | tr -s ' ' | cut -d' ' -f1); echo "bron van /work: $wsrc"
[[ $wsrc == /dev/nvme* ]] || fail "/work is niet de nvme ($wsrc)" 20
free_gb=$(df -P -BG /work | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
echo "vrij op /work: $free_gb GB (minimum $MIN_FREE_GB)"; (( free_gb >= MIN_FREE_GB )) || fail "te weinig ruimte" 20
command -v python3 >/dev/null || fail "geen python3" 20
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }

# ---- 1. hashes -----------------------------------------------------------------------------------
stamp "1 hashes vooraf"
werkmap_check 30
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?) (HEAD-bestand gelezen)"
hv=$("${RUNENV[@]}" "$Z0D/bin/nanoda_bin" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "--help: '$hv'" 36; echo "--help: $hv"
echo "--- invoer"
need_sha "$F/n374016.sha256" "$N_LIST_SHA" 33
(cd "$F" && sha256sum --quiet --strict -c n374016.sha256) || fail "invoer wijkt af van n374016.sha256" 33
cat "$F/n374016.sha256"
need_sha "$F/Stmt374016.lean" "$SHA_STMT" 33
need_sha "$F0/z0.sha256" "$Z0_LIST_SHA" 33
(cd "$F0" && sha256sum --quiet --strict -c z0.sha256) || fail "invoer Z0 (tests, expscan, ZClosure) wijkt af" 33
rm -rf "$N"; mkdir -p "$N"/{home,tmp,cfg,out,logs,src,olean,exp} || fail "kan $N niet aanmaken" 50
cp "$F/NanodaM374016.lean" "$F/NegM374016.lean" "$F/Stmt374016.lean" "$N/src/"; cp "$F0/ZClosure.lean" "$N/src/"
cp "$F0/expscan.py" "$F0/zcount.py" "$N/"; cp -r "$F0/tests" "$N/tests"
NB=$N/nanoda_bin; cp "$Z0D/bin/nanoda_bin" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 36
L4E=$Z0D/l4e/.lake/build/bin/lean4export
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

# ---- 2. rooktest en negatieve controles ----------------------------------------------------------
stamp "2 rooktest (indeling als Z0)"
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

stamp "2b negatieve controles"
nbad=0
run neg-projfromprop "$T/ProjFromProp.ndjson" 1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
# Stmt374016: het echte statements/mo-374016.lean (alleen import Mathlib; main := sorry), ongewijzigd
stamp "2c Stmt374016 (echt statements/mo-374016.lean) compileren tegen de vertrouwde Mathlib"
(cd "$N/src" && "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" -R . -o "$N/olean/Stmt374016.olean" Stmt374016.lean) \
  > "$N/logs/lean-Stmt374016.txt" 2>&1; rcS=$?
cat "$N/logs/lean-Stmt374016.txt" | head -20; echo "Stmt374016: exit $rcS"
(( rcS == 0 )) && [[ -f $N/olean/Stmt374016.olean ]] || fail "Stmt374016 compileert niet" 65
grep -vE "declaration uses .sorry." "$N/logs/lean-Stmt374016.txt" | grep -qiE 'error|warning' && fail "Stmt374016: onverwachte melding" 65
[[ $(grep -cE "declaration uses .sorry." "$N/logs/lean-Stmt374016.txt") == 1 ]] || fail "Stmt374016: verwacht precies één sorry-waarschuwing" 65
echo "Stmt374016.olean sha256 $(sha "$N/olean/Stmt374016.olean")"
# NegM374016: importeert alleen Stmt374016 (Mathlib, geen OAI); negM374016 := OMA.S_mo_374016.main (sorry)
stamp "2d negatieve controle NegM374016 (sorry van het echte bestand in de afsluiting)"
NLP="$LP:$N/olean"
(cd "$N/src" && "${LEANENV[@]}" LEAN_PATH="$NLP" "$TC/bin/lean" -R . -o "$N/olean/NegM374016.olean" NegM374016.lean) 2>&1 | head -5
[[ -f $N/olean/NegM374016.olean ]] || fail "NegM374016 compileert niet" 64
measure export-negM 600000 "$N/exp/negM.ndjson" "$N/logs/export-negM.err" "${LEANENV[@]}" LEAN_PATH="$NLP" "$L4E" NegM374016 -- negM374016
mline export-negM; echo; (( MEAS_RC == 0 )) || { head -20 "$N/logs/export-negM.err"; fail "export negM mislukt" 64; }
echo "negM.ndjson: $(stat -c %s "$N/exp/negM.ndjson") B, sha256 $(sha "$N/exp/negM.ndjson")"
python3 -I "$N/expscan.py" "$N/exp/negM.ndjson" > "$N/logs/expscan-negM.txt"; e=$?
grep -E '^NANODA_VERWACHT|^axioma|^UITSLAG' "$N/logs/expscan-negM.txt" | sed 's/^/    /'
(( e == 3 )) && echo "    expscan op negM: exit 3 (vreemd axioma), zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; nbad=1; }
run neg-m374016-sorry "$N/exp/negM.ndjson" 8 600000 AFGEWEZEN; (( RUN_OK )) || nbad=1
grep -q 'unpermitted axiom "sorryAx"' "$N/out/neg-m374016-sorry.err" && echo "    negM: afgewezen wegens sorryAx" || nbad=1
(( nbad )) && fail "negatieve controle wijkt af" 64

# ---- 3. NanodaM374016 compileren -----------------------------------------------------------------
stamp "3a hashes vóór NanodaM374016"
snapshot "$N/logs/snap-voor.sha256"
stamp "3b NanodaM374016 compileren (laadt OAI met initializers)"
LPX="$LP:$M/trusted-out:$UT/lib:$M/bridge-out:$N/olean"
cd "$N/src" || exit 50
measure lean-NanodaM374016 1200000 "$N/logs/lean-NanodaM374016.out" "$N/logs/lean-NanodaM374016.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPX" "$TC/bin/lean" -DautoImplicit=false -R . \
  -o "$N/olean/NanodaM374016.olean" -i "$N/olean/NanodaM374016.ilean" NanodaM374016.lean
rcN=$MEAS_RC; line=$(mline lean-NanodaM374016); echo "$line"; SUMMARY+=("$line")
cat "$N/logs/lean-NanodaM374016.out" "$N/logs/lean-NanodaM374016.err" | head -40
cd "$N" || exit 50
stamp "3c hashes na NanodaM374016"
snapshot "$N/logs/snap-na.sha256"
if diff <(grep -v ' n374016/olean/NanodaM374016' "$N/logs/snap-voor.sha256") <(grep -v ' n374016/olean/NanodaM374016' "$N/logs/snap-na.sha256"); then
  echo "alles behalve de nieuwe NanodaM374016.olean/.ilean: ongewijzigd"
else fail "bestanden veranderd tijdens het compileren van NanodaM374016" 71; fi
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 71
echo "OAI-.olean's: ongewijzigd"
(( rcN == 0 )) || fail "NanodaM374016 compileert niet (exit $rcN)" 70
grep -qiE 'sorry|error' "$N/logs/lean-NanodaM374016.out" "$N/logs/lean-NanodaM374016.err" && fail "NanodaM374016: sorry of error in de uitvoer" 70
echo "NanodaM374016.olean sha256 $(sha "$N/olean/NanodaM374016.olean")"

# ---- 4. gerichte export --------------------------------------------------------------------------
stamp "4 export van de gerichte afsluiting: NanodaM374016.main en NanodaM374016.real"
mem; df -h /work | tail -1
measure export-m374016 1800000 "$N/exp/m374016.ndjson" "$N/logs/export-m374016.err" "${LEANENV[@]}" LEAN_PATH="$LPX" \
  "$L4E" NanodaM374016 -- NanodaM374016.main NanodaM374016.real
rcE=$MEAS_RC; line=$(mline export-m374016); echo "$line"; SUMMARY+=("$line"); mem
[[ -s $N/logs/export-m374016.err ]] && { echo "--- stderr export:"; head -40 "$N/logs/export-m374016.err"; }
(( rcE == 0 )) || fail "gerichte export mislukt (exit $rcE)" 72
EXP=$N/exp/m374016.ndjson; EXP_BYTES=$(stat -c %s "$EXP")
echo "grootte $EXP_BYTES B; regels $(wc -l < "$EXP")"
s=$(date +%s); EXP_SHA=$(sha "$EXP"); echo "sha256 $EXP_SHA ($(( $(date +%s) - s )) s)"
head -1 "$EXP"
head -1 "$EXP" | grep -q '"format":{"version":"3.1.0"}' || fail "formaat niet 3.1.0" 72
head -1 "$EXP" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || fail "githash niet $LEAN_COMMIT" 72

# ---- 5. vóór nanoda: sorryAx en andere axioma's --------------------------------------------------
stamp "5 expscan (achtergrond) en ZClosure (voorgrond), vóór nanoda"
( t0=$(date +%s%3N)
  python3 -I "$N/expscan.py" "$EXP" \
  --require NanodaM374016.main --require NanodaM374016.real --require Bridge374016.main \
  --require Lts374016.Statement --require Lts374016.Diverse --require Bridge374016.Diverse \
  --require OMA.S_mo_374016.Diverse --require OAI.Combinatorics.Sunflower.erdosRadoSunflower \
  --link NanodaM374016.main=Lts374016.Statement=Bridge374016.main --namespace NanodaM374016=2 \
  > "$N/logs/expscan-m374016.txt" 2> "$N/logs/expscan-m374016.err"
  echo "$? $(( $(date +%s%3N) - t0 ))" > "$N/logs/expscan-m374016.rc" ) &
espid=$!
measure zclosure 1200000 "$N/logs/zclosure.out" "$N/logs/zclosure.err" "${LEANENV[@]}" LEAN_PATH="$LPX" \
  "$TC/bin/lean" --run "$N/src/ZClosure.lean" NanodaM374016 "$N/exp/closure.tsv" NanodaM374016.main NanodaM374016.real
zc=$MEAS_RC; line=$(mline zclosure); echo "$line (expscan liep tegelijk)"; SUMMARY+=("$line")
wait "$espid"; read -r es es_ms < "$N/logs/expscan-m374016.rc"
line=$(printf '%-24s exit %-3s %9d ms' expscan-m374016 "$es" "$es_ms"); echo "$line"; SUMMARY+=("$line")
echo "--- expscan"; grep -v '^eerste sleutels' "$N/logs/expscan-m374016.txt"; cat "$N/logs/expscan-m374016.err"
echo "--- ZClosure"; cat "$N/logs/zclosure.out"; head -20 "$N/logs/zclosure.err"
echo "closure.tsv: $(wc -l < "$N/exp/closure.tsv" 2>/dev/null) regels"
echo "--- sorryAx: in de export als axioma? $(grep -c "^axioma ('sorryAx',)" "$N/logs/expscan-m374016.txt"); in de afsluiting (ZClosure)? $(grep -c '^sorryAx	' "$N/exp/closure.tsv")"
echo "--- constanten uit de module Stmt374016 (het echte bestand) in de afsluiting:"
awk -F'\t' '$2 == "Stmt374016"' "$N/exp/closure.tsv" | sed 's/\x1f/./g' | head -20
mainin=$(grep -c "^OMA"$'\x1f'"S_mo_374016"$'\x1f'"main"$'\t' "$N/exp/closure.tsv")
echo "OMA.S_mo_374016.main (met sorry) in de afsluiting: $mainin"
echo "--- de koppelingen per stelling (ZClosure-wortels) en de module Bridge374016 in de afsluiting:"
awk -F'\t' '$2 == "Bridge374016" || $2 == "Lts374016" || $2 == "NanodaM374016"' "$N/exp/closure.tsv" | sed 's/\x1f/./g'
if (( es == 3 )) || grep -q '^sorryAx	' "$N/exp/closure.tsv"; then
  stamp "STOP vóór nanoda: sorryAx of ander axioma in de gerichte export"
  grep -E '^axioma|^UITSLAG' "$N/logs/expscan-m374016.txt"
  echo "pad (ZClosure, exit $zc):"; grep -A200 '^PAD' "$N/logs/zclosure.out" | head -200
  fail "vreemd axioma in de gerichte export" 73
fi
(( zc == 0 )) || fail "ZClosure exit $zc (3 = vreemd axioma, 4 = ontbrekend)" 75
(( es == 0 )) || fail "expscan op de gerichte export: exit $es" 74
(( mainin == 0 )) || fail "OMA.S_mo_374016.main (sorry) in de afsluiting" 76
EXP_N=$(sed -n 's/^NANODA_VERWACHT //p' "$N/logs/expscan-m374016.txt"); echo "verwachte telling voor nanoda: $EXP_N"

stamp "6 zcount"
measure zcount 1200000 "$N/logs/zcount.txt" "$N/logs/zcount.err" python3 -I "$N/zcount.py" "$EXP" "$N/exp/closure.tsv"
line=$(mline zcount); echo "$line"; SUMMARY+=("$line"); cat "$N/logs/zcount.txt"; head -20 "$N/logs/zcount.err"

# ---- 7. nanoda -----------------------------------------------------------------------------------
stamp "7 hashcontrole vlak vóór nanoda"
need_sha "$NB" "$BIN_SHA" 36; need_sha "$EXP" "$EXP_SHA" 35
cfg=$N/cfg/m374016-8threads.json; out=$N/out/m374016.out; err=$N/out/m374016.err
mkcfg "$cfg" "$EXP" 8
stamp "7b nanoda op de gerichte export, 8 threads, limiet $(( NANODA_LIMIT_MS / 1000 )) s"
cat "$cfg"; mem
peak0=$(cg memory.peak); oom0=$(oomk)
flag=$N/killed; hwm=0; anon=0; cur=0; last=0; cganon=0; filecur=0; rm -f "$flag"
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
  ms_=$(cat /sys/fs/cgroup/memory.stat 2>/dev/null)
  ca=$(( $(sed -n 's/^anon //p' <<<"$ms_" | head -1) + 0 )); cf=$(( $(sed -n 's/^file //p' <<<"$ms_" | head -1) + 0 ))
  (( ca > cganon )) && cganon=$ca
  (( c > cur )) && { cur=$c; filecur=$cf; }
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
stamp "7c nanoda klaar"
printf 'nanoda exit %s, wandklok %d ms (%.1f min)\n' "$rc" "$ms" "$(awk -v m="$ms" 'BEGIN{print m/60000}')"
printf 'nanoda: VmHWM-piek %d MB, RssAnon-piek %d MB\n' $(( hwm / 1024 )) $(( anon / 1024 ))
printf 'cgroup: memory.current-max tijdens nanoda %d MB; memory.peak vóór %s, na %s\n' $(( cur / 1024 )) "$peak0" "$(cg memory.peak)"
echo "oom_kill vóór $oom0, na $(oomk)"
mmax=$(cg memory.max)
printf 'cgroup memory.stat tijdens nanoda: anon-max %d MB; file (page cache) op het moment van de current-max %d MB\n' \
  $(( cganon / 1048576 )) $(( filecur / 1048576 ))
if [[ $mmax =~ ^[0-9]+$ ]]; then
  pc=$(( cur * 1024 * 100 / mmax )); pa=$(( cganon * 100 / mmax )); pp=$(( $(cg memory.peak) * 100 / mmax ))
  echo "t.o.v. memory.max ($mmax B): current-max ${pc}%, anon-max ${pa}%, memory.peak (sinds de start van de bouwer) ${pp}%"
  (( pc > 95 || pa > 95 )) && echo "LET OP: GEHEUGEN BOVEN 95% VAN memory.max (current-max ${pc}%, anon-max ${pa}%)"
  (( pp > 95 )) && echo "LET OP: memory.peak van de bouwer boven 95% van memory.max (${pp}%)"
else echo "memory.max = $mmax (geen getal)"; fi
classify "$rc" "$out" "$err"
if [[ $CLS == GEACCEPTEERD && $CLS_N != "$EXP_N" ]]; then
  CLS=GEWEIGERD; CLS_WHY="succesregel met N=$CLS_N, maar de export heeft $EXP_N declaraties"
fi
UITSLAG=$CLS
stamp "UITSLAG: $CLS"
echo "reden: $CLS_WHY"
show_full "$out" stdout; show_full "$err" stderr
echo "sha256 stdout $(sha "$out"), stderr $(sha "$err")"

# ---- 8. hashes na afloop -------------------------------------------------------------------------
stamp "8 hashes na afloop"
werkmap_check 80
need_sha "$NB" "$BIN_SHA" 80
need_sha "$EXP" "$EXP_SHA" 80
(cd "$KC" && sha256sum -c --quiet "$N/logs/snap-na.sha256") || fail "snapshot na NanodaM374016 wijkt af" 80
echo "snapshot na NanodaM374016: ongewijzigd"
stamp "samenvatting"
printf '%s\n' "${SUMMARY[@]}"
echo "export: $EXP_BYTES B, sha256 $EXP_SHA, $EXP_N declaraties; nanoda: $UITSLAG"
stamp "N374016 KLAAR"
