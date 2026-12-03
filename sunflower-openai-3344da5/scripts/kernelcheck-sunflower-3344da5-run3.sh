#!/usr/bin/env bash
# kernelcheck-sunflower-3344da5 (run 3): vervolg op run 2, in de bouwer.
# Hergebruikt /work/kc-sunflower-3344da5 (verse toolchain, vertrouwde Mathlib,
# gekopieerde .olean-bestanden) en haalt NIETS op: geen curl, geen git, geen
# lake; alle aanroepen draaien met env -i zonder proxyvariabelen.
#  A. KernelAudit (uitgebreid) op erdosRadoSunflower: dezelfde controles als
#     run 2, plus een telling van de afsluiting per map.
#  B. De brug naar `main` van statements/wp-sunflower-conjecture.lean opnieuw
#     compileren met de verse toolchain, en KernelAudit daarop, tegen een eigen
#     formulering die alleen Mathlib importeert.
# LET OP: stap B1 (brug compileren) laadt de OAI-modules met initializers, dus
# daar kan code van openai/math draaien. Daarom komt B1 na A, en worden de
# vertrouwde bestanden vóór en na B1 gehasht.
# De bestanden van run 2 in $KC/trusted worden niet aangeraakt.
set -uo pipefail

# ---- instellingen ----------------------------------------------------------
KC=/work/kc-sunflower-3344da5
F=/buildq/files                      # nieuwe bronbestanden voor deze run
TARGET=OAI.Combinatorics.Sunflower.FixedBase
THEOREM=OAI.Combinatorics.Sunflower.erdosRadoSunflower
# verwachte waarden uit het log van run 2
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_LAKE=6f53827dab18010d6c690d14c8401cacabc1db958edb3552a877ed4cf1dd995d
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
# verwachte waarden van de nieuwe bestanden (op de agentzijde berekend)
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_LTS=adbce965f4a1e03c121f7e1f2fd882ba11b1692622294635858582946dc2195a
SHA_BRIDGE=ae334d5c79184726483aea8433a01fe9d30c690e226475d8742b2543268cbd83

TC=$KC/toolchain/lean-4.34.1-linux
TR=$KC/trusted
UT=$KC/untrusted
R3=$KC/run3
AUDIT_EXTRA=(--groups
  BorderVNP=OAI.Computability.BorderVNP
  VPVNP=OAI.Computability.VPVNP
  Combinatorics=OAI.Combinatorics
  OAI-overig=OAI
  Lemmata=Lemmata
  FixedPointTheorems=FixedPointTheorems
  --has
  OAI.Computability.BorderVNP.ProvedStretch.profile
  OAI.Combinatorics.Sunflower.exists_planar_point)

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $*"; exit "${2:-1}"; }
mem()   { for f in memory.max memory.peak memory.current; do
            printf '%s=%s ' "$f" "$(cat /sys/fs/cgroup/$f 2>/dev/null || echo ?)"; done; echo; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1' EXIT
# Geen netwerkvariabelen, geen oude HOME; alleen de verse toolchain.
lean_() { env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
            LEAN_PATH="$1" LEAN_ABORT_ON_PANIC=1 "${@:2}"; }
timed() { time "$@"; }
# hashes van alles wat vertrouwd moet blijven (toolchain, Mathlib + pakketten,
# eigen bestanden en .olean's) en controle van de gekopieerde OAI-.olean's
snapshot() {
  (cd "$KC" && { find toolchain -type f -print0;
                 find trusted/.lake/packages -path '*/.lake/build/lib/lean/*' -type f -print0;
                 find trusted/.lake/build -type f -print0;
                 find run3 -maxdepth 1 -type f -print0;
                 find run3/trusted-out -type f -print0; } | sort -z | xargs -0 sha256sum) > "$1"
  echo "snapshot $1: $(wc -l < "$1") bestanden, sha256 $(sha256sum < "$1" | cut -c1-64)"
}

# ---- 0. omgeving en hergebruikte werkmap ------------------------------------
stamp "0 omgeving, controle hergebruikte werkmap $KC"
uname -srm; echo "cpu: $(nproc)"; mem; df -h /work | tail -1
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
[[ -x $TC/bin/lean && -d $TR/.lake/packages/mathlib && -d $UT/lib/OAI && -f $KC/untrusted-oleans.sha256 ]] \
  || fail "werkmap van run 2 onvolledig" 30
[[ -f $TR/.lake/build/lib/lean/KernelAuditChallenge.olean ]] || fail "KernelAuditChallenge.olean ontbreekt" 30
sha256sum "$TC/bin/lean" "$TC/bin/leanchecker" "$TC/bin/lake"
[[ $(sha256sum < "$TC/bin/lean" | cut -c1-64) == "$SHA_LEAN" ]] || fail "lean wijkt af van run 2" 31
[[ $(sha256sum < "$TC/bin/leanchecker" | cut -c1-64) == "$SHA_LEANCHECKER" ]] || fail "leanchecker wijkt af van run 2" 31
[[ $(sha256sum < "$TC/bin/lake" | cut -c1-64) == "$SHA_LAKE" ]] || fail "lake wijkt af van run 2" 31
lean_ "" "$TC/bin/lean" --version
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?) (HEAD-bestand gelezen, geen git aangeroepen)"
sha256sum "$TR/lakefile.toml" "$TR/lake-manifest.json" "$TR/KernelAuditChallenge.lean" "$TR/KernelAudit.lean"
[[ $(sha256sum < "$KC/untrusted-oleans.sha256" | cut -c1-64) == "$SHA_UTLIST" ]] || fail "checksumlijst .olean's wijkt af van run 2" 32
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "gekopieerde .olean's veranderd sinds run 2" 32
echo "gekopieerde .olean's: ongewijzigd sinds run 2 ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"

