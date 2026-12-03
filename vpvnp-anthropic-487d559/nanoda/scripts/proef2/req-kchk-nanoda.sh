set -u
echo 'Script sha256: acc3523807141cf29cfeccd37a68fc858d802ef7637f38ebe489c9d6afba3c79  /checkq/files/kchk2/kchk-nanoda.sh'
echo 'acc3523807141cf29cfeccd37a68fc858d802ef7637f38ebe489c9d6afba3c79  /checkq/files/kchk2/kchk-nanoda.sh' | sha256sum -c - || exit 30
exec bash /checkq/files/kchk2/kchk-nanoda.sh 2>&1
