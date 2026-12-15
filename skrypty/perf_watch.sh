#!/usr/bin/env bash
# WERSJA="1.3.0"
# WorkFieldGIS — pomiar pracy aplikacji na telefonie (kabel, adb, bez roota).
#
# Uruchom, a potem przez podany czas rób na telefonie zwykły scenariusz
# (np. 5 drzew: otwórz istniejące, dodaj zdjęcie, zapisz). Skrypt co ~2 s zapisuje:
# pamięć aplikacji (PSS, grafika, pamięć programu, swap), liczbę wątków, liczbę wątków
# obserwujących foldery (FileInfoThread) i zajętość wątku głównego. Na końcu podsumowanie
# z uwagami. Od 1.3.0 oś czasu zawiera też czasy etapów [WF-TIME]. Od 1.1.0 zbiera też z dziennika telefonu przestoje ekranu zapisane przez
# strażnika [WF-STALL] (aplikacja od 15.12.2026). Niczego na telefonie nie zmienia.
#
#   bash skrypty/perf_watch.sh [SEKUNDY=120] [ETYKIETA]
#   WF_PACKAGE=com.workfieldgis.app  WF_PERF_DIR=~/WorkField_zwroty/perf
#
# Powstał 15.12.2026 po dniu szukania przestoju przy zdjęciach (137 wątków FileInfoThread):
# najpierw pomiar, potem czytanie kodu.
set -u
DURATION=${1:-120}
LABEL=${2:-}
PACKAGE=${WF_PACKAGE:-com.workfieldgis.app}
OUT_DIR=${WF_PERF_DIR:-$HOME/WorkField_zwroty/perf}
# progi uwag
MAX_WATCHERS=30        # FileInfoThread
MAX_PSS_MB=1100        # pamięć aplikacji
MAX_SWAP_GROWTH_MB=100 # przyrost swapu aplikacji w czasie pomiaru
MAX_MAIN_BUSY=80       # % zajętości wątku głównego w jednej próbce

command -v adb >/dev/null || { echo "STOP: nie ma adb w PATH"; exit 2; }
PID=$(adb shell pidof "$PACKAGE" 2>/dev/null | tr -d '\r' | awk '{print $1}')
[ -n "$PID" ] || { echo "STOP: aplikacja $PACKAGE nie działa na telefonie — uruchom ją i otwórz projekt"; exit 2; }
VERSION=$(adb shell dumpsys package "$PACKAGE" | tr -d '\r' | sed -n 's/.*versionName=\([0-9.]*\).*/\1/p' | head -1)
mkdir -p "$OUT_DIR" || exit 2
STAMP=$(date +%Y-%m-%d_%H%M%S)
CSV="$OUT_DIR/${STAMP}_${VERSION:-x}${LABEL:+_$LABEL}.csv"

to_seconds() { awk -F'[:.]' '{ if (NF==3) print $1*60+$2+$3/100; else if (NF==4) print $1*3600+$2*60+$3+$4/100; else print 0 }' <<<"$1"; }

