#!/usr/bin/env bash
# WorkFieldGIS 30.12.2026 [WF-TREE-FREEZE] — test poprawki „lista warstw zamrożona przy przenosinach”.
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-30_test_zamrozenie_drzewa.sh
#
# Tylko odczyt. Niczego w repozytorium nie zmienia; zapisuje jedynie log testu w ~/WorkField/pomiary/.
#   1. czy poprawka jest w plikach (md5 pięciu plików QML),
#   2. czy build ją zawiera (binarka nowsza od plików, znacznik WF-TREE-FREEZE w binarce),
#   3. uruchamia aplikację z logiem; po jej zamknięciu sam liczy wynik i wypisuje werdykt.
#
#   bash skrypty/jednorazowe/2026-12-30_test_zamrozenie_drzewa.sh            pełny test (z aplikacją)
#   bash skrypty/jednorazowe/2026-12-30_test_zamrozenie_drzewa.sh --bez-apki tylko punkty 1 i 2

REPO="${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}"
BIN="${WF_BIN:-$REPO/build-sys/output/bin/qfield}"
LOGDIR="${WF_LOGDIR:-$HOME/WorkField/pomiary}"

# plik | md5 przed poprawką | md5 po poprawce
FILES=(
  "src/app/qml/QgisMobileapp.qml|fa1442e8d03340ff2cd26d52bb9fceed|2cb5d14f59f2af93e60f7927310db03c"
  "src/app/qml/QfPrzepis.qml|a31dfb0786cca20bef9b8e8d64411f13|b857327707a88ce1085842cd3d1a895b"
  "src/app/qml/QfMainDrawer.qml|d72443d9f19c47c8791e6de8ed11244e|c0419db66558b171a3b8e6332ee7f869"
  "src/app/qml/QfSekcjaModulow.qml|42aadc38a312141b8ed18be9d6419d22|21f07bf567e4a0c68bd7a29f297af2ef"
  "src/app/qml/QfWyposazenie.qml|fd6bde6a975034b9318dd254c446f0cc|f699d39f6140963119466683cc31b0df"
)

bad=0
newest_src=0
echo "== 1. Poprawka w plikach"
for entry in "${FILES[@]}"; do
  IFS='|' read -r rel before after <<<"$entry"
  path="$REPO/$rel"
  if [ ! -f "$path" ]; then
    echo "   BRAK     $rel"; bad=1; continue
  fi
  now=$(md5sum "$path" | cut -c1-32)
  t=$(stat -c %Y "$path"); [ "$t" -gt "$newest_src" ] && newest_src=$t
  if [ "$now" = "$after" ]; then
    echo "   JEST     $rel"
  elif [ "$now" = "$before" ]; then
    echo "   NIE MA   $rel (stan sprzed poprawki — instalator nie był uruchomiony z --zapisz)"; bad=1
  else
    echo "   OBCY     $rel (md5 $now)"; bad=1
  fi
done
if [ "$bad" -ne 0 ]; then
  echo "WYNIK: poprawki nie ma w plikach — dalszy test nie ma sensu. Najpierw instalator z --zapisz i build."
  exit 1
fi

echo "== 2. Poprawka w buildzie"
if [ ! -x "$BIN" ]; then
  echo "   BRAK binarki $BIN"; exit 1
fi
tbin=$(stat -c %Y "$BIN")
echo "   binarka:      $(date -d @"$tbin" '+%Y-%m-%d %H:%M:%S')"
echo "   pliki QML:    $(date -d @"$newest_src" '+%Y-%m-%d %H:%M:%S') (najmłodszy z pięciu)"
if [ "$tbin" -lt "$newest_src" ]; then
  echo "WYNIK: binarka jest STARSZA niż poprawka — build nie przeszedł albo nie był uruchomiony."
  echo "       cmake --build build-sys, potem ten test jeszcze raz."
  exit 1
fi
# QML w binarce bywa zapisany zwykłym tekstem albo w UTF-16 (kod skompilowany przez qmlcachegen).
n8=$(grep -a -c 'WF-TREE-FREEZE' "$BIN")
n16=$(LC_ALL=C grep -a -c -P 'W\x00F\x00-\x00T\x00R\x00E\x00E\x00-\x00F\x00R\x00E\x00E\x00Z\x00E\x00' "$BIN")
if [ "$n8" -gt 0 ] || [ "$n16" -gt 0 ]; then
  echo "   znacznik WF-TREE-FREEZE w binarce: JEST"
