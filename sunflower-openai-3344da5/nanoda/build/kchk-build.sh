#!/usr/bin/env bash
# kchk-build.sh: bouwt nanoda_lib @ 7aa17cf in de BOUWER (netwerk via proxy, geen tokens).
# Proefstap van de onafhankelijke kernelcontrole van VP != VNP (anthropics/formal-math @ 487d559).
#
# - Alles van Rust staat onder /work/kchk-nanoda (de nvme). Niets in de home-map van de container.
# - Rust via rustup-init van static.rust-lang.org (sha256 gelogd en tegen het .sha256-bestand
#   gecontroleerd); crates via index.crates.io / static.crates.io, gecontroleerd tegen Cargo.lock.
# - cargo build --release --locked, daarna cargo test --release --locked.
# - Rooktests van het binary HIER, op vijf kleine, eigen testbestanden (geen bewijsgegevens).
#   Het binary wordt niet in de checker gestart (opdracht 2026-12-03).
# - Het binary en zijn sha256 gaan naar /buildq/out/kchk/.
#
# Exitcodes: 0 klaar | 10 /work niet de nvme of < 5 GB vrij | 11 een host niet bereikbaar
#   12 geen C-linker | 13 invoer wijkt af van hash | 14 rustup-init mislukt | 15 build mislukt
#   16 cargo test mislukt (binary wel bewaard) | 17 rooktest anders dan verwacht | 18 kan niet naar /buildq/out
set -uo pipefail

F=/buildq/files/kchk
OUT=/buildq/out/kchk
B=/work/kchk-nanoda
NANODA_COMMIT=7aa17cf6d5aca6a298db935f5a317076db2d1e25
SRC_TAR_SHA=721efe379752d8e90583e0a32a150c421306932b1b7d211d81d4193b19ec577c
CARGO_LOCK_SHA=b5e760944612c80f23247460dbbdfc76974274644e15aed2689652877f4ee8f2
TESTS_LIST_SHA=466fee99aec1b01a88f654ff0317e86c250d2e1f3bcd36fee1301d4cbc2e02c8
MIN_FREE_GB=5
RUSTUP_URL=https://static.rust-lang.org/rustup/dist/x86_64-unknown-linux-gnu/rustup-init

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
final_rc=0
trap 'rc=$?; stamp "einde (exit $rc)"; df -h /work | tail -1; du -sh "$B"/* 2>/dev/null' EXIT

# ---- 0. schijf ---------------------------------------------------------------------------
stamp "0 omgeving en schijf"
id; uname -srm; echo "cpu: $(nproc)"; grep -E 'MemTotal|MemAvailable' /proc/meminfo
cat /sys/fs/cgroup/memory.max 2>/dev/null | sed 's/^/memory.max=/'
df -h / /work "$HOME"
src=$(df -P /work | tail -1 | cut -d' ' -f1)
echo "bron van /work: $src"
[[ $src == *nvme* ]] || fail "/work staat niet op een nvme-apparaat ($src)" 10
[[ $(stat -c %d /work) != "$(stat -c %d /)" ]] || fail "/work ligt op hetzelfde apparaat als /" 10
free_gb=$(df -P -BG /work | tail -1 | tr -s ' ' | cut -d' ' -f4 | tr -dc 0-9)
echo "vrij op /work: ${free_gb} GB (minimum $MIN_FREE_GB)"
(( free_gb >= MIN_FREE_GB )) || fail "maar $free_gb GB vrij op /work" 10
echo "proxyvariabelen: $(env | grep -ic proxy)"

# ---- 1. hosts ----------------------------------------------------------------------------
stamp "1 bereikbaarheid"
unreach=0
for u in https://static.rust-lang.org/rustup/release-stable.toml https://index.crates.io/config.json https://static.crates.io/; do
  c=$(curl -s -o /dev/null -m 20 -w '%{http_code}' "$u"); echo "$c $u"
  [[ $c == 000 ]] && unreach=1
done
(( unreach )) && fail "een host is niet bereikbaar (allowlist?)" 11

# ---- 2. linker -----------------------------------------------------------------------------
stamp "2 C-linker"
command -v cc gcc clang ld || true
command -v cc >/dev/null || fail "geen cc in de bouwer; geen omweg gekozen" 12
cc --version | head -1
echo "glibc van de bouwer: $(ldd --version 2>&1 | head -1)"

