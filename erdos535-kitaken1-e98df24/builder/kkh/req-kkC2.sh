set -u
echo 'Script sha256: 4ff9b25c2f6db9cf6aa24f4186d919fc001b4f1c3767842c5954b8477ff23a8c  /buildq/files/kkh/kkC.sh'
echo '4ff9b25c2f6db9cf6aa24f4186d919fc001b4f1c3767842c5954b8477ff23a8c  /buildq/files/kkh/kkC.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 61200 bash /buildq/files/kkh/kkC.sh 2>&1
