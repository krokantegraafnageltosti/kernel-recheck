#!/usr/bin/env bash
# ispA.sh: spoor A, herkeuring van de port uit PR #187775 (commit 8b9adade, bestand sha256 d9b6de7d...)
# in de CHECKER (geen netwerk, geen tokens). Opdracht 2026-12-04. Niets openbaars.
#   ispA.sh proef   omgeving, hashes, tools/check.sh op de port, port ongewijzigd compileren (module IspPort),
#                   rooktest en negatieve controles nanoda
#   ispA.sh main    1 koppelmodule (IspStmt, IspLink) + universums  2 KernelAudit  3 leanchecker --fresh IspLink
#                   4 nanoda gericht + negatieve controle (sorry van het skelet)  6 leesbare formulering (IspEq)
#                   5 nanoda op de volledige importsluiting (laatst, zie verslag)
#   ispA.sh rest    (vierde run) alleen 6 en 5: hashes van de uitvoer van stap 1-4, rooktest sorry-telling,
#                   M6, SorryDeps (constantentabel, zonder initializers), M5 met sorryAx toegelaten
#                   (vijfde run, 2026-12-05: zelfde modus rest, SorryDeps versie 2 (2dd3b3db...), limiet SorryDeps 15 min)
# Functies measure/classify/show_full/mkcfg/run/check_list overgenomen uit kchk4/kchk-full.sh (34cdf1e2...),
# alleen measure uitgebreid met de piek van memory.current van de cgroup (bemonsterd elke 0,1 s).
# Indeling: GEACCEPTEERD | AFGEWEZEN | GEWEIGERD, zoals kchk-full.sh.
# Exitcodes: 0 alles zoals verwacht | 30 hash wijkt af | 35 verkeerde Lean | 36 schijf/werkmap | 41 restprocessen
#   50 check.sh-oordeel wijkt af | 51 port compileert niet | 52 FC-builddir: bestaand bestand gewijzigd
#   60/61 nanoda-binary | 62 invoer gewijzigd | 63 rooktest | 64 negatieve controle
#   70 eigen module compileert niet | 71 export mislukt | 72 export niet schoon | 73 KernelAudit | 74 leanchecker
#   75 gerichte nanoda niet GEACCEPTEERD of telling | 76 negatieve controle stap 4 | 77 stap 6 | 78 stap 5
#   65 rooktest sorry-telling | 79 SorryDeps: andere sorry-afhankelijken dan verwacht, of in de afsluiting
set -uo pipefail
MODE=${1:?modus}

Q=/checkq/files/vpvnp
K=/checkq/files/kchk3
I=/checkq/files/ispA
P=/scratch/kchk-proef
W=/scratch/ispA
ROOT=/work/open-math-agents
FC=$ROOT/.oma/formal-conjectures
TC=$Q/lean-4.33.1-linux
LEAN_COMMIT=819816b2e0a3bf405af45ae5c7af2491d8f5bee6
TC_LIST_SHA=575e6f20a490d31da7ba16723abf3dd7207ca114cf4776173f4c921775d3bbce
DEPS_LIST_SHA=391506efc697cb23662c70f6a0584cd69a7fe61b8f3a63309d72f2ddb8f3adbf
K_LIST_SHA=b5361875cfcf2880140bf418f6fc902f69f57b5eddba696659b7df101749bb4a
I_LIST_SHA=00576933e86189e7435c79e956d08609669c712cbcbb63d913e237d8ad1c6cb3
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
L4E_SHA=805ab4cc6a88dcef109644d201c3142261f524aecaf58b04913a9f029e21e9b5
BRIDGE_SHA=ff9767ce20f1472d15d3c0951b293ebf3a6f851b1211d705885ca0bd16594563
NEG_SHA=d76f8ac62856da6d7aa27a020f26855e689273dd78579e6538512fe3153b5da3
KA_SHA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
TRUST_SHA=7d0261f3ee1fe9a760a76c53f1f656d7f9a840fdc6d0cb0cd2d78da73f52c27d
IspPort_OLEAN_SHA=04b122c1d09b6aceaa2e8b559d7e24254327f03a28b18f12190dc179575443b8
IspStmt_OLEAN_SHA=7b37bdc4e6b32a847394ecd46136f246a56d37027b96542a7d6245ca5570e763
IspLink_OLEAN_SHA=8d9ad77ccf62ee4d7a16765d651960b9a58dc9081f28c8b78af424b6a747fbb7
NegIsp_OLEAN_SHA=cf0ccbd7d484477c159057ed8bc5543b6ecf65cf146d4afff4670b917b647522
LINK_EXP_SHA=9581beec1ae66ed75bc350a5a115f2f8485836b5f8fb58452c0a3e8acb0d2a03
NEGISP_EXP_SHA=1edd7f6d9918d55ab40c145659de1846ee914125d4f25d148a0e2241b78885aa
FC_REF_SHA=a66e54947d9fd0cb914b4773e1d054045a140228f3b9e86953ab9cbc918989c2
SKEL_MOD=FormalConjectures.Wikipedia.InvariantSubspaceProblem
SKEL_EXPECT='InvariantSubspaceProblem.Invariant_subspace_problem InvariantSubspaceProblem.Invariant_subspace_problem_l1 InvariantSubspaceProblem.Invariant_subspace_problem_normal_operator'
PORT_SHA=d9b6de7d5553f21a667ee065ef1d0ac02ad6f4690c1f6661fc5801bff6287e3c
ISP_SRC_SHA=d0bd49d69338850165bdc0173f12c702488a7680271148bf8f23d2702c6a2460
FC_COMMIT=9097e2f90e66d2f6244209cb1c07f7120d17ec53
MATHLIB_COMMIT=0df444a360eaa60ab8c11dca51a86af692955474
PROOF_ID=InvariantSubspaceProblem.Invariant_subspace_problem
BRIDGE_DECLS=24384
MIN_FREE_GB=20
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'
ACCEPT_SKIP=''

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
MEMMAX=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done
          printf 'oom_kill=%s\n' "$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?)"; }
