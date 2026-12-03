#!/usr/bin/env bash
# kchk-full.sh: VOLLEDIGE IMPORTSLUITING in de CHECKER (geen netwerk, geen tokens), alles op /scratch.
# Afgeleid van kchk-main.sh (kchk3, sha256 925cf8bd...); alleen stap 4 en de werkmap/limieten gewijzigd.
# Onafhankelijke kernelcontrole (nanoda 0.4.33 @ 7aa17cf) van VP != VNP (anthropics/formal-math @ 487d559):
# export van ALLES in de importsluiting van NanodaCheck (lean4export zonder --), zonder axscan.
# Opdracht 2026-12-03. Niets openbaars.
# Axioma's (keuze eigenaar 2026-12-03, "overslaan, strikt"): de volledige export declareert ook sorryAx,
# Lean.ofReduceBool, Lean.ofReduceNat en Lean.trustCompiler (probe kchk-probe3). Hoofdrun: permitted blijft
# de drie, unpermitted_axiom_hard_error=false (nanoda-README): de vier worden overgeslagen en elke declaratie
# die er een gebruikt faalt. GEACCEPTEERD dan alleen met de succesregel "..., skipping exported but unpermitted
# axioms [..]" met precies die vier; telling nanoda = expscan - 4. expscan exit 3 alleen goed als het precies
# om die vier gaat en vereisten, links, namespace en dubbele namen in orde zijn.
# Run 2 (keuze eigenaar na run 1, exit 65: Init's Lean.reduceBool/reduceNat gebruiken Lean.trustCompiler):
# in de skip-config is Lean.trustCompiler ook toegestaan (type True). Overgeslagen blijven sorryAx,
# Lean.ofReduceBool, Lean.ofReduceNat; telling nanoda = expscan - 3. expscan (ongewijzigd) noemt er vier.
#
#   0. omgeving, cgroup, restprocessen
#   1. hashes: toolchain, pakketten, invoer, nanoda-binary, lean4export, exports van de proef,
#      bouwuitvoer van gisteren (/scratch/vpvnp-487d559/build)
#   2. rooktest (nieuwe indeling) en negatieve controles; bij een afwijking STOP vóór de hoofdrun
#   3. NanodaCheck.lean compileren (koppelt de zes stellingen aan hun formuleringen)
#   4. export van de hele importsluiting van NanodaCheck; expscan.py (axioma's per component,
#      telling, namen, koppeling stelling -> formulering, #94-constructie). axscan.sh overgeslagen.
#   5. nanoda op die export (8 threads, 1 GiB stack, alleen propext/Classical.choice/Quot.sound)
#   6. telling van nanoda tegen de telling van expscan
#
# Indeling (opdracht 2026-12-03):
#   GEACCEPTEERD alleen bij exit 0 + succesregel "Checked N declarations with no errors" (laatste
#                regel stdout) en geen "panicked" in de uitvoer;
#   AFGEWEZEN    alleen bij exit 1 + "Error: export file declares unpermitted axiom", of exit 101 met
#                als eerste panic een melding uit src/tc.rs, src/inductive.rs of src/quot.rs zonder
#                hulpbronsignatuur (failed to spawn, memory allocation, capacity overflow,
#                stack overflow, out of memory, os error, Resource temporarily unavailable);
#   GEWEIGERD    al het andere (ook een onbekende 101, exit 2, tijd op, signaal, geheugen op).
# Bij elke niet-geaccepteerde uitkomst gaat de volledige uitvoer in het log.
# Geheugengrens: de cgroup van de checker (memory.max), geen ulimit.
#
# Exitcodes: 0 hoofdrun GEACCEPTEERD en alle controles in orde | 30 hash wijkt af | 35 verkeerde Lean
#   36 schijf/werkmap | 41 restprocessen | 60 nanoda-binary niet gevonden of hash wijkt af
#   61 binary start niet | 62 invoer gewijzigd | 63 rooktest wijkt af | 64 negatieve controle wijkt af
#   65 hoofdrun AFGEWEZEN | 66 hoofdrun GEWEIGERD | 67 GEACCEPTEERD maar telling klopt niet
#   70 NanodaCheck compileert niet | 71 export mislukt | 72 export niet schoon (expscan: axioma/namen/koppeling)
set -uo pipefail

