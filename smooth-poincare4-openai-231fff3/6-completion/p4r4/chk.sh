#!/usr/bin/env bash
# p4r4: brug a afmaken, CHECKERKANT (2026-12-05). Alleen eigen bestanden; het echte formal-conjectures-bestand
# (9097e2f, Poincare.lean 19215b7e…) wordt in de checker gebouwd. Geen netwerk, geen tokens.
# Exit: 0 klaar | 8 programma | 9 werkmap | 30 invoer | 31 Poincare.lean | 34 kopie | 33 bouw | 40 hulp niet schoon
#   41 stap 1 wijkt af | 42 positieve rfl faalt | 43 axioma | 44 criterium/negatieve controle wijkt af | 45 KernelAudit
set -uo pipefail
F=/checkq/files/p4r4; S=/scratch/p4r4; O=/checkq/out/p4r4
SHA_COPY=54739180aae669fa36a02f89dd2e1748142bb8bfab8d85ae3743a08605d8bbff
declare -A R; KEYS=(bouw hulp stap1 rfl-positief crit-op-positief crit-op-N1 axioms tegenproef N2 KernelAudit)
for k in "${KEYS[@]}"; do R[$k]="NIET GEDRAAID"; done
summary() { echo; echo "=== samenvatting (alleen wat werkelijk gedraaid heeft)"; for k in "${KEYS[@]}"; do printf '  %-17s %s\n' "$k" "${R[$k]}"; done; }
trap 'rc=$?; summary; echo "memory.peak=$(cat /sys/fs/cgroup/memory.peak 2>/dev/null)"; echo "einde (exit $rc) om $(date -u +%FT%TZ)"' EXIT
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
ms() { date +%s%3N; }
stamp "0 programma's"
for p in bash lake lean sha256sum cmp timeout date grep sed head tail cat cp mkdir rm wc env; do
  w=$(command -v "$p") || { echo "STOP: $p ontbreekt in de checker"; exit 8; }; echo "  $p -> $w"; done
