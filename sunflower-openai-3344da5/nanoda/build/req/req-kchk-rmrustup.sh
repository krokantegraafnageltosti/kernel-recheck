set -u
echo 'Script sha256: e441ae332e8fa6ac8ffed43af972660602a8c229dfb1f3c70768b32233f984db  /buildq/files/kchk3/kchk-rmrustup.sh'
echo 'e441ae332e8fa6ac8ffed43af972660602a8c229dfb1f3c70768b32233f984db  /buildq/files/kchk3/kchk-rmrustup.sh' | sha256sum -c - || exit 30
exec bash /buildq/files/kchk3/kchk-rmrustup.sh 2>&1