trap 'rc=$?; stamp "einde $MODE (exit $rc)"; mem; df -h /scratch | tail -1; du -sh "$W" 2>/dev/null' EXIT
LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
declare -a SUMMARY
pct() { [[ $MEMMAX =~ ^[0-9]+$ ]] && echo "$(( $1 * 1024 * 100 / MEMMAX ))%" || echo "?%"; }

# measure <label> <limiet ms> <stdout> <stderr> <opdracht…>; zet MEAS_RC MEAS_MS MEAS_KB MEAS_CGKB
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
check_list() {  # <map met lijst> <lijst> <verwachte sha256> <map met bestanden> <foutcode>
  local got; got=$(sha256sum < "$1/$2" | cut -c1-64)
  [[ $got == "$3" ]] || fail "hashlijst $2 gewijzigd ($got)" "$5"
  (cd "$4" && sha256sum --quiet --strict -c "$1/$2") || fail "bestanden onder $4 wijken af van $2" "$5"
  echo "ok: $(wc -l < "$1/$2") bestanden onder $4 kloppen met $2"
}
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }

fc_snapshot() {  # <uitvoer>: sha256 van alle bestanden in de FC-builddir en van alle .lean-bronnen van FC
  (cd "$FC" && { find .lake/build -type f -print0; find . -path ./.lake -prune -o -name '*.lean' -type f -print0; } \
     | sort -z | xargs -0 sha256sum) > "$1"
  echo "FC-snapshot: $(wc -l < "$1") bestanden, lijst-sha256 $(sha "$1")"
}
fc_compare() {   # <voor> <na>: bestaande bestanden moeten gelijk zijn; nieuwe worden genoemd
  local -x LC_ALL=C
  local changed new
  changed=$(join -j 2 <(awk '{print $1, $2}' "$1" | sort -k2) <(awk '{print $1, $2}' "$2" | sort -k2) | awk '$2 != $3 {print $1}')
  new=$(comm -13 <(awk '{print $2}' "$1" | sort) <(awk '{print $2}' "$2" | sort))
  local gone; gone=$(comm -23 <(awk '{print $2}' "$1" | sort) <(awk '{print $2}' "$2" | sort))
  echo "FC-vergelijking: gewijzigd $(grep -c . <<<"$changed"), verdwenen $(grep -c . <<<"$gone"), nieuw $(grep -c . <<<"$new")"
  [[ -n $new ]] && sed 's/^/    nieuw: /' <<<"$new" | head -40
  [[ -z $changed && -z $gone ]] || { sed 's/^/    GEWIJZIGD: /' <<<"$changed" | head -40; sed 's/^/    VERDWENEN: /' <<<"$gone" | head -40; fail "bestaand bestand in FC gewijzigd of verdwenen" 52; }
}

hashes() {       # <voor|na> [kort]: alle vaste hashes
  stamp "hashes ($1)"
  check_list "$Q" toolchain.sha256 "$TC_LIST_SHA" "$TC" 30
  local lv; lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"
  grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 35
  if [[ ${2:-} != kort ]]; then
    local s; s=$(date +%s); check_list "$Q" deps.sha256 "$DEPS_LIST_SHA" "$FC/.lake/packages" 30; echo "pakketten in $(( $(date +%s) - s )) s"
  fi
  check_list "$K" kchk3.sha256 "$K_LIST_SHA" "$K" 30
  check_list "$I" SUMS "$I_LIST_SHA" "$I" 30
  need_sha "$I/IspPort.lean" "$PORT_SHA" 30
  need_sha "$FC/FormalConjectures/Wikipedia/InvariantSubspaceProblem.lean" "$ISP_SRC_SHA" 30
  need_sha "$Q/own/KernelAudit.lean" "$KA_SHA" 30
  need_sha /checkq/files/kchk4/trustcheck.py "$TRUST_SHA" 30
  need_sha "$NB" "$BIN_SHA" 60
  need_sha "$L4E" "$L4E_SHA" 62
  need_sha "$P/exp/bridge.ndjson" "$BRIDGE_SHA" 62
  need_sha "$P/exp/neg.ndjson" "$NEG_SHA" 62
  echo "FC .git/HEAD: $(cat "$FC/.git/HEAD" 2>/dev/null)"; [[ $(cat "$FC/.git/HEAD" 2>/dev/null) == "$FC_COMMIT" ]] || fail "FC staat niet op $FC_COMMIT" 30
  echo "mathlib .git/HEAD: $(cat "$FC/.lake/packages/mathlib/.git/HEAD" 2>/dev/null)"
  [[ $(cat "$FC/.lake/packages/mathlib/.git/HEAD" 2>/dev/null) == "$MATHLIB_COMMIT" ]] || fail "Mathlib staat niet op $MATHLIB_COMMIT" 30
  if [[ -f $W/state/IspPort.olean.sha ]]; then
    need_sha "$W/olean/IspPort.olean" "$(cat "$W/state/IspPort.olean.sha")" 62
    need_sha "$W/src/IspPort.lean" "$PORT_SHA" 62
  fi
  if [[ -f $W/state/own-oleans.sha256 ]]; then
    (cd "$W/olean" && sha256sum --quiet --strict -c "$W/state/own-oleans.sha256") || fail "eigen .olean gewijzigd" 62
    echo "ok: eigen .olean-bestanden ($(wc -l < "$W/state/own-oleans.sha256")) ongewijzigd"
  fi
  local snap=$W/state/fc-$1-$(date +%s).sha256; fc_snapshot "$snap"
  if [[ -f $W/state/fc-ref.sha256 ]]; then fc_compare "$W/state/fc-ref.sha256" "$snap"; fi
}

