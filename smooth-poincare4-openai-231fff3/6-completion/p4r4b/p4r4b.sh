#!/usr/bin/env bash
# p4r4b: opruimen exports in /work/p4/k3 (ja van de eigenaar, na geslaagde stap 2-3 van p4r4). De build in /work/p4 blijft.
# Verwijdert alleen als de set *.ndjson onder /work/p4/k3 precies de vier verwachte bestanden zijn met de vastgelegde hashes.
# Exit: 0 klaar | 9 werkmap | 50 set wijkt af | 51 hash wijkt af | 52 kopie-hash | 53 verwijderen mislukt
set -uo pipefail
echo "start $(date -u +%FT%TZ)"; df -h /work | tail -1
declare -A EXP=(
 [/work/p4/k3/exp/thm.ndjson]=14982b941f1fd1dc97880ff74e5420acca35f452f1f92323193b9e766fe941ee
 [/work/p4/k3/exp/linka.ndjson]=63181ebae7a7abc2309a0886ececebf15157cf6f94fa7290085c43cff4b8032e
 [/work/p4/k3/exp/chal.ndjson]=34d39d2859e8f2e20517cc5e5773339115de756fd27f0f9d8e1f30462a154eec
 [/work/p4/k3/r2/exp/opg.ndjson]=3a48a375b82734fc9b84990e2426537ef10db322af3b09c79066874527d8e69a )
[ -d /work/p4/k3 ] || { echo "STOP: /work/p4/k3 ontbreekt"; exit 9; }
echo "kopie in de bouwer:"; sha256sum /work/p4/k3/b/own/LtsP4.lean
echo "54739180aae669fa36a02f89dd2e1748142bb8bfab8d85ae3743a08605d8bbff  /work/p4/k3/b/own/LtsP4.lean" | sha256sum -c || { echo "STOP: kopie"; exit 52; }
found=$(find /work/p4/k3 -name '*.ndjson' -type f | sort); want=$(printf '%s\n' "${!EXP[@]}" | sort)
echo "gevonden:"; echo "$found"
[ "$found" = "$want" ] || { echo "STOP: set exports wijkt af van de verwachte vier"; exit 50; }
for f in $want; do ls -l "$f"; h=$(sha256sum "$f" | cut -d' ' -f1); echo "$h  $f"
  [ "$h" = "${EXP[$f]}" ] || { echo "STOP: hash wijkt af: $f"; exit 51; }; done
echo "alle vier gelijk aan de vastgelegde hashes; verwijderen"
for f in $want; do rm -v -- "$f" || exit 53; done
echo "na:"; find /work/p4/k3 -name '*.ndjson' | wc -l; df -h /work | tail -1
echo "build blijft: $(ls -d /work/p4/src 2>/dev/null) ; olean-telling OAI: $(find /work/p4 -path '*OAI*' -name '*.olean' 2>/dev/null | wc -l)"
echo "einde $(date -u +%FT%TZ)"
