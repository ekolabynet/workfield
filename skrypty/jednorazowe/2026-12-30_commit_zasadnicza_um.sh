#!/usr/bin/env bash
# WorkFieldGIS 30.12.2026 [WF-UM-OBJECTS] — commit: mapa zasadnicza UM w katalogu „Podkłady”
# (BDOT500, GESUT, gestorzy sieci; styl jak w Urbanie; drzewo warstw). Kroki 1–3 z 30.12, 11:35–13:17.
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-30_commit_zasadnicza_um.sh
#
# Domyślnie PRÓBA: pokazuje stan i sprawdza pliki, nic nie zmienia.
# Commit: bash skrypty/jednorazowe/2026-12-30_commit_zasadnicza_um.sh --zapisz
# Nie robi push. Wysyłka na GitHub osobno, po zgodzie.

set -u
REPO="${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}"
DL="${WF_DL:-/home/piotr/Pobrane}"
SELF="skrypty/jednorazowe/2026-12-30_commit_zasadnicza_um.sh"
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
EXPECTED="skrypty/katalog_podkladow.py
src/app/qml/QfBasemapScreen.qml
src/core/CMakeLists.txt
src/core/qfcore.cpp"
CHANGED=$(git diff --name-only HEAD | sort)
echo "$CHANGED"
[ -n "$CHANGED" ] || stop "nie ma zmian do zapisania (commit już zrobiony?)"
# licznik DEV może, ale nie musi być zmieniony (build na telefon go podbija)
CODE=$(echo "$CHANGED" | grep -v '^scripts/dev_version.txt$')
[ "$CODE" = "$EXPECTED" ] || { echo "--- oczekiwane (plus ewentualnie scripts/dev_version.txt):"; echo "$EXPECTED"; stop "zmienione są inne pliki niż oczekiwane — nie commituję w ciemno"; }

echo "== Sumy kontrolne (stan po krokach 1–3)"
while read -r SUM FILE; do
  [ -z "$FILE" ] && continue
  [ -f "$FILE" ] || stop "brak $FILE"
  NOW=$(md5sum "$FILE" | cut -d' ' -f1)
  echo "   $NOW  $FILE"
  [ "$NOW" = "$SUM" ] || stop "$FILE ma md5 $NOW, oczekiwane $SUM"
done <<'SUMY'
a31c873d06e167dfa9aadd64a64e7815 src/app/qml/QfBasemapScreen.qml
d4ecdfdbffe4dad23d70599ca036385b skrypty/katalog_podkladow.py
51eb114f100f760de4da2380850c229a src/core/qfcore.cpp
fd9cc2c6c09c637b9d211d0b70892229 src/core/CMakeLists.txt
9bb84d5e9156cede84239a0f2b9a2d7f src/core/utils/ummapobjects.h
2e5d6b54cde87033f56fb23b788f8f1b src/core/utils/ummapobjects.cpp
SUMY
echo "   dev_version.txt: $(cat scripts/dev_version.txt)"

echo "== Nowe pliki"
ADD="src/core/utils/ummapobjects.h src/core/utils/ummapobjects.cpp"
echo "   src/core/utils/ummapobjects.h"
echo "   src/core/utils/ummapobjects.cpp"
if [ -f "$SELF" ]; then
  echo "   $SELF"
  ADD="$ADD $SELF"
else
  echo "   UWAGA: brak $SELF — skrypt commita nie wejdzie do repozytorium"
fi

echo "== Instalatory do skrypty/jednorazowe/ (kopia, nie przeniesienie)"
while read -r NAME SUM; do
  [ -z "$NAME" ] && continue
  SRC="$DL/$NAME"
  DST="skrypty/jednorazowe/$NAME"
  if [ -f "$DST" ]; then
    [ "$(md5sum "$DST" | cut -d' ' -f1)" = "$SUM" ] || stop "$DST już jest i ma inne md5"
    echo "   jest już: $NAME"
    ADD="$ADD $DST"
    continue
  fi
  if [ ! -f "$SRC" ]; then
    echo "   UWAGA: brak $SRC — pomijam ten plik"
    continue
  fi
  [ "$(md5sum "$SRC" | cut -d' ' -f1)" = "$SUM" ] || stop "$SRC ma inne md5 niż $SUM (inny plik o tej nazwie?)"
  echo "   do skopiowania: $NAME"
  if [ "$ZAPISZ" -eq 1 ]; then
    cp -p "$SRC" "$DST" || stop "kopia $NAME nie udała się"
  fi
  ADD="$ADD $DST"
