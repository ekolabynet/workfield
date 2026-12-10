#!/usr/bin/env bash
# WorkFieldGIS 10.12.2026 — wydanie 0.14.18 „Fractal Fir” (kod 1418): poprawka
# do 0.14.16 — mapa przy 0,0, która się nie przesuwa [WF-EXTENT-GUARD] [WF-EXTENT-FALLBACK]
# i przejście do okolicy pozycji [WF-EXTENT-GNSS]. 0.14.17 był tylko buildem testowym.
#
# Poprawki są w commitach 3b76e8bec i następnym (GNSS). Ten skrypt robi jeden commit (wersja:
# scripts/build.sh + nota + ten skrypt), tag, push i wydanie z APK.
# Nic poza tymi plikami nie wchodzi (w drzewie leżą nieśledzone pliki Piotra).
#
#   bash skrypty/jednorazowe/2026-12-10_wydaj_0.14.18.sh            # próba
#   bash skrypty/jednorazowe/2026-12-10_wydaj_0.14.18.sh --zapisz   # commit, tag, push, wydanie
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
WERSJA=0.14.18
KOD=1418
TYTUL="WorkFieldGIS ${WERSJA} „Fractal Fir”"
NOTA=docs/wydania/WhatsNew_0-14-18.md
POPRZEDNI_TAG=v0.14.16
POPRAWKA_SHA=3b76e8bec
GNSS_TYTUL="Projekt otwarty na całej Polsce przechodzi do okolicy pozycji [WF-EXTENT-GNSS]"
APK_MD5_OCZEKIWANE=739de158c02c11bcfe4a367f4ea33636
TEN_SKRYPT=skrypty/jednorazowe/2026-12-10_wydaj_0.14.18.sh
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1

stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"
[ "$(git log -1 --format=%s HEAD)" = "$GNSS_TYTUL" ] || stop "HEAD to nie commit [WF-EXTENT-GNSS] — commit łatki GNSS nie przeszedł albo od tamtej pory coś doszło"
[ "$(git rev-parse --short=9 HEAD~1)" = "$POPRAWKA_SHA" ] || stop "HEAD~1 to nie commit poprawki $POPRAWKA_SHA"

# 1. zmieniona dokładnie wersja
ZMIENIONE=$(git diff --name-only HEAD | LC_ALL=C sort | tr '\n' ' ')
[ "$ZMIENIONE" = "scripts/build.sh " ] || stop "zmienione pliki inne niż oczekiwane: $ZMIENIONE"
grep -q "APP_VERSION_NUM:-${WERSJA}}" scripts/build.sh || stop "scripts/build.sh nie ma wersji ${WERSJA}"
[ -f "$TEN_SKRYPT" ] || stop "ten skrypt ma leżeć w $TEN_SKRYPT"

# 2. APK — dokładnie jeden plik tej wersji, md5 zgodne z notatką i z tym, który testowano
mapfile -t APKI < <(ls wydania/apk/WorkFieldGIS-${WERSJA}-${KOD}-arm64-*.apk 2>/dev/null)
[ "${#APKI[@]}" -eq 1 ] || stop "oczekiwałem jednego APK ${WERSJA}, jest ${#APKI[@]}: ${APKI[*]:-brak}"
APK=${APKI[0]}
APK_MD5=$(md5sum "$APK" | cut -d' ' -f1)
[ "$APK_MD5" = "$APK_MD5_OCZEKIWANE" ] || stop "APK ma md5 $APK_MD5, a testowany na telefonie $APK_MD5_OCZEKIWANE"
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
echo "== zmiany w kodzie aplikacji od ${POPRZEDNI_TAG} (powinno być pięć plików obu poprawek):"
git --no-pager diff --stat "${POPRZEDNI_TAG}" HEAD -- src platform

TRESC=$(cat <<KONIEC_NOTY
# ${TYTUL}

Wydanie z 10.12.2026 — poprawka do 0.14.16.

## Mapa, która stała przy 0,0

- Projekt bez widoku mapy (zwykle pusty, świeżo założony) nie otwiera się już w okolicy punktu 0,0 z mapą, której nie da się przesunąć ani powiększyć. Dostaje widok na swoje dane, a gdy danych jeszcze nie ma — na całą Polskę.
- Taki zepsuty widok nie jest już zapamiętywany. Dotąd raz zapamiętany wracał przy każdym starcie aplikacji. Projekty dotknięte usterką naprawią się same przy pierwszym otwarciu w tej wersji.
- Nowy projekt z menu („Nowy projekt”) startuje tam, gdzie jesteś (pozycja GNSS). Bez pozycji — w miejscu, które pokazywała mapa, o ile to Polska.
- Projekt, który otworzył się na całej Polsce, sam przechodzi do Twojej okolicy, gdy tylko pozna pozycję — z odbiornika ustawionego w aplikacji albo z GPS samego telefonu. Raz, przez pierwszą minutę; jeśli w tym czasie sam przybliżysz mapę, nic nie przeskakuje.

Bez zmian w tej wersji: lupa wyszukiwania schowana pod górną belką — sprawa w toku.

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
git add scripts/build.sh "$NOTA" "$TEN_SKRYPT" || stop "git add wersji"
git commit -q -F - <<KONIEC || stop "commit wersji"
Wersja ${WERSJA} (versionCode ${KOD})

Wydanie: mapa przy 0,0, która się nie przesuwa — zakres widoku pilnowany
i przejście do okolicy pozycji (poprawki: ${POPRAWKA_SHA} i następny commit). Nota: ${NOTA}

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
