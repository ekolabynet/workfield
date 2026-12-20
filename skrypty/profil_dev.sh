#!/usr/bin/env bash
# WorkFieldGIS 19.12.2026 — profil CPU wersji DEV (com.workfieldgis.appdev) przez simpleperf, bez roota.
# Miejsce w repozytorium: skrypty/profil_dev.sh
#
# Użycie:  bash skrypty/profil_dev.sh [sekundy] [opis]
#   np.    bash skrypty/profil_dev.sh 20 dodanie_drzewa
# Po „START” wykonaj na telefonie czynność (otwarcie projektu, dodanie drzewa…).
# Wynik: ~/WorkField/pomiary/profil/<data>_<opis>.txt (+ surowe dane .data do dalszej analizy).
# Nagrywa tylko czas procesora. Czekanie na dysk lub sieć widać jako brak próbek, nie jako funkcję.
set -u
PKG="com.workfieldgis.appdev"
SECONDS_REC="${1:-20}"
LABEL="${2:-czynnosc}"
LABEL="$(printf '%s' "$LABEL" | tr -c 'A-Za-z0-9_-' '_')"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT_DIR="$HOME/WorkField/pomiary/profil"
OUT="$OUT_DIR/${STAMP}_${LABEL}.txt"
REMOTE="/data/local/tmp/wf_profil.data"

case "$SECONDS_REC" in (*[!0-9]*|'') echo "STOP: pierwszy argument to liczba sekund (np. 20)"; exit 1;; esac
[ "$SECONDS_REC" -ge 3 ] && [ "$SECONDS_REC" -le 120 ] || { echo "STOP: czas nagrania 3–120 s"; exit 1; }

DEVICES="$(adb devices | awk 'NR>1 && $2=="device"{print $1}')"
[ -n "$DEVICES" ] || { echo "STOP: brak telefonu (adb devices pusty albo unauthorized)"; exit 1; }
[ "$(printf '%s\n' "$DEVICES" | wc -l)" -eq 1 ] || { echo "STOP: podłączony więcej niż jeden telefon — zostaw jeden"; exit 1; }
adb shell pm path "$PKG" >/dev/null 2>&1 || { echo "STOP: na telefonie nie ma $PKG"; exit 1; }
VER="$(adb shell dumpsys package "$PKG" | grep -m1 versionName | tr -d '\r' | sed 's/^ *//')"

if [ -z "$(adb shell pidof "$PKG" | tr -d '\r')" ]; then
  echo "Uruchamiam WorkFieldGIS DEV…"
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 6
fi
[ -n "$(adb shell pidof "$PKG" | tr -d '\r')" ] || { echo "STOP: aplikacja DEV nie wystartowała"; exit 1; }

mkdir -p "$OUT_DIR" || { echo "STOP: nie mogę założyć $OUT_DIR"; exit 1; }
echo
echo "Przygotuj na telefonie czynność do zmierzenia ($LABEL)."
read -r -p "Naciśnij Enter, a potem od razu wykonaj ją na telefonie… " _
adb logcat -c 2>/dev/null
echo "START — nagrywam $SECONDS_REC s. Wykonaj czynność TERAZ."
adb shell rm -f "$REMOTE"
REC_LOG="$(adb shell simpleperf record --app "$PKG" --call-graph fp -f 1000 --duration "$SECONDS_REC" -o "$REMOTE" 2>&1 | tr -d '\r')"
echo "KONIEC nagrania."
SAMPLES="$(printf '%s\n' "$REC_LOG" | grep -o 'Samples recorded: [0-9]*' | grep -o '[0-9]*$')"
if [ -z "$SAMPLES" ]; then
  echo "STOP: simpleperf nie nagrał. Jego komunikat:"; printf '%s\n' "$REC_LOG" | tail -5; exit 1
fi

report() {  # $1 = tytuł, reszta = argumenty simpleperf report
  local title="$1"; shift
  echo "=== $title ==="
  adb shell simpleperf report -i "$REMOTE" "$@" 2>/dev/null | tr -d '\r' | grep -v -E '^(Cmdline|Arch|Event|Samples|Event count):' | sed '/^$/d'
  echo
}
{
  echo "WorkFieldGIS — profil CPU ($LABEL), $(date '+%Y-%m-%d %H:%M:%S')"
  echo "aplikacja: $PKG $VER; nagranie ${SECONDS_REC} s, 1000 próbek/s na wątek; próbek: $SAMPLES"
  echo
  report "WĄTKI (gdzie szedł czas procesora)" --sort comm --percent-limit 1
  report "BIBLIOTEKI" --sort dso --percent-limit 1
  report "FUNKCJE — czas własny (sama funkcja)" --sort symbol --percent-limit 0.5
  report "FUNKCJE — czas łączny (funkcja + to, co wywołała)" --children --sort symbol --percent-limit 3
  echo "=== ZNACZNIKI [WF-*] Z LOGCAT W TYM CZASIE ==="
  adb logcat -d 2>/dev/null | tr -d '\r' | grep -E '\[WF-(TIME|STALL|MARK)' | sed -E 's/^([0-9-]+ [0-9:.]+).*(\[WF-.*)$/\1 \2/' | tail -80
} > "$OUT"

adb pull "$REMOTE" "${OUT%.txt}.data" >/dev/null 2>&1 || echo "UWAGA: nie pobrałem surowych danych (.data) — sam raport jest w pliku"
echo
echo "próbek: $SAMPLES   raport: $OUT"
echo "md5: $(md5sum "$OUT" | cut -d' ' -f1)"
echo "--- początek raportu ---"
head -60 "$OUT"
echo "--- (całość w pliku powyżej; przyślij go) ---"
