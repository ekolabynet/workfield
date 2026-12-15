#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""WorkFieldGIS 15.12.2026 — test poprawki [WF-REMEMBER-NO-IDENTITY] na dowolnym projekcie z telefonu (TYLKO ODCZYT).

Bez argumentu: wypisuje projekty na telefonie (pamięć wewnętrzna i karta).
Z nazwą projektu: pobiera każdą bazę .gpkg projektu razem z dziennikiem (adb exec-out, kontrola md5),
w każdej tabeli z polem uuid wypisuje powtórzone uuid i 5 ostatnich obiektów.
Miejsce w repozytorium: skrypty/jednorazowe/
Użycie:  python3 2026-12-15_sprawdz_uuid.py ["NAZWA PROJEKTU"]
"""
import hashlib
import os
import sqlite3
import subprocess
import sys
import tempfile

PKG = "com.workfieldgis.app"
ROOTS = ["/storage/emulated/0/Android/data/%s/files/Imported Projects" % PKG]


def sh(cmd):
    return subprocess.run(["adb", "shell", cmd], capture_output=True, text=True).stdout.replace("\r", "").strip()


def main():
    roots = ROOTS + [l for l in sh("ls -d /storage/*/Android/data/%s/files/'Imported Projects' 2>/dev/null" % PKG).splitlines() if "emulated" not in l]
    if len(sys.argv) < 2:
        for r in roots:
            print("== %s" % r)
            for name in sh("ls -t '%s'" % r).splitlines():
                print("   %s" % name)
        print("Uruchom ponownie z nazwą projektu w cudzysłowie.")
        return 0
    name = sys.argv[1]
    project = next((r + "/" + name for r in roots if sh("[ -d '%s/%s' ] && echo JEST" % (r, name)) == "JEST"), None)
    if not project:
        print("STOP: nie ma projektu „%s” na telefonie." % name)
        return 1
    print("Projekt: %s" % project)
    print("Wersja aplikacji: %s" % sh("dumpsys package %s | grep versionName | head -1" % PKG).strip())
    sh("am force-stop %s" % PKG)
    tmp = tempfile.mkdtemp(prefix="wf_uuid_")
    files = [f for f in sh("cd '%s' && ls *.gpkg *.gpkg-wal *.gpkg-shm 2>/dev/null" % project).splitlines() if f]
    for f in files:
        remote = "%s/%s" % (project, f)
        remote_md5 = sh("md5sum '%s' | cut -d' ' -f1" % remote)
        with open(os.path.join(tmp, f), "wb") as fh:
            subprocess.run(["adb", "exec-out", "cat '%s'" % remote], stdout=fh)
        local_md5 = hashlib.md5(open(os.path.join(tmp, f), "rb").read()).hexdigest()
        if local_md5 != remote_md5:
            print("STOP: %s pobrany z innym md5 niż na telefonie." % f)
            return 1
    print("Pobrano %d plików baz, md5 zgodne." % len(files))
    for f in sorted(x for x in files if x.endswith(".gpkg")):
        con = sqlite3.connect(os.path.join(tmp, f))
        try:
            tables = [r[0] for r in con.execute("SELECT table_name FROM gpkg_contents")]
        except sqlite3.Error:
            continue
        for t in tables:
            cols = [r[1] for r in con.execute('PRAGMA table_info("%s")' % t)]
            if "uuid" not in [c.lower() for c in cols]:
                continue
            u = [c for c in cols if c.lower() == "uuid"][0]
            n = con.execute('SELECT count(*) FROM "%s"' % t).fetchone()[0]
            dup = con.execute('SELECT "%s", count(*), min(rowid), max(rowid) FROM "%s" WHERE "%s" IS NOT NULL GROUP BY "%s" HAVING count(*) > 1' % (u, t, u, u)).fetchall()
            empty = con.execute('SELECT count(*) FROM "%s" WHERE "%s" IS NULL OR "%s" = \'\'' % (t, u, u)).fetchone()[0]
            print("\n%s / %s: obiektów %d, bez uuid %d, powtórzonych uuid %d" % (f, t, n, empty, len(dup)))
            for d in dup[:10]:
                print("   POWTÓRZONY %s ×%d (rowid %d–%d)" % d)
            for r in con.execute('SELECT rowid, "%s" FROM "%s" ORDER BY rowid DESC LIMIT 5' % (u, t)):
                print("   ostatni: rowid %s  uuid %s" % r)
    return 0


if __name__ == "__main__":
    sys.exit(main())
