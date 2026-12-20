#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-DEV-ICON] 20.12.2026 — błękitna ikona DEV naprawdę w APK.

Pomiar 15:58: CMakeLists.txt podstawiał warstwę _dev przy konfiguracji, ale cmake/Package.cmake kopiuje potem
cały platform/android/ do android-template i nadpisywał ją zwykłą (APK DEV 0.17.9: fillColor #c00041 / #f60054).
  - cmake/Package.cmake: podmiana warstwy ikony DEV po kopii szablonu; plik *_dev.xml usuwany z szablonu.
Użycie (z dowolnego katalogu):  python3 2026-12-20_instaluj_ikona_dev_v2.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
EDITS = [
 [
  "cmake/Package.cmake",
  "2d541a168eeab3f85938f34b8fda2cd3",
  [
   [
    "    file(REMOVE ${ANDROID_TEMPLATE_FOLDER}/res/drawable/splash.xml.in)\n",
    "    file(REMOVE ${ANDROID_TEMPLATE_FOLDER}/res/drawable/splash.xml.in)\n    # WorkFieldGIS 20.12.2026 [WF-DEV-ICON] — kopia całego platform/android/ (wyżej) nadpisywała warstwę ikony\n    # ustawioną dla DEV w CMakeLists.txt: APK DEV 0.17.9 miał malinowy pięciokąt. Podmiana PO kopii; plik *_dev.xml\n    # nie zostaje w szablonie (wydana aplikacja go nie potrzebuje).\n    if(APP_PACKAGE_NAME STREQUAL \"appdev\" AND EXISTS \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/ic_launcher_foreground_dev.xml\")\n      file(COPY_FILE \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/ic_launcher_foreground_dev.xml\"\n                     \"${ANDROID_TEMPLATE_FOLDER}/res/drawable/ic_launcher_foreground.xml\")\n      message(STATUS \"Ikona adaptacyjna DEV po kopii szablonu: ic_launcher_foreground.xml <- ic_launcher_foreground_dev.xml\")\n    endif()\n    file(REMOVE ${ANDROID_TEMPLATE_FOLDER}/res/drawable/ic_launcher_foreground_dev.xml)\n"
   ]
  ],
  "600f5ec27d5fde773f33f56d565b48b3"
 ]
]


def md5(b):
    return hashlib.md5(b).hexdigest()


def main():
    args = sys.argv[1:]
    repo = args[args.index("--repo") + 1] if "--repo" in args else REPO
    write = "--zapisz" in args
    todo = []
    for rel, before, edits, after in EDITS:
        p = os.path.join(repo, rel)
        data = open(p, "rb").read()
        m = md5(data)
        if m == after:
            print("JUŻ ZAINSTALOWANE: %s" % rel)
            continue
        if m != before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, m, before))
            return 1
        t = data.decode("utf-8")
        for old, new in edits:
            if t.count(old) != 1:
                print("STOP: %s: kotwica występuje %d razy: %r" % (rel, t.count(old), old[:60]))
                return 1
            t = t.replace(old, new)
        if md5(t.encode("utf-8")) != after:
            print("STOP: %s: wynik ma inne md5 niż oczekiwane" % rel)
            return 1
        todo.append((p, rel, t))
    if not todo:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    for p, rel, t in todo:
        print("%s: zmiana gotowa, md5 po %s" % (rel, md5(t.encode("utf-8"))))
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for p, rel, t in todo:
        shutil.copy2(p, "%s.przed_%s" % (p, stamp))
        open(p, "wb").write(t.encode("utf-8"))
        print("ZAPISANO: %s" % rel)
    return 0


if __name__ == "__main__":
    sys.exit(main())
