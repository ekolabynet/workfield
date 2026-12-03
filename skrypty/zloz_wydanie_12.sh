#!/usr/bin/env bash
# Złożenie wydania PGRS 2602 w wersji 12.0 — baza i zdjęcia w jednym katalogu.
#
# Zdjęcia leżą dziś w DWÓCH drzewach i każde ma tylko część:
#   zwroty/.../DCIM         — sierpniowe platy_* i gatunki_*
#   wydania/.../v7_1/DCIM   — lipcowe JPEG_20260728*
# Skrypt bierze oba naraz; przy tej samej nazwie wybiera NAJWIĘKSZY plik,
# żeby do wydania nie trafiła kopia robocza pod nazwą oryginału.
#
#   bash zloz_wydanie_12.sh              # pokazuje plan, nic nie zapisuje
#   bash zloz_wydanie_12.sh --wykonaj
#   bash zloz_wydanie_12.sh --wykonaj --mimo-brakow   # gdy braków nie da się uzupełnić
#
# Pliki robocze (skrypt pythonowy, tabela nazw, baza) mogą leżeć gdziekolwiek
# w katalogu bieżącym, obok tego skryptu, w ~/Pobrane albo w katalogu zwrotu —
# skrypt ich szuka i mówi, gdzie znalazł. Ścieżki można nadpisać zmiennymi:
#   KORZEN=... DRUGIE=... WYDANIE=... bash zloz_wydanie_12.sh
set -uo pipefail

TU="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KORZEN="${KORZEN:-$HOME/WorkField/zwroty/zzw_2026/2026-08-27_pgrs_v10_0_wieczor}"
DRUGIE="${DRUGIE:-$HOME/Pobrane/WorkField/wydania/zzw_2026/zzw_pgrs_2602_inw_v7_1/DCIM}"
WYDANIE="${WYDANIE:-$HOME/WorkField/wydania/zzw_2026/zzw_pgrs_2602_inw_v12_0}"
SUCHO="--sucho"
MIMO=0
for arg in "$@"; do
  case "$arg" in
    --wykonaj)     SUCHO="" ;;
    --mimo-brakow) MIMO=1 ;;
  esac
done

# --- szukanie pliku roboczego w kilku sensownych miejscach -------------------
GDZIE_SZUKAM=("$PWD" "$TU" "$HOME/Pobrane" "$KORZEN" "$HOME/Pobrane/WorkField")
znajdz() {
  local nazwa="$1" k
  for k in "${GDZIE_SZUKAM[@]}"; do
    [ -f "$k/$nazwa" ] && { printf '%s/%s' "$k" "$nazwa"; return 0; }
  done
  # ostatnia szansa: poszukaj w głąb, ale tylko płytko i tylko w Pobranych
  k="$(find "$HOME/Pobrane" -maxdepth 3 -name "$nazwa" -type f 2>/dev/null | head -1)"
  [ -n "$k" ] && { printf '%s' "$k"; return 0; }
  return 1
}

BRAK=0
for n in przygotuj_zdjecia.py przeksztalcenie_nazw_pgrs.csv dane_pgrs_v12_0.gpkg; do
  if P="$(znajdz "$n")"; then
    printf '%-32s %s\n' "$n" "$P"
    case "$n" in
      przygotuj_zdjecia.py)          SKRYPT="$P" ;;
      przeksztalcenie_nazw_pgrs.csv) TABELA="$P" ;;
      dane_pgrs_v12_0.gpkg)          BAZA="$P"   ;;
    esac
  else
    printf '%-32s NIE ZNALEZIONO\n' "$n"
    BRAK=1
  fi
done
if [ "$BRAK" -eq 1 ]; then
  echo >&2
  echo "Szukałem w:" >&2
  printf '   %s\n' "${GDZIE_SZUKAM[@]}" >&2
  echo "Połóż brakujące pliki w jednym z tych katalogów albo wskaż katalog zwrotu:" >&2
  echo "   KORZEN=/sciezka/do/zwrotu bash $0" >&2
  exit 2
fi

# --- czy to na pewno rozbudowana wersja narzędzia ---------------------------
# Stara kopia przygotuj_zdjecia.py leżąca w katalogu roboczym nie zna kolumn
# nowa i nazwa_z_aparatu: bierze OSTATNIĄ kolumnę tabeli, czyli zrodlo_czasu,
# i melduje 421 braków o nazwie „exif". Wygląda to na brak zdjęć, a jest brakiem
# narzędzia — więc sprawdzamy to wprost, zamiast pozwolić na taki przebieg.
#
# Sama kontrola NIE stoi już tutaj. Stała tu wklejona i dokładnie taka sama
# byłaby potrzebna w każdym następnym launcherze — a wklejka rozjeżdża się
# przy pierwszej poprawce (tak powstały `scal_pze_02_09`, `_04_09`, `_07_09`:
# jeden czasownik, trzy daty). Jest więc jedna, w `wersje.sh`, i tam też
# siedzi powód, dla którego wersję CZYTA się z treści pliku, a nie przez
# uruchomienie skryptu z `--wersja`.
MIN_WER="1.0.0"
WERSJE_SH=""
for K in "$(dirname "$0")/wersje.sh" "${REPO:-/DATA/SOFT/GIS/QFIELD_Pro/QField}/skrypty/wersje.sh"; do
  [ -f "$K" ] && { WERSJE_SH="$K"; break; }
