#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-MOVE-BUTTON] v2 20.12.2026 — przycisk „Przenieś” także dla warstw punktowych (drzewa).

Po 2026-12-20_instaluj_gesty_edycji.py: przycisk był przypięty do widoczności „edycji geometrii”, którą QField
chowa dla pojedynczych punktów — w formularzu drzewa nie było czterech strzałek (Piotr 15:51).
  - src/gui/qml/QfNavigationBar.qml: przycisk widoczny w przeglądaniu, gdy warstwa pozwala edytować, obiekt ma
    geometrię, a geometria nie jest zablokowana.
Użycie (z dowolnego katalogu):  python3 2026-12-20_instaluj_przenies_v2.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
EDITS = [
 [
  "src/gui/qml/QfNavigationBar.qml",
  "d494fcf13e67c502988130f1efbed602",
  [
   [
    "    // WorkFieldGIS 20.12.2026 [WF-MOVE-BUTTON] — „Przenieś” wprost na pasku formularza (było tylko w menu ⋮);\n    // widoczny tam, gdzie edycja geometrii obiektu\n    visible: editGeomButton.visible\n",
    "    // WorkFieldGIS 20.12.2026 [WF-MOVE-BUTTON] — „Przenieś” wprost na pasku formularza (było tylko w menu ⋮).\n    // v2: nie zależy od edycji geometrii — ta jest ukryta dla warstw punktowych (pojedynczy punkt), a drzewa to punkty\n    visible: toolBar.state === \"Navigation\" && !!selection && !!selection.focusedLayer && selection.focusedLayer.supportsEditing && !!selection.focusedGeometry && !selection.focusedGeometry.isNull && !featureForm.model.featureModel.geometryEditingLocked && (projectInfo.editRights || editButton.isCreatedCloudFeature)\n"
   ]
  ],
  "d896426912590022c985ad7c1711aa5e"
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
