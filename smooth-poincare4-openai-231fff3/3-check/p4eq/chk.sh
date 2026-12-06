#!/usr/bin/env bash
# p4eq: brug a, checkerkant (poincare4 fase 3, 2026-12-05). Eigen bestanden; het echte formal-conjectures-bestand
# (9097e2f, Poincare.lean 19215b7e…) wordt in de checker gebouwd. Geen netwerk, geen tokens.
set -uo pipefail
cd /work/open-math-agents/.oma/formal-conjectures || exit 9
F=/checkq/files/p4eq
S=/scratch/p4eq
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
stamp omgeving
echo "memory.max=$(cat /sys/fs/cgroup/memory.max) memory.peak=$(cat /sys/fs/cgroup/memory.peak 2>/dev/null)"
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version; lake --version
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
echo "formal-conjectures HEAD (bestand): $(cat .git/HEAD 2>/dev/null)"
(cd "$F" && sha256sum --strict -c SUMS) || { echo "STOP: invoer wijkt af"; exit 30; }
echo "19215b7eb592990765a114d2f5622434dc4a656e379aed31f2b785c57b2e337d  FormalConjectures/Millennium/Poincare.lean" | sha256sum -c || { echo "STOP: Poincare.lean wijkt af"; exit 31; }
rm -rf "$S"; mkdir -p "$S/src" "$S/olean" || exit 32
cp "$F"/*.lean "$S/src/"
stamp "1 lake build FormalConjectures.Millennium.Poincare"
/usr/bin/time -v timeout 1800 lake build FormalConjectures.Millennium.Poincare > "$S/build.log" 2> "$S/build.time"; rc=$?
tail -5 "$S/build.log"; grep -E 'Elapsed|Maximum resident' "$S/build.time"; echo "build exit $rc"
(( rc == 0 )) || { echo "STOP: bouw mislukt"; exit 33; }
comp() {  # <Module> [-o]: compileren met de eigen olean-map erbij
  local m=$1
  /usr/bin/time -v timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean -R "$0" -o "$1" "$2"' \
     "$S/src" "$S/olean/$m.olean" "$S/src/$m.lean" > "$S/$m.out" 2> "$S/$m.time"; local rc=$?
  echo "--- $m: exit $rc"; cat "$S/$m.out" | head -60; grep -E 'Elapsed|Maximum resident' "$S/$m.time"
  return $rc
}
stamp "2 eigen modules"
comp LtsP4 || { echo "STOP: LtsP4"; exit 40; }
grep -q . "$S/LtsP4.out" && { echo "STOP: LtsP4 geeft meldingen"; exit 40; }
comp LtsP4Eq || { echo "STOP: LtsP4Eq"; exit 41; }
grep -q . "$S/LtsP4Eq.out" && { echo "STOP: LtsP4Eq geeft meldingen"; exit 41; }
comp LtsP4EqPf || { echo "STOP: LtsP4EqPf (rfl faalt?)"; exit 42; }
grep -q "warning\|error" "$S/LtsP4EqPf.out" && { echo "STOP: LtsP4EqPf geeft waarschuwingen of fouten"; exit 42; }
for t in LtsP4EqPf.eq LtsP4EqPf.eqDirect; do
  grep -q "'$t' depends on axioms: \[propext\]\|'$t' does not depend on any axioms\|'$t' depends on axioms: \[\(propext\|Classical.choice\|Quot.sound\)\(, \(propext\|Classical.choice\|Quot.sound\)\)*\]" "$S/LtsP4EqPf.out" \
    || { echo "STOP: #print axioms $t onverwacht"; exit 43; }
done
echo "#print axioms: binnen propext, Classical.choice, Quot.sound"
stamp "3 negatieve controles (één regel anders): rfl moet falen"
bad=0
for n in LtsP4NegT2Eq LtsP4NegFinEq; do
  comp $n; rc=$?
  if (( rc != 0 )) && grep -q "error" "$S/$n.out" && ! grep -qiE 'timeout|out of memory|Killed' "$S/$n.out" "$S/$n.time"; then echo "$n: AFGEWEZEN zoals verwacht"
  else echo "$n: AFWIJKING (exit $rc)"; bad=1; fi
done
(( bad )) && { echo "STOP: negatieve controle wijkt af"; exit 44; }
stamp "4 KernelAudit 31727c75 (zonder initializers): LtsP4EqPf.eq heeft het type LtsP4Eq.Stmt"
/usr/bin/time -v timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean --run "$0" LtsP4Eq LtsP4EqPf LtsP4Eq.Stmt LtsP4EqPf.eq LtsP4EqPf --groups Kopie=LtsP4 FormalConjectures=FormalConjectures,FormalConjecturesForMathlib,FormalConjecturesUtil Mathlib=Mathlib Lean-kern=Init,Std,Lean --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler' \
   "$S/src/KernelAudit.lean" > "$S/ka.out" 2> "$S/ka.time"; rc=$?
cat "$S/ka.out"; grep -E 'Elapsed|Maximum resident' "$S/ka.time"; echo "KernelAudit exit $rc"
(( rc == 0 )) && grep -qx 'KERNELAUDIT: OK' "$S/ka.out" && grep -qx 'KERNEL: LtsP4EqPf.eq heeft het type LtsP4Eq.Stmt (geaccepteerd)' "$S/ka.out" \
  || { echo "STOP: KernelAudit keurt af"; exit 45; }
sha256sum "$S"/olean/*.olean
stamp "KLAAR: alles zoals verwacht"
