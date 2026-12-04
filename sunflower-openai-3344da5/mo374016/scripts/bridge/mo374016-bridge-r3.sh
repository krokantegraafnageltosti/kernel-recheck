#!/usr/bin/env bash
# mo374016-bridge (ronde 3): brug erdosRadoSunflower -> main van statements/mo-374016.lean,
# in de bouwer. Hergebruikt /work/kc-sunflower-3344da5 (verse Lean 4.34.1, vertrouwde Mathlib
# d13f23b, gekopieerde OAI-.olean's) en haalt NIETS op: geen curl, git of lake.
# Alle Lean-aanroepen onder env -i zonder proxyvariabelen. Nieuw werk in $KC/mo374016-r3.
# Fase C (KernelAudit + leanchecker) alleen als DO_AUDIT=1.
set -uo pipefail
R=3; DO_AUDIT=1
KC=/work/kc-sunflower-3344da5
F=/buildq/files
TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; UT=$KC/untrusted
W=$KC/mo374016-r$R
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_LTS=7a12addd8a72fd2b259317975694ae52b035583f66e5c02d497a5b7a289cafaa
SHA_BRIDGE=2073be2895807855b15ccbda201c05fe3923c461496e4c0e9a4d7e8f49079d65
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $*"; exit "${2:-1}"; }
trap 'rc=$?; stamp "einde (exit $rc)"' EXIT
lean_() { env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
            LEAN_PATH="$1" LEAN_ABORT_ON_PANIC=1 "${@:2}"; }
snapshot() {
  (cd "$KC" && { find toolchain -type f -print0;
                 find trusted/.lake/packages -path '*/.lake/build/lib/lean/*' -type f -print0;
                 find trusted/.lake/build -type f -print0;
                 find "mo374016-r$R/trusted-out" -type f -print0;
                 find "mo374016-r$R" -maxdepth 1 -type f -print0; } | sort -z | xargs -0 sha256sum) > "$1"
  echo "snapshot $1: $(wc -l < "$1") bestanden, sha256 $(sha256sum < "$1" | cut -c1-64)"
}

stamp "0 controle hergebruikte werkmap $KC"
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
sha256sum "$TC/bin/lean" "$TC/bin/leanchecker"
[[ $(sha256sum < "$TC/bin/lean" | cut -c1-64) == "$SHA_LEAN" ]] || fail "lean wijkt af" 31
[[ $(sha256sum < "$TC/bin/leanchecker" | cut -c1-64) == "$SHA_LEANCHECKER" ]] || fail "leanchecker wijkt af" 31
lean_ "" "$TC/bin/lean" --version
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?) (HEAD-bestand gelezen)"
[[ $(sha256sum < "$KC/untrusted-oleans.sha256" | cut -c1-64) == "$SHA_UTLIST" ]] || fail "checksumlijst .olean's wijkt af" 32
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "gekopieerde .olean's veranderd" 32
echo "gekopieerde .olean's: ongewijzigd sinds run 2 ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
(cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" 34
echo "vertrouwde bestanden van run 3: ongewijzigd ($(wc -l < "$KC/run3-na.sha256") bestanden)"

stamp "1 nieuwe bestanden naar $W"
rm -rf "$W"; mkdir -p "$W/trusted-out" "$W/bridge-out"
cp "$F/mo374016-r$R-Lts374016.lean" "$W/Lts374016.lean"
cp "$F/mo374016-r$R-Bridge374016.lean" "$W/bridge-out/Bridge374016.lean"
cp "$KC/run3/KernelAudit.lean" "$W/KernelAudit.lean"
sha256sum "$W/Lts374016.lean" "$W/bridge-out/Bridge374016.lean" "$W/KernelAudit.lean"
[[ $(sha256sum < "$W/Lts374016.lean" | cut -c1-64) == "$SHA_LTS" ]] || fail "Lts374016.lean wijkt af" 33
[[ $(sha256sum < "$W/bridge-out/Bridge374016.lean" | cut -c1-64) == "$SHA_BRIDGE" ]] || fail "Bridge374016.lean wijkt af" 33
[[ $(sha256sum < "$W/KernelAudit.lean" | cut -c1-64) == "$SHA_KA" ]] || fail "KernelAudit.lean wijkt af van run 3" 33
LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

stamp "2 Lts374016 compileren (alleen Mathlib, vertrouwd)"
(cd "$W" && time lean_ "$LP" "$TC/bin/lean" -R . -o trusted-out/Lts374016.olean Lts374016.lean) || fail "Lts374016 compileert niet" 34
sha256sum "$W/trusted-out/Lts374016.olean"

stamp "B0 hashes vóór het compileren van de brug"
snapshot "$KC/mo374016-r$R-voor.sha256"
stamp "B1 brug compileren (laadt OAI met initializers)"
(cd "$W/bridge-out" && time timeout 1h env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
   LEAN_PATH="$LP:$UT/lib" LEAN_ABORT_ON_PANIC=1 \
   "$TC/bin/lean" -R . -o Bridge374016.olean Bridge374016.lean) 2>&1 | head -80
rcB1=${PIPESTATUS[0]}
echo "brug: exit $rcB1"
[[ -f $W/bridge-out/Bridge374016.olean ]] && sha256sum "$W/bridge-out/Bridge374016.olean"
stamp "B2 hashes na het compileren van de brug"
snapshot "$KC/mo374016-r$R-na.sha256"
diff "$KC/mo374016-r$R-voor.sha256" "$KC/mo374016-r$R-na.sha256" && echo "vertrouwde bestanden: ongewijzigd" \
  || fail "vertrouwde bestanden veranderd tijdens B1" 35
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "gekopieerde .olean's veranderd tijdens B1" 35
echo "gekopieerde .olean's: ongewijzigd"
[[ $rcB1 == 0 ]] || fail "brug compileert niet" 36
[[ $DO_AUDIT == 1 ]] || { stamp "KLAAR (zonder fase C)"; exit 0; }

stamp "C1 KernelAudit op Bridge374016.main tegen Lts374016.Statement (zonder initializers)"
(cd "$W" && time lean_ "$LP:$W/trusted-out:$UT/lib:$W/bridge-out" "$TC/bin/lean" --run KernelAudit.lean \
   Lts374016 Bridge374016 Lts374016.Statement Bridge374016.main \
   OAI Lemmata FixedPointTheorems Bridge374016 \
   --groups Bridge=Bridge374016 Sunflower=OAI.Combinatorics.Sunflower BorderVNP=OAI.Computability.BorderVNP \
            OAI-overig=OAI Lemmata=Lemmata FixedPointTheorems=FixedPointTheorems \
   --has OAI.Combinatorics.Sunflower.erdosRadoSunflower)
rcC1=$?
echo "KernelAudit: exit $rcC1"
stamp "C2 leanchecker Bridge374016 (zonder --fresh: alleen deze module, zonder initializers)"
time lean_ "$LP:$UT/lib:$W/bridge-out" "$TC/bin/leanchecker" Bridge374016
rcC2=$?
echo "leanchecker Bridge374016: exit $rcC2"
stamp "C3 controle: hashes na fase C"
sha256sum "$W/bridge-out/Bridge374016.olean"
(cd "$KC" && sha256sum -c --quiet "mo374016-r$R-na.sha256") && echo "vertrouwde bestanden: ongewijzigd"
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") && echo "gekopieerde .olean's: ongewijzigd"
stamp "samenvatting: B1=$rcB1 KernelAudit=$rcC1 leanchecker=$rcC2"
[[ $rcC1 == 0 && $rcC2 == 0 ]] || exit 37
