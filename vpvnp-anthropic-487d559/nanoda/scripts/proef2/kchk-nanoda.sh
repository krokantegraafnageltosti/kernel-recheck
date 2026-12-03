#!/usr/bin/env bash
# kchk-nanoda.sh: tweede deel van de proefstap in de CHECKER (geen netwerk, geen tokens), op /scratch.
# Voorwaarde: de eigenaar heeft het nanoda-binary uit de bouwer (run kchk-build-r2) naar /scratch gekopieerd.
#   1. binary zoeken onder /scratch, sha256 vergelijken met het bouwlog, ldd en --help: stoppen als
#      het niet klopt of niet start;
#   2. exports van de eerste checkerrun (kchk-proef) op hun sha256 controleren;
#   3. rooktest van de drie uitkomsten op kleine testbestanden, plus drie manieren van weigeren
#      (nanoda weigert zelf: exit 2; tijd op: 124; geheugen op: SIGABRT/134);
#   4. negatieve controles: ongeldige testexports moeten worden afgewezen, en de echte export van
#      neg_sorry moet worden afgewezen wegens het niet-toegestane axioma sorryAx;
#   5. nanoda op de export van LtsBridge.bridge, met alleen propext, Classical.choice en Quot.sound
#      toegestaan; tijd en piekgeheugen (8 threads en 1 thread).
#
# Uitkomsten: GEACCEPTEERD (exit 0); AFGEWEZEN (exit 1 = fout uit main, bijv. niet-toegestaan axioma;
# exit 101 = panic, zo meldt nanoda typefouten, maar ook interne asserties; de reden staat erbij);
# GEWEIGERD = geen oordeel: exit 2 (nanoda weigert), 124 (tijd op), 134 (SIGABRT: stack overflow of
# allocatie mislukt), 137 (SIGKILL) of een ander signaal.
#
# Exitcodes: 0 alles zoals verwacht | 36 werkmap/schijf | 41 restprocessen | 60 binary niet gevonden
#   of sha256 wijkt af | 61 binary start niet (ldd/--help) | 62 exports of testbestanden gewijzigd
#   63 rooktest wijkt af | 64 negatieve controle mislukt | 65 bridge AFGEWEZEN | 66 bridge GEWEIGERD
set -uo pipefail

K=/checkq/files/kchk2
P=/scratch/kchk-proef                  # werkmap van de eerste checkerrun (exports)
W=/scratch/kchk-proef/nanoda           # werkmap van deze run
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f                      # sha256 van nanoda_bin uit /buildq/out/kchk-build-r2.log
TESTS_LIST_SHA=b629a5f99a022f1d1faaaabad93ba8aaefb7f8ab387d5e88559900a5cbe3d96a
BRIDGE_SHA=ff9767ce20f1472d15d3c0951b293ebf3a6f851b1211d705885ca0bd16594563
NEG_SHA=d76f8ac62856da6d7aa27a020f26855e689273dd78579e6538512fe3153b5da3
BRIDGE_LIMIT=3600

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done; echo; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /scratch | tail -1; du -sh "$W" 2>/dev/null' EXIT
RUNENV=(env -i HOME="$W/home" PATH=/usr/bin:/bin LANG=C.UTF-8)
final=0

declare -a SUMMARY
measure() {   # <label> <limiet s> <stdout-bestand> <opdracht…>; zet MEAS_RC, MEAS_S, MEAS_KB
  local label=$1 lim=$2 out=$3; shift 3
  local t0 t1 pid h hwm=0 killed=0
  t0=$(date +%s%3N)
  "$@" > "$out" 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' "/proc/$pid/status" 2>/dev/null)
    [[ -n $h ]] && (( h > hwm )) && hwm=$h
    if (( ($(date +%s%3N) - t0) / 1000 > lim )); then kill -KILL "$pid" 2>/dev/null; killed=1; fi
    sleep 0.2
  done
  wait "$pid"; MEAS_RC=$?
  (( killed )) && MEAS_RC=124
  t1=$(date +%s%3N)
  MEAS_S=$(( (t1 - t0) / 1000 )).$(printf '%03d' $(( (t1 - t0) % 1000 ))); MEAS_KB=$hwm
}
classify() { case $1 in
  0) echo GEACCEPTEERD ;; 1|101) echo AFGEWEZEN ;;
  2|124|134|137) echo GEWEIGERD ;; *) (( $1 > 128 )) && echo GEWEIGERD || echo ONBEKEND ;; esac; }
