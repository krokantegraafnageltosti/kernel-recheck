#!/bin/sh
[ "$(sha256sum < /buildq/files/p4/p4du.sh | cut -c1-64)" = "8fe3cc8657a09cc329864c83a61d97b0b77015de81ac841e540bc9fc0efe1f11" ] || { echo "STOP: p4du.sh wijkt af"; exit 30; }
exec bash /buildq/files/p4/p4du.sh
