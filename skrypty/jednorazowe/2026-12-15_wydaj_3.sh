#!/usr/bin/env bash
# WorkFieldGIS 15.12.2026 — wydanie: przyczyna przestojów przy zdjęciach usunięta
# ([WF-GALLERY-IDLE]); kod aplikacji = 0.14.22 + ta poprawka. Prostuje notę 0.14.47.
#
# Wersja i kod brane z scripts/build.sh (podbite przez ostatni build, który jest na
# telefonie). Ten skrypt robi jeden commit (wersja: scripts/build.sh + nota + ten
# skrypt), tag, push i wydanie z APK. Nic poza tymi plikami nie wchodzi.
#
#   bash skrypty/jednorazowe/2026-12-15_wydaj_3.sh            # próba
#   bash skrypty/jednorazowe/2026-12-15_wydaj_3.sh --zapisz   # commit, tag, push, wydanie
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
POPRZEDNI_TAG=v0.14.47
HEAD_TYTUL="Przestój przy zdjęciach usunięty; lżejsze zdjęcia; monitoring przestojów [WF-GALLERY-IDLE]"
TEN_SKRYPT=skrypty/jednorazowe/2026-12-15_wydaj_3.sh
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1

stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"
[ "$(git log -1 --format=%s)" = "$HEAD_TYTUL" ] || stop "ostatni commit to nie „${HEAD_TYTUL}” — najpierw 2026-12-15_commit_stan_po_pomiarach.sh --zapisz"

# 0. wersja z najnowszego APK w wydania/apk (to on jest na telefonie)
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

Wydanie z 15.12.2026. Zastępuje 0.14.44 i 0.14.47.

## Przestoje przy dodawaniu zdjęć — usunięte

- W projektach z wieloma obiektami ze zdjęciami aplikacja po dodaniu zdjęcia potrafiła stanąć na około minutę. Im więcej obiektów miało zdjęcia, tym było gorzej.
- Przyczyna: zamknięta galeria zdjęć stale obserwowała każdy folder zdjęć projektu i po każdym nowym zdjęciu wielokrotnie składała listę wszystkich zdjęć. Teraz robi to tylko wtedy, gdy jest otwarta.
- Zmierzone na telefonie w projekcie ze 136 folderami zdjęć: przy pracy ciągłej (obiekt, zdjęcie, zapis) ekran staje najwyżej na 0,3–0,9 s.
- Sprostowanie: nota wersji 0.14.47 mówiła o usunięciu tych przestojów. Tamte poprawki nie trafiały w przyczynę.

## Mniej pamięci przy zdjęciach

- Miniatury zdjęć w formularzu i podgląd w aparacie wbudowanym nie są już trzymane w pełnej rozdzielczości. W pomiarze szczyt pamięci aplikacji spadł z około 1,5 GB do 0,95 GB. Zdjęcia na dysku są bez zmian.

## Powrót do sprawdzonego kodu

- Poza poprawkami z tej noty aplikacja działa na kodzie wersji 0.14.22, która pracowała w terenie 12.12.
- Czasowo wycofane funkcje z wersji 0.14.40–0.14.47: pinezki „zapamiętaj wartość” i aparat w nagłówku formularza, zwarta tabela atrybutów, ujednolicanie wartości, palety i kształty kategorii, odległość etykiet, podkłady bez dotyku, raster GPKG przez „Dodaj z pliku”, „Importuj styl”. Będą wracać pojedynczo, każda po pomiarze na telefonie.
- Dziennik nieba (zapis satelitów) jest wyłączony. Dane nieba zapisane wcześniej w projektach zostają.

## Pomiar pracy aplikacji

- Aplikacja zapisuje w dzienniku telefonu każdy przestój ekranu dłuższy niż 0,3 s, z czasem trwania i ostatnią czynnością. Skrypt skrypty/perf_watch.sh zbiera to przez kabel razem z pamięcią i wątkami.

## Znane ograniczenia

- Otwarcie dużego projektu trwa około 10 s, w tym czasie ekran nie reaguje.
- Pierwsze zdjęcie po otwarciu projektu: kilka sekund przestoju przed aparatem i po powrocie. Kolejne zdjęcia idą bez opóźnień.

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

Kod 0.14.22 + [WF-GALLERY-IDLE] (przyczyna przestojów przy zdjęciach),
lżejsze zdjęcia, niebo wyłączone, monitoring przestojów.
Nota: ${NOTA}

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>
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
