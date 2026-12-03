#!/usr/bin/env bash
set -uo pipefail
Q=/checkq/files/vpvnp; B=/scratch/vpvnp-487d559/build/lib/lean
FC=/work/open-math-agents/.oma/formal-conjectures; TC=$Q/lean-4.33.1-linux
W=/scratch/kchk-probe; rm -rf "$W"; mkdir -p "$W/home"
echo "Probe sha256: $(sha256sum /checkq/files/kchk4/Probe.lean)"
LP=$B; for p in "$FC"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
cd "$W" && cp /checkq/files/kchk4/Probe.lean .
s=$(date +%s%3N); env -i HOME="$W/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_PATH="$LP" "$TC/bin/lean" Probe.lean > out.txt 2> time.err
rc=$?; echo "lean exit $rc na $(( $(date +%s%3N) - s )) ms"; cat out.txt; head -20 time.err