else
  echo "   znacznik WF-TREE-FREEZE w binarce: nie znaleziony (może być spakowany) — rozstrzygnie punkt 3"
fi

if [ "$1" = "--bez-apki" ]; then
  echo "WYNIK: punkty 1–2 w porządku. Test z aplikacją: uruchom bez --bez-apki."
  exit 0
fi

echo "== 3. Aplikacja z logiem"
mkdir -p "$LOGDIR"
LOG="$LOGDIR/test_zamrozenie_drzewa_$(date '+%Y-%m-%d_%H%M%S').log"
cat <<'KONIEC'
   Za chwilę otworzy się WorkFieldGIS. Zrób w nim po kolei, ile się da:
     A. Lewa szuflada → Nowy projekt (uniwersalny) → utwórz.
     B. Prawa szuflada → Wyposażenie → załóż dowolny moduł (np. „załączniki”).
     C. Jeśli masz pod ręką rysunek DXF: Import z rysunku DXF.
   Potem zamknij aplikację. Wynik policzy się sam.
KONIEC
"$BIN" >"$LOG" 2>&1
rc=$?
echo "   aplikacja zamknięta, kod wyjścia $rc; log: $LOG ($(wc -l <"$LOG") linii)"

echo "== Wynik"
all=$(grep -c 'WorkField' "$LOG")
rebuilt=$(grep -c 'WF-TREE-FREEZE.*zbudowana od nowa' "$LOG")
nomain=$(grep -c 'WF-TREE-FREEZE.*brak mainWindow' "$LOG")
crash=$(grep -c -E 'Segmentation fault|SIGSEGV|SIGABRT|Aborted' "$LOG")
jserr=$(grep -E 'TypeError|ReferenceError' "$LOG" | grep -c -E 'QgisMobileapp|QfPrzepis|QfMainDrawer|QfSekcjaModulow|QfWyposazenie')
echo "   linie WorkField w logu:                 $all"
echo "   przebudowy listy po przenosinach:       $rebuilt"
grep 'WF-TREE-FREEZE' "$LOG" | sed -e 's/^.*WF-TREE-FREEZE\]: /     - /' | sort | uniq -c | sed -e 's/^/  /'
echo "   „brak mainWindow” (miejsce bez ochrony): $nomain"
echo "   błędy JS w pięciu poprawionych plikach: $jserr"
echo "   ślady wywrotki:                         $crash"
[ "$jserr" -gt 0 ] && grep -E 'TypeError|ReferenceError' "$LOG" | grep -E 'QgisMobileapp|QfPrzepis|QfMainDrawer|QfSekcjaModulow|QfWyposazenie' | head -n 10 | sed -e 's/^/     /'

[ "$rc" -ne 0 ] && [ "$rc" -lt 128 ] && echo "   uwaga: kod wyjścia $rc (nie zero, ale nie sygnał wywrotki)"
if [ "$crash" -gt 0 ] || [ "$rc" -ge 128 ]; then
  echo "WYNIK: aplikacja zakończyła się nienormalnie (kod $rc). Wklej ostatnie linie: tail -n 40 $LOG"
elif [ "$all" -eq 0 ]; then
  echo "WYNIK: nierozstrzygnięty — w logu nie ma żadnej linii WorkField."
  echo "       Dwie możliwości: aplikacja nie pisze do terminala w tym trybie, albo nic nie zostało zrobione."
  echo "       Kontrola: grep -c 'qml' $LOG  (zero = komunikaty idą gdzie indziej)"
elif [ "$nomain" -gt 0 ] || [ "$jserr" -gt 0 ]; then
  echo "WYNIK: poprawka działa częściowo — wklej sekcję Wynik do czatu."
elif [ "$rebuilt" -gt 0 ]; then
  echo "WYNIK: DZIAŁA — przenosiny przeszły przy zamrożonej liście, bez błędów i bez wywrotki."
else
  echo "WYNIK: brak przenosin w tej sesji — albo kroki A–C nie były wykonane, albo listę zamroził już ktoś inny"
  echo "       (wtedy funkcja słusznie milczy). Kontrola: wykonaj krok B na otwartym projekcie i powtórz test."
fi
