#!/usr/bin/env bash
# WorkFieldGIS — wydanie testowe DEV 0.17.25 na GitHubie (pre-release). Wzorzec: 2026-12-29_wydaj_dev_0.17.10.sh.
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-30_wydaj_dev_0.17.25.sh
#
# Krok 1 — PRÓBA (domyślnie, nic nie zmienia): znajduje APK DEV 0.17.25 w wydania/apk_dev/,
#   pokazuje jego md5, sprawdza kod i GitHub, pokazuje notę.
# Krok 2 — wydanie: bash 2026-12-30_wydaj_dev_0.17.25.sh --zapisz <md5 APK z próby>
#   md5 podajesz sam, przepisany z próby: wydanie idzie tylko z pliku o tej sumie.
#
# Co robi --zapisz:
#   1. zakłada na GitHubie tag v0.17.25-dev na commicie b38e36514 (origin/development),
#   2. zakłada wydanie oznaczone jako pre-release, NIE „Latest”, z APK DEV 0.17.25,
#   3. sprawdza sumę sha256 pliku na GitHubie z plikiem lokalnym.
# Niczego nie commituje, nie pushuje gałęzi i nie zmienia plików w repozytorium.

set -u

REPO_DIR="/DATA/SOFT/GIS/QFIELD_Pro/QField"
GH_REPO="ekolabynet/workfield"
VERSION="0.17.25"
TAG="v${VERSION}-dev"
COMMIT_SHORT="b38e36514"
TITLE="WorkFieldGIS DEV ${VERSION} (wersja testowa)"

ZAPISZ=0
MD5_GIVEN=""
if [ "${1:-}" = "--zapisz" ]; then ZAPISZ=1; MD5_GIVEN="${2:-}"; fi

stop() { echo "STOP: $*"; exit 1; }

cd "$REPO_DIR" || stop "brak katalogu $REPO_DIR"

echo "== 1. APK"
DEVV=$(cat scripts/dev_version.txt 2>/dev/null)
echo "   scripts/dev_version.txt: $DEVV"
[ "$DEVV" = "$VERSION" ] || stop "licznik DEV to $DEVV, a wydajemy $VERSION — był nowszy build? Nie wydaję w ciemno"
shopt -s nullglob
CANDS=(wydania/apk_dev/WorkFieldGIS-DEV-${VERSION}-*-arm64-*.apk)
shopt -u nullglob
if [ "${#CANDS[@]}" -ne 1 ]; then
  echo "   pliki DEV w wydania/apk_dev/ (ostatnie):"
  ls -l --time-style=+%F_%T wydania/apk_dev/ 2>/dev/null | tail -n 6 | sed 's/^/   /'
  stop "oczekiwany dokładnie jeden plik WorkFieldGIS-DEV-${VERSION}-*-arm64-*.apk, jest ${#CANDS[@]}"
fi
APK="${CANDS[0]}"
MD5_NOW=$(md5sum "$APK" | cut -d' ' -f1)
SHA_LOCAL=$(sha256sum "$APK" | cut -d' ' -f1)
VCODE=$(basename "$APK" | sed -E "s/^WorkFieldGIS-DEV-${VERSION}-([0-9]+)-arm64-.*/\1/")
echo "   plik   $APK"
echo "   zbudowany $(stat -c %y "$APK" | cut -d. -f1), $(stat -c %s "$APK") B"
echo "   md5    $MD5_NOW"
echo "   sha256 $SHA_LOCAL"
echo "   versionCode $VCODE"
if command -v adb >/dev/null && adb get-state >/dev/null 2>&1; then
  echo "   na telefonie: $(adb shell dumpsys package com.workfieldgis.appdev | grep -m1 versionName | tr -d '\r' | sed 's/^ *//')"
fi

echo "== 2. Kod"
git fetch origin development --tags --quiet || stop "git fetch nie powiódł się"
FULL=$(git rev-parse --verify "${COMMIT_SHORT}^{commit}") || stop "nie ma commita $COMMIT_SHORT"
REMOTE=$(git rev-parse origin/development)
echo "   commit $FULL"
echo "   origin/development $REMOTE"
git merge-base --is-ancestor "$FULL" "$REMOTE" || stop "commit $COMMIT_SHORT nie jest na origin/development"
[ "$(git rev-parse HEAD)" = "$FULL" ] || stop "HEAD to nie $COMMIT_SHORT — APK mógł powstać z innego kodu"
CHG=$(git status --short --untracked-files=no -- src cmake platform)
[ -z "$CHG" ] || { echo "$CHG"; stop "są niezacommitowane zmiany w kodzie"; }
NEWER=$(find src cmake platform -type f -newer "$APK" | head -5)
[ -z "$NEWER" ] || { echo "$NEWER"; stop "są pliki kodu nowsze niż APK"; }
echo "   kod = $COMMIT_SHORT, bez niezacommitowanych zmian; pliki kodu nowsze niż APK: brak"

echo "== 3. GitHub"
command -v gh >/dev/null || stop "brak polecenia gh"
gh --version | head -1
gh release create --help 2>/dev/null | grep -q -- '--latest' || stop "ta wersja gh nie zna --latest; zaktualizuj gh"
if gh release view "$TAG" -R "$GH_REPO" >/dev/null 2>&1; then
  stop "wydanie $TAG już istnieje — nic nie robię"
