#!/usr/bin/env bash
# WorkFieldGIS 15.12.2026 — commit: poprawka identyfikatorów [WF-REMEMBER-NO-IDENTITY] (przywrócona),
# pomiar etapów [WF-TIME] cz. 1 i 2, trzy oszczędności, narzędzia z wieczoru 15.12.
# scripts/build.sh NIE wchodzi (idzie do commita wydania).
#   bash skrypty/jednorazowe/2026-12-15_commit_uuid_i_pomiary.sh            # próba
#   bash skrypty/jednorazowe/2026-12-15_commit_uuid_i_pomiary.sh --zapisz   # commit
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
HEAD_TYTUL="Wersja 0.14.51 (versionCode 1451)"
TYTUL="Identyfikatory drzew bez powtórzeń; pomiar etapów [WF-REMEMBER-NO-IDENTITY] [WF-TIME]"
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1
stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

declare -A KOD=(
  ["src/app/qml/QgisMobileapp.qml"]="61495905e975ba4b13000521131fda46"
  ["src/app/qml/QfKontrolaProjektu.qml"]="786ea8cc25cf94696dc6c3f095dfa567"
  ["src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml"]="44e3b76308a557929353b096288efe7b"
  ["src/app/qgismobileapp.cpp"]="16737ce11b66c633a192e00459afde35"
  ["src/app/main.cpp"]="02153b09196da948ec9ce3e45921dd42"
  ["src/core/captureattitude.cpp"]="38878034c74c055cfe931d28c856a8db"
  ["src/app/qml/QfSettingsObjects.qml"]="890ef2825628b0904b5936c48737c8e7"
  ["src/app/qml/QfPrzepis.qml"]="a31dfb0786cca20bef9b8e8d64411f13"
  ["src/app/qml/QfDashBoard.qml"]="c4d8ac9327731b2976971c5c824eeada"
  ["src/app/qml/QfQuickCaptureBar.qml"]="ce53fc028ab49aabce189ebe743680df"
  ["src/app/qml/QfMainDrawer.qml"]="e24e96fd8d47dceddc2aa0a61113d754"
  ["src/app/qml/QfSekcjaModulow.qml"]="e9cae914563dc03c9bf50bf9f862abed"
  ["src/gui/qml/QfFeatureForm.qml"]="28c14e2c0f84e0ae4f7fd67278a526d2"
  ["src/core/qffeaturemodel.cpp"]="249ad7fd743221a9893aa9c92f646e70"
  ["src/gui/qfattributeformmodelbase.cpp"]="1e79fc42fd3db4b8e8381c52a3320b12"
  ["skrypty/perf_watch.sh"]="855ab696aa5d780a4e98e5270e0f9504"
)
# narzędzia: plik w skrypty/jednorazowe/ i oczekiwane md5 (brak lub inna wersja = pominięte z uwagą)
declare -A NARZ=(
  ["2026-12-15_instaluj_pomiar_etapow.py"]="e4522008fefa633c27c50d9e3753ddd7"
  ["2026-12-15_instaluj_pomiar_etapow_2.py"]="966fcd4b02d6b227feb7a8f81d180ba2"
  ["2026-12-15_instaluj_uuid_bez_pamieci.py"]="fb4bdac79b338683903a82e2070206f5"
  ["2026-12-15_przenies_Frontowa_do_pamieci.sh"]="14744e24638f321a4b653fda4f8a842a"
  ["2026-12-15_lista_ostatnich_drzew.py"]="252263947d615bac803043ec5a22c278"
  ["2026-12-15_usun_testowe_drzewa.py"]="bcd7cfa1ebce257e3b66557b07a1c7c7"
  ["2026-12-15_sprawdz_uuid.py"]="e943afe0d7e5e90e6755790badbecd2c"
  ["2026-12-15_commit_uuid_i_pomiary.sh"]="-"
)

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ "$(git log -1 --format=%s)" = "$HEAD_TYTUL" ] || stop "ostatni commit to nie „${HEAD_TYTUL}”"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"

