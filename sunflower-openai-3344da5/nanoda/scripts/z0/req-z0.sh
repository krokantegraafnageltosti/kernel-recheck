set -u
echo 'Script sha256: 868c7b9da8320626965e1b3eaf2267b2c6a7d8fc8cbe56e5e7dba3d789d493f4  /buildq/files/z0/z0.sh'
echo '868c7b9da8320626965e1b3eaf2267b2c6a7d8fc8cbe56e5e7dba3d789d493f4  /buildq/files/z0/z0.sh' | sha256sum -c - || exit 30
exec timeout --signal=TERM --kill-after=60 2700 bash /buildq/files/z0/z0.sh 2>&1
