set -u
echo 'Script sha256: 925cf8bd200f46a15f104d3e4b458d22bc129dc239a3ebdcba43abe265bec88c  /checkq/files/kchk3/kchk-main.sh'
echo '925cf8bd200f46a15f104d3e4b458d22bc129dc239a3ebdcba43abe265bec88c  /checkq/files/kchk3/kchk-main.sh' | sha256sum -c - || exit 30
exec bash /checkq/files/kchk3/kchk-main.sh 2>&1
