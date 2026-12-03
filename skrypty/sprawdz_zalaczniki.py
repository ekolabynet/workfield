#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Kontrola załączników po zwrocie — punkt 11 z `claude/OBIEG_zwroty_praktyka.md`.

Zdjęcie może istnieć na trzy sposoby i KAŻDY trzeba sprawdzić osobno:
  1. plik w DCIM,
  2. ścieżka w polu tekstowym (FOTO) — zapas awaryjny,
  3. wiersz w tabeli ZAL_ — właściwy model N:1.

Skrypt sprawdza pięć rzeczy:
  A. sieroty — wiersz ZAL_ wskazuje nieistniejącego rodzica
  B. wiersze bez rodzica — ID_RODZICA jest NULL
  C. ten sam plik u dwóch rodziców
  D. ścieżki bez pliku na dysku          <- ta łapie stratę, ZANIM plik zniknie
  E. pliki bez wiersza (wymaga --dcim)   <- 20.08: z 268 zdjęć tylko 21 miało rekord
  F. tożsamość (24.10.2026, tozsamosc.py): puste i powtórzone uuid, a w tabelach
     zdjęć zgodność dwóch kluczy — ID_RODZICA (fid) i PARENT_UUID muszą
     wskazywać ten sam obiekt; rozjazd = przenumerowanie albo ręczna zmiana

NIC NIE KASUJE i nic nie zapisuje. Wypisuje raport, a przy sierotach — gotowe
polecenie do obejrzenia.

    python3 sprawdz_zalaczniki.py ZWROT/dane.gpkg
    python3 sprawdz_zalaczniki.py ZWROT/dane.gpkg --dcim ZWROT/DCIM
    python3 sprawdz_zalaczniki.py dane.gpkg --rodzic ZAL_PLATY=FITO_PLATY

Kod wyjścia: 0 gdy czysto, 1 gdy cokolwiek znaleziono, 2 przy błędzie użycia.

Schemat ZAL_ jest wiążący (claude/WERSJONOWANIE_zasady.md): ID_RODZICA INTEGER,
reszta TEXT, nigdzie NOT NULL; klucz relacji ID_RODZICA -> fid, kompozycja.
Zmiana tego = MAJOR. Kolumnę ze ścieżką skrypt wykrywa sam, bo bywa różnie
nazywana — można ją narzucić przez --kolumna-pliku.

1.1.0 (03.12.2026, pierwszy zwrot przez zwrot.py):
  - pusta tabela ZAL_ = „pusta — nic do sprawdzenia” (było: sześć razy
    „ścieżka: NIE ROZPOZNANA / C/D: NIE SPRAWDZONE”);
  - gdy ścieżki nie da się zgadnąć z wartości — kolumna SCIEZKA, bo tak ją
    zakłada aplikacja (src/core/moduly/zalaczniki.cpp, POLE_SCIEZKA);
  - rodzice ZAL_ZDJECIA_FITO i ZAL_GATUNKI ZMIERZENI, nie zgadywani
    (do 1.0.0 zwrot dopisywał osobną komendę z --rodzic);
  - zdjęcia robocze wtyczek rozpoznających (plantnet_…, grzyb_…) bez wiersza
    ZAL_ są wymienione osobno i nie liczą się do E. Przedrostki ZMIERZONE
    03.12.2026 w DCIM wszystkich zwrotów: plantnet 2471 plików,
    grzyb_20261007_201136.JPG (bez wpisu w FOTO_TAGI). Zdjęcie robocze Z wierszem
    ZAL_ jest zwykłym załącznikiem.
