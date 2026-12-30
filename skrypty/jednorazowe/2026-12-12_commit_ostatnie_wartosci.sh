#!/usr/bin/env bash
# WorkFieldGIS 12.12.2026 — commit łatki [WF-REMEMBER-ALL]:
# pinezka „zapamiętaj wartość” przy każdym edytowalnym polu.
# STOP, gdy nie ma czego zapisać albo commit się nie uda.
# Domyślnie PRÓBA. Commit dopiero z --zapisz. scripts/build.sh (podbita wersja)
# może być zmieniony, ale NIE wchodzi do tego commitu — wejdzie z wydaniem.
set -u
cd /DATA/SOFT/GIS/QFIELD_Pro/QField || exit 1

declare -A MD5=(
  ["src/gui/qfattributeformmodelbase.cpp"]="37ac19b6e3117909c172713cf9b1abe9"
  ["src/core/qffeaturemodel.cpp"]="47c2334f8565291d24a2417788e8c673"
  ["src/core/qfprojectinfo.cpp"]="ce2a91b97bb354879e1d7347b9567a62"
)
OCZEKIWANE=("${!MD5[@]}")
INSTALATORY=(
  "skrypty/jednorazowe/2026-12-12_instaluj_ostatnie_wartosci.py"
)

echo "gałąź: $(git rev-parse --abbrev-ref HEAD)"
echo "ostatni commit: $(git log -1 --format='%h %ci %s')"
echo "--- git diff --stat HEAD"
git diff --stat HEAD
echo "---"

STOP=0
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || { echo "STOP: nie jestem na gałęzi development"; STOP=1; }
[ -n "$(git diff --cached --name-only)" ] && { echo "STOP: w indeksie już coś czeka — najpierw: git status"; STOP=1; }
while IFS= read -r plik; do
  [ -z "$plik" ] && continue
  [ "$plik" = "scripts/build.sh" ] && continue
  [ -n "${MD5[$plik]+x}" ] || { echo "STOP: zmieniony plik spoza listy: $plik"; STOP=1; }
done < <(git diff --name-only HEAD)
for o in "${OCZEKIWANE[@]}"; do
  jest=$(md5sum "$o" | cut -d' ' -f1)
  [ "$jest" = "${MD5[$o]}" ] || { echo "STOP: $o ma md5 $jest, oczekiwane ${MD5[$o]}"; STOP=1; }
done
for i in "${INSTALATORY[@]}"; do
  [ -f "$i" ] || { echo "STOP: nie ma $i"; STOP=1; }
done

if git diff --quiet HEAD -- "${OCZEKIWANE[@]}"; then
  echo "STOP: pliki są już zapisane w repozytorium — nie ma czego commitować"; STOP=1
fi

if [ $STOP -ne 0 ]; then
  echo "Nic nie zacommitowano."
  exit 1
fi
if [ "${1:-}" != "--zapisz" ]; then
  echo "PRÓBA: wszystko się zgadza (scripts/build.sh zostaje poza commitem). Commit: dodaj --zapisz"
  exit 0
fi

git add -- "${OCZEKIWANE[@]}" "${INSTALATORY[@]}"
git commit -F - <<'KONIEC' || { echo "STOP: commit się nie udał"; exit 1; }
Pinezka „zapamiętaj wartość” przy każdym polu formularza [WF-REMEMBER-ALL]

Piotr po terenie (Frontowa, 12.12): „nie mogłem znaleźć opcji wypełniania
formularza ostatnimi wartościami”, „nie było żadnej ikony pinezki”.

W QGIS 4 pole bez jawnie ustawionej polityki ponownego użycia ma domyślnie
NotAllowed (qgseditformconfig.cpp). Aplikacja pokazywała pinezkę tylko dla
pól z polityką inną niż NotAllowed albo dla projektów z QGIS < 4 — więc
w projektach zapisanych przez WFG (biblioteki QGIS 4) nie było jej nigdzie.

- CanRememberValue: każde pole nie tylko do odczytu
- przełączenie pinezki i odtwarzanie zapamiętanych pól po ponownym
  otwarciu projektu bez odrzucania domyślnego NotAllowed
- zrzut 12.12 16:14 (telefon): pinezki przy polach, zapamiętane „opis”

Instalator: skrypty/jednorazowe/2026-12-12_instaluj_ostatnie_wartosci.py

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "--- po commicie"
git log -1 --stat --format='%h %ci %s'
