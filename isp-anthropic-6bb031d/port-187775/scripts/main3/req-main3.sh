set -u
echo "verzoek ispA-main3 $(date -u +%FT%TZ)"
got=$(sha256sum < /checkq/files/ispA/ispA.sh | cut -c1-64)
[ "$got" = "2d185b13025c571ad6b1b6cc6440b918e9f3e6e3f757934eb76694d132fe659e" ] || { echo "STOP: script-hash $got"; exit 30; }
echo "Script sha256 $got"
bash /checkq/files/ispA/ispA.sh main