"""
WERSJA = "1.1.0"          # 03.12.2026: puste tabele, SCIEZKA, zmierzeni rodzice, zdjęcia robocze rozpoznawania

import argparse
import os
import re
import sqlite3
import sys
from collections import defaultdict

KOL_RODZICA = "ID_RODZICA"
APP_PATH_COLUMN = "SCIEZKA"         # zalaczniki.cpp: POLE_SCIEZKA
# Measured, not guessed (zwrot.sh 1.2.1 printed them as a ready --rodzic command): the suffix rule
# cannot find these two parents.
MEASURED_PARENTS = {"ZAL_ZDJECIA_FITO": "FITO_ZDJECIA", "ZAL_GATUNKI": "FITO_SPIS_GATUNKOWY"}
# Working photos of identification plugins: <prefix>_<yyyyMMdd>_<hhmmss>…  Only measured prefixes —
# a guessed one could hide a real field photo.
WORKING_PHOTO = re.compile(r"^(plantnet|grzyb)_\d{8}_\d{6}", re.IGNORECASE)
ROZSZERZENIA = {".jpg", ".jpeg", ".png", ".heic", ".webp",
                ".mp3", ".m4a", ".ogg", ".wav", ".3gp", ".mp4", ".txt"}


def polacz_tylko_odczyt(sciezka):
    return sqlite3.connect("file:%s?mode=ro" % sciezka, uri=True)


def tabele_zal(con):
    return [t for (t,) in con.execute(
        "SELECT name FROM sqlite_master WHERE type='table' "
        "AND name LIKE 'ZAL\\_%' ESCAPE '\\' ORDER BY name")]


def kolumny(con, tabela):
    return [(n, (t or "").upper()) for _, n, t, _, _, _
            in con.execute('PRAGMA table_info("%s")' % tabela)]


def kolumna_klucza(con, tabela):
    for _, nazwa, _, _, _, pk in con.execute('PRAGMA table_info("%s")' % tabela):
        if pk:
            return nazwa
    return "rowid"


def wszystkie_tabele(con):
    return [t for (t,) in con.execute(
        "SELECT name FROM sqlite_master WHERE type='table' "
        "AND name NOT LIKE 'gpkg_%' AND name NOT LIKE 'rtree_%' "
        "AND name NOT LIKE 'sqlite_%'")]


def jak_w_tabeli_zal(nazwa):
    """Nazwa warstwy tak, jak trafia do nazwy tabeli zdjęć: „Skrzynki
    elektrozawory ” (ze spacją na końcu) -> SKRZYNKI_ELEKTROZAWORY,
    „Rurociągi” -> RUROCIAGI. 24.10.2026: bez tego rodzic nie był rozpoznany."""
    import re
    import unicodedata
    s = unicodedata.normalize("NFKD", str(nazwa).replace("ł", "l").replace("Ł", "L"))
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"[^A-Za-z0-9]+", "_", s).strip("_").upper()


def zgadnij_rodzica(tabela_zal, kandydaci):
    """ZAL_PLATY -> FITO_PLATY. Dopasowanie po sufiksie, nigdy po cichu:
    wynik jest zawsze wypisywany, żeby dało się go zakwestionować."""
    trzon = tabela_zal[4:]
    if not trzon:
        return None
    dokladne = [t for t in kandydaci if t.upper() == trzon.upper()]
    if dokladne:
        return dokladne[0]
    # nazwa warstwy ze spacjami albo polskimi literami
    znormalizowane = [t for t in kandydaci
                      if not t.upper().startswith("ZAL_") and jak_w_tabeli_zal(t) == jak_w_tabeli_zal(trzon)]
    if znormalizowane:
        return znormalizowane[0]
    z_kreska = [t for t in kandydaci
                if t.upper().endswith("_" + trzon.upper()) and not t.startswith("ZAL_")]
    if len(z_kreska) == 1:
        return z_kreska[0]
    if len(z_kreska) > 1:
        return sorted(z_kreska, key=len)[0]
    luzne = [t for t in kandydaci
             if t.upper().endswith(trzon.upper()) and not t.startswith("ZAL_")]
    return sorted(luzne, key=len)[0] if luzne else None


def zgadnij_kolumne_pliku(con, tabela):
    """Kolumna tekstowa, której wartości wyglądają jak ścieżki plików."""
    najlepsza, najlepszy_wynik = None, 0
    for nazwa, typ in kolumny(con, tabela):
        if nazwa == KOL_RODZICA or typ in ("BLOB", "INTEGER", "REAL"):
            continue
        try:
            wartosci = [w for (w,) in con.execute(
                'SELECT "%s" FROM "%s" WHERE "%s" IS NOT NULL AND "%s" <> "" LIMIT 200'
                % (nazwa, tabela, nazwa, nazwa))]
        except sqlite3.Error:
            continue
        if not wartosci:
            continue
        trafienia = sum(
            1 for w in wartosci
            if isinstance(w, str)
            and os.path.splitext(w)[1].lower() in ROZSZERZENIA)
        wynik = trafienia / float(len(wartosci))
        if wynik > najlepszy_wynik:
            najlepsza, najlepszy_wynik = nazwa, wynik
    return najlepsza if najlepszy_wynik >= 0.5 else None


def znormalizuj(s):
    return os.path.normpath(str(s).strip().replace("\\", "/")).lower()


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("gpkg")
    ap.add_argument("--dcim", help="katalog ze zdjęciami (włącza kontrolę E)")
    ap.add_argument("--rodzic", action="append", default=[],
                    metavar="ZAL_X=TABELA", help="narzuć tabelę rodzica")
    ap.add_argument("--kolumna-pliku", dest="kolumna_pliku",
                    help="narzuć nazwę kolumny ze ścieżką")
    ap.add_argument("--limit", type=int, default=20,
                    help="ile pozycji wypisywać na kategorię (domyślnie 20)")
    a = ap.parse_args()

    if not os.path.exists(a.gpkg):
        print("nie ma pliku: %s" % a.gpkg, file=sys.stderr)
        return 2

    narzucone = {}
    for para in a.rodzic:
        if "=" not in para:
            print("--rodzic wymaga postaci ZAL_X=TABELA", file=sys.stderr)
            return 2
        k, v = para.split("=", 1)
        narzucone[k.strip()] = v.strip()

    korzen = os.path.dirname(os.path.abspath(a.gpkg))
    con = polacz_tylko_odczyt(a.gpkg)
    kandydaci = wszystkie_tabele(con)
    zal = tabele_zal(con)

    print("plik:  %s" % a.gpkg)
    print("korzeń ścieżek względnych: %s" % korzen)
    print()

    if not zal:
        print("Nie ma ani jednej tabeli ZAL_*.")
        print("Jeśli w projekcie są zdjęcia, to znaczy, że siedzą wyłącznie")
        print("w polach tekstowych — model N:1 nie działa tą drogą.")
        return 1

    znalezione = 0
    zajete_pliki = set()

    for tabela in zal:
        klucz = kolumna_klucza(con, tabela)
        nazwy_kolumn = [n for n, _ in kolumny(con, tabela)]
        ile = con.execute('SELECT count(*) FROM "%s"' % tabela).fetchone()[0]
        print("=" * 62)
        print("%s  (wierszy: %d)" % (tabela, ile))
        if ile == 0:
            if KOL_RODZICA not in nazwy_kolumn:
                print("  ! Brak kolumny %s — to nie jest tabela załączników"
                      " zgodna ze standardem." % KOL_RODZICA)
                znalezione += 1
            else:
                print("  pusta — nic do sprawdzenia")
            print()
            continue
        measured = MEASURED_PARENTS.get(tabela)
        if narzucone.get(tabela):
            rodzic, skad = narzucone[tabela], ""
        elif measured and measured in kandydaci:
            rodzic, skad = measured, "  (zmierzony)"
        else:
            rodzic, skad = zgadnij_rodzica(tabela, kandydaci), "  (zgadnięty)"
        kol_plik, skad_pliku = a.kolumna_pliku, ""
        if not kol_plik:
            kol_plik = zgadnij_kolumne_pliku(con, tabela)
        if not kol_plik and APP_PATH_COLUMN in nazwy_kolumn:
            kol_plik, skad_pliku = APP_PATH_COLUMN, "  (kolumna aplikacji — wartości nie wyglądają na pliki)"
        print("  rodzic:  %s%s" % (rodzic or "NIE ROZPOZNANY", skad if rodzic else ""))
        print("  ścieżka: %s%s" % (kol_plik or "NIE ROZPOZNANA", skad_pliku))
        if not rodzic:
            print("  ! Podaj rodzica ręcznie: --rodzic %s=NAZWA_TABELI" % tabela)
        if not kol_plik:
            print("  ! Podaj kolumnę ręcznie: --kolumna-pliku NAZWA")
        print()

        if KOL_RODZICA not in nazwy_kolumn:
            print("  ! Brak kolumny %s — to nie jest tabela załączników"
                  " zgodna ze standardem." % KOL_RODZICA)
            znalezione += 1
            print()
            continue

        # B. wiersze bez rodzica
        bez = [r for (r,) in con.execute(
            'SELECT "%s" FROM "%s" WHERE "%s" IS NULL' % (klucz, tabela, KOL_RODZICA))]
        if bez:
            znalezione += len(bez)
            print("  B. WIERSZE BEZ RODZICA: %d  -> %s"
                  % (len(bez), ", ".join(str(x) for x in bez[:a.limit])))
        else:
            print("  B. wierszy bez rodzica: 0")

        # A. sieroty
        if rodzic:
            klucz_rodzica = kolumna_klucza(con, rodzic)
            istniejace = {r for (r,) in con.execute(
                'SELECT "%s" FROM "%s"' % (klucz_rodzica, rodzic))}
            sieroty = [(r, p) for r, p in con.execute(
                'SELECT "%s", "%s" FROM "%s" WHERE "%s" IS NOT NULL'
                % (klucz, KOL_RODZICA, tabela, KOL_RODZICA))
                if p not in istniejace]
            if sieroty:
                znalezione += len(sieroty)
                print("  A. SIEROTY (rodzic nie istnieje): %d" % len(sieroty))
                for r, p in sieroty[:a.limit]:
                    print("       %s=%s  ->  %s=%s (nie ma)"
                          % (klucz, r, KOL_RODZICA, p))
                if len(sieroty) > a.limit:
                    print("       ... (razem %d)" % len(sieroty))
                print("     Do obejrzenia — filtr warstwy %s:" % tabela)
                print('       "%s" IN (%s)'
                      % (klucz, ", ".join(str(r) for r, _ in sieroty[:200])))
            else:
                print("  A. sierot: 0")
        else:
            print("  A. sierot: NIE SPRAWDZONE (nieznany rodzic)")

        if kol_plik:
            wiersze = list(con.execute(
                'SELECT "%s", "%s", "%s" FROM "%s" WHERE "%s" IS NOT NULL AND "%s" <> ""'
                % (klucz, KOL_RODZICA, kol_plik, tabela, kol_plik, kol_plik)))

            # C. ten sam plik u dwóch rodziców
            wg_pliku = defaultdict(set)
            for _, p, sciezka in wiersze:
                wg_pliku[znormalizuj(sciezka)].add(p)
            wspoldzielone = {s: r for s, r in wg_pliku.items() if len(r) > 1}
            if wspoldzielone:
                znalezione += len(wspoldzielone)
                print("  C. TEN SAM PLIK U WIELU RODZICÓW: %d" % len(wspoldzielone))
                for s, r in list(wspoldzielone.items())[:a.limit]:
                    print("       %s  -> rodzice %s"
                          % (s, ", ".join(str(x) for x in sorted(r))))
            else:
                print("  C. plików u wielu rodziców: 0")

            # D. ścieżki bez pliku na dysku
            brakujace = []
            for r, _, sciezka in wiersze:
                s = str(sciezka).strip()
                pelna = s if os.path.isabs(s) else os.path.join(korzen, s)
                if os.path.exists(pelna):
                    zajete_pliki.add(znormalizuj(os.path.abspath(pelna)))
                else:
                    brakujace.append((r, s))
            if brakujace:
                znalezione += len(brakujace)
                print("  D. ŚCIEŻKI BEZ PLIKU NA DYSKU: %d  (z %d)"
                      % (len(brakujace), len(wiersze)))
                for r, s in brakujace[:a.limit]:
                    print("       %s=%s  %s" % (klucz, r, s))
                if len(brakujace) > a.limit:
                    print("       ... (razem %d)" % len(brakujace))
                print("     To jest ta kontrola, której nikt nie robi.")
                print("     Szukaj plików TERAZ — 20.08 po tygodniu 72 z 387 nie")
                print("     znalazły się nigdzie na dysku, mimo 825 tys. przeszukanych.")
            else:
                print("  D. ścieżek bez pliku: 0")
        else:
            print("  C/D: NIE SPRAWDZONE (nieznana kolumna ze ścieżką)")
        print()

    # E. pliki bez wiersza
    if a.dcim:
        print("=" * 62)
        if not os.path.isdir(a.dcim):
            print("E. nie ma katalogu %s" % a.dcim)
        else:
            wszystkie, osierocone, robocze = 0, [], []
            for katalog, _, pliki in os.walk(a.dcim):
                for p in pliki:
                    if os.path.splitext(p)[1].lower() not in ROZSZERZENIA:
                        continue
                    wszystkie += 1
                    pelna = znormalizuj(os.path.abspath(os.path.join(katalog, p)))
                    if pelna in zajete_pliki:
                        continue
                    if WORKING_PHOTO.match(p):
                        robocze.append(os.path.join(katalog, p))
                    else:
                        osierocone.append(os.path.join(katalog, p))
            print("E. pliki w DCIM: %d, bez wiersza w ZAL_: %d"
                  % (wszystkie, len(osierocone)))
            if robocze:
                print("   zdjęcia robocze rozpoznawania (plantnet, grzyb) bez wiersza: %d"
                      " — nie liczą się do E" % len(robocze))
                for s in robocze[:a.limit]:
                    print("     %s" % os.path.relpath(s, a.dcim))
                if len(robocze) > a.limit:
                    print("     ... (razem %d)" % len(robocze))
            if osierocone:
                znalezione += len(osierocone)
                for s in osierocone[:a.limit]:
                    print("     %s" % os.path.relpath(s, a.dcim))
                if len(osierocone) > a.limit:
                    print("     ... (razem %d)" % len(osierocone))
                udzial = 100.0 * len(osierocone) / max(wszystkie, 1)
                print("   %.0f %% zdjęć istnieje WYŁĄCZNIE jako pliki." % udzial)
                print("   Mogą siedzieć w polu tekstowym FOTO (zapas awaryjny)")
                print("   albo nigdzie. Sprawdź, zanim projekt pojedzie dalej.")
        print()

    con.close()

    # F. [WF-IDENTITY-SCRIPTS] tożsamość: uuid i dwa klucze tabel zdjęć
    print("=" * 62)
    try:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import tozsamosc
        raport, problemy = tozsamosc.sprawdz(a.gpkg, a.limit)
        print("F. tożsamość (uuid, PARENT_UUID ↔ ID_RODZICA):")
        for linia in raport:
            print("   " + linia)
        znalezione += problemy
    except ImportError:
        print("F. NIE SPRAWDZONE: brak tozsamosc.py obok skryptu")
    print()

    print("=" * 62)
    if znalezione:
        print("Znalezionych nieprawidłowości: %d." % znalezione)
        print("Skrypt niczego nie zmienił. NIE SCALAJ tego zwrotu przed obejrzeniem.")
        return 1
    print("Czysto: sierot nie ma, wszystkie ścieżki mają pliki.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
