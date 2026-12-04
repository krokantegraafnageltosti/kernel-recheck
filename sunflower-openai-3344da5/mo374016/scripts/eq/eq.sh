#!/usr/bin/env bash
# mo374eq: gelijkheid statements/mo-374016.lean (echt bestand, upstream/main 0f5492f2c7) met kopie van Lts374016; in de CHECKER.
set -uo pipefail
cd /work/open-math-agents/.oma/formal-conjectures || exit 9
F=/checkq/files/mo374eq
S=/scratch/mo374eq
echo "=== omgeving $(date -u +%FT%TZ)"
echo "memory.max=$(cat /sys/fs/cgroup/memory.max)"
echo "lean-toolchain: $(cat lean-toolchain)"; lean --version; lake --version
python3 -I -c "import json;m=json.load(open('lake-manifest.json'));[print('manifest',p['name'],p.get('rev')) for p in m['packages']]"
echo "mathlib .git/HEAD: $(cat .lake/packages/mathlib/.git/HEAD 2>/dev/null || echo '(geen)')"
echo "--- invoer"; (cd $F && sha256sum -c SUMS) || { echo "STOP: invoer wijkt af"; exit 30; }
rm -rf "$S"; mkdir -p "$S/src" "$S/olean" || exit 31
cp $F/Stmt374016.lean "$S/src/"
echo "=== 1 echt bestand compileren als module Stmt374016"
time timeout 900 lake env lean -R "$S/src" -o "$S/olean/Stmt374016.olean" "$S/src/Stmt374016.lean" 2>&1 | head -30; echo "Stmt374016 exit ${PIPESTATUS[0]}"
sha256sum "$S/src/Stmt374016.lean" "$S/olean/Stmt374016.olean"
for t in Eq374016 NegR2 NegI2; do
  echo "=== 2 $t"
  time timeout 900 lake env bash -c 'LEAN_PATH="$LEAN_PATH:'"$S"'/olean" exec lean "$0"' "$F/$t.lean" 2>&1 | head -60; echo "$t: exit ${PIPESTATUS[0]}"
done
echo "=== klaar $(date -u +%FT%TZ)"
