#!/usr/bin/env python3
"""Rytuał zwrotu z terenu — wykonywalna wersja punktu 13
z `claude/OBIEG_zwroty_praktyka.md`.

Robi dokładnie to, co robi się dziś ręcznie, tylko bez pomijania kroków:
  1. domyka bazę na telefonie i SPRAWDZA, czy naprawdę się domknęła
  2. zakłada katalog datowany (nigdy nie nadpisuje)
  3. ciągnie pliki POJEDYNCZO (adb pull przerywa się na pierwszym błędzie)
  4. porównuje sumy md5 źródła i kopii          <- czego rytuał ręczny nie robił
  5. ciągnie DCIM
  6. odpala kontrole: przyrost, puste geometrie, załączniki

NIC NIE KASUJE ani na telefonie, ani na dysku. Nie nadpisuje istniejącego
katalogu zwrotu — przerywa.

Użycie (Linux, macOS, Windows — ten sam Python, który uruchamia QGIS, wystarczy):
  python3 zwrot.py -p zzw_pgrs_2602_inw_v9_0
  python3 zwrot.py -p zzw_pgrs_2602_inw_v9_0 -e pgrs_v9_0 -r ~/WorkField_zwroty/2026-08-21_pgrs_v8_0/dane.gpkg
  python3 zwrot.py -p PROJEKT --dcim-do ~/WorkField_zdjecia/pgrs   # DCIM narastająco, osobno od baz
  python3 zwrot.py -p PROJEKT --pomin dane_v3.gpkg                 # świadomie zostaw bazę na telefonie
  python3 zwrot.py -p PROJEKT --z-podkladami --z-kopiami           # weź też podkłady i .przed_*
  python3 zwrot.py --wersja

Wymaga: adb w PATH, telefon podpięty i autoryzowany (adb devices).
"""
# Przeniesienie `zwrot.sh` 1.2.1 (md5 5128b0432d29cf6d531038113a0b5e6f) na Pythona, 03.12.2026 — Piotr: „zbuduj
# takie skrypty, które będą chodzić, czyli może Pythona” (bash nie działa na Windows). Te same kroki, komunikaty,
# flagi i kody wyjścia; `zwrot.sh` od 1.3.0 tylko uruchamia ten plik. Różnice, świadome:
#   * pierwsza linia: „zwrot.py 1.3.0”;
#   * zwrot.sh 1.2.1 w kroku 7 próbował URUCHOMIĆ `foto_tagi.gpkg` (odwrócone apostrofy w echo) — tu tylko tekst;
#   * dowiązanie DCIM przy --dcim-do, gdy system go nie pozwala założyć (Windows bez uprawnień) — powiedziane,
#     a kontrola załączników i tak dostaje --dcim wprost (bez tego 19.10 „414 z 414 bez pliku”).
# Komentarze z historią decyzji — jak w zwrot.sh; przy zmianie zachowania dopisz datę.
import datetime
import os
import sqlite3
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import adb_tools as A          # noqa: E402

WERSJA = "1.3.0"

ROOT = "/storage/emulated/0/Android/data/%s/files/Imported Projects"

# Pliki nie-bazowe, brane zawsze, gdy są.
FIXED_FILES = ("projekt.qgs", "workfield_klawisze.json")
# projekt_attachments.zip celowo POMINIĘTY: prawa -rw------- należą do aplikacji, adb shell go nie przeczyta,
# a adb pull przerywa się na pierwszym błędzie i reszta katalogu wtedy nie dojeżdża (20.08: 20 MB zamiast 1 GB).

# Bazy ODTWARZALNE — podkłady, nie dane. Domyślnie pomijane (--z-podkladami).
BASEMAP_PREFIXES = ("wf_wskazniki", "gugik", "support", "orto")

# --- CZEGO NIE WOLNO WPISAĆ NA STAŁĄ LISTĘ ----------------------------------------------------------------------
# Do 1.0.0 skrypt ciągnął dokładnie: dane.gpkg, projekt.qgs, klawisze. 19.10 w `zzw_pgrs_2602_inw_v12_0` leżało
# OBOK `dane.gpkg`: „Foto Add.gpkg” (355 zdjęć z 2.10), foto_tagi.gpkg, dane_pgrs_v12_0_ZAL.gpkg (druga pełna
# baza). „Objaw niemy jest gorszy od błędu” — od 1.1.0 PYTAMY KATALOG, zamiast wiedzieć z góry, co w nim jest.

