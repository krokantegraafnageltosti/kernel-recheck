set -u
echo 'Script sha256: 87a1a3dc105f96077b76944049e29b8c2a6e4d0593c8071374c592ffbf4e3b12  /buildq/files/n374016/n374016.sh'
echo '87a1a3dc105f96077b76944049e29b8c2a6e4d0593c8071374c592ffbf4e3b12  /buildq/files/n374016/n374016.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 12600 bash /buildq/files/n374016/n374016.sh 2>&1
