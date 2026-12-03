#!/usr/bin/env python3
"""WorkFieldGIS — wersja terenowa projektu na telefon, kablem (adb).

  python3 wyslij_na_telefon.py "KATALOG_TERENOWY"            # PRÓBA
  python3 wyslij_na_telefon.py "KATALOG_TERENOWY" --zapisz   # wysyłka
  opcja: --nazwa "NAZWA"   katalog na telefonie (domyślnie z TEREN.txt)

KATALOG_TERENOWY to wynik `projekt_na_teren.py`: pliki + TEREN.md5 + TEREN.txt.
Wysyła DOKŁADNIE pliki wymienione w TEREN.md5 — nic więcej.

Do:  Android/data/<PAKIET>/files/Imported Projects/<NAZWA>
     PAKIET domyslnie com.workfieldgis.app; stara: WF_PAKIET=ch.opengis.qfield_home

 - sprawdza md5 KAŻDEGO pliku przed wysyłką i PO wysyłce, już na telefonie,
 - odmawia, gdy obok bazy leży -wal/-shm,
 - sprawdza wolne miejsce na telefonie,
 - NIE nadpisuje: katalog na telefonie nie może istnieć. Starego wydania nie
   rusza — zostaje na telefonie, dopóki nowe nie jest potwierdzone.
"""
# Przeniesienie `wyslij_na_telefon.sh` (bez numeru wersji; md5 b17a2dc63c9c6bac867526044cd559b4) na Pythona,
# 03.12.2026 — działa także na Windows. Te same kroki, komunikaty i kody; `wyslij_na_telefon.sh` od teraz tylko
# uruchamia ten plik. Różnica: rozmiar przy pliku liczony tu (jak `du -h`, ale z kropką i bez zaokrąglania do bloków).
# Liczenie telefonów („ma być 1”) BEZ ZMIAN — ten sam telefon po kablu i Wi-Fi to nadal 2 (osobna łatka).
import datetime
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import adb_tools as A          # noqa: E402

WERSJA = "1.0.0"
ROOT = "/storage/emulated/0/Android/data/%s/files/Imported Projects"


def usage(code):
    A.say(__doc__.strip("\n"))
    sys.exit(code)


def human(size):
    """`du -h`: 4.0K, 1.5M, 2.3G."""
    for unit, step in (("G", 1 << 30), ("M", 1 << 20), ("K", 1 << 10)):
        if size >= step:
            return "%.1f%s" % (size / step, unit)
    return "%d" % size


