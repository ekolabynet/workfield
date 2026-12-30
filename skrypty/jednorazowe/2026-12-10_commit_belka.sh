#!/usr/bin/env bash
# WorkFieldGIS 10.12.2026 — commit łatek [WF-TOPBAR-SOLID] i [WF-TOPBAR-SLIM]:
# stała, niższa górna belka na telefonie; mapa zaczyna się pod nią.
# Od tej wersji: STOP, gdy nie ma czego zapisać albo commit się nie uda
# (14:04 drugi terminal przeszedł dalej do builda po pustym commicie).
# Domyślnie PRÓBA. Commit dopiero z --zapisz. scripts/build.sh (podbita wersja)
# może być zmieniony, ale NIE wchodzi do tego commitu — wejdzie z wydaniem.
set -u
cd /DATA/SOFT/GIS/QFIELD_Pro/QField || exit 1

declare -A MD5=(
  ["src/app/qml/QgisMobileapp.qml"]="64cfb8494783b048e19ad717777e3970"
)
OCZEKIWANE=("${!MD5[@]}")
INSTALATORY=(
  "skrypty/jednorazowe/2026-12-10_instaluj_belka_stala.py"
  "skrypty/jednorazowe/2026-12-10_instaluj_belka_nizsza.py"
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
Stała, niższa górna belka na telefonie; mapa pod nią [WF-TOPBAR-SOLID]

Pomiar z telefonu 14:04 ([WF-SEARCH-POS]): „belka h=0” — belka rysowała
się, ale aplikacja liczyła ją jako 0 px. Nagłówek okna (Loader) miał jawną
wysokość równą wysokości belki; na starcie belka jest ukryta (ekran
powitalny), Loader ściskał ją do 0, a w Qt6 to zrywa jej wiązanie. Stąd
od 0.14.16 lupa, pole wyszukiwania i dymek chowały się pod belką.

- Loader nagłówka bierze implicitHeight; belka podaje implicitHeight
  (pulpit: chrom z implicitHeight 30, bez zmian)
- Piotr 14:06: belka przestaje pływać — kryjące tło na całą szerokość
  razem z pasem systemu; mapa na telefonie zaczyna się pod belką
  (topBarInset — mapa nie skacze, gdy belkę zasłania ekran Warstw)
- przyciski i pole wyszukiwania nie doliczają już wysokości belki
- Piotr 14:27 [WF-TOPBAR-SLIM]: niższa belka (zawartość ok. 97 → 71 px)
  i cienka linia między wierszem warstwy a wierszem współrzędnych
- zrzuty 14:35–14:36: belka i pole wyszukiwania na swoim miejscu

Instalatory: skrypty/jednorazowe/2026-12-10_instaluj_belka_stala.py,
skrypty/jednorazowe/2026-12-10_instaluj_belka_nizsza.py

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "--- po commicie"
git log -1 --stat --format='%h %ci %s'
