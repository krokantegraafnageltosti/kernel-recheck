set -u
echo 'Script sha256: 71b725099acdb0848cd125482da30dce5439a3e514a0e90f29caec7a80d35b73  /buildq/files/z1/z1.sh'
echo '71b725099acdb0848cd125482da30dce5439a3e514a0e90f29caec7a80d35b73  /buildq/files/z1/z1.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 15600 bash /buildq/files/z1/z1.sh 2>&1
