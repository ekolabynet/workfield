#!/usr/bin/env bash
# WorkFieldGIS 10.12.2026 — commit łatek [WF-SIDE-BUTTONS] i [WF-SIDE-BUTTONS-2]:
# lupa jako najwyższy przycisk po lewej, dymek ostrzeżeń domyślnie ukryty.
# Domyślnie PRÓBA. Commit dopiero z --zapisz. scripts/build.sh (podbita wersja)
# może być zmieniony, ale NIE wchodzi do tego commitu — wejdzie z wydaniem.
set -u
cd /DATA/SOFT/GIS/QFIELD_Pro/QField || exit 1

declare -A MD5=(
  ["src/app/qml/QfSettings.qml"]="f3369a83dfe0e71caf746c2358e20c3f"
  ["src/app/qml/QgisMobileapp.qml"]="cb99942167a02dc28080c032792a3245"
  ["src/app/qml/QfKontrolaProjektu.qml"]="a03ac6d93a8844280fd3ba397210631a"
)
OCZEKIWANE=("${!MD5[@]}")
INSTALATORY=(
  "skrypty/jednorazowe/2026-12-10_instaluj_przyciski_boczne.py"
  "skrypty/jednorazowe/2026-12-10_instaluj_lupa_najwyzej.py"
)

echo "gałąź: $(git rev-parse --abbrev-ref HEAD)"
echo "ostatni commit: $(git log -1 --format='%h %ci %s')"
echo "--- git diff --stat HEAD"
git diff --stat HEAD
echo "---"

STOP=0
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || { echo "STOP: nie jestem na gałęzi development"; STOP=1; }
[ -n "$(git diff --cached --name-only)" ] && { echo "STOP: w indeksie już coś czeka — najpierw: git status"; STOP=1; }
while IFS= read -r plik; do
  [ -z "$plik" ] && continue
  [ "$plik" = "scripts/build.sh" ] && continue
  [ -n "${MD5[$plik]+x}" ] || { echo "STOP: zmieniony plik spoza listy: $plik"; STOP=1; }
done < <(git diff --name-only HEAD)
for o in "${OCZEKIWANE[@]}"; do
  jest=$(md5sum "$o" | cut -d' ' -f1)
  [ "$jest" = "${MD5[$o]}" ] || { echo "STOP: $o ma md5 $jest, oczekiwane ${MD5[$o]}"; STOP=1; }
done
for i in "${INSTALATORY[@]}"; do
  [ -f "$i" ] || { echo "STOP: nie ma $i"; STOP=1; }
done

if [ $STOP -ne 0 ]; then
  echo "Nic nie zacommitowano."
  exit 1
fi
if [ "${1:-}" != "--zapisz" ]; then
  echo "PRÓBA: wszystko się zgadza (scripts/build.sh zostaje poza commitem). Commit: dodaj --zapisz"
  exit 0
fi

git add -- "${OCZEKIWANE[@]}" "${INSTALATORY[@]}"
git commit -F - <<'KONIEC'
Lupa jako najwyższy przycisk po lewej, dymek ostrzeżeń domyślnie ukryty [WF-SIDE-BUTTONS]

Piotr 10.12 08:33: przycisk wyszukiwania i żółty dymek z prawej chowały się
za górną belką. „Niech będą pokazywać się jako najwyższe przyciski —
wyszukiwanie z lewej jest bardziej potrzebne”, dymek „domyślnie ukryty”.

- lupa stoi nad najwyższym przyciskiem lewej strony: nad +/−, gdy pasek
  szybkiego zapisu jest z prawej, inaczej nad kolumną narzędzi; dotknięcie
  otwiera wyszukiwanie u góry ekranu, przytrzymanie — jego ustawienia
- żółty dymek ostrzeżeń projektu siada po prawej na wysokości lupy;
  pasek szybkiego zapisu go omija
- Ustawienia → mapa: „Przycisk wyszukiwania” (domyślnie włączony)
  i „Dymek ostrzeżeń projektu” (domyślnie wyłączony); ostrzeżenia są
  zawsze w menu → Naprawa projektu
- dziennik: [WF-SIDE-BUTTONS], [WF-SIDE-BUTTONS-2]

Instalatory: skrypty/jednorazowe/2026-12-10_instaluj_przyciski_boczne.py,
skrypty/jednorazowe/2026-12-10_instaluj_lupa_najwyzej.py

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "--- po commicie"
git log -1 --stat --format='%h %ci %s'
