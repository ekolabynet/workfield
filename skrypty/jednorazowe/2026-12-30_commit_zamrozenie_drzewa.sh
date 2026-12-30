#!/usr/bin/env bash
# WorkFieldGIS 30.12.2026 — commit [WF-TREE-FREEZE] (lista warstw zamrożona przy przenosinach w legendzie).
# Miejsce w repozytorium: skrypty/jednorazowe/2026-12-30_commit_zamrozenie_drzewa.sh
#   bash skrypty/jednorazowe/2026-12-30_commit_zamrozenie_drzewa.sh            PRÓBA
#   bash skrypty/jednorazowe/2026-12-30_commit_zamrozenie_drzewa.sh --zapisz   commit (bez push)
set -u
REPO="/DATA/SOFT/GIS/QFIELD_Pro/QField"
HEAD_EXPECTED="c2fe9d9c6ed285a7427e33820f87e39d752d6b1a"
SELF="skrypty/jednorazowe/2026-12-30_commit_zamrozenie_drzewa.sh"
CHANGED=(
  "src/app/qml/QgisMobileapp.qml|2cb5d14f59f2af93e60f7927310db03c"
  "src/app/qml/QfPrzepis.qml|b857327707a88ce1085842cd3d1a895b"
  "src/app/qml/QfMainDrawer.qml|c0419db66558b171a3b8e6332ee7f869"
  "src/app/qml/QfSekcjaModulow.qml|21f07bf567e4a0c68bd7a29f297af2ef"
  "src/app/qml/QfWyposazenie.qml|f699d39f6140963119466683cc31b0df"
)
NEW=(
  "skrypty/jednorazowe/2026-12-30_instaluj_zamrozenie_drzewa.py|2ac736e095ff300da0148925b1c94ede"
  "skrypty/jednorazowe/2026-12-30_test_zamrozenie_drzewa.sh|9ee36f318a15790052e88793fd9a08ff"
)

cd "$REPO" || exit 1
stop() { echo "STOP: $1"; exit 1; }

branch=$(git branch --show-current)
head=$(git rev-parse HEAD)
echo "== gałąź $branch, HEAD ${head:0:9}"
[ "$branch" = "development" ] || stop "to nie jest gałąź development"
[ "$head" = "$HEAD_EXPECTED" ] || stop "HEAD to nie ${HEAD_EXPECTED:0:9} — commit już zrobiony albo repozytorium się zmieniło"

echo "== zmienione pliki śledzone"
git diff --stat HEAD
want=""
for e in "${CHANGED[@]}"; do want+=" M ${e%%|*}"$'\n'; done
now=$(git status --porcelain --untracked-files=no | sort)
[ "$now" = "$(printf '%s' "$want" | sort)" ] || { echo "$now"; stop "zmienione są inne pliki niż pięć QML z poprawki — nie commituję w ciemno"; }

echo "== sumy kontrolne"
for e in "${CHANGED[@]}" "${NEW[@]}"; do
  rel=${e%%|*}; sum=${e##*|}
  [ -f "$rel" ] || stop "brak pliku $rel"
  got=$(md5sum "$rel" | cut -c1-32)
  [ "$got" = "$sum" ] || stop "$rel ma md5 $got, oczekiwane $sum"
  echo "   OK $rel"
done

if [ "${1:-}" != "--zapisz" ]; then
  echo "PRÓBA zakończona — nic nie zmieniono. Commit: bash $SELF --zapisz"
  exit 0
fi

add=()
for e in "${CHANGED[@]}" "${NEW[@]}"; do add+=("${e%%|*}"); done
[ -f "$SELF" ] && add+=("$SELF")
git add -- "${add[@]}" || stop "git add"
git commit -q -F - <<'KONIEC' || stop "git commit"
Legenda: przenosiny warstw zawsze przy zamrożonej liście warstw [WF-TREE-FREEZE]

- nowa funkcja mainWindow.withFrozenLayerTree(): zamraża płaską listę
  warstw (tylko gdy nikt inny jej nie zamroził), po pracy buduje ją od
  nowa, także po błędzie; ta sama lekcja co [WF-OSM-MOVE] z 24.11
- owinięte miejsca, które kopiują węzeł legendy i usuwają stary
  (doGrupy, grupaNaDol, moduł „załączniki”): import rysunku DXF,
  moduły przy otwarciu projektu, przepis, nowy projekt, warstwy modułu
  z przepisu, ekran Wyposażenie
- test na pulpicie 30.12 23:12: 4 przebudowy listy (nowy projekt,
  auto-wyposażenie ×2, rysunek CAD), bez wywrotki
- instalator i skrypt testu w skrypty/jednorazowe/

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
git --no-pager log -1 --stat
echo "GOTOWE. Push na GitHub osobno, po zgodzie."
