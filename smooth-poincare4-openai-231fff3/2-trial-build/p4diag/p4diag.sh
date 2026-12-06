#!/usr/bin/env bash
# p4diag.sh: diagnose waarom P4NegStmt (import Mathlib.Logic.Basic) faalde. Alleen lezen, geen netwerk, niets verwijderd.
set -uo pipefail
KC=/work/kc-sunflower-3344da5; TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; W=/work/p4
ML=$TR/.lake/packages/mathlib
LEANENV=(env -i HOME=/nonexistent PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_ABORT_ON_PANIC=1)
echo "== 1 bron en olean in de vertrouwde Mathlib-map"
ls -la "$ML/Mathlib/Logic/Basic.lean" 2>&1
ls -la "$ML/.lake/build/lib/lean/Mathlib/Logic/Basic.olean" 2>&1
ls -ld "$ML/.lake/build/lib/lean/Mathlib/Logic" 2>&1
ls "$ML/.lake/build/lib/lean/Mathlib/Logic/" 2>&1 | head -30
echo "Mathlib.olean: $(ls -la "$ML/.lake/build/lib/lean/Mathlib.olean" 2>&1)"
echo "aantal .olean onder mathlib/.lake/build/lib/lean: $(find "$ML/.lake/build/lib/lean" -name '*.olean' 2>/dev/null | wc -l)"
echo "aantal .lean onder mathlib/Mathlib: $(find "$ML/Mathlib" -name '*.lean' 2>/dev/null | wc -l)"
echo "== 2 bestaat de module in de git-boom van d13f23b?"
git -c protocol.allow=never -C "$ML" rev-parse HEAD 2>&1
git -c protocol.allow=never -C "$ML" ls-tree HEAD -- Mathlib/Logic/Basic.lean 2>&1
git -c protocol.allow=never -C "$ML" ls-tree --name-only HEAD -- Mathlib/Logic/ 2>&1 | head -30
git -c protocol.allow=never -C "$ML" status --porcelain -- Mathlib/Logic 2>&1 | head
echo "== 3 overal in de zonnebloemmap gezocht naar Logic/Basic.*"
find "$KC" -path '*Mathlib/Logic/Basic.*' 2>/dev/null | head -20
echo "== 4 zelfde in de kopie /work/p4/proj"
ls -la "$W/proj/.lake/packages/mathlib/Mathlib/Logic/Basic.lean" "$W/proj/.lake/packages/mathlib/.lake/build/lib/lean/Mathlib/Logic/Basic.olean" 2>&1
grep -c 'Mathlib/Logic/Basic' "$W/state/kc-meta-ref.txt" 2>&1; grep 'mathlib/.lake/build/lib/lean/Mathlib/Logic/Basic\.' "$W/state/kc-meta-ref.txt" 2>&1 | head
echo "== 5 Mathlib.lean: importeert die Mathlib.Logic.Basic?"
grep -n '^import Mathlib.Logic.Basic$' "$ML/Mathlib.lean" 2>&1
echo "== 6 zoekpad zoals in p4proef (kale lean, LEAN_PATH, werkmap /work/p4/own)"
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
echo "$LP" | tr ':' '\n' | while read -r d; do printf '  %-95s %s\n' "$d" "$( [[ -d $d ]] && echo bestaat || echo ONTBREEKT)"; done
T=$(mktemp -d /work/p4diag.XXXX); cd "$T"
for imp in Mathlib.Logic.Basic Mathlib Mathlib.Order.Basic; do
  printf 'import %s\ndef P4Diag.x : Prop := ∀ n : ℕ, n + 0 = n\n' "$imp" > D.lean
  s=$(date +%s); "${LEANENV[@]}" LEAN_PATH="$LP" "$TC/bin/lean" D.lean > out.txt 2>&1; rc=$?
  echo "--- import $imp: exit $rc, $(( $(date +%s) - s )) s"; head -c 600 out.txt; echo
done
echo "== 7 lake env in de kopie (eigen lakefile.toml, alleen Mathlib)"
(cd "$W/proj" && "${LEANENV[@]}" "$TC/bin/lake" env printenv LEAN_PATH) 2>&1 | tr ':' '\n'
cd /; rm -rf "$T"
echo "== klaar"
