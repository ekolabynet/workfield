#!/usr/bin/env bash
# WorkFieldGIS 30.12.2026 — commit pracy z 29–30.12: katalog podkładów (i poprawki z telefonu),
# panele warstw (strzałki, pełne nazwy, ustawienia), „Ostatnie projekty” w oknie „Otwórz projekt”.
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-30_commit_podklady_panele_projekty.sh
#
# Domyślnie PRÓBA: pokazuje stan i sprawdza pliki, nic nie zmienia.
# Commit: bash skrypty/jednorazowe/2026-12-30_commit_podklady_panele_projekty.sh --zapisz
# Nie robi push. Wysyłka na GitHub osobno, po zgodzie.
# Zastępuje 2026-12-29_commit_okna_podkladow.sh (nieuruchomiony z --zapisz; oczekiwał starszych md5).

set -u
REPO="${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}"
DL="${WF_DL:-/home/piotr/Pobrane}"
SELF="skrypty/jednorazowe/2026-12-30_commit_podklady_panele_projekty.sh"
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
EXPECTED="src/app/qml/QfBasemapScreen.qml
src/app/qml/QfDaneWysokosciowe.qml
src/app/qml/QfFileBrowser.qml
src/app/qml/QfMainDrawer.qml
src/app/qml/QfPodklady.qml
src/app/qml/QfSekcjaModulow.qml
src/app/qml/QfSettingsTeren.qml
src/app/qml/QgisMobileapp.qml
src/core/utils/narzedziaprojektu.cpp
src/core/utils/narzedziaprojektu.h
src/gui/qml/QfLegend.qml"
CHANGED=$(git diff --name-only HEAD | sort)
echo "$CHANGED"
[ -n "$CHANGED" ] || stop "nie ma zmian do zapisania (commit już zrobiony?)"
# licznik DEV może, ale nie musi być zmieniony (build na telefon go podbija)
CODE=$(echo "$CHANGED" | grep -v '^scripts/dev_version.txt$')
[ "$CODE" = "$EXPECTED" ] || { echo "--- oczekiwane (plus ewentualnie scripts/dev_version.txt):"; echo "$EXPECTED"; stop "zmienione są inne pliki niż oczekiwane — nie commituję w ciemno"; }

echo "== Sumy kontrolne (stan po wszystkich łatkach z 29–30.12)"
while read -r SUM FILE; do
  [ -z "$FILE" ] && continue
  [ -f "$FILE" ] || stop "brak $FILE"
  NOW=$(md5sum "$FILE" | cut -d' ' -f1)
  echo "   $NOW  $FILE"
  [ "$NOW" = "$SUM" ] || stop "$FILE ma md5 $NOW, oczekiwane $SUM"
done <<'SUMY'
1f98bd3b0444086afa756d41ba39092e src/app/qml/QfBasemapScreen.qml
69a65ee87468450ab5d0f5c77c9c6b1f src/app/qml/QfDaneWysokosciowe.qml
a19ed901d101219353102a2e1cc7577e src/app/qml/QfFileBrowser.qml
d72443d9f19c47c8791e6de8ed11244e src/app/qml/QfMainDrawer.qml
1db158d2cfa014654d21f10d7d0ad8e9 src/app/qml/QfPodklady.qml
42aadc38a312141b8ed18be9d6419d22 src/app/qml/QfSekcjaModulow.qml
9e31d773ba4707c6f38967a5e2cd64e3 src/app/qml/QfSettingsTeren.qml
fa1442e8d03340ff2cd26d52bb9fceed src/app/qml/QgisMobileapp.qml
685e1546eecc896cd8b4ee7805fbfc3b src/core/utils/narzedziaprojektu.cpp
0eaf678fc81f27d7f265024a0281a9d7 src/core/utils/narzedziaprojektu.h
96684afea973082865961d1789cba015 src/gui/qml/QfLegend.qml
4daef1b1710dee096b3ac485892d9b4e skrypty/katalog_podkladow.py
SUMY
echo "   dev_version.txt: $(cat scripts/dev_version.txt)"