echo "time;elapsed_s;pss_mb;graphics_mb;native_heap_mb;swap_mb;threads;folder_watchers;main_busy_pct;top_thread" > "$CSV"
echo "WorkFieldGIS $VERSION (pid $PID) — pomiar przez ${DURATION} s. Pracuj teraz na telefonie."
echo "  czas   pamięć  grafika  swap  wątki  obserw.  główny%  najbardziej zajęty wątek"
LOG_FROM=$(adb shell date +'%m-%d\ %H:%M:%S.000' 2>/dev/null | tr -d '\r')
T0=$(date +%s); PREV_MAIN=""; PREV_T=""
# Ctrl+C kończy pomiar wcześniej, ale podsumowanie i tak się wypisze (1.1.1)
STOP_NOW=0; trap 'STOP_NOW=1' INT
while :; do
  [ "$STOP_NOW" = 1 ] && { echo "  (przerwane — podsumowuję to, co zebrane)"; break; }
  NOW=$(date +%s); EL=$((NOW - T0)); [ "$EL" -ge "$DURATION" ] && break
  TOP=$(adb shell top -H -b -n 1 -p "$PID" 2>/dev/null | tr -d '\r')
  [ -n "$TOP" ] || { echo "aplikacja przestała działać albo telefon odłączony — kończę"; break; }
  MEM=$(adb shell dumpsys meminfo "$PACKAGE" 2>/dev/null | tr -d '\r')
  THREADS=$(sed -n 's/^Threads: *\([0-9]*\) total.*/\1/p' <<<"$TOP" | head -1)
  WATCHERS=$(grep -c 'FileInfoThread' <<<"$TOP")
  MAIN_TIME=$(awk '$12 ~ /^qtMainLoopThr/ {print $11; exit}' <<<"$TOP")
  MAIN_S=$(to_seconds "${MAIN_TIME:-0:00.00}")
  TOP_THREAD=$(awk 'NR>7 && $9+0 > m {m=$9+0; n=$12 " " $9 "%"} END{print n}' <<<"$TOP")
  PSS=$(sed -n 's/.*TOTAL PSS: *\([0-9]*\).*/\1/p' <<<"$MEM" | head -1)
  SWAP=$(sed -n 's/.*TOTAL SWAP PSS: *\([0-9]*\).*/\1/p' <<<"$MEM" | head -1)
  GFX=$(sed -n 's/^ *Graphics: *\([0-9]*\).*/\1/p' <<<"$MEM" | head -1)
  HEAP=$(sed -n 's/^ *Native Heap: *\([0-9]*\).*/\1/p' <<<"$MEM" | head -1)
  [ -n "$PSS" ] || continue   # próbka przerwana w połowie (Ctrl+C) — nie liczymy jej (1.2.1)
  TNOW=$(date +%s.%N)
  BUSY=""
  if [ -n "$PREV_MAIN" ]; then
    BUSY=$(awk -v a="$PREV_MAIN" -v b="$MAIN_S" -v ta="$PREV_T" -v tb="$TNOW" 'BEGIN{d=tb-ta; if (d<=0) d=1; p=(b-a)/d*100; if (p<0) p=0; printf "%.0f", p}')
  fi
  PREV_MAIN=$MAIN_S; PREV_T=$TNOW
  mb() { echo $(( ${1:-0} / 1024 )); }
  echo "$(date +%T);$EL;$(mb "$PSS");$(mb "$GFX");$(mb "$HEAP");$(mb "$SWAP");${THREADS:-0};$WATCHERS;${BUSY:-};$TOP_THREAD" >> "$CSV"
  printf "  %4ss  %5s   %5s  %5s  %5s  %6s  %6s   %s\n" "$EL" "$(mb "$PSS")" "$(mb "$GFX")" "$(mb "$SWAP")" "${THREADS:-0}" "$WATCHERS" "${BUSY:--}" "$TOP_THREAD"
  sleep 1
done
trap - INT

echo
echo "== PODSUMOWANIE  WorkFieldGIS $VERSION  ${LABEL}"
awk -F';' -v mw="$MAX_WATCHERS" -v mp="$MAX_PSS_MB" -v ms="$MAX_SWAP_GROWTH_MB" -v mb_="$MAX_MAIN_BUSY" '
NR==2 {pss0=$3; swap0=$6; thr0=$7}
NR>1 {n++; pss1=$3; swap1=$6; thr1=$7
      if ($3>pssmax) pssmax=$3; if ($4>gfxmax) gfxmax=$4; if ($7>thrmax) thrmax=$7; if ($8>wmax) wmax=$8
      if ($9!="") {bn++; bsum+=$9; if ($9+0>bmax) {bmax=$9+0; bat=$1}; if ($9+0>=mb_) bhigh++}}