Q=/checkq/files/vpvnp
K=/checkq/files/kchk3
P=/scratch/kchk-proef
B=/scratch/vpvnp-487d559/build/lib/lean
W=/scratch/kchk-full
FC=/work/open-math-agents/.oma/formal-conjectures
TC=$Q/lean-4.33.1-linux
LEAN_COMMIT=819816b2e0a3bf405af45ae5c7af2491d8f5bee6
TC_LIST_SHA=575e6f20a490d31da7ba16723abf3dd7207ca114cf4776173f4c921775d3bbce
DEPS_LIST_SHA=391506efc697cb23662c70f6a0584cd69a7fe61b8f3a63309d72f2ddb8f3adbf
K_LIST_SHA=b5361875cfcf2880140bf418f6fc902f69f57b5eddba696659b7df101749bb4a
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=805ab4cc6a88dcef109644d201c3142261f524aecaf58b04913a9f029e21e9b5
BRIDGE_SHA=ff9767ce20f1472d15d3c0951b293ebf3a6f851b1211d705885ca0bd16594563
NEG_SHA=d76f8ac62856da6d7aa27a020f26855e689273dd78579e6538512fe3153b5da3
SOLUTION_OLEAN_SHA=afe8511394e60b5b2715f60b25b2bc03b2d43366c5db1bbd74337791b05a79f2
LTSMAIN_OLEAN_SHA=75aeaa72a68f38899a90e5f917c9216eb616785a467ee739292f166837d86d6f
BRIDGE_DECLS=24384                    # nanoda op de bridge-export in de proef (kchk-nanoda)
MIN_FREE_GB=20
EXPECT_SKIP='Lean.ofReduceBool Lean.ofReduceNat sorryAx'   # gesorteerd; door nanoda overgeslagen
EXPECT_EXPSCAN='Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler sorryAx'   # expscan: niet in zijn vaste drie
PREV_EXPORT_SHA=e6faeb249e1bdbbab34152730e7288fc0a46414d6d56ed439ce874566bf927d2   # run 1
ACCEPT_SKIP=''   # gezet = GEACCEPTEERD vraagt de skip-succesregel met precies deze (gesorteerde) lijst
EXPORT_LIMIT_MS=$((6*3600*1000))
MAIN_LIMIT_MS=$((3*3600*1000))
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done
          printf 'oom_kill=%s\n' "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /scratch | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY

# measure <label> <limiet ms> <stdout> <stderr> <opdracht…>
#   wandklok in ms (wait op het proces zelf), VmHWM elke 0,1 s via een aparte poller, die het
#   proces ook afschiet zodra de limiet bereikt is (dan MEAS_RC=124).
measure() {
  local label=$1 lim=$2 out=$3 err=$4; shift 4
  local flag=$W/tmp/$label.killed hwmf=$W/tmp/$label.hwm t0 t1 pid poller
  rm -f "$flag"; echo 0 > "$hwmf"
  t0=$(date +%s%3N)
  "$@" > "$out" 2> "$err" &
  pid=$!
  ( hwm=0
    while kill -0 "$pid" 2>/dev/null; do
      h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' "/proc/$pid/status" 2>/dev/null)
      if [[ -n $h ]] && (( h > hwm )); then hwm=$h; echo "$hwm" > "$hwmf.t" && mv -f "$hwmf.t" "$hwmf"; fi
      if (( $(date +%s%3N) - t0 >= lim )) && [[ ! -e $flag ]]; then : > "$flag"; kill -KILL "$pid" 2>/dev/null; fi
      sleep 0.1
    done ) &
  poller=$!
  wait "$pid"; MEAS_RC=$?
  t1=$(date +%s%3N)
  kill "$poller" 2>/dev/null; wait "$poller" 2>/dev/null
  [[ -e $flag ]] && MEAS_RC=124
  MEAS_MS=$(( t1 - t0 )); MEAS_KB=$(cat "$hwmf" 2>/dev/null || echo 0)
}

