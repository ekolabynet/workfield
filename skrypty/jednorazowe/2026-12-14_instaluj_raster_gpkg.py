#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — raster GPKG z kaflami przez „Dodaj z pliku” [WF-RASTER-GPKG].

Piotr, 14.12 16:53: „nie dało się dodać mapy rastrowej w GPKG z kaflami
przez Warstwy/Dodaj z pliku”.

Przyczyna (QfSubLayerPicker.qml): plik .gpkg zawsze trafiał do okna
„Wybierz warstwy”, które szuka WYŁĄCZNIE warstw wektorowych
(LayerUtils.vectorSubLayers). GPKG z samymi kaflami rastra nie ma warstw
wektorowych, więc kończyło się komunikatem „Nie znaleziono warstw
wektorowych”. Rastry rozpoznawane były tylko po rozszerzeniu (tif, jpg…),
a .gpkg wśród nich nie ma, bo zwykle niesie wektory.

Zmiana: gdy w pliku nie ma warstw wektorowych, okno próbuje wczytać go jako
raster i podpina go w miejscu (podkładów nie importujemy do bazy projektu,
zob. regułę w narzedziaprojektu.h przy importujWarstwe). Dotyczy GPKG
z jednym rastrem — takim, jaki robi skrypty/orto_do_gpkg.py.

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_raster_gpkg.py            # próba
  python3 2026-12-14_instaluj_raster_gpkg.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

PICKER_EDITS = [
('''    entries = LayerUtils.vectorSubLayers(path);
    if (entries.length === 0) {
      displayToast(qsTr("Nie znaleziono warstw wektorowych"));
      return;
    }
''', '''    entries = LayerUtils.vectorSubLayers(path);
    if (entries.length === 0) {
      // [WF-RASTER-GPKG] 14.12.2026 — Piotr 16:53: a raster GPKG with tiles could not be
      // added via Warstwy → Dodaj z pliku, because only vector sublayers were looked for.
      // A file without vector layers is now tried as a raster and attached in place
      // (basemaps are not imported into the project database).
      const rasterName = FileUtils.fileName(path).replace(/\\.[^.]+$/, "");
      if (iface.addRasterLayerToProject(path, rasterName, "")) {
        displayToast(qsTr("Wczytano warstwę rastrową: %1").arg(rasterName));
        if (typeof qfieldLocalDataPickerScreen !== "undefined")
          qfieldLocalDataPickerScreen.visible = false;
      } else {
        displayToast(qsTr("Nie znaleziono w pliku warstw wektorowych ani rastra"), "warning");
      }
      return;
    }
'''),
]

FILES = [
    ("src/app/qml/QfSubLayerPicker.qml", "4636548ea8004f9b1362982a8fd626ed", "picker", PICKER_EDITS),
]

MD5_PO = {
    "picker": "93e19e4ef81ebd70d5e88ab5aa729ddf",
}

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
        if md5_before is None:
            # nowy plik: tworzony, gdy go nie ma; gdy jest — musi mieć md5 po instalacji
            if os.path.exists(path):
                now = md5(open(path, "rb").read())
                if now == MD5_PO[key]:
                    print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (rel, now))
                else:
                    print("STOP: %s już istnieje i ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, MD5_PO[key]))
                    stop = True
                continue
            out = edits.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: nowy plik, md5 %s, linii %d" % (rel, md5(out), edits.count("\n")))
            continue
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
        if os.path.exists(path):
            backup = "%s.przed_%s" % (path, stamp)
            shutil.copy2(path, backup)
            note = "kopia %s" % os.path.basename(backup)
        else:
            note = "nowy plik"
        with open(path, "wb") as f:
            f.write(out)
        print("ZAPISANO: %s (%s)" % (rel, note))
    return 0


if __name__ == "__main__":
    sys.exit(main())
