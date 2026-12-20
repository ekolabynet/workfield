#!/usr/bin/env bash
# WorkFieldGIS 19.12.2026 — nazwy funkcji do profilu z profil_dev.sh (odczyt na komputerze, nic nie zmienia w repo).
# Miejsce w repozytorium: skrypty/profil_symbole.sh
# Użycie: bash skrypty/profil_symbole.sh [plik.data]   (bez argumentu: najnowszy z ~/WorkField/pomiary/profil)
# Bierze libqfield z buildu (wersja z nazwami funkcji) i simpleperf z NDK; telefon może być podłączony
# (wtedy dociągnie też biblioteki systemowe), ale nie musi.
set -u
REPO="/DATA/SOFT/GIS/QFIELD_Pro/QField"
DIR="$HOME/WorkField/pomiary/profil"
DATA="${1:-$(ls -t "$DIR"/*.data 2>/dev/null | head -1)}"
[ -f "$DATA" ] || { echo "STOP: nie ma pliku .data (podaj ścieżkę albo najpierw uruchom profil_dev.sh)"; exit 1; }

# NDK siedzi w obrazie dockera qfield_and_dev; kopię simpleperf trzymamy w ~/WorkField/narzedzia/simpleperf
SP_BIN="$(find "$HOME/WorkField/narzedzia" "$HOME/Android" /opt /usr/local -path '*simpleperf/bin/linux/x86_64/simpleperf' 2>/dev/null | sort -V | tail -1)"
[ -n "$SP_BIN" ] || { echo "STOP: nie znalazłem simpleperf (skopiuj go z obrazu qfield_and_dev do ~/WorkField/narzedzia)"; exit 1; }
SP_DIR="$(dirname "$(dirname "$(dirname "$(dirname "$SP_BIN")")")")"

# libqfield z nazwami funkcji: największy plik o tej nazwie w buildzie, który nie jest „stripped”
LIB=""
while IFS= read -r f; do
  if file "$f" | grep -q 'not stripped'; then LIB="$f"; break; fi
done < <(find "$REPO/build-arm64-android" -name 'libqfield_arm64-v8a.so' -type f -printf '%s %p\n' 2>/dev/null | sort -rn | cut -d' ' -f2-)
[ -n "$LIB" ] || { echo "STOP: w build-arm64-android nie ma libqfield_arm64-v8a.so z nazwami funkcji (wszystkie stripped)"; exit 1; }
echo "dane:      $DATA"
echo "simpleperf: $SP_BIN"
echo "biblioteka: $LIB ($(du -h "$LIB" | cut -f1))"
if [ "$LIB" -ot "$DATA" ]; then :; else echo "UWAGA: biblioteka jest nowsza niż nagranie — jeśli od nagrania był build, nazwy mogą się nie zgadzać"; fi

WORK="$(mktemp -d /tmp/wf_symbole_XXXX)"
# simpleperf szuka biblioteki pod <symfs>/<ścieżka z telefonu>; odtwarzamy tę ścieżkę dowiązaniem
DEV_LIB="$("$SP_BIN" report -i "$DATA" --sort dso 2>/dev/null | grep -m1 -o '/data/app/[^ ]*libqfield_arm64-v8a.so')"
[ -n "$DEV_LIB" ] || { echo "STOP: w nagraniu nie ma libqfield_arm64-v8a.so"; rm -rf "$WORK"; exit 1; }
mkdir -p "$WORK/symfs$(dirname "$DEV_LIB")" && ln -s "$LIB" "$WORK/symfs$DEV_LIB"
OUT="${DATA%.data}_nazwy.txt"
rep() { local t="$1"; shift; echo "=== $t ==="; "$SP_BIN" report -i "$DATA" --symfs "$WORK/symfs" "$@" 2>/dev/null | grep -v -E '^(Cmdline|Arch|Event|Samples|Event count):' | sed '/^$/d'; echo; }
{
  echo "WorkFieldGIS — profil z nazwami funkcji: $(basename "$DATA"), $(date '+%Y-%m-%d %H:%M:%S')"
  echo "biblioteka: $LIB, md5 $(md5sum "$LIB" | cut -d' ' -f1)"
  echo
  rep "WĄTEK GŁÓWNY — funkcje, czas łączny" --comms qtMainLoopThrea --children --sort symbol --percent-limit 1.5
  rep "WĄTEK GŁÓWNY — funkcje, czas własny" --comms qtMainLoopThrea --sort symbol --percent-limit 0.4
  rep "WSZYSTKIE WĄTKI — funkcje libqfield, czas łączny" --dsos "$DEV_LIB" --children --sort symbol --percent-limit 2
} > "$OUT"
rm -rf "$WORK"
N="$(grep -c 'libqfield_arm64-v8a.so\[+' "$OUT")"
echo "raport: $OUT   (adresów bez nazwy z libqfield: $N)"
echo "md5: $(md5sum "$OUT" | cut -d' ' -f1)"
head -45 "$OUT"
