#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-TOUCH-TRUTH] [WF-BASEMAP-NOTOUCH] 20.12.2026 — przywrócenie „prawdziwego wyłączania zaznaczania”.

Obie zmiany z 14.12.2026 (commity 1914f82a1 i c54336471, potwierdzone wtedy na telefonie), cofnięte
15.12 razem z resztą do stanu 0.14.22; 20.12 tester znów zgłosił zaznaczanie warstw „wyłączonych”.
  - src/app/qml/QfMainDrawer.qml: dłoń w Warstwach zawsze pokazuje prawdziwy stan warstwy i działa dla
    każdego typu warstwy (także kafli wektorowych OSM i rastrów), nie tylko wektorowych;
  - src/core/qfidentifytool.cpp, src/core/qfappinterface.cpp: bez zapisanego ustawienia na dotknięcie
    reagują tylko zwykłe warstwy wektorowe — podkłady (rastry, kafle wektorowe) nie.
Użycie (z dowolnego katalogu):  python3 2026-12-20_instaluj_zaznaczanie.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
EDITS = [
 [
  "src/app/qml/QfMainDrawer.qml",
  "e24e96fd8d47dceddc2aa0a61113d754",
  [
   [
    "      stanWyposazenia.odswiez(); // [WF-BAD-LAYERS] was \"brak danych\" until clicked\n",
    "      stanWyposazenia.odswiez(); // [WF-BAD-LAYERS] was \"brak danych\" until clicked\n      projectLayersList.touchRevision++; // [WF-TOUCH-TRUTH] re-read the hand state of every layer\n"
   ],
   [
    "      id: projectLayersList\n\n",
    "      id: projectLayersList\n\n      // [WF-TOUCH-TRUTH] 14.12.2026 (przywrócone 20.12.2026) — bumped after every hand toggle and when\n      // the panel opens, so every row re-reads workfield/selectable from its layer\n      property int touchRevision: 0\n\n"
   ],
   [
    "            property bool selectable: isVector ? iface.layerSelectable(model.VectorLayerPointer) : true\n",
    "            // [WF-TOUCH-TRUTH] 14.12.2026 (przywrócone 20.12.2026) — always the layer's real state (Piotr 08:07:\n            // the icon showed „off” while the layer reacted), for every layer type\n            // (OSM base = vector tiles had a toggle that changed only the icon)\n            readonly property bool selectable: (projectLayersList.touchRevision, mapLayer ? iface.layerSelectable(mapLayer) : true)\n"
   ],
   [
    "            onClicked: {\n              const next = !selectable;\n              iface.setLayerSelectable(model.VectorLayerPointer, next);\n              selectable = next;\n",
    "            onClicked: {\n              if (!mapLayer)\n                return;\n              const next = !selectable;\n              iface.setLayerSelectable(mapLayer, next);\n              projectLayersList.touchRevision++;\n              console.log(\"WorkField [WF-TOUCH-TRUTH]: \" + model.Name + \" selectable = \" + iface.layerSelectable(mapLayer));\n"
   ]
  ],
  "32a2e2e543378de5983d17948de4ed33"
 ],
 [
  "src/core/qfidentifytool.cpp",
  "cea67080ee201df25e67b67bd91f2018",
  [
   [
    "    if ( !layer->customProperty( QStringLiteral( \"workfield/selectable\" ), true ).toBool() )\n",
    "    // [WF-BASEMAP-NOTOUCH] 14.12.2026 (przywrócone 20.12.2026) — bez zapisanego ustawienia reaguja tylko\n    // zwykle warstwy wektorowe; podklady (rastry, kafle wektorowe) nie\n    const bool defaultSelectable = layer->type() == Qgis::LayerType::Vector;\n    if ( !layer->customProperty( QStringLiteral( \"workfield/selectable\" ), defaultSelectable ).toBool() )\n"
   ]
  ],
  "9fb34763eebdda756cccddefd7feccee"
 ],
 [
  "src/core/qfappinterface.cpp",
  "bcf7d9e0285088b41d59d69e8fd20f13",
  [
   [
    "  return layer->customProperty( QStringLiteral( \"workfield/selectable\" ), true ).toBool();\n",
    "  // [WF-BASEMAP-NOTOUCH] 14.12.2026 (przywrócone 20.12.2026) — basemaps (raster, vector tiles) default to\n  // not selectable; must match the default in QfIdentifyTool::identify()\n  const bool defaultSelectable = layer->type() == Qgis::LayerType::Vector;\n  return layer->customProperty( QStringLiteral( \"workfield/selectable\" ), defaultSelectable ).toBool();\n"
   ]
  ],
  "de3b8b44c51428305c9a2b3687132cd2"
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
