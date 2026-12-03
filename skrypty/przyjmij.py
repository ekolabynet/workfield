#!/usr/bin/env python3
"""Przyjmij zwrot z PACZKI — bez adb, bez telefonu, bez znaczenia jakim kanałem
paczka przyjechała.

Bierze to, co zostawiła aplikacja („Wymiana lokalna" → „wyślij jako spakowaną
paczkę"), i robi z tym wszystko, co robi `zwrot.py`, minus transport:

  1. sprawdza, CZY PACZKA JEST ZAPIECZĘTOWANA (patrz niżej — to jest sedno)
  2. weryfikuje md5, jeśli paczka je niesie
  3. rozpakowuje do katalogu datowanego (nigdy nie nadpisuje)
  4. odpala kontrole: przyrost, puste geometrie, załączniki

Kanał jest obojętny: kabel USB (telefon jako dysk MTP), karta w czytniku,
NextCloud, katalog wymiany — po zapieczętowaniu paczka to plik martwy,
a nie żywa baza.

Użycie (Linux, macOS, Windows):
  python3 przyjmij.py paczka.zip
  python3 przyjmij.py paczka.zip -e pgrs_v9_0 -r ~/WorkField_zwroty/2026-08-21_pgrs_v8_0/dane.gpkg
  python3 przyjmij.py KATALOG_JUZ_ROZPAKOWANY/

------------------------------------------------------------------------
O CO CHODZI Z `-wal`

Niebezpieczna jest paczka, w której jest sam `.gpkg`, a dziennik `-wal`
został na telefonie: zapisy z dziennika przepadają, a plik po drugiej
stronie OTWIERA SIĘ I KŁAMIE — awaria bez objawu.

Paczka z `.gpkg` RAZEM z `-wal` i `-shm` jest bezpieczniejsza, nie gorsza:
dziennik pojechał z bazą i SQLite odtworzy go przy otwarciu. Skrypt mówi,
z którym przypadkiem masz do czynienia, i nie zgaduje.

Najlepszy przypadek: sam `.gpkg`, bo baza była domknięta przed pakowaniem.
Żeby go dostać, ZAMKNIJ PROJEKT W APLIKACJI (wróć do listy projektów)
przed „wyślij jako spakowaną paczkę". To jest czyste zamknięcie przez samą
aplikację — nie to samo co zabicie procesu przez `am force-stop`.
------------------------------------------------------------------------
"""
# Przeniesienie `przyjmij.sh` (bez numeru wersji; md5 0ce3b11c34bf9897021ce4691a729bd2) na Pythona, 03.12.2026 —
# działa także na Windows (bez unzip, md5sum, find, cp). Te same kroki, komunikaty i kody; `przyjmij.sh` od teraz tylko
# uruchamia ten plik. Różnica: gdy w paczce jest kilka dane.gpkg / DCIM na trzech poziomach, bierzemy pierwszy
# w porządku alfabetycznym (find brał pierwszy w kolejności katalogu — nieokreślonej).
import datetime
import os
import re
import shutil
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import adb_tools as A          # noqa: E402

WERSJA = "1.0.0"


def usage(code):
    A.say(__doc__.strip("\n"))
    sys.exit(code)


def safe_label(text):
    """`tr -c 'A-Za-z0-9_.-' '_' | sed 's/_\\{2,\\}/_/g; s/^_//; s/_$//'`."""
    t = re.sub(r"[^A-Za-z0-9_.-]", "_", text.encode("utf-8").decode("latin-1"))
    return re.sub(r"_{2,}", "_", t).strip("_") if t else t


def walk_limited(top, depth=3):
    """(ścieżka, czy_katalog) do `depth` poziomów pod `top` (find -maxdepth 3), w porządku alfabetycznym."""
    out = []

    def go(folder, level):
        try:
            names = sorted(os.listdir(folder))
        except OSError:
            return
        for n in names:
            p = os.path.join(folder, n)
            is_dir = os.path.isdir(p) and not os.path.islink(p)
            out.append((p, is_dir))
            if is_dir and level < depth:
                go(p, level + 1)
    go(top, 1)
    return out


