#!/usr/bin/env bash
# kkeq: typegelijkheid formal-conjectures 535 (echt bestand, 9097e2f) met de eigen kopie Lts535K, in de CHECKER.
# Plus drie negatieve controles (elk eerst los gecompileerd). Eigen bestanden; FC wordt alleen gebouwd/geladen.
set -uo pipefail
cd /work/open-math-agents/.oma/formal-conjectures || exit 9
F=/checkq/files/kkeq
for c in lake lean sha256sum timeout python3 df; do command -v $c >/dev/null || { echo "$c ontbreekt"; exit 20; }; done
echo "=== omgeving $(date -u +%FT%TZ)"
echo "memory.max=$(cat /sys/fs/cgroup/memory.max)"; df -h /scratch . 2>/dev/null
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version; lake --version
echo "formal-conjectures HEAD-bestand: $(cat .git/HEAD 2>/dev/null)"
python3 -I -c "import json;m=json.load(open('lake-manifest.json'));[print('manifest',p['name'],p.get('rev')) for p in m['packages']]"
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
echo "cc80f1d6c45e59838775a20735d4d77df3bb0273a582ab26cfc2a1e6ca8d4591  FormalConjectures/ErdosProblems/535.lean" | sha256sum -c - || { echo "STOP: FC 535.lean wijkt af"; exit 30; }
echo "--- invoer"; (cd $F && sha256sum -c --strict kkeq.sha256) || { echo "STOP: invoer wijkt af"; exit 31; }
echo "=== 1 echt bestand bouwen: lake build FormalConjectures.ErdosProblems.«535»"
time timeout 1500 lake build 'FormalConjectures.ErdosProblems.«535»' 2>&1 | tail -5; echo "lake build exit ${PIPESTATUS[0]}"
run() { echo "=== $1"; s=$(date +%s%3N); timeout 900 lake env lean "$F/$1.lean" > "/checkq/out/kkeq-$1.txt" 2>&1; rc=$?
        echo "$1: exit $rc, $(( $(date +%s%3N) - s )) ms"; cat "/checkq/out/kkeq-$1.txt"; }
for t in LosPow LosNoPos LosNoCoprime EqKK535 NegEqPow NegEqNoPos NegEqNoCoprime; do run $t; done
echo "=== klaar $(date -u +%FT%TZ)"
