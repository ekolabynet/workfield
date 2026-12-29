#!/usr/bin/env bash
# WorkFieldGIS — wydanie testowe DEV 0.17.10 na GitHubie (pre-release).
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_wydaj_dev_0.17.10.sh
#
# Domyślnie tylko PRÓBA: sprawdza wszystko i nic nie zmienia.
# Wydanie robi dopiero:  bash 2026-12-29_wydaj_dev_0.17.10.sh --zapisz
#
# Co robi --zapisz:
#   1. zakłada na GitHubie tag v0.17.10-dev na commicie d74e00bb7 (origin/development),
#   2. zakłada wydanie oznaczone jako pre-release, NIE „Latest”, z APK DEV 0.17.10,
#   3. sprawdza sumę sha256 pliku na GitHubie z plikiem lokalnym.
# Niczego nie commituje, nie pushuje gałęzi i nie zmienia plików w repozytorium.

set -u

REPO_DIR="/DATA/SOFT/GIS/QFIELD_Pro/QField"
GH_REPO="ekolabynet/workfield"
TAG="v0.17.10-dev"
COMMIT_SHORT="d74e00bb7"
APK="$REPO_DIR/wydania/apk_dev/WorkFieldGIS-DEV-0.17.10-1710-arm64-20261220.apk"
APK_MD5="9c483c5cc254e510665a524a9dc574c5"
TITLE="WorkFieldGIS DEV 0.17.10 (wersja testowa)"

ZAPISZ=0
if [ "${1:-}" = "--zapisz" ]; then ZAPISZ=1; fi

stop() { echo "STOP: $*"; exit 1; }

cd "$REPO_DIR" || stop "brak katalogu $REPO_DIR"

echo "== 1. APK"
[ -f "$APK" ] || stop "brak pliku $APK"
MD5_NOW=$(md5sum "$APK" | cut -d' ' -f1)
echo "   md5 $MD5_NOW"
[ "$MD5_NOW" = "$APK_MD5" ] || stop "md5 APK inne niż oczekiwane $APK_MD5"
SHA_LOCAL=$(sha256sum "$APK" | cut -d' ' -f1)
echo "   sha256 $SHA_LOCAL"

echo "== 2. Kod"
git fetch origin development --tags --quiet || stop "git fetch nie powiódł się"
FULL=$(git rev-parse --verify "${COMMIT_SHORT}^{commit}") || stop "nie ma commita $COMMIT_SHORT"
REMOTE=$(git rev-parse origin/development)
echo "   commit $FULL"
echo "   origin/development $REMOTE"
git merge-base --is-ancestor "$FULL" "$REMOTE" || stop "commit $COMMIT_SHORT nie jest na origin/development"
NEWER=$(find src cmake platform -type f -newer "$APK" | head -5)
[ -z "$NEWER" ] || { echo "$NEWER"; stop "są pliki kodu nowsze niż APK"; }
echo "   pliki kodu nowsze niż APK: brak"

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
- „WorkFieldGIS DEV” to osobna aplikacja z błękitnym pięciokątem w ikonie. Instaluje się obok wersji głównej i jej nie nadpisuje.
- DEV ma własny katalog danych. Projekt do prób trzeba do niego skopiować; najlepiej próbować na kopii projektu.

## Co nowego względem 0.16.0
- **Szybsze otwieranie projektu.** W pomiarze na telefonie: ok. 1,8–2,2 s zamiast 3,2–3,8 s. Formularz dodawania obiektu przygotowuje się w tle po otwarciu.
- **Dwukrotne stuknięcie** w obiekt w trybie rysowania otwiera jego formularz od razu w edycji.
- **Przytrzymanie palca** na obiekcie rysowanej warstwy włącza przenoszenie.
- **Przycisk „Przenieś”** (cztery strzałki) na pasku formularza — działa też dla pojedynczych punktów.
- **Podkłady nie zaznaczają się** po stuknięciu w mapę. Dłoń w Warstwach włącza i wyłącza zaznaczanie każdej warstwy.
- **Pomiar czasów** (profiler) do szukania przestojów.

## Uwagi
- Zgłoszenia z prób: opis, co się działo, i zrzut ekranu.

---
Architektura arm64-v8a · versionCode 1710 · pakiet com.workfieldgis.appdev
Kod: commit $FULL (gałąź development)
APK md5 $APK_MD5
KONIEC

echo "== 4. Nota wydania"
sed 's/^/   | /' "$NOTES_FILE"

if [ "$ZAPISZ" -ne 1 ]; then
  echo
  echo "PRÓBA zakończona — nic nie zmieniono."
  echo "Wydanie: bash $0 --zapisz"
  rm -f "$NOTES_FILE"
  exit 0
fi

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
