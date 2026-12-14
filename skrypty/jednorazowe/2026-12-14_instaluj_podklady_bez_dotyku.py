#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — podkłady domyślnie nie reagują na dotknięcie [WF-BASEMAP-NOTOUCH].

Piotr, 14.12 16:52: „Możemy też ustalić, że podkłady, również te wektorowe,
domyślnie mają WYŁĄCZONE zaznaczanie.”

Zmiana: dopóki w projekcie nie ma zapisanego ustawienia dłoni dla warstwy
(workfield/selectable), na stuknięcie w mapę reagują tylko zwykłe warstwy
wektorowe. Rastry (ortofotomapy, WMS/WMTS), kafle wektorowe (OSM), siatki
i chmury punktów domyślnie NIE reagują. Dłoń w Warstwach pokazuje to samo
i nadal pozwala włączyć zaznaczanie dla każdej warstwy z osobna. Ustawienie
już zapisane w projekcie (ktoś stuknął dłoń) zostaje bez zmian.

Pliki:
  src/core/qfidentifytool.cpp   — narzędzie zaznaczania
  src/core/qfappinterface.cpp   — iface.layerSelectable() (ikona dłoni)

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_podklady_bez_dotyku.py            # próba
  python3 2026-12-14_instaluj_podklady_bez_dotyku.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

IDENTIFY_EDITS = [
('''    // WorkField: warstwy moga byc wylaczone z reagowania na dotkniecie mapy
    if ( !layer->customProperty( QStringLiteral( "workfield/selectable" ), true ).toBool() )
      continue;
''', '''    // WorkField: warstwy moga byc wylaczone z reagowania na dotkniecie mapy
    // [WF-BASEMAP-NOTOUCH] 14.12.2026 — bez zapisanego ustawienia reaguja tylko
    // zwykle warstwy wektorowe; podklady (rastry, kafle wektorowe) nie
    const bool defaultSelectable = layer->type() == Qgis::LayerType::Vector;
    if ( !layer->customProperty( QStringLiteral( "workfield/selectable" ), defaultSelectable ).toBool() )
      continue;
'''),
]

APPIFACE_EDITS = [
('''  return layer->customProperty( QStringLiteral( "workfield/selectable" ), true ).toBool();
''', '''  // [WF-BASEMAP-NOTOUCH] 14.12.2026 — basemaps (raster, vector tiles) default to
  // not selectable; must match the default in QfIdentifyTool::identify()
  const bool defaultSelectable = layer->type() == Qgis::LayerType::Vector;
  return layer->customProperty( QStringLiteral( "workfield/selectable" ), defaultSelectable ).toBool();
'''),
]

FILES = [
    ("src/core/qfidentifytool.cpp", "cea67080ee201df25e67b67bd91f2018", "identify", IDENTIFY_EDITS),
    ("src/core/qfappinterface.cpp", "bcf7d9e0285088b41d59d69e8fd20f13", "appiface", APPIFACE_EDITS),
]

MD5_PO = {
    "identify": "e9d5d8a0a2d7a4d6de16126c777826e1",
    "appiface": "a776c3c6eb5e452333b17916fdf16152",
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
