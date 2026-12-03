#!/usr/bin/env bash
# vpvnp.sh: build en controle van anthropics/formal-math vp-vnp @ 487d559 in de CHECKER
# (geen netwerk, geen tokens). Wordt gestart door een verzoek in /checkq/in, dat eerst
# de sha256 van dit script controleert.
#
#   vpvnp.sh build <module>...  bouwt de importsluiting van de modules, zonder Lake
#   vpvnp.sh bridge             compileert alleen LtsBridge (tegen Statement + LtsChallenge)
#   vpvnp.sh check              eigen modules opnieuw, #print axioms, leanchecker --fresh, KernelAudit
#
# Er wordt nooit Lake gestart en het lakefile van Anthropic wordt niet gebruikt. Elke module
# wordt los met `lean` gecompileerd. Mathlib en de andere pakketten komen als kant-en-klare
# .olean-bestanden uit de formal-conjectures-werkmap van de checker-kopie, nadat hun sha256
# is vergeleken met een lijst die in mijn eigen container is gemaakt. De toolchain is een verse
# Lean 4.33.1-release waarvan de sha256 vóór het kopiëren is gecontroleerd.
set -uo pipefail

MODE=${1:?modus ontbreekt}; shift || true

# ---- instellingen (de @…@-waarden vult prep-vpvnp.sh in) -------------------------------------
Q=/checkq/files/vpvnp                       # bronnen, eigen bestanden, toolchain, hashlijsten
W=${VPVNP_WORK:-/scratch/vpvnp-487d559}     # eigen werkmap in de checker (/scratch: eigen schijf, ±290 GB vrij)
FC=/work/open-math-agents/.oma/formal-conjectures
TC=$Q/lean-4.33.1-linux
LEAN_COMMIT=819816b2e0a3bf405af45ae5c7af2491d8f5bee6
SRC_LIST_SHA=5af5ffa4ab41e6d0412186329cb304102f44f4fda6a0dd8dc1b95e541357ea8d
OWN_LIST_SHA=5fcc61137d1536b9067c8b92f6dcde1d215db9b0557303aa69d82455701469ee
TC_LIST_SHA=575e6f20a490d31da7ba16723abf3dd7207ca114cf4776173f4c921775d3bbce
DEPS_LIST_SHA=391506efc697cb23662c70f6a0584cd69a7fe61b8f3a63309d72f2ddb8f3adbf
MIN_FREE_GB=4
GB_PER_JOB=5             # geheugenruimte per parallelle lean-opdracht
MOD_TIMEOUT=90m          # per module
BUILD_DEADLINE=$((8*3600))
CHECK_TIMEOUT=8h         # leanchecker --fresh, één kern

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done; echo; }
trap 'rc=$?; stamp "einde $MODE (exit $rc)"; mem; df -h "$(dirname "$W")" | tail -1; du -sh "$W/build" 2>/dev/null || true' EXIT

