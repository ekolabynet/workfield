#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — raster GPKG bez wywrotki [WF-RASTER-GPKG] v2.

Piotr, 14.12 17:02: „ładowanie rastra z GPKG wywaliło aplikację”.

Przyczyna (moja pomyłka w v1, 16:55): v1 wczytywał raster przez
iface.addRasterLayerToProject(). Ta funkcja jest zrobiona dla danych
wysokościowych (NMT, NMPT, CHM): liczy pełną statystykę pasma 1
(bandStatistics — czyta cały raster w pełnej rozdzielczości) i nakłada
jednokanałową paletę „turbo”. Dla ortofotomapy z kaflami to odczyt całej
piramidy do pamięci, czyli wywrotka, a nawet gdyby przeszło — zły wygląd
(barwy RGB zamienione na paletę).

Zmiana: raster wczytany zwykłym LayerUtils.loadRasterLayer() z domyślnym
wyglądem (RGB zostaje RGB, bez liczenia statystyk), dodany do projektu
i przesunięty na dół (pod warstwy z danymi), jak inne podkłady.

Wymaga zainstalowanego v1 (2026-12-14_instaluj_raster_gpkg.py) — md5
wejściowe to stan po nim.

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_raster_gpkg_v2.py            # próba
  python3 2026-12-14_instaluj_raster_gpkg_v2.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

PICKER_EDITS = [
('''      // (basemaps are not imported into the project database).
      const rasterName = FileUtils.fileName(path).replace(/\\.[^.]+$/, "");
      if (iface.addRasterLayerToProject(path, rasterName, "")) {
        displayToast(qsTr("Wczytano warstwę rastrową: %1").arg(rasterName));
''', '''      // (basemaps are not imported into the project database).
      // v2 14.12.2026 17:02 — NOT iface.addRasterLayerToProject(): that one is for elevation
      // data and computes full band statistics (reads the whole tile pyramid) — it crashed
      // the app on an orthophoto GPKG. Plain load keeps the default (RGB) rendering.
      const rasterName = FileUtils.fileName(path).replace(/\\.[^.]+$/, "");
      const rasterLayer = LayerUtils.loadRasterLayer(path, rasterName);
      if (rasterLayer && rasterLayer.isValid && ProjectUtils.addMapLayer(qgisProject, rasterLayer)) {
        NarzedziaProjektu.naDol(qgisProject, rasterLayer);
        displayToast(qsTr("Wczytano warstwę rastrową: %1").arg(rasterName));
'''),
]

FILES = [
    ("src/app/qml/QfSubLayerPicker.qml", "93e19e4ef81ebd70d5e88ab5aa729ddf", "picker", PICKER_EDITS),
]

MD5_PO = {
    "picker": "85961211945f8e30be86760513e73fb7",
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