# ---- 1. nieuwe bestanden ----------------------------------------------------
stamp "1 nieuwe bestanden naar $R3"
rm -rf "$R3"; mkdir -p "$R3/trusted-out" "$R3/bridge-out"
cp "$F/KernelAudit-run3.lean" "$R3/KernelAudit.lean"
cp "$F/LtsChallenge.lean" "$R3/LtsChallenge.lean"
cp "$F/SunflowerBridge.lean" "$R3/bridge-out/SunflowerBridge.lean"
sha256sum "$R3/KernelAudit.lean" "$R3/LtsChallenge.lean" "$R3/bridge-out/SunflowerBridge.lean"
[[ $(sha256sum < "$R3/KernelAudit.lean" | cut -c1-64) == "$SHA_KA" ]] || fail "KernelAudit.lean wijkt af" 33
[[ $(sha256sum < "$R3/LtsChallenge.lean" | cut -c1-64) == "$SHA_LTS" ]] || fail "LtsChallenge.lean wijkt af" 33
[[ $(sha256sum < "$R3/bridge-out/SunflowerBridge.lean" | cut -c1-64) == "$SHA_BRIDGE" ]] || fail "SunflowerBridge.lean wijkt af" 33

LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

# ---- 2. eigen formulering compileren (alleen Mathlib, vertrouwd) -------------
stamp "2 LtsChallenge compileren (importeert alleen Mathlib)"
(cd "$R3" && timed lean_ "$LP" "$TC/bin/lean" -R . -o trusted-out/LtsChallenge.olean LtsChallenge.lean) \
  || fail "LtsChallenge compileert niet" 34
sha256sum "$R3/trusted-out/LtsChallenge.olean"

# ---- A. KernelAudit op erdosRadoSunflower, met uitsplitsing ------------------
stamp "A KernelAudit (uitgebreid) op $THEOREM tegen KernelAuditChallenge.Statement"
mem; start=$(date +%s)
(cd "$R3" && timed lean_ "$LP:$UT/lib" "$TC/bin/lean" --run KernelAudit.lean \
   KernelAuditChallenge "$TARGET" KernelAuditChallenge.Statement "$THEOREM" \
   OAI Lemmata FixedPointTheorems "${AUDIT_EXTRA[@]}")
rcA=$?
echo "KernelAudit A: exit $rcA na $(( ($(date +%s) - start) / 60 )) minuten"; mem

# ---- B. brug ------------------------------------------------------------------
stamp "B0 hashes vóór het compileren van de brug"
snapshot "$KC/run3-voor.sha256"

stamp "B1 brug compileren met de verse toolchain (laadt OAI met initializers)"
mem; start=$(date +%s)
(cd "$R3/bridge-out" && timed timeout 3h env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
   LEAN_PATH="$LP:$UT/lib" LEAN_ABORT_ON_PANIC=1 \
   "$TC/bin/lean" -R . -o SunflowerBridge.olean SunflowerBridge.lean)
rcB1=$?
echo "brug: exit $rcB1 na $(( ($(date +%s) - start) / 60 )) minuten"; mem
ls -l "$R3/bridge-out/SunflowerBridge.olean" 2>&1 && sha256sum "$R3/bridge-out/SunflowerBridge.olean"

stamp "B2 hashes na het compileren van de brug"
snapshot "$KC/run3-na.sha256"
if diff "$KC/run3-voor.sha256" "$KC/run3-na.sha256"; then
  echo "vertrouwde bestanden: ongewijzigd"
else
  fail "vertrouwde bestanden veranderd tijdens het compileren van de brug" 35
fi
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "gekopieerde .olean's veranderd tijdens B1" 35
echo "gekopieerde .olean's: ongewijzigd"
[[ $rcB1 == 0 ]] || fail "brug compileert niet" 36

stamp "B3 KernelAudit op SunflowerBridge.main tegen LtsChallenge.Statement"
start=$(date +%s)
(cd "$R3" && timed lean_ "$LP:$R3/trusted-out:$UT/lib:$R3/bridge-out" "$TC/bin/lean" --run KernelAudit.lean \
   LtsChallenge SunflowerBridge LtsChallenge.Statement SunflowerBridge.main \
   OAI Lemmata FixedPointTheorems SunflowerBridge "${AUDIT_EXTRA[@]}")
rcB3=$?
echo "KernelAudit B: exit $rcB3 na $(( ($(date +%s) - start) / 60 )) minuten"

stamp "samenvatting: A=$rcA B1=$rcB1 B3=$rcB3"
[[ $rcA == 0 && $rcB3 == 0 ]] || fail "een KernelAudit keurt af (zie hierboven)" 37
stamp "KLAAR"
