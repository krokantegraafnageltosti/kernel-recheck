pct() { [[ $MEMMAX =~ ^[0-9]+$ ]] && echo "$(( $1 * 1024 * 100 / MEMMAX ))%" || echo "?%"; }
measure() {
  local label=$1 lim=$2 out=$3 err=$4; shift 4
  local flag=$W/tmp/$label.killed hwmf=$W/tmp/$label.hwm cgf=$W/tmp/$label.cg t0 t1 pid poller
  rm -f "$flag"; echo 0 > "$hwmf"; echo 0 > "$cgf"
  t0=$(date +%s%3N)
  "$@" > "$out" 2> "$err" &
  pid=$!
  ( hwm=0; cg=0
    while kill -0 "$pid" 2>/dev/null; do
      h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' "/proc/$pid/status" 2>/dev/null)
      if [[ -n $h ]] && (( h > hwm )); then hwm=$h; echo "$hwm" > "$hwmf.t" && mv -f "$hwmf.t" "$hwmf"; fi
      c=$(cat /sys/fs/cgroup/memory.current 2>/dev/null); c=$(( ${c:-0} / 1024 ))
      if (( c > cg )); then cg=$c; echo "$cg" > "$cgf.t" && mv -f "$cgf.t" "$cgf"; fi
      if (( $(date +%s%3N) - t0 >= lim )) && [[ ! -e $flag ]]; then : > "$flag"; kill -KILL "$pid" 2>/dev/null; fi
      sleep 0.1
    done ) &
  poller=$!
  wait "$pid"; MEAS_RC=$?
  t1=$(date +%s%3N)
  kill "$poller" 2>/dev/null; wait "$poller" 2>/dev/null
  [[ -e $flag ]] && MEAS_RC=124
  MEAS_MS=$(( t1 - t0 )); MEAS_KB=$(cat "$hwmf" 2>/dev/null || echo 0); MEAS_CGKB=$(cat "$cgf" 2>/dev/null || echo 0)
}
mline() {  # <label>: één regel met tijd en geheugen van de laatste measure
  local line
  line=$(printf '%-24s exit %-3s %9d ms  VmHWM %6d MB  cgroup-piek %6d MB (%s van memory.max)' "$1" "$MEAS_RC" "$MEAS_MS" \
         $(( MEAS_KB / 1024 )) $(( MEAS_CGKB / 1024 )) "$(pct "$MEAS_CGKB")")
  echo "$line"; SUMMARY+=("$line")
}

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
  echo "    --- $2 ($n regels, $(stat -c %s "$f") B, sha256 $(sha256sum < "$f" | cut -c1-64))"
  if (( n <= 400 )); then sed 's/^/    | /' "$f"
  else head -250 "$f" | sed 's/^/    | /'; echo "    | … ($(( n - 350 )) regels weggelaten; volledig in $f)"; tail -100 "$f" | sed 's/^/    | /'; fi
}
mkcfg() {      # <bestand> <export> <threads> [skip|skipsorry]
  if [[ ${4:-} == skipsorry ]]; then
    cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound", "Lean.trustCompiler", "sorryAx"],
  "unpermitted_axiom_hard_error": false, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
  elif [[ ${4:-} == skip ]]; then
    cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound", "Lean.trustCompiler"],
  "unpermitted_axiom_hard_error": false, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
  else
    cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
  fi
}
run() {        # <label> <export> <threads> <limiet ms> <verwacht> [wrapper…]
  local label=$1 f=$2 th=$3 lim=$4 want=$5; shift 5
  local cfg=$W/cfg/$label.json out=$W/out/$label.out err=$W/out/$label.err line ok
  if [[ -n ${CFG_MODE:-} ]]; then mkcfg "$cfg" "$f" "$th" "$CFG_MODE"
  elif [[ -n $ACCEPT_SKIP || $want == NIET-GEACCEPTEERD ]]; then mkcfg "$cfg" "$f" "$th" skip; else mkcfg "$cfg" "$f" "$th"; fi
  measure "$label" "$lim" "$out" "$err" "$@" "${RUNENV[@]}" "$NB" "$cfg"
  classify "$MEAS_RC" "$out" "$err"
  ok=AFWIJKING; [[ $CLS == "$want" || $want == INFO* ]] && ok=ok; [[ $want == INFO* ]] && ok=info
  [[ $want == NIET-GEACCEPTEERD && $CLS != GEACCEPTEERD ]] && ok=ok
  line=$(printf '%-22s exit %-3s %-12s verwacht %-17s %9d ms  VmHWM %6d MB  cgroup-piek %6d MB (%s)  %s' "$label" "$MEAS_RC" "$CLS" "$want" \
         "$MEAS_MS" $(( MEAS_KB / 1024 )) $(( MEAS_CGKB / 1024 )) "$(pct "$MEAS_CGKB")" "$ok")
  echo "$line"; SUMMARY+=("$line"); echo "    reden: $CLS_WHY"
  if [[ $CLS != GEACCEPTEERD || $want == INFO* || -n $ACCEPT_SKIP ]]; then show_full "$out" stdout; show_full "$err" stderr; fi
  RUN_OK=0; [[ $ok != AFWIJKING ]] && RUN_OK=1
  return 0
}
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }

SORRY_RE="declaration uses ['\`]sorry['\`]"   # Lean 4.33: backticks; oudere versies: rechte aanhalingstekens
count_msgs() {  # <bestand>...: zet NE NS NW NL
  NE=$(cat "$@" | grep -cE '(^|: )error'); NS=$(cat "$@" | grep -cE "$SORRY_RE")
  NW=$(cat "$@" | grep -cE ':[0-9]+:[0-9]+: warning'); NL=$(cat "$@" | grep -c 'Note: This linter can be disabled with `set_option linter\.style\.')
}
msgs_ok() {     # <module> [sorry-toegestaan]: harde stop bij error, sorry (tenzij toegestaan) of een niet-stijlwaarschuwing
  local m=$1 ne ns nw nl
  count_msgs "$W/logs/lean-$1.out" "$W/logs/lean-$1.err"; ne=$NE; ns=$NS; nw=$NW; nl=$NL
  echo "$m: errors $ne, sorry-waarschuwingen $ns, waarschuwingen $nw, waarvan stijllinter $nl"
  (( ne == 0 )) || fail "$m: error in de uitvoer" 70
  [[ ${2:-} == sorry-toegestaan ]] || (( ns == 0 )) || fail "$m: sorry" 70
  (( nw - ns == nl )) || fail "$m: waarschuwing die niet van een stijllinter komt" 70
}

ax_ok() {       # <naam> <log> <foutcode>: #print axioms-regel; alleen (een deel van) de drie, universums weggelaten
  local t=$1 log=$2 axl
  if grep -q "'$t' does not depend on any axioms" "$log"; then echo "#print axioms $t: geen"; return 0; fi
  axl=$(grep -o "'$t' depends on axioms: \[[^]]*\]" "$log" | sed 's/.*\[//; s/\]$//' | sed 's/\.{[^}]*}//g' \
        | tr -d ' ' | tr ',' '\n' | grep -v '^$' | LC_ALL=C sort | tr '\n' ' ')
  echo "#print axioms $t: [$axl] (universums weggelaten)"
  [[ -n $axl ]] || fail "#print axioms $t ontbreekt" "$3"
  for a in $axl; do [[ $a == propext || $a == Classical.choice || $a == Quot.sound ]] || fail "#print axioms $t: $a" "$3"; done
}

