set -u
echo 'c0212fc87c1b236166cb74ecdfd8b066a453a367d2054cac49f318835cf2a2a5  /checkq/files/vpvnp/vpvnp.sh' | sha256sum -c - || exit 30
exec bash /checkq/files/vpvnp/vpvnp.sh check 2>&1
