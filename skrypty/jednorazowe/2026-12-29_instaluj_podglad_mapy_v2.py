#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — podgląd mapy v2 (na v1: [WF-PREVIEW-KEEP/LABELS/LOG]).

Pomiar na telefonie 29.12 13:55 (bez OSM): gdy wszystkie 8 pól były gotowe, korony
z etykietami przesuwały się bez przerwy; po wyjściu poza pierścień lag wracał na
stałe, bo każde przesunięcie zaczynało pierścień od nowa, a v1 czekała na komplet 8 pól.

  [WF-PREVIEW-KEEP2]  podgląd zostaje, gdy gotowe są pola, które pokrywają nowy
                      widok (nie trzeba wszystkich 8); przy obróconej mapie jak v1;
  [WF-PREVIEW-ORDER]  pola rysują się najpierw w kierunku ostatniego przesunięcia.

Domyślnie tylko PRÓBA. Zapis: --zapisz. Test w kontenerze: --katalog <dir>.
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_podglad_mapy_v2.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
REL_DIR = Path("src/core/qgsquick")

FILES = {
    "qgsquickmapcanvasmap.h": {
        "md5_before": "3fb251f42048cd92190f27cff0370d6d",
        "md5_after": "12f52445300f6792b568f99ff35062af",
        "edits": [
            (
                "\n#include <QFutureSynchronizer>\n",
                "\n#include <QFutureSynchronizer>\n#include <QSet>\n",
            ),
            (
                "\n    bool mWfKeepLogged = false;\n",
                "\n    bool mWfKeepLogged = false;\n"
                "    // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP2] [WF-PREVIEW-ORDER]\n"
                "    QSet<int> mWfReadyQuadrants;\n"
                "    QgsPointXY mWfPrevCenter;\n"
                "    bool mWfPrevValid = false;\n",
            ),
        ],
    },
    "qgsquickmapcanvasmap.cpp": {
        "md5_before": "a8e29428d62b4d82847f28db2627e8c8",
        "md5_after": "75071a619100e1551c43abe024362eb9",
        "edits": [
            (
                "\n#include <algorithm>\n",
                "\n#include <algorithm>\n#include <cmath>\n",
            ),
            # środek poprzedniego obrazu przy starcie rysowania
            (
                "\n  mJobTimer.start();\n  mWfKeepLogged = false;\n",
                "\n  mJobTimer.start();\n  mWfKeepLogged = false;\n"
                "  // [WF-PREVIEW-ORDER] skąd przesuwamy: środek obrazu widocznego przed tym rysowaniem\n"
                "  mWfPrevValid = !mImage.isNull() && mImageMapSettings.hasValidSettings();\n"
                "  if ( mWfPrevValid )\n"
                "    mWfPrevCenter = mImageMapSettings.visibleExtent().center();\n",
            ),
            # warunek pokrycia: wystarczą potrzebne pola
            (
                "    const bool covered = mWfPreviewCount >= mPreviewJobsQuadrants.size()\n"
                "                         && qgsDoubleNear( newSettings.rotation(), mImageMapSettings.rotation() )\n"
                "                         && scaleRatio > 0.5 && scaleRatio < 2.0\n"
                "                         && ring.contains( newSettings.visibleExtent() );\n",
                "    bool covered = qgsDoubleNear( newSettings.rotation(), mImageMapSettings.rotation() )\n"
                "                   && scaleRatio > 0.5 && scaleRatio < 2.0\n"
                "                   && ring.contains( newSettings.visibleExtent() );\n"
                "    if ( covered && qgsDoubleNear( mImageMapSettings.rotation(), 0.0 ) && oldExtent.width() > 0 && oldExtent.height() > 0 )\n"
                "    {\n"
                "      // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP2] — wystarczą pola, które pokrywają\n"
                "      // nowy widok. Kolumny 0..2 od zachodu, wiersze 0..2 od północy, jak w startPreviewJob.\n"
                "      const QgsRectangle ne = newSettings.visibleExtent();\n"
                "      const double w = oldExtent.width();\n"
                "      const double h = oldExtent.height();\n"
                "      const int c0 = static_cast<int>( std::floor( ( ne.xMinimum() - oldExtent.xMinimum() ) / w ) ) + 1;\n"
                "      const int c1 = static_cast<int>( std::floor( ( ne.xMaximum() - oldExtent.xMinimum() ) / w - 1e-9 ) ) + 1;\n"
                "      const int r0 = 1 - static_cast<int>( std::floor( ( ne.yMaximum() - oldExtent.yMinimum() ) / h - 1e-9 ) );\n"
                "      const int r1 = 1 - static_cast<int>( std::floor( ( ne.yMinimum() - oldExtent.yMinimum() ) / h ) );\n"
                "      for ( int r = std::max( 0, r0 ); covered && r <= std::min( 2, r1 ); ++r )\n"
                "      {\n"
                "        for ( int c = std::max( 0, c0 ); covered && c <= std::min( 2, c1 ); ++c )\n"
                "        {\n"
                "          const int q = r * 3 + c;\n"
                "          if ( q != 4 && !mWfReadyQuadrants.contains( q ) )\n"
                "            covered = false;\n"
                "        }\n"
                "      }\n"
                "    }\n"
                "    else\n"
                "    {\n"
                "      covered = covered && mWfPreviewCount >= mPreviewJobsQuadrants.size();\n"
                "    }\n",
            ),
            # kolejność pól po przesunięciu
            (
                "\n  // now we are in a slot called from mJob",
                "\n"
                "  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-ORDER] — pola podglądu najpierw w kierunku\n"
                "  // ostatniego przesunięcia (te same kolejności co przy podążaniu za GPS w QML).\n"
                "  if ( mWfPrevValid && qgsDoubleNear( mImageMapSettings.rotation(), 0.0 ) )\n"
                "  {\n"
                "    const QgsRectangle wfNewExtent = mImageMapSettings.visibleExtent();\n"
                "    const double ddx = wfNewExtent.center().x() - mWfPrevCenter.x();\n"
                "    const double ddy = wfNewExtent.center().y() - mWfPrevCenter.y();\n"
                "    if ( std::hypot( ddx, ddy ) > 0.1 * wfNewExtent.width() )\n"
                "    {\n"
                "      double direction = std::atan2( ddx, ddy ) * 180.0 / M_PI;\n"
                "      if ( direction < 0 )\n"
                "        direction += 360.0;\n"
                "      static const QList<QList<int>> wfOrders = {\n"
                "        { 1, 2, 0, 5, 3, 8, 6, 7 }, // N\n"
                "        { 2, 5, 1, 8, 0, 7, 3, 6 }, // NE\n"
                "        { 5, 8, 2, 7, 1, 6, 0, 3 }, // E\n"
                "        { 8, 7, 5, 6, 2, 3, 1, 0 }, // SE\n"
                "        { 7, 8, 6, 5, 3, 2, 0, 1 }, // S\n"
                "        { 6, 7, 3, 8, 0, 5, 1, 2 }, // SW\n"
                "        { 3, 6, 0, 7, 1, 8, 2, 5 }, // W\n"
                "        { 0, 1, 3, 2, 6, 5, 7, 8 }, // NW\n"
                "      };\n"
                "      const int sector = static_cast<int>( std::floor( std::fmod( direction + 22.5, 360.0 ) / 45.0 ) ) % 8;\n"
                "      setPreviewJobsQuadrants( wfOrders.at( sector ) );\n"
                "    }\n"
                "  }\n"
                "\n  // now we are in a slot called from mJob",
            ),
            (
                "  mWfPreviewCount = 0; // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP]\n",
                "  mWfPreviewCount = 0; // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP]\n"
                "  mWfReadyQuadrants.clear(); // [WF-PREVIEW-KEEP2]\n",
            ),
            (
                "  ++mWfPreviewCount;\n",
                "  ++mWfPreviewCount;\n"
                "  mWfReadyQuadrants.insert( quadrant ); // [WF-PREVIEW-KEEP2]\n",
            ),
        ],
    },
}


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    write = "--zapisz" in args
    base = REPO / REL_DIR
    if "--katalog" in args:
        base = Path(args[args.index("--katalog") + 1])

    plans = []
    already = 0
    for name, spec in FILES.items():
        path = base / name
        if not path.is_file():
            print(f"STOP: brak pliku {path}")
            return 1
        data = path.read_bytes()
        current = md5(data)
        if current == spec["md5_after"]:
            print(f"JUŻ ZAINSTALOWANE: {path}")
            already += 1
            continue
        if current != spec["md5_before"]:
            print(f"STOP: {path} ma md5 {current}, oczekiwane {spec['md5_before']} (stan po v1). Nie nadpisuję cudzej pracy.")
            return 1
        text = data.decode("utf-8")
        for number, (old, new) in enumerate(spec["edits"], 1):
            count = text.count(old)
            if count != 1:
                print(f"STOP: {name}, zmiana {number}: kotwica występuje {count} razy (ma być 1).")
                return 1
            text = text.replace(old, new, 1)
        out = text.encode("utf-8")
        plans.append((path, out))
        print(f"{name}: {current} -> {md5(out)} ({len(spec['edits'])} zmian, {text.count(chr(10))} linii)")

    if already == len(FILES):
        return 0
    if already:
        print("STOP: tylko część plików jest zmieniona — sprawdź stan ręcznie.")
        return 1
    if not write:
        print("PRÓBA zakończona — nic nie zapisano. Zapis: --zapisz")
        return 0

    stamp = time.strftime("%Y%m%d_%H%M%S")
    for path, out in plans:
        backup = path.with_name(f"{path.name}.przed_{stamp}")
        shutil.copy2(path, backup)
        path.write_bytes(out)
        print(f"ZAPISANO {path} (kopia: {backup.name})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
