set -u
echo 'Script sha256: 2149d06df2173c186742116753309c0477bde89f63ea607330b996fe9f7b1ec2  /buildq/files/n535/n535.sh'
echo '2149d06df2173c186742116753309c0477bde89f63ea607330b996fe9f7b1ec2  /buildq/files/n535/n535.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 12600 bash /buildq/files/n535/n535.sh 2>&1
