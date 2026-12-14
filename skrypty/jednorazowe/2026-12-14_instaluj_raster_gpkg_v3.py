#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — raster bez wywrotki listy warstw [WF-RASTER-GPKG] v3.

Piotr, 14.12 17:10: v2 też wywraca aplikację przy wczytaniu rastra z GPKG.

Pomiar (logcat Piotra, 17:02:54): SIGSEGV w
  QfFlatLayerTreeModelBase::data ← QSortFilterProxyModel::data ←
  QfFlatLayerTreeModel::data ← QML
To TEN SAM stos co 24.11 (claude/DIAGNOZA_SEGV_legenda_2026-11-24.md,
[WF-OSM-MOVE]). Płaska lista warstw trzyma zwykłe indeksy modelu, a
przesunięcie warstwy na dół (NarzedziaProjektu.naDol: klon węzła + usunięcie
starego) kasuje węzły legendy — raster RGB ma ich trzy (pasma R, G, B).
Delegat QML czyta potem martwy wiersz.

Moja diagnoza z 17:03 (pełna statystyka pasma) była błędna co do wywrotki:
v1 i v2 wywracały się z tego samego powodu — oba przesuwają raster na dół
bez zamrożenia listy. (Statystyka w addRasterLayerToProject zostaje osobnym
kłopotem wydajności i wyglądu ortofotomap .tif — na później.)

Zmiana — wzorzec z [WF-OSM-MOVE]: na czas dodania i przesunięcia rastra
płaska lista warstw jest zamrożona (dashBoard.layerTree.freeze()), a potem
budowana od nowa (unfreeze(true)). Cudzego zamrożenia nie ruszamy.
  * QfSubLayerPicker.qml — raster z GPKG / MBTiles (ścieżka z v2);
  * QgisMobileapp.qml   — rastry po rozszerzeniu (tif, jpg, …) z „Dodaj
    z pliku”: addRasterLayerToProject też przesuwa na dół, więc ma ten sam
    kłopot.

Wymaga zainstalowanego v2 (2026-12-14_instaluj_raster_gpkg_v2.py).

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_raster_gpkg_v3.py            # próba
  python3 2026-12-14_instaluj_raster_gpkg_v3.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

PICKER_EDITS = [
('''      const rasterName = FileUtils.fileName(path).replace(/\\.[^.]+$/, "");
      const rasterLayer = LayerUtils.loadRasterLayer(path, rasterName);
      if (rasterLayer && rasterLayer.isValid && ProjectUtils.addMapLayer(qgisProject, rasterLayer)) {
        NarzedziaProjektu.naDol(qgisProject, rasterLayer);
        displayToast(qsTr("Wczytano warstwę rastrową: %1").arg(rasterName));
''', '''      const rasterName = FileUtils.fileName(path).replace(/\\.[^.]+$/, "");
      const rasterLayer = LayerUtils.loadRasterLayer(path, rasterName);
      // v3 14.12.2026 17:10 — logcat: SIGSEGV in QfFlatLayerTreeModelBase::data, the same
      // stack as [WF-OSM-MOVE] 24.11. naDol() clones the node and deletes the old one with
      // its legend nodes (R, G, B bands); the flat list must be frozen while that happens
      // and rebuilt afterwards. Someone else's freeze is left alone.
      const tree = (typeof dashBoard !== "undefined") ? dashBoard.layerTree : null;
      const ownFreeze = tree && !tree.isFrozen;
      if (ownFreeze)
        tree.freeze();
      let rasterAdded = false;
      try {
        rasterAdded = rasterLayer && rasterLayer.isValid && ProjectUtils.addMapLayer(qgisProject, rasterLayer);
        if (rasterAdded)
          NarzedziaProjektu.naDol(qgisProject, rasterLayer);
      } finally {
        if (ownFreeze)
          tree.unfreeze(true);
      }
      if (rasterAdded) {
        displayToast(qsTr("Wczytano warstwę rastrową: %1").arg(rasterName));
'''),
]

APP_EDITS = [
('''        const layerName = path.split("/").pop();
        if (iface.addRasterLayerToProject(path, layerName, "")) {
''', '''        const layerName = path.split("/").pop();
        // [WF-RASTER-GPKG] v3 14.12.2026 — addRasterLayerToProject() moves the raster to the
        // bottom (clone + delete of the layer-tree node): freeze the flat layer list meanwhile
        // and rebuild it afterwards, as in [WF-OSM-MOVE]; otherwise SIGSEGV in
        // QfFlatLayerTreeModelBase::data (logcat 14.12 17:02).
        const rasterTree = dashBoard.layerTree;
        const rasterOwnFreeze = rasterTree && !rasterTree.isFrozen;
        if (rasterOwnFreeze)
          rasterTree.freeze();
        let rasterAdded = false;
        try {
          rasterAdded = iface.addRasterLayerToProject(path, layerName, "");
        } finally {
          if (rasterOwnFreeze)
            rasterTree.unfreeze(true);
        }
        if (rasterAdded) {
'''),
]

FILES = [
    ("src/app/qml/QfSubLayerPicker.qml", "85961211945f8e30be86760513e73fb7", "picker", PICKER_EDITS),
    ("src/app/qml/QgisMobileapp.qml", "64cfb8494783b048e19ad717777e3970", "app", APP_EDITS),
]

MD5_PO = {
    "picker": "dac65b55b9cb65eb6dc9e09033eb70cc",
    "app": "26dd1bba6af1346fc6be732530607ee4",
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
