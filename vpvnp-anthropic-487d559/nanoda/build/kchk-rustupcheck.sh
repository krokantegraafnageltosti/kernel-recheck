#!/usr/bin/env bash
# kchk-rustupcheck.sh: draait in de BOUWER. Zoekt uit waar de cargo:rerun-if-env-changed-regels
# in blok 5 van kchk-build-r2.log vandaan komen (opdracht 2026-12-03, stap 2). Niets openbaars.
#
# a. strings op /work/kchk-nanoda/dl/rustup-init (dezelfde als in r2, sha256 vooraf gecontroleerd)
# b. namen van de proxyvariabelen (waarden gemaskeerd); namen van CC/CFLAGS/CARGO/RUST-variabelen
# c. rustup-init opnieuw, zelfde opdracht als r2 maar ZONDER tail, met RUSTUP_HOME/CARGO_HOME/TMPDIR
#    in een lege tijdelijke map onder /work; stdout en stderr in aparte bestanden (bewaard in
#    /buildq/out/kchk-rustupcheck/)
# d. sha256 van rustc en cargo (rustup-proxy's en echte toolchain-binaries) vers vs /work/kchk-nanoda
# e. tijdelijke map verwijderen; home-map ongewijzigd?
#
# Exitcodes: 0 klaar | 40 rustup-init ontbreekt of hash wijkt af | 41 rustup-init (vers) mislukt
#   42 kan niet naar /buildq/out | 43 tijdelijke map niet aan te maken
set -uo pipefail

B=/work/kchk-nanoda
RI=$B/dl/rustup-init
RI_SHA=b1c8cb14e30889e7e2999e6b69e62d9e9b9ffc0f4df8180564d306d9680e6c55
OUT=/buildq/out/kchk-rustupcheck
T=""

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cleanup() {
  rc=$?
  if [[ -n $T && $T == /work/kchk-rustupcheck.* && -d $T ]]; then
    echo "tijdelijke map verwijderen: $T ($(du -sh "$T" 2>/dev/null | cut -f1))"
    rm -rf -- "$T"; [[ -e $T ]] && echo "LET OP: $T bestaat nog" || echo "verwijderd"
  fi
  stamp "einde (exit $rc)"
}
trap cleanup EXIT

mkdir -p "$OUT" || fail "mkdir $OUT" 42
snap_home() { find "$HOME" -maxdepth 2 -printf '%p %s %T@\n' 2>/dev/null | sort; }
snap_home > "$OUT/home-voor.txt"

stamp "a. rustup-init: hash en strings"
[[ -f $RI ]] || fail "$RI ontbreekt" 40
sha256sum "$RI"
[[ $(sha256sum < "$RI" | cut -c1-64) == "$RI_SHA" ]] || fail "sha256 van rustup-init wijkt af van r2" 40
if command -v strings >/dev/null; then
  echo "strings: $(command -v strings) ($(strings --version | head -1))"
  S() { strings -a "$RI"; }
else
  echo "geen strings; grep -a als vervanging"
  S() { grep -aoE '[[:print:]]{4,}' "$RI"; }
fi
for pat in CRATE_CC_NO_DEFAULTS rerun-if-env-changed CC_ENABLE_DEBUG_OUTPUT OBJC_INCLUDE_PATH \
           'Rust is installed now' 'no default linker'; do
  n=$(S | grep -cF -- "$pat")
  echo "--- '$pat': $n string(s)"
  S | grep -F -- "$pat" | cut -c1-200 | head -5
done

stamp "b. omgevingsvariabelen (alleen namen)"
echo "proxy:"; env | grep -i '^[^=]*proxy[^=]*=' | sed 's/=.*/=<gemaskeerd>/' | sort
echo "CC/CFLAGS/CARGO/RUST/LD:"
env | grep -E '^[^=]*(CC|CFLAGS|CXX|CARGO|RUST|LD_)[^=]*=' | sed 's/=.*/=<gemaskeerd>/' | sort
echo "(einde lijst)"