# ---- 3. mappen en momentopname van de home-map --------------------------------------------
mkdir -p "$B"/{rustup,cargo,target,tmp,src,dl,smoke} "$OUT" 2>/dev/null || true
[[ -d $OUT && -w $OUT ]] || fail "kan $OUT niet aanmaken of niet schrijven" 18
export RUSTUP_HOME=$B/rustup CARGO_HOME=$B/cargo CARGO_TARGET_DIR=$B/target TMPDIR=$B/tmp
export PATH=$CARGO_HOME/bin:$PATH
homesnap() { for d in "$HOME/.cargo" "$HOME/.rustup"; do
               [[ -e $d ]] && find "$d" -printf '%p %s\n' 2>/dev/null; done | sort | sha256sum | cut -c1-64; }
H0=$(homesnap); echo "home-momentopname vooraf: $H0"
echo "RUSTUP_HOME=$RUSTUP_HOME CARGO_HOME=$CARGO_HOME CARGO_TARGET_DIR=$CARGO_TARGET_DIR TMPDIR=$TMPDIR"

# ---- 4. invoer controleren -----------------------------------------------------------------
stamp "4 invoer"
sha256sum "$F/nanoda_lib-7aa17cf.tar" "$F/tests.sha256"
[[ $(sha256sum < "$F/nanoda_lib-7aa17cf.tar" | cut -c1-64) == "$SRC_TAR_SHA" ]] || fail "bron-tar wijkt af" 13
[[ $(sha256sum < "$F/tests.sha256" | cut -c1-64) == "$TESTS_LIST_SHA" ]] || fail "lijst testbestanden wijkt af" 13
(cd "$F/tests" && sha256sum --quiet --strict -c ../tests.sha256) || fail "testbestanden wijken af" 13
rm -rf "$B/src"; mkdir -p "$B/src"; tar -xf "$F/nanoda_lib-7aa17cf.tar" -C "$B/src"
if [[ -f $B/src/Cargo.lock ]]; then
  sha256sum "$B/src/Cargo.lock"
  [[ $(sha256sum < "$B/src/Cargo.lock" | cut -c1-64) == "$CARGO_LOCK_SHA" ]] || fail "Cargo.lock wijkt af" 13
  echo "Cargo.lock aanwezig: $(grep -c '^name = ' "$B/src/Cargo.lock") pakketten (lockfile $(head -3 "$B/src/Cargo.lock" | grep -o 'version = [0-9]*'))"
else
  echo "Cargo.lock ONTBREEKT; de door cargo gegenereerde wordt bewaard"   # komt bij 7aa17cf niet voor
fi
grep -E '^(name|version) ' "$B/src/Cargo.toml" | head -2

# ---- 5. Rust ---------------------------------------------------------------------------------
stamp "5 rustup-init"
curl -fsSL --retry 3 -o "$B/dl/rustup-init" "$RUSTUP_URL" || fail "download rustup-init" 14
curl -fsSL --retry 3 -o "$B/dl/rustup-init.sha256" "$RUSTUP_URL.sha256" || fail "download rustup-init.sha256" 14
sha256sum "$B/dl/rustup-init"; cat "$B/dl/rustup-init.sha256"
[[ $(sha256sum < "$B/dl/rustup-init" | cut -c1-64) == "$(cut -c1-64 "$B/dl/rustup-init.sha256")" ]] \
  || fail "rustup-init klopt niet met het .sha256-bestand" 14
chmod +x "$B/dl/rustup-init"
"$B/dl/rustup-init" -y --no-modify-path --profile minimal --default-toolchain stable 2>&1 | tail -15
command -v rustc cargo || fail "rustc/cargo niet gevonden na installatie" 14
rustc -Vv; cargo -V; rustup -V 2>/dev/null | head -1

# ---- 6. bouwen ---------------------------------------------------------------------------------
stamp "6 cargo build --release --locked"
s=$(date +%s)
cd "$B/src" || fail "cd $B/src" 15
cargo build --release --locked 2>&1 | tail -40; rc=${PIPESTATUS[0]}
echo "cargo build: exit $rc na $(( $(date +%s) - s )) s"
(( rc == 0 )) || fail "build mislukt" 15
[[ -f $B/src/Cargo.lock ]] && sha256sum "$B/src/Cargo.lock"
BIN=$CARGO_TARGET_DIR/release/nanoda_bin
ls -la "$BIN"; sha256sum "$BIN"
echo "hoogste GLIBC-versie in het binary: $(grep -ao 'GLIBC_2\.[0-9]*' "$BIN" | sort -t. -k2 -n -u | tail -1)"
ldd "$BIN" 2>&1
"$BIN" --help | head -1

