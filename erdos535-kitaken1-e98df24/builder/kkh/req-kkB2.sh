set -u
echo 'Script sha256: ac34ad695083fa34d7fc6a4f3188592973ca5f746c1f7c07f532fc6a5428140c  /buildq/files/kkh/kkB.sh'
echo 'ac34ad695083fa34d7fc6a4f3188592973ca5f746c1f7c07f532fc6a5428140c  /buildq/files/kkh/kkB.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 28800 bash /buildq/files/kkh/kkB.sh 2>&1