mkcfg() {     # <bestand> <exportbestand> <threads>
  cat > "$1" <<EOF
{
  "export_file_path": "$2",
  "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true,
  "nat_extension": true,
  "string_extension": true,
  "num_threads": $3,
  "stack_size_bytes": 1073741824,
  "print_success_message": true
}
EOF
}
# run <label> <exportbestand> <threads> <limiet s> <verwacht> [ulimit -v in KB]
run() {
  local label=$1 f=$2 th=$3 lim=$4 want=$5 vlim=${6:-} cfg=$W/cfg/$1.json got line
  mkcfg "$cfg" "$f" "$th"
  if [[ -n $vlim ]]; then
    measure "$label" "$lim" "$W/out/$label.txt" "${RUNENV[@]}" bash -c 'ulimit -v "$1" && exec "$2" "$3"' _ "$vlim" "$NB" "$cfg"
  else
    measure "$label" "$lim" "$W/out/$label.txt" "${RUNENV[@]}" "$NB" "$cfg"
  fi
  got=$(classify "$MEAS_RC")
  line=$(printf '%-24s exit %-3s %-12s verwacht %-12s %10s s  VmHWM %7d MB  %s' "$label" "$MEAS_RC" "$got" "$want" \
         "$MEAS_S" $(( MEAS_KB / 1024 )) "$([[ $got == "$want" ]] && echo ok || echo AFWIJKING)")
  echo "$line"; SUMMARY+=("$line")
  grep -m4 -E 'panicked|rror|unpermitted|Checked|Declined|stack|memory|abort' "$W/out/$label.txt" | cut -c1-300 | sed 's/^/    /'
  RUN_GOT=$got
  [[ $got == "$want" ]]
}

# ---- 0. omgeving ------------------------------------------------------------------------------
stamp "0 omgeving"
id; uname -srm; echo "cpu: $(nproc)"; mem
echo "glibc van de checker: $(ldd --version 2>&1 | head -1)"
df -h /scratch
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog processen" 41; }
rm -rf "$W"; mkdir -p "$W"/{home,cfg,out,bin} || fail "kan $W niet aanmaken" 36

# ---- 1. binary --------------------------------------------------------------------------------
stamp "1 nanoda-binary uit de bouwer"
mapfile -t cands < <(find /scratch -maxdepth 3 -type f -name 'nanoda_bin*' ! -name '*.sha256' ! -path "$W/*" 2>/dev/null)
printf 'gevonden: %s\n' "${cands[@]:-niets}"
src=""
for c in "${cands[@]}"; do
  s=$(sha256sum < "$c" | cut -c1-64); echo "$s  $c"
  [[ $s == "$BIN_SHA" ]] && src=$c
done
[[ -n $src ]] || fail "geen bestand onder /scratch met de sha256 uit het bouwlog ($BIN_SHA)" 60
cp "$src" "$W/bin/nanoda_bin" && chmod 755 "$W/bin/nanoda_bin"; NB=$W/bin/nanoda_bin
[[ $(sha256sum < "$NB" | cut -c1-64) == "$BIN_SHA" ]] || fail "kopie wijkt af" 60
echo "ok: $src heeft de sha256 uit het bouwlog; werkkopie $NB"
echo "--- ldd:"; ldd "$NB" 2>&1; ldd_rc=$?
{ (( ldd_rc == 0 )) && ! ldd "$NB" 2>&1 | grep -q 'not found'; } || fail "ldd: bibliotheek ontbreekt of fout (rc $ldd_rc)" 61
hv=$("${RUNENV[@]}" "$NB" --help 2>&1 | head -1); hrc=${PIPESTATUS[0]}
echo "--help: $hv (rc $hrc)"
[[ $hv == "nanoda_bin 0.4.33" ]] || fail "binary start niet of meldt een andere versie" 61

