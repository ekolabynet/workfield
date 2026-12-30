#!/usr/bin/env bash
# WorkFieldGIS 29.12.2026 — commit podkładu OSM z pliku kafli [WF-OSM-OFFLINE].
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_commit_osm_offline.sh
#
# Domyślnie PRÓBA: pokazuje stan i sprawdza pliki, nic nie zmienia.
# Commit: bash 2026-12-29_commit_podglad_mapy.sh --zapisz
# Nie robi push. Wysyłka na GitHub osobno, po zgodzie.

set -u
REPO="${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}"
DL="${WF_DL:-/home/piotr/Pobrane}"
ZAPISZ=0
[ "${1:-}" = "--zapisz" ] && ZAPISZ=1
stop() { echo "STOP: $*"; exit 1; }

cd "$REPO" || stop "brak $REPO"

echo "== Stan"
echo "gałąź: $(git branch --show-current)"
git log -1 --oneline
[ "$(git branch --show-current)" = "development" ] || stop "to nie jest gałąź development"
git diff --stat HEAD

echo "== Zmienione pliki śledzone"
EXPECTED="scripts/dev_version.txt
src/app/qml/QgisMobileapp.qml
src/core/utils/narzedziaprojektu.cpp"
CHANGED=$(git diff --name-only HEAD | sort)
echo "$CHANGED"
[ -n "$CHANGED" ] || stop "nie ma zmian do zapisania (commit już zrobiony?)"
[ "$CHANGED" = "$EXPECTED" ] || { echo "--- oczekiwane:"; echo "$EXPECTED"; stop "zmienione są inne pliki niż oczekiwane — nie commituję w ciemno"; }

echo "== Sumy kontrolne kodu"
C=$(md5sum src/core/utils/narzedziaprojektu.cpp | cut -d' ' -f1)
Q=$(md5sum src/app/qml/QgisMobileapp.qml | cut -d' ' -f1)
echo "   narzedziaprojektu.cpp $C"
echo "   QgisMobileapp.qml     $Q"
[ "$C" = "6021f33e46830acb2ecc3b924950df65" ] || stop "narzedziaprojektu.cpp ma inne md5 niż po łatce OSM offline"
[ "$Q" = "fd9af52859f78d576240bb5ec5488d39" ] || stop "QgisMobileapp.qml ma inne md5 niż po łatce OSM offline"
echo "   dev_version.txt: $(cat scripts/dev_version.txt)"

echo "== Instalatory do skrypty/jednorazowe/ (kopia, nie przeniesienie)"
ADD=""
while read -r NAME SUM; do
  [ -z "$NAME" ] && continue
  SRC="$DL/$NAME"
  DST="skrypty/jednorazowe/$NAME"
  if [ -f "$DST" ]; then
    [ "$(md5sum "$DST" | cut -d' ' -f1)" = "$SUM" ] || stop "$DST już jest i ma inne md5"
    echo "   jest już: $DST"
    ADD="$ADD $DST"
    continue
  fi
  if [ ! -f "$SRC" ]; then
    echo "   UWAGA: brak $SRC — pomijam ten plik"
    continue
  fi
  [ "$(md5sum "$SRC" | cut -d' ' -f1)" = "$SUM" ] || stop "$SRC ma inne md5 niż $SUM (inny plik o tej nazwie?)"
  echo "   do skopiowania: $NAME ($SUM)"
  if [ "$ZAPISZ" -eq 1 ]; then
    cp -p "$SRC" "$DST" || stop "kopia $NAME nie udała się"
  fi
  ADD="$ADD $DST"
done <<'LISTA'
2026-12-29_instaluj_osm_offline.py 78da0704c362c4324783d5ae387be4ec
2026-12-29_commit_podglad_mapy.sh dfcc07e92aa61aa9338d491a4abeeef1
LISTA

if [ "$ZAPISZ" -ne 1 ]; then
  echo
  echo "PRÓBA zakończona — nic nie zmieniono. Commit: bash $0 --zapisz"
  exit 0
fi

echo "== Commit"
git add -u || stop "git add -u nie powiódł się"
# shellcheck disable=SC2086
[ -n "$ADD" ] && { git add $ADD || stop "git add instalatorów nie powiódł się"; }
git commit -F - <<'KONIEC' || stop "git commit nie powiódł się"
Podkład OSM z pliku kafli w katalogu projektu (praca bez sieci)

Podkład „OpenStreetMap — wektorowa” brał kafle zawsze z sieci (OpenFreeMap).
Pomiar 29.12: w nowym miejscu ok. 2,5 raza wolniej niż z pamięci podręcznej,
rano 13 s na widok; w terenie sieci często nie ma.

- [WF-OSM-OFFLINE] ensureOsmVectorBasemap szuka KAFLE_*.mbtiles (kafle
  wektorowe pbf, np. z wtyczki Urban „Kafle OSM”) w katalogu projektu
  i w podkatalogu kafle; przy kilku plikach ostatni po nazwie (data w nazwie)
- istniejący podkład przechodzi na plik: ten sam styl, ta sama warstwa
  w legendzie; nowy podkład powstaje z pliku także bez sieci
- gdy pliku już nie ma, podkład wraca do kafli z sieci (jeśli jest sieć)
- QgisMobileapp.qml: zmiana źródła zapisywana jak dodanie podkładu
  (sourceChanged), gdy projekt nie miał niezapisanych zmian
- log [WF-OSM-OFFLINE]: plik, MB, poziomy, zasięg
- licznik DEV: scripts/dev_version.txt
- instalator i skrypt commita podglądu mapy w skrypty/jednorazowe/

Sprawdzone: PyQGIS 3.34 (setDataSource xyz -> mbtiles zachowuje styl,
identyfikator i znacznik podkładu; ścieżka względna w projekcie; powrót do
sieci); telefon DEV 0.17.19 z KAFLE_OPENFREEMAP_2026-12-29_FRO.mbtiles
(md5 90ecf368…): „warstwa poprawna: tak”, projekt zapisany.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC

echo "== Po commicie"
git log -1 --stat | head -n 30
git status --short | grep -v '^??' || echo "   brak zmian w plikach śledzonych"
echo "GOTOWE. Push na GitHub osobno, po zgodzie."