CHECKS = ("przyrost.py", "kontrola_zwrotu.py", "sprawdz_zalaczniki.py")


def usage(code=0):
    A.say(__doc__.strip("\n"))
    sys.exit(code)


def parse_args(argv):
    o = {"project": "", "label": "", "morning": "", "dcim_to": "", "no_dcim": False, "basemaps": False,
         "copies": False, "skip": [], "package": os.environ.get("WF_PAKIET") or "com.workfieldgis.app"}
    takes = {"-p": "project", "--projekt": "project", "-e": "label", "--etykieta": "label", "-r": "morning",
             "--rano": "morning", "--dcim-do": "dcim_to", "--pakiet": "package"}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in takes:
            o[takes[a]] = argv[i + 1] if i + 1 < len(argv) else ""
            i += 2
        elif a == "--pomin":
            o["skip"].append(argv[i + 1] if i + 1 < len(argv) else "")
            i += 2
        elif a == "--bez-dcim":
            o["no_dcim"], i = True, i + 1
        elif a == "--z-podkladami":
            o["basemaps"], i = True, i + 1
        elif a == "--z-kopiami":
            o["copies"], i = True, i + 1
        elif a == "--wersja":
            A.say(WERSJA)
            sys.exit(0)
        elif a in ("-h", "--help"):
            usage(0)
        else:
            A.err("nieznany argument: %s" % a)
            usage(2)
    return o


def find_versions():
    """wersje.py obok skryptu albo w $REPO/skrypty/ (jak wersje.sh w zwrot.sh 1.2.1)."""
    for d in (HERE, os.path.join(os.environ.get("REPO") or "/DATA/SOFT/GIS/QFIELD_Pro/QField", "skrypty")):
        if os.path.isfile(os.path.join(d, "wersje.py")):
            if d not in sys.path:
                sys.path.insert(0, d)
            import wersje
            return wersje
    return None


def file_count(folder):
    """`find KATALOG -type f | wc -l` — zwykłe pliki na wszystkich poziomach, bez dowiązań."""
    n = 0
    for root, _dirs, files in os.walk(folder):
        n += sum(1 for f in files if os.path.isfile(os.path.join(root, f))
                 and not os.path.islink(os.path.join(root, f)))
    return n


def not_a_geopackage(path):
    """Powód, dla którego plik .gpkg nie jest GeoPackage'em do kontroli ("" gdy jest). 19.10 `foto_tagi.gpkg`
    (32 KB) nie miał `gpkg_geometry_columns` i kontrola_zwrotu.py wysypała się tracebackiem. Oba rejestry."""
    try:
        from pathlib import Path
        c = sqlite3.connect(Path(path).resolve().as_uri() + "?mode=ro", uri=True)
    except Exception:                       # noqa: BLE001
        return "nie da sie otworzyc jako baza"
    try:
        for t in ("gpkg_contents", "gpkg_geometry_columns"):
            try:
                c.execute("SELECT 1 FROM %s LIMIT 1" % t)
            except Exception:               # noqa: BLE001
                return "brak " + t
        return ""
    finally:
        c.close()


