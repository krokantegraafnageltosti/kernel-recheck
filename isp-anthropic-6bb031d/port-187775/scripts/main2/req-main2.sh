set -u
echo "verzoek ispA-main2 $(date -u +%FT%TZ)"
got=$(sha256sum < /checkq/files/ispA/ispA.sh | cut -c1-64)
[ "$got" = "be39ae654c99986a45627d7d3f0348d177bec77f017e0cddb8fb7d40efdb3056" ] || { echo "STOP: script-hash $got"; exit 30; }
echo "Script sha256 $got"
bash /checkq/files/ispA/ispA.sh main