compile_own() {  # <module> <bron> [-o]: eigen module compileren naar $W/olean
  local m=$1 src=$2 o=${3:-}
  local args=(-DautoImplicit=false -R "$W/own")
  [[ $o == -o ]] && args+=(-o "$W/olean/$m.olean" -i "$W/olean/$m.ilean")
  measure "lean-$m" 3600000 "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" \
    "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" "${args[@]}" "$src"
  mline "lean-$m"
  cat "$W/logs/lean-$m.out" "$W/logs/lean-$m.err" | head -80
}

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

# ---- 0. omgeving ------------------------------------------------------------------------------
stamp "0 omgeving ($MODE)"
id; uname -srm; echo "cpu: $(nproc)"; mem
echo "glibc: $(ldd --version 2>&1 | head -1)"; python3 --version
df -h /scratch /checkq
free_gb=$(df -P -BG /scratch | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
(( free_gb >= MIN_FREE_GB )) || fail "$free_gb GB vrij op /scratch, minstens $MIN_FREE_GB" 36
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda|[l]ake ' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean-, lake- of nanoda-processen" 41; }
L4E=$P/lean4export/.lake/build/bin/lean4export
if [[ $MODE == proef ]]; then
  rm -rf "$W"; mkdir -p "$W"/{home,tmp,cfg,out,logs,src,own,olean,exp,bin,state} || fail "kan $W niet aanmaken" 36
else
  [[ -d $W/state && -f $W/state/IspPort.olean.sha ]] || fail "proef niet gedaan ($W/state ontbreekt)" 36
fi
nb_src=""
while IFS= read -r -d '' c; do [[ $(sha "$c") == "$BIN_SHA" ]] && { nb_src=$c; break; }; done \
  < <(find /scratch -maxdepth 3 -type f -name 'nanoda_bin*' ! -path "$W/*" -print0 2>/dev/null)
[[ -n $nb_src ]] || fail "geen nanoda_bin* met sha256 $BIN_SHA onder /scratch" 60
NB=$W/bin/nanoda_bin; cp "$nb_src" "$NB"; chmod 755 "$NB"; echo "nanoda-bron: $nb_src"
hv=$("$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "--help: '$hv'" 61; echo "nanoda --help: $hv"
ldd "$NB" 2>&1 | grep -q 'not found' && fail "bibliotheek ontbreekt" 61
LP=$W/olean:$FC/.lake/build/lib/lean; for p in "$FC"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
echo "Lean-toolchain FC: $(cat "$FC/lean-toolchain")"
python3 -I -c "import json;m=json.load(open('$FC/lake-manifest.json'));[print('manifest',p['name'],p.get('rev')) for p in m['packages']]"
echo "lean in PATH (gebruikt door tools/check.sh): $(command -v lean) -> $(readlink -f "$(command -v lean)")"
lean --version; sha256sum "$(readlink -f "$(command -v lean)")"
echo "eigen toolchain: $TC/bin/lean $(sha "$TC/bin/lean"); leanchecker $(sha "$TC/bin/leanchecker")"

if [[ $MODE == proef ]]; then
  hashes voor
  cp "$I"/*.lean "$W/own/"; cp "$I/IspPort.lean" "$W/src/IspPort.lean"; cp "$K/expscan.py" "$W/"; cp -r "$K/tests" "$W/tests"
  cp "$W/state"/fc-voor-*.sha256 "$W/state/fc-start.sha256"

  # ---- P1 tools/check.sh op de port, ongewijzigd --------------------------------------------
  stamp "P1 tools/check.sh op proofs/$PROOF_ID.lean (ongewijzigd, sha256 $PORT_SHA)"
  cp "$I/IspPort.lean" "$ROOT/proofs/$PROOF_ID.lean" || fail "kan port niet in proofs/ zetten" 36
  need_sha "$ROOT/proofs/$PROOF_ID.lean" "$PORT_SHA" 30
  cd "$ROOT" || exit 36
  measure check-sh 2400000 "$W/logs/check-sh.out" "$W/logs/check-sh.err" \
    tools/check.sh "proofs/$PROOF_ID.lean" /checkq/out/ispA-proef.verdict.json
  mline check-sh
  cd "$W" || exit 36
  echo "--- stdout/stderr check.sh"; head -40 "$W/logs/check-sh.out"; head -40 "$W/logs/check-sh.err"
  echo "--- oordeel (verdict, zonder log):"
  python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print({k:v for k,v in d.items() if k!="log"}); print("--- log (staart):"); print(d.get("log","")[-3000:])' /checkq/out/ispA-proef.verdict.json
  verdict=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["verdict"])' /checkq/out/ispA-proef.verdict.json 2>/dev/null)
  rm -f "$ROOT/proofs/$PROOF_ID.lean"
  [[ $verdict == accepted && $MEAS_RC == 0 ]] || fail "check.sh: oordeel '$verdict', exit $MEAS_RC (verwacht accepted, 0)" 50
  echo "check.sh: accepted, exit 0"
  ls -la "$FC/.lake/build/lib/lean/FormalConjectures/Wikipedia/InvariantSubspaceProblem".* 2>&1
  snap=$W/state/fc-na-check.sha256; fc_snapshot "$snap"; fc_compare "$W/state/fc-start.sha256" "$snap"
  cp "$snap" "$W/state/fc-ref.sha256"     # referentie voor alle latere vergelijkingen

  # ---- P2 port ongewijzigd compileren tot module IspPort ---------------------------------------
  stamp "P2 port ongewijzigd compileren tot module IspPort (lean -o, Lean-standaardopties zoals check.sh voor bewijzen)"
  need_sha "$W/src/IspPort.lean" "$PORT_SHA" 30
  measure lean-IspPort 3600000 "$W/logs/lean-IspPort.out" "$W/logs/lean-IspPort.err" \
    "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" -R "$W/src" -o "$W/olean/IspPort.olean" -i "$W/olean/IspPort.ilean" "$W/src/IspPort.lean"
  mline lean-IspPort
  cat "$W/logs/lean-IspPort.out" "$W/logs/lean-IspPort.err" | head -60
  (( MEAS_RC == 0 )) || fail "port compileert niet" 51
  grep -qE "error|$SORRY_RE" "$W/logs/lean-IspPort.out" "$W/logs/lean-IspPort.err" && fail "port: error of sorry in de uitvoer" 51
  sha "$W/olean/IspPort.olean" > "$W/state/IspPort.olean.sha"; echo "IspPort.olean $(cat "$W/state/IspPort.olean.sha")"
  ls -la "$W/olean"

  # ---- P3 rooktest en negatieve controles nanoda -------------------------------------------------
  stamp "P3 rooktest nanoda"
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
  echo "smoke-memory           VERVALLEN: /sys/fs/cgroup alleen-lezen (zie kchk-hoofdstap); geheugen op = SIGKILL -> GEWEIGERD, pad getest met smoke-signal"
  run info-spoof94       "$T/info-spoof94.ndjson"     1 60000 INFO
  python3 -I "$W/expscan.py" "$T/info-spoof94.ndjson" > /dev/null; e=$?
  (( e == 3 )) && echo "    expscan op spoof94: exit 3, zoals verwacht" || { echo "    LET OP: expscan exit $e, verwacht 3"; bad=1; }
  ACCEPT_SKIP=sorryAx
  run smoke-skip-unused  "$T/neg-axiom.ndjson"        1 60000 GEACCEPTEERD;  (( RUN_OK )) || bad=1
  [[ $CLS_N == 0 ]] || { echo "    LET OP: verwacht N=0, kreeg '$CLS_N'"; bad=1; }
  ACCEPT_SKIP=''
  run smoke-skip-used    "$P/exp/neg.ndjson"          1 60000 NIET-GEACCEPTEERD; (( RUN_OK )) || bad=1
  run smoke-bridge       "$P/exp/bridge.ndjson"       8 600000 GEACCEPTEERD; (( RUN_OK )) || bad=1
  python3 -I "$W/expscan.py" "$P/exp/bridge.ndjson" --require LtsBridge.bridge > "$W/logs/expscan-bridge.txt"; e=$?
  exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-bridge.txt")
  echo "    telling: nanoda $CLS_N, expscan $exp_n, proef $BRIDGE_DECLS; expscan exit $e"
  [[ $e == 0 && $CLS_N == "$exp_n" && $exp_n == "$BRIDGE_DECLS" ]] || { echo "    LET OP: telling klopt niet"; bad=1; }
  (( bad )) && fail "rooktest wijkt af" 63
  stamp "P3b negatieve controles nanoda"
  nbad=0
  run neg-projfromprop   "$T/ProjFromProp.ndjson"     1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
  run neg-sorry-export   "$P/exp/neg.ndjson"          1 60000 AFGEWEZEN; (( RUN_OK )) || nbad=1
  grep -q 'unpermitted axiom "sorryAx"' "$W/out/neg-sorry-export.err" && echo "    neg_sorry: afgewezen wegens sorryAx" || nbad=1
  (( nbad )) && fail "negatieve controle wijkt af" 64
  hashes na
  stamp "samenvatting proef"; printf '%s\n' "${SUMMARY[@]}"
  stamp "KLAAR proef: alles zoals verwacht"
  exit 0
fi

[[ $MODE == main || $MODE == rest ]] || fail "onbekende modus $MODE" 2
hashes voor
cp "$I"/*.lean "$W/own/"; rm -f "$W/own/IspPort.lean"; cp "$K/expscan.py" "$W/"
cd "$W/own" || exit 36
for f in IspStmt IspLink NegIsp LtsIsp IspEq NegDim NegFix IspUniv; do echo "$(sha "$f.lean")  $f.lean"; done
REQ=(IspLink.check IspLink.direct OMA.disproof IspStmt.Statement InvariantSubspaceProblem.ClosedInvariantSubspace)

if [[ $MODE == rest ]]; then
  # ---- R0 uitvoer van stap 1-4 waarop 6 en 5 voortbouwen (vaste hashes uit ispA-main3.log) ------------
  stamp "R0 hashes van de uitvoer van stap 1-4 (vast in dit script, uit ispA-main3.log)"
  for m in IspPort IspStmt IspLink NegIsp; do v=${m}_OLEAN_SHA; need_sha "$W/olean/$m.olean" "${!v}" 62; done
  need_sha "$W/exp/link.ndjson" "$LINK_EXP_SHA" 62
  need_sha "$W/exp/negisp.ndjson" "$NEGISP_EXP_SHA" 62
  need_sha "$W/state/fc-ref.sha256" "$FC_REF_SHA" 62
  for f in SorryDeps RookSorry0 RookSorry1; do echo "$(sha "$f.lean")  $f.lean"; done

  # ---- R1 rooktest van de sorry-telling --------------------------------------------------------------
  stamp "R1 rooktest sorry-telling: RookSorry1 (precies één sorry) en RookSorry0 (geen), plus de oude schrijfwijze"
  rbad=0
  compile_own RookSorry1 RookSorry1.lean; r1=$MEAS_RC
  count_msgs "$W/logs/lean-RookSorry1.out" "$W/logs/lean-RookSorry1.err"
  echo "RookSorry1: exit $r1, errors $NE, sorry $NS, waarschuwingen $NW, stijl $NL (verwacht 0, 0, 1, 1, 0)"
  [[ $r1 == 0 && $NE == 0 && $NS == 1 && $NW == 1 && $NL == 0 ]] || rbad=1
  compile_own RookSorry0 RookSorry0.lean; r0=$MEAS_RC
  count_msgs "$W/logs/lean-RookSorry0.out" "$W/logs/lean-RookSorry0.err"
  echo "RookSorry0: exit $r0, errors $NE, sorry $NS, waarschuwingen $NW, stijl $NL (verwacht 0, 0, 0, 0, 0)"
  [[ $r0 == 0 && $NE == 0 && $NS == 0 && $NW == 0 && $NL == 0 ]] || rbad=1
  ( msgs_ok RookSorry1 ) > "$W/tmp/r1-strikt.txt"; e1=$?; cat "$W/tmp/r1-strikt.txt"
  echo "msgs_ok RookSorry1 zonder toestemming: exit $e1 (verwacht 70)"; [[ $e1 == 70 ]] || rbad=1
  ( msgs_ok RookSorry1 sorry-toegestaan ); e2=$?; echo "msgs_ok RookSorry1 sorry-toegestaan: exit $e2 (verwacht 0)"; [[ $e2 == 0 ]] || rbad=1
  ( msgs_ok RookSorry0 ); e3=$?; echo "msgs_ok RookSorry0: exit $e3 (verwacht 0)"; [[ $e3 == 0 ]] || rbad=1
  printf "X.lean:1:8: warning: declaration uses 'sorry'\n" > "$W/tmp/oud.txt"; count_msgs "$W/tmp/oud.txt"
  echo "oude schrijfwijze 'sorry': sorry $NS (verwacht 1)"; [[ $NS == 1 ]] || rbad=1
  (( rbad )) && fail "rooktest sorry-telling wijkt af" 65
  echo "rooktest sorry-telling: zoals verwacht"
fi

if [[ $MODE == main ]]; then

# ---- M1 koppelmodule -------------------------------------------------------------------------------
stamp "M1 koppelmodule: IspStmt (echt FC-bestand), IspLink (port), NegIsp; universums"
for m in IspStmt IspLink NegIsp; do
  compile_own "$m" "$m.lean" -o
  (( MEAS_RC == 0 )) || fail "$m compileert niet" 70
  msgs_ok "$m"
done
compile_own IspUniv IspUniv.lean
(( MEAS_RC == 0 )) || fail "IspUniv compileert niet" 70
msgs_ok IspUniv
(cd "$W/olean" && sha256sum IspStmt.olean IspLink.olean NegIsp.olean) | tee "$W/state/own-oleans.sha256"
for t in IspLink.check IspLink.direct OMA.disproof; do ax_ok "$t" "$W/logs/lean-IspUniv.out" 70; done
hashes "na-M1" kort

# ---- M2 KernelAudit ----------------------------------------------------------------------------------
stamp "M2 KernelAudit (loadExts := false): OMA.disproof : IspStmt.Statement, niet-vertrouwd: IspPort"
cp "$Q/own/KernelAudit.lean" "$W/own/KernelAudit.lean"; need_sha "$W/own/KernelAudit.lean" "$KA_SHA" 30
measure kernelaudit 3600000 "$W/logs/kernelaudit.out" "$W/logs/kernelaudit.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" --run KernelAudit.lean IspStmt IspPort IspStmt.Statement OMA.disproof IspPort \
  --groups Port=IspPort Koppeling=IspStmt FC-ISP=FormalConjectures FC-util=FormalConjecturesUtil,FormalConjecturesForMathlib \
           Mathlib=Mathlib Batteries=Batteries Lean-kern=Init,Std,Lean \
  --has InvariantSubspaceProblem.Invariant_subspace_problem InvariantSubspaceProblem.ClosedInvariantSubspace sorryAx \
        Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler
ka=$MEAS_RC; mline kernelaudit
cat "$W/logs/kernelaudit.out" "$W/logs/kernelaudit.err"
(( ka == 0 )) && grep -q '^KERNELAUDIT: OK$' "$W/logs/kernelaudit.out" || fail "KernelAudit keurt af of meldt geen OK" 73
grep -q "^AXIOMA'S (eigen berekening): #\[Classical.choice, Quot.sound, propext\]$" "$W/logs/kernelaudit.out" \
  || grep -qE "^AXIOMA'S \(eigen berekening\): #\[(propext|Classical.choice|Quot.sound)?(, (propext|Classical.choice|Quot.sound))*\]$" "$W/logs/kernelaudit.out" \
  || fail "KernelAudit: axiomalijst onverwacht" 73
grep -q '^unsafe/partial in afhankelijkheden: \[\]$' "$W/logs/kernelaudit.out" || fail "KernelAudit: unsafe/partial" 73
grep -q '^NIET IN AFSLUITING: sorryAx' "$W/logs/kernelaudit.out" || fail "KernelAudit: sorryAx in afsluiting" 73
hashes "na-M2" kort

# ---- M3 leanchecker --fresh ----------------------------------------------------------------------------
stamp "M3 leanchecker --fresh IspLink (één kern, limiet 3 u)"
measure leanchecker $((3*3600*1000)) "$W/logs/leanchecker.out" "$W/logs/leanchecker.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/leanchecker" --fresh IspLink
lc=$MEAS_RC; mline leanchecker
show_full "$W/logs/leanchecker.out" stdout; show_full "$W/logs/leanchecker.err" stderr
(( lc == 0 )) || fail "leanchecker: exit $lc" 74
hashes "na-M3" kort

# ---- M4 nanoda gericht -------------------------------------------------------------------------------
stamp "M4 gerichte export van IspLink.check en IspLink.direct, expscan, nanoda (alleen de drie axioma's, hard error)"
measure export-link 3600000 "$W/exp/link.ndjson" "$W/logs/export-link.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$L4E" IspLink -- IspLink.check IspLink.direct
mline export-link; head -20 "$W/logs/export-link.err"
(( MEAS_RC == 0 )) || fail "gerichte export mislukt" 71
ls -la "$W/exp/link.ndjson"; sha256sum "$W/exp/link.ndjson"; echo "regels: $(wc -l < "$W/exp/link.ndjson")"; head -1 "$W/exp/link.ndjson" | head -c 300; echo
measure expscan-link 3600000 "$W/logs/expscan-link.txt" "$W/logs/expscan-link.err" python3 -I "$W/expscan.py" "$W/exp/link.ndjson" \
  $(for t in "${REQ[@]}"; do echo --require "$t"; done) --link IspLink.check=IspStmt.Statement=OMA.disproof --namespace IspLink=2
es=$MEAS_RC; mline expscan-link
grep -vE '^eerste sleutels' "$W/logs/expscan-link.txt"; cat "$W/logs/expscan-link.err"
(( es == 0 )) || fail "gerichte export niet schoon (expscan exit $es)" 72
grep -q "^vereist InvariantSubspaceProblem.Invariant_subspace_problem" "$W/logs/expscan-link.txt" || true
sorry_names=$(grep -c '"str":"sorryAx"' "$W/exp/link.ndjson")
skel=$(python3 -I -c '
import json,sys
names={0:()}; hit=0
for line in open(sys.argv[1],encoding="utf-8"):
    if line.startswith("{\"in\":"):
        o=json.loads(line)
        names[o["in"]]=names[o["str"]["pre"]]+(o["str"]["str"],) if "str" in o else names[o["num"]["pre"]]+(int(o["num"]["i"]),)
print(sum(1 for n in names.values() if n==("InvariantSubspaceProblem","Invariant_subspace_problem")))' "$W/exp/link.ndjson")
echo "naam sorryAx in de export: $sorry_names keer; naam InvariantSubspaceProblem.Invariant_subspace_problem: $skel keer"
(( sorry_names == 0 )) || fail "sorryAx staat in de gerichte export" 72
exp_n=$(sed -n 's/^NANODA_VERWACHT //p' "$W/logs/expscan-link.txt")
run link-8threads "$W/exp/link.ndjson" 8 $((3600*1000)) GEACCEPTEERD
link_cls=$CLS; link_n=$CLS_N
show_full "$W/out/link-8threads.out" stdout; cat "$W/cfg/link-8threads.json"
echo "telling: nanoda ${link_n:-—}, export $exp_n"
[[ $link_cls == GEACCEPTEERD && $link_n == "$exp_n" ]] || fail "gerichte nanoda: $link_cls, N=$link_n, export $exp_n" 75
stamp "M4b negatieve controle: NegIsp.neg (sorry van het skelet in de afsluiting)"
measure export-neg 3600000 "$W/exp/negisp.ndjson" "$W/logs/export-neg.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$L4E" NegIsp -- NegIsp.neg
mline export-neg; (( MEAS_RC == 0 )) || fail "export NegIsp mislukt" 71
sha256sum "$W/exp/negisp.ndjson"; echo "naam sorryAx in de export: $(grep -c '"str":"sorryAx"' "$W/exp/negisp.ndjson") keer"
python3 -I "$W/expscan.py" "$W/exp/negisp.ndjson" | grep -E '^axioma|^NANODA|^UITSLAG'; e=${PIPESTATUS[0]}
echo "expscan exit $e (verwacht 3)"
run neg-skelet-sorry "$W/exp/negisp.ndjson" 8 600000 AFGEWEZEN
grep -q 'unpermitted axiom "sorryAx"' "$W/out/neg-skelet-sorry.err" && (( RUN_OK && e == 3 )) || fail "negatieve controle stap 4 wijkt af" 76
echo "NegIsp.neg: AFGEWEZEN wegens sorryAx, zoals verwacht"
hashes "na-M4" kort
fi   # einde main-alleen (M1-M4)

# ---- M6 leesbare formulering (vóór stap 5 uitgevoerd) -------------------------------------------------
stamp "M6 leesbare formulering: LtsIsp (alleen Mathlib) <-> echte bordstelling"
imps=$(grep -E '^[[:space:]]*import[[:space:]]' LtsIsp.lean | awk '{print $2}' | sort -u | tr '\n' ' ')
echo "imports LtsIsp.lean: $imps"; [[ $imps == "Mathlib " ]] || fail "LtsIsp importeert meer dan Mathlib" 77
echo "--- tekstvergelijking: regels 31-51 van het echte bestand tegen LtsIsp (variable … sorry)"
sed -n 31,51p "$FC/FormalConjectures/Wikipedia/InvariantSubspaceProblem.lean" > "$W/tmp/real-31-51.txt"
sed -n '/^variable/,/^  sorry$/p' LtsIsp.lean > "$W/tmp/copy.txt"
diff "$W/tmp/copy.txt" "$W/tmp/real-31-51.txt" > "$W/tmp/diff.txt"; echo "diff exit $?"; cat "$W/tmp/diff.txt"
[[ $(cat "$W/tmp/diff.txt") == $'16a17\n> @[category research open, AMS 47]' ]] || fail "tekstverschil anders dan alleen de attribuutregel" 77
compile_own LtsIsp LtsIsp.lean -o
(( MEAS_RC == 0 )) || fail "LtsIsp compileert niet" 77
msgs_ok LtsIsp sorry-toegestaan
count_msgs "$W/logs/lean-LtsIsp.out" "$W/logs/lean-LtsIsp.err"; [[ $NS == 1 ]] || fail "LtsIsp: verwacht precies één sorry (die van het skelet)" 77
compile_own IspEq IspEq.lean
(( MEAS_RC == 0 )) || fail "IspEq compileert niet" 77
ax_ok IspEq.eq_main "$W/logs/lean-IspEq.out" 77
msgs_ok IspEq
(cd "$W/olean" && sha256sum IspStmt.olean IspLink.olean NegIsp.olean LtsIsp.olean) > "$W/state/own-oleans.sha256"
for neg in NegDim NegFix; do
  echo "--- negatieve controle $neg: $(diff LtsIsp.lean $neg.lean | grep '^>' )"
  mkdir -p "$W/neg-$neg/own" "$W/neg-$neg/olean"; cp $neg.lean "$W/neg-$neg/own/LtsIsp.lean"; cp IspEq.lean "$W/neg-$neg/own/"
  measure "lean-$neg-LtsIsp" 3600000 "$W/logs/$neg-LtsIsp.out" "$W/logs/$neg-LtsIsp.err" \
    "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" -DautoImplicit=false -R "$W/neg-$neg/own" \
    -o "$W/neg-$neg/olean/LtsIsp.olean" "$W/neg-$neg/own/LtsIsp.lean"
  mline "lean-$neg-LtsIsp"; (( MEAS_RC == 0 )) || fail "$neg (als LtsIsp) compileert zelf niet" 77
  measure "lean-$neg-IspEq" 3600000 "$W/logs/$neg-IspEq.out" "$W/logs/$neg-IspEq.err" \
    "${LEANENV[@]}" LEAN_PATH="$W/neg-$neg/olean:$LP" "$TC/bin/lean" -DautoImplicit=false -R "$W/neg-$neg/own" "$W/neg-$neg/own/IspEq.lean"
  mline "lean-$neg-IspEq"; cat "$W/logs/$neg-IspEq.out" "$W/logs/$neg-IspEq.err" | head -60
  (( MEAS_RC == 1 )) && grep -qE 'IspEq.lean:[0-9]+:[0-9]+: error' "$W/logs/$neg-IspEq.out" || fail "$neg: IspEq faalt niet zoals verwacht (exit $MEAS_RC)" 77
  echo "$neg: IspEq faalt, zoals verwacht"
done
hashes "na-M6" kort

# ---- M5 volledige importsluiting ------------------------------------------------------------------------
stamp "M5a SorryDeps: welke constanten hangen af van sorryAx (constantentabel, zonder initializers)?"
measure sorrydeps 900000 "$W/logs/sorrydeps.out" "$W/logs/sorrydeps.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" --run SorryDeps.lean IspLink \
  --axioms sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler --roots OMA.disproof IspLink.check IspLink.direct
sd=$MEAS_RC; mline sorrydeps
SD=$W/logs/sorrydeps.out; cat "$SD" "$W/logs/sorrydeps.err" | head -200
(( sd == 0 )) || fail "SorryDeps: exit $sd" 79
got=$(awk '$1=="DEP" && $2=="sorryAx" {print $3}' "$SD" | LC_ALL=C sort | tr '\n' ' '); got=${got% }
echo "afhankelijk van sorryAx: [$got]"; echo "verwacht:                [$SKEL_EXPECT]"
[[ $got == "$SKEL_EXPECT" ]] || fail "SorryDeps: andere of meer declaraties hangen af van sorryAx" 79
grep -q '^AFHANKELIJK sorryAx 3$' "$SD" || fail "SorryDeps: telling sorryAx niet 3" 79
badmod=$(awk -v m="$SKEL_MOD" '$1=="DEP" && $2=="sorryAx" && ($4!=m || $5!="thm")' "$SD")
[[ -z $badmod ]] || { echo "$badmod"; fail "SorryDeps: module of soort wijkt af" 79; }
for r in OMA.disproof IspLink.check IspLink.direct; do
  grep -qxF "WORTEL $r: afhankelijk van sorryAx in de afsluiting: []" "$SD" || fail "SorryDeps: sorryAx-afhankelijke in de afsluiting van $r" 79
done
for a in Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler; do echo "gebruikers van $a: $(grep "^AFHANKELIJK $a " "$SD" | awk '{print $3}')"; done
echo "SorryDeps: zoals verwacht (precies de drie skeletstellingen, geen in de afsluiting van OMA.disproof)"

stamp "M5 volledige export van de importsluiting van IspLink (lean4export zonder --)"
mem
measure export-full $((6*3600*1000)) "$W/exp/full.ndjson" "$W/logs/export-full.err" \
  "${LEANENV[@]}" LEAN_PATH="$LP" "$L4E" IspLink
mline export-full; head -20 "$W/logs/export-full.err"
(( MEAS_RC == 0 )) || fail "volledige export mislukt" 71
ls -la "$W/exp/full.ndjson"; sha256sum "$W/exp/full.ndjson"; echo "regels: $(wc -l < "$W/exp/full.ndjson")"
measure expscan-full 3600000 "$W/logs/expscan-full.txt" "$W/logs/expscan-full.err" python3 -I "$W/expscan.py" "$W/exp/full.ndjson" \
  $(for t in "${REQ[@]}" $SKEL_EXPECT; do echo --require "$t"; done) --link IspLink.check=IspStmt.Statement=OMA.disproof --namespace IspLink=2
es=$MEAS_RC; mline expscan-full
grep -vE '^eerste sleutels' "$W/logs/expscan-full.txt"; cat "$W/logs/expscan-full.err"
F=$W/logs/expscan-full.txt
exp_bad=$(grep -E '^axioma .*: NIET TOEGESTAAN$' "$F" | sed -E 's/^axioma (.*): NIET TOEGESTAAN$/\1/' \
  | python3 -I -c 'import ast,sys; print(" ".join(sorted(".".join(map(str, ast.literal_eval(l))) for l in sys.stdin if l.strip())))')
echo "expscan NIET TOEGESTAAN: [$exp_bad]"
[[ $es == 0 || $es == 3 ]] || fail "expscan exit $es" 72
grep -qE '^unieke declaratienamen: [0-9]+; dubbel: 0 ' "$F" || fail "dubbele namen" 72
grep -qE 'ONTBREEKT|KLOPT NIET|GEEN thm' "$F" && fail "vereiste naam of link" 72
grep -qE "#94-constructie\): [0-9]+, waarvan axioma's: 0$" "$F" || fail "#94-constructie bij een axioma" 72
[[ $exp_bad == "Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler sorryAx" ]] || fail "andere niet-standaard axioma's dan de verwachte vier: [$exp_bad]" 78
measure trustcheck 3600000 "$W/logs/trustcheck.txt" "$W/logs/trustcheck.err" python3 -I /checkq/files/kchk4/trustcheck.py "$W/exp/full.ndjson"
cat "$W/logs/trustcheck.txt" "$W/logs/trustcheck.err"; (( MEAS_RC == 0 )) || fail "Lean.trustCompiler heeft niet het type True" 72
for t in $SKEL_EXPECT; do grep -qxF "vereist $t: thm" "$F" || fail "$t niet als thm in de export" 79; done
exp_all=$(sed -n 's/^NANODA_VERWACHT //p' "$F"); exp_n=$(( exp_all - 2 ))
echo "export: $exp_all declaraties; constantentabel (SorryDeps): $(sed -n 's/^constanten in de omgeving: //p' "$SD"); nanoda moet $exp_n melden (2 overgeslagen)"
stamp "M5b controle van de nieuwe configuratie (sorryAx en trustCompiler toegelaten, ofReduce* overgeslagen)"
CFG_MODE=skipsorry; ACCEPT_SKIP='Lean.ofReduceBool Lean.ofReduceNat'
run cfg-reject-type "$K/tests/neg-typemismatch.ndjson" 1 60000 AFGEWEZEN; cfg_ok=$RUN_OK
run cfg-info-negisp "$W/exp/negisp.ndjson" 8 600000 INFO
(( cfg_ok )) || fail "nieuwe configuratie wijst een typefout niet af" 78
stamp "M5c nanoda op de volledige export"
oomA=$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null)
run full-8threads "$W/exp/full.ndjson" 8 $((3*3600*1000)) GEACCEPTEERD
full_cls=$CLS; full_n=$CLS_N; ACCEPT_SKIP=''; CFG_MODE=''
oomB=$(sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null); echo "oom_kill: ${oomA:-?} -> ${oomB:-?}"
cat "$W/cfg/full-8threads.json"
hashes "na"
stamp "samenvatting $MODE"; printf '%s\n' "${SUMMARY[@]}"
echo "telling volledig: nanoda ${full_n:-—}; export $exp_all - 2 = $exp_n"
case $full_cls in
  GEACCEPTEERD) [[ $full_n == "$exp_n" ]] || fail "GEACCEPTEERD, maar telling $full_n tegen $exp_n" 78
                stamp "KLAAR $MODE: alles zoals verwacht" ;;
  *) fail "volledige run $full_cls: $CLS_WHY" 78 ;;
esac
