#!/usr/bin/env bash
# kkB.sh: HOOFDSTAP herkeuring KitaKen1/erdos535 @ e98df24, verzoek B, in de BOUWER:
# leanchecker --fresh KoppelKK535 (hele importsluiting vanaf een lege omgeving), met tijd en geheugen.
# Vereist: verzoek A (kkA2) geslaagd. Haalt niets op. env -i, LEAN_PATH alleen naar build en pakketten.
# Uitslag: GEACCEPTEERD alleen bij exit 0 en lege uitvoer; elke andere exit met herkende kernelmelding:
# AFGEWEZEN (melding letterlijk); tijd op, kill, geheugen op of onbekend: GEWEIGERD.
# Exit: 0 klaar (uitslag in het log) | 20 omgeving | 21 ruimte | 23 A niet geslaagd | 30-31 hash vooraf
#   | 70 hashes na afloop wijken af
set -uo pipefail
# Poging 2: restprocessen via /proc (ps ontbreekt in de bouwer; kkB eindigde daarop met exit 20).
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; UT=$KC/untrusted
W=/work/kk535-e98df24
H=$W/hoofd-a2
B=$W/hoofd-b
F=/buildq/files/kkh
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_L4E=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
SHA_NANODA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
SHA_PINS=837a05640cc0d60a5a3539877ce9d3d3ca28fa0ab791734f9088a80a0167d55c
SHA_EIGEN=c422bcfd5bba37eefaf23c281d47a2660aa1da7689803b83837e215e929500e5   # eigen-na3.sha256 uit kkA2 (Lts535K, KoppelKK535, NegKK535 + .olean's)
LC_LIMIT_MS=25200000
MIN_FREE_GB=60

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
oomk()  { sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?; }
mem()   { printf 'memory.max=%s memory.peak=%s memory.current=%s oom_kill=%s\n' "$(cg memory.max)" "$(cg memory.peak)" "$(cg memory.current)" "$(oomk)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1' EXIT
procs() {  # lean-, leanchecker-, lean4export- en nanoda-processen via /proc (ps/pgrep ontbreken in de bouwer)
  local d a
  for d in /proc/[0-9]*; do
    [[ ${d#/proc/} == "$$" || ${d#/proc/} == "$BASHPID" ]] && continue
    a=$( { tr '\0' ' ' < "$d/cmdline"; } 2>/dev/null ) || continue
    case $a in *bin/lean\ *|*bin/leanchecker*|*lean4export*|*nanoda_bin*) echo "pid ${d#/proc/}: ${a:0:200}";; esac
  done
}
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
hergebruik_check() {
  local s; s=$(date +%s)
  need_sha "$TC/bin/lean" "$SHA_LEAN" "$1"
  need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" "$1"
  need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" "$1"
  (cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" "$1"
  echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" "$1"
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" "$1"
  echo "vertrouwde bestanden: ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$KC/run3/KernelAudit.lean" "$SHA_KA" "$1"
  need_sha "$KC/z0/l4e/.lake/build/bin/lean4export" "$SHA_L4E" "$1"
  need_sha "$KC/z0/bin/nanoda_bin" "$SHA_NANODA" "$1"
  need_sha "$F/kk-pins.sha256" "$SHA_PINS" "$1"
  (cd "$W" && sha256sum --quiet --strict -c "$F/kk-pins.sha256") || fail "bronnen of .olean's van KitaKen1 veranderd" "$1"
  echo "KitaKen1: 7 bronnen en 7 .olean's ongewijzigd"
  need_sha "$H/logs/eigen-na3.sha256" "$SHA_EIGEN" "$1"
  (cd "$H" && sha256sum --quiet --strict -c logs/eigen-na3.sha256) || fail "eigen bestanden uit A veranderd" "$1"
  echo "eigen bestanden uit A (Lts535K, KoppelKK535, NegKK535, .olean's): ongewijzigd"
  echo "($(( $(date +%s) - s )) s)"
}

stamp "0 omgeving"
for c in sha256sum df awk sed grep tr; do command -v $c >/dev/null || fail "$c ontbreekt" 20; done
uname -srm; echo "cpu.max=$(cg cpu.max)"; mem
df -h /work /buildq | sed 's/^/  /'
AV=$(df --output=avail -B1G /work | tail -1 | tr -d ' '); echo "vrij op /work: ${AV} GiB (minimum $MIN_FREE_GB)"
(( AV >= MIN_FREE_GB )) || fail "te weinig ruimte op /work" 21
left=$(procs)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }
[[ $(cat /buildq/out/kkA2.exit 2>/dev/null) == 0 ]] || fail "verzoek A (kkA2) niet geslaagd" 23
grep -q '^VERZOEK A GESLAAGD$' /buildq/out/kkA2.log || fail "kkA2.log zonder slotregel" 23
mkdir -p "$B" || fail "kan $B niet maken" 20

stamp "1 hashcontrole vooraf"
hergebruik_check 30
LP=$TR/.lake/build/lib/lean; for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done
KLP="$LP:$H/trusted-out:$W/out:$UT/lib:$H/out"
echo "LEAN_PATH: vertrouwde Mathlib + pakketten, $H/trusted-out, $W/out, $UT/lib, $H/out"

stamp "2 leanchecker --fresh KoppelKK535 (grens $(( LC_LIMIT_MS / 60000 )) min)"
mem; peak0=$(cg memory.peak); oom0=$(oomk)
out=$B/lc.out; err=$B/lc.err; flag=$B/killed; hwm=0; anon=0; cur=0; last=0; rm -f "$flag"
t0=$(date +%s%3N)
env -i HOME=/nonexistent PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_PATH="$KLP" \
  "$TC/bin/leanchecker" --fresh KoppelKK535 > "$out" 2> "$err" &
pid=$!; echo "leanchecker pid $pid, start $(date -u +%FT%TZ)"
while kill -0 "$pid" 2>/dev/null; do
  st=$(cat "/proc/$pid/status" 2>/dev/null)
  h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  a=$(sed -n 's/^RssAnon:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  c=$(( $(cg memory.current) / 1024 ))
  [[ -n $h ]] && (( h > hwm )) && hwm=$h
  [[ -n $a ]] && (( a > anon )) && anon=$a
  (( c > cur )) && cur=$c
  el=$(( $(date +%s%3N) - t0 ))
  if (( el >= LC_LIMIT_MS )) && [[ ! -e $flag ]]; then : > "$flag"; echo "GRENS bereikt na $el ms"; kill -KILL "$pid" 2>/dev/null; fi
  if (( el - last >= 600000 )); then
    printf '[voortgang +%5ds] RssAnon %d MB VmHWM %d MB | cgroup %d MB oom_kill %s\n' $(( el / 1000 )) $(( ${a:-0} / 1024 )) \
      $(( hwm / 1024 )) $(( $(cg memory.current) / 1048576 )) "$(oomk)"; last=$el
  fi
  sleep 1
done
wait "$pid"; rc=$?; t1=$(date +%s%3N); [[ -e $flag ]] && rc=124
ms=$(( t1 - t0 ))
stamp "3 leanchecker klaar"
printf 'leanchecker exit %s, wandklok %d ms (%.1f min)\n' "$rc" "$ms" "$(awk -v m="$ms" 'BEGIN{print m/60000}')"
printf 'leanchecker: VmHWM-piek %d MB, RssAnon-piek %d MB\n' $(( hwm / 1024 )) $(( anon / 1024 ))
printf 'cgroup: memory.current-max %d MB; memory.peak vóór %s, na %s\n' $(( cur / 1024 )) "$peak0" "$(cg memory.peak)"
echo "oom_kill vóór $oom0, na $(oomk)"
no=$(wc -l < "$out"); ne=$(wc -l < "$err")
echo "--- stdout ($no regels)"; head -60 "$out"; echo "--- stderr ($ne regels)"; head -60 "$err"
if (( rc == 0 )) && [[ ! -s $out && ! -s $err ]]; then UITSLAG=GEACCEPTEERD; WHY="exit 0, geen uitvoer"
elif (( rc == 124 )); then UITSLAG=GEWEIGERD; WHY="grens bereikt"
elif (( rc > 128 )); then UITSLAG=GEWEIGERD; WHY="signaal $(( rc - 128 )) (oom_kill $(oomk))"
elif (( rc != 0 )) && grep -qE '\(kernel\)|type mismatch|declaration type mismatch|unknown constant|has already been declared' "$out" "$err"; then
  UITSLAG=AFGEWEZEN; WHY="kernelmelding: $(grep -m1 -hE '\(kernel\)|type mismatch|unknown constant|has already been declared' "$out" "$err")"
else UITSLAG=GEWEIGERD; WHY="geen herkende uitkomst (exit $rc)"; fi
stamp "UITSLAG leanchecker --fresh KoppelKK535: $UITSLAG"
echo "reden: $WHY"

stamp "4 hashcontrole na afloop"
hergebruik_check 70
left=$(procs); echo "restprocessen lean: ${left:-geen}"
df -h /work | tail -1
echo "VERZOEK B KLAAR: $UITSLAG"