def main(argv):
    A.utf8_output()
    package = os.environ.get("WF_PAKIET") or "com.workfieldgis.app"
    kat, name, save = "", "", False
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--zapisz":
            save, i = True, i + 1
        elif a == "--nazwa":
            name = argv[i + 1] if i + 1 < len(argv) else ""
            i += 2
        elif a in ("-h", "--help"):
            usage(0)
        else:
            kat, i = a, i + 1
    if not kat:
        usage(2)
    kat = kat.rstrip("/\\") or kat
    md5_list = os.path.join(kat, "TEREN.md5")
    if not os.path.isfile(md5_list):
        A.say("STOP: w %s nie ma TEREN.md5 — to nie jest katalog z projekt_na_teren.py" % kat)
        return 1
    if not name:
        try:
            with open(os.path.join(kat, "TEREN.txt"), encoding="utf-8", errors="replace") as f:
                name = next((l[len("telefon: "):].rstrip("\r\n") for l in f if l.startswith("telefon: ")), "")
        except OSError:
            name = ""
    if not name:
        A.say("STOP: nie znam nazwy katalogu na telefonie — podaj --nazwa")
        return 1
    target = "%s/%s" % (ROOT % package, name)

    A.say("== na komputerze: %s" % kat)
    for g in sorted(glob.glob(os.path.join(glob.escape(kat), "*.gpkg"))):
        for suffix in ("-wal", "-shm"):
            if os.path.exists(g + suffix):
                A.say("STOP: obok %s leży %s%s — baza jest otwarta. Zamknij QGIS / WorkFieldGIS." % (
                    os.path.basename(g), os.path.basename(g), suffix))
                return 1
    with open(md5_list, encoding="utf-8", errors="replace") as f:
        rows = [l for l in f.read().splitlines() if l]
    entries = []
    total = 0
    for w in rows:
        expected = w.split("  ", 1)[0]
        f = w.split("  ", 1)[1] if "  " in w else w
        local = os.path.join(kat, f)
        if not os.path.isfile(local):
            A.say("STOP: brak pliku %s" % f)
            return 1
        m = A.md5_file(local)
        size = os.path.getsize(local)
        total += size
        A.say("   %-52s %8s" % (f, human(size)))
        if m != expected:
            A.say("STOP: %s zmienił się od przygotowania (md5 %s, w TEREN.md5 %s). Nie wysyłam." % (f, m, expected))
            return 1
        entries.append((expected, f))
    A.say("   razem: %d MB, sumy md5 zgodne z TEREN.md5" % (total // 1048576))

    A.say("== telefon")
    adb = A.Adb()
    if not adb:
        A.say("STOP: nie ma adb")
        return 1
    n = adb.ready_count()
    if n != 1:
        A.say("STOP: podpiętych telefonów: %d (ma być 1)." % n)
        A.say("\n".join("   " + l for l in adb.run(["devices"])[1].split("\n")[:-1]))
        A.say("   kabel z transmisją danych, debugowanie USB, „Zezwól” na telefonie.")
        return 1
    A.say("   %s" % adb.run(["shell", "getprop", "ro.product.model"])[1].strip("\n"))
    df = adb.shell("df -k /storage/emulated/0 | tail -1")[1].split()
    try:
        free_kb = int(df[3])
    except (IndexError, ValueError):
        free_kb = 0
    A.say("   wolne: %d MB, potrzeba: %d MB" % (free_kb // 1024, total // 1048576))
    if free_kb < total // 1024 + 200 * 1024:
        A.say("STOP: za mało miejsca na telefonie.")
        return 1
    if adb.ok("[ -e %s ]" % A.q(target)):
        A.say("STOP: na telefonie już jest katalog:")
        A.say("   %s" % target)
        A.say("   Nie nadpisuję. Stara wersja zostaje, dopóki nowa nie jest potwierdzona.")
        A.say("   Wyślij pod inną nazwą:  --nazwa \"%s %s\"" % (name, datetime.date.today().isoformat()))
        A.say("\n".join("   " + l for l in adb.shell("ls -la %s" % A.q(target))[1].split("\n") if l))
        return 1
    A.say("   cel: Imported Projects/%s  (jeszcze nie istnieje — dobrze)" % name)

    if not save:
        A.say()
        A.say("PRÓBA — nic nie wysłano. Wysyłka: dodaj --zapisz")
        return 0

    A.say()
    A.say("== wysyłam")
    if not adb.ok("mkdir -p %s" % A.q(target)):
        A.say("STOP: nie udało się założyć katalogu")
        return 1
    for _sum, f in entries:
        A.say("   -> %s" % f)
        code, out, er = adb.run(["push", os.path.join(kat, f), target + "/"])
        line = A.last_line(out)
        if line:
            A.say("      " + line)
        if code != 0:
            A.say("STOP: nie wysłał się %s" % f)
            return 1

    A.say("== sprawdzam na telefonie")
    bad = False
    for expected, f in entries:
        r = adb.shell("md5sum %s" % A.q("%s/%s" % (target, f)))[1].split()
        m = r[0] if r else ""
        if m == expected:
            A.say("   OK    %s" % f)
        else:
            A.say("   BŁĄD  %s  (na telefonie: %s)" % (f, m or "brak"))
            bad = True
    A.say("\n".join("   " + l for l in adb.shell("ls -la %s" % A.q(target))[1].split("\n") if l))
    if bad:
        A.say("STOP: nie wszystko dojechało w całości. Nie otwieraj projektu — wklej ten wynik.")
        return 1
    A.say()
    A.say("GOTOWE. W WorkFieldGIS: Otwórz projekty → „%s”." % name)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