# ---- 2. invoer -----------------------------------------------------------------------------------
stamp "2 exports en testbestanden"
sha256sum "$P/exp/bridge.ndjson" "$P/exp/neg.ndjson"
[[ $(sha256sum < "$P/exp/bridge.ndjson" | cut -c1-64) == "$BRIDGE_SHA" ]] || fail "bridge.ndjson gewijzigd" 62
[[ $(sha256sum < "$P/exp/neg.ndjson" | cut -c1-64) == "$NEG_SHA" ]] || fail "neg.ndjson gewijzigd" 62
[[ $(sha256sum < "$K/tests.sha256" | cut -c1-64) == "$TESTS_LIST_SHA" ]] || fail "lijst testbestanden gewijzigd" 62
(cd "$K/tests" && sha256sum --quiet --strict -c ../tests.sha256) || fail "testbestanden gewijzigd" 62
cp -r "$K/tests" "$W/tests"; T=$W/tests
echo "ok: exports en $(wc -l < "$K/tests.sha256") testbestanden ongewijzigd"

# ---- 3. rooktest: drie uitkomsten ----------------------------------------------------------------
stamp "3 rooktest van de drie uitkomsten"
smoke_bad=0
run smoke-accept       "$T/pos-def.ndjson"          1 60 GEACCEPTEERD || smoke_bad=1
run smoke-reject-type  "$T/neg-typemismatch.ndjson" 1 60 AFGEWEZEN    || smoke_bad=1
run smoke-decline      "$T/decline-backref.ndjson"  1 60 GEWEIGERD    || smoke_bad=1
run smoke-timeout      "$P/exp/bridge.ndjson"       8 1  GEWEIGERD    || smoke_bad=1
run smoke-memory       "$P/exp/bridge.ndjson"       1 120 GEWEIGERD 300000 || smoke_bad=1
echo "--- ter informatie (nanoda-issue #94, open; verwacht: ten onrechte geaccepteerd):"
run info-spoof94       "$T/info-spoof94.ndjson"     1 60 GEACCEPTEERD || true
(( smoke_bad )) && { echo "LET OP: rooktest wijkt af"; final=63; }

# ---- 4. negatieve controles --------------------------------------------------------------------
stamp "4 negatieve controles"
neg_bad=0
run neg-projfromprop   "$T/ProjFromProp.ndjson"     1 60 AFGEWEZEN || neg_bad=1
run neg-sorry-export   "$P/exp/neg.ndjson"          1 120 AFGEWEZEN || neg_bad=1
grep -q 'unpermitted axiom' "$W/out/neg-sorry-export.txt" && grep -q 'sorryAx' "$W/out/neg-sorry-export.txt" \
  && echo "neg_sorry: afgewezen wegens niet-toegestaan axioma sorryAx" \
  || { echo "neg_sorry: reden is niet 'unpermitted axiom … sorryAx'"; neg_bad=1; }
run neg-axiom-small    "$T/neg-axiom.ndjson"        1 60 AFGEWEZEN || neg_bad=1
(( neg_bad )) && { echo "LET OP: negatieve controle mislukt"; (( final )) || final=64; }

# ---- 5. de proef ------------------------------------------------------------------------------------
stamp "5 nanoda op de export van LtsBridge.bridge (8 threads)"
mem
run bridge-8threads "$P/exp/bridge.ndjson" 8 "$BRIDGE_LIMIT" GEACCEPTEERD; b8=$RUN_GOT
mem
case $b8 in
  GEACCEPTEERD) ;;
  AFGEWEZEN) tail -40 "$W/out/bridge-8threads.txt"; fail "nanoda wijst de export van LtsBridge.bridge AF" 65 ;;
  *) tail -40 "$W/out/bridge-8threads.txt"; fail "nanoda WEIGERT de export van LtsBridge.bridge (geen oordeel)" 66 ;;
esac
stamp "5b dezelfde export, 1 thread (tweede meetpunt)"
run bridge-1thread "$P/exp/bridge.ndjson" 1 "$BRIDGE_LIMIT" GEACCEPTEERD || { echo "LET OP: 1 thread wijkt af van 8 threads"; (( final )) || final=66; }
mem

stamp "samenvatting"
printf '%s\n' "${SUMMARY[@]}"
sha256sum "$W"/cfg/bridge-8threads.json
stamp "KLAAR (exit $final)"
exit "$final"
