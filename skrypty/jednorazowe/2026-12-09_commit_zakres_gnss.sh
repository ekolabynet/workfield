#!/usr/bin/env bash
# WorkFieldGIS 09.12.2026 — commit łatki [WF-EXTENT-GNSS]: projekt otwarty na całej
# Polsce przechodzi do okolicy pozycji (odbiornik albo lokalizacja telefonu).
# Domyślnie PRÓBA. Commit dopiero z --zapisz. scripts/build.sh (podbita wersja)
# może być zmieniony, ale NIE wchodzi do tego commitu — wejdzie z wydaniem.
set -u
cd /DATA/SOFT/GIS/QFIELD_Pro/QField || exit 1

declare -A MD5=(
  ["src/core/qfappinterface.h"]="649f77a0450cf13ea9aaf4d1d4bf5dd7"
  ["src/core/qfappinterface.cpp"]="bcf7d9e0285088b41d59d69e8fd20f13"
  ["src/app/qgismobileapp.cpp"]="c3bc38b25ff24b53f2144bd9c388d8fa"
  ["src/app/qml/QgisMobileapp.qml"]="1ee88c757b82330c2c5991a57c8d9f53"
  ["src/app/qml/QfMainDrawer.qml"]="878f15b8b8797a133200bc2e48e769a4"
)
OCZEKIWANE=("${!MD5[@]}")
INSTALATOR="skrypty/jednorazowe/2026-12-09_instaluj_zakres_gnss.py"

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
[ -f "$INSTALATOR" ] || { echo "STOP: nie ma $INSTALATOR"; STOP=1; }

if [ $STOP -ne 0 ]; then
  echo "Nic nie zacommitowano."
  exit 1
fi
if [ "${1:-}" != "--zapisz" ]; then
  echo "PRÓBA: wszystko się zgadza (scripts/build.sh zostaje poza commitem). Commit: dodaj --zapisz"
  exit 0
fi

git add -- "${OCZEKIWANE[@]}" "$INSTALATOR"
git commit -F - <<'KONIEC'
Projekt otwarty na całej Polsce przechodzi do okolicy pozycji [WF-EXTENT-GNSS]

Piotr 23:52 (test 0.14.17 na telefonie): pusty projekt otwierał się już
z ruchomą mapą, ale na całej Polsce (1:5 000 000) — „niech się powiększy do
okolicy pozycji”, „także pozycji GPS z telefonu”.

- po widoku „Polska” z [WF-EXTENT-FALLBACK] okno czeka do 60 s na pozycję:
  z odbiornika ustawionego w aplikacji albo z lokalizacji telefonu
  (QfAppInterface::requestPhonePosition: ostatnia znana nie starsza niż
  10 min, inaczej jedno zapytanie do 30 s)
- pierwsza pozycja ustawia widok ±250 m; jednorazowo; mapa przybliżona już
  ręcznie (skala poniżej 1:1 000 000) nie przeskakuje
- nowy projekt ze znanym środkiem (GNSS albo widok w Polsce) nie czeka
- dziennik: WorkField [WF-EXTENT-GNSS]

Instalator: skrypty/jednorazowe/2026-12-09_instaluj_zakres_gnss.py

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "--- po commicie"
git log -1 --stat --format='%h %ci %s'