cd /work/open-math-agents/.oma/formal-conjectures || { echo "STOP: werkmap"; exit 9; }
stamp "omgeving"
echo "memory.max=$(cat /sys/fs/cgroup/memory.max)"; df -h /scratch | tail -1
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
echo "formal-conjectures HEAD (bestand): $(cat .git/HEAD 2>/dev/null)"
(cd "$F" && sha256sum --strict -c SUMS) || { echo "STOP: invoer wijkt af"; exit 30; }
echo "19215b7eb592990765a114d2f5622434dc4a656e379aed31f2b785c57b2e337d  FormalConjectures/Millennium/Poincare.lean" | sha256sum -c || { echo "STOP: Poincare.lean"; exit 31; }
echo "$SHA_COPY  $F/LtsP4.lean" | sha256sum -c || { echo "STOP: kopie LtsP4.lean wijkt af"; exit 34; }
rm -rf "$S" "$O"; mkdir -p "$S/src" "$S/olean" "$O" || exit 9
cp "$F"/*.lean "$S/src/"
echo "$SHA_COPY  $S/src/LtsP4.lean" | sha256sum -c || { echo "STOP: kopie in werkmap"; exit 34; }
stamp "lake build FormalConjectures.Millennium.Poincare"
t=$(ms); timeout 3000 lake build FormalConjectures.Millennium.Poincare > "$S/build.log" 2>&1; rc=$?; d=$(( $(ms) - t ))
tail -3 "$S/build.log"; echo "build exit $rc, ${d} ms"
(( rc == 0 )) || { R[bouw]="MISLUKT (exit $rc)"; exit 33; }
R[bouw]="geslaagd (exit 0, ${d} ms)"
comp() {
  local m=$1 t; t=$(ms)
  timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean -R "$0" -o "$1" "$2"' \
     "$S/src" "$S/olean/$m.olean" "$S/src/$m.lean" > "$S/$m.out" 2>&1; RC=$?; D=$(( $(ms) - t ))
  NERR=$(grep -cE ':[0-9]+:[0-9]+: error' "$S/$m.out"); NWARN=$(grep -cE ':[0-9]+:[0-9]+: warning' "$S/$m.out")
  NMSG=$(grep -cE ':[0-9]+:[0-9]+: (error|warning|info)' "$S/$m.out")
  echo "--- $m: exit $RC, ${D} ms, fouten $NERR, waarschuwingen $NWARN, meldingen $NMSG"
}
stuck() { grep -qiE 'timeout|heartbeat|maximum recursion|out of memory|Killed|stack overflow|deep recursion' "$S/$1.out"; }
# Criterium (stap 3): keurt op de TEKST van de melding, niet op het regelnummer.
#  "geen fout"          : exit 0, 0 fouten, 0 waarschuwingen
#  "AFGEWEZEN (rfl)"    : exit 1, de melding "Not a definitional equality: the left-hand side" aanwezig, met daaronder
#                         links "PoincareConjecture.SmoothConjectureFor 4" en rechts precies <verwacht>, en alle
#                         fouten zijn van die rfl (Not a definitional equality / Type mismatch rfl)
#  anders               : "GEEN UITSPRAAK (…)"
# Informatief: op welke regel de melding staat en of dat de theorem-regel is.
oordeel() {  # <module> <verwachte rechterkant>
  local m=$1 rhs=$2 o="$S/$1.out" tl ml blk other
  tl=$(grep -n '^theorem' "$S/src/$m.lean" | head -1 | cut -d: -f1)
  if stuck $m || (( RC >= 124 )); then OORDEEL="GEEN UITSPRAAK (exit $RC; tijd/geheugen/recursie)"
  elif (( RC == 0 && NERR == 0 && NWARN == 0 )); then OORDEEL="geen fout"
  elif (( RC == 1 )) && grep -qE ': error: Not a definitional equality: the left-hand side$' "$o"; then
    ml=$(grep -E ': error: Not a definitional equality' "$o" | head -1 | sed -E 's/^.*\.lean:([0-9]+):([0-9]+): .*/\1:\2/')
    blk=$(grep -A4 -E ': error: Not a definitional equality' "$o" | head -5)
    other=$(grep -E ':[0-9]+:[0-9]+: error' "$o" | grep -vcE ': error: (Not a definitional equality: the left-hand side|Type mismatch)$')
    if [ "$(sed -n 2p <<<"$blk")" = "  PoincareConjecture.SmoothConjectureFor 4" ] && [ "$(sed -n 4p <<<"$blk")" = "  $rhs" ] && (( other == 0 )); then
      OORDEEL="AFGEWEZEN (rfl): melding op $ml, theorem-regel $tl (informatief)"
    else OORDEEL="GEEN UITSPRAAK (melding aanwezig maar tekst wijkt af of andere fouten: $other)"; fi
  else OORDEEL="GEEN UITSPRAAK (exit $RC, fouten $NERR, waarschuwingen $NWARN)"; fi
  echo ">>> oordeel $m: $OORDEEL"
}
stamp "hulpbestanden (moeten schoon compileren)"
for m in LtsUniv LtsP4 LtsP4N2 LtsP4Eq; do
  comp $m; head -40 "$S/$m.out"
  (( RC == 0 && NMSG == 0 )) || { R[hulp]="$m COMPILEERT NIET SCHOON (exit $RC)"; echo "STOP: $m"; exit 40; }