END {
  if (n<2) {print "za mało próbek"; exit 1}
  printf "próbek: %d\n", n
  printf "pamięć aplikacji: start %d MB, koniec %d MB, najwięcej %d MB (grafika najwięcej %d MB)\n", pss0, pss1, pssmax, gfxmax
  printf "swap aplikacji: start %d MB, koniec %d MB (zmiana %+d MB)\n", swap0, swap1, swap1-swap0
  printf "wątki: start %d, koniec %d, najwięcej %d; obserwatorzy folderów (FileInfoThread) najwięcej %d\n", thr0, thr1, thrmax, wmax
  if (bn>0) printf "wątek główny: średnio %d%%, najwięcej %d%% (o %s), próbek ≥ %d%%: %d z %d\n", bsum/bn, bmax, bat, mb_, bhigh, bn
  u=0
  if (wmax>mw)        {u++; printf "UWAGA: %d obserwatorów folderów (próg %d) — coś trzyma model na każdy folder\n", wmax, mw}
  if (pssmax>mp)      {u++; printf "UWAGA: pamięć aplikacji doszła do %d MB (próg %d)\n", pssmax, mp}
  if (swap1-swap0>ms) {u++; printf "UWAGA: swap aplikacji urósł o %d MB (próg %d) — telefonowi brakuje pamięci\n", swap1-swap0, ms}
  if (thr1-thr0>20)   {u++; printf "UWAGA: przybyło %d wątków w czasie pomiaru\n", thr1-thr0}
  if (bhigh>2)        {u++; printf "UWAGA: wątek główny zajęty ≥ %d%% w %d próbkach — ekran mógł stawać\n", mb_, bhigh}
  if (u==0) print "bez uwag"
  exit (u>0)
}' "$CSV"
RC=$?
STALLS=$(adb logcat -d -v time -t "$LOG_FROM" 2>/dev/null | tr -d '\r' | grep -E "\( *$PID\)" | grep 'WF-STALL' | sed -E 's/^[0-9-]+ ([0-9:]+)\.[0-9]+ .*WF-STALL\]: ([0-9]+) ms ?(after )?(.*)$/\1;\2;\4/')
if [ -n "$STALLS" ]; then
  printf '%s\n' "$STALLS" > "${CSV%.csv}_stalls.csv"
  printf '%s\n' "$STALLS" | awk -F';' '{n++; s+=$2; if ($2+0>m) {m=$2+0; at=$1}; if ($2+0>=1000) big++}
    END {printf "przestoje ekranu [WF-STALL]: %d, razem %.1f s, najdłuższy %d ms (o %s), ≥ 1 s: %d\n", n, s/1000, m, at, big+0
         if (big>0) {printf "UWAGA: ekran stał ≥ 1 s %d razy\n", big; exit 1}}' || RC=1
  echo "  najdłuższe:"; printf '%s\n' "$STALLS" | sort -t';' -k2 -n -r | head -8 | awk -F';' '{printf "   %s  %5d ms  %s\n", $1, $2, ($3!="" ? "po: " $3 : "")}'
elif adb logcat -d -v time -t "$LOG_FROM" 2>/dev/null | grep -q -E "\( *$PID\)"; then
  echo "przestoje ekranu [WF-STALL]: brak wpisów (nie było przestojów ponad 0,3 s albo aplikacja nie ma strażnika)"
fi
# oś czasu: znaczniki czynności i przestoje w kolejności zdarzeń (1.2.1)
TIMELINE=$(adb logcat -d -v time -t "$LOG_FROM" 2>/dev/null | tr -d '\r' | grep -E "\( *$PID\)" | grep -E 'WF-(STALL|MARK|TIME)' | sed -E 's/^[0-9-]+ ([0-9:.]+) .*WorkField \[WF-(STALL|MARK|TIME)\]: (.*)$/\1  \2  \3/')
if [ -n "$TIMELINE" ]; then
  printf '%s\n' "$TIMELINE" > "${CSV%.csv}_timeline.txt"
  echo "  oś czasu (ostatnie 70 zdarzeń; całość w pliku _timeline.txt):"
  printf '%s\n' "$TIMELINE" | tail -70 | sed 's/^/   /'
fi
echo "plik: $CSV"
exit $RC
