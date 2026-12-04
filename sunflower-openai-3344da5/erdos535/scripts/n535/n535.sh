#!/usr/bin/env bash
# n535.sh: nanoda 0.4.33 (7aa17cf, sha256 4a1f4c00…204e3f) op de gerichte afsluiting van de brug voor Erdős 535,
# in de BOUWER, recept van Z0/Z1. Opdracht 2026-12-03. Niets openbaars. Haalt NIETS op: geen curl, git of lake.
# Alle Lean/lean4export/nanoda-aanroepen onder env -i zonder proxyvariabelen. Groot onder /work; naar /buildq/out
# alleen het log.
#   0 omgeving | 1 hashes (werkmap, snapshot run 3, OAI-.olean's, snapshot na Z0, e535-r2: snapshot na3 en de
#     .olean's, nanoda, lean4export, invoer) | 2 rooktest + negatieve controles (als Z0) + NegE535 (sorry van de
#     vervangmodule bewust in de afsluiting: moet AFGEWEZEN met sorryAx) | 3 NanodaE535 compileren, hashes voor/na
#   | 4 gerichte export (NanodaE535.main, NanodaE535.first) | 5 VOOR nanoda: expscan (axioma's per component,
#     links, namespace), ZClosure (pad naar elk vreemd axioma), modules FormalConjectures.* in de afsluiting;
#     sorryAx of ander axioma -> STOP met pad | 6 zcount | 7 nanoda, 8 threads, limiet 2 uur | 8 hashes na afloop
# Indeling: classify letterlijk uit Z0; GEACCEPTEERD vraagt bovendien N = telling van expscan.
# Exitcodes: 0 klaar (uitslag in het log) | 20 omgeving | 30-36 hash wijkt af | 50 werkmap | 63 rooktest
#   64 negatieve controle | 70 NanodaE535 compileert niet | 71 bestanden veranderd | 72 export mislukt
#   73 sorryAx of ander axioma in de export (pad gemeld) | 74 expscan niet in orde | 75 ZClosure niet in orde
#   76 module van de vervangmodule in de afsluiting | 80 hashes na afloop wijken af
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted; UT=$KC/untrusted; R3=$KC/run3
Z0D=$KC/z0
E=$KC/e535-r2
N=$KC/n535
Z=$N     # de functies uit z0.sh schrijven onder $Z
F=/buildq/files/n535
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
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
Z0_LIST_SHA=01ac35164e22f32e39236d0b773b92708ceb887aadfea653de8fa1d41bdd71ee
N_LIST_SHA=899f506bc50a13342f6d41e49e0d545d748d4c5805d6d3c76478aa23b2a998f8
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
  need_sha "$NBSRC" "$BIN_SHA" "$x"
  need_sha "$Z0D/bin/nanoda_bin" "$BIN_SHA" "$x"
  need_sha "$Z0D/l4e/.lake/build/bin/lean4export" "$L4E_SHA" "$x"
  echo "($(( $(date +%s) - s )) s)"
}
snapshot() {  # <uitvoer>: toolchain, vertrouwd, run3, z0 (bin, lean4export, olean), e535-r2 (alles), n535/olean
  (cd "$KC" && { find toolchain -type f -print0
                 find trusted/.lake/packages -path '*/.lake/build/lib/lean/*' -type f -print0
                 find trusted/.lake/build -type f -print0
                 find run3 -maxdepth 1 -type f -print0
                 find run3/trusted-out run3/bridge-out -type f -print0
                 find z0/bin z0/l4e/.lake/build/bin z0/olean -type f -print0
                 find e535-r2/trusted-out e535-r2/out e535-r2/src -type f -print0
                 find n535/olean n535/src -type f -print0; } | sort -z | xargs -0 sha256sum) > "$1"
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
need_sha "$F/n535.sha256" "$N_LIST_SHA" 33
(cd "$F" && sha256sum --quiet --strict -c n535.sha256) || fail "invoer wijkt af van n535.sha256" 33
cat "$F/n535.sha256"
need_sha "$F0/z0.sha256" "$Z0_LIST_SHA" 33
(cd "$F0" && sha256sum --quiet --strict -c z0.sha256) || fail "invoer Z0 (tests, expscan, ZClosure) wijkt af" 33
rm -rf "$N"; mkdir -p "$N"/{home,tmp,cfg,out,logs,src,olean,exp} || fail "kan $N niet aanmaken" 50
cp "$F/NanodaE535.lean" "$F/NegE535.lean" "$N/src/"; cp "$F0/ZClosure.lean" "$N/src/"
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
# NegE535: importeert alleen de vervangmodule (Lts535 + Mathlib, geen OAI); neg535 := Erdos535.erdos_535 (sorry)
NLP="$LP:$E/trusted-out:$E/out:$N/olean"
(cd "$N/src" && "${LEANENV[@]}" LEAN_PATH="$NLP" "$TC/bin/lean" -R . -o "$N/olean/NegE535.olean" NegE535.lean) 2>&1 | head -5
[[ -f $N/olean/NegE535.olean ]] || fail "NegE535 compileert niet" 64
measure export-neg535 600000 "$N/exp/neg535.ndjson" "$N/logs/export-neg535.err" "${LEANENV[@]}" LEAN_PATH="$NLP" "$L4E" NegE535 -- neg535
mline export-neg535; echo; (( MEAS_RC == 0 )) || { head -20 "$N/logs/export-neg535.err"; fail "export neg535 mislukt" 64; }
echo "neg535.ndjson: $(stat -c %s "$N/exp/neg535.ndjson") B, sha256 $(sha "$N/exp/neg535.ndjson")"
python3 -I "$N/expscan.py" "$N/exp/neg535.ndjson" > "$N/logs/expscan-neg535.txt"; e=$?
grep -E '^NANODA_VERWACHT|^axioma|^UITSLAG' "$N/logs/expscan-neg535.txt" | sed 's/^/    /'
(( e == 3 )) && echo "    expscan op neg535: exit 3 (vreemd axioma), zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; nbad=1; }
run neg-e535-sorry "$N/exp/neg535.ndjson" 8 600000 AFGEWEZEN; (( RUN_OK )) || nbad=1
grep -q 'unpermitted axiom "sorryAx"' "$N/out/neg-e535-sorry.err" && echo "    neg535: afgewezen wegens sorryAx" || nbad=1
(( nbad )) && fail "negatieve controle wijkt af" 64

# ---- 3. NanodaE535 compileren --------------------------------------------------------------------
stamp "3a hashes vóór NanodaE535"
snapshot "$N/logs/snap-voor.sha256"
stamp "3b NanodaE535 compileren (laadt OAI met initializers)"
LPX="$LP:$E/trusted-out:$UT/lib:$E/out:$N/olean"
cd "$N/src" || exit 50
measure lean-NanodaE535 1200000 "$N/logs/lean-NanodaE535.out" "$N/logs/lean-NanodaE535.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPX" "$TC/bin/lean" -DautoImplicit=false -R . \
  -o "$N/olean/NanodaE535.olean" -i "$N/olean/NanodaE535.ilean" NanodaE535.lean
rcN=$MEAS_RC; line=$(mline lean-NanodaE535); echo "$line"; SUMMARY+=("$line")
cat "$N/logs/lean-NanodaE535.out" "$N/logs/lean-NanodaE535.err" | head -40
cd "$N" || exit 50
stamp "3c hashes na NanodaE535"
snapshot "$N/logs/snap-na.sha256"
if diff <(grep -v ' n535/olean/NanodaE535' "$N/logs/snap-voor.sha256") <(grep -v ' n535/olean/NanodaE535' "$N/logs/snap-na.sha256"); then
  echo "alles behalve de nieuwe NanodaE535.olean/.ilean: ongewijzigd"
else fail "bestanden veranderd tijdens het compileren van NanodaE535" 71; fi
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 71
echo "OAI-.olean's: ongewijzigd"
(( rcN == 0 )) || fail "NanodaE535 compileert niet (exit $rcN)" 70
grep -qiE 'sorry|error' "$N/logs/lean-NanodaE535.out" "$N/logs/lean-NanodaE535.err" && fail "NanodaE535: sorry of error in de uitvoer" 70
echo "NanodaE535.olean sha256 $(sha "$N/olean/NanodaE535.olean")"

# ---- 4. gerichte export --------------------------------------------------------------------------
stamp "4 export van de gerichte afsluiting: NanodaE535.main en NanodaE535.first"
mem; df -h /work | tail -1
measure export-e535 1800000 "$N/exp/e535.ndjson" "$N/logs/export-e535.err" "${LEANENV[@]}" LEAN_PATH="$LPX" \
  "$L4E" NanodaE535 -- NanodaE535.main NanodaE535.first
rcE=$MEAS_RC; line=$(mline export-e535); echo "$line"; SUMMARY+=("$line"); mem
[[ -s $N/logs/export-e535.err ]] && { echo "--- stderr export:"; head -40 "$N/logs/export-e535.err"; }
(( rcE == 0 )) || fail "gerichte export mislukt (exit $rcE)" 72
EXP=$N/exp/e535.ndjson; EXP_BYTES=$(stat -c %s "$EXP")
echo "grootte $EXP_BYTES B; regels $(wc -l < "$EXP")"
s=$(date +%s); EXP_SHA=$(sha "$EXP"); echo "sha256 $EXP_SHA ($(( $(date +%s) - s )) s)"
head -1 "$EXP"
head -1 "$EXP" | grep -q '"format":{"version":"3.1.0"}' || fail "formaat niet 3.1.0" 72
head -1 "$EXP" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || fail "githash niet $LEAN_COMMIT" 72

# ---- 5. vóór nanoda: sorryAx en andere axioma's --------------------------------------------------
stamp "5 expscan (achtergrond) en ZClosure (voorgrond), vóór nanoda"
( t0=$(date +%s%3N)
  python3 -I "$N/expscan.py" "$EXP" \
  --require NanodaE535.main --require NanodaE535.first --require Bridge535.main --require Bridge535.first_open_case \
  --require Erdos535.Statement --require Erdos535.StatementFirst --require OAI.Combinatorics.Sunflower.erdosRadoSunflower \
  --require OMA.R_Erdos535_erdos_535_R2.main --require OMA.solution \
  --link NanodaE535.main=Erdos535.Statement=Bridge535.main \
  --link NanodaE535.first=Erdos535.StatementFirst=Bridge535.first_open_case --namespace NanodaE535=2 \
  > "$N/logs/expscan-e535.txt" 2> "$N/logs/expscan-e535.err"
  echo "$? $(( $(date +%s%3N) - t0 ))" > "$N/logs/expscan-e535.rc" ) &
espid=$!
measure zclosure 1200000 "$N/logs/zclosure.out" "$N/logs/zclosure.err" "${LEANENV[@]}" LEAN_PATH="$LPX" \
  "$TC/bin/lean" --run "$N/src/ZClosure.lean" NanodaE535 "$N/exp/closure.tsv" NanodaE535.main NanodaE535.first
zc=$MEAS_RC; line=$(mline zclosure); echo "$line (expscan liep tegelijk)"; SUMMARY+=("$line")
wait "$espid"; read -r es es_ms < "$N/logs/expscan-e535.rc"
line=$(printf '%-24s exit %-3s %9d ms' expscan-e535 "$es" "$es_ms"); echo "$line"; SUMMARY+=("$line")
echo "--- expscan"; grep -v '^eerste sleutels' "$N/logs/expscan-e535.txt"; cat "$N/logs/expscan-e535.err"
echo "--- ZClosure"; cat "$N/logs/zclosure.out"; head -20 "$N/logs/zclosure.err"
echo "closure.tsv: $(wc -l < "$N/exp/closure.tsv" 2>/dev/null) regels"
echo "--- sorryAx: in de export als axioma? $(grep -c "^axioma ('sorryAx',)" "$N/logs/expscan-e535.txt"); in de afsluiting (ZClosure)? $(grep -c '^sorryAx	' "$N/exp/closure.tsv")"
echo "--- constanten uit modules FormalConjectures.* (de vervangmodule) in de afsluiting:"
awk -F'\t' '$2 ~ /^FormalConjectures/' "$N/exp/closure.tsv" | sed 's/\x1f/./g' | head -20; fcn=$(awk -F'\t' '$2 ~ /^FormalConjectures/' "$N/exp/closure.tsv" | wc -l)
echo "aantal: $fcn"
if (( es == 3 )) || grep -q '^sorryAx	' "$N/exp/closure.tsv"; then
  stamp "STOP vóór nanoda: sorryAx of ander axioma in de gerichte export"
  grep -E '^axioma|^UITSLAG' "$N/logs/expscan-e535.txt"
  echo "pad (ZClosure, exit $zc):"; grep -A200 '^PAD' "$N/logs/zclosure.out" | head -200
  fail "vreemd axioma in de gerichte export" 73
fi
(( zc == 0 )) || fail "ZClosure exit $zc (3 = vreemd axioma, 4 = ontbrekend)" 75
(( es == 0 )) || fail "expscan op de gerichte export: exit $es" 74
(( fcn == 0 )) || fail "constanten uit de vervangmodule in de afsluiting" 76
EXP_N=$(sed -n 's/^NANODA_VERWACHT //p' "$N/logs/expscan-e535.txt"); echo "verwachte telling voor nanoda: $EXP_N"

stamp "6 zcount"
measure zcount 1200000 "$N/logs/zcount.txt" "$N/logs/zcount.err" python3 -I "$N/zcount.py" "$EXP" "$N/exp/closure.tsv"
line=$(mline zcount); echo "$line"; SUMMARY+=("$line"); cat "$N/logs/zcount.txt"; head -20 "$N/logs/zcount.err"

# ---- 7. nanoda -----------------------------------------------------------------------------------
stamp "7 hashcontrole vlak vóór nanoda"
need_sha "$NB" "$BIN_SHA" 36; need_sha "$EXP" "$EXP_SHA" 35
cfg=$N/cfg/e535-8threads.json; out=$N/out/e535.out; err=$N/out/e535.err
mkcfg "$cfg" "$EXP" 8
stamp "7b nanoda op de gerichte export, 8 threads, limiet $(( NANODA_LIMIT_MS / 1000 )) s"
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
stamp "7c nanoda klaar"
printf 'nanoda exit %s, wandklok %d ms (%.1f min)\n' "$rc" "$ms" "$(awk -v m="$ms" 'BEGIN{print m/60000}')"
printf 'nanoda: VmHWM-piek %d MB, RssAnon-piek %d MB\n' $(( hwm / 1024 )) $(( anon / 1024 ))
printf 'cgroup: memory.current-max tijdens nanoda %d MB; memory.peak vóór %s, na %s\n' $(( cur / 1024 )) "$peak0" "$(cg memory.peak)"
echo "oom_kill vóór $oom0, na $(oomk)"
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
(cd "$KC" && sha256sum -c --quiet "$N/logs/snap-na.sha256") || fail "snapshot na NanodaE535 wijkt af" 80
echo "snapshot na NanodaE535: ongewijzigd"
stamp "samenvatting"
printf '%s\n' "${SUMMARY[@]}"
echo "export: $EXP_BYTES B, sha256 $EXP_SHA, $EXP_N declaraties; nanoda: $UITSLAG"
stamp "N535 KLAAR"
