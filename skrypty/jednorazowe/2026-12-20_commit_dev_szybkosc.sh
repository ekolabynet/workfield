#!/usr/bin/env bash
# WorkFieldGIS 20.12.2026 — commit pracy w DEV 18–20.12: aplikacja DEV (pakiet appdev, profiler, ikona),
# nagłówek formularza z aparatem, szybsze otwieranie projektu, przywrócone „prawdziwe wyłączanie zaznaczania”,
# skrypty profilera. scripts/build.sh NIE wchodzi (idzie do commita wydania). Bez push.
#   bash skrypty/jednorazowe/2026-12-20_commit_dev_szybkosc.sh            # próba
#   bash skrypty/jednorazowe/2026-12-20_commit_dev_szybkosc.sh --zapisz   # commit
set -u
REPO=${WF_REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}
HEAD_TYTUL="Wersja 0.16.0 „Generic Ginkgo” (Rather Stable) (versionCode 1600)"
TYTUL="Aplikacja DEV z profilerem; szybsze otwieranie projektu; prawdziwe wyłączanie zaznaczania"
ZAPISZ=0; [ "${1:-}" = "--zapisz" ] && ZAPISZ=1
stop() { echo "STOP: $*"; exit 1; }
cd "$REPO" || stop "nie ma $REPO"

# pliki śledzone zmienione łatkami — md5 po łatce
declare -A KOD=(
  ["src/gui/qml/QfFeatureForm.qml"]="50fca14a85854628831c505c9c924885"
  ["src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml"]="4a7504d34b15738e825dd521a4a92fa6"
  ["CMakeLists.txt"]="4c8e7459a7442049322b08d16e6bd343"
  ["cmake/Package.cmake"]="2d541a168eeab3f85938f34b8fda2cd3"
  ["platform/android/AndroidManifest.xml.in"]="ec2f2ab836cfefea849a46c50d89999e"
  ["src/app/qml/QgisMobileapp.qml"]="433a7ec2fa6a42450a87889f29aeb7f1"
  ["src/app/qml/QfQuickCaptureBar.qml"]="710b11ea5cfe7a9c9862a4ce880ef89a"
  ["src/app/qgismobileapp.cpp"]="fd32fbe501ab3ab14ab9d5100ee681c2"
  ["src/app/qml/QfMainDrawer.qml"]="32a2e2e543378de5983d17948de4ed33"
  ["src/core/qfidentifytool.cpp"]="9fb34763eebdda756cccddefd7feccee"
  ["src/core/qfappinterface.cpp"]="de3b8b44c51428305c9a2b3687132cd2"
)
# nowe pliki: ikona DEV z md5, reszta musi istnieć
declare -A NOWE_MD5=(
  ["platform/android/res/drawable/ic_launcher_foreground_dev.xml"]="49bd7a3863a4759085d5ea0812fcb067"
)
NOWE=( scripts/build_dev.sh scripts/dev_version.txt skrypty/ikona_dev.py skrypty/profil_dev.sh skrypty/profil_symbole.sh )
# instalatory do skrypty/jednorazowe/ (z ~/Pobrane po md5, gdy ich tam jeszcze nie ma)
declare -A NARZ=(
  ["2026-12-18_instaluj_naglowek_aparat.py"]="c1d212f92cfa4fe14548c7f31f0ddd3f"
  ["2026-12-19_instaluj_dev_profiler_ikona.py"]="ba5e6c3beef24eff74b3a1e8e0c01d19"
  ["2026-12-20_instaluj_szybsze_otwarcie.py"]="7332b0a764db226cb69f2d5caec970e6"
  ["2026-12-20_instaluj_zaznaczanie.py"]="51a6bf88ab99576abe5900179b038ddc"
  ["2026-12-20_commit_dev_szybkosc.sh"]="-"
)

echo "== gałąź: $(git rev-parse --abbrev-ref HEAD)   HEAD: $(git log -1 --format='%h %s')"
[ "$(git rev-parse --abbrev-ref HEAD)" = development ] || stop "nie jestem na gałęzi development"
[ "$(git log -1 --format=%s)" = "$HEAD_TYTUL" ] || stop "ostatni commit to nie „${HEAD_TYTUL}”"
[ -n "$(git diff --cached --name-only)" ] && stop "w indeksie już coś czeka — najpierw: git status"

# 1. zmienione pliki śledzone: tylko oczekiwane (+ scripts/build.sh, który zostaje)
while IFS= read -r f; do
  [ -z "$f" ] && continue
  [ "$f" = scripts/build.sh ] && continue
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

Aplikacja DEV obok wydanej [WF-DEV-APP] (18–19.12):
- pakiet com.workfieldgis.appdev, nazwa „WorkFieldGIS DEV”, seria 0.17.x
  (scripts/build_dev.sh, scripts/dev_version.txt), osobny folder danych
- błękitny pięciokąt w ikonie adaptacyjnej (ic_launcher_foreground_dev.xml),
  skrypty/ikona_dev.py dla starych Androidów
- manifest DEV „profileable”: simpleperf i Perfetto bez roota; wydana aplikacja bez zmian
- skrypty/profil_dev.sh (nagranie na telefonie) i skrypty/profil_symbole.sh
  (nazwy funkcji z biblioteki z buildu; simpleperf z obrazu dockera qfield_and_dev)

Nagłówek formularza dodawania (18.12): nazwa warstwy w jednej linii, aparat obok ✓
(QfFeatureForm.qml, gallery_relation_editor.qml)

Szybsze otwieranie projektu (20.12, profil Frontowej w DEV):
- formularz dodawania dostaje warstwę 4 s po otwarciu, a od razu przy rysowaniu
  obiektu albo otwarciu formularza [WF-DEFER-FORM] (QgisMobileapp.qml, QfQuickCaptureBar.qml)
- bez przechwytywacza adresów QQmlFileSelector — każda ikona szukała na dysku
  wariantów „+selektor”, których aplikacja nie ma [WF-NO-FILESELECTOR] (qgismobileapp.cpp)
- otwarcie Frontowej: 3,76 s (19.12, stary styl koron) → 1,81–1,98 s; przygotowanie
  po wczytaniu 0,93–1,18 s → 0,42–0,51 s; przestój po otwarciu 2,4–2,9 s → 1,0–1,8 s
  (część zysku daje szybki styl koron bez generatorów geometrii, gałąź plugins)

Prawdziwe wyłączanie zaznaczania — przywrócone z 1914f82a1 i c54336471 (cofnięte 15.12):
- dłoń w Warstwach pokazuje prawdziwy stan i działa dla każdej warstwy [WF-TOUCH-TRUTH]
  (QfMainDrawer.qml)
- podkłady (rastry, kafle wektorowe) domyślnie nie reagują na dotknięcie
  [WF-BASEMAP-NOTOUCH] (qfidentifytool.cpp, qfappinterface.cpp)
- zgłoszenie testera 20.12; potwierdzone na telefonie 15:27

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01Wt9ypWvcDqxQjbYYf46fu9
KONIEC
echo "== gotowe:"; git --no-pager log --oneline -3; git status --short -- src scripts skrypty/profil_dev.sh skrypty/profil_symbole.sh platform cmake CMakeLists.txt | head
