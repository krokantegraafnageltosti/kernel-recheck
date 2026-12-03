#!/usr/bin/env bash
# z0.sh: PROEFSTAP Z0 in de BOUWER (route A). nanoda 0.4.33 (7aa17cf) en lean4export v4.34.0 (076e8e5)
# naast de bestaande .olean's van openai/math @ 3344da5 in /work/kc-sunflower-3344da5. Opdracht 2026-12-03.
# Niets openbaars. Haalt NIETS op: geen curl, geen git; alle Lean/lake/nanoda-aanroepen onder env -i zonder
# proxyvariabelen. Grote bestanden onder /work (nvme); naar /buildq/out alleen het log.
#
#   0. omgeving: /work moet de nvme zijn (anders STOP), >= 20 GB vrij; python3 moet er zijn (anders STOP)
#   1. hashes: toolchain, vertrouwde bestanden (snapshot run 3), 7388 OAI-.olean's, LtsChallenge/SunflowerBridge,
#      invoer van deze run
#   2. nanoda-binary uit /buildq/out/kchk, sha256, ldd, --help
#   3. lean4export v4.34.0 offline bouwen met 4.34.1
#   4. rooktest en negatieve controles (indeling als kchk3), neg_sorry opnieuw geëxporteerd met 4.34.1
#   5. export van de twee formuleringen (alleen Mathlib) + expscan + nanoda: verwacht GEACCEPTEERD
#   6. NanodaSun compileren (laadt OAI met initializers), hashes vóór en na
#   7. ALLEEN de export van de gerichte afsluiting (NanodaSun.sun, NanodaSun.lts) + expscan, ZClosure, zcount.
#      GEEN nanoda op deze export. Een axioma buiten de drie: STOP, met het pad ernaartoe.
#
# Indeling (als kchk3): GEACCEPTEERD alleen bij exit 0 + succesregel "Checked N declarations with no errors"
# (laatste regel stdout), geen "panicked"; AFGEWEZEN alleen bij exit 1 + "Error: export file declares
# unpermitted axiom", of exit 101 met eerste panic uit src/tc.rs|inductive.rs|quot.rs zonder hulpbronsignatuur;
# GEWEIGERD al het andere.
#
# Exitcodes: 0 Z0 klaar, alles in orde | 20 /work niet de nvme of te weinig ruimte | 21 geen python3
#   30 werkmap/hash wijkt af | 31 lean-binary | 32 OAI-.olean's | 33 invoer | 34 snapshot run 3
#   50 lean4export bouwt niet | 60 nanoda-binary | 61 binary start niet | 63 rooktest | 64 negatieve controle
#   65 formuleringen: export/expscan/nanoda niet in orde | 70 NanodaSun compileert niet
#   71 vertrouwde bestanden veranderd tijdens NanodaSun | 72 gerichte export mislukt | 73 ander axioma
#   74 gerichte export: expscan niet in orde (namen/links) | 75 ZClosure mislukt
set -uo pipefail

KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted
UT=$KC/untrusted
R3=$KC/run3
Z=$KC/z0
F=/buildq/files/z0
NBSRC=/buildq/out/kchk/nanoda_bin-7aa17cf
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_LAKE=6f53827dab18010d6c690d14c8401cacabc1db958edb3552a877ed4cf1dd995d
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_LTS_OLEAN=9382cf0b1a9ddfcda59507dc739a44ecd5cb7606f9599479485b77b20b119aed
SHA_BRIDGE_SRC=ae334d5c79184726483aea8433a01fe9d30c690e226475d8742b2543268cbd83
SHA_BRIDGE_OLEAN=e8bc7f800e39235921dca7652243172e55b20e4522e09965ddff5540cc30903d
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
Z0_LIST_SHA=01ac35164e22f32e39236d0b773b92708ceb887aadfea653de8fa1d41bdd71ee
L4E_TAR=lean4export-076e8e5.tar
MIN_FREE_GB=20
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
mem()   { printf 'memory.max=%s memory.peak=%s memory.current=%s oom_kill=%s\n' "$(cg memory.max)" "$(cg memory.peak)" \
            "$(cg memory.current)" "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1; du -sh "$Z" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$Z/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }

# measure <label> <limiet ms> <stdout> <stderr> <opdracht…>
#   wandklok in ms; elke 0,1 s: VmHWM en RssAnon (max) van het proces, en memory.current (max) van de cgroup.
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
# run <label> <export> <threads> <limiet ms> <verwacht> [wrapper…]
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
snapshot() {  # <uitvoer>: toolchain, vertrouwde bestanden, run3 (incl. bridge-out), nanoda en lean4export van Z0
  (cd "$KC" && { find toolchain -type f -print0
                 find trusted/.lake/packages -path '*/.lake/build/lib/lean/*' -type f -print0
                 find trusted/.lake/build -type f -print0
                 find run3 -maxdepth 1 -type f -print0
                 find run3/trusted-out run3/bridge-out -type f -print0
                 find z0/bin z0/l4e/.lake/build/bin z0/olean -type f -print0; } | sort -z | xargs -0 sha256sum) > "$1"
  echo "snapshot $1: $(wc -l < "$1") bestanden, sha256 $(sha "$1")"
}

# ---- 0. omgeving ---------------------------------------------------------------------------------
stamp "0 omgeving"
id; uname -srm; echo "cpu: $(nproc)"; mem
echo "glibc: $(ldd --version 2>&1 | head -1)"
df -h /work /buildq 2>&1
wsrc=$(df -P /work | tail -1 | tr -s ' ' | cut -d' ' -f1)
bsrc=$(df -P /buildq | tail -1 | tr -s ' ' | cut -d' ' -f1)
echo "bron van /work: $wsrc; bron van /buildq: $bsrc"
[[ $wsrc == /dev/nvme* ]] || fail "/work is niet de nvme ($wsrc)" 20
[[ $bsrc != "$wsrc" ]] && echo "ok: /buildq ligt op een andere schijf dan /work" || echo "LET OP: /buildq op dezelfde schijf als /work"
free_gb=$(df -P -BG /work | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
echo "vrij op /work: $free_gb GB (minimum $MIN_FREE_GB)"
(( free_gb >= MIN_FREE_GB )) || fail "te weinig ruimte op /work" 20
PY=$(command -v python3) || fail "geen python3 in de bouwer; geen omweg" 21
echo "python3: $PY, $("$PY" --version 2>&1)"
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 30; }

# ---- 1. hashes -----------------------------------------------------------------------------------
stamp "1 hashes: werkmap $KC"
[[ -x $TC/bin/lean && -d $TR/.lake/packages/mathlib && -d $UT/lib/OAI && -f $KC/untrusted-oleans.sha256 ]] || fail "werkmap onvolledig" 30
need_sha "$TC/bin/lean" "$SHA_LEAN" 31
need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" 31
need_sha "$TC/bin/lake" "$SHA_LAKE" 31
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
s=$(date +%s)
need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" 32
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd sinds run 2" 32
echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
need_sha "$KC/run3-na.sha256" "$SHA_SNAP" 34
(cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" 34
echo "vertrouwde bestanden (toolchain, Mathlib, pakketten, eigen): ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden), $(( $(date +%s) - s )) s"
need_sha "$R3/trusted-out/LtsChallenge.olean" "$SHA_LTS_OLEAN" 33
need_sha "$R3/bridge-out/SunflowerBridge.lean" "$SHA_BRIDGE_SRC" 33
need_sha "$R3/bridge-out/SunflowerBridge.olean" "$SHA_BRIDGE_OLEAN" 33
ls -l "$TR/.lake/build/lib/lean/KernelAuditChallenge.olean" && sha256sum "$TR/.lake/build/lib/lean/KernelAuditChallenge.olean"
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?) (HEAD-bestand gelezen)"
echo "--- invoer van Z0 ($F)"
need_sha "$F/z0.sha256" "$Z0_LIST_SHA" 33
(cd "$F" && sha256sum --quiet --strict -c z0.sha256) || fail "invoer wijkt af van z0.sha256" 33
cat "$F/z0.sha256"
rm -rf "$Z"; mkdir -p "$Z"/{home,tmp,cfg,out,logs,src,olean,exp,bin,l4e} || fail "kan $Z niet aanmaken" 30
cp "$F/NanodaSun.lean" "$F/Neg.lean" "$F/ZClosure.lean" "$Z/src/"; cp "$F/expscan.py" "$F/zcount.py" "$Z/"; cp -r "$F/tests" "$Z/tests"
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

# ---- 2. nanoda-binary ----------------------------------------------------------------------------
stamp "2 nanoda-binary"
need_sha "$NBSRC" "$BIN_SHA" 60
NB=$Z/bin/nanoda_bin; cp "$NBSRC" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 60
ldd "$NB" 2>&1 | tee "$Z/logs/ldd.txt"; grep -q 'not found' "$Z/logs/ldd.txt" && fail "bibliotheek ontbreekt" 61
hv=$("${RUNENV[@]}" "$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "--help: '$hv'" 61; echo "--help: $hv"

# ---- 3. lean4export ------------------------------------------------------------------------------
stamp "3 lean4export v4.34.0 (076e8e5) bouwen met Lean 4.34.1, offline"
tar -xf "$F/$L4E_TAR" -C "$Z/l4e" || fail "uitpakken" 50
echo "lean-toolchain in de bron: $(cat "$Z/l4e/lean-toolchain")"
grep -n 'version' "$Z/l4e/Export.lean" | grep -m2 '3\.1\.0'
cd "$Z/l4e" || fail cd 50
measure lake-build-l4e 1200000 "$Z/logs/lake-build.out" "$Z/logs/lake-build.err" "${LEANENV[@]}" "$TC/bin/lake" build lean4export
mline lake-build-l4e; echo; tail -5 "$Z/logs/lake-build.out" "$Z/logs/lake-build.err"
L4E=$Z/l4e/.lake/build/bin/lean4export
(( MEAS_RC == 0 )) && [[ -x $L4E ]] || fail "lean4export bouwt niet" 50
echo "lean4export sha256 $(sha "$L4E")"; cd "$Z" || exit 30

# ---- 4. rooktest en negatieve controles ----------------------------------------------------------
stamp "4 rooktest (indeling als kchk3)"
T=$Z/tests; bad=0
run smoke-accept       "$T/pos-def.ndjson"          1 60000 GEACCEPTEERD; (( RUN_OK )) || bad=1
run smoke-reject-type  "$T/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN;    (( RUN_OK )) || bad=1
run smoke-unpermitted  "$T/neg-axiom.ndjson"        1 60000 AFGEWEZEN;    (( RUN_OK )) || bad=1
run smoke-decline      "$T/decline-backref.ndjson"  1 60000 GEWEIGERD;    (( RUN_OK )) || bad=1
run smoke-dup-panic    "$T/smoke-dup.ndjson"        1 60000 GEWEIGERD;    (( RUN_OK )) || bad=1
run smoke-timeout      "$T/pos-def.ndjson"          1 1000  GEWEIGERD bash -c 'sleep 30; exec "$@"' _; (( RUN_OK )) || bad=1
echo "    (smoke-timeout: wrapper slaapt 30 s vóór nanoda, dus test het pad 'limiet -> GEWEIGERD')"
run smoke-signal       "$T/pos-def.ndjson"          1 60000 GEWEIGERD bash -c 'kill -KILL $$' _; (( RUN_OK )) || bad=1
run info-spoof94       "$T/info-spoof94.ndjson"     1 60000 INFO
python3 -I "$Z/expscan.py" "$T/info-spoof94.ndjson" > "$Z/logs/expscan-spoof.txt"; e=$?
(( e == 3 )) && echo "    expscan op spoof94: exit 3, zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; bad=1; }
(( bad )) && fail "rooktest wijkt af" 63

stamp "4b negatieve controles, neg_sorry opnieuw geëxporteerd met 4.34.1"
nbad=0
run neg-projfromprop   "$T/ProjFromProp.ndjson"     1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
(cd "$Z/src" && "${LEANENV[@]}" LEAN_PATH="$Z/olean" "$TC/bin/lean" -R . -o "$Z/olean/Neg.olean" Neg.lean) 2>&1 | head -5
[[ -f $Z/olean/Neg.olean ]] || fail "Neg.lean compileert niet" 64
measure export-neg 300000 "$Z/exp/neg.ndjson" "$Z/logs/export-neg.err" "${LEANENV[@]}" LEAN_PATH="$Z/olean" "$L4E" Neg -- neg_sorry
mline export-neg; echo; head -c 300 "$Z/exp/neg.ndjson" | head -1
(( MEAS_RC == 0 )) || { cat "$Z/logs/export-neg.err"; fail "export neg_sorry mislukt" 64; }
python3 -I "$Z/expscan.py" "$Z/exp/neg.ndjson" | grep -E '^axioma|^UITSLAG' | sed 's/^/    /'
run neg-sorry-export   "$Z/exp/neg.ndjson"          1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
grep -q 'unpermitted axiom "sorryAx"' "$Z/out/neg-sorry-export.err" && echo "    neg_sorry: afgewezen wegens sorryAx" || nbad=1
(( nbad )) && fail "negatieve controle wijkt af" 64

# ---- 5. de twee formuleringen ---------------------------------------------------------------------
stamp "5 export van KernelAuditChallenge.Statement en LtsChallenge.Statement (alleen Mathlib) + nanoda"
measure export-stmts 1200000 "$Z/exp/stmts.ndjson" "$Z/logs/export-stmts.err" "${LEANENV[@]}" LEAN_PATH="$LP:$R3/trusted-out" \
  "$L4E" KernelAuditChallenge LtsChallenge -- KernelAuditChallenge.Statement LtsChallenge.Statement
line=$(mline export-stmts); echo "$line"; SUMMARY+=("$line")
(( MEAS_RC == 0 )) || { head -40 "$Z/logs/export-stmts.err"; fail "export formuleringen mislukt" 65; }
echo "grootte $(stat -c %s "$Z/exp/stmts.ndjson") B, sha256 $(sha "$Z/exp/stmts.ndjson")"
head -1 "$Z/exp/stmts.ndjson"
head -1 "$Z/exp/stmts.ndjson" | grep -q '"format":{"version":"3.1.0"}' || fail "formaat niet 3.1.0" 65
head -1 "$Z/exp/stmts.ndjson" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || fail "githash niet $LEAN_COMMIT" 65
python3 -I "$Z/expscan.py" "$Z/exp/stmts.ndjson" --require KernelAuditChallenge.Statement --require LtsChallenge.Statement \
  > "$Z/logs/expscan-stmts.txt"; e=$?
grep -v '^eerste sleutels' "$Z/logs/expscan-stmts.txt" | sed 's/^/    /'
(( e == 0 )) || fail "expscan op formuleringen: exit $e" 65
exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$Z/logs/expscan-stmts.txt")
run stmts-8threads "$Z/exp/stmts.ndjson" 8 600000 GEACCEPTEERD
echo "    telling: nanoda ${CLS_N:-—}, expscan $exp_n"
sed 's/^/    | /' "$Z/out/stmts-8threads.out" | grep -vE '^    \| *$' | head -20
[[ $CLS == GEACCEPTEERD && $CLS_N == "$exp_n" ]] || fail "formuleringen niet GEACCEPTEERD met gelijke telling" 65

# ---- 6. NanodaSun compileren ---------------------------------------------------------------------
stamp "6a hashes vóór het compileren van NanodaSun"
snapshot "$Z/logs/snap-voor.sha256"
stamp "6b NanodaSun compileren (laadt OAI met initializers)"
cd "$Z/src" || exit 30
measure lean-NanodaSun 1200000 "$Z/logs/lean-NanodaSun.out" "$Z/logs/lean-NanodaSun.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP:$R3/trusted-out:$UT/lib:$R3/bridge-out" "$TC/bin/lean" -DautoImplicit=false -R . \
  -o "$Z/olean/NanodaSun.olean" -i "$Z/olean/NanodaSun.ilean" NanodaSun.lean
rcN=$MEAS_RC; line=$(mline lean-NanodaSun); echo "$line"; SUMMARY+=("$line")
cat "$Z/logs/lean-NanodaSun.out" "$Z/logs/lean-NanodaSun.err" | head -40
cd "$Z" || exit 30
stamp "6c hashes na het compileren van NanodaSun"
snapshot "$Z/logs/snap-na.sha256"
if diff <(grep -v ' z0/olean/' "$Z/logs/snap-voor.sha256") <(grep -v ' z0/olean/' "$Z/logs/snap-na.sha256"); then
  echo "vertrouwde bestanden, nanoda en lean4export: ongewijzigd"
else fail "bestanden veranderd tijdens het compileren van NanodaSun" 71; fi
echo "z0/olean na het compileren (nieuw, verwacht: Neg.olean blijft gelijk, NanodaSun.* erbij):"
diff <(grep ' z0/olean/' "$Z/logs/snap-voor.sha256") <(grep ' z0/olean/' "$Z/logs/snap-na.sha256")
grep -q " z0/olean/Neg.olean" "$Z/logs/snap-na.sha256" && [[ $(grep ' z0/olean/Neg.olean$' "$Z/logs/snap-voor.sha256") == $(grep ' z0/olean/Neg.olean$' "$Z/logs/snap-na.sha256") ]] || fail "Neg.olean veranderd" 71
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd tijdens het compileren" 71
echo "OAI-.olean's: ongewijzigd"
(( rcN == 0 )) || fail "NanodaSun compileert niet (exit $rcN)" 70
grep -qiE 'sorry|error' "$Z/logs/lean-NanodaSun.out" "$Z/logs/lean-NanodaSun.err" && fail "NanodaSun: sorry of error in de uitvoer" 70
echo "NanodaSun.olean sha256 $(sha "$Z/olean/NanodaSun.olean")"

# ---- 7. gerichte export (zonder nanoda) ----------------------------------------------------------
LPX="$LP:$R3/trusted-out:$UT/lib:$R3/bridge-out:$Z/olean"
stamp "7a export van de gerichte afsluiting: NanodaSun.sun en NanodaSun.lts (GEEN nanoda)"
mem; df -h /work | tail -1
measure export-sun 1500000 "$Z/exp/sun.ndjson" "$Z/logs/export-sun.err" "${LEANENV[@]}" LEAN_PATH="$LPX" \
  "$L4E" NanodaSun -- NanodaSun.sun NanodaSun.lts
rcE=$MEAS_RC; line=$(mline export-sun); echo "$line"; SUMMARY+=("$line"); mem
[[ -s $Z/logs/export-sun.err ]] && { echo "--- stderr export:"; head -40 "$Z/logs/export-sun.err"; }
(( rcE == 0 )) || fail "gerichte export mislukt (exit $rcE)" 72
echo "grootte $(stat -c %s "$Z/exp/sun.ndjson") B; regels $(wc -l < "$Z/exp/sun.ndjson")"
s=$(date +%s); echo "sha256 $(sha "$Z/exp/sun.ndjson") ($(( $(date +%s) - s )) s)"
head -1 "$Z/exp/sun.ndjson"
df -h /work | tail -1

stamp "7b expscan (achtergrond) en ZClosure (voorgrond) tegelijk; de export is dan al klaar en gemeten"
( t0=$(date +%s%3N)
  python3 -I "$Z/expscan.py" "$Z/exp/sun.ndjson" \
  --require NanodaSun.sun --require NanodaSun.lts --require OAI.Combinatorics.Sunflower.erdosRadoSunflower \
  --require SunflowerBridge.main --require KernelAuditChallenge.Statement --require LtsChallenge.Statement \
  --link NanodaSun.sun=KernelAuditChallenge.Statement=OAI.Combinatorics.Sunflower.erdosRadoSunflower \
  --link NanodaSun.lts=LtsChallenge.Statement=SunflowerBridge.main --namespace NanodaSun=2 \
  > "$Z/logs/expscan-sun.txt" 2> "$Z/logs/expscan-sun.err"
  echo "$? $(( $(date +%s%3N) - t0 ))" > "$Z/logs/expscan-sun.rc" ) &
espid=$!
measure zclosure 1200000 "$Z/logs/zclosure.out" "$Z/logs/zclosure.err" "${LEANENV[@]}" LEAN_PATH="$LPX" \
  "$TC/bin/lean" --run "$Z/src/ZClosure.lean" NanodaSun "$Z/exp/closure.tsv" NanodaSun.sun NanodaSun.lts
zc=$MEAS_RC; line=$(mline zclosure); echo "$line (expscan liep tegelijk)"; SUMMARY+=("$line")
wait "$espid"; read -r es es_ms < "$Z/logs/expscan-sun.rc"
line=$(printf '%-24s exit %-3s %9d ms' expscan-sun "$es" "$es_ms"); echo "$line"; SUMMARY+=("$line")
echo "--- expscan"
grep -v '^eerste sleutels' "$Z/logs/expscan-sun.txt"; cat "$Z/logs/expscan-sun.err"
exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$Z/logs/expscan-sun.txt")
echo "--- ZClosure"
cat "$Z/logs/zclosure.out"; head -20 "$Z/logs/zclosure.err"
echo "closure.tsv: $(wc -l < "$Z/exp/closure.tsv" 2>/dev/null) regels"

if (( es == 3 )); then
  stamp "STOP vóór nanoda: axioma buiten de drie in de gerichte export"
  grep -E '^axioma|^UITSLAG' "$Z/logs/expscan-sun.txt"
  echo "pad (ZClosure, exit $zc):"; grep -A200 '^PAD' "$Z/logs/zclosure.out" | head -200
  fail "ander axioma in de gerichte export" 73
fi
(( zc == 0 )) || fail "ZClosure exit $zc (3 = vreemd axioma in de Lean-afsluiting, 4 = ontbrekende constante)" 75
(( es == 0 )) || fail "expscan op de gerichte export: exit $es" 74

stamp "7d zcount: declaraties in de export per modulegroep"
measure zcount 1200000 "$Z/logs/zcount.txt" "$Z/logs/zcount.err" python3 -I "$Z/zcount.py" "$Z/exp/sun.ndjson" "$Z/exp/closure.tsv"
line=$(mline zcount); echo "$line"; SUMMARY+=("$line")
cat "$Z/logs/zcount.txt"; head -20 "$Z/logs/zcount.err"
zn=$(sed -n 's/^declaraties in de export: //p' "$Z/logs/zcount.txt")
[[ $zn == "$exp_n" ]] && echo "zcount-telling $zn = expscan $exp_n" || echo "LET OP: zcount $zn, expscan $exp_n"

stamp "samenvatting"
printf '%s\n' "${SUMMARY[@]}"
echo "gerichte export: $(stat -c %s "$Z/exp/sun.ndjson") B, nanoda zou moeten melden: $exp_n declaraties"
echo "bestanden voor Z1: $Z/exp/sun.ndjson, $NB, $L4E"
stamp "Z0 KLAAR (nanoda niet gestart op de gerichte export)"