# 1. zmienione pliki śledzone: tylko oczekiwane (+ scripts/build.sh, który zostaje)
for f in $(git diff --name-only HEAD); do
  [ "$f" = scripts/build.sh ] && continue
  [ -n "${KOD[$f]:-}" ] || stop "zmieniony plik spoza listy: $f"
done
for f in "${!KOD[@]}"; do
  m=$(md5sum "$f" 2>/dev/null | cut -d' ' -f1)
  [ "$m" = "${KOD[$f]}" ] || stop "$f ma md5 ${m:-brak}, oczekiwane ${KOD[$f]} (łatka niezainstalowana albo zmieniona)"
done
echo "== kod: ${#KOD[@]} plików, md5 zgodne"

# 2. narzędzia
DODAJ=()
for n in "${!NARZ[@]}"; do
  d="skrypty/jednorazowe/$n"
  want=${NARZ[$n]}
  if [ "$want" = "-" ]; then [ -f "$d" ] && DODAJ+=("$d"); continue; fi
  have=$(md5sum "$d" 2>/dev/null | cut -d' ' -f1)
  if [ "$have" != "$want" ]; then
    stem=${n%.*}; ext=${n##*.}
    for p in $(ls -t ~/Pobrane/"$stem"*."$ext" 2>/dev/null); do
      if [ "$(md5sum "$p" | cut -d' ' -f1)" = "$want" ]; then
        [ $ZAPISZ -eq 1 ] && cp "$p" "$d"
        have=$want; echo "   z Pobrane: $p → $d"; break
      fi
    done
  fi
  if [ "$have" = "$want" ]; then DODAJ+=("$d"); else echo "   UWAGA: pomijam $n (nie ma wersji o md5 $want)"; fi
done
echo "== narzędzia do commita: ${#DODAJ[@]}"
git --no-pager diff --stat HEAD -- "${!KOD[@]}"

if [ $ZAPISZ -eq 0 ]; then echo; echo "PRÓBA — nic nie zmieniono. Commit: dopisz --zapisz"; exit 0; fi

git add -- "${!KOD[@]}" "${DODAJ[@]}" || stop "git add"
git commit -q -F - <<KONIEC || stop "commit"
${TYTUL}

Identyfikator drzewa nigdy nie przechodzi na następne [WF-REMEMBER-NO-IDENTITY]
(qffeaturemodel.cpp, qfattributeformmodelbase.cpp):
- przywrócone z 023cf6b; zniknęło przy powrocie do 0.14.22 [WF-BACK-TO-0.14.22]
- projekt Frontowa ma od 12–14.12 zapisane „zapamiętaj” dla uuid; 15.12 punkty
  testowe 126–157 dostały 7 wspólnych uuid
- telefon 1, 0.14.54: nowe drzewa 158 i 159 z różnymi uuid, zdjęcia zgodne po obu kluczach

Pomiar etapów w dzienniku telefonu „WorkField [WF-TIME]: etap N ms”:
- otwarcie projektu: odczyt każdej warstwy, obsługi „projekt wczytany”, prace po wczytaniu
- zdjęcie: zapis obiektu nadrzędnego, przygotowanie, aparat, przyjęcie zdjęcia
- zapis formularza: create / save / obsługi
- skrypty/perf_watch.sh 1.3.0 pokazuje etapy na osi czasu

Oszczędności (bez mierzalnej zmiany w pomiarze 15.12):
- stan projektu liczony raz przy otwarciu [WF-STATE-ONCE]
- GDAL_CACHEMAX 64 MB [WF-GDAL-CACHE], akcelerometr 10 Hz [WF-SENSOR-RATE]

Pomiar 15.12 (telefon 1, ten sam projekt): karta SD → pamięć wewnętrzna
- otwarcie projektu ok. 10 s → ok. 4 s, odczyt warstw 5,7 s → 1,9 s
- zapis wiersza zdjęcia 0,4–0,8 s → 0,15–0,21 s, zapis formularza 0,25 s → 0,1 s
Projekt Frontowa przeniesiony do pamięci wewnętrznej (przenies_Frontowa_do_pamieci.sh).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "== gotowe:"; git --no-pager log --oneline -3; git status --short -- src skrypty/perf_watch.sh scripts | head
