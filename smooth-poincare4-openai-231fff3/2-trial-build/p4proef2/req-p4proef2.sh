#!/bin/sh
# verzoek p4proef2: controleert de scripthash en start daarna
[ "$(sha256sum < /buildq/files/p4b/p4proef2.sh | cut -c1-64)" = "5fadf02691db03fc9c85296f5c5200cf18d0db5a2a33cc91ff2f483adbd4fbc6" ] || { echo "STOP: p4proef2.sh wijkt af"; exit 30; }
exec bash /buildq/files/p4b/p4proef2.sh