# classify <rc> <stdout> <stderr>: zet CLS, CLS_WHY, CLS_N
classify() {
  local rc=$1 out=$2 err=$3 last p
  CLS=GEWEIGERD; CLS_WHY="geen herkende uitkomst (exit $rc)"; CLS_N=""
  last=$(grep -v '^[[:space:]]*$' "$out" | tail -1)
  if (( rc == 0 )); then
    if [[ -z $ACCEPT_SKIP && $last =~ ^Checked\ ([0-9]+)\ declarations\ with\ no\ errors$ ]] && ! grep -q 'panicked' "$out" "$err"; then
      CLS=GEACCEPTEERD; CLS_N=${BASH_REMATCH[1]}; CLS_WHY="succesregel, N=$CLS_N"
    elif [[ -n $ACCEPT_SKIP && $last =~ ^Checked\ ([0-9]+)\ declarations\ with\ no\ errors,\ skipping\ exported\ but\ unpermitted\ axioms\ \[(.*)\]$ ]] \
         && ! grep -q 'panicked' "$out" "$err"; then
      local n=${BASH_REMATCH[1]} got
      got=$(tr ',' '\n' <<<"${BASH_REMATCH[2]}" | tr -d ' "' | grep -v '^$' | LC_ALL=C sort | tr '\n' ' '); got=${got% }
      if [[ $got == "$ACCEPT_SKIP" ]]; then CLS=GEACCEPTEERD; CLS_N=$n; CLS_WHY="succesregel met overgeslagen [$got], N=$CLS_N"
      else CLS_WHY="succesregel, maar overgeslagen axioma's [$got] wijken af van [$ACCEPT_SKIP]"; fi
    else
      CLS_WHY="exit 0 zonder de succesregel 'Checked N declarations with no errors' (laatste regel: ${last:0:200})"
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

show_full() {  # <bestand> <naam>: volledige uitvoer (bij heel grote bestanden kop en staart)
  local f=$1 n; n=$(wc -l < "$f")
  echo "    --- $2 ($n regels, $(stat -c %s "$f") B, sha256 $(sha256sum < "$f" | cut -c1-64))"
  if (( n <= 400 )); then sed 's/^/    | /' "$f"
  else head -250 "$f" | sed 's/^/    | /'; echo "    | … ($(( n - 350 )) regels weggelaten; volledig in $f)"; tail -100 "$f" | sed 's/^/    | /'; fi
}

mkcfg() {      # <bestand> <export> <threads> [oud]
  if [[ ${4:-} == oud ]]; then   # config van de proef: geen pp-bestemming, print_axioms standaard (true)
    cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true }
EOF
  elif [[ ${4:-} == skip ]]; then   # volledige export: de drie toegestaan, de rest overslaan (geen hard error)
    cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound", "Lean.trustCompiler"],
  "unpermitted_axiom_hard_error": false, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
  else           # hoofdconfig: nanoda drukt zelf de axioma's af (pp_to_stdout), dus geen pp-fout
    cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
  fi
}

# run <label> <export> <threads> <limiet ms> <verwacht> [wrapper…]
#   verwacht: GEACCEPTEERD | AFGEWEZEN | GEWEIGERD | INFO ; RUN_OK=1 als het klopt
run() {
  local label=$1 f=$2 th=$3 lim=$4 want=$5; shift 5
  local cfg=$W/cfg/$label.json out=$W/out/$label.out err=$W/out/$label.err line ok
  if [[ $want == INFO-OUD ]]; then mkcfg "$cfg" "$f" "$th" oud
  elif [[ -n $ACCEPT_SKIP || $want == NIET-GEACCEPTEERD ]]; then mkcfg "$cfg" "$f" "$th" skip
  else mkcfg "$cfg" "$f" "$th"; fi
  measure "$label" "$lim" "$out" "$err" "$@" "${RUNENV[@]}" "$NB" "$cfg"
  classify "$MEAS_RC" "$out" "$err"
  ok=AFWIJKING; [[ $CLS == "$want" || $want == INFO* ]] && ok=ok; [[ $want == INFO* ]] && ok=info
  [[ $want == NIET-GEACCEPTEERD && $CLS != GEACCEPTEERD ]] && ok=ok
  line=$(printf '%-22s exit %-3s %-12s verwacht %-12s %9d ms  VmHWM %6d MB  %s' "$label" "$MEAS_RC" "$CLS" "$want" \
         "$MEAS_MS" $(( MEAS_KB / 1024 )) "$ok")
  echo "$line"; SUMMARY+=("$line"); echo "    reden: $CLS_WHY"
  if [[ $CLS != GEACCEPTEERD || $want == INFO* || -n $ACCEPT_SKIP ]]; then show_full "$out" stdout; show_full "$err" stderr; fi
  RUN_OK=0; [[ $ok != AFWIJKING ]] && RUN_OK=1
  return 0
}

