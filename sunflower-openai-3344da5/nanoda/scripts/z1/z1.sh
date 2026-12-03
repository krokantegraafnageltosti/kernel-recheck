#!/usr/bin/env bash
# z1.sh: HOOFDSTAP Z1 in de BOUWER. nanoda 0.4.33 (7aa17cf, sha256 4a1f4c00…204e3f) op de gerichte export uit Z0
# (/work/kc-sunflower-3344da5/z0/exp/sun.ndjson, sha256 81552bcd…, 178.480 declaraties). Opdracht 2026-12-03.
# Niets openbaars. Haalt NIETS op. nanoda onder env -i zonder proxyvariabelen. Naar /buildq/out alleen het log.
#   0. omgeving, geen andere lean/nanoda-processen
#   1. hashes: toolchain, snapshot run 3, 7388 OAI-.olean's, snapshot na Z0 (incl. z0/bin, lean4export, NanodaSun.olean),
#      nanoda-binary (bron en kopie), de export zelf, de telling van expscan uit Z0
#   2. nanoda, 8 threads, stack 1 GiB, nat/string-extensie, alleen propext/Classical.choice/Quot.sound (harde fout),
#      limiet 4 uur wandklok (daarna SIGKILL -> GEWEIGERD). Voortgang van buitenaf elke minuut (nanoda geeft zelf geen).
# Indeling ongewijzigd t.o.v. Z0 (classify letterlijk overgenomen), plus: GEACCEPTEERD vraagt N = 178480.
# Exitcodes: 0 klaar (uitslag staat in het log, ook bij AFGEWEZEN/GEWEIGERD) | 20 omgeving | 30-34 hash wijkt af
#   35 export wijkt af | 60 nanoda-binary wijkt af
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux
UT=$KC/untrusted
Z=$KC/z0
Z1=$KC/z1
NBSRC=/buildq/out/kchk/nanoda_bin-7aa17cf
NB=$Z/bin/nanoda_bin
EXP=$Z/exp/sun.ndjson
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_SNAPZ0=1a0de5210ec0c2a51a7ee6832887db26c81b7fa0148aea10f4729f95a45090ca
BIN_SHA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
EXP_SHA=81552bcdb483f387b1005039ab67f249cae92326045c1de702f347a1630adea4
EXP_BYTES=3959323666
EXP_N=178480
LIMIT_MS=14400000
SIGS='failed to spawn|memory allocation|capacity overflow|stack overflow|out of memory|os error|Resource temporarily unavailable'

stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
oomk()  { sed -n 's/^oom_kill //p' /sys/fs/cgroup/memory.events 2>/dev/null || echo ?; }
mem()   { printf 'memory.max=%s memory.peak=%s memory.current=%s oom_kill=%s\n' "$(cg memory.max)" "$(cg memory.peak)" \
            "$(cg memory.current)" "$(oomk)"; }
trap 'rc=$?; stamp "einde (exit $rc)"; mem; df -h /work | tail -1' EXIT
RUNENV=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8)
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
show_full() {
  local f=$1 n; n=$(wc -l < "$f")
  echo "    --- $2 ($n regels, $(stat -c %s "$f") B)"
  if (( n <= 200 )); then sed 's/^/    | /' "$f"
  else head -120 "$f" | sed 's/^/    | /'; echo "    | … ($(( n - 170 )) regels weggelaten; volledig in $f)"; tail -50 "$f" | sed 's/^/    | /'; fi
}
mkcfg() {  # <bestand> <export> <threads>
  cat > "$1" <<EOF
{ "export_file_path": "$2", "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true, "nat_extension": true, "string_extension": true,
  "num_threads": $3, "stack_size_bytes": 1073741824, "print_success_message": true,
  "pp_to_stdout": true, "print_axioms": true }
EOF
}
classify() {
  local rc=$1 out=$2 err=$3 last p
  CLS=GEWEIGERD; CLS_WHY="geen herkende uitkomst (exit $rc)"; CLS_N=""
  last=$(grep -v '^[[:space:]]*$' "$out" | tail -1)
  if (( rc == 0 )); then
    if [[ $last =~ ^Checked\ ([0-9]+)\ declarations\ with\ no\ errors$ ]] && ! grep -q 'panicked' "$out" "$err"; then
      CLS=GEACCEPTEERD; CLS_N=${BASH_REMATCH[1]}; CLS_WHY="succesregel, N=$CLS_N"
    else
      CLS_WHY="exit 0 zonder de succesregel (laatste regel: ${last:0:200})"
    fi
  elif (( rc == 1 )) && grep -q '^Error: export file declares unpermitted axiom ' "$err"; then
    CLS=AFGEWEZEN; CLS_WHY="niet-toegestaan axioma: $(grep -m1 '^Error: export file declares unpermitted axiom ' "$err")"
  elif (( rc == 101 )); then
    p=$(grep -m1 'panicked at ' "$err")
    if [[ $p =~ panicked\ at\ src/(tc|inductive|quot)\.rs:[0-9]+:[0-9]+: ]] && ! grep -Eqi "$SIGS" "$out" "$err"; then
      CLS=AFGEWEZEN; CLS_WHY="typechecker: ${p#*panicked at }"
    else
      CLS_WHY="exit 101 zonder herkende typecheckermelding (${p:-geen panic-regel})"
    fi
  elif (( rc == 124 )); then CLS_WHY="tijdslimiet bereikt"
  elif (( rc == 2 )); then CLS_WHY="nanoda weigert (exit 2): $(head -c 300 "$err")"
  elif (( rc > 128 )); then CLS_WHY="signaal $(( rc - 128 ))"
  fi
}

