#!/usr/bin/env bash
# e535.sh: brug erdosRadoSunflower (openai/math 3344da5) -> Erdos535.erdos_535 en first_open_case,
# via reductions/Erdos535.erdos_535.R2.lean en proofs/Erdos535.erdos_535.R2.H2.lean (upstream/main,
# ongewijzigd). In de BOUWER, werkmap /work/kc-sunflower-3344da5 (Lean 4.34.1, Mathlib d13f23b).
# Haalt NIETS op: geen curl, git of lake. Alle Lean-aanroepen onder env -i zonder proxyvariabelen.
# Gebruik: bash e535.sh <ronde> <fase: 2|3>
#   fase 2: hashcontrole; Lts535 (eigen, alleen Mathlib) -> trusted-out; vervangmodule, reductie,
#           H2-bewijs (alleen Mathlib, code van anderen) -> out; hashes voor/na.
#   fase 3: daarnaast de brug (laadt OAI met initializers), KernelAudit (2x + negatieve controle),
#           leanchecker, hashes na afloop.
# Exitcodes: 0 klaar | 31-35 hash wijkt af | 40-43 compileerfout fase 2 | 50 brug compileert niet
#            | 51 KernelAudit/leanchecker niet in orde | 52 negatieve controle niet afgewezen
set -uo pipefail
R=${1:?ronde}; PHASE=${2:?fase}
KC=/work/kc-sunflower-3344da5
F=/buildq/files/e535/r$R
TC=$KC/toolchain/lean-4.34.1-linux; TR=$KC/trusted; UT=$KC/untrusted
W=$KC/e535-r$R
SHA_LEAN=e8baaa71855a616dc351028f3ad2200051b0671f423a1696a100e809302d5550
SHA_LEANCHECKER=ccef1bfe9bfeecea65137d94a69033c1a89f360711f50fa3178e7ba3e696fcbe
SHA_UTLIST=37da30eec0d9bea85c6968b34a403504be25e66ee3ce39a3bfc681e96ff92f4d
SHA_SNAP3=8e14f6abf4ee0d97f1cb2d41563595299f9ed369e840f313b31097ea16adc8a7
SHA_SNAPZ0=1a0de5210ec0c2a51a7ee6832887db26c81b7fa0148aea10f4729f95a45090ca
SHA_SUMS=b72a6cbf838caf71334e09392c81b145dadd35de66083809540bf5e5bdb563ba
SHA_KA=31727c7595618398668e4f611a7f9a06c8363f02a9a41b84af4ec5104909ff49
stamp() { echo; echo "=== [$(date -u +%FT%TZ)] $*"; }
fail()  { echo "STOP: $1"; exit "${2:-1}"; }
cg()    { cat "/sys/fs/cgroup/$1" 2>/dev/null || echo 0; }
trap 'rc=$?; stamp "einde (exit $rc)"; echo "memory.peak=$(cg memory.peak) memory.max=$(cg memory.max)"' EXIT
sha() { sha256sum < "$1" | cut -c1-64; }
need_sha() { [[ -f $1 && $(sha "$1") == "$2" ]] || fail "$1 ontbreekt of sha256 wijkt af ($(sha "$1" 2>/dev/null))" "$3"; echo "ok: $2  $1"; }
lean_() { env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
            LEAN_PATH="$1" LEAN_ABORT_ON_PANIC=1 "${@:2}"; }