echo "== Nowe pliki"
ADD="skrypty/katalog_podkladow.py"
echo "   skrypty/katalog_podkladow.py"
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
2026-12-29_commit_osm_offline.sh 52ca69474af122e98f87aba61fc4a679
2026-12-29_instaluj_okna_podkladow.py 48c547ab81050bd55de6a0c81ead1df2
2026-12-29_instaluj_katalog_podkladow.py 2152e4b1b32043d631683138c75ff19d
2026-12-29_instaluj_wejscie_podkladow.py 60d28e1a69a1d588e9669135db4c3043
2026-12-29_instaluj_wyszukiwarka_uslug.py 32ee92e53623bb24cacb4a56fc36671d
2026-12-29_instaluj_czytelnosc_podkladow.py 3c869c83cc90b68d8eef624f0dc6f25b
2026-12-29_instaluj_podklad_zamrozenie.py d8ad3574567102d3d822929917353376
2026-12-29_instaluj_podklad_czekanie.py 0c91adedcf4d94f67312479d3658c58f
2026-12-30_instaluj_podklady_um_gdal.py 280e8137f5a0a8532df07c8fbdd50a1b
2026-12-30_instaluj_strzalki_legendy.py 128b3063894dab86f3255ef3f3eb310e
2026-12-30_instaluj_strzalki_legendy_1do1.py a0ee869088afad7c22feaa4d8494f622
2026-12-30_instaluj_panele_warstw.py 1b85050f4a6f4e4896a709a4fbbb2309
2026-12-30_instaluj_ostatnie_projekty.py 2cf9da808f6b13153ba0202cafb5aeaf
2026-12-30_instaluj_otworz_projekt_filtr.py 0aa8bd733ae726ab578230f486db048c
2026-12-30_instaluj_ostatnie_projekty_cad.py 51b6d9dcb9e1275270b6bfe49f575e69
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
Podkłady: katalog i jedno okno; panele warstw; ostatnie projekty

Podkłady (29–30.12):
- [WF-BASEMAP-CATALOG] okno „Podkłady” to katalog: 205 warstw (świat,
  GUGiK, UM Warszawa z wtyczki Urban), wyszukiwarka bez ogonków, najczęściej
  używane, filtry zasięg / temat / format i zapis, drzewo zasięg → serwer →
  warstwy, plakietki formatu, zapisu (z praw) i aktualności; BDOT500 z wyborem
  warstwy, EGiB działki i budynki (WMS KIEG, WFS), arkusze ORTO, NMT, NMPT,
  CHM i warstwice otwierają „Pobieranie do projektu”
- skrypty/katalog_podkladow.py: generator danych katalogu z catalog.py Urbana
- [WF-BASEMAP-ENTRY] lewa szuflada, karta modułu i „Jak zacząć” otwierają
  katalog wprost; okno pośrednie QfPodklady wyłączone z drogi
- [WF-BASEMAP-EZIUDP] „Wyszukaj inne usługi” (EZiUDP w przeglądarce)
- [WF-BASEMAP-READ] czytelność na ciemnym tle
- [WF-BASEMAP-FREEZE] wywrotka po dodaniu podkładu na telefonie (SEGV
  w QfFlatLayerTreeModelBase::data): lista legendy zamrożona na czas dodania
  i przeniesienia na dół, potem zbudowana od nowa
- [WF-BASEMAP-BUSY] okienko „Dodaję podkład…”, kolejne kliknięcia pomijane
- [WF-BASEMAP-GDALWMS] warstwy portalu mapa.um.warszawa.pl przez GDAL, bez
  opisu usługi (3,3 MB / 4606 warstw — dostawca WMS QGIS go nie przyjmował)
- layerTreeBridge na telefonie bywa pusty — sprawdzany

Panele warstw (30.12):
- [WF-LEGEND-ARROWS] strzałki kolejności w legendzie rysowane jako trójkąt
  1:1, rozmiar z ustawień (8–24 px); w zaznaczonym wierszu dolna strzałka nie
  wypada już za krawędź (szerokość nazwy uwzględnia ołówek)
- [WF-LAYER-NAMES-WRAP] pełne nazwy warstw w panelu Warstwy, łamane na
  kolejne wiersze — przełącznik w Ustawieniach → Teren → Panele warstw

Ostatnie projekty (30.12):
- [WF-RECENT-PROJECTS] w oknie „Otwórz projekt” pasek ostatnich projektów:
  miniatura, liczba obiektów w bazie (· CAD, gdy jest rysunek), data
  ostatniej edycji, folder / karta SD / „otwarty teraz”;
  NarzedziaProjektu.podsumowanieProjektu() czyta bazy wyłącznie do odczytu
  (immutable — nic nie powstaje obok danych)
- [WF-OPEN-ONLY-PROJECTS] przełącznik „tylko projekty” / „wszystkie pliki”
  przy otwieraniu projektu (domyślnie tylko .qgs i .qgz, wybór pamiętany)

- licznik DEV: scripts/dev_version.txt
- instalatory z 29–30.12 i skrypt commita OSM offline w skrypty/jednorazowe/

Sprawdzone: qmllint bez błędów składni; atrapa Qt6 (PySide6); funkcja C++
na danych testowych; pulpit: zrzuty 29.12 22:19–22:42, 30.12 06:48–07:37;
telefon DEV 0.17.21+: katalog, dodawanie podkładów bez wywrotki, okienko
dodawania.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC

echo "== Po commicie"
git log -1 --stat | head -n 40
git status --short | grep -v '^??' || echo "   brak zmian w plikach śledzonych"
echo "GOTOWE. Push na GitHub osobno, po zgodzie."
