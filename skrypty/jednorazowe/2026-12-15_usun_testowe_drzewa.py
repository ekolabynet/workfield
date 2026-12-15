#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""WorkFieldGIS 15.12.2026 — usunięcie testowych punktów z końca tabeli drzew Frontowa i cofnięcie numeracji.

Punkty testowe powstały przy pomiarach przestojów 15.12 (puste atrybuty, zdjęcia). Skrypt:
  1. sprawdza, że baza na telefonie jest DOKŁADNIE ta, którą pobrał 2026-12-15_lista_ostatnich_drzew.py
     (md5 dane.gpkg i dziennika) — jeśli ktoś coś dopisał w międzyczasie, STOP;
  2. na KOPII tej bazy na komputerze usuwa drzewa od fid --od w górę, ich wiersze zdjęć
     (po ID_RODZICA i po PARENT_UUID), cofa licznik numerów do ostatniego zostającego drzewa;
  3. sprawdza spójność bazy (integrity_check) i liczby;
  4. z --zapisz: na telefonie odkłada (NIE kasuje) foldery zdjęć testowych, stary dziennik i kopię
     starej bazy do katalogu _testowe_usuniete_<data> w projekcie, wgrywa nową bazę i sprawdza md5.
Baza sprzed zmian zostaje na komputerze w katalogu *_przed_czyszczeniem, a pełna kopia projektu na karcie (_KARTA).
Miejsce w repozytorium: skrypty/jednorazowe/
Użycie:  python3 2026-12-15_usun_testowe_drzewa.py --od 124 [--zapisz] [--baza KATALOG_przed_czyszczeniem]
"""
import glob
import hashlib
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import time

PKG = "com.workfieldgis.app"
REMOTE = "/storage/emulated/0/Android/data/%s/files/Imported Projects/APPL Rembertow Frontowa_nowy" % PKG
TREE = "dane__rembertow_tabela_terenowa_FR"
PHOTOS = "ZAL_DANE_REMBERTOW_TABELA_TERENOWA_FR"
FOLDER_RE = re.compile(r"^dane_rembertow_tabela_terenowa_FR_(\d+)$")
DB_FILES = ("dane.gpkg", "dane.gpkg-wal", "dane.gpkg-shm")


def adb_shell(cmd):
    r = subprocess.run(["adb", "shell", cmd], capture_output=True, text=True)
    return r.stdout.replace("\r", "").strip()


def md5_file(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def filled(row, cols, skip):
    return [c for c in cols if c not in skip and row[c] is not None and str(row[c]).strip() != ""]


def main():
    args = sys.argv[1:]
    if "--od" not in args:
        print("Podaj --od NUMER (pierwszy fid do usunięcia).")
        return 1
    first = int(args[args.index("--od") + 1])
    write = "--zapisz" in args
    if "--baza" in args:
        base = args[args.index("--baza") + 1]
    else:
        found = sorted(glob.glob(os.path.expanduser("~/WorkField_zwroty/*_Frontowa_przed_czyszczeniem")))
        if not found:
            print("STOP: nie ma katalogu *_Frontowa_przed_czyszczeniem — najpierw lista_ostatnich_drzew.py")
            return 1
        base = found[-1]
    print("Baza wyjściowa (komputer): %s" % base)

    # 1. telefon: ta sama baza co pobrana?
    devices = [l for l in subprocess.run(["adb", "devices"], capture_output=True, text=True).stdout.splitlines()[1:] if l.strip().endswith("device")]
    if len(devices) != 1:
        print("STOP: podłączonych telefonów: %d (ma być 1)." % len(devices))
        return 1
    adb_shell("am force-stop %s" % PKG)
    time.sleep(2)
    for name in DB_FILES:
        local = os.path.join(base, name)
        remote_md5 = adb_shell("[ -f '%s/%s' ] && md5sum '%s/%s' | cut -d' ' -f1" % (REMOTE, name, REMOTE, name))
        local_md5 = md5_file(local) if os.path.exists(local) else ""
        if remote_md5 != local_md5:
            print("STOP: %s na telefonie (%s) różni się od pobranego (%s). Baza zmieniła się od pobrania —"
                  " uruchom ponownie lista_ostatnich_drzew.py." % (name, remote_md5 or "brak", local_md5 or "brak"))
            return 1
    print("Baza na telefonie = pobrana kopia (md5 zgodne).")

    # 2. praca na kopii
    work = base.replace("_przed_czyszczeniem", "_po_czyszczeniu_%s" % time.strftime("%H%M%S"))
    os.makedirs(work)
    for name in DB_FILES:
        if os.path.exists(os.path.join(base, name)):
            shutil.copy2(os.path.join(base, name), os.path.join(work, name))
    db = os.path.join(work, "dane.gpkg")
    con = sqlite3.connect(db)
    con.row_factory = sqlite3.Row
    cols = [r["name"] for r in con.execute('PRAGMA table_info("%s")' % TREE)]
    skip = {"fid", "geom", "uuid"}
    before_trees = con.execute('SELECT count(*) FROM "%s"' % TREE).fetchone()[0]
    before_photos = con.execute('SELECT count(*) FROM "%s"' % PHOTOS).fetchone()[0]
    gone = con.execute('SELECT * FROM "%s" WHERE fid >= ? ORDER BY fid' % TREE, (first,)).fetchall()
    if not gone:
        print("Nic do usunięcia: brak drzew od fid %d." % first)
        return 0
    last_kept = con.execute('SELECT max(fid) FROM "%s" WHERE fid < ?' % TREE, (first,)).fetchone()[0]
    last_row = con.execute('SELECT * FROM "%s" WHERE fid = ?' % TREE, (last_kept,)).fetchone()
    print("Ostatnie zostające drzewo: fid %s (wypełnionych atrybutów %d)" % (last_kept, len(filled(last_row, cols, skip))))
    print("Do usunięcia: %d drzew, fid %d–%d" % (len(gone), gone[0]["fid"], gone[-1]["fid"]))
    suspicious = [(r["fid"], filled(r, cols, skip)) for r in gone if filled(r, cols, skip)]
    for fid, names in suspicious:
        print("   uwaga: fid %s ma wypełnione: %s" % (fid, ", ".join("%s=%s" % (n, gone[[g["fid"] for g in gone].index(fid)][n]) for n in names)))
    if any(len(n) >= 2 for _, n in suspicious):
        print("STOP: wśród punktów do usunięcia jest drzewo z 2 lub więcej wypełnionymi atrybutami. Sprawdź --od.")
        return 1
    uuids = sorted({r["uuid"] for r in gone if r["uuid"]})
    q = ",".join("?" * len(uuids)) or "NULL"
    shared = con.execute('SELECT fid FROM "%s" WHERE fid < ? AND uuid IN (%s)' % (TREE, q), [first] + uuids).fetchall()
    if shared:
        print("STOP: identyfikator punktu testowego ma też prawdziwe drzewo: fid %s" % [r[0] for r in shared])
        return 1
    photo_rows = con.execute('SELECT fid, ID_RODZICA, PARENT_UUID, SCIEZKA FROM "%s" WHERE ID_RODZICA >= ? OR PARENT_UUID IN (%s)' % (PHOTOS, q),
                             [first] + uuids).fetchall()
    bad = [r for r in photo_rows if r["ID_RODZICA"] is not None and r["ID_RODZICA"] < first]
    if bad:
        print("STOP: wiersz zdjęcia wskazuje identyfikatorem testowe drzewo, a numerem prawdziwe: %s" % [tuple(r) for r in bad[:5]])
        return 1
    print("Wierszy zdjęć do usunięcia: %d" % len(photo_rows))
    # inne tabele z powiązaniami — tylko raport
    for (t,) in con.execute("SELECT table_name FROM gpkg_contents"):
        if t in (TREE, PHOTOS):
            continue
        tcols = [r["name"] for r in con.execute('PRAGMA table_info("%s")' % t)]
        for c in ("PARENT_UUID", "FEATURE_UUID", "ID_RODZICA"):
            if c in tcols:
                n = con.execute('SELECT count(*) FROM "%s" WHERE "%s" IN (%s)' % (t, c, q), uuids).fetchone()[0] if c != "ID_RODZICA" else 0
                if n:
                    print("   uwaga: tabela %s ma %d wierszy wskazujących punkty testowe (%s) — zostają" % (t, n, c))

    try:
        con.execute('DELETE FROM "%s" WHERE ID_RODZICA >= ? OR PARENT_UUID IN (%s)' % (PHOTOS, q), [first] + uuids)
        con.execute('DELETE FROM "%s" WHERE fid >= ?' % TREE, (first,))
        con.execute("UPDATE sqlite_sequence SET seq = ? WHERE name = ?", (last_kept, TREE))
        max_photo = con.execute('SELECT coalesce(max(fid), 0) FROM "%s"' % PHOTOS).fetchone()[0]
        con.execute("UPDATE sqlite_sequence SET seq = ? WHERE name = ?", (max_photo, PHOTOS))
        con.commit()
    except sqlite3.Error as e:
        print("STOP: baza odmówiła usunięcia (%s). Nic nie wysłano na telefon." % e)
        return 1
    after_trees = con.execute('SELECT count(*) FROM "%s"' % TREE).fetchone()[0]
    after_photos = con.execute('SELECT count(*) FROM "%s"' % PHOTOS).fetchone()[0]
    seq = con.execute("SELECT seq FROM sqlite_sequence WHERE name=?", (TREE,)).fetchone()[0]
    check = con.execute("PRAGMA integrity_check").fetchone()[0]
    con.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    con.close()
    for extra in ("dane.gpkg-wal", "dane.gpkg-shm"):
        p = os.path.join(work, extra)
        if os.path.exists(p) and os.path.getsize(p) == 0:
            os.remove(p)
    print("Drzew: %d → %d (−%d), wierszy zdjęć: %d → %d (−%d), licznik numerów: %d, spójność bazy: %s"
          % (before_trees, after_trees, before_trees - after_trees, before_photos, after_photos, before_photos - after_photos, seq, check))
    if check != "ok" or before_trees - after_trees != len(gone) or before_photos - after_photos != len(photo_rows):
        print("STOP: kontrola po usunięciu się nie zgadza. Nic nie wysłano na telefon.")
        return 1
    if os.path.exists(os.path.join(work, "dane.gpkg-wal")):
        print("STOP: dziennik nowej bazy nie domknął się. Nic nie wysłano na telefon.")
        return 1
    new_md5 = md5_file(db)
    print("Nowa baza: %s (md5 %s)" % (db, new_md5))

    # foldery zdjęć na telefonie
    listing = adb_shell("ls '%s/DCIM'" % REMOTE).splitlines()
    folders = sorted([n for n in listing if FOLDER_RE.match(n) and int(FOLDER_RE.match(n).group(1)) >= first],
                     key=lambda n: int(FOLDER_RE.match(n).group(1)))
    print("Folderów zdjęć do odłożenia: %d (%s … %s)" % (len(folders), folders[0] if folders else "-", folders[-1] if folders else "-"))

    if not write:
        print("PRÓBA: telefon nietknięty. Wykonanie: dodaj --zapisz")
        return 0

    aside = "%s/_testowe_usuniete_%s" % (REMOTE, time.strftime("%Y%m%d_%H%M%S"))
    adb_shell("mkdir -p '%s/DCIM'" % aside)
    for n in folders:
        adb_shell("mv '%s/DCIM/%s' '%s/DCIM/'" % (REMOTE, n, aside))
    for name in DB_FILES:
        adb_shell("[ -f '%s/%s' ] && mv '%s/%s' '%s/'" % (REMOTE, name, REMOTE, name, aside))
    r = subprocess.run(["adb", "push", db, "%s/dane.gpkg" % REMOTE], capture_output=True, text=True)
    remote_md5 = adb_shell("md5sum '%s/dane.gpkg' | cut -d' ' -f1" % REMOTE)
    if remote_md5 != new_md5:
        print("BŁĄD: md5 na telefonie %s ≠ %s. Stara baza leży w %s — wklej ten wynik, nic nie otwieraj." % (remote_md5, new_md5, aside))
        print(r.stdout, r.stderr)
        return 1
    left = adb_shell("ls '%s/DCIM' | wc -l" % REMOTE)
    print("GOTOWE. Na telefonie nowa baza (md5 zgodne), folderów zdjęć w DCIM: %s." % left)
    print("Odłożone (stara baza z dziennikiem i %d folderów zdjęć): %s" % (len(folders), aside))
    print("Następne nowe drzewo dostanie numer %d." % (seq + 1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
