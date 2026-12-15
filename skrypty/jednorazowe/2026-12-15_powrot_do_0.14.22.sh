#!/usr/bin/env bash
# WorkFieldGIS 15.12.2026 — powrót KODU APLIKACJI (katalog src/) do stanu wersji 0.14.22
# (commit f56aff0 z 10.12.2026 — ta wersja pracowała w terenie 12.12 bez przestojów).
#
# Decyzja Piotra 15.12 13:54: „robimy rewers — cofamy wszystkie zmiany do wersji 0.14.22
# i wydajemy”. Powód: od 0.14.40 po zdjęciu aplikacja zwalnia; trzy łatki z 15.12 nie
# usunęły przyczyny, a typowanie z kodu zawiodło.
#
# Co robi: jeden NOWY commit, który przywraca pliki w src/ do stanu f56aff0. Historia
# zostaje — każdą cofniętą funkcję można potem przywrócić osobno (git revert / cherry-pick).
# Nie rusza: scripts/build.sh (numer wersji rośnie dalej), skrypty/, docs/, plików nieśledzonych.
#
#   bash 2026-12-15_powrot_do_0.14.22.sh            # próba
#   bash 2026-12-15_powrot_do_0.14.22.sh --zapisz   # commit
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
BAZA=f56aff0
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1
stop() { echo "STOP: $*"; echo "Nic nie zmieniono."; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"
git cat-file -e "${BAZA}^{commit}" 2>/dev/null || stop "nie ma commita ${BAZA} w tym repozytorium"
git merge-base --is-ancestor "$BAZA" HEAD || stop "${BAZA} nie jest przodkiem HEAD"
echo "== stan docelowy src/: $(git log -1 --format='%h %ci %s' "$BAZA")"

NIEZAPISANE=$(git diff --name-only HEAD -- src)
if [ -n "$NIEZAPISANE" ]; then
  echo "$NIEZAPISANE" | sed 's/^/   /'
  stop "w src/ są zmiany bez commita (wyżej) — przepadłyby. Najpierw: bash /tmp/commit_1215.sh --zapisz"
fi
if git diff --quiet "$BAZA" HEAD -- src; then
  stop "src/ jest już w stanie ${BAZA} — nie ma czego cofać"
fi

echo "== commity, których zmiany w src/ zostaną cofnięte:"
git --no-pager log --format='   %h %ad %s' --date=format:'%d.%m' "${BAZA}..HEAD" -- src
echo "== pliki (M = wraca do starej treści, D = usuwany, bo wtedy go nie było):"
git --no-pager diff --name-status HEAD "$BAZA" -- src | sed 's/^/   /'

if [ $ZAPISZ -eq 0 ]; then
  echo
  echo "PRÓBA — nic nie zmieniono. Cofnięcie: dopisz --zapisz"
  exit 0
fi

git restore --source="$BAZA" --staged --worktree -- src || stop "git restore nie przeszedł"
git diff --quiet "$BAZA" -- src || stop "po przywróceniu src/ różni się od ${BAZA} — sprawdź git status"
git commit -q -F - <<'KONIEC' || stop "commit się nie udał"
Kod aplikacji wraca do stanu 0.14.22 (f56aff0) [WF-BACK-TO-0.14.22]

Decyzja Piotra, teren Frontowa 15.12.2026 13:54: „cofamy wszystkie zmiany
do wersji 0.14.22”. Od 0.14.40 po dodaniu zdjęcia aplikacja zwalnia
(formularz staje na około minutę, wyjście z projektu pomaga na chwilę).
Łatki z 15.12 ([WF-THUMB-SIZE], [WF-CAMERA-PREVIEW], [WF-REMEMBER-BACK])
nie usunęły przyczyny; 0.14.22 pracowała 12.12 w terenie bez tego objawu.

Katalog src/ = stan f56aff0 (10.12.2026). Cofnięte zmiany z 12–15.12:
[WF-LAYER-LIST-ROWS], [WF-REMEMBER-ALL], [WF-REMEMBER-HEADER],
[WF-FORM-CAMERA], [WF-KNOWN-VALUES] (już usunięte 14.12),
[WF-VALUE-UNIFY], [WF-LAYER-TABLE], [WF-RAMPS], [WF-CATEGORY-SHAPE],
[WF-LABEL-DISTANCE], [WF-SYMBOL-INHERIT], [WF-TOUCH-TRUTH],
[WF-BASEMAP-NOTOUCH], [WF-RASTER-GPKG], [WF-STYLE-IMPORT-NAME],
[WF-REMEMBER-NO-IDENTITY], [WF-THUMB-SIZE], [WF-CAMERA-PREVIEW],
[WF-REMEMBER-BACK].

Historia zostaje: funkcje wracają pojedynczo, każda po pomiarze
i z przełącznikiem (PLAN_funkcje_eksperymentalne_2026-12-14.md).
scripts/build.sh, skrypty/ i docs/ bez zmian.

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "== zrobione:"
git --no-pager log -1 --stat --format='%h %ci %s' | tail -30
