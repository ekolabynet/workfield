#!/usr/bin/env bash
# WorkFieldGIS 12.12.2026 — wydanie z serii 10–12.12: przyciski boczne, wyszukiwanie,
# stała belka, okno Warstwy, wnioski z terenu (Frontowa): formularz, ujednolicanie
# wartości, nowa tabela, palety i kształty kategorii, odległość etykiety.
#
# Wersja i kod brane z scripts/build.sh (podbite przez ostatni build, który jest na
# telefonie). Ten skrypt robi jeden commit (wersja: scripts/build.sh + nota + ten
# skrypt), tag, push i wydanie z APK. Nic poza tymi plikami nie wchodzi.
#
#   bash skrypty/jednorazowe/2026-12-12_wydaj.sh            # próba
#   bash skrypty/jednorazowe/2026-12-12_wydaj.sh --zapisz   # commit, tag, push, wydanie
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
POPRZEDNI_TAG=v0.14.18
HEAD_OCZEKIWANY=e708055fe
TEN_SKRYPT=skrypty/jednorazowe/2026-12-12_wydaj.sh
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1

stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"
[ "$(git rev-parse --short=9 HEAD)" = "$HEAD_OCZEKIWANY" ] || stop "HEAD to nie $HEAD_OCZEKIWANY (ostatni commit z 12.12) — od tamtej pory coś doszło albo commit nie przeszedł"

