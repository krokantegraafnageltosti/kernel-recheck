#!/usr/bin/env bash
# kkp2.sh: PROEFSTAP herkeuring KitaKen1/erdos535-equal-pairwise-gcds @ e98df24, in de BOUWER.
# 0 omgeving + df; 1 Kappa₁-blob; 2 hashes hergebruik VOOR; 3 ophalen (blobloos, ondiep, sparse) + blob-id's;
# 4 compileren per module zonder lakefile van de auteurs (env -i, timeout, VmHWM-sampler);
# 5 #print axioms in eigen module; 6 hashes NA. Niets openbaars; naar /buildq/out alleen dit log.
# Exit: 0 ok | 20 omgeving | 21 te weinig ruimte | 22 werkmap bestaat al | 31-34 hash wijkt af
#       | 40 ophalen | 41 blob-id wijkt af | 50 compileerfout | 51 onverwacht axioma | 35 hash na wijkt af
set -uo pipefail
KC=/work/kc-sunflower-3344da5
TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; UT=$KC/untrusted
W=/work/kk535-e98df24
URL=https://github.com/KitaKen1/erdos535-equal-pairwise-gcds
COMMIT=e98df24dbb6033eaf4ba4e90153ed12931607a04
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
SHA_L4E=8c5d64ba68f4d3a68b3bcb7e1c5f188e35ae573b29470b8d4530a62324c9ddd1
SHA_NANODA=4a1f4c007f3e2725df178da655f272a1d89c0aff9db7fa4ad5d8585912204e3f
declare -A BLOB=(
 [lean/Erdos535/Statement.lean]=19f6edb09eedb6d2ff83de88f80446f70d0a0f2b
 [lean/Erdos535/Encoding.lean]=571fb3f0a7ffac011488bae87407cce79f5af3c1
 [lean/Erdos535/Counting.lean]=55e6279ed3c4cff8fb3ccd141ee70f2bacf6e544
 [lean/Erdos535/UpperBound.lean]=c4a4a58a5d8d6d7dbdf21f533139562ee758c646
 [lean/Erdos535/Strong.lean]=e2561d7fdc78562b10d25315f4efecd78fffe0fe
 [lean/Erdos535/Reduction.lean]=2094797239a1b9601dd482f21b9fe427df05f1ce
 [lean/Erdos535.lean]=a6fdb6378b8b6b2d9d06c92db6e9f291a409e85b )
ORDER=(Erdos535/Statement Erdos535/Encoding Erdos535/Counting Erdos535/Strong Erdos535/UpperBound Erdos535/Reduction Erdos535)
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
trap 'rc=$?; stamp "einde (exit $rc)"; echo "memory.peak=$(cg memory.peak) memory.max=$(cg memory.max)"; grep oom /sys/fs/cgroup/memory.events 2>/dev/null' EXIT
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
G()  { env -i PATH=/usr/bin:/bin HOME=/nonexistent GIT_NO_LAZY_FETCH=1 GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -c core.fsmonitor=false -c protocol.allow=never -c core.quotePath=false "$@"; }
# alleen voor ophalen: geërfde omgeving (proxy), maar zonder git-configuratie van buiten en zonder hooks
GN() { GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null HOME=/nonexistent GIT_TERMINAL_PROMPT=0 git -c core.hooksPath=/dev/null -c core.fsmonitor=false -c protocol.allow=never -c protocol.https.allow=always "$@"; }
hergebruik_check() {
  need_sha "$TC/bin/lean" "$SHA_LEAN" 31
  need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" 31
  need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" 32
  (cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 32
  echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 34
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" 34
  echo "vertrouwde bestanden (toolchain, Mathlib d13f23b + pakketten): ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$KC/run3/KernelAudit.lean" "$SHA_KA" 33
  need_sha "$KC/z0/l4e/.lake/build/bin/lean4export" "$SHA_L4E" 33
  need_sha "$KC/z0/bin/nanoda_bin" "$SHA_NANODA" 33
}
for c in git python3 sha256sum timeout df find xargs awk; do command -v $c >/dev/null || fail "$c ontbreekt" 20; done

stamp "0 omgeving"
uname -srm; echo "cpu.max=$(cg cpu.max) memory.max=$(cg memory.max) memory.current=$(cg memory.current)"
grep oom /sys/fs/cgroup/memory.events 2>/dev/null | sed 's/^/vooraf /'
df -h /work | tail -1
AV=$(df --output=avail -B1G /work | tail -1 | tr -d ' '); echo "vrij op /work: ${AV} GiB"
[[ $AV -ge 60 ]] || fail "minder dan 60 GiB vrij op /work" 21
env | grep -i -c proxy | sed 's/^/proxyvariabelen (alleen voor het ophalen doorgegeven): /'
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }
[[ -e $W ]] && fail "$W bestaat al" 22