snapshot() {
  (cd "$KC" && { find toolchain -type f -print0;
                 find trusted/.lake/packages -path '*/.lake/build/lib/lean/*' -type f -print0;
                 find trusted/.lake/build -type f -print0;
                 find "e535-r$R/trusted-out" "e535-r$R/src" -type f -print0; } | sort -z | xargs -0 sha256sum) > "$1"
  echo "snapshot $1: $(wc -l < "$1") bestanden, sha256 $(sha "$1")"
}
werkmap_check() {
  need_sha "$TC/bin/lean" "$SHA_LEAN" 31
  need_sha "$TC/bin/leanchecker" "$SHA_LEANCHECKER" 31
  need_sha "$KC/untrusted-oleans.sha256" "$SHA_UTLIST" 32
  (cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 32
  echo "OAI-.olean's: ongewijzigd ($(wc -l < "$KC/untrusted-oleans.sha256") bestanden)"
  need_sha "$KC/run3-na.sha256" "$SHA_SNAP3" 34
  (cd "$KC" && sha256sum -c --quiet run3-na.sha256) || fail "vertrouwde bestanden veranderd sinds run 3" 34
  echo "vertrouwde bestanden: ongewijzigd sinds run 3 ($(wc -l < "$KC/run3-na.sha256") bestanden)"
  need_sha "$KC/z0/logs/snap-na.sha256" "$SHA_SNAPZ0" 33
  (cd "$KC" && sha256sum -c --quiet z0/logs/snap-na.sha256) || fail "werkmap veranderd sinds het eind van Z0" 33
  echo "snapshot na Z0: ongewijzigd ($(wc -l < "$KC/z0/logs/snap-na.sha256") bestanden)"
}
# compileer <LEAN_PATH> <uitvoerwortel> <modulepad zonder .lean>
compileer() {
  local lp=$1 o=$2 m=$3 rc
  mkdir -p "$o/$(dirname "$m")"
  (cd "$W/src" && time timeout 30m env -i HOME="$KC/home" PATH="$TC/bin:/usr/bin:/bin" LANG=C.UTF-8 \
     LEAN_PATH="$lp" LEAN_ABORT_ON_PANIC=1 "$TC/bin/lean" -R . -o "$o/$m.olean" "$m.lean") > "$W/log-$(basename "$m").txt" 2>&1
  rc=$?
  echo "$m: exit $rc ($(grep -c 'error' "$W/log-$(basename "$m").txt") regels met 'error')"
  grep -v '^$' "$W/log-$(basename "$m").txt" | head -150 | sed 's/^/    | /'
  [[ -f $o/$m.olean ]] && sha256sum "$o/$m.olean"
  return $rc
}

stamp "0 omgeving (ronde $R, fase $PHASE)"
uname -srm; echo "cpu: $(nproc)"; echo "memory.max=$(cg memory.max) memory.current=$(cg memory.current)"
df -h /work | tail -1
env | grep -i -c proxy | sed 's/^/proxyvariabelen in de bouwer (niet doorgegeven): /'
left=$(ps -eo pid,args 2>/dev/null | grep -E '[l]ean |[l]eanchecker|[n]anoda' || true)
[[ -z $left ]] || { echo "$left"; fail "er draaien nog lean- of nanoda-processen" 20; }

stamp "1 hashcontrole werkmap vooraf (zoals Z0/Z1)"
s=$(date +%s); werkmap_check; echo "($(( $(date +%s) - s )) s)"
lean_ "" "$TC/bin/lean" --version
echo "Mathlib: $(cat "$TR/.lake/packages/mathlib/.git/HEAD" 2>/dev/null || echo ?) (HEAD-bestand gelezen)"

stamp "2 invoer naar $W"
rm -rf "$W"; mkdir -p "$W/src" "$W/trusted-out" "$W/out"
(cd "$F" && sha256sum -c SHA256SUMS) || fail "invoer wijkt af van SHA256SUMS" 35
need_sha "$F/SHA256SUMS" "$SHA_SUMS" 35
cp -r "$F/src/." "$W/src/"
(cd "$W/src" && find . -type f | sort | xargs sha256sum)
LP=$TR/.lake/build/lib/lean
for p in "$TR"/.lake/packages/*; do LP=$LP:$p/.lake/build/lib/lean; done

stamp "3 Lts535 (eigen formulering, alleen Mathlib) -> trusted-out"
compileer "$LP" "$W/trusted-out" Lts535 || fail "Lts535 compileert niet" 40

stamp "4 hashes voor het compileren van code van anderen"
snapshot "$W/voor.sha256"

stamp "5 vervangmodule, reductie, H2-bewijs (alleen Mathlib + Lts535) -> out"
rc5=0
compileer "$LP:$W/trusted-out:$W/out" "$W/out" FormalConjectures/ErdosProblems/535 || rc5=41
[[ $rc5 == 0 ]] && { compileer "$LP:$W/trusted-out:$W/out" "$W/out" OMAReductions/R_Erdos535_erdos_535_R2 || rc5=42; }
[[ $rc5 == 0 ]] && { compileer "$LP:$W/trusted-out:$W/out" "$W/out" OMAProofs/Erdos535_R2_H2 || rc5=43; }

stamp "6 hashes na fase 2"
snapshot "$W/na2.sha256"
diff "$W/voor.sha256" "$W/na2.sha256" && echo "vertrouwde bestanden en invoer: ongewijzigd" || fail "veranderd tijdens fase 2" 35
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 35
echo "OAI-.olean's: ongewijzigd"
[[ $rc5 == 0 ]] || fail "fase 2: compileerfout (zie boven)" $rc5
echo "FASE 2 GESLAAGD: Lts535, vervangmodule, reductie en H2-bewijs compileren onder Lean 4.34.1 / Mathlib d13f23b"
[[ $PHASE == 3 ]] || { stamp "KLAAR (alleen fase 2)"; exit 0; }

stamp "7 brug compileren (laadt OAI met initializers)"
rc7=0
compileer "$LP:$W/trusted-out:$W/out:$UT/lib" "$W/out" Bridge535 || rc7=50
stamp "8 hashes na de brug"
snapshot "$W/na3.sha256"
diff "$W/voor.sha256" "$W/na3.sha256" && echo "vertrouwde bestanden en invoer: ongewijzigd" || fail "veranderd tijdens het compileren van de brug" 35
(cd "$UT/lib" && sha256sum -c --quiet "$KC/untrusted-oleans.sha256") || fail "OAI-.olean's veranderd" 35
echo "OAI-.olean's: ongewijzigd"
[[ $rc7 == 0 ]] || fail "brug compileert niet" 50

stamp "9 KernelAudit (zonder initializers)"
cp "$KC/run3/KernelAudit.lean" "$W/KernelAudit.lean"
need_sha "$W/KernelAudit.lean" "$SHA_KA" 33
KLP="$LP:$W/trusted-out:$UT/lib:$W/out"
UNTR=(OAI Lemmata FixedPointTheorems Bridge535 OMAReductions OMAProofs FormalConjectures)
GRP=(--groups Bridge=Bridge535 Reductie=OMAReductions,OMAProofs,FormalConjectures
     Sunflower=OAI.Combinatorics.Sunflower BorderVNP=OAI.Computability.BorderVNP OAI-overig=OAI
     Lemmata=Lemmata FixedPointTheorems=FixedPointTheorems)
HAS=(--has OAI.Combinatorics.Sunflower.erdosRadoSunflower OMA.R_Erdos535_erdos_535_R2.main OMA.solution
     Bridge535.h1 Erdos535.erdos_535 Erdos535.erdos_535.variants.first_open_case sorryAx)
ka() { (cd "$W" && time lean_ "$KLP" "$TC/bin/lean" --run KernelAudit.lean Lts535 Bridge535 "$1" "$2" \
          "${UNTR[@]}" "${GRP[@]}" "${HAS[@]}"); }
echo "--- 9a Bridge535.main tegen Erdos535.Statement"; ka Erdos535.Statement Bridge535.main; rcA=$?; echo "KernelAudit 9a: exit $rcA"
echo "--- 9b Bridge535.first_open_case tegen Erdos535.StatementFirst"; ka Erdos535.StatementFirst Bridge535.first_open_case; rcB=$?; echo "KernelAudit 9b: exit $rcB"
echo "--- 9c NEGATIEVE CONTROLE: Erdos535.erdos_535 (sorry in de vervangmodule) tegen Erdos535.Statement; moet afwijzen"
ka Erdos535.Statement Erdos535.erdos_535; rcN=$?; echo "KernelAudit 9c (negatief): exit $rcN"

stamp "10 leanchecker (zonder initializers)"
lc() { time lean_ "$LP:$W/trusted-out:$UT/lib:$W/out" "$TC/bin/leanchecker" "$1"; }
lc Bridge535; rcL=$?; echo "leanchecker Bridge535: exit $rcL"
lc OMAReductions.R_Erdos535_erdos_535_R2; rcL2=$?; echo "leanchecker OMAReductions.R_Erdos535_erdos_535_R2: exit $rcL2"
lc OMAProofs.Erdos535_R2_H2; rcL3=$?; echo "leanchecker OMAProofs.Erdos535_R2_H2: exit $rcL3"

stamp "11 hashcontrole werkmap na afloop"
werkmap_check
(cd "$KC" && sha256sum -c --quiet "$W/na3.sha256") && echo "snapshot na de brug: ongewijzigd"
(cd "$W/out" && find . -name '*.olean' | sort | xargs sha256sum)
sha256sum "$W/trusted-out/Lts535.olean"
stamp "samenvatting: KernelAudit main=$rcA first=$rcB negatief=$rcN leanchecker brug=$rcL reductie=$rcL2 H2=$rcL3"
[[ $rcN != 0 ]] || fail "negatieve controle is NIET afgewezen" 52
[[ $rcA == 0 && $rcB == 0 && $rcL == 0 && $rcL2 == 0 && $rcL3 == 0 ]] || exit 51
echo "FASE 3 GESLAAGD"
