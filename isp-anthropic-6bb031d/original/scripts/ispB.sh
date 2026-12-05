#!/usr/bin/env bash
# ispB.sh: spoor B, herkeuring van het origineel anthropics/formal-math 6bb031d, map isp-hilbert-spaces
# (tree 44ffef49469941ade0c2606751868c3fbeee84c9), in de BOUWER, met de toolchain en Mathlib die daar al staan
# (Lean 4.34.1 5045d00, Mathlib d13f23b uit /work/kc-sunflower-3344da5). Opdracht 2026-12-05. Niets openbaars.
# Haalt NIETS op: geen curl, git, lake of elan. Alle Lean/lean4export/nanoda-aanroepen onder env -i zonder
# proxyvariabelen. Eigen werkmap /work/ispB; de zonnebloemmap wordt alleen gelezen en blijft ongewijzigd.
#   ispB.sh proef   P0 omgeving  P1 hashes  P2 Statement + Challenge (Anthropic, alleen Mathlib) compileren
#                   P3 rooktests van de hulpmiddelen onder 4.34.1 (sorry-telling, ax_ok, stijlcontrole, TypeEq,
#                   SorryDeps v2), elk positief en negatief  P4 rooktest nanoda + echte positieve (Statement) en
#                   negatieve (sorry uit Challenge) export
#   ispB.sh main    M1 alle modules compileren (zonder lakefile), PrintAxioms, eigen koppelmodules
#                   M2 leanchecker --fresh Solution  M3 KernelAudit x3 + TypeEq (letterlijke typen)
#                   M4 nanoda gericht op IspBLink (hard error) + negatieve controle  M5 SorryDeps, volledige export
#                   van de importsluiting van Solution, trustcheck, nanoda (sorryAx NIET toegelaten bij 0 afhankelijken)
# Functies measure/mline/classify/show_full/mkcfg/run/sha/need_sha/count_msgs/msgs_ok/ax_ok letterlijk uit
# spoor A (ispA5.sh 8dc6be25...). werkmap_check naar n374016.sh.
# Exitcodes: 0 alles zoals verwacht | 20 omgeving/schijf | 30 hash wijkt af | 31 verkeerde Lean | 36 werkmap
#   41 restprocessen | 60 nanoda-binary | 62 invoer | 63 rooktest nanoda | 64 negatieve controle | 65 rooktest
#   hulpmiddel | 66 Statement/Challenge | 69 module van Anthropic compileert niet of sorry | 70 eigen module
#   71 export mislukt | 72 export niet schoon | 73 KernelAudit/TypeEq | 74 leanchecker | 75 gerichte nanoda
#   76 negatieve controle M4 | 78 volledige run | 79 SorryDeps wijkt af | 80 zonnebloemmap gewijzigd
set -uo pipefail
MODE=${1:?modus}
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted; UT=$KC/untrusted; Z0D=$KC/z0; E=$KC/e535-r2; M=$KC/mo374016-r3; N3=$KC/n374016
I=/buildq/files/ispB
F0=/buildq/files/z0
W=/work/ispB
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
LEAN_COMMIT=5045d0056413266e57c625dcd7c365b10e377c52
MATHLIB_COMMIT=d13f23b723b8a846827a245b89c10fc7d3f11612
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_SNAPZ0=1a0de5210ec0c2a51a7ee6832887db26c81b7fa0148aea10f4729f95a45090ca
SHA_SNAPE=2b77251e0e4b3905bfd15d39924d169e7dc735d02ee804f8b479c9b04086e7cb
SHA_SNAPM=59abc2703eb840469e4ec8b1c211543b54660da26783c4a7c03c297475e38a15
SHA_SNAPN=20c72ef2dd05ffe90f26d115873cf77f69a2352de5c24c2ee4ca8c7b0ee20f13
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_EXPSCAN=376ad34e0db81736f25a0fb6eb908625c3142a03cef0aff962e4c0f88d656bd9
SHA_TRUST=7d0261f3ee1fe9a760a76c53f1f656d7f9a840fdc6d0cb0cd2d78da73f52c27d
SHA_SORRYDEPS=2dd3b3dbcfa78cf2610b8186ebe6ad99203c3a0470e2d7806f52614ca28939c4
Z0_LIST_SHA=01ac35164e22f32e39236d0b773b92708ceb887aadfea653de8fa1d41bdd71ee
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
I_LIST_SHA=c1843d27076072ac4ac6681a16ce35de8618e91f6261008e48685d7f81a7eb42
MIN_FREE_GB=40
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'
ACCEPT_SKIP=''; CFG_MODE=''
# volgorde van de modules van Anthropic (afhankelijkheden uit de importregels)
ANTH_P=(Statement Challenge)
ANTH_M=(Minimal.Blocks Minimal.Lemma1 Minimal.Slots Minimal.Tower Minimal.Lemma2Setup Minimal.Lemma2Reach
        Minimal.Lemma2Split Minimal.Lemma2 Minimal.Construction Minimal.Limit Minimal.Main Minimal Solution)
THMS=(Solution.onL2 Solution.not_ISP Solution.hilbert_space_form)

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
MEMMAX=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done
          printf 'oom_kill=%s\n' "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
trap 'rc=$?; stamp "einde $MODE (exit $rc)"; mem; df -h /work | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY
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