done
R[hulp]="LtsUniv LtsP4 LtsP4N2 LtsP4Eq schoon"
stamp "stap 1: universa en de mislukte toets uit de herstelronde (verwacht: 2 fouten van de rfl, plus LTSUNIV-regels)"
comp LtsP4U; cat "$S/LtsP4U.out"
n_ltsu=$(grep -c 'LTSUNIV ' "$S/LtsP4U.out")
other=$(grep -E ':[0-9]+:[0-9]+: error' "$S/LtsP4U.out" | grep -vcE ': error: (Not a definitional equality: the left-hand side|Type mismatch)$')
if (( RC == 1 && NERR == 2 && other == 0 && n_ltsu == 4 )); then R[stap1]="zoals verwacht: rfl faalt (2 fouten), 4 LTSUNIV-regels"
else R[stap1]="AFWIJKING (exit $RC, fouten $NERR, andere $other, LTSUNIV $n_ltsu)"; echo "STOP: stap 1"; exit 41; fi
stamp "stap 2: positieve rfl, universum expliciet"
comp LtsP4R4; cat "$S/LtsP4R4.out"
oordeel LtsP4R4 "LtsP4.SmoothConjectureFor 4"
R[crit-op-positief]="$OORDEEL"
if [ "$OORDEEL" = "geen fout" ]; then R[rfl-positief]="GESLAAGD (exit 0, ${D} ms, 0 meldingen buiten #print axioms)"
else R[rfl-positief]="MISLUKT: $OORDEEL"; echo "STOP: positieve rfl"; exit 42; fi
l=$(grep -o "'LtsP4R4.eq' depends on axioms: \[[^]]*\]" "$S/LtsP4R4.out") || { R[axioms]="REGEL ONTBREEKT"; exit 43; }
echo "$l"
for a in $(sed 's/.*\[//; s/\]$//; s/,/ /g' <<<"$l"); do
  case $a in propext|Classical.choice|Quot.sound) ;; *) R[axioms]="ONVERWACHT: $a"; echo "STOP: axioma $a"; exit 43;; esac; done
R[axioms]="$l"
comp LtsP4R4U; cat "$S/LtsP4R4U.out"
stamp "stap 3: criterium op N1 (moet AFGEWEZEN geven)"
comp LtsP4R4N1; cat "$S/LtsP4R4N1.out"
oordeel LtsP4R4N1 "LtsP4.SmoothConjectureFor 5"; R[crit-op-N1]="$OORDEEL"
[[ $OORDEEL == AFGEWEZEN* ]] || { echo "STOP: criterium op N1"; exit 44; }
stamp "stap 2: tegenproef .{u} links, .{v} rechts (moet AFGEWEZEN geven)"
comp LtsP4R4T; cat "$S/LtsP4R4T.out"
oordeel LtsP4R4T "LtsP4.SmoothConjectureFor 4"; R[tegenproef]="$OORDEEL"
[[ $OORDEEL == AFGEWEZEN* ]] || { echo "STOP: tegenproef"; exit 44; }
stamp "stap 3: N2 (moet AFGEWEZEN geven)"
comp LtsP4R4N2; cat "$S/LtsP4R4N2.out"
oordeel LtsP4R4N2 "LtsP4N2.SmoothConjectureFor 4"; R[N2]="$OORDEEL"
[[ $OORDEEL == AFGEWEZEN* ]] || { echo "STOP: N2"; exit 44; }
stamp "KernelAudit 31727c75 (zonder initializers): LtsP4R4.eq heeft het type LtsP4Eq.Stmt"
t=$(ms)
timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean --run "$0" LtsP4Eq LtsP4R4 LtsP4Eq.Stmt LtsP4R4.eq LtsP4R4 --groups Kopie=LtsP4 FormalConjectures=FormalConjectures,FormalConjecturesForMathlib,FormalConjecturesUtil Mathlib=Mathlib Lean-kern=Init,Std,Lean --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler PoincareConjecture.poincare_conjecture.variants.smooth_dimension_four' \
   "$S/src/KernelAudit.lean" > "$S/ka.out" 2>&1; rc=$?; d=$(( $(ms) - t ))
cat "$S/ka.out"; echo "KernelAudit exit $rc, ${d} ms"
if (( rc == 0 )) && grep -qx 'KERNELAUDIT: OK' "$S/ka.out" && grep -qx 'KERNEL: LtsP4R4.eq heeft het type LtsP4Eq.Stmt (geaccepteerd)' "$S/ka.out"; then
  R[KernelAudit]="OK (exit 0, ${d} ms)"
else R[KernelAudit]="KEURT AF of mist een regel (exit $rc)"; echo "STOP: KernelAudit"; exit 45; fi
cp "$S"/*.out "$O/"; sha256sum "$S"/olean/*.olean
stamp "KLAAR"
