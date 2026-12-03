#!/usr/bin/env bash
# kchk-rmrustup.sh: BOUWER. Verwijdert /home/node/.rustup, die per ongeluk door kchk-rustupcheck
# (2026-12-03 12:05Z) is aangemaakt. Eerst kijken; alleen verwijderen als het een gewone map is,
# kleiner dan 10 MB, zonder toolchains/ (dus niet een echte, oudere rustup-installatie).
set -uo pipefail
D=/home/node/.rustup
echo "== voor"; ls -la /home/node | grep -E 'rustup|cargo' || true
[[ -e $D ]] || { echo "bestaat niet; niets te doen"; exit 0; }
[[ -d $D && ! -L $D ]] || { echo "STOP: geen gewone map"; exit 50; }
stat -c '%n %y %s' "$D"; find "$D" -maxdepth 3 -printf '%p %s %TY-%Tm-%Td %TH:%TM\n'
kb=$(du -sk "$D" | cut -f1); echo "grootte: ${kb} kB"
(( kb < 10240 )) || { echo "STOP: groter dan 10 MB"; exit 51; }
[[ ! -e $D/toolchains ]] || [[ -z $(ls -A "$D/toolchains") ]] || { echo "STOP: bevat toolchains"; exit 52; }
rm -rf -- "$D" && echo "verwijderd"
echo "== na"; ls -la /home/node | grep -E 'rustup|cargo' || echo "geen .rustup/.cargo in home"