# ---- eigen functies spoor B -------------------------------------------------------------------------
werkmap_check() {  # <exitcode>: zonnebloemmap volledig, naar n374016.sh, plus de snapshot na n374016
  local x=$1 s; s=$(date +%s)
  need_sha "$TC/bin/lean" "$SHA_LEAN" "$x"
  need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" "$x"
  need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" "$x"
  (cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" "$x"
  echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" "$x"
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "toolchain of vertrouwde Mathlib veranderd sinds run 3" "$x"
  echo "toolchain + vertrouwde Mathlib (run3-na): ongewijzigd ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$Z0D/logs/snap-na.sha256" "$SHA_SNAPZ0" "$x"
  (cd "$KC" && sha256sum -c --quiet "$Z0D/logs/snap-na.sha256") || fail "werkmap veranderd sinds het eind van Z0" "$x"
  echo "snapshot na Z0: ongewijzigd ($(wc -l < "$Z0D/logs/snap-na.sha256") bestanden)"
  need_sha "$E/na3.sha256" "$SHA_SNAPE" "$x"
  (cd "$KC" && sha256sum -c --quiet "$E/na3.sha256") || fail "e535-r2: snapshot wijkt af" "$x"
  echo "snapshot e535-r2/na3: ongewijzigd ($(wc -l < "$E/na3.sha256") bestanden)"
  need_sha "$KC/mo374016-r3-na.sha256" "$SHA_SNAPM" "$x"
  (cd "$KC" && sha256sum -c --quiet mo374016-r3-na.sha256) || fail "mo374016-r3: snapshot wijkt af" "$x"
  echo "snapshot mo374016-r3-na: ongewijzigd ($(wc -l < "$KC/mo374016-r3-na.sha256") bestanden)"
  need_sha "$N3/logs/snap-na.sha256" "$SHA_SNAPN" "$x"
  (cd "$KC" && sha256sum -c --quiet "$N3/logs/snap-na.sha256") || fail "n374016: snapshot wijkt af" "$x"
  echo "snapshot n374016/snap-na: ongewijzigd ($(wc -l < "$N3/logs/snap-na.sha256") bestanden)"
  need_sha "$Z0D/bin/nanoda_bin" "$BIN_SHA" "$x"
  need_sha "$Z0D/l4e/.lake/build/bin/lean4export" "$L4E_SHA" "$x"
  need_sha "$KC/run3/KernelAudit.lean" "$SHA_KA" "$x"
  echo "(werkmap_check $(( $(date +%s) - s )) s)"
}
kc_meta() {  # <uitvoer>: pad, soort, grootte en mtime van ALLES onder de zonnebloemmap
  (cd "$KC" && find . -printf '%P\t%y\t%s\t%T@\n' | LC_ALL=C sort) > "$1"
  echo "zonnebloemmap: $(wc -l < "$1") items, lijst-sha256 $(sha "$1")"
}
kc_meta_cmp() {  # <label>
  local now=$W/state/kc-meta-$1.txt
  kc_meta "$now"
  if cmp -s "$W/state/kc-meta-ref.txt" "$now"; then echo "zonnebloemmap ($1): gelijk aan de referentie (pad, soort, grootte, mtime)"
  else diff "$W/state/kc-meta-ref.txt" "$now" | head -40; fail "zonnebloemmap gewijzigd ($1)" 80; fi
}
inputs_check() {  # <exitcode>
  need_sha "$I/SUMS" "$I_LIST_SHA" "$1"
  (cd "$I" && sha256sum --quiet --strict -c SUMS) || fail "invoer wijkt af van SUMS" "$1"
  echo "invoer: $(wc -l < "$I/SUMS") bestanden kloppen met SUMS"
  need_sha "$F0/z0.sha256" "$Z0_LIST_SHA" "$1"
  (cd "$F0" && sha256sum --quiet --strict -c z0.sha256) || fail "invoer z0 (tests, expscan) wijkt af" "$1"
}
own_state_check() {
  if [[ -f $W/state/oleans.sha256 ]]; then
    (cd "$W/olean" && sha256sum --quiet --strict -c "$W/state/oleans.sha256") || fail "eigen of gecompileerde .olean gewijzigd" 62
    echo "ok: $(wc -l < "$W/state/oleans.sha256") .olean-bestanden onder $W/olean ongewijzigd"
  fi
}
olean_state() {  # legt de huidige .olean's vast
  (cd "$W/olean" && find . -name '*.olean' -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$W/state/oleans.sha256"
  echo "vastgelegd: $(wc -l < "$W/state/oleans.sha256") .olean-bestanden, lijst-sha256 $(sha "$W/state/oleans.sha256")"
}
hashes_step() {  # <label>: na elke stap: toolchain + vertrouwde Mathlib, binaries, invoer, eigen .olean's, zonnebloemmap
  stamp "hashes ($1)"
  local s; s=$(date +%s)
  need_sha "$TC/bin/lean" "$SHA_LEAN" 30; need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" 30
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 30
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "toolchain of vertrouwde Mathlib veranderd ($1)" 30
  echo "toolchain + vertrouwde Mathlib (run3-na): ongewijzigd ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$NB" "$BIN_SHA" 60; need_sha "$L4E" "$L4E_SHA" 60
  inputs_check 62
  own_state_check
  kc_meta_cmp "$1"
  echo "(hashes $1: $(( $(date +%s) - s )) s)"
}
anth_compile() {  # <Module> [sorry=<n>]: module van Anthropic compileren tegen de vertrouwde Mathlib, zonder lakefile
  local m=$1 want_sorry=${2:-0} p
  p=${m//./\/}
  mkdir -p "$W/olean/$(dirname "$p")"
  measure "lean-$m" 3600000 "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/src" \
    "$TC/bin/lean" -DautoImplicit=false -R . -o "$W/olean/$p.olean" -i "$W/olean/$p.ilean" "$p.lean"
  mline "lean-$m"
  local rc=$MEAS_RC
  count_msgs "$W/logs/lean-$m.out" "$W/logs/lean-$m.err"
  local line; line=$(printf 'module %-22s exit %-3s errors %s, sorry %s, waarschuwingen %s (stijl %s, overig %s)' "$m" "$rc" "$NE" "$NS" "$NW" "$NL" $(( NW - NS - NL )))
  echo "$line"; SUMMARY+=("$line")
  if (( NW > NS )); then echo "    overige waarschuwingen (niet van sorry; ter informatie, geen stop):"
    grep -E ':[0-9]+:[0-9]+: warning' "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" | grep -vE "$SORRY_RE" | sed 's/^/    | /' | head -40; fi
  (( NE > 0 )) && cat "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" | head -60
  (( rc == 0 && NE == 0 )) || fail "$m: compileert niet (exit $rc, errors $NE)" "$ANTH_FAIL"
  (( NS == want_sorry )) || fail "$m: $NS sorry-waarschuwingen, verwacht $want_sorry" "$ANTH_FAIL"
  [[ -f $W/olean/$p.olean ]] || fail "$m: geen .olean" "$ANTH_FAIL"
  echo "    $p.olean sha256 $(sha "$W/olean/$p.olean")"
}
own_compile() {  # <Module> [sorry-toegestaan]: eigen module, strikte controle (msgs_ok)
  local m=$1
  measure "lean-$m" 3600000 "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/own" \
    "$TC/bin/lean" -DautoImplicit=false -R . -o "$W/olean/$m.olean" -i "$W/olean/$m.ilean" "$m.lean"
  mline "lean-$m"; cat "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" | head -40
  (( MEAS_RC == 0 )) || fail "$m: exit $MEAS_RC" 70
  msgs_ok "$m" ${2:-}
}
typeeq() {  # <label> <Module> <args…>
  local label=$1 m=$2; shift 2
  measure "typeeq-$label" 1800000 "$W/logs/typeeq-$label.out" "$W/logs/typeeq-$label.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPW" "$TC/bin/lean" --run "$W/own/TypeEq.lean" "$m" "$@"
  mline "typeeq-$label"; cat "$W/logs/typeeq-$label.out" "$W/logs/typeeq-$label.err"
  TE_RC=$MEAS_RC
}
TYPES_EXPECT=$'TYPE Solution.onL2 thm levelParams=[] :: Statement.OnL2\nTYPE Solution.not_ISP thm levelParams=[] :: Not Statement.ISP\nTYPE Solution.hilbert_space_form thm levelParams=[] :: Statement.HilbertSpaceForm'
types_ok() {  # <uitvoer van TypeEq>: 0 als de drie typeregels precies de verwachte zijn
  [[ $(grep -E '^TYPE Solution\.' "$1") == "$TYPES_EXPECT" ]]
}
stmt_imports_ok() {  # <uitvoer>: Statement importeert (naast Init) alleen Mathlib
  local l; l=$(grep '^IMPORTS Statement := ' "$1") || return 1
  [[ $(sed 's/^IMPORTS Statement := \[//; s/\]$//' <<<"$l" | tr -d ' ' | tr ',' '\n' | grep -vx Init | LC_ALL=C sort -u | tr '\n' ' ') == "Mathlib " ]]
}
sorrydeps() {  # <label> <Module> <wortels…>
  local label=$1 m=$2; shift 2
  measure "sorrydeps-$label" 900000 "$W/logs/sorrydeps-$label.out" "$W/logs/sorrydeps-$label.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPW" "$TC/bin/lean" --run "$W/own/SorryDeps.lean" "$m" \
    --axioms sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler --roots "$@"
  mline "sorrydeps-$label"
  grep -v '^  DEP Lean.trustCompiler' "$W/logs/sorrydeps-$label.out" | head -100; head -20 "$W/logs/sorrydeps-$label.err"
  SD_RC=$MEAS_RC
}
export_() {  # <label> <Module> [-- namen…]: lean4export naar $W/exp/<label>.ndjson
  local label=$1 m=$2; shift 2
  measure "export-$label" $((2*3600*1000)) "$W/exp/$label.ndjson" "$W/logs/export-$label.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPW" "$L4E" "$m" "$@"
  mline "export-$label"; head -20 "$W/logs/export-$label.err"
  (( MEAS_RC == 0 )) || fail "export $label mislukt (exit $MEAS_RC)" 71
  local f=$W/exp/$label.ndjson
  echo "$label.ndjson: $(stat -c %s "$f") B, $(wc -l < "$f") regels, sha256 $(sha "$f")"
  head -1 "$f" | head -c 300; echo
  head -1 "$f" | grep -q '"format":{"version":"3.1.0"}' || fail "export $label: formaat niet 3.1.0" 71
  head -1 "$f" | grep -q "\"githash\":\"$LEAN_COMMIT\"" || fail "export $label: githash niet $LEAN_COMMIT" 71
}
sorry_names() { grep -c '"str":"sorryAx"' "$1"; }

# ---- 0. omgeving ------------------------------------------------------------------------------------
stamp "0 omgeving ($MODE)"
id; uname -srm; echo "cpu: $(nproc)"
echo "memory.max: $MEMMAX"; mem
[[ $MEMMAX =~ ^[0-9]+$ ]] || fail "memory.max is geen getal ($MEMMAX)" 20
(( MEMMAX >= 32 * 1024 * 1024 * 1024 )) || fail "memory.max kleiner dan 32 GiB (volledige export: tot 26 GB in de cgroup verwacht)" 20
df -h /work /buildq 2>&1
wsrc=$(df -P /work | tail -1 | tr -s ' ' | cut -d' ' -f1); echo "bron van /work: $wsrc"
[[ $wsrc == /dev/nvme* ]] || fail "/work is niet de nvme ($wsrc)" 20
free_gb=$(df -P -BG /work | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
echo "vrij op /work: $free_gb GB (minimum $MIN_FREE_GB)"; (( free_gb >= MIN_FREE_GB )) || fail "te weinig ruimte op /work" 20
command -v python3 >/dev/null || fail "geen python3" 20
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 41; }
[[ $W == /work/ispB ]] || fail "werkmap niet /work/ispB" 36
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
LPW=$LP:$W/olean
NB=$W/bin/nanoda_bin
L4E=$Z0D/l4e/.lake/build/bin/lean4export

if [[ $MODE == proef ]]; then
# ---- P1 hashes vooraf, werkmap aanmaken ---------------------------------------------------------------
stamp "P1 hashes vooraf (volledig)"
werkmap_check 30
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"; grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 31
grep -q 'version 4.34.1' <<<"$lv" || fail "geen Lean 4.34.1" 31
mh=$(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null); echo "Mathlib .git/HEAD: $mh"
[[ $mh == "$MATHLIB_COMMIT" ]] || fail "Mathlib niet op $MATHLIB_COMMIT" 30
echo "--- vertrouwde pakketten (HEAD) tegenover lake-manifest.json van Anthropic:"
for p in "$TR"/.lake/packages/*; do printf '  %-18s %s\n' "$(basename "$p")" "$(cat "$p/.git/HEAD" 2>/dev/null)"; done
inputs_check 62
cat "$I/SUMS"
python3 -I - "$I/src/lake-manifest.json" "$TR/.lake/packages" <<'PY' || fail "manifest van Anthropic wijkt af van de vertrouwde pakketten" 30
import json, sys, os
m = json.load(open(sys.argv[1]))
bad = 0
for p in m["packages"]:
    d = os.path.join(sys.argv[2], p["name"], ".git", "HEAD")
    have = open(d).read().strip() if os.path.exists(d) else None
    ok = have == p["rev"]
    bad += not ok
    print(f"  manifest {p['name']:18} {p['rev']}  vertrouwd {have}  {'ok' if ok else 'AFWIJKING'}")
sys.exit(1 if bad else 0)
PY
rm -rf "$W"; mkdir -p "$W"/{home,tmp,cfg,out,logs,src,own,olean,exp,bin,state,tests} || fail "kan $W niet aanmaken" 36
cp -r "$I/src/." "$W/src/"; cp "$I"/own/*.lean "$W/own/"
cp "$KC/run3/KernelAudit.lean" "$W/own/KernelAudit.lean"; need_sha "$W/own/KernelAudit.lean" "$SHA_KA" 30
need_sha "$W/own/SorryDeps.lean" "$SHA_SORRYDEPS" 62
cp "$F0/expscan.py" "$W/expscan.py"; need_sha "$W/expscan.py" "$SHA_EXPSCAN" 62
cp "$I/trustcheck.py" "$W/trustcheck.py"; need_sha "$W/trustcheck.py" "$SHA_TRUST" 62
cp -r "$F0/tests/." "$W/tests/"
cp "$Z0D/bin/nanoda_bin" "$NB"; chmod 755 "$NB"; need_sha "$NB" "$BIN_SHA" 60
hv=$("${RUNENV[@]}" "$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "nanoda --help: '$hv'" 60; echo "nanoda --help: $hv"
need_sha "$L4E" "$L4E_SHA" 60
(cd "$W/src" && sha256sum --quiet --strict -c "$I/src.sha256") || fail "bronnen in de werkmap wijken af van src.sha256" 62
echo "bronnen in $W/src: $(wc -l < "$I/src.sha256") bestanden kloppen met src.sha256"
grep -rn 'sorry' --include='*.lean' "$W/src" | grep -v "^$W/src/Challenge.lean:" && fail "sorry buiten Challenge.lean in de bronnen" 62
echo "tekst 'sorry' in de bronnen: alleen in Challenge.lean ($(grep -c sorry "$W/src/Challenge.lean") regels, waarvan 1 commentaar)"
kc_meta "$W/state/kc-meta-ref.txt"

# ---- P2 Statement en Challenge ------------------------------------------------------------------------
stamp "P2 Statement.lean en Challenge.lean van Anthropic (alleen Mathlib) compileren"
ANTH_FAIL=66
anth_compile Statement 0
anth_compile Challenge 3
hashes_step na-P2

# ---- P3 rooktests van de hulpmiddelen onder 4.34.1 -----------------------------------------------------
stamp "P3a sorry-telling (beide schrijfwijzen)"
own_compile RookSorry1 sorry-toegestaan
count_msgs "$W/logs/lean-RookSorry1.out" "$W/logs/lean-RookSorry1.err"; s1="$NE $NS $NW $NL"
own_compile RookSorry0
count_msgs "$W/logs/lean-RookSorry0.out" "$W/logs/lean-RookSorry0.err"; s0="$NE $NS $NW $NL"
echo "RookSorry1: $s1 (verwacht 0 1 1 0); RookSorry0: $s0 (verwacht 0 0 0 0)"
( msgs_ok RookSorry1 ) > "$W/logs/r-msgs1.txt"; r1=$?; cat "$W/logs/r-msgs1.txt"
printf "x.lean:1:8: warning: declaration uses 'sorry'\n" > "$W/tmp/oud.txt"; count_msgs "$W/tmp/oud.txt"; so=$NS
echo "msgs_ok RookSorry1 zonder toestemming: exit $r1 (verwacht 70); oude schrijfwijze: sorry $so (verwacht 1)"
[[ $s1 == "0 1 1 0" && $s0 == "0 0 0 0" && $r1 == 70 && $so == 1 ]] || fail "rooktest sorry-telling wijkt af" 65
grep -c 'declaration uses `sorry`' "$W/logs/lean-Challenge.out" "$W/logs/lean-Challenge.err" | sed 's/^/schrijfwijze 4.34.1 (backticks) in Challenge: /'

stamp "P3b ax_ok (universum-achtervoegsel; geen axioma's; vreemd axioma)"
own_compile RookAx
grep "depends on axioms\|does not depend" "$W/logs/lean-RookAx.out"
grep -q "'rookAxDrie' depends on axioms: \[.*\.{" "$W/logs/lean-RookAx.out" || fail "rookAxDrie: geen universum-achtervoegsel in de uitvoer (ax_ok-test zou niets testen)" 65
( ax_ok rookAxDrie "$W/logs/lean-RookAx.out" 65 ); a1=$?
( ax_ok rookAxGeen "$W/logs/lean-RookAx.out" 65 ); a2=$?
( ax_ok rookAxBad  "$W/logs/lean-RookAx.out" 65 ); a3=$?
echo "ax_ok: rookAxDrie $a1 (verwacht 0), rookAxGeen $a2 (verwacht 0), rookAxBad $a3 (verwacht 65)"
[[ $a1 == 0 && $a2 == 0 && $a3 == 65 ]] || fail "rooktest ax_ok wijkt af" 65

stamp "P3c stijlcontrole (alleen stijlwaarschuwingen tellen)"
measure lean-RookStyle 3600000 "$W/logs/lean-RookStyle.out" "$W/logs/lean-RookStyle.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/own" "$TC/bin/lean" -DautoImplicit=false -R . RookStyle.lean
mline lean-RookStyle; cat "$W/logs/lean-RookStyle.out" "$W/logs/lean-RookStyle.err" | head -20; st_rc=$MEAS_RC
count_msgs "$W/logs/lean-RookStyle.out" "$W/logs/lean-RookStyle.err"; ss="$NE $NS $NW $NL"
( msgs_ok RookStyle ) > "$W/logs/r-style.txt"; c1=$?; cat "$W/logs/r-style.txt"
measure lean-RookWarn 600000 "$W/logs/lean-RookWarn.out" "$W/logs/lean-RookWarn.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/own" "$TC/bin/lean" -R . RookWarn.lean
cat "$W/logs/lean-RookWarn.out" "$W/logs/lean-RookWarn.err" | head; wr=$MEAS_RC
( msgs_ok RookWarn ) > "$W/logs/r-warn.txt"; c2=$?; cat "$W/logs/r-warn.txt"
echo "RookStyle: exit $st_rc, telling $ss (verwacht 0 0 n n met n>=1), msgs_ok $c1 (verwacht 0); RookWarn: exit $wr, msgs_ok $c2 (verwacht 70)"
read -r e_ s_ w_ l_ <<<"$ss"
[[ $st_rc == 0 && $e_ == 0 && $s_ == 0 && $w_ -ge 1 && $w_ == "$l_" && $c1 == 0 && $wr == 0 && $c2 == 70 ]] || fail "rooktest stijlcontrole wijkt af" 65

stamp "P3d TypeEq (letterlijke typen) op Challenge (positief) en NegType (negatief)"
typeeq challenge Challenge --names "${THMS[@]}" Statement.OnL2 Statement.ISP Statement.HilbertSpaceForm --imports Statement Challenge --present Statement Challenge Solution Minimal
(( TE_RC == 0 )) || fail "TypeEq Challenge: exit $TE_RC" 65
types_ok "$W/logs/typeeq-challenge.out" || fail "TypeEq Challenge: typen niet zoals verwacht" 65
stmt_imports_ok "$W/logs/typeeq-challenge.out" || fail "Statement importeert niet alleen Mathlib" 65
echo "Challenge: de drie typen zijn letterlijk Statement.OnL2, Not Statement.ISP, Statement.HilbertSpaceForm; Statement importeert alleen Mathlib"
own_compile NegType sorry-toegestaan
typeeq negtype NegType --names "${THMS[@]}"
(( TE_RC == 0 )) || fail "TypeEq NegType: exit $TE_RC" 65
types_ok "$W/logs/typeeq-negtype.out" && fail "TypeEq/types_ok ziet het verschil in NegType niet" 65
echo "NegType: typevergelijking keurt af, zoals verwacht"

stamp "P3e SorryDeps v2 op Challenge (positief: precies de drie challenge-stellingen) en Statement (negatief: geen)"
sorrydeps challenge Challenge "${THMS[@]}"
(( SD_RC == 0 )) || fail "SorryDeps Challenge: exit $SD_RC" 65
SD=$W/logs/sorrydeps-challenge.out
got=$(awk '$1=="DEP" && $2=="sorryAx" {print $3"|"$4"|"$5"|"$6}' "$SD" | LC_ALL=C sort | tr '\n' ' ')
want="Solution.hilbert_space_form|Challenge|thm|direct Solution.not_ISP|Challenge|thm|direct Solution.onL2|Challenge|thm|direct "
echo "sorryAx-afhankelijk: [$got]"; [[ $got == "$want" ]] || fail "SorryDeps Challenge: verwacht [$want]" 65
grep -qx 'AFHANKELIJK Lean.ofReduceBool 0' "$SD" && grep -qx 'AFHANKELIJK Lean.ofReduceNat 0' "$SD" \
  || fail "SorryDeps Challenge: ofReduceBool/ofReduceNat gebruikt in Mathlib d13f23b (zie DEP-regels)" 65
for t in "${THMS[@]}"; do grep -qxF "WORTEL $t: afhankelijk van sorryAx in de afsluiting: [$t]" "$SD" || fail "SorryDeps: WORTEL $t" 65; done
echo "trustCompiler-gebruikers: $(awk '$1=="DEP" && $2=="Lean.trustCompiler" {print $3}' "$SD" | tr '\n' ' ')"
sorrydeps statement Statement Statement.OnL2 Statement.ISP Statement.HilbertSpaceForm
(( SD_RC == 0 )) || fail "SorryDeps Statement: exit $SD_RC" 65
grep -qx 'AFHANKELIJK sorryAx 0' "$W/logs/sorrydeps-statement.out" || fail "SorryDeps Statement: sorryAx-afhankelijken gevonden" 65
echo "SorryDeps: Challenge precies de drie, Statement nul, zoals verwacht"
hashes_step na-P3

# ---- P4 rooktest nanoda + echte exports -----------------------------------------------------------------
stamp "P4a rooktest nanoda (indeling als spoor A)"
T=$W/tests; bad=0
run smoke-accept       "$T/pos-def.ndjson"          1 60000 GEACCEPTEERD;  (( RUN_OK )) || bad=1
run smoke-reject-type  "$T/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
run smoke-unpermitted  "$T/neg-axiom.ndjson"        1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
run smoke-decline      "$T/decline-backref.ndjson"  1 60000 GEWEIGERD;     (( RUN_OK )) || bad=1
run smoke-dup-panic    "$T/smoke-dup.ndjson"        1 60000 GEWEIGERD;     (( RUN_OK )) || bad=1
run smoke-timeout      "$T/pos-def.ndjson"          1 1000  GEWEIGERD bash -c 'sleep 30; exec "$@"' _; (( RUN_OK )) || bad=1
run smoke-signal       "$T/pos-def.ndjson"          1 60000 GEWEIGERD bash -c 'kill -KILL $$' _; (( RUN_OK )) || bad=1
echo "smoke-memory           VERVALLEN: geheugen op = SIGKILL -> GEWEIGERD, pad getest met smoke-signal"
run info-spoof94       "$T/info-spoof94.ndjson"     1 60000 INFO
python3 -I "$W/expscan.py" "$T/info-spoof94.ndjson" > /dev/null; e=$?
(( e == 3 )) && echo "    expscan op spoof94: exit 3, zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; bad=1; }
run neg-projfromprop   "$T/ProjFromProp.ndjson"     1 60000 AFGEWEZEN;     (( RUN_OK )) || bad=1
ACCEPT_SKIP=sorryAx
run smoke-skip-unused  "$T/neg-axiom.ndjson"        1 60000 GEACCEPTEERD;  (( RUN_OK )) || bad=1
[[ $CLS_N == 0 ]] || { echo "    LET OP: verwacht N=0, kreeg '$CLS_N'"; bad=1; }
ACCEPT_SKIP=''
(( bad )) && fail "rooktest nanoda wijkt af" 63

stamp "P4b echte positieve export: de drie formuleringen uit Statement (alleen Mathlib)"
export_ stmt Statement -- Statement.OnL2 Statement.ISP Statement.HilbertSpaceForm
python3 -I "$W/expscan.py" "$W/exp/stmt.ndjson" --require Statement.OnL2 --require Statement.ISP --require Statement.HilbertSpaceForm \
  > "$W/logs/expscan-stmt.txt"; e=$?; grep -v '^eerste sleutels' "$W/logs/expscan-stmt.txt"
(( e == 0 )) || fail "expscan Statement: exit $e" 64
stmt_n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-stmt.txt")
run real-statement "$W/exp/stmt.ndjson" 8 1800000 GEACCEPTEERD
[[ $RUN_OK == 1 && $CLS_N == "$stmt_n" ]] || fail "nanoda op Statement: $CLS N=$CLS_N, export $stmt_n" 64
echo "    telling: nanoda $CLS_N = expscan $stmt_n"

stamp "P4c echte negatieve export: de drie challenge-stellingen (sorry van Anthropic)"
export_ challenge Challenge -- "${THMS[@]}"
echo "naam sorryAx in de export: $(sorry_names "$W/exp/challenge.ndjson") keer"
python3 -I "$W/expscan.py" "$W/exp/challenge.ndjson" > "$W/logs/expscan-challenge.txt"; e=$?
grep -E '^axioma|^NANODA|^UITSLAG' "$W/logs/expscan-challenge.txt"
(( e == 3 )) || fail "expscan Challenge: exit $e, verwacht 3" 64
run neg-challenge-hard "$W/exp/challenge.ndjson" 8 600000 AFGEWEZEN
(( RUN_OK )) && grep -q 'unpermitted axiom "sorryAx"' "$W/out/neg-challenge-hard.err" || fail "negatieve controle Challenge (hard) wijkt af" 64
run neg-challenge-skip "$W/exp/challenge.ndjson" 8 600000 NIET-GEACCEPTEERD
(( RUN_OK )) || fail "negatieve controle Challenge (sorryAx overgeslagen maar gebruikt) wijkt af" 64
olean_state
hashes_step na-P4
: > "$W/state/proef-ok"
stamp "samenvatting proef"; printf '%s\n' "${SUMMARY[@]}"
stamp "PROEF KLAAR: alles zoals verwacht"
exit 0
fi

[[ $MODE == main ]] || fail "onbekende modus $MODE" 2
# ===================================================================================================
[[ -f $W/state/proef-ok && -f $W/state/kc-meta-ref.txt ]] || fail "proef niet (geslaagd) gedraaid" 36
hashes_step voor-main
ANTH_FAIL=69

# ---- M1 alle modules ---------------------------------------------------------------------------------
stamp "M1 alle modules van Anthropic compileren, zonder lakefile, in afhankelijkheidsvolgorde"
t_m1=$(date +%s)
for m in "${ANTH_M[@]}"; do anth_compile "$m" 0; done
echo "M1 modules van Anthropic: $(( $(date +%s) - t_m1 )) s"
stamp "M1b scripts/PrintAxioms.lean (Anthropic)"
measure lean-PrintAxioms 1800000 "$W/logs/lean-PrintAxioms.out" "$W/logs/lean-PrintAxioms.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/src" "$TC/bin/lean" -DautoImplicit=false -R . scripts/PrintAxioms.lean
mline lean-PrintAxioms; cat "$W/logs/lean-PrintAxioms.out" "$W/logs/lean-PrintAxioms.err"
(( MEAS_RC == 0 )) || fail "PrintAxioms: exit $MEAS_RC" 69
for t in "${THMS[@]}"; do ax_ok "$t" "$W/logs/lean-PrintAxioms.out" 69; done
olean_state
hashes_step na-M1-anthropic
stamp "M1c eigen koppelmodules"
own_compile IspBStmt
own_compile IspBLink
for t in IspBLink.onL2 IspBLink.notISP IspBLink.hsf; do ax_ok "$t" "$W/logs/lean-IspBLink.out" 70; done
own_compile NegB
olean_state
hashes_step na-M1

# ---- M2 leanchecker --fresh ------------------------------------------------------------------------------
stamp "M2 leanchecker --fresh Solution (limiet 3 u)"
measure leanchecker $((3*3600*1000)) "$W/logs/leanchecker.out" "$W/logs/leanchecker.err" \
  "${LEANENV[@]}" LEAN_PATH="$LPW" "$TC/bin/leanchecker" --fresh Solution
lc=$MEAS_RC; mline leanchecker
show_full "$W/logs/leanchecker.out" stdout; show_full "$W/logs/leanchecker.err" stderr
(( lc == 0 )) || fail "leanchecker: exit $lc" 74
hashes_step na-M2

# ---- M3 KernelAudit + TypeEq ---------------------------------------------------------------------------
stamp "M3 KernelAudit (loadExts := false), niet-vertrouwd: Minimal, Solution"
ka_run() {  # <label> <formuleringsmodule> <formulering> <stelling>
  measure "ka-$1" 3600000 "$W/logs/ka-$1.out" "$W/logs/ka-$1.err" \
    "${LEANENV[@]}" LEAN_PATH="$LPW" bash -c 'cd "$1" && shift && exec "$@"' _ "$W/own" \
    "$TC/bin/lean" --run KernelAudit.lean "$2" Solution "$3" "$4" Minimal Solution \
    --groups Minimal=Minimal Solution=Solution Statement=Statement Koppeling=IspBStmt Mathlib=Mathlib Batteries=Batteries \
             Lean-kern=Init,Std,Lean \
    --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler
  mline "ka-$1"; cat "$W/logs/ka-$1.out" "$W/logs/ka-$1.err"
  local o=$W/logs/ka-$1.out
  (( MEAS_RC == 0 )) && grep -q '^KERNELAUDIT: OK$' "$o" || fail "KernelAudit $1 keurt af of meldt geen OK" 73
  grep -qxF "KERNEL: $4 heeft het type $3 (geaccepteerd)" "$o" || fail "KernelAudit $1: typeregel ontbreekt" 73
  grep -qE "^formulering gebruikt [0-9]+ constanten; ontbrekend: \[\]; uit niet-vertrouwde modules: \[\]$" "$o" || fail "KernelAudit $1: formulering niet zuiver" 73
  grep -qE "^AXIOMA'S \(eigen berekening\): #\[(propext|Classical.choice|Quot.sound)?(, (propext|Classical.choice|Quot.sound))*\]$" "$o" \
    || fail "KernelAudit $1: axiomalijst onverwacht" 73
  grep -qx 'ontbrekende constanten: \[\]' "$o" || fail "KernelAudit $1: ontbrekende constanten" 73
  grep -qx 'unsafe/partial in afhankelijkheden: \[\]' "$o" || fail "KernelAudit $1: unsafe/partial" 73
  for a in sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler; do
    grep -q "^NIET IN AFSLUITING: $a " "$o" || fail "KernelAudit $1: $a in de afsluiting" 73; done
}
ka_run onL2 Statement Statement.OnL2 Solution.onL2
ka_run notISP IspBStmt IspB.NotISP Solution.not_ISP
ka_run hsf Statement Statement.HilbertSpaceForm Solution.hilbert_space_form
stamp "M3b TypeEq: letterlijke typen in Solution, gelijk aan Challenge; Challenge niet in de importsluiting"
typeeq solution Solution --names "${THMS[@]}" Statement.OnL2 Statement.ISP Statement.HilbertSpaceForm --imports Statement Solution --present Statement Challenge Minimal.Main
(( TE_RC == 0 )) || fail "TypeEq Solution: exit $TE_RC" 73
types_ok "$W/logs/typeeq-solution.out" || fail "TypeEq Solution: typen niet letterlijk de formuleringen uit Statement" 73
stmt_imports_ok "$W/logs/typeeq-solution.out" || fail "Statement importeert niet alleen Mathlib" 73
diff <(grep '^TYPE' "$W/logs/typeeq-challenge.out") <(grep '^TYPE' "$W/logs/typeeq-solution.out") || fail "typen in Solution wijken af van Challenge" 73
grep -qx 'AANWEZIG Challenge nee' "$W/logs/typeeq-solution.out" || fail "Challenge zit in de importsluiting van Solution" 73
echo "TypeEq: de drie typen in Solution zijn letterlijk die uit Statement en gelijk aan die in Challenge (ook de drie defs); Challenge niet in de importsluiting"
hashes_step na-M3

# ---- M4 nanoda gericht -------------------------------------------------------------------------------------
stamp "M4 gerichte export van IspBLink (drie koppelingen), expscan, nanoda (alleen de drie axioma's, hard error)"
export_ link IspBLink -- IspBLink.onL2 IspBLink.notISP IspBLink.hsf
measure expscan-link 3600000 "$W/logs/expscan-link.txt" "$W/logs/expscan-link.err" python3 -I "$W/expscan.py" "$W/exp/link.ndjson" \
  $(for t in "${THMS[@]}" Statement.OnL2 Statement.ISP Statement.HilbertSpaceForm IspB.NotISP; do echo --require "$t"; done) \
  --link IspBLink.onL2=Statement.OnL2=Solution.onL2 --link IspBLink.notISP=IspB.NotISP=Solution.not_ISP \
  --link IspBLink.hsf=Statement.HilbertSpaceForm=Solution.hilbert_space_form --namespace IspBLink=3 --namespace IspB=1
es=$MEAS_RC; mline expscan-link; grep -v '^eerste sleutels' "$W/logs/expscan-link.txt"; cat "$W/logs/expscan-link.err"
(( es == 0 )) || fail "gerichte export niet schoon (expscan exit $es)" 72
sn=$(sorry_names "$W/exp/link.ndjson"); echo "naam sorryAx in de gerichte export: $sn keer"
(( sn == 0 )) || fail "sorryAx staat in de gerichte export" 72
exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-link.txt")
run link-8threads "$W/exp/link.ndjson" 8 $((3600*1000)) GEACCEPTEERD
show_full "$W/out/link-8threads.out" stdout; cat "$W/cfg/link-8threads.json"
echo "telling: nanoda ${CLS_N:-—}, export $exp_n"
[[ $CLS == GEACCEPTEERD && $CLS_N == "$exp_n" ]] || fail "gerichte nanoda: $CLS, N=$CLS_N, export $exp_n" 75
LINK_N=$exp_n
stamp "M4b negatieve controle: NegB.neg (sorry uit Challenge in de afsluiting)"
export_ negb NegB -- NegB.neg
echo "naam sorryAx in de export: $(sorry_names "$W/exp/negb.ndjson") keer"
python3 -I "$W/expscan.py" "$W/exp/negb.ndjson" | grep -E '^axioma|^NANODA|^UITSLAG'; e=${PIPESTATUS[0]}
run neg-negb "$W/exp/negb.ndjson" 8 600000 AFGEWEZEN
(( RUN_OK && e == 3 )) && grep -q 'unpermitted axiom "sorryAx"' "$W/out/neg-negb.err" || fail "negatieve controle M4 wijkt af" 76
echo "NegB.neg: AFGEWEZEN wegens sorryAx, zoals verwacht"
hashes_step na-M4

# ---- M5 volledige importsluiting van Solution ---------------------------------------------------------------
stamp "M5a SorryDeps v2 op Solution (constantentabel, zonder initializers)"
sorrydeps solution Solution "${THMS[@]}"
(( SD_RC == 0 )) || fail "SorryDeps Solution: exit $SD_RC" 79
SD=$W/logs/sorrydeps-solution.out
n_s=$(sed -n 's/^AFHANKELIJK sorryAx //p' "$SD"); n_b=$(sed -n 's/^AFHANKELIJK Lean.ofReduceBool //p' "$SD"); n_n=$(sed -n 's/^AFHANKELIJK Lean.ofReduceNat //p' "$SD")
echo "afhankelijk van sorryAx: $n_s, van Lean.ofReduceBool: $n_b, van Lean.ofReduceNat: $n_n; constanten: $(sed -n 's/^constanten in de omgeving: //p' "$SD")"
[[ $n_b == 0 && $n_n == 0 ]] || fail "SorryDeps: declaraties hangen af van ofReduceBool/ofReduceNat (zie DEP-regels)" 79
if [[ $n_s == 0 ]]; then SKIPSET='Lean.ofReduceBool Lean.ofReduceNat sorryAx'; NSKIP=3; echo "nul: sorryAx wordt NIET toegelaten (overgeslagen; gebruik zou een fout geven)"
else
  bad=$(awk '$1=="DEP" && $2=="sorryAx" && ($4!="Challenge" || $5!="thm")' "$SD")
  [[ -z $bad ]] || { echo "$bad"; fail "SorryDeps: declaraties buiten de challenge-stellingen hangen af van sorryAx" 79; }
  fail "SorryDeps: $n_s challenge-stellingen in de importsluiting van Solution; dat hoort niet (Challenge wordt niet geïmporteerd); gestopt om het te melden" 79
fi
for t in "${THMS[@]}"; do grep -qxF "WORTEL $t: afhankelijk van sorryAx in de afsluiting: []" "$SD" || fail "SorryDeps: WORTEL $t" 79; done

stamp "M5b volledige export van de importsluiting van Solution (lean4export zonder --)"
mem; df -h /work | tail -1
export_ full Solution
measure expscan-full 3600000 "$W/logs/expscan-full.txt" "$W/logs/expscan-full.err" python3 -I "$W/expscan.py" "$W/exp/full.ndjson" \
  $(for t in "${THMS[@]}" Statement.OnL2 Statement.ISP Statement.HilbertSpaceForm; do echo --require "$t"; done)
es=$MEAS_RC; mline expscan-full; grep -v '^eerste sleutels' "$W/logs/expscan-full.txt"; cat "$W/logs/expscan-full.err"
FX=$W/logs/expscan-full.txt
exp_bad=$(grep -E '^axioma .*: NIET TOEGESTAAN$' "$FX" | sed -E 's/^axioma (.*): NIET TOEGESTAAN$/\1/' \
  | python3 -I -c 'import ast,sys; print(" ".join(sorted(".".join(map(str, ast.literal_eval(l))) for l in sys.stdin if l.strip())))')
echo "expscan NIET TOEGESTAAN: [$exp_bad]"
[[ $es == 0 || $es == 3 ]] || fail "expscan exit $es" 72
grep -qE '^unieke declaratienamen: [0-9]+; dubbel: 0 ' "$FX" || fail "dubbele namen" 72
grep -qE 'ONTBREEKT' "$FX" && fail "vereiste naam ontbreekt" 72
grep -qE "#94-constructie\): [0-9]+, waarvan axioma's: 0$" "$FX" || fail "#94-constructie bij een axioma" 72
[[ $exp_bad == "Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler sorryAx" ]] || fail "andere niet-standaard axioma's dan de verwachte vier: [$exp_bad]" 78
measure trustcheck 3600000 "$W/logs/trustcheck.txt" "$W/logs/trustcheck.err" python3 -I "$W/trustcheck.py" "$W/exp/full.ndjson"
mline trustcheck; cat "$W/logs/trustcheck.txt" "$W/logs/trustcheck.err"; (( MEAS_RC == 0 )) || fail "Lean.trustCompiler heeft niet het type True" 72
exp_all=$(sed -n 's/^NANODA_VERWACHT //p' "$FX"); exp_n=$(( exp_all - NSKIP ))
echo "export: $exp_all declaraties; constantentabel (SorryDeps): $(sed -n 's/^constanten in de omgeving: //p' "$SD"); nanoda moet $exp_n melden ($NSKIP overgeslagen: $SKIPSET)"
stamp "M5c controle van de configuratie (trustCompiler toegelaten; ofReduce* en sorryAx overgeslagen, geen hard error)"
CFG_MODE=skip; ACCEPT_SKIP=''
run cfg-reject-type "$W/tests/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN; c1=$RUN_OK
run cfg-skip-used "$W/exp/negb.ndjson" 8 600000 NIET-GEACCEPTEERD; c2=$RUN_OK
(( c1 && c2 )) || fail "configuratie wijst een typefout of een gebruikte sorryAx niet af" 78
stamp "M5d nanoda op de volledige export"
oomA=$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null)
ACCEPT_SKIP=$SKIPSET
run full-8threads "$W/exp/full.ndjson" 8 $((3*3600*1000)) GEACCEPTEERD
full_cls=$CLS; full_n=$CLS_N; ACCEPT_SKIP=''; CFG_MODE=''
oomB=$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null); echo "oom_kill: ${oomA:-?} -> ${oomB:-?}"
cat "$W/cfg/full-8threads.json"
hashes_step na-M5
stamp "hashes na afloop (volledig)"
werkmap_check 80
kc_meta_cmp eind
stamp "samenvatting $MODE"; printf '%s\n' "${SUMMARY[@]}"
echo "gericht: $LINK_N declaraties GEACCEPTEERD; volledig: nanoda ${full_n:-—}; export $exp_all - $NSKIP = $exp_n"
case $full_cls in
  GEACCEPTEERD) [[ $full_n == "$exp_n" ]] || fail "GEACCEPTEERD, maar telling $full_n tegen $exp_n" 78
                stamp "KLAAR $MODE: alles zoals verwacht" ;;
  *) fail "volledige run $full_cls: $CLS_WHY" 78 ;;
esac
