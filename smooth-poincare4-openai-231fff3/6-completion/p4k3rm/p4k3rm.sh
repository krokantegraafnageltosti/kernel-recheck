#!/usr/bin/env bash
# p4k3rm: /work/p4/k3 vastleggen en in zijn geheel verwijderen (ja van de eigenaar, 2026-12-05).
# Rest van /work/p4 en /work/sunflower-3344da5: hashes voor en na, mogen niet veranderen.
# Exit: 0 klaar | 9 voorwaarde | 50 te veel bestanden | 51 export ontbreekt/hash wijkt af | 52 ander bestandssysteem
#       53 verwijderen mislukt | 54 rest /work/p4 veranderd | 55 zonnebloemmap veranderd
set -uo pipefail
export LC_ALL=C
K3=/work/p4/k3; P4=/work/p4; ZB=/work/sunflower-3344da5; W=/work/p4k3rm-lijsten
echo "start $(date -u +%FT%TZ)"; df -h /work | tail -1
declare -A EXP=(
 [/work/p4/k3/exp/thm.ndjson]=14982b941f1fd1dc97880ff74e5420acca35f452f1f92323193b9e766fe941ee
 [/work/p4/k3/exp/linka.ndjson]=63181ebae7a7abc2309a0886ececebf15157cf6f94fa7290085c43cff4b8032e
 [/work/p4/k3/exp/chal.ndjson]=34d39d2859e8f2e20517cc5e5773339115de756fd27f0f9d8e1f30462a154eec
 [/work/p4/k3/r2/exp/opg.ndjson]=3a48a375b82734fc9b84990e2426537ef10db322af3b09c79066874527d8e69a )
[ -d "$K3" ] && [ ! -L "$K3" ] || { echo "STOP: $K3 ontbreekt of is een symlink"; exit 9; }
[ -d "$ZB" ] || { echo "STOP: $ZB ontbreekt"; exit 9; }
[ -e "$W" ] && { echo "STOP: $W bestaat al"; exit 9; }
mkdir "$W" || exit 9
[ "$(find "$K3" | wc -l)" = "$(find "$K3" -xdev | wc -l)" ] || { echo "STOP: ander bestandssysteem onder k3"; exit 52; }

echo "== 1. inventaris $K3 (type grootte sha256/doel pad) =="
n=$(find "$K3" -mindepth 1 | wc -l); echo "items: $n"
[ "$n" -le 3000 ] || { echo "STOP: meer dan 3000 items, niet verwacht"; exit 50; }
find "$K3" -mindepth 1 -printf '%y %s %p %l\n' | sort -k3 > "$W/k3-meta.txt"
find "$K3" -type f -print0 | sort -z | xargs -0 -r -P8 -n20 sha256sum | sort -k2 > "$W/k3-sha.txt"
echo "-- niet-gewone bestanden (mappen niet getoond):"; awk '$1!="f" && $1!="d"' "$W/k3-meta.txt"
echo "-- mappen: $(awk '$1=="d"' "$W/k3-meta.txt" | wc -l)"
echo "-- gewone bestanden: pad grootte sha256"
join -1 1 -2 1 <(awk '$1=="f"{print $3, $2}' "$W/k3-meta.txt" | sort) <(awk '{print $2, $1}' "$W/k3-sha.txt" | sort) | tee "$W/k3-lijst.txt"
echo "-- aantal: $(wc -l < "$W/k3-lijst.txt"), totaal bytes: $(awk '{s+=$2} END{print s}' "$W/k3-lijst.txt")"
sha256sum "$W"/k3-*.txt

echo "== 2. vier exports tegen vastgelegde hashes =="
for f in "${!EXP[@]}"; do
  h=$(awk -v p="$f" '$1==p{print $3}' "$W/k3-lijst.txt")
  [ -n "$h" ] || { echo "STOP: ontbreekt: $f; niets verwijderd"; exit 51; }
  [ "$h" = "${EXP[$f]}" ] || { echo "STOP: hash wijkt af: $f ($h); niets verwijderd"; exit 51; }
  echo "gelijk: $f"; done

mani() { # $1 naam $2 wortel $3 uit te sluiten pad (relatief) of leeg
  local pr=(); [ -n "$3" ] && pr=(-path "./$3" -prune -o)
  ( cd "$2" && find . -mindepth 1 ${pr[@]+"${pr[@]}"} -printf '%y %s %T@ %m %p %l\n' ) | sort -k5 > "$W/$1-meta.txt"
  ( cd "$2" && find . -mindepth 1 ${pr[@]+"${pr[@]}"} -type f -print0 ) | sort -z | ( cd "$2" && xargs -0 -r -P8 -n200 sha256sum ) | sort -k2 > "$W/$1-sha.txt"
  echo "$1: items $(wc -l < "$W/$1-meta.txt"), bestanden $(wc -l < "$W/$1-sha.txt"), bytes $(awk '$1=="f"{s+=$2} END{print s+0}' "$W/$1-meta.txt")"
  sha256sum "$W/$1-meta.txt" "$W/$1-sha.txt"; }

echo "== 3. voor: rest van /work/p4 en zonnebloemmap ($(date -u +%T)) =="
mani p4-voor "$P4" k3
mani zb-voor "$ZB" ""

echo "== 4. verwijderen $K3 ($(date -u +%T)) =="
rm -rf --one-file-system -- "$K3" || { echo "FOUT: rm"; exit 53; }
[ -e "$K3" ] && { echo "FOUT: $K3 bestaat nog"; exit 53; }
echo "verwijderd"; df -h /work | tail -1; ls -la "$P4"

echo "== 5. na ($(date -u +%T)) =="
mani p4-na "$P4" k3
mani zb-na "$ZB" ""
rc=0
for x in p4 zb; do for t in meta sha; do
  if cmp -s "$W/$x-voor-$t.txt" "$W/$x-na-$t.txt"; then echo "$x $t: gelijk"
  else echo "$x $t: VERSCHIL"; diff "$W/$x-voor-$t.txt" "$W/$x-na-$t.txt" | head -20; [ $x = p4 ] && rc=54 || rc=55; fi; done; done
echo "lijsten blijven in $W"; ls -l "$W"
echo "einde $(date -u +%FT%TZ) rc=$rc"; exit $rc