LEANENV=(env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
have_time=0; [[ -x /usr/bin/time ]] && have_time=1

# hashlijst controleren: eerst de lijst zelf tegen de waarde in dit script, dan de bestanden.
check_list() {  # <lijst> <verwachte sha256 van de lijst> <map> <foutcode>
  local got; got=$(sha256sum < "$Q/$1" | cut -c1-64)
  [[ $got == "$2" ]] || fail "hashlijst $1 gewijzigd ($got)" "$4"
  (cd "$3" && sha256sum --quiet --strict -c "$Q/$1") || fail "bestanden onder $3 wijken af van $1" "$4"
  echo "ok: $(wc -l < "$Q/$1") bestanden onder $3 kloppen met $1"
}
no_extra() {    # geen bestanden naast die uit de lijst
  local n; n=$(cd "$2" && find . -type f | wc -l)
  [[ $n == $(wc -l < "$Q/$1") ]] || fail "$2 bevat $n bestanden, lijst $1 noemt er $(wc -l < "$Q/$1")" "$3"
}
leanpath() {
  local lp=$W/build/lib/lean p
  for p in "$FC"/.lake/packages/*; do lp=$lp:$p/.lake/build/lib/lean; done
  echo "$lp"
}

# ---- 0. omgeving --------------------------------------------------------------------------
stamp "0 omgeving ($MODE $*)"
id; uname -srm; echo "cpu: $(nproc)"; mem
grep -E 'MemTotal|MemAvailable' /proc/meminfo
df -h /work /checkq 2>/dev/null
command -v zstd make python3 /usr/bin/time || true
echo "processen:"; ps -eo pid,user,etime,args --sort=start_time 2>/dev/null | grep -vE '^ *PID|ps -eo|grep' | tail -15
free_gb=$(df -BG --output=avail "$(dirname "$W")" | tail -1 | tr -dc 0-9)
(( free_gb >= MIN_FREE_GB )) || fail "$free_gb GB vrij, minstens $MIN_FREE_GB nodig" 36
mkdir -p "$W/home" "$W/logs" "$W/st" "$W/build/lib/lean" 2>/dev/null || fail "kan $W niet aanmaken" 36

# ---- 1. toolchain en Mathlib controleren (elke modus opnieuw) ------------------------------
stamp "1 hashes: toolchain, pakketten"
check_list toolchain.sha256 "$TC_LIST_SHA" "$TC" 30
# niet via `tee /dev/stderr`: dat opent het log opnieuw (O_TRUNC) en wist alles wat erboven stond
lv=$("${LEANENV[@]}" "$TC/bin/lean" --version); echo "$lv"
grep -q "$LEAN_COMMIT" <<<"$lv" || fail "verkeerde Lean-commit" 35
if [[ $MODE == bridge ]]; then
  echo "pakket-hashes overgeslagen in modus bridge (snelle ronde); A1, A2 en C controleren ze wel"
else
  start=$(date +%s)
  check_list deps.sha256 "$DEPS_LIST_SHA" "$FC/.lake/packages" 30
  echo "pakketten gecontroleerd in $(( $(date +%s) - start )) s"
fi
LP=$(leanpath)

# bronnen naar de werkmap kopiëren en daar controleren (niet in /checkq, ivm wijzigen tussendoor)
rm -rf "$W/src"; cp -r "$Q/src" "$W/src"
check_list src.sha256 "$SRC_LIST_SHA" "$W/src" 30
no_extra src.sha256 "$W/src" 30
rm -rf "$W/own"; cp -r "$Q/own" "$W/own"
check_list own.sha256 "$OWN_LIST_SHA" "$W/own" 30
cp "$W/own/LtsChallenge.lean" "$W/own/LtsBridge.lean" "$W/own/LtsBridgeMain.lean" \
   "$W/own/AxiomsReport.lean" "$W/own/PermChallenge.lean" "$W/src/"

# ---- compileren van één module --------------------------------------------------------------
declare -A FILE DEPS STATE NEED
modname() { local p=${1#./}; p=${p%.lean}; echo "${p//\//.}"; }
while IFS= read -r -d '' f; do
  m=$(modname "$f"); FILE[$m]=${f#./}
  DEPS[$m]=$(sed -n 's/^import[[:space:]]\{1,\}\([^[:space:]]\{1,\}\).*/\1/p' "$W/src/$f" | grep -v '^Mathlib' | tr '\n' ' ')
done < <(cd "$W/src" && find . -name '*.lean' ! -path './scripts/*' -print0)
echo "modules gevonden: ${#FILE[@]}"

compile() {     # <module>; schrijft st/<module>.done met "<rc> <seconden>"
  local m=$1 f=${FILE[$1]} o s rc
  o=$W/build/lib/lean/${f%.lean}; mkdir -p "$(dirname "$o")"; rm -f "$o.olean" "$o.ilean"
  s=$(date +%s)
  local pre=(); (( have_time )) && pre=(/usr/bin/time -f "TIME %e s MAXRSS %M KB" -o "$W/logs/$m.time")
  (cd "$W/src" && "${pre[@]}" "${LEANENV[@]}" LEAN_PATH="$LP" timeout "$MOD_TIMEOUT" \
     "$TC/bin/lean" -DautoImplicit=false -R . -o "$o.olean" -i "$o.ilean" "$f") > "$W/logs/$m.log" 2>&1
  rc=$?
  echo "$rc $(( $(date +%s) - s ))" > "$W/st/$m.done"
}
errors_of() { grep -E ':[0-9]+:[0-9]+: error' -A"${ERR_CTX:-4}" "$W/logs/$1.log" | head -"${ERR_MAX:-60}"; }

build() {       # <doelmodule>...: importsluiting bouwen, parallel
  local t m d rc secs ready running=0 ndone=0 total failed=0 progress P t0
  add() { [[ -n ${NEED[$1]:-} ]] && return; [[ -n ${FILE[$1]:-} ]] || fail "onbekende module $1" 31
          NEED[$1]=1; local x; for x in ${DEPS[$1]}; do add "$x"; done; }
  for t in "$@"; do add "$t"; done
  for m in "${!NEED[@]}"; do STATE[$m]=todo; rm -f "$W/st/$m.done"; done
  total=${#NEED[@]}
  # Geheugen: de grens van de checker staat in /sys/fs/cgroup/memory.max (bytes; daar 40 GB).
  # MemAvailable telt het geheugen van de hele host (64 GB) en is alleen een terugvaloptie
  # als er geen cgroup-grens is ("max" of geen bestand).
  local lim mem_kb src
  lim=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
  if [[ $lim =~ ^[0-9]+$ ]]; then mem_kb=$(( lim / 1024 )); src="cgroup memory.max=$lim"
  else mem_kb=$(awk '/MemAvailable/{print $2}' /proc/meminfo); src="MemAvailable (geen cgroup-grens: $lim)"; fi
  P=$(( mem_kb / 1048576 / GB_PER_JOB )); (( P > $(nproc) )) && P=$(nproc); (( P < 1 )) && P=1
  echo "geheugen: $(( mem_kb / 1048576 )) GB volgens $src; $GB_PER_JOB GB per opdracht"
  echo "te bouwen: $total modules, $P tegelijk"
  t0=$(date +%s)
  while (( ndone < total )); do
    progress=0
    for m in "${!STATE[@]}"; do
      [[ ${STATE[$m]} == todo ]] || continue
      ready=1
      for d in ${DEPS[$m]}; do
        case ${STATE[$d]} in
          ok) ;;
          fail|skip) STATE[$m]=skip; ndone=$((ndone+1)); progress=1; ready=0
                     echo "OVERGESLAGEN $m (hangt af van $d)"; break ;;
          *) ready=0; break ;;
        esac
      done
      (( ready )) || continue
      (( running < P )) || break
      STATE[$m]=run; running=$((running+1)); progress=1
      compile "$m" &
    done
    (( $(date +%s) - t0 > BUILD_DEADLINE )) && { echo "deadline bereikt"; kill $(jobs -p) 2>/dev/null; wait; fail "build na $BUILD_DEADLINE s afgebroken" 34; }
    if (( running > 0 )); then wait -n
    elif (( ! progress )); then fail "scheduler zit vast (cyclus?)" 32
    fi
    for m in "${!STATE[@]}"; do
      [[ ${STATE[$m]} == run && -f $W/st/$m.done ]] || continue
      read -r rc secs < "$W/st/$m.done"; running=$((running-1)); ndone=$((ndone+1))
      if [[ $rc == 0 ]]; then STATE[$m]=ok; else STATE[$m]=fail; failed=$((failed+1)); fi
      printf '%s %-45s rc=%s %5ss [%d/%d]\n' "$(date -u +%T)" "$m" "$rc" "$secs" "$ndone" "$total"
      [[ $rc == 0 ]] || { echo "--- fouten in $m:"; errors_of "$m"; }
    done
  done
  echo "klaar in $(( ($(date +%s) - t0) / 60 )) min; mislukt: $failed"; mem
  echo "traagste modules:"
  for m in "${!NEED[@]}"; do [[ -f $W/st/$m.done ]] && echo "$(cut -d' ' -f2 "$W/st/$m.done") $m"; done | sort -nr | head -15
  (( have_time )) && { echo "grootste geheugen (KB):"; grep -h MAXRSS "$W"/logs/*.time | awk '{print $5}' | sort -nr | head -3; }
  echo "waarschuwingen 'sorry': $(grep -l "declaration uses 'sorry'" "$W"/logs/*.log 2>/dev/null | wc -l) logbestanden"
  return $(( failed > 0 ))
}

case $MODE in
  # ---- build: bijv. `build Statement LtsChallenge` (minuten) of `build Solution` (uren) -----
  build)
    stamp "2 build: $*"
    build "$@" || fail "build mislukt" 33
    ;;

  # ---- bridge: één ronde voor de brug; Statement en LtsChallenge moeten al gebouwd zijn ----
  bridge)
    stamp "2 brug"
    for m in Statement LtsChallenge; do [[ -f $W/build/lib/lean/$m.olean ]] || fail "$m niet gebouwd" 31; done
    compile LtsBridge; read -r rc secs < "$W/st/LtsBridge.done"
    echo "LtsBridge: rc=$rc na $secs s"; (( have_time )) && cat "$W/logs/LtsBridge.time"
    ERR_CTX=30 ERR_MAX=250 errors_of LtsBridge
    grep -E "declaration uses 'sorry'" "$W/logs/LtsBridge.log" | sed 's/^.*LtsBridge.lean//' | head -20
    [[ $rc == 0 ]] || exit 33
    ;;

  # ---- check: alles na een geslaagde `build Solution` en een brug zonder sorry -------------
  check)
    stamp "2 restprocessen"
    left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker' || true)
    [[ -z $left ]] || { echo "$left"; fail "er draaien nog lean-processen" 41; }
    [[ -f $W/build/lib/lean/Solution.olean ]] || fail "Solution niet gebouwd" 31
    stamp "3 eigen modules opnieuw: LtsChallenge, PermChallenge, LtsBridge, LtsBridgeMain, AxiomsReport"
    echo "--- imports van de formuleringen (moeten alleen Mathlib zijn):"
    for f in Statement LtsChallenge PermChallenge; do
      imps=$(grep -E '^[[:space:]]*import[[:space:]]' "$W/src/$f.lean" | awk '{print $2}' | sort -u | tr '\n' ' ')
      echo "$f.lean: $imps"
      [[ $imps == "Mathlib " ]] || fail "$f.lean importeert meer dan Mathlib" 43
    done
    for m in LtsChallenge PermChallenge LtsBridge LtsBridgeMain AxiomsReport; do
      compile "$m"; read -r rc secs < "$W/st/$m.done"; echo "$m: rc=$rc na $secs s"
      [[ $rc == 0 ]] || { errors_of "$m"; fail "$m compileert niet" 42; }
    done
    grep -q "declaration uses 'sorry'" "$W/logs/LtsBridge.log" && fail "LtsBridge bevat nog sorry" 42
    echo "--- #print axioms (uit de .olean-gegevens; ter vergelijking):"
    grep -E "depends on axioms|does not depend" "$W/logs/AxiomsReport.log"
    sha256sum "$W/build/lib/lean/Solution.olean" "$W/build/lib/lean/LtsBridgeMain.olean"

    stamp "4 leanchecker --fresh LtsBridgeMain (Lean, heel Mathlib, Anthropic, brug)"
    mem; start=$(date +%s)
    pre=(); (( have_time )) && pre=(/usr/bin/time -v)
    "${pre[@]}" "${LEANENV[@]}" LEAN_PATH="$LP" timeout "$CHECK_TIMEOUT" "$TC/bin/leanchecker" --fresh LtsBridgeMain
    rc=$?
    echo "leanchecker: exit $rc na $(( ($(date +%s) - start) / 60 )) min"; mem
    [[ $rc == 124 ]] && fail "leanchecker na $CHECK_TIMEOUT afgebroken" 46
    [[ $rc == 0 ]] || fail "leanchecker keurt af" 45

    stamp "5 KernelAudit"
    audit() {   # <challenge> <solution> <def> <stelling> <niet-vertrouwde prefixen>...
      local s; s=$(date +%s); echo "--- KernelAudit $3 := $4"
      (cd "$W/own" && "${pre[@]}" "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" --run KernelAudit.lean "$@") 2>&1 \
        | grep -vE '^\s+(Command being timed|User time|System time|Percent|Elapsed|Average|Major|Minor|Voluntary|Involuntary|Swaps|File system|Socket|Signals|Page size|Exit status)'
      local r=${PIPESTATUS[0]}; echo "exit $r na $(( $(date +%s) - s )) s"; return "$r"
    }
    untrusted_lts=(Statement Challenge Solution Nc NS1 Ov Paper LtsBridge LtsBridgeMain)
    untrusted_ant=(Solution Nc NS1 Ov Paper)
    # telling van de afsluiting per map (eerste passende groep wint)
    groups=(--groups Paper=Paper Nc=Nc Ov=Ov NS1=NS1 Solution=Solution Statement=Statement
            Brug=LtsBridge,LtsBridgeMain LtsChallenge=LtsChallenge PermChallenge=PermChallenge
            Mathlib=Mathlib Batteries=Batteries Lean-kern=Init,Std,Lean)
    sha256sum "$W/own/KernelAudit.lean"
    audit LtsChallenge LtsBridgeMain OMA.S_wpc_vp_vs_vnp.Statement LtsBridge.main "${untrusted_lts[@]}" \
      "${groups[@]}" --has Solution.separation Statement.Separation LtsBridge.bridge \
      || fail "KernelAudit keurt de LTS-stelling af" 47
    ant_fail=0
    for pair in Statement:Separation:separation Statement:SeparationClosure:separationClosure \
                Statement:MainTheorem:mainTheorem Statement:MainTheoremApprox:mainTheoremApprox \
                PermChallenge:PermChallenge.PermanentOverReal:permanent_over_real; do
      IFS=: read -r ch def thm <<<"$pair"
      [[ $ch == Statement ]] && def=Statement.$def
      audit "$ch" Solution "$def" "Solution.$thm" "${untrusted_ant[@]}" "${groups[@]}" || ant_fail=1
    done
    (( ant_fail )) && fail "KernelAudit keurt een stelling van Anthropic af" 48
    ;;
  *) fail "onbekende modus $MODE" 2 ;;
esac
stamp "KLAAR ($MODE)"
