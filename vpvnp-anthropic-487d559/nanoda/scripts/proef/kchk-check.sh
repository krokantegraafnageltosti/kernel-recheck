#!/usr/bin/env bash
# kchk-check.sh: proefstap in de CHECKER (geen netwerk, geen tokens), alles op /scratch.
#   1. lean4export v4.33.0 (15f6055) bouwen met de gecontroleerde Lean 4.33.1;
#   2. Statement, LtsChallenge, LtsBridge en Neg opnieuw compileren (vers, los van de A2-build);
#   3. exporteren: de afsluiting van LtsBridge.bridge, en als negatieve controle neg_sorry;
#   4. de axioma's in beide exports per naamcomponent nagaan (axscan.sh);
#   5. tijd en piekgeheugen (VmHWM, elke 0,2 s uit /proc gelezen) van bouwen, compileren en exporteren.
# nanoda wordt hier NIET gestart: het binary komt uit de bouwer, en volgens de opdracht van
# 2026-12-03 mag dat in deze proefstap niet in de checker draaien.
#
# Exitcodes: 0 klaar | 30 hash wijkt af | 35 verkeerde Lean | 36 schijf of werkmap | 41 restprocessen
#   50 lean4export bouwt niet | 51 module compileert niet | 52 export mislukt of tijd op
#   53 bridge-export niet schoon (axioma of declaratie) | 54 negatieve controle niet herkend
set -uo pipefail

Q=/checkq/files/vpvnp                # toolchain en hashlijsten van run C (ongewijzigd)
K=/checkq/files/kchk                 # nieuwe invoer voor deze proefstap
W=/scratch/kchk-proef                # werkmap (nvme)
FC=/work/open-math-agents/.oma/formal-conjectures
TC=$Q/lean-4.33.1-linux
LEAN_COMMIT=819816b2e0a3bf405af45ae5c7af2491d8f5bee6
SRC_LIST_SHA=5af5ffa4ab41e6d0412186329cb304102f44f4fda6a0dd8dc1b95e541357ea8d
OWN_LIST_SHA=5fcc61137d1536b9067c8b92f6dcde1d215db9b0557303aa69d82455701469ee
TC_LIST_SHA=575e6f20a490d31da7ba16723abf3dd7207ca114cf4776173f4c921775d3bbce
DEPS_LIST_SHA=391506efc697cb23662c70f6a0584cd69a7fe61b8f3a63309d72f2ddb8f3adbf
KCHK_LIST_SHA=89f81a8f4ce48881d78aaa4eb92e4d0ce1e8f71227a75acac48fd48b13d91247
MIN_FREE_GB=20
EXPORT_LIMIT=7200                    # seconden per export

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done; echo; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /scratch | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)

# measure <label> <limiet s> <stdout-bestand> <opdracht…>: wandklok en VmHWM van het proces zelf
# (geen kindprocessen; env doet exec, dus $! is het programma). Resultaat in MEAS_RC/MEAS_S/MEAS_KB.
declare -a SUMMARY
measure() {
  local label=$1 lim=$2 out=$3; shift 3
  local t0 t1 pid h hwm=0 killed=0
  t0=$(date +%s%3N)
  "$@" > "$out" 2> "$W/logs/$label.err" &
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
  local line; line=$(printf '%-28s exit %-3s %10s s  VmHWM %8d MB' "$label" "$MEAS_RC" "$MEAS_S" $(( hwm / 1024 )))
  echo "$line"; SUMMARY+=("$line")
  [[ -s $W/logs/$label.err ]] && { echo "--- stderr ($label), laatste regels:"; tail -15 "$W/logs/$label.err"; }
  return 0
}
check_list() {  # <map met lijst> <lijst> <verwachte sha256> <map met bestanden>
  local got; got=$(sha256sum < "$1/$2" | cut -c1-64)
  [[ $got == "$3" ]] || fail "hashlijst $2 gewijzigd ($got)" 30
  (cd "$4" && sha256sum --quiet --strict -c "$1/$2") || fail "bestanden onder $4 wijken af van $2" 30
  echo "ok: $(wc -l < "$1/$2") bestanden onder $4 kloppen met $2"
}

