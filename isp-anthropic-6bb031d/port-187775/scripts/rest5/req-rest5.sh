set -u
echo "verzoek ispA-rest5 $(date -u +%FT%TZ)"
got=$(sha256sum < /checkq/files/ispA/ispA5.sh | cut -c1-64)
[ "$got" = "8dc6be2534a48a83069ee54015ee89265c1e5de90f86738af228b2a96d5e9099" ] || { echo "STOP: script-hash $got"; exit 30; }
echo "Script sha256 $got"
bash /checkq/files/ispA/ispA5.sh rest