def main(argv):
    A.utf8_output()
    o = parse_args(argv)
    A.say("zwrot.py %s" % WERSJA)          # wersja w PIERWSZEJ linii — stara kopia widoczna od razu

    # Kontrola wersji wołanych czasowników. Asymetria względem `zloz_wydanie_12.sh`, który bez wersje.sh ODMAWIA:
    # on BUDUJE WYDANIE. Zwrot CIĄGNIE DANE Z TELEFONU i jest ratunkiem — brak pliku pomocniczego nie ma prawa go
    # zatrzymać. Zamiast tego werdykt „kontrole niepewne”, żeby nikt nie wziął tego za czysty zwrot.
    uncertain = False
    versions = find_versions()
    if versions is None:
        A.say("   ~ nie ma wersje.py — wersji czasownikow kontrolnych nie sprawdze.")
        A.say("     Ciagniecie danych idzie dalej; werdykt bedzie „kontrole niepewne\".")
        uncertain = True
    if not o["project"]:
        A.err("brakuje -p NAZWA_PROJEKTU")
        usage(2)
    label = o["label"] or o["project"]

    adb = A.Adb()
    if not adb:
        A.err("nie ma adb w PATH")
        return 1

    k = "%s/%s" % (ROOT % o["package"], o["project"])
    returns_root = os.environ.get("WF_ZWROTY") or os.path.join(os.path.expanduser("~"), "WorkField_zwroty")
    d = os.path.join(returns_root, "%s_%s" % (datetime.date.today().isoformat(), label))

    A.say("telefon:  %s" % o["package"])
    A.say("projekt:  %s" % o["project"])
    A.say("zwrot do: %s" % d)
    A.say()

    # ------------------------------------------------------------------------------------------------ 0. telefon
    A.say("== 0. telefon ==")
    if adb.ready_count() == 0:
        A.err("!! żadne urządzenie nie jest w stanie 'device'.")
        A.err(adb.run(["devices"])[1].rstrip("\n") + "\n")
        A.err("   Sprawdź kabel, odblokuj ekran, potwierdź autoryzację USB.")
        return 1
    for line in adb.devices_lines():
        A.say(line)
    if not adb.ok("[ -d %s ]" % A.q(k)):
        A.err("!! na telefonie nie ma katalogu:")
        A.err("   %s" % k)
        A.err("   Dostępne projekty:")
        A.err(adb.shell("ls %s" % A.q(ROOT % o["package"] + "/"))[1].rstrip("\n"))
        return 1
    A.say()

    # -------------------------------------------------------------------------------- 1. co w tym katalogu leży
    # Pytamy katalog, zamiast wiedzieć z góry. Nazwy z odstępem („Foto Add.gpkg”) są normalne — czytamy liniami.
    A.say("== 1. spis baz w projekcie ==")
    bases, skipped_maps, skipped_hand = [], [], []
    for sc in adb.shell("ls -1 %s/*.gpkg 2>/dev/null" % A.q(k))[1].split("\n"):
        if not sc:
            continue
        n = sc.rsplit("/", 1)[-1]
        if n in o["skip"]:
            skipped_hand.append(n)
            continue
        if any(n.startswith(w) and n.endswith(".gpkg") for w in BASEMAP_PREFIXES) and not o["basemaps"]:
            skipped_maps.append(n)
            continue
        bases.append(n)
    if not bases:
        A.err("!! w projekcie nie ma ani jednej bazy .gpkg")
        return 1
    for n in bases:
        A.say("   + %s" % n)
    for n in skipped_maps:
        A.say("   - %s  (podkład, odtwarzalny — --z-podkladami, żeby wziąć)" % n)
    for n in skipped_hand:
        A.say("   - %s  (pominięty świadomie przez --pomin)" % n)

    # Kopie robocze aplikacji. Nie powinny jechać w teren (reguła „przed wyjazdem: brak .bak_*, .przed_*”), ale jak
    # już są, to mogą nieść stan sprzed zmiany — więc mówimy o nich zawsze, a bierzemy tylko na żądanie.
    copies = [sc.rsplit("/", 1)[-1] for sc in adb.shell("ls -1 %s/*.gpkg.przed_* %s/*.gpkg.bak_* 2>/dev/null" % (
        A.q(k), A.q(k)))[1].split("\n") if sc]
    if copies:
        A.say()
        A.say("   kopie robocze w katalogu terenowym: %d" % len(copies))
        for n in copies:
            A.say("      %s" % n)
        if o["copies"]:
            A.say("   biorę je (--z-kopiami).")
            bases += copies
        else:
            A.say("   NIE biorę ich. --z-kopiami, jeśli mają nieść stan sprzed zmiany.")
            A.say("   Reguła mówi, że w katalogu jadącym w teren nie powinno ich być.")
    A.say()

    # ----------------------------------------------------------------------------------------- 2. domknięcie baz
    # Dziennik sprawdzany PRZY KAŻDEJ BAZIE OSOBNO. 19.10: w `zzw_ptr_2603_inw_v10_0` wisiał `dane_v3.gpkg-wal`
    # przy czystym `dane.gpkg`. Baza, którą bierzemy, musi być domknięta; o pozostałych mówimy głośno.
    A.say("== 2. domknięcie baz (krok, którego pominięcie gubi dane) ==")
    _c, out, er = adb.run(["shell", "am", "force-stop", o["package"]])
    if out.strip():
        A.say(out.rstrip("\n"))
    if er.strip():
        A.err(er.rstrip("\n"))
    time.sleep(2)
    hanging = [l for l in adb.shell("ls -1 %s/*.gpkg-wal %s/*.gpkg-shm 2>/dev/null" % (A.q(k), A.q(k)))[1].split(
        "\n") if l]
    blocked = False
    for sc in hanging:
        n = sc.rsplit("/", 1)[-1]
        base = n[:-4] if n.endswith("-wal") else n
        base = base[:-4] if base.endswith("-shm") else base
        if base in bases:
            A.err("   !! %s — dziennik przy bazie, którą mamy wziąć" % n)
            blocked = True
        else:
            A.say("   ~  %s — dziennik przy bazie, której NIE bierzemy (%s)" % (n, base))
    if blocked:
        A.err("")
        A.err("   W -wal siedzą zapisy, których nie ma jeszcze w .gpkg.")
        A.err("   Skopiowanie samego .gpkg ZGUBI CZĘŚĆ PRACY.")
        A.err("   Otwórz aplikację, zamknij projekt po ludzku, zamknij aplikację")
        A.err("   i uruchom zwrot jeszcze raz. NIE kopiuj teraz.")
        A.err("")
        A.err("   Jeżeli ta baza to pozostałość i świadomie ją zostawiasz:")
        A.err("      --pomin <nazwa.gpkg>")
        return 1
    A.say("   bazy do wzięcia są domknięte.")
    A.say()

    # ------------------------------------------------------------------------------------- 3. katalog datowany
    A.say("== 3. katalog datowany ==")
    if os.path.lexists(d):
        A.err("!! %s już istnieje. Nie nadpisuję." % d)
        A.err("   Dodaj etykietę (-e), np. -e %s_popoludnie" % label)
        return 1
    try:
        os.makedirs(d)
    except OSError as e:
        A.err("mkdir: %s" % e)
        return 1
    A.say("   %s" % d)
    A.say()

    # ------------------------------------------------------------------------ 4+5. pliki pojedynczo, z sumami
    A.say("== 4. pliki pojedynczo + 5. sumy kontrolne ==")
    A.say("   (rozmiar NIE rozstrzyga: 21.08 dwa dane.gpkg miały identyczne")
    A.say("    2 609 152 B i różną treść — 278 kontra 280 płatów)")
    errors = 0
    unreadable, taken = [], []
    for i, f in enumerate(list(bases) + list(FIXED_FILES)):
        is_base = i < len(bases)
        remote = "%s/%s" % (k, f)
        if not adb.ok("[ -f %s ]" % A.q(remote)):
            A.say("   - %s: nie ma na telefonie (pomijam)" % f)
            continue
        # Czytelność SPRAWDZANA PRZED ciągnięciem (plik -rw------- należy do aplikacji; 19.10 cały `Pgrs2026-10-02`)
        if not adb.ok("[ -r %s ]" % A.q(remote)):
            listing = adb.shell("ls -la %s" % A.q(remote))[1]
            A.err("\n".join("        " + l for l in listing.split("\n") if l))
            unreadable.append(f)
            if is_base:
                A.err("   ! %s  NIECZYTELNY dla adb — to BAZA, czyli dane" % f)
                errors += 1
            else:
                # projekt.qgs ma tryb 600 z natury Androida i jest odtwarzalny z biura — bez alarmu przy KAŻDYM zwrocie.
                A.say("   ~ %s  nieczytelny dla adb (tryb 600 — tak jest zawsze)" % f)
            continue
        code, _o, _e = adb.run(["pull", remote, d])
        if code == 0:
            r = adb.shell("md5sum %s 2>/dev/null" % A.q(remote))[1].split()
            phone = r[0] if r else ""
            try:
                local = A.md5_file(os.path.join(d, f))
            except OSError:
                local = ""
            if not phone:
                A.say("   + %s  (md5 telefonu niedostępny — nie sprawdzone)" % f)
                taken.append(f)
            elif phone == local:
                A.say("   + %s  md5 zgodne  %s…" % (f, local[:12]))
                taken.append(f)
            else:
                A.err("   ! %s  MD5 SIĘ NIE ZGADZA" % f)
                A.err("       telefon: %s" % phone)
                A.err("       kopia:   %s" % local)
                errors += 1
        else:
            A.err("   ! %s  nie udało się pobrać" % f)
            errors += 1
    if unreadable:
        A.say()
        A.say("   %d plików adb NIE WYJMIE. To nie usterka kabla —" % len(unreadable))
        A.say("   prawa -rw------- należą do aplikacji. Jedyna droga:")
        A.say("   na telefonie: zamknij projekt, Wymiana lokalna -> \"wyślij jako")
        A.say("   spakowaną paczkę\", potem w biurze:")
        A.say("      python3 \"%s\" paczka.zip -e %s" % (os.path.join(HERE, "przyjmij.py"), label))
    A.say()

    # ---------------------------------------------------------------------------------------------- 6. DCIM
    spis = os.path.join(d, "DCIM_spis_telefonu.txt")

    def write_spis():
        # Spis ZAWSZE: bez niego nie ma z czym porównać tego, co dojechało. Plik powstaje, nawet gdy ls zawiedzie.
        _c, out, er = adb.shell("ls -laR %s" % A.q(k + "/DCIM"))
        with open(spis, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(out)
        if er.strip():
            A.err(er.rstrip("\n"))

    def phone_files():
        with open(spis, encoding="utf-8", errors="replace") as fh:
            return sum(1 for l in fh if l.startswith("-"))

    target = ""
    if o["no_dcim"]:
        A.say("== 6. DCIM pominięte (--bez-dcim) ==")
        write_spis()
        if os.path.getsize(spis) > 0:
            A.say("   spis nazw z telefonu -> %s" % spis)
            A.say("   (plików na telefonie, ze wszystkich poziomów: %d)" % phone_files())
    elif o["dcim_to"]:
        A.say("== 6. DCIM narastająco (osobno od baz) ==")
        A.say("   Zdjęcia są append-only — dzienna 'wersja' DCIM nie niesie")
        A.say("   informacji, a kosztuje kilka GB za każdym razem.")
        dcim_to = os.path.expanduser(o["dcim_to"])
        os.makedirs(dcim_to, exist_ok=True)
        _c, out, er = adb.run(["pull", k + "/DCIM", dcim_to])
        line = A.last_line(out + er)
        if line:
            A.say(line)
        target = os.path.join(dcim_to, "DCIM")
        if not os.path.isdir(target):
            target = dcim_to
        write_spis()
        A.say("   spis nazw z telefonu -> %s" % spis)
        # Dowiązanie DCIM do katalogu zwrotu. BEZ TEGO kontrola D kłamie (19.10, PGRS: 414 z 414 „BEZ PLIKU NA
        # DYSKU” — ścieżki względne liczą się od katalogu BAZY, a DCIM poszedł do katalogu narastającego).
        link = os.path.join(d, "DCIM")
        if os.path.isdir(target) and not os.path.lexists(link):
            try:
                os.symlink(target, link, target_is_directory=True)
                A.say("   dowiazanie: %s -> %s" % (link, target))
            except (OSError, NotImplementedError) as e:
                A.err("   ~ dowiazanie %s nie powstalo (%s) — kontrola zalacznikow dostaje --dcim %s" % (link, e, target))
    else:
        A.say("== 6. DCIM do katalogu zwrotu ==")
        A.say("   (adb pull KATALOG CEL/ tworzy podkatalog o nazwie źródła)")
        _c, out, er = adb.run(["pull", k + "/DCIM", d])
        line = A.last_line(out + er)
        if line:
            A.say(line)
        target = os.path.join(d, "DCIM")
        write_spis()
    # Spis z telefonu kontra to, co dojechało — `adb pull` katalogu przerywa się na pierwszym nieczytelnym pliku.
    # Linie na „-” w `ls -laR` to WSZYSTKIE pliki (do 1.2.0 `ls -la` — 19.10 „52 kontra 473”).
    if target and os.path.isdir(target) and os.path.isfile(spis) and os.path.getsize(spis) > 0:
        on_phone, on_disk = phone_files(), file_count(target)
        A.say("   zdjęć na telefonie: %d, w katalogu docelowym: %d" % (on_phone, on_disk))
        if on_phone > 0 and on_disk < on_phone:
            A.err("   !! DOJECHAŁO MNIEJ, NIŻ JEST NA TELEFONIE.")
            A.err("      adb pull przerywa się na pierwszym nieczytelnym pliku.")
            errors += 1
    A.say()

    # ------------------------------------------------------------------------------------------- 7. kontrole
    A.say("== 7. kontrole ==")
    if versions is not None:
        A.say("   czym sprawdzam:")
        for c in CHECKS:
            if versions.report_version(os.path.join(HERE, c), "1.0.0") != 0:
                uncertain = True
        if uncertain:
            A.say("   Kontrole pojada, ale ich wynik NIE jest swiadectwem czystosci:")
            A.say("   stara kontrola, ktora melduje „brak sierot\", prowadzi do scalenia")
            A.say("   zepsutego zwrotu. Dopisz WERSJA albo podmien plik z $REPO/skrypty/,")
            A.say("   potem powtorz same kontrole")
            A.say("   (dane z telefonu sa juz na dysku, nie trzeba ich ciagnac drugi raz).")
        A.say()
    base = os.path.join(d, "dane.gpkg")
    morning = os.path.expanduser(o["morning"]) if o["morning"] else ""
    if morning and os.path.isfile(morning) and os.path.isfile(base):
        A.say()
        A.say("--- przyrost wobec %s ---" % morning)
        A.run_child(A.python_cmd(os.path.join(HERE, "przyrost.py"), morning, base))
    elif os.path.isfile(base):
        A.say("   (przyrost pominięty — podaj -r ŚCIEŻKA/dane.gpkg z poprzedniego stanu)")

    # Kontrola na KAŻDEJ wziętej bazie, nie tylko na dane.gpkg.
    for f in taken:
        if not (f.endswith(".gpkg") or ".gpkg.przed_" in f or ".gpkg.bak_" in f):
            continue
        A.say()
        why = not_a_geopackage(os.path.join(d, f))
        if why:
            A.say("   ~ %s — kontrole pomijam (%s)." % (f, why))
            A.say("     Plik jest w zwrocie i nietkniety. Jesli mial niesc tresc, to")
            A.say("     jego pustka albo brak rejestru warstw JEST znaleziskiem —")
            A.say("     `foto_tagi.gpkg` mial w v7.1 542 tagi gatunkowe, a dzis 0.")
            continue
        A.say("--- %s: puste geometrie i dziury w fid ---" % f)
        if A.run_child(A.python_cmd(os.path.join(HERE, "kontrola_zwrotu.py"), os.path.join(d, f))) != 0:
            errors += 1
        A.say("--- %s: załączniki ---" % f)
        extra = ["--dcim", target] if target and os.path.isdir(target) else []
        if A.run_child(A.python_cmd(os.path.join(HERE, "sprawdz_zalaczniki.py"), os.path.join(d, f), *extra)) != 0:
            errors += 1

    A.say()
    A.say("============================================================")
    A.say("zwrot: %s" % d)
    A.say("wzięte bazy: %d — %s" % (len(taken), " ".join(taken) or "brak"))
    # `sprawdz_zalaczniki.py` zgaduje rodzica po sufiksie nazwy i dla dwóch tabel zgadnąć nie umie. My te powiązania
    # ZMIERZYLIŚMY, więc podajemy gotową komendę, zamiast zostawiać „A. sierot: NIE SPRAWDZONE”.
    if os.path.isfile(base):
        A.say()
        A.say("Sieroty w ZAL_GATUNKI i ZAL_ZDJECIA_FITO zostaly NIESPRAWDZONE —")
        A.say("skrypt nie zgadnie ich rodzica. Zmierzone powiazania:")
        A.say("   ZAL_ZDJECIA_FITO.ID_RODZICA -> FITO_ZDJECIA.fid")
        A.say("   ZAL_GATUNKI.ID_RODZICA      -> FITO_SPIS_GATUNKOWY.fid")
        A.say("   python3 \"%s\" \"%s\" \\" % (os.path.join(HERE, "sprawdz_zalaczniki.py"), base))
        A.say("     --dcim \"%s\" \\" % (target or os.path.join(d, "DCIM")))
        A.say("     --rodzic ZAL_ZDJECIA_FITO=FITO_ZDJECIA \\")
        A.say("     --rodzic ZAL_GATUNKI=FITO_SPIS_GATUNKOWY")
    if errors > 0:
        A.say("Kontrole zgłosiły uwagi. Obejrzyj je PRZED scaleniem.")
        A.say("Oryginał na telefonie jest nietknięty — nic nie jest stracone.")
        return 1
    if uncertain:
        A.say("Transport bez uwag — pliki dojechaly i sumy sie zgadzaja.")
        A.say("ALE kontrole szly narzedziami o nieznanej wersji, wiec TO NIE JEST")
        A.say("swiadectwo czystosci zwrotu. Nie scalaj na tej podstawie.")
        return 1
    A.say("Bez uwag. Zwrot jest kompletny i sprawdzony.")
    A.say()
    A.say("Pamiętaj: zwrot to nie scalenie. Master zmienia się wyłącznie")
    A.say("przez Przyjmij zwrot, i scala się RAZ — z ostatniego zwrotu.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