stamp "c. rustup-init opnieuw, zonder tail"
T=$(mktemp -d /work/kchk-rustupcheck.XXXXXX) || fail "mktemp" 43
[[ -z $(ls -A "$T") ]] || fail "tijdelijke map niet leeg" 43
echo "tijdelijke map: $T"
mkdir -p "$T/tmp"
s=$(date +%s)
RUSTUP_HOME=$T/rustup CARGO_HOME=$T/cargo TMPDIR=$T/tmp \
  "$RI" -y --no-modify-path --profile minimal --default-toolchain stable \
  > "$OUT/rustup-init.stdout" 2> "$OUT/rustup-init.stderr" < /dev/null
rc=$?
echo "rustup-init: exit $rc na $(( $(date +%s) - s )) s"
for f in stdout stderr; do
  echo "--- $f: $(wc -l < "$OUT/rustup-init.$f") regels, sha256 $(sha256sum < "$OUT/rustup-init.$f" | cut -c1-64)"
  cat -v "$OUT/rustup-init.$f"
  echo "--- einde $f"
done
echo "--- cc-regels per stroom:"
for f in stdout stderr; do
  echo "$f: rerun-if-env-changed $(grep -c 'rerun-if-env-changed' "$OUT/rustup-init.$f"), '= None' $(grep -c ' = None$' "$OUT/rustup-init.$f")"
done
echo "--- stdout: regelnummer 'Rust is installed now' vs eerste cc-regel:"
grep -n 'Rust is installed now' "$OUT/rustup-init.stdout" | head -1
grep -n 'rerun-if-env-changed' "$OUT/rustup-init.stdout" | head -1
(( rc == 0 )) || fail "rustup-init (vers) mislukt" 41

stamp "d. sha256 rustc en cargo: vers vs /work/kchk-nanoda"
ls "$T/rustup/toolchains" "$B/rustup/toolchains"
"$T/cargo/bin/rustc" -V 2>&1 | sed 's/^/vers: /'
RUSTUP_HOME=$B/rustup CARGO_HOME=$B/cargo "$B/cargo/bin/rustc" -V 2>&1 | sed 's/^/r2:   /'
cmp_sha() {  # label vers r2
  local a b; a=$(sha256sum < "$2" 2>/dev/null | cut -c1-64); b=$(sha256sum < "$3" 2>/dev/null | cut -c1-64)
  printf '%-28s vers %s\n%-28s r2   %s  %s\n' "$1" "${a:-ONTBREEKT}" "" "${b:-ONTBREEKT}" \
    "$([[ -n $a && $a == "$b" ]] && echo GELIJK || echo VERSCHILLEND)"
}
cmp_sha "proxy cargo/bin/rustc" "$T/cargo/bin/rustc" "$B/cargo/bin/rustc"
cmp_sha "proxy cargo/bin/cargo" "$T/cargo/bin/cargo" "$B/cargo/bin/cargo"
cmp_sha "cargo/bin/rustup" "$T/cargo/bin/rustup" "$B/cargo/bin/rustup"
for tc in "$T"/rustup/toolchains/*/; do
  n=$(basename "$tc")
  for x in bin/rustc bin/cargo; do cmp_sha "$n/$x" "$tc/$x" "$B/rustup/toolchains/$n/$x"; done
  # ook de gedeelde bibliotheken van rustc (librustc_driver, libstd)
  for l in "$tc"/lib/*.so; do cmp_sha "$n/lib/$(basename "$l")" "$l" "$B/rustup/toolchains/$n/lib/$(basename "$l")"; done
done

stamp "e. home-map"
snap_home > "$OUT/home-na.txt"
if cmp -s "$OUT/home-voor.txt" "$OUT/home-na.txt"; then echo "home-map ongewijzigd"
else echo "home-map GEWIJZIGD:"; diff "$OUT/home-voor.txt" "$OUT/home-na.txt" | head -20; fi
echo "uitvoer in $OUT:"; ls -la "$OUT"
