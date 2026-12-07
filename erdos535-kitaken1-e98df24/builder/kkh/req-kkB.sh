set -u
echo 'Script sha256: 19c42cdbd7ff4aff13d6d116b3b59078190c2bc169b27d09bfa2a713663d4cdd  /buildq/files/kkh/kkB.sh'
echo '19c42cdbd7ff4aff13d6d116b3b59078190c2bc169b27d09bfa2a713663d4cdd  /buildq/files/kkh/kkB.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 28800 bash /buildq/files/kkh/kkB.sh 2>&1
