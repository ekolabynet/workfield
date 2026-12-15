#!/usr/bin/env bash
# WorkFieldGIS 15.12.2026 — przeniesienie projektu Frontowa z karty SD do pamięci wewnętrznej telefonu.
# Powód: pomiar [WF-TIME] — na karcie SD otwarcie projektu ok. 10 s i zapisy 0,25–0,9 s,
# w pamięci wewnętrznej ok. 4 s i 0,1–0,4 s.
# Co robi: zamyka aplikację, sprawdza domknięcie bazy, usuwa kopię testową TEST_pamiec_wewn,
# KOPIUJE projekt (oryginał zostaje), porównuje sumy md5 wszystkich plików po obu stronach
# i dopiero przy pełnej zgodności dopisuje do katalogu na karcie „_KARTA”.
# Miejsce w repozytorium: skrypty/jednorazowe/
# Użycie:  bash 2026-12-15_przenies_Frontowa_do_pamieci.sh            (próba: tylko sprawdza)
#          bash 2026-12-15_przenies_Frontowa_do_pamieci.sh --zapisz   (wykonuje)
set -u
PKG="com.workfieldgis.app"
NAME="APPL Rembertow Frontowa_nowy"
SD_ROOT="/storage/3263-3061/Android/data/$PKG/files/Imported Projects"
IN_ROOT="/storage/emulated/0/Android/data/$PKG/files/Imported Projects"
SRC="$SD_ROOT/$NAME"
DST="$IN_ROOT/$NAME"
SRC_RENAMED="$SD_ROOT/${NAME}_KARTA"
TEST="$IN_ROOT/TEST_pamiec_wewn"
WRITE=0
[ "${1:-}" = "--zapisz" ] && WRITE=1
OUT="$HOME/WorkField_zwroty/przeniesienie_$(date +%Y%m%d_%H%M%S)"

sh_() { adb shell "$1" </dev/null | tr -d '\r'; }

N=$(adb devices | grep -c -w device)
if [ "$N" != "1" ]; then echo "STOP: podłączonych telefonów: $N (ma być dokładnie 1)."; exit 1; fi
MODEL=$(sh_ "getprop ro.product.model")
echo "Telefon: $MODEL"

sh_ "am force-stop $PKG"
sleep 2
if [ "$(sh_ "[ -d '$SRC' ] && echo JEST")" != "JEST" ]; then echo "STOP: nie ma projektu na karcie: $SRC"; exit 1; fi
if [ "$(sh_ "[ -e '$DST' ] && echo JEST")" = "JEST" ]; then echo "STOP: w pamięci wewnętrznej już jest katalog o tej nazwie: $DST. Nie nadpisuję."; exit 1; fi
if [ "$(sh_ "[ -e '$SRC_RENAMED' ] && echo JEST")" = "JEST" ]; then echo "STOP: na karcie już jest katalog ${NAME}_KARTA."; exit 1; fi
OPEN=$(sh_ "find '$SRC' -name '*-wal' -o -name '*-shm' -o -name '*-journal'")
if [ -n "$OPEN" ]; then
  # Aplikacja jest zatrzymana, a dzienniki (-wal/-shm) kopiują się RAZEM z bazami i są objęte
  # porównaniem md5 — komplet baza + dziennik jest spójny i baza domknie go przy otwarciu.
  echo "Uwaga: obok baz leżą dzienniki — skopiują się razem z bazami:"; echo "$OPEN" | sed 's#.*/Imported Projects/##; s/^/   /'
fi
FILES=$(sh_ "find '$SRC' -type f | wc -l")
SIZE=$(sh_ "du -sh '$SRC' | cut -f1")
FREE=$(sh_ "df -h /storage/emulated/0 | tail -1")
echo "Projekt na karcie: plików $FILES, rozmiar $SIZE"
echo "Pamięć wewnętrzna: $FREE"
HAS_TEST=$(sh_ "[ -e '$TEST' ] && echo JEST")
[ "$HAS_TEST" = "JEST" ] && echo "Kopia testowa TEST_pamiec_wewn: jest, zostanie usunięta."

if [ "$WRITE" != "1" ]; then
  echo "PRÓBA: nic nie zmieniono. Wykonanie: dodaj --zapisz"
  exit 0
fi

mkdir -p "$OUT"
if [ "$HAS_TEST" = "JEST" ]; then
  sh_ "rm -rf '$TEST'"
  echo "Usunięto kopię testową."
fi
echo "Kopiuję (to potrwa kilka minut, nie odłączaj telefonu)…"
sh_ "mkdir -p '$IN_ROOT' && cp -r '$SRC' '$IN_ROOT/' ; echo KOPIA_RC=\$?" | tee "$OUT/kopia.log" | tail -3
if ! grep -q 'KOPIA_RC=0' "$OUT/kopia.log"; then
  echo "STOP: kopiowanie zgłosiło błąd. Oryginał na karcie nietknięty. Wklej ten wynik."
  exit 1
fi
echo "Liczę sumy kontrolne po obu stronach…"
sh_ "cd '$SRC' && find . -type f -exec md5sum {} + | sort -k2" > "$OUT/md5_karta.txt"
sh_ "cd '$DST' && find . -type f -exec md5sum {} + | sort -k2" > "$OUT/md5_pamiec.txt"
A=$(wc -l < "$OUT/md5_karta.txt"); B=$(wc -l < "$OUT/md5_pamiec.txt")
echo "Plików: karta $A, pamięć wewnętrzna $B (spis przed kopiowaniem: $FILES)"
if [ "$A" != "$FILES" ] || ! diff -q "$OUT/md5_karta.txt" "$OUT/md5_pamiec.txt" >/dev/null; then
  echo "STOP: kopia NIE jest zgodna z oryginałem. Różnice (pierwsze 20):"
  diff "$OUT/md5_karta.txt" "$OUT/md5_pamiec.txt" | head -20
  echo "Oryginał na karcie nietknięty, nazwy nie zmieniam. Wklej ten wynik."
  exit 1
fi
echo "ZGODNE: wszystkie $A plików ma te same sumy md5."
grep -E '\.(gpkg|qgz|qgs)$' "$OUT/md5_pamiec.txt"
sh_ "mv '$SRC' '$SRC_RENAMED' ; echo MV_RC=\$?" | tee "$OUT/mv.log"
if grep -q 'MV_RC=0' "$OUT/mv.log"; then
  echo "Katalog na karcie nazywa się teraz: ${NAME}_KARTA (kopia zapasowa, nie pracuj w nim)."
else
  echo "UWAGA: nie udało się zmienić nazwy katalogu na karcie. Na liście będą dwa projekty o tej samej nazwie — wklej ten wynik."
fi
echo "GOTOWE. Projekt do pracy: pamięć wewnętrzna, $DST"
echo "Spisy sum: $OUT"
