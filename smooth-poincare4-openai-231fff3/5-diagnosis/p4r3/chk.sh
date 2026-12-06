#!/usr/bin/env bash
# p4r3: diagnose mislukte rfl brug a, CHECKERKANT (2026-12-05). Alleen eigen bestanden; het echte
# formal-conjectures-bestand (9097e2f, Poincare.lean 19215b7e…) wordt in de checker gebouwd. Geen netwerk, geen tokens.
# Exitcodes: 0 klaar | 8 programma ontbreekt | 9 werkmap | 30 invoer | 31 Poincare.lean | 34 kopie-hash | 33 bouw
#   40 hulpbestand compileert niet schoon | 41 diagnose (D-bestand) faalt | 43 onverwacht axioma
#   44 negatieve controle faalt niet zoals verwacht | 45 KernelAudit
set -uo pipefail
F=/checkq/files/p4r3
S=/scratch/p4r3
O=/checkq/out/p4r3
SHA_COPY=54739180aae669fa36a02f89dd2e1748142bb8bfab8d85ae3743a08605d8bbff
declare -A R; KEYS=(bouw hulp D1 T3a T3b1 T3b2 T3c T3e D4M D4F T4aM T4aF N1 N2 KernelAudit)
for k in "${KEYS[@]}"; do R[$k]="NIET GEDRAAID"; done
summary() { echo; echo "=== samenvatting (alleen wat werkelijk gedraaid heeft)"; for k in "${KEYS[@]}"; do printf '  %-12s %s\n' "$k" "${R[$k]}"; done; }
trap 'rc=$?; summary; echo "memory.peak=$(cat /sys/fs/cgroup/memory.peak 2>/dev/null)"; echo "einde (exit $rc) om $(date -u +%FT%TZ)"' EXIT
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
ms() { date +%s%3N; }
stamp "0 programma's"
for p in bash lake lean sha256sum timeout date grep sed head tail cat cp mkdir rm wc diff env; do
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
rm -rf "$S" "$O"; mkdir -p "$S/src" "$S/olean" "$S/diag" "$O" || exit 9
cp "$F"/*.lean "$S/src/"
stamp "lake build FormalConjectures.Millennium.Poincare"
t=$(ms); timeout 3000 lake build FormalConjectures.Millennium.Poincare > "$S/build.log" 2>&1; rc=$?; d=$(( $(ms) - t ))
tail -3 "$S/build.log"; echo "build exit $rc, ${d} ms"
(( rc == 0 )) || { R[bouw]="MISLUKT (exit $rc)"; exit 33; }
R[bouw]="geslaagd (exit 0, ${d} ms)"
comp() {
  local m=$1 t; t=$(ms)
  LTS_DIAG_DIR="$S/diag" timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean -R "$0" -o "$1" "$2"' \
     "$S/src" "$S/olean/$m.olean" "$S/src/$m.lean" > "$S/$m.out" 2>&1; RC=$?; D=$(( $(ms) - t ))
  NERR=$(grep -cE ':[0-9]+:[0-9]+: error' "$S/$m.out"); NWARN=$(grep -cE ':[0-9]+:[0-9]+: warning' "$S/$m.out")
  NMSG=$(grep -cE ':[0-9]+:[0-9]+: (error|warning|info)' "$S/$m.out")
  echo "--- $m: exit $RC, ${D} ms, fouten $NERR, waarschuwingen $NWARN, meldingen $NMSG"
}
stuck() { grep -qiE 'timeout|heartbeat|maximum recursion|out of memory|Killed|stack overflow|deep recursion' "$S/$1.out"; }
stamp "hulpbestanden (moeten schoon compileren)"
for m in LtsDiag LtsP4 LtsP4N2 LtsP4M LtsP4F LtsP4S3; do
  comp $m; cat "$S/$m.out" | head -40
  (( RC == 0 && NMSG == 0 )) || { R[hulp]="$m COMPILEERT NIET SCHOON (exit $RC)"; echo "STOP: $m"; exit 40; }
done
R[hulp]="LtsDiag LtsP4 LtsP4N2 LtsP4M LtsP4F LtsP4S3 schoon"
stamp "stap 1-2: diagnose a (bord tegen LtsP4)"
comp LtsP4D1; cat "$S/LtsP4D1.out"
(( RC == 0 && NERR == 0 )) || { R[D1]="FAALT (exit $RC, fouten $NERR)"; echo "STOP: D1"; exit 41; }
R[D1]="gedraaid (exit 0)"
axcheck() {  # <Module> <thm>: axiomaregel tonen, alleen de drie
  local l; l=$(grep -o "'$2' depends on axioms: \[[^]]*\]" "$S/$1.out") || { grep -q "'$2' does not depend on any axioms" "$S/$1.out" && { echo "axioms $2: geen"; return 0; }; echo "axioms $2: REGEL ONTBREEKT"; return 1; }
  echo "$l"
  for a in $(sed 's/.*\[//; s/\]$//; s/,/ /g' <<<"$l"); do
    case $a in propext|Classical.choice|Quot.sound) ;; *) echo "STOP: axioma $a in $2"; R[KernelAudit]="niet gedraaid: onverwacht axioma"; exit 43;; esac; done
}
declare -A THM=([T3a]=LtsP4T3a.eq [T3b1]=LtsP4T3b1.eq [T3b2]=LtsP4T3b2.eq [T3c]=LtsP4T3c.eq [T3e]=LtsP4T3e.iff [T4aM]=LtsP4T4aM.eq [T4aF]=LtsP4T4aF.eq)
OK=()
run_t() {  # <sleutel>
  local k=$1 m=LtsP4$1; comp $m; cat "$S/$m.out" | head -60
  if (( RC == 0 && NERR == 0 && NWARN == 0 )); then
    axcheck $m ${THM[$k]} || { R[$k]="compileert, maar axiomaregel ontbreekt"; return; }
    R[$k]="GESLAAGD (exit 0, ${D} ms; axioma's binnen de drie)"; OK+=($k)
  elif stuck $m || (( RC >= 124 )); then R[$k]="GEEN UITSPRAAK (exit $RC; tijd/geheugen/recursie)"
  else R[$k]="MISLUKT (exit $RC, fouten $NERR, ${D} ms)"; fi
}
stamp "stap 3"
for k in T3a T3b1 T3b2 T3c T3e; do run_t $k; done
stamp "stap 4: diagnose en 3a tegen kopie in de importcontext van het bord"
for X in M F; do comp LtsP4D4$X; cat "$S/LtsP4D4$X.out"
  (( RC == 0 && NERR == 0 )) || { R[D4$X]="FAALT (exit $RC, fouten $NERR)"; echo "STOP: D4$X"; exit 41; }
  R[D4$X]="gedraaid (exit 0)"; done
run_t T4aM; run_t T4aF
stamp "uitschrift en diffs"
cp "$S"/diag/*.txt "$O/"
for l in a 4M 4F; do for s in ppall raw type.ppall; do
  echo "--- diff -u $l.A.$s.txt $l.B.$s.txt"; diff -u "$S/diag/$l.A.$s.txt" "$S/diag/$l.B.$s.txt" > "$O/$l.$s.diff"; echo "diff exit $?"; head -120 "$O/$l.$s.diff"; done; done
stamp "stap 5: N1/N2 op de eerste geslaagde variant van stap 3"
first=""; for k in T3a T3b1 T3b2 T3c T3e; do [[ " ${OK[*]-} " == *" $k "* ]] && { first=$k; break; }; done
if [ -z "$first" ]; then echo "geen variant uit stap 3 geslaagd: N1/N2 en KernelAudit niet gedraaid"; R[N1]="niet gedraaid: geen geslaagde variant"; R[N2]="${R[N1]}"; R[KernelAudit]="${R[N1]}"; stamp KLAAR; exit 0; fi
v=${first#T3}; echo "eerste geslaagde variant: $first ($v)"
bad=0
for n in N1 N2; do m=LtsP4$n$v; comp $m; cat "$S/$m.out" | head -40
  early=$(grep -E ':[0-9]+:[0-9]+: error' "$S/$m.out" | grep -cE "^[^:]*$m.lean:[1-5]:")
  if (( RC != 0 && RC < 124 && NERR > 0 && early == 0 )) && ! stuck $m; then R[$n]="AFGEWEZEN zoals verwacht bij variant $v (exit $RC, $NERR fout(en))"
  else R[$n]="AFWIJKING bij variant $v (exit $RC, fouten $NERR, vóór r. 6: $early)"; bad=1; fi
done
(( bad )) && { echo "STOP: negatieve controle"; exit 44; }
stamp "KernelAudit 31727c75 op elke geslaagde variant van stap 3"
ka=""
for k in "${OK[@]}"; do
  case $k in T3e) st=LtsP4S3.Iff;; T3*) st=LtsP4S3.Fun;; *) continue;; esac
  m=LtsP4$k; t=$(ms)
  timeout 1800 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean --run "$0" LtsP4S3 "$1" "$2" "$3" "$1" --groups Kopie=LtsP4 FormalConjectures=FormalConjectures,FormalConjecturesForMathlib,FormalConjecturesUtil Mathlib=Mathlib Lean-kern=Init,Std,Lean --has sorryAx Lean.ofReduceBool Lean.ofReduceNat Lean.trustCompiler' \
     "$S/src/KernelAudit.lean" "$m" "$st" "${THM[$k]}" > "$S/ka.$k.out" 2>&1; rc=$?; d=$(( $(ms) - t ))
  cat "$S/ka.$k.out"; echo "KernelAudit $k exit $rc, ${d} ms"
  if (( rc == 0 )) && grep -qx 'KERNELAUDIT: OK' "$S/ka.$k.out" && grep -qx "KERNEL: ${THM[$k]} heeft het type $st (geaccepteerd)" "$S/ka.$k.out"; then ka="$ka $k:OK"
  else R[KernelAudit]="KEURT AF of mist regel bij $k (exit $rc)"; exit 45; fi
done
R[KernelAudit]="OK voor:$ka"
sha256sum "$S"/olean/*.olean
stamp "KLAAR"