done <<'LISTA'
2026-12-30_instaluj_bdot500_um.py 704ade7cb5171d9555acb480ca57a45c
2026-12-30_instaluj_zasadnicza_um_styl.py 29cf1fbbd4a3dfa391cb40cb193f8cf4
2026-12-30_instaluj_zasadnicza_um_drzewo.py a1db3a0edbbcf760b2bdcf8cd05acc59
LISTA

if [ "$ZAPISZ" -ne 1 ]; then
  echo
  echo "PRÓBA zakończona — nic nie zmieniono. Commit: bash $SELF --zapisz"
  exit 0
fi

echo "== Commit"
git add -u || stop "git add -u nie powiódł się"
# shellcheck disable=SC2086
git add $ADD || stop "git add nowych plików nie powiódł się"
git commit -F - <<'KONIEC' || stop "git commit nie powiódł się"
Podkłady: mapa zasadnicza UM (BDOT500, GESUT, gestorzy) z widoku mapy

- [WF-UM-OBJECTS] nowa pozycja katalogu „BDOT500, GESUT, gestorzy sieci —
  obiekty z widoku mapy”: obiekty mapy zasadniczej portalu
  mapa.um.warszawa.pl tym samym mechanizmem co wtyczka Urban (usługa
  „dataserver” portalu, kafle 250 m, płaskie współrzędne zamieniane na pary,
  podział pełnego kafla, duplikaty po identyfikatorze serwera)
- reguła wydania publicznego Urbana: publiczny podgląd, nie pełne bazy;
  najwyżej 1 km² na jedno pobranie, tylko Warszawa; plik w folderze
  „podklady” projektu z metryczką (źródło, data, warunki Urzędu, właściciel
  zbioru przy danych gestorów); raz pytanie o warunki Urzędu
- src/core/utils/ummapobjects.{h,cpp}: pobieranie asynchroniczne, zapis
  GeoPackage poza głównym wątkiem, postęp i przerwanie; singleton UmMapObjects
- styl jak w Urbanie: BDOT500 według kodu obiektu (Dz.U. 2021 poz. 1385),
  znaki w metrach, drzewa jak na arkuszu, opisy nawierzchni od 1:1000;
  GESUT i gestorzy w kolorach sieci, opisy przewodów od 1:2500; wzór trawnika
  od 1:2500 (telefon)
- drzewo warstw: zbiór → zwinięta pozycja → warstwy, krótkie nazwy; kolejność
  rysowania: sieci nad BDOT500, punkty nad liniami nad powierzchniami
- „Nadaj styl i uporządkuj warstwy pobrane wcześniej”: styl i drzewo także
  dla wcześniejszych pobrań (przy zamrożonej liście legendy)
- skrypty/katalog_podkladow.py: serwer um_bdot, format „portal”
- licznik DEV: scripts/dev_version.txt (gdy był build)
- instalatory kroków 1–3 w skrypty/jednorazowe/

Sprawdzone: test C++ na nagranych odpowiedziach serwera (QGIS 3.34),
qmllint, atrapa Qt6 (PySide6); pulpit u Piotra 30.12: 12:36 (BDOT500),
13:00 (GESUT, gestorzy, styl), 13:17 (drzewo) — „wszystko działa”.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC

echo "== Po commicie"
git log -1 --stat | head -n 40
git status --short | grep -v '^??' || echo "   brak zmian w plikach śledzonych"
echo "GOTOWE. Push na GitHub osobno, po zgodzie."
