#!/usr/bin/env bash

set -e

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null && pwd)"/..

# --- NUMER BUILDU ROSNIE PRZY KAZDYM BUILDZIE ------------------------
# Decyzja Piotra 22.09.2026: „jestem za bumpowaniem fix przy buildach,
# przynajmniej wiemy, co i kiedy mamy na stole”. Trzecia pozycja numeru
# jest licznikiem buildow; `versionCode` liczy sie z niej sam, wiec rosnie
# bez pilnowania — a musi rosnac, bo inaczej Android widzi te sama wersje
# i `install -r` zachowuje sie nieprzewidywalnie.
#
# WARUNEK `BASH_SOURCE = $0` znaczy: TYLKO gdy ten plik jest URUCHAMIANY.
# Przy `source <(...)` — a tak czyta ten naglowek `bump.sh` i skrypt
# wydania — BASH_SOURCE wskazuje /dev/fd/NN i blok musi byc martwy,
# inaczej wola bump.sh ze sciezki `/dev/fd/../scripts/bump.sh`.
#
# PRZELADOWANIE (`exec`) jest konieczne, nie ozdobne: numer jest LITERALEM
# nizej, a `sed -i` podmienia plik przez zmiane nazwy — dzialajacy bash
# czyta dalej STARA zawartosc i wzialby numer sprzed podbicia.
#
# Przebudowa tego samego numeru:  BUMP=0 ./scripts/build.sh
if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "${BUMP:-1}" = "1" ] && [ -z "${WFG_PO_BUMPIE:-}" ]; then
  bash "$SRC_DIR/scripts/bump.sh"
  export WFG_PO_BUMPIE=1
  exec bash "$0" "$@"
fi

# Numer i nazwa kodowa rozdzielone SWIADOMIE: numer jest liczony (awk, CPack,
# versionCode), nazwa tylko wyswietlana. Wpisanie "0.9.2 - Ancient Ash" do
# APP_VERSION_STR dawalo APP_VERSION="v0.9.2 - Ancient Ash" (zepsuty link do
# wydania) i dzialalo w awk tylko przez przypadek koercji.
# WorkFieldGIS 19.10.2026 — numeracja jak w QGIS (decyzja Piotra): PARZYSTE
# = wydania oficjalne (0.14.0), NIEPARZYSTE = buildy robocze (0.15.x).
# Wydanie oficjalne budowac z BUMP=0, zeby nie wyszlo 0.14.1.
export APP_VERSION_NUM="${APP_VERSION_NUM:-0.16.0}"
export APP_CODENAME="${APP_CODENAME:-Generic Ginkgo}"
# APP_VERSION (CPack, link do wydania w oknie "O programie") z tego samego zrodla
export APP_VERSION=${APP_VERSION:-v$APP_VERSION_NUM}
# versionCode = major*10000 + minor*100 + patch: rosnie takze przy 0.10.x i 1.0.0
export APK_VERSION_CODE=${APK_VERSION_CODE:-$(echo "$APP_VERSION_NUM" | awk -F. '{print $1*10000 + $2*100 + $3}')}
# to widzi czlowiek w oknie "O programie"
export APP_VERSION_STR="${APP_VERSION_STR:-$APP_VERSION_NUM - $APP_CODENAME}"

# [WF-PAKIET-PREFIKS] APP_PACKAGE_PREFIX/APP_PACKAGE_NAME: domyslne w build-vcpkg.sh

# Sekrety podpisu NIE mieszkaja w repo. Zrodlo: scripts/signing.env
# (gitignore) albo zmienne srodowiskowe.
if [ -f "$SRC_DIR/scripts/signing.env" ]; then
  source "$SRC_DIR/scripts/signing.env"
fi
: "${STOREPASS:?Brak STOREPASS - utworz scripts/signing.env (patrz signing.env.example)}"
: "${KEYPASS:?Brak KEYPASS - utworz scripts/signing.env}"
export STOREPASS KEYPASS
export KEYNAME=${KEYNAME:-workfield}

triplet=${triplet:-arm64-android}

if [[ ${triplet} == arm-android ]]; then
	install_qt_arch="android_armv7"
elif [[ ${triplet} == arm-neon-android ]]; then
	install_qt_arch="android_armv7"
elif [[ ${triplet} == arm64-android ]]; then
	install_qt_arch="android_arm64_v8a"
elif [[ ${triplet} == x86-android ]]; then
	install_qt_arch="android_x86"
elif [[ ${triplet} == x64-android ]]; then
	install_qt_arch="android_x86_64"
else
	install_qt_arch="android_arm64_v8a"
fi

# Obraz budujemy TYLKO wtedy, gdy go nie ma. Do 16.09.2026 `docker build`
# szedl przy kazdym uruchomieniu — zwykle trafial w pamiec podreczna, ale
# gdy ktoras warstwa wygasla, probowal budowac od nowa i caly build zalezal
# od repozytoriow Ubuntu i Google. Obraz zmienia sie raz na kilka miesiecy.
#
# Przebudowa na zadanie:  PRZEBUDUJ_OBRAZ=1 ./scripts/build.sh
if [ -n "${PRZEBUDUJ_OBRAZ}" ] || ! docker image inspect qfield_and_dev >/dev/null 2>&1; then
  DOCKER_BUILDKIT=1 docker build ${SRC_DIR}/.docker/android_dev -t qfield_and_dev
else
  echo "obraz qfield_and_dev jest — pomijam budowanie (PRZEBUDUJ_OBRAZ=1 wymusza)"
fi

docker run -it --rm qfield_and_dev env
docker run -it --rm \
	-v "$SRC_DIR":/usr/src/qfield:Z \
	$(if [ -n "$CACHE_DIR" ]; then echo "-v $CACHE_DIR:/io/.cache:Z"; fi) \
	-e triplet=${triplet} \
	-e install_qt_version=${install_qt_version} \
	-e install_qt_arch=${install_qt_arch} \
	-e STOREPASS \
	-e KEYNAME \
	-e KEYPASS \
	-e APP_PACKAGE_NAME \
	-e APP_PACKAGE_PREFIX \
	-e APP_NAME \
	-e APP_ICON \
	-e APP_VERSION \
	-e APP_VERSION_STR \
	-e APK_VERSION_CODE \
	-e NUGET_TOKEN \
	-e NUGET_USERNAME \
	-e USER_GID=$(stat -c "%g" .) \
	-e USER_UID=$(stat -c "%u" .) \
	-e VCPKG_BINARY_SOURCES=clear\;files,/io/.cache,readwrite \
	qfield_and_dev \
	/usr/src/qfield/scripts/build-vcpkg.sh