check_list() {  # <map met lijst> <lijst> <verwachte sha256> <map met bestanden> <foutcode>
  local got; got=$(sha256sum < "$1/$2" | cut -c1-64)
  [[ $got == "$3" ]] || fail "hashlijst $2 gewijzigd ($got)" "$5"
  (cd "$4" && sha256sum --quiet --strict -c "$1/$2") || fail "bestanden onder $4 wijken af van $2" "$5"
  echo "ok: $(wc -l < "$1/$2") bestanden onder $4 kloppen met $2"
}
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }

# ---- 0. omgeving -------------------------------------------------------------------------------
stamp "0 omgeving"
id; uname -srm; echo "cpu: $(nproc)"; mem
echo "glibc: $(ldd --version 2>&1 | head -1)"; python3 --version
df -h /scratch
free_gb=$(df -P -BG /scratch | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
(( free_gb >= MIN_FREE_GB )) || fail "$free_gb GB vrij op /scratch, minstens $MIN_FREE_GB" 36
echo "cgroup: controllers=[$(cat /sys/fs/cgroup/cgroup.controllers 2>&1)] subtree_control=[$(cat /sys/fs/cgroup/cgroup.subtree_control 2>&1)]"
ls -ld /sys/fs/cgroup /sys/fs/cgroup/cgroup.procs /sys/fs/cgroup/cgroup.subtree_control 2>&1
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 41; }
rm -rf "$W"; mkdir -p "$W"/{home,tmp,cfg,out,logs,srcp,olean,exp,bin} || fail "kan $W niet aanmaken" 36

# ---- 1. hashes ---------------------------------------------------------------------------------
stamp "1 hashes"
check_list "$Q" toolchain.sha256 "$TC_LIST_SHA" "$TC" 30
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"
grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 35
s=$(date +%s); check_list "$Q" deps.sha256 "$DEPS_LIST_SHA" "$FC/.lake/packages" 30; echo "pakketten in $(( $(date +%s) - s )) s"
check_list "$K" kchk3.sha256 "$K_LIST_SHA" "$K" 30
cp "$K/NanodaCheck.lean" "$W/srcp/"; cp "$K/expscan.py" "$W/"; cp -r "$K/tests" "$W/tests"
echo "--- nanoda-binary"
nb_src=""
while IFS= read -r -d '' c; do [[ $(sha "$c") == "$BIN_SHA" ]] && { nb_src=$c; break; }; done \
  < <(find /scratch -maxdepth 3 -type f -name 'nanoda_bin*' -print0 2>/dev/null)
