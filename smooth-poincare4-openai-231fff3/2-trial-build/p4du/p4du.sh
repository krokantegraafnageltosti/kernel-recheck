#!/usr/bin/env bash
# p4du.sh: waaruit bestaat /work/p4? Alleen lezen.
W=/work/p4
du -sh --apparent-size "$W" ; du -sh "$W"
du -xh -d1 "$W" | sort -h
du -xh -d1 "$W/src/math" "$W/proj" "$W/proj/.lake" 2>/dev/null | sort -h
du -xh -d1 "$W/proj/.lake/packages" | sort -h
for p in "$W"/proj/.lake/packages/*; do printf '%s\tbuild %s\tgit %s\n' "$(basename "$p")" "$(du -sh "$p/.lake" 2>/dev/null | cut -f1)" "$(du -sh "$p/.git" 2>/dev/null | cut -f1)"; done
du -sh "$W/proj/.lake/packages/mathlib/.lake/build/lib/lean" "$W/proj/.lake/packages/mathlib/.lake/build/ir" 2>/dev/null
echo "hardlinks met de zonnebloemmap? linkaantal Mathlib.olean in de kopie: $(stat -c %h "$W/proj/.lake/packages/mathlib/.lake/build/lib/lean/Mathlib.olean")"
ls -la "$W" "$W/olean" "$W/own" "$W/logs"