stamp "1 Kappa₁ in src/math (afronding stap 1)"
R=/work/sunflower-3344da5/src/math; P='lean/OAI/Analysis/MatrixSigning/Arithmetic/Kappa₁.lean'
echo "naam bytes: $(printf '%s' "$P" | od -An -tx1 | tr -d ' \n')"
echo "ls-tree (core.quotePath=true, standaard): $(G -c core.quotePath=true -C "$R" ls-tree --name-only HEAD -- "$P")"
echo "ls-tree -z (ruw): $(G -C "$R" ls-tree -z HEAD -- "$P" | tr '\0' '\n')"
echo "hash-object werkbestand: $(G hash-object --no-filters "$R/$P")  ($(stat -c %s "$R/$P") bytes)"

stamp "2 hashes hergebruik VOORAF"
s=$(date +%s); hergebruik_check; echo "($(( $(date +%s) - s )) s)"
env -i PATH="$TC/bin:/usr/bin:/bin" HOME=/nonexistent "$TC/bin/lean" --version
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?)"

stamp "3 ophalen $URL @ $COMMIT (blobloos, ondiep, sparse)"
mkdir -p "$W"/{git,src,out,own,logs}
cd "$W/git" || exit 40
s=$(date +%s)
GN clone --filter=blob:none --depth=1 --no-checkout --single-branch --branch main "$URL" repo 2>&1 | tail -5 || true
[[ -d repo/.git ]] || fail "clone mislukt" 40
H=$(G -C repo rev-parse HEAD); echo "HEAD main: $H"
[[ $H == "$COMMIT" ]] || fail "main is niet meer $COMMIT" 40
echo "boom: $(G -C repo rev-parse 'HEAD^{tree}')"
G -C repo ls-tree -r --name-only HEAD -- lean/Erdos535.lean lean/Erdos535 | sed 's/^/  in boom: /'
GN -C repo sparse-checkout set --no-cone /lean/Erdos535.lean '/lean/Erdos535/*.lean' || fail "sparse-checkout" 40
GN -C repo checkout --quiet "$COMMIT" 2>&1 | tail -3
echo "ophalen: $(( $(date +%s) - s )) s"
n=$(cd repo && find lean -type f | wc -l); echo "uitgecheckte bestanden: $n"; (cd repo && find lean -type f | sort)
[[ $n == 7 ]] || fail "verwacht 7 bestanden, kreeg $n" 41
for p in "${!BLOB[@]}"; do
  t=$(G -C repo rev-parse "HEAD:$p"); h=$(G hash-object --no-filters "repo/$p")
  echo "$p  verwacht ${BLOB[$p]}  boom $t  bestand $h  $(stat -c %s "repo/$p") B  sha256 $(sha "repo/$p")"
  [[ $t == "${BLOB[$p]}" && $h == "${BLOB[$p]}" ]] || fail "blob-id wijkt af: $p" 41
