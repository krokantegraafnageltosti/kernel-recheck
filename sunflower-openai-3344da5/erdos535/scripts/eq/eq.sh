#!/usr/bin/env bash
# e535eq: gelijkheid formal-conjectures 535 (echt bestand) met kopie van Lts535; in de CHECKER.
set -uo pipefail
cd /work/open-math-agents/.oma/formal-conjectures || exit 9
F=/checkq/files/e535eq
echo "=== omgeving $(date -u +%FT%TZ)"
echo "memory.max=$(cat /sys/fs/cgroup/memory.max)"
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version; lake --version
echo "formal-conjectures HEAD-bestand: $(cat .git/HEAD 2>/dev/null)"
python3 -I -c "import json;m=json.load(open('lake-manifest.json'));[print('manifest',p['name'],p.get('rev')) for p in m['packages']]"
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
sha256sum FormalConjectures/ErdosProblems/535.lean
echo "--- invoer"; (cd $F && sha256sum *.lean)
echo "=== 1 echt bestand bouwen: lake build FormalConjectures.ErdosProblems.«535»"
time timeout 1500 lake build 'FormalConjectures.ErdosProblems.«535»' 2>&1 | tail -30; echo "lake build exit ${PIPESTATUS[0]}"
for t in Eq535 Neg535r2 Neg535f4; do
  echo "=== 2 $t"
  time timeout 900 lake env lean $F/$t.lean 2>&1 | head -60; echo "$t: exit ${PIPESTATUS[0]}"
done
echo "=== klaar $(date -u +%FT%TZ)"
