#!/usr/bin/env bash
# WorkFieldGIS 18.12.2026 [WF-DEV-APP] — build aplikacji „WorkFieldGIS DEV”, która stoi na telefonie
# OBOK wydanej (com.workfieldgis.app) i jej nie nadpisuje.
#
#   pakiet          com.workfieldgis.appdev   (bez kropki i podkreślenia: nazwa idzie też do JNI)
#   nazwa           WorkFieldGIS DEV
#   numeracja       seria nieparzysta 0.17.x  (zasada z 19.10: parzyste = wydania, nieparzyste = robocze)
#                   licznik w scripts/dev_version.txt; wydana wersja w scripts/build.sh NIE zmienia się
#   ikona           brand/workfieldgis_dev.* (błękitny pięciokąt; tworzy je skrypty/ikona_dev.py);
#                   bez nich zwykła ikona i ostrzeżenie
#   wynik           wydania/apk_dev/WorkFieldGIS-DEV-<wersja>-<kod>-arm64-<data>.apk + .txt z md5
#
# Każda aplikacja ma własny folder danych (Android/data/<pakiet>/): DEV nie widzi projektów
# wydanej wersji — do testu projekt trzeba skopiować.
#
# Użycie:   bash scripts/build_dev.sh              # kolejny numer DEV i build
#           BUMP=0 bash scripts/build_dev.sh       # ten sam numer jeszcze raz
#           WF_DEV_INSTALUJ=1 bash scripts/build_dev.sh   # po buildzie od razu na telefon
set -e
cd "$(dirname "${BASH_SOURCE[0]}")/.."
REPO="$(pwd)"

VF=scripts/dev_version.txt
[ -f "$VF" ] || echo "0.17.0" > "$VF"
V=$(tr -d ' \n\r' < "$VF")
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "STOP: $VF ma „$V”, oczekiwane np. 0.17.3"; exit 1; }
MINOR=$(echo "$V" | cut -d. -f2)
(( MINOR % 2 == 1 )) || { echo "STOP: DEV ma serię nieparzystą, a $VF ma $V"; exit 1; }
if [ "${BUMP:-1}" = "1" ]; then
  N=${V##*.}
  V="${V%.*}.$((N + 1))"
  echo "$V" > "$VF"
fi
KOD=$(echo "$V" | awk -F. '{print $1*10000 + $2*100 + $3}')

export APP_VERSION_NUM="$V"
export APP_CODENAME="DEV"
export APP_NAME="WorkFieldGIS DEV"
export APP_PACKAGE_PREFIX="com.workfieldgis"
export APP_PACKAGE_NAME="appdev"
if [ -f brand/workfieldgis_dev.svg ] && [ -f brand/android/drawable/workfieldgis_dev_vector.xml ]; then
  export APP_ICON="workfieldgis_dev"
else
  echo "UWAGA: brak ikony DEV (brand/workfieldgis_dev.*) — zwykła ikona. Utwórz: python3 skrypty/ikona_dev.py"
  export APP_ICON="workfieldgis"
fi
export BUMP=0            # numer wydanej wersji w scripts/build.sh zostaje nietknięty
export triplet="${triplet:-arm64-android}"

echo "== WorkFieldGIS DEV ${V} (versionCode ${KOD}), pakiet ${APP_PACKAGE_PREFIX}.${APP_PACKAGE_NAME}, ikona ${APP_ICON}"
START=$(date +%s)
bash scripts/build.sh

APK=$(find . -type f -name '*.apk' -newermt "@${START}" -not -path './wydania/*' -not -path './.git/*' -printf '%T@\t%p\n' 2>/dev/null | sort -rn | head -1 | cut -f2)
[ -n "$APK" ] || { echo "STOP: nie znalazłem APK zbudowanego po ${START} — build się nie udał?"; exit 1; }
mkdir -p wydania/apk_dev
[ -f wydania/apk_dev/.gitignore ] || printf '*.apk\n*.txt\n' > wydania/apk_dev/.gitignore
ARCH="${triplet%%-*}"
CEL="wydania/apk_dev/WorkFieldGIS-DEV-${V}-${KOD}-${ARCH}-$(date +%Y%m%d).apk"
n=2; while [ -e "$CEL" ]; do CEL="${CEL%.apk}"; CEL="${CEL%-t*}-t${n}.apk"; n=$((n + 1)); done
cp "$APK" "$CEL"
MD5=$(md5sum "$CEL" | cut -d' ' -f1)
PAKIET=""
AAPT=$(ls -d "$HOME"/Android/Sdk/build-tools/*/aapt 2>/dev/null | tail -1)
[ -n "$AAPT" ] && PAKIET=$("$AAPT" dump badging "$CEL" 2>/dev/null | grep -oP "package: name='\K[^']+" || true)
{
  echo "WorkFieldGIS DEV ${V} (versionCode ${KOD})"
  echo "plik: $(basename "$CEL")"
  echo "md5: ${MD5}"
  echo "pakiet: ${PAKIET:-com.workfieldgis.appdev (z ustawień buildu)}"
  echo "zbudowany: $(date '+%Y-%m-%d %H:%M')"
} > "${CEL%.apk}.txt"
cat "${CEL%.apk}.txt"
if [ -n "$PAKIET" ] && [ "$PAKIET" != "com.workfieldgis.appdev" ]; then
  echo "STOP: APK ma pakiet ${PAKIET}, a miał być com.workfieldgis.appdev — NIE instaluj go jako DEV"
  exit 1
fi
if [ "${WF_DEV_INSTALUJ:-0}" = "1" ]; then
  bash skrypty/zainstaluj_apk.sh "$CEL"
else
  echo "Na telefon:  bash skrypty/zainstaluj_apk.sh \"$CEL\""
fi
