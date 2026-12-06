#!/bin/sh
[ "$(sha256sum < /buildq/files/p4/p4diag.sh | cut -c1-64)" = "76eb9f987f0071604167dbd00aa432d6583a4d8b0ac552476f8077f644790a82" ] || { echo "STOP: p4diag.sh wijkt af"; exit 30; }
exec bash /buildq/files/p4/p4diag.sh
