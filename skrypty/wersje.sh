#!/usr/bin/env bash
# wersje.sh — jedna funkcja, której używają wszystkie skrypty uruchamiające.
#
# Nie uruchamia się sama. Wczytuje się:
#     source "$(dirname "${BASH_SOURCE[0]}")/wersje.sh"
#     wymagaj_wersje "$SKRYPT" "1.0.0" || exit 2
#
# Dlaczego osobny plik, a nie wklejka w każdym launcherze: ta sama kontrola
# była już potrzebna w `zloz_wydanie_12.sh` i będzie w każdym następnym.
# Wklejona dwa razy rozjedzie się przy pierwszej poprawce — tak powstało
# `scal_pze_02_09`, `_04_09` i `_07_09`: jeden czasownik, trzy daty.
#
# Dlaczego NIE numer wersji w nazwie pliku: wersję w nazwie niosą DANE
# (`dane_pgrs_v12_0.gpkg`), bo baz trzyma się kilka obok siebie. Kodu nie —
# historię trzyma git, a kopia robocza jest jedna. `odzysk_zdjec_1_1_0.py`
# obok `_1_2_0.py` to dwa pliki uruchamialne i każda komenda do przepisania.
# Problemem nigdy nie było „nie wiem, którą mam wersję", tylko „stara kopia
# poszła i nikt nie zauważył" — a na to lekarstwem jest ta kontrola.

WERSJE_SH_WERSJA="1.2.0"

# wersja_z_pliku <skrypt>
# CZYTA linie `WERSJA = "x.y.z"` z TRESCI pliku. NIE URUCHAMIA skryptu.
#
# Pierwsza wersja tego pliku pytala przez `python3 "$skrypt" --wersja`.
# Proba 16.10 pokazala, dlaczego tak nie wolno: `wydanie_ptr_12.py` nie ma
# argparse i robi wszystko na poziomie modulu, wiec `--wersja` zostalo
# ZIGNOROWANE, a skrypt sie WYKONAL — guard zbudowalby wydanie, zanim zdazyl
# zdecydowac, czy wolno je budowac. Kontrola, ktora moze wywolac to, czemu
# ma zapobiegac, nie jest kontrola.
#
# Wersje czyta sie wiec tak, jak czyta edytor: otwierajac plik.
# To jest rowniez PELNA prawda o tym, co sie wykona — Python uruchomi
# dokladnie te tresc, ktora tu czytamy.
wersja_z_pliku() {
  sed -n 's/^WERSJA[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$1" \
    | head -1 | tr -d '[:space:]'
}

# wymagaj_wersje <skrypt> <minimum>
# Zwraca 0, gdy skrypt ma w tresci WERSJA >= minimum.
wymagaj_wersje() {
  local skrypt="$1" min="$2" wer
  if [ ! -f "$skrypt" ]; then
    echo "ZATRZYMANE: nie ma pliku $skrypt" >&2
    return 2
  fi
  wer="$(wersja_z_pliku "$skrypt")"

  # NAJPIERW KSZTALT, POTEM WIELKOSC — w tej kolejnosci, nie odwrotnie.
  # Proba 16.10: `printf '%s\n' 1.0.0 2026-10-01 | sort -V -C` PRZECHODZI,
  # bo sort -V uznaje 2026 za wieksze od 1. Samo porownanie kolejnosci nie
  # odsiewa wiec starej kopii z data w WERSJA — objaw byl niemy.
  if ! printf '%s' "$wer" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    echo >&2
    if [ -n "$wer" ]; then
      echo "ZATRZYMANE: $(basename "$skrypt") ma w tresci WERSJA=\"$wer\"." >&2
      echo "To zapis SPRZED wersjonowania — czasowniki ida jak MAJOR.MINOR.FIX." >&2
    else
      echo "ZATRZYMANE: $(basename "$skrypt") nie ma w tresci linii WERSJA." >&2
      echo "To stara kopia, sprzed wprowadzenia numerow wersji." >&2
    fi
    echo "Podmien na wersje co najmniej $min z \$REPO/skrypty/ i powtorz." >&2
    return 2
  fi

  if ! printf '%s\n' "$min" "$wer" | sort -V -C 2>/dev/null; then
    echo >&2
    echo "ZATRZYMANE: $(basename "$skrypt") ma wersje $wer," >&2
    echo "a potrzebna jest co najmniej $min." >&2
    return 2
  fi

  echo "$(basename "$skrypt"): wersja $wer (minimum $min)"
  return 0
}

