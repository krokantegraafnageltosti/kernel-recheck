#!/usr/bin/env bash
# kernelcheck-sunflower-3344da5 (run 4): leanchecker op alleen de brugmodule
# SunflowerBridge, in de bouwer. Hergebruikt /work/kc-sunflower-3344da5 van
# run 2/3 en haalt NIETS op: geen curl, geen git, geen lake. Alle Lean-aanroepen
# onder env -i zonder proxyvariabelen. leanchecker zonder --fresh keurt alleen
# de declaraties van SunflowerBridge opnieuw, bovenop de geïmporteerde omgeving
# (die is in run 2 met --fresh gekeurd).
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted
UT=$KC/untrusted
R3=$KC/run3
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_BRIDGE_SRC=ae334d5c79184726483aea8433a01fe9d30c690e226475d8742b2543268cbd83
SHA_BRIDGE_OLEAN=e8bc7f800e39235921dca7652243172e55b20e4522e09965ddff5540cc30903d
SHA_SNAP=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $*"; exit "${2:-1}"; }
trap 'rc=$?; stamp "einde (exit $rc)"' EXIT
lean_() { env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
            LEAN_PATH="$1" LEAN_ABORT_ON_PANIC=1 "${@:2}"; }

stamp "0 controle hergebruikte werkmap $KC"
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
sha256sum "$TC/bin/lean" "$TC/bin/leanchecker"
[[ $(sha256sum < "$TC/bin/lean" | cut -c1-64) == "$SHA_LEAN" ]] || fail "lean wijkt af" 31
[[ $(sha256sum < "$TC/bin/leanchecker" | cut -c1-64) == "$SHA_LEANCHECKER" ]] || fail "leanchecker wijkt af" 31
lean_ "" "$TC/bin/lean" --version
[[ $(sha256sum < "$KC/untrusted-oleans.sha256" | cut -c1-64) == "$SHA_UTLIST" ]] || fail "checksumlijst .olean's wijkt af" 32
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "gekopieerde .olean's veranderd" 32
echo "gekopieerde .olean's: ongewijzigd sinds run 2 ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
sha256sum "$R3/bridge-out/SunflowerBridge.lean" "$R3/bridge-out/SunflowerBridge.olean"
[[ $(sha256sum < "$R3/bridge-out/SunflowerBridge.lean" | cut -c1-64) == "$SHA_BRIDGE_SRC" ]] || fail "SunflowerBridge.lean wijkt af van run 3" 33
[[ $(sha256sum < "$R3/bridge-out/SunflowerBridge.olean" | cut -c1-64) == "$SHA_BRIDGE_OLEAN" ]] || fail "SunflowerBridge.olean wijkt af van run 3" 33
# vertrouwde bestanden tegen de snapshot van run 3 (na B1)
(cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" 34
[[ $(sha256sum < "$KC/run3-na.sha256" | cut -c1-64) == "$SHA_SNAP" ]] || fail "snapshotlijst run 3 wijkt af" 34
echo "vertrouwde bestanden: ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"

LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

stamp "1 leanchecker --help (ter documentatie)"
lean_ "" "$TC/bin/leanchecker" --help 2>&1 | head -30

stamp "2 leanchecker SunflowerBridge (zonder --fresh: alleen deze module)"
time lean_ "$LP:$UT/lib:$R3/bridge-out" "$TC/bin/leanchecker" SunflowerBridge
rc=$?
echo "leanchecker SunflowerBridge: exit $rc"

stamp "3 controle: hashes na leanchecker"
sha256sum "$R3/bridge-out/SunflowerBridge.olean"
(cd "$KC" && sha256sum -c --quiet run3-na.sha256) && echo "vertrouwde bestanden: ongewijzigd"
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") && echo "gekopieerde .olean's: ongewijzigd"
stamp "samenvatting: leanchecker=$rc"
exit $rc
