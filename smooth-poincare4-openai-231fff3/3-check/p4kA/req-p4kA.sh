#!/bin/sh
# verzoek p4kA: poincare4 fase 3, deel A (stap 1-3). Controleert de scripthash en start daarna.
[ "$(sha256sum < /buildq/files/p4k/p4k.sh | cut -c1-64)" = "16d4a25fb9dcd80c8e212f76d5cc2419e9a73f1a925e5fc73fbb3a7c61cc12d0" ] || { echo "STOP: p4k.sh wijkt af"; exit 30; }
exec bash /buildq/files/p4k/p4k.sh A
