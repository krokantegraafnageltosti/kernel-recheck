#!/usr/bin/env bash
# prep-kchk.sh: draait in MIJN container. Maakt alleen archives en hashes (git archive); voert niets
# van anderen uit. Zet de invoer klaar in /buildq/files/kchk en /checkq/files/kchk en schrijft de
# verzoeken naar /work/tmp/kchk/req/ (nog NIET in de wachtrij).
set -euo pipefail
T=/work/tmp/kchk; S=/work/tmp/kchk-src
NANODA_COMMIT=7aa17cf6d5aca6a298db935f5a317076db2d1e25
L4E_COMMIT=15f6055e299ad5b89345e533cc2192f4cc00f659     # tag v4.33.0
BQ=/buildq/files/kchk; CQ=/checkq/files/kchk

[[ $(git -C "$S/ammkrn_nanoda_lib" rev-parse "$NANODA_COMMIT^{commit}") == "$NANODA_COMMIT" ]]
[[ $(git -C "$S/leanprover_lean4export" rev-parse "v4.33.0^{commit}") == "$L4E_COMMIT" ]]

rm -rf "$BQ" "$CQ"; mkdir -p "$BQ/tests" "$CQ"
git -C "$S/ammkrn_nanoda_lib" archive --format=tar "$NANODA_COMMIT" > "$BQ/nanoda_lib-7aa17cf.tar"
git -C "$S/leanprover_lean4export" archive --format=tar "$L4E_COMMIT" > "$CQ/lean4export-15f6055.tar"
tar -xOf "$BQ/nanoda_lib-7aa17cf.tar" Cargo.lock > "$T/Cargo.lock-7aa17cf"
tar -tf "$CQ/lean4export-15f6055.tar" | grep -qx lakefile.toml

cp "$T"/tests/{pos-def,neg-typemismatch,neg-axiom,info-spoof94,ProjFromProp}.ndjson "$BQ/tests/"
(cd "$BQ/tests" && sha256sum ./*.ndjson) > "$BQ/tests.sha256"
cp "$T/Neg.lean" "$T/axscan.sh" "$CQ/"
(cd "$CQ" && sha256sum lean4export-15f6055.tar Neg.lean axscan.sh) > "$T/kchk.sha256"; cp "$T/kchk.sha256" "$CQ/"

sha() { sha256sum < "$1" | cut -c1-64; }
sed -e "s/@SRC_TAR_SHA@/$(sha "$BQ/nanoda_lib-7aa17cf.tar")/" \
    -e "s/@CARGO_LOCK_SHA@/$(sha "$T/Cargo.lock-7aa17cf")/" \
    -e "s/@TESTS_LIST_SHA@/$(sha "$BQ/tests.sha256")/" "$T/kchk-build.sh" > "$BQ/kchk-build.sh"
sed -e "s/@KCHK_LIST_SHA@/$(sha "$T/kchk.sha256")/" "$T/kchk-check.sh" > "$CQ/kchk-check.sh"
! grep -n '@[A-Z_]*@' "$BQ/kchk-build.sh" "$CQ/kchk-check.sh"
bash -n "$BQ/kchk-build.sh"; bash -n "$CQ/kchk-check.sh"

mkdir -p "$T/req"
SB=$(sha "$BQ/kchk-build.sh"); SC=$(sha "$CQ/kchk-check.sh")
printf '%s\n' 'set -u' "echo 'Script sha256: $SB  $BQ/kchk-build.sh'" \
  "echo '$SB  $BQ/kchk-build.sh' | sha256sum -c - || exit 30" "exec bash $BQ/kchk-build.sh 2>&1" > "$T/req/kchk-build.sh"
printf '%s\n' 'set -u' "echo 'Script sha256: $SC  $CQ/kchk-check.sh'" \
  "echo '$SC  $CQ/kchk-check.sh' | sha256sum -c - || exit 30" "exec bash $CQ/kchk-check.sh 2>&1" > "$T/req/kchk-proef.sh"

echo "nanoda tar      $(sha "$BQ/nanoda_lib-7aa17cf.tar")"
echo "Cargo.lock      $(sha "$T/Cargo.lock-7aa17cf")"
echo "lean4export tar $(sha "$CQ/lean4export-15f6055.tar")"
echo "tests.sha256    $(sha "$BQ/tests.sha256")"
echo "kchk.sha256     $(sha "$T/kchk.sha256")"
echo "kchk-build.sh   $SB"
echo "kchk-check.sh   $SC"
du -sh "$BQ" "$CQ"; df -h /checkq | tail -1