# 0. wersja z najnowszego APK w wydania/apk (22:17: scripts/build.sh ma już 0.14.41,
#    podbite przez build, który nie dał APK; kod od tamtej pory się nie zmienił)
APK_NAJNOWSZY=$(ls -t wydania/apk/WorkFieldGIS-*-arm64-*.apk 2>/dev/null | head -1)
[ -n "$APK_NAJNOWSZY" ] || stop "nie ma żadnego APK w wydania/apk"
WERSJA=$(basename "$APK_NAJNOWSZY" | sed -E 's/^WorkFieldGIS-([0-9]+\.[0-9]+\.[0-9]+)-.*/\1/')
KOD=$(echo "$WERSJA" | awk -F. '{print $2*100+$3}')
TYTUL="WorkFieldGIS ${WERSJA} „Fractal Fir”"
NOTA=docs/wydania/WhatsNew_${WERSJA//./-}.md
echo "== wersja z najnowszego APK: ${WERSJA}   kod: ${KOD}   (scripts/build.sh ma: $(grep -o 'APP_VERSION_NUM:-[0-9.]*' scripts/build.sh | head -1 | sed 's/.*:-//'))"

# APK musi być zbudowany PO ostatniej zmianie kodu aplikacji z tej serii
APK_CZAS=$(stat -c %Y "$APK_NAJNOWSZY")
for f in $(git diff --name-only "${POPRZEDNI_TAG}" HEAD -- src platform); do
  [ -f "$f" ] || continue
  [ "$(stat -c %Y "$f")" -le "$APK_CZAS" ] || stop "plik $f zmieniony po zbudowaniu $APK_NAJNOWSZY — APK nie zawiera tej zmiany"
done
echo "== APK zbudowany po ostatniej zmianie kodu: tak"

# 1. zmieniona dokładnie wersja
ZMIENIONE=$(git diff --name-only HEAD | LC_ALL=C sort | tr '\n' ' ')
[ "$ZMIENIONE" = "scripts/build.sh " ] || stop "zmienione pliki inne niż oczekiwane: $ZMIENIONE"
[ -f "$TEN_SKRYPT" ] || stop "ten skrypt ma leżeć w $TEN_SKRYPT"

# 2. APK — dokładnie jeden plik tej wersji, md5 zgodne z notatką i z tym, który testowano
mapfile -t APKI < <(ls wydania/apk/WorkFieldGIS-${WERSJA}-${KOD}-arm64-*.apk 2>/dev/null)
[ "${#APKI[@]}" -eq 1 ] || stop "oczekiwałem jednego APK ${WERSJA}, jest ${#APKI[@]}: ${APKI[*]:-brak}"
APK=${APKI[0]}
APK_MD5=$(md5sum "$APK" | cut -d' ' -f1)
grep -q "$APK_MD5" "${APK%.apk}.txt" 2>/dev/null || stop "md5 $APK_MD5 nie zgadza się z notatką ${APK%.apk}.txt"
echo "== APK: $APK   md5 $APK_MD5"

# 3. tagi: poprzedni jest przodkiem HEAD, nowego jeszcze nie ma
git fetch -q origin --tags || stop "git fetch --tags nie przeszedł (sieć?)"
git merge-base --is-ancestor "${POPRZEDNI_TAG}" HEAD || stop "${POPRZEDNI_TAG} nie jest przodkiem HEAD"
git rev-parse -q --verify "refs/tags/v${WERSJA}" >/dev/null && stop "tag v${WERSJA} już jest lokalnie"
git ls-remote --exit-code --tags origin "refs/tags/v${WERSJA}" >/dev/null 2>&1 && stop "tag v${WERSJA} już jest na GitHubie"
if gh release view "v${WERSJA}" >/dev/null 2>&1; then stop "wydanie v${WERSJA} już jest na GitHubie"; fi
echo "== commity od ${POPRZEDNI_TAG}:"
git --no-pager log --oneline "${POPRZEDNI_TAG}..HEAD"
echo "== zmiany w kodzie aplikacji od ${POPRZEDNI_TAG} :"
git --no-pager diff --stat "${POPRZEDNI_TAG}" HEAD -- src platform

TRESC=$(cat <<KONIEC_NOTY
# ${TYTUL}

Wydanie z 12.12.2026. Zawiera poprawki z 10–12 grudnia oraz wnioski z pracy w terenie.

## Mapa i wyszukiwanie

- Lupa wyszukiwania i dymek stoją po bokach mapy i niczego nie zasłaniają.
- Pole wyszukiwania nie rozwija już długiej listy kategorii. Kategorie wybiera się w Ustawieniach, a pod polem jest tylko odnośnik do nich. Barwy są czytelne w jasnym i ciemnym motywie.
- Na telefonie górna belka stoi na stałe, jest niższa, a wiersze oddziela delikatna linia. Mapa zaczyna się pod nią.

## Warstwy

- W oknie Warstwy widać pełne nazwy warstw. Kategorie stylu nie udają już osobnych warstw.
- Nowa, zwarta **tabela atrybutów** („Tabela atrybutów”): filtr szukający we wszystkich kolumnach, regulowana czcionka, miniatura mapy i zdjęć przy każdym obiekcie, wąskie kolumny rozszerzane stuknięciem nagłówka, menu: pokaż na mapie, edytuj atrybuty, edytuj geometrię, w atlasie, usuń. Miniatury mapy można wyłączyć. Dawna przeglądarka tabel jest pod „Pliki…”.
- **Ujednolić wartości**: przegląd wartości pola z liczbą obiektów, podobne zapisy (literówki, wielkość liter, polskie znaki) obok siebie, zamiana na jeden poprawny zapis. Przed zmianą aplikacja robi kopię bazy.

## Formularz

- Pinezka przy każdym polu zapamiętuje wartość dla następnego obiektu. Pinezka w nagłówku zapamiętuje wszystkie pola naraz.
- Ikona aparatu w nagłówku formularza, zawsze pod ręką przy dodawaniu obiektu.
- Przy pisaniu w polu tekstowym pojawiają się podpowiedzi wartości już wpisanych w tej kolumnie.

## Stylizacja i etykiety

- Palety barw w rodzinach (lista „Rodzina”): do kategorii (Okabe-Ito, Tableau 10, ColorBrewer), ciągłe (viridis i pokrewne) oraz 53 palety z pakietu paletteer (Tol, CARTOColors, Crameri, MetBrewer, Nord, teren i woda). Dotąd na telefonie były tylko trzy.
- Przy kategoriach warstwy punktowej można wybrać kształt symbolu — dla wszystkich kategorii albo dla każdej osobno.
- Kategorie zachowują rozmiar i kształt symbolu przy przełączaniu stylu.
- Odległość etykiety od obiektu w pikselach albo w % wielkości etykiety.

---
APK: arm64-v8a · versionCode ${KOD} · md5 \`${APK_MD5}\`
KONIEC_NOTY
)

echo "== nota (${NOTA}):"
echo "$TRESC"

if [ $ZAPISZ -eq 0 ]; then
  echo
  echo "PRÓBA — nic nie zmieniono. Wydanie: dopisz --zapisz"
  exit 0
fi

mkdir -p docs/wydania
printf '%s\n' "$TRESC" > "$NOTA"
# wersja w scripts/build.sh = wersja wydanego APK (następny build podbije dalej)
sed -i -E "s/(APP_VERSION_NUM:-)[0-9]+\.[0-9]+\.[0-9]+\}/\1${WERSJA}}/" scripts/build.sh
grep -q "APP_VERSION_NUM:-${WERSJA}}" scripts/build.sh || stop "nie ustawiłem wersji ${WERSJA} w scripts/build.sh"
git add scripts/build.sh "$NOTA" "$TEN_SKRYPT" || stop "git add wersji"
git commit -q -F - <<KONIEC || stop "commit wersji"
Wersja ${WERSJA} (versionCode ${KOD})

Wydanie z serii 10–12.12.2026: przyciski boczne, wyszukiwanie, stała belka,
okno Warstwy, wnioski z terenu (Frontowa): formularz, ujednolicanie wartości,
nowa tabela atrybutów, palety i kształty kategorii, odległość etykiety.
Nota: ${NOTA}

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
git tag -a "v${WERSJA}" -m "${TYTUL}" || stop "tag"
echo "== push development…"
git push origin development || stop "push development nie przeszedł — wydania NIE zakładam (tag v${WERSJA} jest tylko lokalnie)"
git push origin "v${WERSJA}" || stop "push tagu nie przeszedł — wydania NIE zakładam"
echo "== wydanie na GitHubie…"
gh release create "v${WERSJA}" "$APK" --verify-tag --title "${TYTUL}" --notes-file "$NOTA" || stop "gh release create nie przeszedł — commit i tag są na GitHubie; powtórz samo: gh release create v${WERSJA} $APK --verify-tag --title '${TYTUL}' --notes-file $NOTA"
echo "== gotowe:"
git --no-pager log --oneline -3
gh release view "v${WERSJA}" --json url,assets --jq '.url, (.assets[] | "  " + .name)'
