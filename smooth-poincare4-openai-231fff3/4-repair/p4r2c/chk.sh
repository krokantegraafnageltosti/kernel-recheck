#!/usr/bin/env bash
# p4r2c: herstelronde poincare4, brug a, CHECKERKANT (2026-12-05). Eigen bestanden; het echte formal-conjectures-
# bestand (9097e2f, Poincare.lean 19215b7e…) wordt in de checker gebouwd. Geen netwerk, geen tokens.
# Tijd met date (geen /usr/bin/time). Exitcodes: 0 alles zoals verwacht | 8 programma ontbreekt | 9 werkmap
#   30 invoer | 31 Poincare.lean | 34 kopie-hash | 33 bouw | 40-43 positieve brug | 46 N1/N2 compileren niet als formulering
#   44 negatieve controle faalt niet zoals verwacht | 45 KernelAudit
set -uo pipefail
F=/checkq/files/p4r2
S=/scratch/p4r2
SHA_COPY=54739180aae669fa36a02f89dd2e1748142bb8bfab8d85ae3743a08605d8bbff   # = LtsP4.lean in de bouwer (p4kB, /work/p4/k3/b/own)
declare -A R; KEYS=(bouw LtsP4 LtsP4Eq rfl-positief axioms N1-formulering N2-formulering N1-rfl N2-rfl KernelAudit)
for k in "${KEYS[@]}"; do R[$k]="NIET GEDRAAID"; done
summary() { echo; echo "=== samenvatting (alleen wat werkelijk gedraaid heeft)"; for k in "${KEYS[@]}"; do printf '  %-16s %s\n' "$k" "${R[$k]}"; done; }
trap 'rc=$?; summary; echo "memory.peak=$(cat /sys/fs/cgroup/memory.peak 2>/dev/null)"; echo "einde (exit $rc) om $(date -u +%FT%TZ)"' EXIT
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
ms() { date +%s%3N; }
stamp "0 programma's (command -v, in deze container)"
for p in bash lake lean sha256sum timeout date grep sed head tail cat cp mkdir rm wc cut tr sort env; do
  w=$(command -v "$p") || { echo "STOP: $p ontbreekt in de checker"; exit 8; }; echo "  $p -> $w"; done
