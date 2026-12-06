#!/bin/sh
# verzoek p4proef: controleert de scripthash en start daarna
[ "$(sha256sum < /buildq/files/p4/p4proef.sh | cut -c1-64)" = "87123f26a767660bd76ff69491f6663a03a1a6adeb3b9c80e17a3b075c8d671c" ] || { echo "STOP: p4proef.sh wijkt af"; exit 30; }
exec bash /buildq/files/p4/p4proef.sh