# ---- 0. omgeving ---------------------------------------------------------------------------
stamp "0 omgeving"
id; uname -srm; echo "cpu: $(nproc)"; mem
grep -E 'MemTotal|MemAvailable' /proc/meminfo
df -h /scratch /work /checkq 2>/dev/null
echo "glibc van de checker: $(ldd --version 2>&1 | head -1)"
command -v cc gcc clang awk python3 /usr/bin/time || true
free_gb=$(df -P -BG /scratch | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
(( free_gb >= MIN_FREE_GB )) || fail "$free_gb GB vrij op /scratch, minstens $MIN_FREE_GB nodig" 36
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ake |[l]ean4export' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean-processen" 41; }
rm -rf "$W"; mkdir -p "$W"/{home,logs,srcp,olean,exp} || fail "kan $W niet aanmaken" 36

# ---- 1. hashes -------------------------------------------------------------------------------
stamp "1 hashes"
check_list "$Q" toolchain.sha256 "$TC_LIST_SHA" "$TC"
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"
grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 35
s=$(date +%s); check_list "$Q" deps.sha256 "$DEPS_LIST_SHA" "$FC/.lake/packages"; echo "pakketten in $(( $(date +%s) - s )) s"
check_list "$Q" src.sha256 "$SRC_LIST_SHA" "$Q/src"
check_list "$Q" own.sha256 "$OWN_LIST_SHA" "$Q/own"
check_list "$K" kchk.sha256 "$KCHK_LIST_SHA" "$K"
cp "$Q/src/Statement.lean" "$Q/own/LtsChallenge.lean" "$Q/own/LtsBridge.lean" "$K/Neg.lean" "$W/srcp/"
cp "$K/axscan.sh" "$W/"
sha256sum "$W"/srcp/*.lean "$W/axscan.sh"
LP=$W/olean; for p in "$FC"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

# ---- 2. lean4export bouwen -------------------------------------------------------------------
stamp "2 lean4export v4.33.0 (15f6055) bouwen met Lean 4.33.1"
mkdir -p "$W/lean4export" && tar -xf "$K/lean4export-15f6055.tar" -C "$W/lean4export" || fail "uitpakken" 50
echo "lean-toolchain in de bron: $(cat "$W/lean4export/lean-toolchain") (gebouwd met 4.33.1, zoals Anthropic's CI)"
cd "$W/lean4export" || fail "cd" 50
measure lake-build-lean4export 1800 "$W/logs/lake-build.out" "${LEANENV[@]}" "$TC/bin/lake" build lean4export
tail -20 "$W/logs/lake-build.out"
L4E=$W/lean4export/.lake/build/bin/lean4export
(( MEAS_RC == 0 )) && [[ -x $L4E ]] || fail "lean4export bouwt niet" 50
sha256sum "$L4E"; ls -la "$L4E"
cd "$W" || exit 36

# ---- 3. modules compileren ---------------------------------------------------------------------
stamp "3 Statement, LtsChallenge, LtsBridge, Neg compileren (vers)"
cd "$W/srcp" || exit 36
for m in Statement LtsChallenge LtsBridge Neg; do
  measure "lean-$m" 3600 "$W/logs/lean-$m.out" "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" \
    -DautoImplicit=false -R . -o "$W/olean/$m.olean" -i "$W/olean/$m.ilean" "$m.lean"
  grep -E 'error|sorry' "$W/logs/lean-$m.out" | head -5
  (( MEAS_RC == 0 )) || { tail -30 "$W/logs/lean-$m.out"; fail "$m compileert niet" 51; }
done
grep -q "declaration uses .sorry." "$W/logs/lean-LtsBridge.out" && fail "LtsBridge bevat sorry" 51
grep -q "declaration uses .sorry." "$W/logs/lean-Neg.out" || echo "LET OP: Neg gaf geen sorry-waarschuwing"
sha256sum "$W"/olean/*.olean
cd "$W" || exit 36

# ---- 4. exports ------------------------------------------------------------------------------------
stamp "4 export: afsluiting van LtsBridge.bridge"
mem
measure export-bridge "$EXPORT_LIMIT" "$W/exp/bridge.ndjson" "${LEANENV[@]}" LEAN_PATH="$LP" "$L4E" LtsBridge -- LtsBridge.bridge
mem
(( MEAS_RC == 0 )) || fail "export van LtsBridge.bridge mislukt (exit $MEAS_RC)" 52
ls -la "$W/exp/bridge.ndjson"; sha256sum "$W/exp/bridge.ndjson"
bash "$W/axscan.sh" "$W/exp/bridge.ndjson" LtsBridge.bridge; ax=$?
(( ax == 0 )) || fail "bridge-export niet schoon (axscan exit $ax)" 53

stamp "4b export: negatieve controle neg_sorry"
measure export-neg 600 "$W/exp/neg.ndjson" "${LEANENV[@]}" LEAN_PATH="$LP" "$L4E" Neg -- neg_sorry
(( MEAS_RC == 0 )) || fail "export van neg_sorry mislukt (exit $MEAS_RC)" 52
ls -la "$W/exp/neg.ndjson"; sha256sum "$W/exp/neg.ndjson"
bash "$W/axscan.sh" "$W/exp/neg.ndjson" neg_sorry; ax=$?
grep -q 'axioma sorryAx: NIET TOEGESTAAN' < <(bash "$W/axscan.sh" "$W/exp/neg.ndjson") \
  && (( ax == 3 )) && echo "negatieve controle: sorryAx herkend als niet-toegestaan axioma (axscan exit 3)" \
  || fail "negatieve controle: sorryAx niet herkend (axscan exit $ax)" 54

# ---- 5. nanoda ----------------------------------------------------------------------------------
stamp "5 nanoda"
cat > "$W/exp/nanoda-config.json" <<'EOF'
{
  "use_stdin": true,
  "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true,
  "nat_extension": true,
  "string_extension": true,
  "num_threads": 8,
  "stack_size_bytes": 1073741824,
  "print_success_message": true
}
EOF
sha256sum "$W/exp/nanoda-config.json"
echo "nanoda NIET gestart: het binary uit de bouwer mag in deze proefstap niet in de checker draaien."
echo "Klaar voor later: $W/exp/bridge.ndjson, $W/exp/neg.ndjson en de config hierboven."

# ---- samenvatting ----------------------------------------------------------------------------------
stamp "samenvatting metingen"
printf '%s\n' "${SUMMARY[@]}"
echo "bridge.ndjson: $(stat -c %s "$W/exp/bridge.ndjson") B, $(wc -l < "$W/exp/bridge.ndjson") regels"
mem
stamp "KLAAR"
