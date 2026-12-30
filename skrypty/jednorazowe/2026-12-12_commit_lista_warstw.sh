#!/usr/bin/env bash
# WorkFieldGIS 12.12.2026 — commit łatki [WF-LAYER-LIST-ROWS]:
# lista „Warstwa robocza” — tylko prawdziwe warstwy, nazwa w osobnej linii.
# STOP, gdy nie ma czego zapisać albo commit się nie uda.
# Domyślnie PRÓBA. Commit dopiero z --zapisz. scripts/build.sh (podbita wersja)
# może być zmieniony, ale NIE wchodzi do tego commitu — wejdzie z wydaniem.
set -u
cd /DATA/SOFT/GIS/QFIELD_Pro/QField || exit 1

declare -A MD5=(
  ["src/app/qml/QfMainDrawer.qml"]="43d502ff9b263299996a83ccbccdb08a"
)
OCZEKIWANE=("${!MD5[@]}")
INSTALATORY=(
  "skrypty/jednorazowe/2026-12-12_instaluj_lista_warstw.py"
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
Lista warstw roboczych: tylko warstwy, nazwa w osobnej linii [WF-LAYER-LIST-ROWS]

Piotr 10.12: „w oknie Warstwy już nie widać nazw warstw”. Zrzut 12.12
(0.14.25): nazwy ucięte do kilku liter, a pod warstwą dane_FR osiem
wierszy z tym samym licznikiem 52.

- lista brała płaski model drzewa razem z wierszami legendy; wiersz
  kategorii stylu zwraca wskaźnik warstwy-rodzica i udawał osobną
  warstwę — teraz tylko wiersze typu Warstwa
- nazwa ma własną linię na całą szerokość, przyciski linię niżej
  (w jednym rzędzie z ośmioma przyciskami zostawało jej ok. 70 px)
- zrzut 12.12 16:02 (0.14.26): „Tak jest dużo lepiej”

Instalator: skrypty/jednorazowe/2026-12-12_instaluj_lista_warstw.py

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "--- po commicie"
git log -1 --stat --format='%h %ci %s'