def main(argv):
    A.utf8_output()
    source, label, morning = "", "", ""
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-e", "--etykieta"):
            label = argv[i + 1] if i + 1 < len(argv) else ""
            i += 2
        elif a in ("-r", "--rano"):
            morning = argv[i + 1] if i + 1 < len(argv) else ""
            i += 2
        elif a in ("-h", "--help"):
            usage(0)
        elif a.startswith("-"):
            A.err("nieznany argument: %s" % a)
            usage(2)
        else:
            source, i = a, i + 1
    if not source:
        A.err("podaj paczkę .zip albo katalog")
        usage(2)
    if not os.path.exists(source):
        A.err("nie ma: %s" % source)
        return 1
    if not label:
        label = os.path.basename(source.rstrip("/\\"))
        label = safe_label(label[:-4] if label.endswith(".zip") else label)
    returns_root = os.environ.get("WF_ZWROTY") or os.path.join(os.path.expanduser("~"), "WorkField_zwroty")
    d = os.path.join(returns_root, "%s_%s" % (datetime.date.today().isoformat(), label))
    errors = 0

    A.say("źródło: %s" % source)
    A.say("zwrot:  %s" % d)
    A.say()

    # ------------------------------------------------------------------------------ 1. czy paczka zapieczętowana
    A.say("== 1. czy paczka jest zapieczętowana ==")
    is_zip = os.path.isfile(source)
    if is_zip:
        try:
            with zipfile.ZipFile(source) as z:
                if z.testzip() is not None:
                    raise zipfile.BadZipFile("crc")
                listing = z.namelist()
        except (zipfile.BadZipFile, OSError, EOFError, RuntimeError, NotImplementedError):
            A.err("!! archiwum jest uszkodzone — przerywam.")
            A.err("   Skopiuj paczkę jeszcze raz; oryginał na telefonie jest nietknięty.")
            return 1
    else:
        listing = [os.path.relpath(os.path.join(r, f), source).replace(os.sep, "/")
                   for r, _d, files in os.walk(source) for f in files]
    n_gpkg = sum(1 for n in listing if n.endswith(".gpkg"))
    n_wal = sum(1 for n in listing if n.endswith(".gpkg-wal"))
    n_shm = sum(1 for n in listing if n.endswith(".gpkg-shm"))
    A.say("   baz .gpkg: %d,  plików -wal: %d,  -shm: %d" % (n_gpkg, n_wal, n_shm))
    if n_gpkg == 0:
        A.err("!! w paczce nie ma ani jednego .gpkg — to nie jest zwrot.")
        return 1
    elif n_wal > 0:
        A.say("   UWAGA: dziennik -wal jest w paczce.")
        A.say("   To NIE jest strata — dziennik pojechał z bazą i SQLite go odtworzy.")
        A.say("   Znaczy tylko, że projekt był otwarty przy pakowaniu.")
        A.say("   Następnym razem zamknij projekt w aplikacji przed wysyłką.")
    else:
        A.say("   Sam .gpkg, bez dziennika — baza była domknięta. Tak ma być.")
    A.say()

    # ---------------------------------------------------------------------------------------------- 2. suma md5
    A.say("== 2. suma kontrolna ==")
    beside = ""
    for k in (source + ".md5", (source[:-4] if source.endswith(".zip") else source) + ".md5"):
        if os.path.isfile(k):
            beside = k
            break
    if beside:
        with open(beside, encoding="utf-8", errors="replace") as f:
            first = f.readline().split()
        expected = first[0] if first else ""
        counted = A.md5_file(source)
        if expected == counted:
            A.say("   md5 zgodne z %s:  %s…" % (os.path.basename(beside), counted[:12]))
        else:
            A.err("!! MD5 SIĘ NIE ZGADZA — paczka dojechała uszkodzona.")
            A.err("   w pliku:  %s" % expected)
            A.err("   policzone: %s" % counted)
            A.err("   Skopiuj jeszcze raz. Nie scalaj tego.")
            return 1
    elif is_zip:
        A.say("   Paczka nie niesie sumy md5 (aplikacja jeszcze jej nie dokłada).")
        A.say("   Liczę własną i zapiszę obok kopii — do porównania przy następnym razem.")
    else:
        A.say("   (katalog, nie paczka — sumy nie ma czego sprawdzać)")
    A.say()

    # ------------------------------------------------------------------------------------- 3. katalog datowany
    A.say("== 3. katalog datowany ==")
    if os.path.lexists(d):
        A.err("!! %s już istnieje. Nie nadpisuję." % d)
        A.err("   Dodaj etykietę: -e %s_popoludnie" % label)
        return 1
    try:
        os.makedirs(d)
    except OSError as e:
        A.err("mkdir: %s" % e)
        return 1
    if is_zip:
        try:
            with zipfile.ZipFile(source) as z:
                z.extractall(d)
        except (zipfile.BadZipFile, OSError) as e:
            A.err("!! nie udało się rozpakować (%s)" % e)
            return 1
        with open(os.path.join(d, "PACZKA.md5"), "w", encoding="utf-8", newline="\n") as f:
            f.write("%s  %s\n" % (A.md5_file(source), source))
        A.say("   rozpakowane; suma paczki w %s" % os.path.join(d, "PACZKA.md5"))
    else:
        try:
            shutil.copytree(source, d, symlinks=True, dirs_exist_ok=True)
        except (OSError, shutil.Error) as e:
            A.err("!! nie udało się skopiować (%s)" % e)
            return 1
        A.say("   skopiowane")
    A.say("   %s" % d)
    A.say()

    # ------------------------------------------------------------------------------------------------ 4. kontrole
    found = walk_limited(d)
    base = next((p for p, is_dir in found if not is_dir and os.path.basename(p) in ("dane.gpkg", "data.gpkg")), "")
    dcim = next((p for p, is_dir in found if is_dir and os.path.basename(p) == "DCIM"), "")
    # Trzecia kategoria plików (decyzja z 24.08): BAZY NARZĘDZIOWE — struktura odtwarzalna, treść NIEODTWARZALNA
    # (tagi zdjęć, punkty KTW). Dziś `tyczenie.gpkg` i `foto_tagi.gpkg`, docelowo `tool_*`. Podkłady pomijamy.
    tools = sorted(p for p, is_dir in found if not is_dir and (
        re.fullmatch(r"tool_.*\.gpkg", os.path.basename(p)) or os.path.basename(p) in ("tyczenie.gpkg",
                                                                                         "foto_tagi.gpkg")))
    A.say("== 4. kontrole ==")
    A.say("   baza zlecenia:    %s" % (base or "nie znaleziono"))
    A.say("   bazy narzędziowe: %s" % (" ".join(tools) or "brak w paczce"))
    A.say("   DCIM:             %s" % (dcim or "nie ma w paczce"))
    A.say()
    if not base:
        A.err("!! nie znalazłem bazy zlecenia w rozpakowanej paczce — kontrole pomijam")
        return 1

    morning = os.path.expanduser(morning) if morning else ""
    if morning and os.path.isfile(morning):
        A.say("--- przyrost wobec %s ---" % morning)
        extra = ["--dcim", os.path.join(os.path.dirname(morning), "DCIM"), dcim] if dcim else []
        A.run_child(A.python_cmd(os.path.join(HERE, "przyrost.py"), morning, base, *extra))
        A.say()
    else:
        A.say("   (przyrost pominięty — podaj -r ŚCIEŻKA/dane.gpkg z poprzedniego zwrotu)")
        A.say()

    A.say("--- puste geometrie i dziury w fid ---")
    if A.run_child(A.python_cmd(os.path.join(HERE, "kontrola_zwrotu.py"), base)) != 0:
        errors += 1
    for tb in tools:
        A.say()
        A.say("    (baza narzędziowa: %s)" % os.path.basename(tb))
        if A.run_child(A.python_cmd(os.path.join(HERE, "kontrola_zwrotu.py"), tb)) != 0:
            errors += 1
    A.say()

    A.say("--- załączniki ---")
    extra = ["--dcim", dcim] if dcim else []
    if A.run_child(A.python_cmd(os.path.join(HERE, "sprawdz_zalaczniki.py"), base, *extra)) != 0:
        errors += 1

    A.say()
    A.say("============================================================")
    A.say("zwrot: %s" % d)
    if errors > 0:
        A.say("Kontrole zgłosiły uwagi. Obejrzyj je PRZED scaleniem.")
        return 1
    A.say("Bez uwag. Zwrot jest kompletny i sprawdzony.")
    A.say()
    A.say("Zwrot to nie scalenie. Scala się RAZ, z ostatniego zwrotu.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
