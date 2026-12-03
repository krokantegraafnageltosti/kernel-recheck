set -u
echo 'Script sha256: 9fcce9ca15e1f2b23c9332df28e348465136e7093e713075ec03a9186d129c11  /checkq/files/kchk/kchk-check.sh'
echo '9fcce9ca15e1f2b23c9332df28e348465136e7093e713075ec03a9186d129c11  /checkq/files/kchk/kchk-check.sh' | sha256sum -c - || exit 30
exec bash /checkq/files/kchk/kchk-check.sh 2>&1
