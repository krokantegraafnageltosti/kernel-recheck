set -u
echo 'Script sha256: 5bdbedb7d01a9e38f87b77c90261db80fc7b61984d9e78777bb533a80a84cce9  /buildq/files/kkh/kkA.sh'
echo '5bdbedb7d01a9e38f87b77c90261db80fc7b61984d9e78777bb533a80a84cce9  /buildq/files/kkh/kkA.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 14400 bash /buildq/files/kkh/kkA.sh 2>&1
