#!/usr/bin/env bash
# WorkFieldGIS 10.12.2026 — commit łatek [WF-SEARCH-UI] i [WF-SEARCH-UI-2]:
# pole wyszukiwania bez listy kategorii, kategorie w Ustawieniach.
# Domyślnie PRÓBA. Commit dopiero z --zapisz. scripts/build.sh (podbita wersja)
# może być zmieniony, ale NIE wchodzi do tego commitu — wejdzie z wydaniem.
set -u
cd /DATA/SOFT/GIS/QFIELD_Pro/QField || exit 1

declare -A MD5=(
  ["src/gui/qml/QfLocatorItem.qml"]="d896b88eb0374a1c0faa378adb215a6f"
  ["src/gui/qml/QfLocatorSettings.qml"]="6531580c6afe5acbf8b10f243d91ef45"
  ["src/app/qml/QfSettings.qml"]="d3d71f44c740e128af036331ce0293e0"
  ["src/app/qml/QgisMobileapp.qml"]="a8cc2ecc06ac34662d649eb8c5b29ed1"
)
OCZEKIWANE=("${!MD5[@]}")
INSTALATORY=(
  "skrypty/jednorazowe/2026-12-10_instaluj_wyszukiwanie.py"
  "skrypty/jednorazowe/2026-12-10_instaluj_kategorie_kolory.py"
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

if [ $STOP -ne 0 ]; then
  echo "Nic nie zacommitowano."
  exit 1
fi
if [ "${1:-}" != "--zapisz" ]; then
  echo "PRÓBA: wszystko się zgadza (scripts/build.sh zostaje poza commitem). Commit: dodaj --zapisz"
  exit 0
fi

git add -- "${OCZEKIWANE[@]}" "${INSTALATORY[@]}"
git commit -F - <<'KONIEC'
Pole wyszukiwania bez listy kategorii, kategorie w Ustawieniach [WF-SEARCH-UI]

Piotr 10.12 10:29 (telefon): po dotknięciu lupy rozwijała się lista
kategorii z pełnymi opisami, a pole wpisywania leżało pod górną belką.

- pod otwartym, pustym polem zostaje tylko link „Ustawienia wyszukiwania”
- Ustawienia → mapa: wiersz „Kategorie wyszukiwania” z przyciskiem „Ustaw…”
- okno kategorii: opisy tylko z włączonym „Pokazuj objaśnienia pod
  pozycjami”, jak w reszcie Ustawień; napisy przy polach wyboru w barwie
  motywu (w ciemnym były ciemne na ciemnym); tytuł „Kategorie wyszukiwania”
- dziennik [WF-SEARCH-POS]: gdzie stoi otwarte pole względem dolnej
  krawędzi belki (pulpit: pole y=38, belka do 30)

Instalatory: skrypty/jednorazowe/2026-12-10_instaluj_wyszukiwanie.py,
skrypty/jednorazowe/2026-12-10_instaluj_kategorie_kolory.py

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "--- po commicie"
git log -1 --stat --format='%h %ci %s'
