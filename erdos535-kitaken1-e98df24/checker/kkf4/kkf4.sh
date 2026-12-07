#!/usr/bin/env bash
# kkf4: negatieve controle voor eq_first (first_open_case), in de CHECKER.
# Variant van Lts535K: in StatementFirst `f 3` -> `f 4` (LosF4, eerst los gecompileerd), daarna met de rfl
# tegen Erdos535.erdos_535.variants.first_open_case (NegEqF4). EqKK535 (ongewijzigd, als in kkeq) als positieve controle.
# Eigen bestanden; FC wordt alleen gebouwd/geladen.
set -uo pipefail
cd /work/open-math-agents/.oma/formal-conjectures || exit 9
F=/checkq/files/kkf4
for c in lake lean sha256sum timeout df; do command -v $c >/dev/null || { echo "$c ontbreekt"; exit 20; }; done
echo "=== omgeving $(date -u +%FT%TZ)"
echo "memory.max=$(cat /sys/fs/cgroup/memory.max)"; df -h /scratch . 2>/dev/null
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version; lake --version
echo "formal-conjectures HEAD-bestand: $(cat .git/HEAD 2>/dev/null)"
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
echo "cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591  FormalConjectures/ErdosProblems/535.lean" | sha256sum -c - || { echo "STOP: FC 535.lean wijkt af"; exit 30; }
echo "--- invoer"; (cd $F && sha256sum -c --strict kkf4.sha256) || { echo "STOP: invoer wijkt af"; exit 31; }
echo "=== 1 echt bestand bouwen: lake build FormalConjectures.ErdosProblems.«535»"
time timeout 1500 lake build 'FormalConjectures.ErdosProblems.«535»' 2>&1 | tail -5; echo "lake build exit ${PIPESTATUS[0]}"
run() { echo "=== $1"; s=$(date +%s%3N); timeout 900 lake env lean "$F/$1.lean" > "/checkq/out/kkf4-$1.txt" 2>&1; rc=$?
        echo "$1: exit $rc, $(( $(date +%s%3N) - s )) ms"; cat "/checkq/out/kkf4-$1.txt"; }
for t in LosF4 EqKK535 NegEqF4; do run $t; done
echo "--- invoer na afloop"; (cd $F && sha256sum -c --strict kkf4.sha256) || echo "LET OP: invoer gewijzigd"
echo "=== klaar $(date -u +%FT%TZ)"
