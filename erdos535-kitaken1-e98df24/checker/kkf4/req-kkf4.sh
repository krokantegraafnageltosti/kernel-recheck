set -u
echo 'Script sha256: 66cdd0d00eb77b56613ca2c609d7ba31404b5aa9afc6204c7828ad44e964da51  /checkq/files/kkf4/kkf4.sh'
echo '66cdd0d00eb77b56613ca2c609d7ba31404b5aa9afc6204c7828ad44e964da51  /checkq/files/kkf4/kkf4.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 3600 bash /checkq/files/kkf4/kkf4.sh 2>&1