fi
if git ls-remote --exit-code --tags origin "refs/tags/$TAG" >/dev/null 2>&1; then
  stop "tag $TAG już jest na GitHubie — nic nie robię"
fi
echo "   wydania i tagu $TAG jeszcze nie ma"

NOTES_FILE=$(mktemp)
cat > "$NOTES_FILE" <<KONIEC
**Wersja testowa — do prób, nie do pracy w terenie.** Wersja do pracy to 0.16.0 „Generic Ginkgo” (Rather Stable).

## Instalacja obok wersji głównej
- „WorkFieldGIS DEV” to osobna aplikacja z błękitnym pięciokątem w ikonie. Instaluje się obok wersji głównej i jej nie nadpisuje; poprzednią wersję DEV (0.17.10) aktualizuje.
- DEV ma własny katalog danych. Najlepiej próbować na kopii projektu.

## Co nowego względem 0.17.10
- **Okno „Podkłady” to katalog:** ponad 200 warstw (świat, GUGiK, Warszawa), wyszukiwarka, najczęściej używane, filtry zasięgu, tematu, formatu i zapisu. Arkusze ortofotomapy i modeli terenu otwierają pobieranie do projektu.
- **Mapa zasadnicza Warszawy z widoku mapy:** obiekty BDOT500, sieci GESUT i dane gestorów sieci z portalu mapa.um.warszawa.pl, zapisane w projekcie (działają bez sieci).
  - To publiczny podgląd z portalu, nie pełne bazy. Jedno pobranie obejmuje najwyżej 1 km²; plik ma metryczkę ze źródłem i warunkami Urzędu.
  - Styl jak na mapie zasadniczej: obiekty według kodu, drzewa jak na arkuszu, opisy nawierzchni i przewodów.
  - Warstwy w drzewie: zbiór, zwinięta pozycja, warstwy.
- **Podkład OpenStreetMap bez sieci** z pliku kafli w katalogu projektu.
- **Mapa po przesunięciu:** podgląd otoczenia nie znika, etykiety także w podglądzie.
- **Panele warstw:** większe strzałki kolejności (rozmiar w Ustawieniach), pełne nazwy warstw w kilku wierszach (przełącznik w Ustawieniach).
- **„Otwórz projekt”:** pasek ostatnich projektów z miniaturą, liczbą obiektów i datą edycji; przełącznik „tylko projekty” / „wszystkie pliki”.
- Poprawka: wywrotka po dodaniu niektórych podkładów na telefonie.

## Uwagi
- Przy dużej ilości obiektów mapy zasadniczej mapa może przycinać przy przesuwaniu — w pomiarze.
- Zgłoszenia z prób: opis, co się działo, i zrzut ekranu.

---
Architektura arm64-v8a · versionCode $VCODE · pakiet com.workfieldgis.appdev
Kod: commit $FULL (gałąź development)
APK md5 $MD5_NOW
KONIEC

echo "== 4. Nota wydania"
sed 's/^/   | /' "$NOTES_FILE"

if [ "$ZAPISZ" -ne 1 ]; then
  echo
  echo "PRÓBA zakończona — nic nie zmieniono."
  echo "Wydanie: bash $0 --zapisz $MD5_NOW"
  rm -f "$NOTES_FILE"
  exit 0
fi

[ "$MD5_GIVEN" = "$MD5_NOW" ] || { rm -f "$NOTES_FILE"; stop "podane md5 '$MD5_GIVEN' nie zgadza się z plikiem ($MD5_NOW)"; }

echo "== 5. Zakładam wydanie $TAG"
gh release create "$TAG" "$APK" -R "$GH_REPO" \
  --target "$FULL" \
  --title "$TITLE" \
  --prerelease --latest=false \
  --notes-file "$NOTES_FILE" || { rm -f "$NOTES_FILE"; stop "gh release create nie powiódł się"; }
rm -f "$NOTES_FILE"

echo "== 6. Sprawdzenie"
git fetch origin --tags --quiet
echo "   tag lokalnie: $(git rev-parse --short "$TAG^{commit}" 2>/dev/null || echo BRAK)"
SHA_GH=$(gh api "repos/$GH_REPO/releases/tags/$TAG" --jq '.assets[0].digest' | sed 's/^sha256://')
PRE=$(gh api "repos/$GH_REPO/releases/tags/$TAG" --jq '.prerelease')
LATEST=$(gh api "repos/$GH_REPO/releases/latest" --jq '.tag_name')
echo "   sha256 na GitHubie $SHA_GH"
echo "   pre-release: $PRE ; Latest: $LATEST"
if [ "$SHA_GH" = "$SHA_LOCAL" ] && [ "$PRE" = "true" ] && [ "$LATEST" != "$TAG" ]; then
  echo "WYDANE I SPRAWDZONE: https://github.com/$GH_REPO/releases/tag/$TAG"
else
  echo "UWAGA: wydanie założone, ale sprawdzenie się nie zgadza — wklej ten wynik."
  exit 1
fi
