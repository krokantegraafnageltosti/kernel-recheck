#!/usr/bin/env bash
# prep-vpvnp.sh: draait in MIJN container, niet in de checker. Haalt alleen gegevens op
# (toolchain-release, git archive) en zet alles klaar in /checkq/files/vpvnp. Voert niets
# uit wat van Anthropic komt. Schrijft de verzoeken naar /work/tmp/vpvnp/req/ (nog niet in de wachtrij).
set -euo pipefail
# `prep-vpvnp.sh own`: alleen de eigen bestanden (nieuwe brugronde) opnieuw; de rest blijft staan.
ONLY_OWN=0; [[ ${1:-} == own ]] && ONLY_OWN=1
T=/work/tmp/vpvnp; Q=/checkq/files/vpvnp; REPO=/work/ext/anthropic-formal-math
FC=/work/open-math-agents/.oma/formal-conjectures
COMMIT=487d55985d80f85f6b749248c513ec43eae38336
TREE=b076b4b081298c4e909bac3f87f0e4462d1fb2cb          # git rev-parse 487d559:vp-vnp
TC_URL=https://github.com/leanprover/lean4/releases/download/v4.33.1/lean-4.33.1-linux.tar.zst
TC_SHA=890afd185370f85666025b883914ab4f4b339136f8c96167b69cfb62aecaf235   # GitHub-digest, opgevraagd 2026-12-02

if (( ! ONLY_OWN )); then
avail=$(df -BG --output=avail /checkq | tail -1 | tr -dc 0-9)
(( avail >= 10 )) || { echo "maar $avail GB vrij op /checkq; nodig ±4 GB nu en ±2 GB voor de build"; exit 1; }
[[ $(git -C "$REPO" rev-parse HEAD) == "$COMMIT" && $(git -C "$REPO" rev-parse HEAD:vp-vnp) == "$TREE" ]]

rm -rf "$Q"; mkdir -p "$Q/src" "$Q/own"
git -C "$REPO" archive "$COMMIT" vp-vnp | tar -x -C "$Q/src" --strip-components=1
rm -f "$Q/src/paper.pdf"

curl -fsSL --retry 3 -o "$T/lean.tar.zst" "$TC_URL"
echo "$TC_SHA  $T/lean.tar.zst" | sha256sum -c -
tar --use-compress-program=zstd -xf "$T/lean.tar.zst" -C "$Q/"
rm -f "$T/lean.tar.zst"
fi
rm -rf "$Q/own"; mkdir -p "$Q/own"
cp "$T"/{LtsChallenge,PermChallenge,LtsBridge,LtsBridgeMain,AxiomsReport,KernelAudit}.lean "$Q/own/"

lst() { (cd "$1" && find . -type f ! -name '*.hash' ! -name '*.trace' ! -name '*.ilean' -print0 | sort -z | xargs -0 sha256sum); }
lst "$Q/own" > "$T/own.sha256"
if (( ! ONLY_OWN )); then
lst "$Q/src" > "$T/src.sha256"
lst "$Q/lean-4.33.1-linux" > "$T/toolchain.sha256"
(cd "$FC/.lake/packages" && find . -path '*/.lake/build/lib/lean/*' -type f \
   \( -name '*.olean' -o -name '*.olean.private' -o -name '*.olean.server' -o -name '*.ir' \) -print0 \
   | sort -z | xargs -0 sha256sum) > "$T/deps.sha256"
grep -q '/mathlib/.lake/build/lib/lean/Mathlib.olean$' "$T/deps.sha256"
fi
cp "$T"/{src,own,toolchain,deps}.sha256 "$Q/"

sha() { sha256sum < "$T/$1" | cut -c1-64; }
sed -e "s/@SRC_LIST_SHA@/$(sha src.sha256)/" -e "s/@OWN_LIST_SHA@/$(sha own.sha256)/" \
    -e "s/@TC_LIST_SHA@/$(sha toolchain.sha256)/" -e "s/@DEPS_LIST_SHA@/$(sha deps.sha256)/" \
    "$T/vpvnp.sh" > "$Q/vpvnp.sh"
S=$(sha256sum < "$Q/vpvnp.sh" | cut -c1-64)
mkdir -p "$T/req"
req() { printf '%s\n' 'set -u' "echo '$S  $Q/vpvnp.sh' | sha256sum -c - || exit 30" \
          "exec bash $Q/vpvnp.sh $* 2>&1" > "$T/req/$1.sh"; }
req build Statement LtsChallenge; mv "$T/req/build.sh" "$T/req/vpvnp-a1.sh"
req bridge;                       mv "$T/req/bridge.sh" "$T/req/vpvnp-b.sh"
req build Solution;               mv "$T/req/build.sh" "$T/req/vpvnp-a2.sh"
req check;                        mv "$T/req/check.sh" "$T/req/vpvnp-c.sh"
echo "vpvnp.sh sha256 $S"; wc -l "$T"/*.sha256; du -sh "$Q"; df -h /checkq | tail -1
