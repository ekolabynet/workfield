#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-DEV-APP] 19.12.2026 — aplikacja DEV: profiler bez roota i błękitna ikona.

Dotyczy WYŁĄCZNIE buildu DEV (APP_PACKAGE_NAME=appdev, scripts/build_dev.sh); build wydania bez zmian.
  - cmake/Package.cmake + AndroidManifest.xml.in: <profileable android:shell="true"/> w manifeście DEV,
    żeby Perfetto i simpleperf mogły próbkować aplikację na zwykłym telefonie;
  - CMakeLists.txt: DEV bierze ic_launcher_foreground_dev.xml (pięciokąt błękitny) zamiast zwykłej warstwy;
  - nowy plik platform/android/res/drawable/ic_launcher_foreground_dev.xml.
Użycie (z dowolnego katalogu):  python3 2026-12-19_instaluj_dev_profiler_ikona.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
EDITS = [
 [
  "CMakeLists.txt",
  "2bcc39e6ee3b7ec6b203f9898f012ce5",
  [
   [
    "  foreach(WARSTWA ic_launcher_background ic_launcher_foreground)\n    if(EXISTS \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/${WARSTWA}.xml\")\n      file(COPY \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/${WARSTWA}.xml\"\n           DESTINATION \"${DST_DRAWABLE_DIR}\")\n      message(STATUS \"Ikona adaptacyjna: ${WARSTWA}.xml\")\n    endif()\n  endforeach()",
    "  # WorkFieldGIS 19.12.2026 [WF-DEV-APP] — aplikacja DEV (APP_PACKAGE_NAME=appdev) bierze\n  # warstwę <nazwa>_dev.xml, jeśli jest (błękitny pięciokąt), pod zwykłą nazwą warstwy.\n  file(MAKE_DIRECTORY \"${DST_DRAWABLE_DIR}\")\n  foreach(WARSTWA ic_launcher_background ic_launcher_foreground)\n    set(_wf_zrodlo \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/${WARSTWA}.xml\")\n    if(APP_PACKAGE_NAME STREQUAL \"appdev\" AND EXISTS \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/${WARSTWA}_dev.xml\")\n      set(_wf_zrodlo \"${CMAKE_SOURCE_DIR}/platform/android/res/drawable/${WARSTWA}_dev.xml\")\n    endif()\n    if(EXISTS \"${_wf_zrodlo}\")\n      file(COPY_FILE \"${_wf_zrodlo}\" \"${DST_DRAWABLE_DIR}/${WARSTWA}.xml\")\n      message(STATUS \"Ikona adaptacyjna: ${WARSTWA}.xml <- ${_wf_zrodlo}\")\n    endif()\n  endforeach()"
   ]
  ],
  "4c8e7459a7442049322b08d16e6bd343"
 ],
 [
  "cmake/Package.cmake",
  "78d1ba07f8bf6571b96fe93c1dbaf9c1",
  [
   [
    "    set(AT \"@\")\n",
    "    set(AT \"@\")\n    # WorkFieldGIS 19.12.2026 [WF-DEV-APP] — aplikacja DEV „profileable”: Perfetto i simpleperf\n    # działają na zwykłym telefonie bez roota. Wydana aplikacja (pakiet app) bez tego znacznika.\n    if(APP_PACKAGE_NAME STREQUAL \"appdev\")\n      set(WF_PROFILEABLE_TAG \"<profileable android:shell=\\\"true\\\" tools:targetApi=\\\"29\\\" />\")\n    else()\n      set(WF_PROFILEABLE_TAG \"\")\n    endif()\n"
   ]
  ],
  "2d541a168eeab3f85938f34b8fda2cd3"
 ],
 [
  "platform/android/AndroidManifest.xml.in",
  "745355535ea7c17dc7763a607818d360",
  [
   [
    "    android:enableOnBackInvokedCallback=\"false\">\n",
    "    android:enableOnBackInvokedCallback=\"false\">\n    @WF_PROFILEABLE_TAG@\n"
   ]
  ],
  "ec2f2ab836cfefea849a46c50d89999e"
 ]
]
NEW_FILE = 'platform/android/res/drawable/ic_launcher_foreground_dev.xml'
NEW_TEXT = '<?xml version="1.0" encoding="utf-8"?>\n<!--\n  WorkFieldGIS 19.12.2026 [WF-DEV-APP] — ikona aplikacji DEV: ta sama co\n  ic_launcher_foreground.xml, pięciokąt błękitny zamiast malinowego\n  (wypełnienie 0277BD, wierzchołki i obrys 29B6F6, celownik 03A9F4). Używana tylko przy\n  APP_PACKAGE_NAME=appdev (CMakeLists.txt).\n-->\n<vector xmlns:android="http://schemas.android.com/apk/res/android"\n    android:width="108dp" android:height="108dp"\n    android:viewportWidth="108" android:viewportHeight="108">\n\n  <!-- plat -->\n  <path android:fillColor="#0277BD" android:strokeColor="#29B6F6"\n      android:strokeWidth="2.13" android:strokeLineJoin="round"\n      android:pathData="M30.71,40.42 L63.70,27.80 L79.23,54.00 L65.64,80.20 L28.77,73.41 Z" />\n\n  <!-- wierzcholki platu -->\n  <path android:fillColor="#29B6F6" android:pathData="M59.82,27.80 a3.88,3.88 0 1,0 7.76,0 a3.88,3.88 0 1,0 -7.76,0" />\n  <path android:fillColor="#29B6F6" android:pathData="M75.35,54.00 a3.88,3.88 0 1,0 7.76,0 a3.88,3.88 0 1,0 -7.76,0" />\n  <path android:fillColor="#29B6F6" android:pathData="M61.76,80.20 a3.88,3.88 0 1,0 7.76,0 a3.88,3.88 0 1,0 -7.76,0" />\n  <path android:fillColor="#29B6F6" android:pathData="M24.89,73.41 a3.88,3.88 0 1,0 7.76,0 a3.88,3.88 0 1,0 -7.76,0" />\n\n  <!-- pole pomiaru -->\n  <path android:fillColor="#FFFFFF" android:pathData="M37.50,54.49 a16.30,16.30 0 1,0 32.60,0 a16.30,16.30 0 1,0 -32.60,0" />\n\n\n  <!-- celownik -->\n  <path android:strokeColor="#03A9F4" android:strokeWidth="2.52"\n      android:strokeLineCap="round"\n      android:pathData="M46.24,54.49 L61.36,54.49 M53.80,46.93 L53.80,62.05" />\n\n  <!-- piaty wierzcholek platu (lewy) -->\n  <path android:fillColor="#29B6F6"\n      android:pathData="M25.86,40.42 a4.85,4.85 0 1,0 9.70,0 a4.85,4.85 0 1,0 -9.70,0" />\n</vector>\n'
NEW_MD5 = '49bd7a3863a4759085d5ea0812fcb067'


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
    np = os.path.join(repo, NEW_FILE)
    new_needed = True
    if os.path.exists(np):
        m = md5(open(np, "rb").read())
        if m == NEW_MD5:
            print("JUŻ ZAINSTALOWANE: %s" % NEW_FILE)
            new_needed = False
        else:
            print("STOP: %s już istnieje z innym md5 (%s). Nie nadpisuję." % (NEW_FILE, m))
            return 1
    if not todo and not new_needed:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    for p, rel, t in todo:
        print("%s: zmiana gotowa, md5 po %s" % (rel, md5(t.encode("utf-8"))))
    if new_needed:
        print("%s: nowy plik, md5 %s" % (NEW_FILE, NEW_MD5))
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for p, rel, t in todo:
        shutil.copy2(p, "%s.przed_%s" % (p, stamp))
        open(p, "wb").write(t.encode("utf-8"))
        print("ZAPISANO: %s" % rel)
    if new_needed:
        open(np, "wb").write(NEW_TEXT.encode("utf-8"))
        print("ZAPISANO: %s" % NEW_FILE)
    return 0


if __name__ == "__main__":
    sys.exit(main())
