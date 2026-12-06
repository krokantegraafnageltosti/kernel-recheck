#!/bin/sh
# verzoek p4kB: poincare4 fase 3, deel B (stap 4-6 bouwerkant, eindhashes). Controleert de scripthash.
[ "$(sha256sum < /buildq/files/p4kb/p4kb.sh | cut -c1-64)" = "2ac6798424fe99ebf6e9ec22cd31955addd5bf654f422a89eda93fa42cf3db8d" ] || { echo "STOP: p4kb.sh wijkt af"; exit 30; }
exec bash /buildq/files/p4kb/p4kb.sh B