done
echo "alle 7 blob-id's gelijk"
cp repo/lean/Erdos535.lean "$W/src/"; mkdir -p "$W/src/Erdos535"; cp repo/lean/Erdos535/*.lean "$W/src/Erdos535/"
(cd "$W/src" && find . -type f | sort | xargs sha256sum) > "$W/logs/src.sha256"; cat "$W/logs/src.sha256"
echo "scan (lezing): $(grep -nE '#eval|run_cmd|initialize|^ *elab|macro|simproc|IO\.|System\.|evalConst|addDecl|implemented_by|extern|unsafe|native_decide|^ *axiom|sorry|admit' -r "$W/src" | wc -l) treffers"
grep -nE '#eval|run_cmd|initialize|^ *elab|macro|simproc|IO\.|System\.|evalConst|addDecl|implemented_by|extern|unsafe|native_decide|^ *axiom|sorry|admit' -r "$W/src" | head

LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

stamp "4 compileren per module (lean -R src -o out), env -i, timeout 30m, LEAN_NUM_THREADS=8"
printf 'module\texit\twand_s\tVmHWM_kB\tmax_RssSom_kB\tcg_current_max\terrors\twarnings\tsorry\n' > "$W/logs/permod.tsv"
compileer() {
  local m=$1 lp=$2 log="$W/logs/log-$(basename "$1").txt" src="$W/src/$1.lean"
  mkdir -p "$W/out/$(dirname "$m")"
  local t0; t0=$(date +%s.%N)
  timeout 30m env -i HOME=/nonexistent PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 LEAN_NUM_THREADS=8 \
     LEAN_PATH="$lp" LEAN_ABORT_ON_PANIC=1 "$TC/bin/lean" -R "$W/src" -o "$W/out/$m.olean" "$src" > "$log" 2>&1 &
  local tp=$! hwm=0 rs=0 cgm=0
  while kill -0 $tp 2>/dev/null; do
    local sum=0
    for d in /proc/[0-9]*; do
      grep -qaF "$src" "$d/cmdline" 2>/dev/null || continue
      local h r; h=$(awk '/VmHWM/{print $2}' "$d/status" 2>/dev/null); r=$(awk '/VmRSS/{print $2}' "$d/status" 2>/dev/null)
      [[ -n $h && $h -gt $hwm ]] && hwm=$h; [[ -n $r ]] && sum=$((sum+r))
    done
    [[ $sum -gt $rs ]] && rs=$sum
    local c; c=$(cg memory.current); [[ $c -gt $cgm ]] && cgm=$c
    sleep 0.2
  done
  wait $tp; local rc=$?
  local dt; dt=$(awk -v a="$t0" -v b="$(date +%s.%N)" 'BEGIN{printf "%.1f", b-a}')
  local ne nw ns; ne=$(grep -c 'error:' "$log"); nw=$(grep -c 'warning:' "$log"); ns=$(grep -c "declaration uses 'sorry'" "$log")
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$m" "$rc" "$dt" "$hwm" "$rs" "$cgm" "$ne" "$nw" "$ns" >> "$W/logs/permod.tsv"
  echo "$m: exit $rc, ${dt} s, VmHWM ${hwm} kB, max RSS-som ${rs} kB, errors $ne, warnings $nw, sorry $ns"
  grep -v '^$' "$log" | head -40 | sed 's/^/    | /'
  [[ -f $W/out/$m.olean ]] && echo "    olean $(sha "$W/out/$m.olean")  $(stat -c %s "$W/out/$m.olean") B"
  return $rc
}
rc4=0
for m in "${ORDER[@]}"; do
  if [[ $m == Erdos535 ]]; then lp="$LP:$W/out:$UT/lib"; else lp="$LP:$W/out"; fi
  compileer "$m" "$lp" || { rc4=50; echo "STOP na compileerfout in $m"; break; }
done
column -t "$W/logs/permod.tsv" 2>/dev/null || cat "$W/logs/permod.tsv"

rc5=0
if [[ $rc4 == 0 ]]; then
stamp "5 #print axioms (eigen module KkAxioms, LEAN_PATH met OAI)"
cat > "$W/own/KkAxioms.lean" <<'LEAN'
import Erdos535
set_option pp.universes true in
#check @Erdos535.erdos_535
set_option pp.universes true in
#check @Erdos535.erdos_535.variants.first_open_case
set_option pp.universes true in
#check @Erdos535.erdos_535.variants.sunflower_strong
#print axioms Erdos535.erdos_535
#print axioms Erdos535.erdos_535.variants.first_open_case
#print axioms Erdos535.erdos_535.variants.sunflower_strong
LEAN
echo "KkAxioms.lean sha256 $(sha "$W/own/KkAxioms.lean")"
t0=$(date +%s)
(cd "$W/own" && timeout 30m env -i HOME=/nonexistent PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
   LEAN_PATH="$LP:$W/out:$UT/lib" LEAN_ABORT_ON_PANIC=1 "$TC/bin/lean" KkAxioms.lean) > "$W/logs/axioms.txt" 2>&1; rcx=$?
echo "KkAxioms: exit $rcx ($(( $(date +%s) - t0 )) s)"; cat "$W/logs/axioms.txt"
n=$(grep -c "depends on axioms: \[propext, Classical.choice, Quot.sound\]" "$W/logs/axioms.txt")
odd=$(grep -E "depends on axioms|does not depend" "$W/logs/axioms.txt" | grep -vc "depends on axioms: \[propext, Classical.choice, Quot.sound\]")
echo "stellingen met precies [propext, Classical.choice, Quot.sound]: $n van 3; anders: $odd"
[[ $rcx == 0 && $n == 3 && $odd == 0 ]] || rc5=51
fi

stamp "6 hashes NA"
hergebruik_check
(cd "$W/src" && sha256sum -c --quiet "$W/logs/src.sha256") && echo "invoer src: ongewijzigd" || fail "invoer veranderd" 35
(cd "$W/out" && find . -name '*.olean' | sort | xargs sha256sum) | tee "$W/logs/out-olean.sha256"
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker' || true); echo "restprocessen lean: ${left:-geen}"
du -sh "$W"; df -h /work | tail -1
stamp "samenvatting: compileren rc=$rc4 axioma's rc=$rc5"
[[ $rc4 == 0 ]] || exit $rc4
[[ $rc5 == 0 ]] || exit $rc5
echo "PROEFSTAP GESLAAGD"
