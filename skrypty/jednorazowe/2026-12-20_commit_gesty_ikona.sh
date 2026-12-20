#!/usr/bin/env bash
# WorkFieldGIS 20.12.2026 — commit: gesty edycji na mapie, przycisk „Przenieś”, błękitna ikona DEV w APK.
# scripts/build.sh i scripts/dev_version.txt NIE wchodzą. Bez push.
#   bash skrypty/jednorazowe/2026-12-20_commit_gesty_ikona.sh            # próba
#   bash skrypty/jednorazowe/2026-12-20_commit_gesty_ikona.sh --zapisz   # commit
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
HEAD_TYTUL="Aplikacja DEV z profilerem; szybsze otwieranie projektu; prawdziwe wyłączanie zaznaczania"
TYTUL="Gesty edycji: dwukrotne stuknięcie i przytrzymanie; przycisk Przenieś; ikona DEV"
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1
stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

# pliki śledzone zmienione łatkami — md5 po łatce
declare -A KOD=(
  ["src/app/qml/QgisMobileapp.qml"]="d652bf79d45a54e5d860b93de8bc7039"
  ["src/gui/qml/QfNavigationBar.qml"]="d896426912590022c985ad7c1711aa5e"
  ["cmake/Package.cmake"]="600f5ec27d5fde773f33f56d565b48b3"
)
declare -A NOWE_MD5=()
NOWE=()
# instalatory do skrypty/jednorazowe/ (z ~/Pobrane po md5, gdy ich tam jeszcze nie ma)
declare -A NARZ=(
  ["2026-12-20_instaluj_gesty_edycji.py"]="1423ff73f7877f26d75b059fc41bc068"
  ["2026-12-20_instaluj_przenies_v2.py"]="649c5a78f710020e0838926077f79971"
  ["2026-12-20_instaluj_ikona_dev_v2.py"]="fa7203224ffd1d773f47219e5efe8db1"
  ["2026-12-20_commit_gesty_ikona.sh"]="-"
)

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ "$(git log -1 --format=%s)" = "$HEAD_TYTUL" ] || stop "ostatni commit to nie „${HEAD_TYTUL}”"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"

# 1. zmienione pliki śledzone: tylko oczekiwane (+ scripts/build.sh, który zostaje)
while IFS= read -r f; do
  [ -z "$f" ] && continue
  [ "$f" = scripts/build.sh ] && continue
  [ "$f" = scripts/dev_version.txt ] && continue
  [ -n "${KOD[$f]:-}" ] || stop "zmieniony plik spoza listy: $f"
done < <(git diff --name-only HEAD)
for f in "${!KOD[@]}"; do
  m=$(md5sum "$f" 2>/dev/null | cut -d' ' -f1)
  [ "$m" = "${KOD[$f]}" ] || stop "$f ma md5 ${m:-brak}, oczekiwane ${KOD[$f]} (łatka niezainstalowana albo zmieniona)"
done
echo "== kod: ${#KOD[@]} plików, md5 zgodne"

# 2. nowe pliki
DODAJ=()
for f in "${!NOWE_MD5[@]}"; do
  m=$(md5sum "$f" 2>/dev/null | cut -d' ' -f1)
  [ "$m" = "${NOWE_MD5[$f]}" ] || stop "$f ma md5 ${m:-brak}, oczekiwane ${NOWE_MD5[$f]}"
  DODAJ+=("$f")
done
for f in "${NOWE[@]}"; do
  [ -f "$f" ] || stop "nie ma pliku $f"
  DODAJ+=("$f"); echo "   nowy: $f  md5 $(md5sum "$f" | cut -d' ' -f1)"
done

# 3. instalatory
mkdir -p skrypty/jednorazowe
for n in "${!NARZ[@]}"; do
  d="skrypty/jednorazowe/$n"
  want=${NARZ[$n]}
  if [ "$want" = "-" ]; then [ -f "$d" ] && DODAJ+=("$d"); continue; fi
  have=$(md5sum "$d" 2>/dev/null | cut -d' ' -f1)
  if [ "$have" != "$want" ]; then
    stem=${n%.*}; ext=${n##*.}
    while IFS= read -r p; do
      [ -z "$p" ] && continue
      if [ "$(md5sum "$p" | cut -d' ' -f1)" = "$want" ]; then
        [ $ZAPISZ -eq 1 ] && cp "$p" "$d"
        have=$want; echo "   z Pobrane: $p → $d"; break
      fi
    done < <(ls -t ~/Pobrane/"$stem"*."$ext" 2>/dev/null)
  fi
  if [ "$have" = "$want" ]; then DODAJ+=("$d"); else echo "   UWAGA: pomijam $n (nie ma wersji o md5 $want)"; fi
done
echo "== nowe pliki i instalatory do commita: ${#DODAJ[@]}"
git --no-pager diff --stat HEAD -- "${!KOD[@]}"

if [ $ZAPISZ -eq 0 ]; then echo; echo "PRÓBA — nic nie zmieniono. Commit: dopisz --zapisz"; exit 0; fi

git add -- "${!KOD[@]}" "${DODAJ[@]}" || stop "git add"
git commit -q -F - <<KONIEC || stop "commit"
${TYTUL}

Gesty w trybie rysowania (ołówek przy warstwie), na obiekcie tej warstwy (QgisMobileapp.qml):
- dwukrotne stuknięcie otwiera formularz od razu do edycji [WF-DOUBLETAP-EDIT];
  pojedyncze — do przeglądania, jak dotąd
- przytrzymanie palca włącza przenoszenie: celownik + zatwierdź/anuluj [WF-LONGPRESS-MOVE]
- poza takim obiektem gesty bez zmian (przybliżenie, menu mapy); własne wskazanie
  (wfGestureIdentify) nie rusza listy obiektów
- telefon 20.12: dwukrotne stuknięcie fid 233 → edycja w ok. 0,3 s; przytrzymanie fid 156 →
  przeniesienie udane, cofnięte

Przycisk „Przenieś” (cztery strzałki) na pasku formularza obiektu [WF-MOVE-BUTTON]
(QfNavigationBar.qml) — był tylko w menu ⋮; widoczny także dla warstw punktowych
(v2: edycja geometrii, od której zależał w v1, jest ukryta dla pojedynczych punktów)

Błękitna ikona DEV naprawdę w APK [WF-DEV-ICON] (cmake/Package.cmake): kopia platform/android/
do android-template nadpisywała warstwę _dev podstawioną w CMakeLists.txt (APK 0.17.9 malinowy);
podmiana po kopii, plik *_dev.xml usuwany z szablonu

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "== gotowe:"; git --no-pager log --oneline -3; git status --short -- src cmake | head
