set -u
echo "verzoek ispA-rest4 $(date -u +%FT%TZ)"
got=$(sha256sum < /checkq/files/ispA/ispA4.sh | cut -c1-64)
[ "$got" = "66af569e1ee7b1c0fc409ae7de45fcb11e9afd69d5deb725eaa19cf6473436db" ] || { echo "STOP: script-hash $got"; exit 30; }
echo "Script sha256 $got"
bash /checkq/files/ispA/ispA4.sh rest