# zglos_wersje <skrypt> <minimum>
# RAPORTUJE wersję i zwraca 1, gdy jej nie ma albo jest za stara — ale NIE
# zatrzymuje wywołującego. Do użycia tam, gdzie stara kopia może najwyżej
# ZLE POLICZYC, a nie zepsuc dane.
#
# Rozroznienie, ktore trzeba zrobic swiadomie:
#   * czasownik, ktory ZAPISUJE (buduje wydanie, przenumerowuje, nadpisuje)
#     -> `wymagaj_wersje`, czyli ODMOWA. Stara kopia pisze zle dane.
#   * czasownik, ktory tylko CZYTA I MELDUJE (kontrole, przyrost)
#     -> `zglos_wersje`, czyli OSTRZEZENIE. Zablokowanie przebiegu nie
#        chroni tu niczego, a w `zwrot.sh` zatrzymaloby RATOWANIE DANYCH
#        z telefonu z powodu skryptu, ktory tylko wypisuje liczby.
#
# Ale wynik takiej kontroli NIE MOZE byc potem przedstawiony jako czysty:
# stara kontrola, ktora melduje „brak sierot", prowadzi do scalenia zepsutego
# zwrotu. Dlatego wywolujacy ma obowiazek obnizyc swoj werdykt, a nie tylko
# wypisac ostrzezenie. „Objaw niemy jest gorszy od bledu".
zglos_wersje() {
  local skrypt="$1" min="$2" wer nazwa
  nazwa="$(basename "$skrypt")"
  if [ ! -f "$skrypt" ]; then
    echo "   ! $nazwa — nie ma pliku" >&2
    return 1
  fi
  wer="$(wersja_z_pliku "$skrypt")"
  if ! printf '%s' "$wer" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    if [ -n "$wer" ]; then
      echo "   ! $nazwa — WERSJA=\"$wer\", zapis sprzed konwencji" >&2
    else
      echo "   ! $nazwa — bez numeru wersji (nie wiadomo, co sie uruchomilo)" >&2
    fi
    return 1
  fi
  if ! printf '%s\n' "$min" "$wer" | sort -V -C 2>/dev/null; then
    echo "   ! $nazwa $wer — starsza niz wymagane $min" >&2
    return 1
  fi
  echo "   $nazwa $wer"
  return 0
}

# ostrzez_o_kopiach <nazwa_pliku>
# Mowi, gdzie jeszcze leza kopie tego skryptu i czy maja INNA wersje.
# Stad: 16.10 przebieg poszedl na kopii z ~/Pobrane, a poprawka siedziala
# w $REPO/skrypty/. Liczby wyszly identyczne co do jednego z poprzednimi
# i tylko to zdradzilo, ze to stary kod.
ostrzez_o_kopiach() {
  local nazwa="$1" wzor k w ile=0
  wzor="$(basename "$nazwa")"
  for k in "$HOME/Pobrane/$wzor" "$HOME/WorkField/$wzor" "./$wzor"; do
    [ -f "$k" ] || continue
    [ "$(readlink -f "$k")" = "$(readlink -f "$nazwa")" ] && continue
    w="$(wersja_z_pliku "$k")"   # czytamy, nie uruchamiamy
    printf '   kopia poza repozytorium: %-44s wersja %s\n' "$k" "${w:-nieznana}"
    ile=$((ile + 1))
  done
  [ "$ile" -gt 0 ] && echo "   Uruchamiaj z \$REPO/skrypty/, nie z tych kopii."
  return 0
}
