#!/bin/bash
# kkR: opruimen van de export van kkC2 (alleen exp/kk535.ndjson en exp/neg.ndjson). Logs, scripts, .olean's en tests blijven.
set -u
fail() { echo "STOP: $1"; echo "VERZOEK R KLAAR: GESTOPT (exit $2)"; exit "$2"; }
for c in sha256sum stat df find rm date ls; do command -v "$c" >/dev/null || fail "commando ontbreekt: $c" 10; done
N=/work/kk535-e98df24/hoofd-c
[[ -d $N/exp ]] || fail "$N/exp bestaat niet" 11
echo "=== [$(date -u +%FT%TZ)] inhoud hoofd-c vooraf (bestanden > 1 MB)"
find "$N" -type f -size +1M -printf '%s\t%p\n' | sort -n
echo "aantal bestanden: $(find "$N" -type f | wc -l)"
echo "=== df vooraf"
df -B1 /work; df -h /work
echo "=== hashcontrole"
declare -A H=( [$N/exp/kk535.ndjson]=48c34c0f6ffdc2cc7be767446c450d26dce0a3c949c49e29747f700f22543c6f
               [$N/exp/neg.ndjson]=b707c68644533749b89cace5a9952291f34608cd62f85397bba081d6801062f5 )
for f in "$N/exp/kk535.ndjson" "$N/exp/neg.ndjson"; do
  [[ -f $f ]] || fail "$f ontbreekt" 12
  s=$(sha256sum "$f") || fail "sha256sum faalde op $f" 13
  s=${s%% *}
  [[ $s == "${H[$f]}" ]] || fail "hash wijkt af: $f $s" 14
  echo "ok: $s  $f ($(stat -c %s "$f") B)"
done
echo "=== verwijderen"
rm -v -- "$N/exp/kk535.ndjson" "$N/exp/neg.ndjson" || fail "rm faalde" 15
[[ ! -e $N/exp/kk535.ndjson && ! -e $N/exp/neg.ndjson ]] || fail "bestand bestaat nog" 16
echo "=== df na afloop"
df -B1 /work; df -h /work
echo "=== inhoud exp/ en aantal bestanden na afloop"
ls -la "$N/exp"
echo "aantal bestanden: $(find "$N" -type f | wc -l)"
du -sh "$N"
echo "VERZOEK R KLAAR: OPGERUIMD"
