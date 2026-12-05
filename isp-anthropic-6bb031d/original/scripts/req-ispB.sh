#!/bin/sh
# spoor B: proef, en alleen bij exit 0 de hoofdstap (opdracht 2026-12-05)
[ "$(sha256sum < /buildq/files/ispB/ispB.sh | cut -c1-64)" = "72ab937f78ee5d6fde9c717378900719b0dc1500e01cf218d92513fa4d1f098e" ] || { echo "STOP: ispB.sh wijkt af"; exit 30; }
bash /buildq/files/ispB/ispB.sh proef > /buildq/out/ispB-proef.log 2>&1; rc=$?
echo "proef exit $rc"
[ $rc -eq 0 ] || exit $rc
bash /buildq/files/ispB/ispB.sh main
