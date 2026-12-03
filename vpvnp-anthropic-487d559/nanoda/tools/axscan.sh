#!/usr/bin/env bash
# axscan.sh <export.ndjson> [verwachte declaratie, bijv. LtsBridge.bridge]
#
# Leest een lean4export-bestand (NDJSON, formaat 3.1.x) als GEGEVENS en meldt:
#   - de metadata-regel en het aantal records per soort;
#   - elk axioma-record, met de naam per component opgebouwd (niet als platte string,
#     vanwege nanoda-issue #94: een eendelige naam «Quot.sound» is niet Quot.sound);
#   - of de verwachte declaratie (thm/def) erin staat.
# Toegestaan zijn alleen de namen [propext], [Classical, choice] en [Quot, sound].
# Alleen bash, sed en grep (de checker heeft geen python of awk nodig).
#
# Exitcodes: 0 alleen toegestane axioma's (en verwachte declaratie aanwezig, als gevraagd)
#            3 een niet-toegestaan axioma      4 bestand niet te lezen zoals verwacht
#            5 verwachte declaratie ontbreekt
set -uo pipefail
F=${1:?exportbestand ontbreekt}; WANT=${2:-}
[[ -r $F ]] || { echo "axscan: kan $F niet lezen"; exit 4; }
US=$'\x1f'

echo "axscan: $F"
echo "meta: $(head -1 "$F")"
head -1 "$F" | grep -q '"format":{"version":"3\.1\.' || { echo "axscan: geen formaat 3.1.x"; exit 4; }
echo "regels: $(wc -l < "$F")"
for k in axiom def thm opaque quot inductive; do
  printf '  %-9s %s\n' "$k" "$(grep -c "^{\"$k\":" "$F")"
done

declare -A PRE STR KEY
nbad=0; ndup=0
while IFS= read -r line; do
  if [[ $line =~ ^\{\"in\":([0-9]+),\"str\":\{\"pre\":([0-9]+),\"str\":\"(.*)\"\}\}$ ]]; then
    id=${BASH_REMATCH[1]}; PRE[$id]=${BASH_REMATCH[2]}; STR[$id]="s:${BASH_REMATCH[3]}"
  elif [[ $line =~ ^\{\"in\":([0-9]+),\"num\":\{\"i\":([0-9]+),\"pre\":([0-9]+)\}\}$ ]]; then
    id=${BASH_REMATCH[1]}; PRE[$id]=${BASH_REMATCH[3]}; STR[$id]="n:${BASH_REMATCH[2]}"
  else
    nbad=$((nbad+1)); (( nbad <= 3 )) && echo "axscan: onbekende naamregel: ${line:0:200}"; continue
  fi
  k="${PRE[$id]}|${STR[$id]}"
  [[ -n ${KEY[$k]:-} ]] && ndup=$((ndup+1))
  KEY[$k]=$id
done < <(grep '^{"in":' "$F")
echo "namen: ${#PRE[@]} (onleesbaar: $nbad, dubbel: $ndup)"
(( nbad == 0 )) || exit 4

# naam -> componenten, gescheiden door \x1f; weergave met punten, componenten met een punt als «…»
resolve() {
  local id=$1 out="" n=0 c
  while [[ $id != 0 ]]; do
    [[ -n ${PRE[$id]:-} ]] || { echo "?onbekend:$id"; return; }
    c=${STR[$id]}
    out="$c${out:+$US$out}"; id=${PRE[$id]}; n=$((n+1))
    (( n > 10000 )) && { echo "?cyclus"; return; }
  done
  echo "$out"
}
show() {
  local IFS=$US p s=""; read -r -a p <<<"$1"
  for c in "${p[@]}"; do
    c=${c#s:}; c=${c#n:}
    [[ $c == *.* ]] && c="«$c»"
    s="${s:+$s.}$c"
  done
  echo "$s"
}

bad=0; nax=0
while IFS= read -r line; do
  [[ $line =~ \"name\":([0-9]+) ]] || { echo "axscan: axioma-record zonder naam: ${line:0:200}"; exit 4; }
  r=$(resolve "${BASH_REMATCH[1]}"); nax=$((nax+1))
  case $r in
    "s:propext"|"s:Classical${US}s:choice"|"s:Quot${US}s:sound") echo "  axioma $(show "$r"): toegestaan" ;;
    *) echo "  axioma $(show "$r"): NIET TOEGESTAAN"; bad=1 ;;
  esac
done < <(grep '^{"axiom":' "$F")
echo "axioma-records: $nax"

rc=0
(( bad )) && { echo "axscan: NIET-TOEGESTAAN AXIOMA"; rc=3; }
if [[ -n $WANT ]]; then
  id=0; IFS=. read -r -a parts <<<"$WANT"
  for c in "${parts[@]}"; do id=${KEY["$id|s:$c"]:-}; [[ -n $id ]] || break; done
  if [[ -z $id ]]; then
    echo "axscan: naam $WANT komt niet voor"; (( rc )) || rc=5
  else
    n=$(grep -cE "^\{\"(thm|def)\":.*\"name\":$id[,}]" "$F")
    echo "verwachte declaratie $WANT (naam-id $id): $n thm/def-record(s)"
    [[ $n == 1 ]] || { (( rc )) || rc=5; }
  fi
fi
echo "axscan: exit $rc"
exit "$rc"