stamp "7 cargo test --release --locked"
s=$(date +%s)
cargo test --release --locked 2>&1 | grep -E '^(test |test result|running|error|failures)' | tail -60; rc=${PIPESTATUS[0]}
echo "cargo test: exit $rc na $(( $(date +%s) - s )) s"
(( rc == 0 )) || { echo "LET OP: cargo test mislukt"; final_rc=16; }

# ---- 8. rooktests in de bouwer (eigen kleine invoer, geen bewijsgegevens) --------------------
stamp "8 rooktests van het binary (in de bouwer)"
cat > "$B/smoke/config.json" <<'EOF'
{
  "use_stdin": true,
  "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true,
  "nat_extension": true,
  "string_extension": true,
  "num_threads": 1,
  "stack_size_bytes": 1073741824,
  "print_success_message": true
}
EOF
sha256sum "$B/smoke/config.json"
# Indeling: GEACCEPTEERD (exit 0); AFGEWEZEN (exit 1 = fout uit main, bijv. niet-toegestaan axioma;
# exit 101 = panic, zo meldt nanoda typefouten, maar ook interne asserties: de reden staat erbij);
# GEWEIGERD = geen oordeel: exit 2 (nanoda weigert zelf), 124 (tijd op), 134 (SIGABRT: stack
# overflow of geheugenallocatie mislukt), 137 (SIGKILL, meestal geheugen), andere signalen.
classify() { case $1 in
  0) echo GEACCEPTEERD ;; 1|101) echo AFGEWEZEN ;;
  2|124|134|137) echo GEWEIGERD ;; *) (( $1 > 128 )) && echo GEWEIGERD || echo ONBEKEND ;; esac; }
smoke() {   # <bestand> <verwachte uitkomst>
  local f=$F/tests/$1 rc out
  out=$(timeout 60 "$BIN" "$B/smoke/config.json" < "$f" 2>&1); rc=$?
  local got; got=$(classify "$rc")
  printf '%-26s exit %-3s %-12s verwacht %-12s %s\n' "$1" "$rc" "$got" "$2" "$([[ $got == "$2" ]] && echo ok || echo AFWIJKING)"
  grep -m3 -E 'panicked|rror|unpermitted|Checked|Declined|stack|memory' <<<"$out" | cut -c1-240 | sed 's/^/    /'
  [[ $got == "$2" ]]
}
smoke_bad=0
smoke pos-def.ndjson          GEACCEPTEERD || smoke_bad=1
smoke neg-typemismatch.ndjson AFGEWEZEN    || smoke_bad=1
smoke ProjFromProp.ndjson     AFGEWEZEN    || smoke_bad=1
smoke neg-axiom.ndjson        AFGEWEZEN    || smoke_bad=1
echo "--- ter informatie (bekend open issue #94; verwacht: ten onrechte geaccepteerd):"
smoke info-spoof94.ndjson     GEACCEPTEERD || true
(( smoke_bad )) && { echo "LET OP: een rooktest wijkt af"; final_rc=17; }

# ---- 9. uitvoer ------------------------------------------------------------------------------
stamp "9 binary naar $OUT"
cp "$BIN" "$OUT/nanoda_bin-7aa17cf" || fail "kopiëren naar $OUT" 18
(cd "$OUT" && sha256sum nanoda_bin-7aa17cf > nanoda_bin-7aa17cf.sha256 && cat nanoda_bin-7aa17cf.sha256)
[[ -f $B/src/Cargo.lock ]] && cp "$B/src/Cargo.lock" "$OUT/Cargo.lock-7aa17cf"
echo "nanoda commit $NANODA_COMMIT"

H1=$(homesnap); echo "home-momentopname achteraf: $H1"
[[ $H0 == "$H1" ]] && echo "home-map: niets veranderd in ~/.cargo en ~/.rustup" \
                   || echo "WAARSCHUWING: ~/.cargo of ~/.rustup is veranderd"
stamp "KLAAR (exit $final_rc)"
exit "$final_rc"
