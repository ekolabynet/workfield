#!/usr/bin/env bash
# WorkFieldGIS 15.12.2026 — wydanie 0.16.0 „Generic Ginkgo” (Rather Stable).
# Nowa nazwa kodowa = nowa seria oficjalna (parzysta, zasada z 19.10.2026).
# Kod: 0.14.51 + poprawka identyfikatorów [WF-REMEMBER-NO-IDENTITY] + pomiar etapów [WF-TIME].
#
# Wersja i kod brane z najnowszego APK (zbudowanego z BUMP=0 po ustawieniu 0.16.0 w scripts/build.sh).
# Ten skrypt robi jeden commit (scripts/build.sh + nota + ten skrypt), tag, push i wydanie z APK.
#
#   bash skrypty/jednorazowe/2026-12-15_wydaj_0.16.0.sh            # próba
#   bash skrypty/jednorazowe/2026-12-15_wydaj_0.16.0.sh --zapisz   # commit, tag, push, wydanie
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
POPRZEDNI_TAG=v0.14.51
HEAD_TYTUL="Identyfikatory drzew bez powtórzeń; pomiar etapów [WF-REMEMBER-NO-IDENTITY] [WF-TIME]"
TEN_SKRYPT=skrypty/jednorazowe/2026-12-15_wydaj_0.16.0.sh
NAZWA_KODOWA="Generic Ginkgo"
DOPISEK="(Rather Stable)"
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1

stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"
[ "$(git log -1 --format=%s)" = "$HEAD_TYTUL" ] || stop "ostatni commit to nie „${HEAD_TYTUL}” — najpierw 2026-12-15_commit_uuid_i_pomiary.sh --zapisz"

# 0. wersja z najnowszego APK w wydania/apk (to on jest na telefonie)
APK_NAJNOWSZY=$(ls -t wydania/apk/WorkFieldGIS-*-arm64-*.apk 2>/dev/null | head -1)
[ -n "$APK_NAJNOWSZY" ] || stop "nie ma żadnego APK w wydania/apk"
WERSJA=$(basename "$APK_NAJNOWSZY" | sed -E 's/^WorkFieldGIS-([0-9]+\.[0-9]+\.[0-9]+)-.*/\1/')
KOD=$(echo "$WERSJA" | awk -F. '{print $1*10000+$2*100+$3}')
TYTUL="WorkFieldGIS ${WERSJA} „${NAZWA_KODOWA}” ${DOPISEK}"
[ "$WERSJA" = "0.16.0" ] || stop "najnowszy APK ma wersję ${WERSJA}, a to wydanie ma być 0.16.0 — zbuduj z BUMP=0 po ustawieniu wersji"
grep -q "APP_CODENAME:-${NAZWA_KODOWA}}" scripts/build.sh || stop "scripts/build.sh nie ma nazwy kodowej ${NAZWA_KODOWA}"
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

Wydanie z 15.12.2026. Nowa seria „Generic Ginkgo”. Zastępuje 0.14.51.

## Identyfikatory drzew bez powtórzeń

- Nowe drzewo zawsze dostaje własny identyfikator. W wersjach 0.14.48–0.14.53 projekt, który miał zapamiętaną wartość pola uuid, przenosił identyfikator poprzedniego drzewa na nowe. Zdjęcia takich drzew mieszały się między nimi.
- Pole uuid i numer obiektu nie mają już pinezki „zapamiętaj”.
- Sprawdzone na telefonie w projekcie z zapamiętanym uuid: nowe drzewa mają różne identyfikatory, a zdjęcia są przypięte poprawnie.
- Drzewa zebrane wcześniej, z poprawnym identyfikatorem, nie wymagają żadnej zmiany.

## Projekty w pamięci wewnętrznej telefonu, nie na karcie SD

- Pomiar na tym samym projekcie: karta SD → pamięć wewnętrzna telefonu.
  - otwarcie projektu: około 10 s → około 4 s;
  - zapis zdjęcia do obiektu: 0,4–0,8 s → 0,15–0,2 s;
  - zapis zmian w formularzu: 0,25 s → 0,1 s.
- Zalecenie: projekty do pracy w terenie trzymać w pamięci wewnętrznej, a kartę na kopie zapasowe.

## Pomiar pracy aplikacji

- Aplikacja zapisuje w dzienniku telefonu czas etapów: otwarcie każdej warstwy, prace po otwarciu projektu, zapis obiektu, zapis formularza, uruchomienie aparatu i przyjęcie zdjęcia. Skrypt skrypty/perf_watch.sh pokazuje je na osi czasu razem z przestojami ekranu.
- Mniejsze zużycie: przegląd danych projektu liczony raz przy otwarciu, ograniczona pamięć podręczna rastrów, rzadsze próbkowanie czujnika położenia telefonu.

## Bez zmian od 0.14.51

- Poprawka przestojów przy zdjęciach, lżejsze miniatury i podgląd aparatu, wyłączony dziennik nieba.
- Funkcje wycofane czasowo w 0.14.51 (pinezki przy każdym polu, aparat w nagłówku formularza, zwarta tabela atrybutów i inne) wrócą pojedynczo, po pomiarze.

## Znane ograniczenia

- Zapis nowego obiektu trwa około 0,4 s także w pamięci wewnętrznej.
- Otwarcie projektu z karty SD nadal trwa około 10 s.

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
Wersja ${WERSJA} „${NAZWA_KODOWA}” ${DOPISEK} (versionCode ${KOD})

Nowa seria oficjalna. Kod 0.14.51 + [WF-REMEMBER-NO-IDENTITY] + [WF-TIME].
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