# progress <pid> <t0 ms>: één regel met fase-indicatoren (van buitenaf; nanoda logt zelf niets)
progress() {
  local pid=$1 t0=$2 rchar st hwm anon thr names busy
  rchar=$(sed -n 's/^rchar: //p' "/proc/$pid/io" 2>/dev/null)
  st=$(cat "/proc/$pid/status" 2>/dev/null)
  hwm=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  anon=$(sed -n 's/^RssAnon:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  thr=$(sed -n 's/^Threads:[[:space:]]*//p' <<<"$st")
  # workers thread_i: naam, toestand, CPU-seconden (utime+stime)
  busy=""
  for t in /proc/$pid/task/*; do
    names=$(cat "$t/comm" 2>/dev/null) || continue
    [[ $names == thread_* ]] || continue
    busy+=" ${names#thread_}:$(awk '{sub(/^.*\) /,""); printf "%s/%d", $1, ($12+$13)/100}' "$t/stat" 2>/dev/null)"
  done
  printf '[voortgang +%6ds] gelezen %s/%s B (%s%%) | threads %s | workers(id:toestand/cpu-s)%s | RssAnon %d MB VmHWM %d MB | cgroup %d MB oom_kill %s\n' \
    $(( ($(date +%s%3N) - t0) / 1000 )) "${rchar:-?}" "$EXP_BYTES" \
    "$( [[ -n $rchar ]] && echo $(( rchar * 100 / EXP_BYTES )) || echo ?)" "${thr:-?}" "${busy:- geen}" \
    $(( ${anon:-0} / 1024 )) $(( ${hwm:-0} / 1024 )) $(( $(cg memory.current) / 1048576 )) "$(oomk)"
}

# ---- 0. omgeving ---------------------------------------------------------------------------------
stamp "0 omgeving"
id; uname -srm; echo "cpu: $(nproc)"
echo "geheugenlimiet /sys/fs/cgroup/memory.max: $(cg memory.max)"; mem
df -h /work /buildq 2>&1
wsrc=$(df -P /work | tail -1 | tr -s ' ' | cut -d' ' -f1); echo "bron van /work: $wsrc"
[[ $wsrc == /dev/nvme* ]] || fail "/work is niet de nvme ($wsrc)" 20
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[l]ean4export|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'

# ---- 1. hashes -----------------------------------------------------------------------------------
stamp "1 hashes"
need_sha "$TC/bin/lean" "$SHA_LEAN" 31
s=$(date +%s)
need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" 32
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 32
echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 34
(cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" 34
echo "vertrouwde bestanden: ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"
need_sha "$Z/logs/snap-na.sha256" "$SHA_SNAPZ0" 33
(cd "$KC" && sha256sum -c --quiet "$Z/logs/snap-na.sha256") || fail "werkmap veranderd sinds het eind van Z0" 33
echo "snapshot na Z0 (toolchain, vertrouwd, run3, z0/bin, lean4export, z0/olean): ongewijzigd ($(wc -l < "$Z/logs/snap-na.sha256") bestanden), $(( $(date +%s) - s )) s"
need_sha "$NBSRC" "$BIN_SHA" 60
need_sha "$NB" "$BIN_SHA" 60
hv=$("${RUNENV[@]}" "$NB" --help 2>&1 | head -1); [[ $hv == "nanoda_bin 0.4.33" ]] || fail "--help: '$hv'" 60; echo "--help: $hv"
[[ $(stat -c %s "$EXP") == "$EXP_BYTES" ]] || fail "exportgrootte $(stat -c %s "$EXP") != $EXP_BYTES" 35
s=$(date +%s); need_sha "$EXP" "$EXP_SHA" 35; echo "($(( $(date +%s) - s )) s)"
head -1 "$EXP"
zn=$(sed -n 's/^NANODA_VERWACHT //p' "$Z/logs/expscan-sun.txt")
[[ $zn == "$EXP_N" ]] || fail "expscan-telling uit Z0 is '$zn', verwacht $EXP_N" 35
echo "verwachte telling (expscan Z0): $zn"
grep -E '^axioma|^UITSLAG' "$Z/logs/expscan-sun.txt"

# ---- 2. nanoda ----------------------------------------------------------------------------------
rm -rf "$Z1"; mkdir -p "$Z1"/{cfg,out} || fail "kan $Z1 niet aanmaken" 20
cfg=$Z1/cfg/sun-8threads.json; out=$Z1/out/sun.out; err=$Z1/out/sun.err
mkcfg "$cfg" "$EXP" 8
stamp "2 nanoda op de gerichte export, 8 threads, limiet $(( LIMIT_MS / 1000 )) s"
cat "$cfg"; mem; df -h /work | tail -1
peak0=$(cg memory.peak); oom0=$(oomk)
flag=$Z1/killed; hwm=0; anon=0; cur=0; last=0; rm -f "$flag"
t0=$(date +%s%3N)
"${RUNENV[@]}" "$NB" "$cfg" > "$out" 2> "$err" &
pid=$!; echo "nanoda pid $pid, start $(date -u +%FT%TZ)"
while kill -0 "$pid" 2>/dev/null; do
  st=$(cat "/proc/$pid/status" 2>/dev/null)
  h=$(sed -n 's/^VmHWM:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  a=$(sed -n 's/^RssAnon:[[:space:]]*\([0-9]*\) kB$/\1/p' <<<"$st")
  c=$(( $(cg memory.current) / 1024 ))
  [[ -n $h ]] && (( h > hwm )) && hwm=$h
  [[ -n $a ]] && (( a > anon )) && anon=$a
  (( c > cur )) && cur=$c
  el=$(( $(date +%s%3N) - t0 ))
  if (( el >= LIMIT_MS )) && [[ ! -e $flag ]]; then
    : > "$flag"; echo "LIMIET bereikt na $el ms; laatste stand:"; progress "$pid" "$t0"; kill -KILL "$pid" 2>/dev/null
  fi
  # voortgang: eerste minuut elke 10 s, daarna elke 60 s
  if (( (el < 60000 && el - last >= 10000) || el - last >= 60000 )); then progress "$pid" "$t0"; last=$el; fi
  sleep 0.2
done
wait "$pid"; rc=$?
t1=$(date +%s%3N); [[ -e $flag ]] && rc=124
ms=$(( t1 - t0 ))
stamp "2b nanoda klaar"
printf 'nanoda exit %s, wandklok %d ms (%.1f min)\n' "$rc" "$ms" "$(awk -v m="$ms" 'BEGIN{print m/60000}')"
printf 'nanoda: VmHWM-piek %d MB, RssAnon-piek %d MB (bemonsterd elke 0,2 s)\n' $(( hwm / 1024 )) $(( anon / 1024 ))
printf 'bouwer (cgroup): memory.current-max tijdens nanoda %d MB; memory.peak vóór %s, na %s (peak telt de hele looptijd van de bouwer)\n' \
  $(( cur / 1024 )) "$peak0" "$(cg memory.peak)"
echo "oom_kill vóór $oom0, na $(oomk)"; mem

classify "$rc" "$out" "$err"
if [[ $CLS == GEACCEPTEERD && $CLS_N != "$EXP_N" ]]; then
  CLS=GEWEIGERD; CLS_WHY="succesregel met N=$CLS_N, maar de export heeft $EXP_N declaraties"
fi
stamp "UITSLAG: $CLS"
echo "reden: $CLS_WHY"
show_full "$out" stdout
show_full "$err" stderr
echo "sha256 stdout $(sha "$out"), stderr $(sha "$err")"
stamp "Z1 KLAAR"
