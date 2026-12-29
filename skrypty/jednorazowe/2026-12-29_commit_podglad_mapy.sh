#!/usr/bin/env bash
# WorkFieldGIS 29.12.2026 — commit łatek podglądu mapy v1–v5 i testu dużego obszaru.
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_commit_podglad_mapy.sh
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
src/core/qgsquick/qgsquickmapcanvasmap.cpp
src/core/qgsquick/qgsquickmapcanvasmap.h"
CHANGED=$(git diff --name-only HEAD | sort)
echo "$CHANGED"
[ -n "$CHANGED" ] || stop "nie ma zmian do zapisania (commit już zrobiony?)"
[ "$CHANGED" = "$EXPECTED" ] || { echo "--- oczekiwane:"; echo "$EXPECTED"; stop "zmienione są inne pliki niż oczekiwane — nie commituję w ciemno"; }

echo "== Sumy kontrolne kodu"
H=$(md5sum src/core/qgsquick/qgsquickmapcanvasmap.h | cut -d' ' -f1)
C=$(md5sum src/core/qgsquick/qgsquickmapcanvasmap.cpp | cut -d' ' -f1)
echo "   .h   $H"
echo "   .cpp $C"
[ "$H" = "12f52445300f6792b568f99ff35062af" ] || stop ".h ma inne md5 niż po v2"
[ "$C" = "a71cea02d019ea78bc08e7bc3fffabbc" ] || stop ".cpp ma inne md5 niż po teście dużego obszaru"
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
2026-12-29_instaluj_podglad_mapy.py c4d2c67f1ff131071124e16b55639d61
2026-12-29_instaluj_podglad_mapy_v2.py 9b1537208996b9f90eb3e335714fa56e
2026-12-29_instaluj_podglad_mapy_v3.py b77cd1e405f5195718a81f57cb573cc7
2026-12-29_instaluj_podglad_mapy_v4.py dd2996e7f3706e4095830ab691e9098a
2026-12-29_instaluj_podglad_mapy_v5.py 89f82cad9d8f4d6132141346f0cf889e
2026-12-29_instaluj_test_duzego_obszaru.py 7e70c7985aa17d4205e1ba279881dc14
2026-12-29_wydaj_dev_0.17.10.sh d4e2b4887f045c8e14a376852ba7260c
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
Podgląd otoczenia mapy nie znika przy przesuwaniu; pomiar dużego obszaru

Po przesunięciu mapy korony, etykiety i podkłady pojawiały się ok. 1,5 s
później, także w miejscach już oglądanych. Przyczyna (zachowanie QFielda):
pierwsze częściowe odświeżenie nowego widoku zrzucało gotowy podgląd 8 pól
wokół ekranu, a etykiety w podglądzie były wyłączone.

- [WF-PREVIEW-KEEP] stary obraz z podglądem zostaje do końca rysowania
  (najwyżej 4 s, ustawienie WorkField/previewKeepMs)
- [WF-PREVIEW-COVER] decyzja po pokryciu nowego widoku (próg 30 %,
  WorkField/previewKeepMinCover); pola liczone w układzie ekranu, także
  przy obróconej mapie [WF-PREVIEW-KEEP2] [WF-PREVIEW-KEEP3]
- [WF-PREVIEW-ORDER] pola podglądu najpierw w kierunku ostatniego ruchu
- [WF-PREVIEW-START] pierwsze pole po 30 ms zamiast 250 ms
  (WorkField/previewStartDelayMs)
- [WF-PREVIEW-LABELS] etykiety w podglądzie (WorkField/previewLabels)
- [WF-PREVIEW-LOG] log workfield.preview: czas widoku i warstw, czas pól,
  decyzje KEEP/DROP z powodem
- [WF-RENDER-TEST] pomiar czasu i pamięci obszaru N×N ekranów; wyzwalacz:
  plik wf_render_test.txt w katalogu projektu
- licznik DEV: scripts/dev_version.txt
- instalatory łatek i skrypt wydania DEV 0.17.10 w skrypty/jednorazowe/

Sprawdzone na telefonie (DEV 0.17.17–0.17.18): podgląd zostaje niemal przy
każdym przesunięciu; zrzucany przy zmianie skali i ruchu dalej niż pierścień.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC

echo "== Po commicie"
git log -1 --stat | head -n 30
git status --short | grep -v '^??' || echo "   brak zmian w plikach śledzonych"
echo "GOTOWE. Push na GitHub osobno, po zgodzie."
