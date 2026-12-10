#!/usr/bin/env python3
"""WorkFieldGIS 10.12.2026 — niższa belka z linią między wierszami [WF-TOPBAR-SLIM].

Piotr 14:27 (zrzut 0.14.23): „Belka działa ok, ale może można zmniejszyć jej
wysokość i zrobić delikatną separację linią między wierszem warstw i
współrzędnych”.

Zmiany (jeden plik: src/app/qml/QgisMobileapp.qml), tylko belka telefonu:
  * zapas pod wierszami 16 → 6 px, najmniejsza wysokość 64 → 48;
  * górny wiersz: marginesy 4 → 1, przycisk rysowania 44 → 40 (jak reszta
    przycisków w wierszu, nadal wygodny dla palca);
  * dolny wiersz (współrzędne): marginesy 4 → 2, bez odstępu 3 px;
  * między wierszami cienka jasna linia (biel 18 %).
Wyliczenie: zawartość belki ok. 97 → ok. 71 px logicznych (bez pasa systemu).

Użycie (z katalogu repozytorium):
  python3 2026-12-10_instaluj_belka_nizsza.py            # próba
  python3 2026-12-10_instaluj_belka_nizsza.py --zapisz   # zapis (kopia .przed_<data>)
  python3 2026-12-10_instaluj_belka_nizsza.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

M_OLD_1 = """
    implicitHeight: visible ? Math.max(64, belkaKolumna.implicitHeight + 16) + mainWindow.sceneTopMargin : 0
"""
M_NEW_1 = """
    // [WF-TOPBAR-SLIM] 10.12.2026 (Piotr 14:27: niższa belka) — było max(64, … + 16)
    implicitHeight: visible ? Math.max(48, belkaKolumna.implicitHeight + 6) + mainWindow.sceneTopMargin : 0
"""
M_OLD_2 = """
        Layout.preferredHeight: wierszGorny.implicitHeight + 8
"""
M_NEW_2 = """
        Layout.preferredHeight: wierszGorny.implicitHeight + 2 // [WF-TOPBAR-SLIM] było + 8
"""
M_OLD_3 = """
        id: wierszGorny
        anchors.fill: parent
        anchors.margins: 4
"""
M_NEW_3 = """
        id: wierszGorny
        anchors.fill: parent
        anchors.margins: 1 // [WF-TOPBAR-SLIM] było 4
"""
M_OLD_4 = """
          width: 44
          height: 44
          padding: 0
          round: true

          readonly property bool rysujemy"""
M_NEW_4 = """
          width: 40 // [WF-TOPBAR-SLIM] było 44
          height: 40
          padding: 0
          round: true

          readonly property bool rysujemy"""
M_OLD_5 = """
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: wierszDolny.implicitHeight + 8
        Layout.topMargin: 3
"""
M_NEW_5 = """
      // [WF-TOPBAR-SLIM] Piotr 14:27: „delikatna separacja linią między
      // wierszem warstw i współrzędnych”
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Qt.rgba(1, 1, 1, 0.18)
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: wierszDolny.implicitHeight + 4 // [WF-TOPBAR-SLIM] było + 8 i odstęp 3
"""
M_OLD_6 = """
        id: wierszDolny
        anchors.fill: parent
        anchors.margins: 4
"""
M_NEW_6 = """
        id: wierszDolny
        anchors.fill: parent
        anchors.margins: 2 // [WF-TOPBAR-SLIM] było 4
"""

FILES = [
    ("src/app/qml/QgisMobileapp.qml", "935987ef82bd1b0bb006c353eab9c0fe", "M",
     [(M_OLD_1, M_NEW_1), (M_OLD_2, M_NEW_2), (M_OLD_3, M_NEW_3),
      (M_OLD_4, M_NEW_4), (M_OLD_5, M_NEW_5), (M_OLD_6, M_NEW_6)]),
]
MD5_PO = {"M": "64cfb8494783b048e19ad717777e3970"}


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    write = "--zapisz" in args
    repo = REPO
    if "--repo" in args:
        repo = args[args.index("--repo") + 1]

    plan = []
    stop = False
    for rel, md5_before, key, edits in FILES:
        path = os.path.join(repo, rel)
        if not os.path.isfile(path):
            print("STOP: nie ma pliku %s" % path)
            stop = True
            continue
        data = open(path, "rb").read()
        now = md5(data)
        if now == MD5_PO[key]:
            print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (rel, now))
            continue
        if now != md5_before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, md5_before))
            stop = True
            continue
        text = data.decode("utf-8")
        ok = True
        for i, (old, new) in enumerate(edits, 1):
            n = text.count(old)
            if n != 1:
                print("STOP: %s — kotwica %d występuje %d razy (ma być 1)." % (rel, i, n))
                stop = True
                ok = False
                break
            text = text.replace(old, new)
        if ok:
            out = text.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: %d zmian, md5 po zmianie %s, linii %d" % (rel, len(edits), md5(out), text.count("\n")))

    if stop:
        print("Nic nie zapisano.")
        return 1
    if not plan:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for path, rel, out in plan:
        backup = "%s.przed_%s" % (path, stamp)
        shutil.copy2(path, backup)
        with open(path, "wb") as f:
            f.write(out)
        print("ZAPISANO: %s (kopia %s)" % (rel, os.path.basename(backup)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
