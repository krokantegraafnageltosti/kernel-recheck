set -u
echo 'Script sha256: 356a0d7a480e965dec41acc86a10c3cfc50f4812e48aa8b195359db55956bf0d  /buildq/files/kchk/kchk-build.sh'
echo '356a0d7a480e965dec41acc86a10c3cfc50f4812e48aa8b195359db55956bf0d  /buildq/files/kchk/kchk-build.sh' | sha256sum -c - || exit 30
exec bash /buildq/files/kchk/kchk-build.sh 2>&1
