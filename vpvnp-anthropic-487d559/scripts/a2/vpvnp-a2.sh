set -u
echo 'c8ec1c1816e44cd562efda02ac288fd0e777a4bcc36fb0c9c1e63bfa7507f3b7  /checkq/files/vpvnp/vpvnp.sh' | sha256sum -c - || exit 30
exec bash /checkq/files/vpvnp/vpvnp.sh build Solution 2>&1