cd /work/open-math-agents/.oma/formal-conjectures || { echo "STOP: werkmap"; exit 9; }
stamp "omgeving"
echo "memory.max=$(cat /sys/fs/cgroup/memory.max) memory.peak=$(cat /sys/fs/cgroup/memory.peak 2>/dev/null)"; df -h /scratch | tail -1
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version; lake --version
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
echo "formal-conjectures HEAD (bestand): $(cat .git/HEAD 2>/dev/null)"
(cd "$F" && sha256sum --strict -c SUMS) || { echo "STOP: invoer wijkt af"; exit 30; }
echo "19215b7eb592990765a114d2f5622434dc4a656e379aed31f2b785c57b2e337d  FormalConjectures/Millennium/Poincare.lean" | sha256sum -c || { echo "STOP: Poincare.lean wijkt af"; exit 31; }
echo "$SHA_COPY  $F/LtsP4.lean" | sha256sum -c || { echo "STOP: kopie LtsP4.lean is niet byte-gelijk aan de kopie in de bouwer"; exit 34; }
echo "kopie LtsP4.lean: sha256 $SHA_COPY, gelijk aan de in de bouwer gekoppelde kopie (p4kB)"
rm -rf "$S"; mkdir -p "$S/src" "$S/olean" || exit 9
cp "$F"/*.lean "$S/src/"
stamp "1 lake build FormalConjectures.Millennium.Poincare"
t=$(ms); timeout 3000 lake build FormalConjectures.Millennium.Poincare > "$S/build.log" 2>&1; rc=$?; d=$(( $(ms) - t ))
tail -5 "$S/build.log"; echo "build exit $rc, ${d} ms"
(( rc == 0 )) || { R[bouw]="MISLUKT (exit $rc)"; echo "STOP: bouw mislukt"; exit 33; }
R[bouw]="geslaagd (exit 0, ${d} ms)"
comp() {  # <Module>: compileren met de eigen olean-map erbij; zet RC, D, NERR, NMSG
  local m=$1 t
  t=$(ms)
  timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean -R "$0" -o "$1" "$2"' \
     "$S/src" "$S/olean/$m.olean" "$S/src/$m.lean" > "$S/$m.out" 2>&1; RC=$?; D=$(( $(ms) - t ))
  NERR=$(grep -cE ':[0-9]+:[0-9]+: error' "$S/$m.out"); NMSG=$(grep -cE ':[0-9]+:[0-9]+: (error|warning|info)' "$S/$m.out")
  echo "--- $m: exit $RC, ${D} ms, fouten $NERR, meldingen $NMSG"; head -80 "$S/$m.out"
}
clean() {  # <Module> <sleutel>: moet exit 0 en 0 meldingen geven
  comp "$1"
  if (( RC == 0 && NMSG == 0 )) && ! grep -q . "$S/$1.out"; then R[$2]="compileert (exit 0, 0 meldingen, ${D} ms)"; return 0; fi
  R[$2]="COMPILEERT NIET SCHOON (exit $RC, fouten $NERR, meldingen $NMSG)"; return 1
}
stamp "2 positieve brug: kopie, formulering, rfl tegen type_of% van de echte bordstelling (vrij universum)"
clean LtsP4 LtsP4 || { echo "STOP: LtsP4"; exit 40; }
clean LtsP4Eq LtsP4Eq || { echo "STOP: LtsP4Eq"; exit 41; }
comp LtsP4EqPf
if (( RC == 0 && NERR == 0 )) && ! grep -qE ':[0-9]+:[0-9]+: warning' "$S/LtsP4EqPf.out"; then R[rfl-positief]="compileert: rfl geaccepteerd (exit 0, ${D} ms)"
else R[rfl-positief]="MISLUKT (exit $RC, fouten $NERR)"; echo "STOP: LtsP4EqPf"; exit 42; fi
for t in LtsP4EqPf.eq LtsP4EqPf.eqDirect; do
  if grep -q "'$t' does not depend on any axioms" "$S/LtsP4EqPf.out"; then echo "#print axioms $t: geen"; continue; fi
  l=$(grep -o "'$t' depends on axioms: \[[^]]*\]" "$S/LtsP4EqPf.out") || { R[axioms]="ONTBREEKT voor $t"; echo "STOP: #print axioms $t ontbreekt"; exit 43; }
  echo "$l"
  for a in $(sed 's/.*\[//; s/\]$//; s/,/ /g' <<<"$l"); do
    case $a in propext|Classical.choice|Quot.sound) ;; *) R[axioms]="ONVERWACHT: $a in $t"; echo "STOP: axioma $a"; exit 43;; esac; done
done
R[axioms]="binnen propext, Classical.choice, Quot.sound"
stamp "3 N1 en N2 eerst als formulering: moeten schoon compileren"
clean LtsP4N1 N1-formulering || { echo "STOP: N1 compileert niet als formulering"; exit 46; }
clean LtsP4N2 N2-formulering || { echo "STOP: N2 compileert niet als formulering"; exit 46; }
stamp "4 negatieve controles: rfl tegen N1 en N2 moet falen, met een fout van Lean op r. 7 (de rfl-regel)"
bad=0
for n in N1 N2; do
  m=LtsP4${n}Eq; comp "$m"
  other=$(grep -E ':[0-9]+:[0-9]+: error' "$S/$m.out" | grep -vc "^[^:]*$m.lean:7:")
  if (( RC != 0 && RC < 124 && NERR > 0 && other == 0 )) && ! grep -qiE 'timeout|heartbeat|maximum recursion|out of memory|Killed|stack overflow' "$S/$m.out"; then
    R[$n-rfl]="AFGEWEZEN zoals verwacht (exit $RC, $NERR fout(en) op r. 7, ${D} ms)"; echo "$m: AFGEWEZEN zoals verwacht"
  else R[$n-rfl]="AFWIJKING (exit $RC, fouten $NERR, waarvan buiten r. 7: $other)"; echo "$m: AFWIJKING"; bad=1; fi
done
(( bad )) && { echo "STOP: negatieve controle wijkt af"; exit 44; }
stamp "5 KernelAudit 31727c75 (zonder initializers): LtsP4EqPf.eq heeft het type LtsP4Eq.Stmt"
t=$(ms)
timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean --run "$0" LtsP4Eq LtsP4EqPf LtsP4Eq.Stmt LtsP4EqPf.eq LtsP4EqPf --groups Kopie=LtsP4 FormalConjectures=FormalConjectures,FormalConjecturesForMathlib,FormalConjecturesUtil Mathlib=Mathlib Lean-kern=Init,Std,Lean --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler' \
   "$S/src/KernelAudit.lean" > "$S/ka.out" 2>&1; rc=$?; d=$(( $(ms) - t ))
cat "$S/ka.out"; echo "KernelAudit exit $rc, ${d} ms"
if (( rc == 0 )) && grep -qx 'KERNELAUDIT: OK' "$S/ka.out" && grep -qx 'KERNEL: LtsP4EqPf.eq heeft het type LtsP4Eq.Stmt (geaccepteerd)' "$S/ka.out"; then
  R[KernelAudit]="OK (exit 0, ${d} ms)"
else R[KernelAudit]="KEURT AF of mist een regel (exit $rc)"; echo "STOP: KernelAudit"; exit 45; fi
sha256sum "$S"/olean/*.olean
stamp "KLAAR: alles zoals verwacht"