[[ -n $nb_src ]] || fail "geen nanoda_bin* met sha256 $BIN_SHA onder /scratch" 60
NB=$W/bin/nanoda_bin; cp "$nb_src" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 60; echo "bron: $nb_src"
ldd "$NB" 2>&1 | tee "$W/logs/ldd.txt"; grep -q 'not found' "$W/logs/ldd.txt" && fail "bibliotheek ontbreekt" 61
hv=$("$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "--help: '$hv'" 61; echo "--help: $hv"
echo "--- lean4export, exports van de proef"
L4E=$P/lean4export/.lake/build/bin/lean4export
need_sha "$L4E" "$L4E_SHA" 62
need_sha "$P/exp/bridge.ndjson" "$BRIDGE_SHA" 62
need_sha "$P/exp/neg.ndjson" "$NEG_SHA" 62
echo "--- bouwuitvoer van gisteren ($B)"
need_sha "$B/Solution.olean" "$SOLUTION_OLEAN_SHA" 62
need_sha "$B/LtsBridgeMain.olean" "$LTSMAIN_OLEAN_SHA" 62
(cd "$B" && find . -name '*.olean' -type f -print0 | sort -z | xargs -0 sha256sum) > "$W/logs/build-oleans.sha256"
echo "build: $(wc -l < "$W/logs/build-oleans.sha256") .olean-bestanden, lijst-sha256 $(sha "$W/logs/build-oleans.sha256")"
echo "nieuwste .olean: $(find "$B" -name '*.olean' -printf '%TY-%Tm-%Td %TH:%TM %p\n' | sort | tail -1)"
grep -E ' \./(Statement|LtsChallenge|PermChallenge|LtsBridge|LtsBridgeMain|Solution)\.olean$' "$W/logs/build-oleans.sha256"
LP=$W/olean:$B; for p in "$FC"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

# ---- 2. rooktest en negatieve controles --------------------------------------------------------
stamp "2 rooktest (nieuwe indeling)"
T=$W/tests; bad=0
run smoke-accept       "$T/pos-def.ndjson"          1 60000 GEACCEPTEERD;  (( RUN_OK )) || bad=1
run smoke-reject-type  "$T/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
run smoke-unpermitted  "$T/neg-axiom.ndjson"        1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
run smoke-decline      "$T/decline-backref.ndjson"  1 60000 GEWEIGERD;     (( RUN_OK )) || bad=1
run smoke-dup-panic    "$T/smoke-dup.ndjson"        1 60000 GEWEIGERD;     (( RUN_OK )) || bad=1
run smoke-timeout      "$P/exp/bridge.ndjson"       8 1000  GEWEIGERD;     (( RUN_OK )) || bad=1
(( MEAS_MS >= 1000 && MEAS_MS < 1500 )) || { echo "    LET OP: afgekapt na $MEAS_MS ms (limiet 1000)"; bad=1; }
run smoke-signal       "$P/exp/bridge.ndjson"       1 60000 GEWEIGERD bash -c '"$@" & p=$!; sleep 0.5; kill -KILL $p; wait $p' _
(( RUN_OK )) || bad=1
echo "--- geheugen op, via een kind-cgroup (past bij de 1 GiB stack: cgroup telt gebruikt geheugen, geen adresruimte)"
CG=/sys/fs/cgroup/kchk-memtest; cg_why=""
if ! mkdir "$CG" 2> "$W/tmp/cg.err"; then cg_why="mkdir $CG: $(cat "$W/tmp/cg.err")"
elif [[ ! -e $CG/memory.max ]]; then
  cg_why="kind-cgroup heeft geen memory.max (memory-controller niet gedelegeerd; subtree_control bewust niet gewijzigd)"
elif ! echo $((100*1024*1024)) > "$CG/memory.max" 2> "$W/tmp/cg.err"; then cg_why="memory.max schrijven: $(cat "$W/tmp/cg.err")"
elif ! ( echo "$BASHPID" > "$CG/cgroup.procs" ) 2> "$W/tmp/cg.err"; then cg_why="proces verplaatsen: $(cat "$W/tmp/cg.err")"
fi
if [[ -z $cg_why ]]; then
  echo 0 > "$CG/memory.swap.max" 2>/dev/null || true
  oom0=$(sed -n 's/^oom_kill //p' "$CG/memory.events")
  run smoke-memory "$P/exp/bridge.ndjson" 1 120000 GEWEIGERD bash -c 'echo $$ > "$1/cgroup.procs" || exit 99; shift; exec "$@"' _ "$CG"
  oom1=$(sed -n 's/^oom_kill //p' "$CG/memory.events")
  echo "    kind-cgroup memory.max=100 MiB; oom_kill $oom0 -> $oom1"
  (( RUN_OK && oom1 > oom0 )) || { echo "    LET OP: geen OOM-kill gezien of verkeerde indeling"; bad=1; }
  rmdir "$CG" 2>/dev/null || echo "    kind-cgroup niet te verwijderen"
else
  rmdir "$CG" 2>/dev/null
  echo "smoke-memory           VERVALLEN: $cg_why"
  echo "    reden: zonder kind-cgroup is een geheugengrens alleen via ulimit -v te zetten; die telt adresruimte,"
  echo "    en de 1 GiB stack per checkthread laat de thread-start dan al mislukken vóór er iets gecontroleerd wordt"
  echo "    (proef: exit 101, 'failed to spawn'). Na de start groeit het geheugen op de bridge maar ≈ 20 MB, te weinig"
  echo "    voor een betrouwbare grens. Geheugen op in de hoofdrun = OOM-kill door de cgroup van de checker (SIGKILL)"
  echo "    en valt onder GEWEIGERD; dat pad (signaal -> GEWEIGERD) is hierboven met smoke-signal getest."
  SUMMARY+=("smoke-memory           VERVALLEN ($cg_why)")
fi
run info-oud-pp        "$T/pos-def.ndjson"          1 60000 INFO-OUD
echo "    (ter informatie: proefconfig, volledige regel met 'pretty printer errors')"
run info-spoof94       "$T/info-spoof94.ndjson"     1 60000 INFO
echo "    (ter informatie: nanoda-issue #94; expscan moet dit wel afkeuren:)"
python3 -I "$W/expscan.py" "$T/info-spoof94.ndjson" | grep -E '^axioma|#94|UITSLAG' | sed 's/^/    /'
python3 -I "$W/expscan.py" "$T/info-spoof94.ndjson" > /dev/null; e=$?
(( e == 3 )) && echo "    expscan: exit 3 (niet-toegestaan axioma), zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; bad=1; }
echo "--- overslaan-pad (config skip: hard_error=false)"
ACCEPT_SKIP=sorryAx
run smoke-skip-unused  "$T/neg-axiom.ndjson"        1 60000 GEACCEPTEERD;  (( RUN_OK )) || bad=1
[[ $CLS_N == 0 ]] || { echo "    LET OP: verwacht N=0 (sorryAx overgeslagen), kreeg '$CLS_N'"; bad=1; }
ACCEPT_SKIP=''
run smoke-skip-used    "$P/exp/neg.ndjson"          1 60000 NIET-GEACCEPTEERD; (( RUN_OK )) || bad=1
echo "--- bridge (bekende export) met telling"
run smoke-bridge       "$P/exp/bridge.ndjson"       8 600000 GEACCEPTEERD; (( RUN_OK )) || bad=1
python3 -I "$W/expscan.py" "$P/exp/bridge.ndjson" --require LtsBridge.bridge > "$W/logs/expscan-bridge.txt"; e=$?
grep -vE '^eerste sleutels' "$W/logs/expscan-bridge.txt" | sed 's/^/    /'
exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-bridge.txt")
echo "    telling: nanoda $CLS_N, expscan $exp_n, proef $BRIDGE_DECLS; expscan exit $e"
[[ $e == 0 && $CLS_N == "$exp_n" && $exp_n == "$BRIDGE_DECLS" ]] || { echo "    LET OP: telling klopt niet"; bad=1; }
(( bad )) && fail "rooktest wijkt af; hoofdrun niet gestart" 63

stamp "2b negatieve controles"
nbad=0
run neg-projfromprop   "$T/ProjFromProp.ndjson"     1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
run neg-sorry-export   "$P/exp/neg.ndjson"          1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
grep -q 'unpermitted axiom "sorryAx"' "$W/out/neg-sorry-export.err" && echo "    neg_sorry: afgewezen wegens sorryAx" || nbad=1
(( nbad )) && fail "negatieve controle wijkt af; hoofdrun niet gestart" 64

# ---- 3. NanodaCheck compileren -----------------------------------------------------------------
stamp "3 NanodaCheck.lean compileren"
cd "$W/srcp" || exit 36
measure lean-NanodaCheck 3600000 "$W/logs/lean-NanodaCheck.out" "$W/logs/lean-NanodaCheck.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" -DautoImplicit=false -R . \
  -o "$W/olean/NanodaCheck.olean" -i "$W/olean/NanodaCheck.ilean" NanodaCheck.lean
line=$(printf '%-22s exit %-3s %9d ms  VmHWM %6d MB (telt gemapte .oleans mee)' lean-NanodaCheck "$MEAS_RC" "$MEAS_MS" $(( MEAS_KB / 1024 )))
echo "$line"; SUMMARY+=("$line")
cat "$W/logs/lean-NanodaCheck.out" "$W/logs/lean-NanodaCheck.err" | head -40
(( MEAS_RC == 0 )) || fail "NanodaCheck compileert niet" 70
grep -qiE 'sorry|error' "$W/logs/lean-NanodaCheck.out" "$W/logs/lean-NanodaCheck.err" && fail "NanodaCheck: sorry of error in de uitvoer" 70
sha256sum "$W/olean/NanodaCheck.olean"
cd "$W" || exit 36

# ---- 4. export -----------------------------------------------------------------------------------
stamp "4 export: volledige importsluiting van NanodaCheck (lean4export zonder --, limiet $(( EXPORT_LIMIT_MS / 1000 )) s)"
THMS=(NanodaCheck.lts NanodaCheck.sep NanodaCheck.sepClosure NanodaCheck.main NanodaCheck.mainApprox NanodaCheck.perm)
mem; df -h /scratch | tail -1
measure export-full "$EXPORT_LIMIT_MS" "$W/exp/full.ndjson" "$W/logs/export-full.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$L4E" NanodaCheck
line=$(printf '%-22s exit %-3s %9d ms  VmHWM %6d MB (telt gemapte .oleans mee)' export-full "$MEAS_RC" "$MEAS_MS" $(( MEAS_KB / 1024 )))
echo "$line"; SUMMARY+=("$line"); mem; df -h /scratch | tail -1
[[ -s $W/logs/export-full.err ]] && { echo "--- stderr export:"; head -40 "$W/logs/export-full.err"; }
(( MEAS_RC == 0 )) || fail "export mislukt (exit $MEAS_RC)" 71
ls -la "$W/exp/full.ndjson"; sha256sum "$W/exp/full.ndjson"
[[ $(sha "$W/exp/full.ndjson") == "$PREV_EXPORT_SHA" ]] && echo "export byte-gelijk aan run 1" || echo "LET OP: export wijkt af van run 1 ($PREV_EXPORT_SHA)"; echo "regels: $(wc -l < "$W/exp/full.ndjson")"
head -1 "$W/exp/full.ndjson" | head -c 400; echo
echo "--- axscan.sh: overgeslagen (opdracht); expscan doet de axiomacontrole per component"
echo "--- expscan.py (python, per component; telling, namen, koppeling, #94)"
measure expscan-full 3600000 "$W/logs/expscan-full.txt" "$W/logs/expscan-full.err" python3 -I "$W/expscan.py" "$W/exp/full.ndjson" \
  $(for t in "${THMS[@]}" LtsBridge.main LtsBridge.bridge Solution.separation Solution.separationClosure Solution.mainTheorem \
      Solution.mainTheoremApprox Solution.permanent_over_real OMA.S_wpc_vp_vs_vnp.Statement Statement.Separation \
      Statement.SeparationClosure Statement.MainTheorem Statement.MainTheoremApprox PermChallenge.PermanentOverReal; do echo --require "$t"; done) \
  --link NanodaCheck.lts=OMA.S_wpc_vp_vs_vnp.Statement=LtsBridge.main \
  --link NanodaCheck.sep=Statement.Separation=Solution.separation \
  --link NanodaCheck.sepClosure=Statement.SeparationClosure=Solution.separationClosure \
  --link NanodaCheck.main=Statement.MainTheorem=Solution.mainTheorem \
  --link NanodaCheck.mainApprox=Statement.MainTheoremApprox=Solution.mainTheoremApprox \
  --link NanodaCheck.perm=PermChallenge.PermanentOverReal=Solution.permanent_over_real \
  --namespace NanodaCheck=6
es=$MEAS_RC
line=$(printf '%-22s exit %-3s %9d ms  VmHWM %6d MB' expscan-full "$es" "$MEAS_MS" $(( MEAS_KB / 1024 )))
echo "$line"; SUMMARY+=("$line")
grep -vE '^eerste sleutels' "$W/logs/expscan-full.txt"; [[ -s $W/logs/expscan-full.err ]] && cat "$W/logs/expscan-full.err"
echo "expscan exit $es na $MEAS_MS ms"
exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-full.txt")
F=$W/logs/expscan-full.txt
exp_bad=$(grep -E '^axioma .*: NIET TOEGESTAAN$' "$F" | sed -E 's/^axioma (.*): NIET TOEGESTAAN$/\1/' \
  | python3 -I -c 'import ast,sys; print(" ".join(sorted(".".join(map(str, ast.literal_eval(l))) for l in sys.stdin if l.strip())))')
echo "expscan NIET TOEGESTAAN: [$exp_bad]; verwacht [$EXPECT_EXPSCAN]"
xok=1
[[ $es == 0 || $es == 3 ]] || xok=0
[[ $exp_bad == "$EXPECT_EXPSCAN" ]] || xok=0
grep -qE '^unieke declaratienamen: [0-9]+; dubbel: 0 ' "$F" || xok=0
grep -qE 'ONTBREEKT|KLOPT NIET|GEEN thm' "$F" && xok=0
[[ $(grep -c -- '-> ok (verwacht' "$F") == 6 ]] || xok=0
grep -qE '^namespace NanodaCheck: 6 declaraties \(verwacht 6\)' "$F" || xok=0
grep -qE "#94-constructie\): [0-9]+, waarvan axioma's: 0$" "$F" || xok=0
(( xok )) || fail "export niet schoon (expscan $es; zie hierboven)" 72
echo "expscan: in orde op de vier verwachte axioma's na (trustCompiler toegestaan in nanoda, drie overgeslagen)"
exp_all=$exp_n; exp_n=$(( exp_all - $(wc -w <<<"$EXPECT_SKIP") ))
echo "telling export: $exp_all declaraties, waarvan $(wc -w <<<"$EXPECT_SKIP") overgeslagen axioma's; nanoda moet $exp_n melden"
need_sha /checkq/files/kchk4/trustcheck.py 7d0261f3ee1fe9a760a76c53f1f656d7f9a840fdc6d0cb0cd2d78da73f52c27d 62
measure trustcheck 3600000 "$W/logs/trustcheck.txt" "$W/logs/trustcheck.err" python3 -I /checkq/files/kchk4/trustcheck.py "$W/exp/full.ndjson"
cat "$W/logs/trustcheck.txt" "$W/logs/trustcheck.err"; echo "trustcheck exit $MEAS_RC na $MEAS_MS ms"
(( MEAS_RC == 0 )) || fail "Lean.trustCompiler heeft niet het type True" 72

# ---- 5. nanoda, hoofdrun ------------------------------------------------------------------------
stamp "5 nanoda op de volledige export (8 threads, limiet $(( MAIN_LIMIT_MS / 1000 )) s)"
mem; oomA=$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null)
ACCEPT_SKIP=$EXPECT_SKIP
run full-8threads "$W/exp/full.ndjson" 8 "$MAIN_LIMIT_MS" GEACCEPTEERD
main_cls=$CLS; main_n=$CLS_N
mem; oomB=$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null)
echo "oom_kill in de checker-cgroup: ${oomA:-?} -> ${oomB:-?}"
echo "--- stdout van nanoda (axioma's zoals nanoda ze zelf afdrukt, en de succesregel):"
show_full "$W/out/full-8threads.out" stdout
sha256sum "$W/cfg/full-8threads.json"; cat "$W/cfg/full-8threads.json"

# ---- 6. telling ------------------------------------------------------------------------------------
stamp "6 telling en samenvatting"
printf '%s\n' "${SUMMARY[@]}"
echo "telling: nanoda ${main_n:-—}; export (expscan) ${exp_all:-?} - $(wc -w <<<"$EXPECT_SKIP") overgeslagen axioma's = $exp_n"
case $main_cls in
  GEACCEPTEERD) [[ $main_n == "$exp_n" ]] || fail "GEACCEPTEERD, maar nanoda telde $main_n en de export bevat $exp_n" 67
                stamp "KLAAR: GEACCEPTEERD, $main_n declaraties, gelijk aan de export" ;;
  AFGEWEZEN)    fail "hoofdrun AFGEWEZEN: $CLS_WHY" 65 ;;
  *)            fail "hoofdrun GEWEIGERD: $CLS_WHY" 66 ;;
esac
