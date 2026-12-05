set -u
echo "verzoek ispA-proef $(date -u +%FT%TZ)"
got=$(sha256sum < /checkq/files/ispA/ispA.sh | cut -c1-64)
[ "$got" = "e6c6f17fe37c8a5be9cab63bdbfff4f0e0580f9616b2723d780fd1c3db73aaf5" ] || { echo "STOP: script-hash $got"; exit 30; }
echo "Script sha256 $got"
bash /checkq/files/ispA/ispA.sh proef