done
if [ -z "$WERSJE_SH" ]; then
  echo "ZATRZYMANE: nie ma wersje.sh (obok tego skryptu ani w \$REPO/skrypty/)." >&2
  echo "Bez niego nie da sie sprawdzic, czy \$SKRYPT nie jest stara kopia." >&2
  exit 2
fi
# shellcheck source=/dev/null
. "$WERSJE_SH"

if ! wymagaj_wersje "$SKRYPT" "$MIN_WER"; then
  echo >&2
  echo "Stara kopia nie zna kolumn nowa i nazwa_z_aparatu: bierze ostatnia kolumne" >&2
  echo "tabeli i zglasza 421 brakow o nazwie exif. Objaw wyglada jak brak zdjec," >&2
  echo "a jest brakiem narzedzia." >&2
  exit 2
fi
ostrzez_o_kopiach "$SKRYPT"

ZAL="$(dirname "$BAZA")/dane_pgrs_v12_0_ZAL.gpkg"
echo
for d in "$KORZEN/DCIM" "$DRUGIE"; do
  [ -d "$d" ] || { echo "Nie ma katalogu ze zdjęciami: $d" >&2; exit 2; }
done
echo "wydanie : $WYDANIE"
echo "źródła  : $KORZEN/DCIM"
echo "          $DRUGIE"
[ -n "$SUCHO" ] && echo "TRYB PRÓBNY — nic nie zostanie zapisane. Dodaj --wykonaj."
echo

# Zanim cokolwiek skopiujemy: przebieg na sucho i policzenie braków.
# Paczka z brakującymi zdjęciami wygląda tak samo jak kompletna, a odbiorca
# zauważy to dopiero przy odbiorze — więc domyślnie się tu zatrzymujemy.
PROBA="$(python3 "$SKRYPT" --zrodlo "$KORZEN/DCIM" --zrodlo "$DRUGIE" \
          --cel "$WYDANIE" --lista "$TABELA" --rozmiar 0 --sucho 2>&1)"
echo "$PROBA" | grep -vE '^   \.\.\.'
BRAKI="$(printf '%s' "$PROBA" | sed -n 's/.*brakujące: \([0-9]*\).*/\1/p' | head -1)"
BRAKI="${BRAKI:-0}"

if [ -n "$SUCHO" ]; then
  echo
  if [ "$BRAKI" -gt 0 ]; then
    echo "Brakuje $BRAKI zdjęć. Sprawdź brakujace_zdjecia.txt, zanim złożysz wydanie."
  else
    echo "Komplet. Powtórz z --wykonaj, żeby złożyć wydanie."
  fi
  exit 0
fi

if [ "$BRAKI" -gt 0 ] && [ "$MIMO" -eq 0 ]; then
  echo >&2
  echo "ZATRZYMANE: brakuje $BRAKI z 421 zdjęć, a to ma iść do zamawiającego." >&2
  echo "Lista w brakujace_zdjecia.txt. Albo dołóż katalog źródłowy:" >&2
  echo "   DRUGIE=/inna/sciezka/DCIM bash $0 --wykonaj" >&2
  echo "albo, jeśli wiesz, że tych zdjęć po prostu nie ma, powtórz z:" >&2
  echo "   bash $0 --wykonaj --mimo-brakow" >&2
  exit 3
fi

echo
python3 "$SKRYPT" \
  --zrodlo "$KORZEN/DCIM" \
  --zrodlo "$DRUGIE" \
  --cel "$WYDANIE" \
  --lista "$TABELA" \
  --rozmiar 0 --paczki --rozmiar-paczki 1900 || exit $?

mkdir -p "$WYDANIE"
cp -p "$BAZA" "$WYDANIE/"
if [ -f "$ZAL" ]; then
  mkdir -p "$(dirname "$WYDANIE")"
  cp -p "$ZAL" "$(dirname "$WYDANIE")/"
  echo
  echo "Kopia _ZAL leży POZA katalogiem wydania: $(dirname "$WYDANIE")/$(basename "$ZAL")"
  echo "Nie wysyłaj jej do ZZW — ma kolumny robocze i warstwy ZAL_*."
else
  echo
  echo "! Nie znalazłem dane_pgrs_v12_0_ZAL.gpkg obok bazy — kopia robocza nie została odłożona."
fi
echo
echo "--- złożone ---"
echo "baza    : $WYDANIE/$(basename "$BAZA")"
echo "zdjęcia : $WYDANIE/DCIM  ($(find "$WYDANIE/DCIM" -type f 2>/dev/null | wc -l) plików, $(find "$WYDANIE/DCIM" -mindepth 1 -type d 2>/dev/null | wc -l) katalogów)"
echo "paczki  : ${WYDANIE}_paczki"
