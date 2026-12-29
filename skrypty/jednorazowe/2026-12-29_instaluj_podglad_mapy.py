#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — podgląd otoczenia mapy nie znika w trakcie rysowania.

Łatki w src/core/qgsquick/qgsquickmapcanvasmap.{h,cpp}:
  [WF-PREVIEW-KEEP]   po przesunięciu stary obraz + 8 pól otoczenia zostają na
                      ekranie, aż nowy obraz będzie gotowy (do 4 s), zamiast
                      znikać przy pierwszym częściowym odświeżeniu po 250 ms;
  [WF-PREVIEW-LABELS] pola otoczenia rysują się razem z etykietami;
  [WF-PREVIEW-LOG]    log „workfield.preview”: czas rysowania widoku i każdej
                      warstwy, czas każdego pola otoczenia, zachowany podgląd.

Ustawienia (QSettings, bez interfejsu):
  WorkField/previewKeepMs  (domyślnie 4000; 0 = jak dawniej)
  WorkField/previewLabels  (domyślnie true)

Domyślnie tylko PRÓBA. Zapis: --zapisz. Test w kontenerze: --katalog <dir>.
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_podglad_mapy.py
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
        "md5_before": "e339a43a9bfc627af46eb3fc179f2865",
        "md5_after": "3fb251f42048cd92190f27cff0370d6d",
        "edits": [
            (
                "\n#include <QFutureSynchronizer>\n",
                "\n#include <QElapsedTimer>\n#include <QFutureSynchronizer>\n",
            ),
            (
                "\n    QHash<QString, int> mLastLayerRenderTime;\n",
                "\n    QHash<QString, int> mLastLayerRenderTime;\n"
                "\n"
                "    // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LABELS] [WF-PREVIEW-LOG]\n"
                "    QElapsedTimer mJobTimer;\n"
                "    int mWfKeepPreviewMs = 4000;\n"
                "    bool mWfPreviewLabels = true;\n"
                "    int mWfPreviewCount = 0;\n"
                "    bool mWfKeepLogged = false;\n",
            ),
        ],
    },
    "qgsquickmapcanvasmap.cpp": {
        "md5_before": "548022ae09c6524dc55e953909e821ba",
        "md5_after": "a8e29428d62b4d82847f28db2627e8c8",
        "edits": [
            # 1. include'y
            (
                "\n#include <QScreen>\n",
                "\n#include <QDateTime>\n#include <QLoggingCategory>\n#include <QScreen>\n#include <QSettings>\n",
            ),
            (
                "\n#include <qgsvectorlayer.h>\n\n\nQgsQuickMapCanvasMap::QgsQuickMapCanvasMap(",
                "\n#include <qgsvectorlayer.h>\n"
                "\n"
                "#include <algorithm>\n"
                "\n"
                "// WorkFieldGIS 29.12.2026 [WF-PREVIEW-LOG] — czasy rysowania mapy i podglądu\n"
                "// otoczenia. Wyciszenie: QT_LOGGING_RULES=\"workfield.preview=false\".\n"
                "Q_LOGGING_CATEGORY( wfPreviewLog, \"workfield.preview\" )\n"
                "\n"
                "\nQgsQuickMapCanvasMap::QgsQuickMapCanvasMap(",
            ),
            # 2. konstruktor: ustawienia
            (
                "\n  setFlags( QQuickItem::ItemHasContents );\n}\n",
                "\n  setFlags( QQuickItem::ItemHasContents );\n"
                "\n"
                "  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LABELS]\n"
                "  const QSettings wfSettings;\n"
                "  mWfKeepPreviewMs = wfSettings.value( QStringLiteral( \"WorkField/previewKeepMs\" ), 4000 ).toInt();\n"
                "  mWfPreviewLabels = wfSettings.value( QStringLiteral( \"WorkField/previewLabels\" ), true ).toBool();\n"
                "}\n",
            ),
            # 3. start zadania: zegar
            (
                "\n  mJob->start();\n",
                "\n  mJob->start();\n"
                "  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LOG]\n"
                "  mJobTimer.start();\n"
                "  mWfKeepLogged = false;\n",
            ),
            # 4. częściowe odświeżenie nie zrzuca gotowego podglądu
            (
                "void QgsQuickMapCanvasMap::renderJobUpdated()\n{\n  if ( !mJob )\n    return;\n\n  mImage = mJob->renderedImage();\n",
                "void QgsQuickMapCanvasMap::renderJobUpdated()\n{\n  if ( !mJob )\n    return;\n"
                "\n"
                "  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] — częściowy obraz nowego widoku\n"
                "  // ma tylko warstwy już narysowane (bez wolnych warstw i bez etykiet). Gdy stary\n"
                "  // obraz razem z gotowym podglądem otoczenia pokrywa nowy widok, zostawiamy go\n"
                "  // na ekranie do końca rysowania (najwyżej mWfKeepPreviewMs), zamiast zrzucać\n"
                "  // podgląd po 250 ms. Zgłoszenie Piotra 29.12: korony, etykiety, BDOT500 i OSM\n"
                "  // pojawiały się ok. 1,5 s po każdym przesunięciu, także w miejscach już widzianych.\n"
                "  if ( mPreviewJobsEnabled && mWfKeepPreviewMs > 0 && mWfPreviewCount > 0 && mJobTimer.isValid() && mJobTimer.elapsed() < mWfKeepPreviewMs )\n"
                "  {\n"
                "    const QgsMapSettings &newSettings = mJob->mapSettings();\n"
                "    const QgsRectangle oldExtent = mImageMapSettings.visibleExtent();\n"
                "    const QgsRectangle ring( oldExtent.xMinimum() - oldExtent.width(), oldExtent.yMinimum() - oldExtent.height(),\n"
                "                             oldExtent.xMaximum() + oldExtent.width(), oldExtent.yMaximum() + oldExtent.height() );\n"
                "    const double scaleRatio = mImageMapSettings.scale() > 0 ? newSettings.scale() / mImageMapSettings.scale() : 0;\n"
                "    const bool covered = mWfPreviewCount >= mPreviewJobsQuadrants.size()\n"
                "                         && qgsDoubleNear( newSettings.rotation(), mImageMapSettings.rotation() )\n"
                "                         && scaleRatio > 0.5 && scaleRatio < 2.0\n"
                "                         && ring.contains( newSettings.visibleExtent() );\n"
                "    if ( covered )\n"
                "    {\n"
                "      if ( !mWfKeepLogged )\n"
                "      {\n"
                "        mWfKeepLogged = true;\n"
                "        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( \"[WF-PREVIEW-KEEP] podglad zostaje do konca rysowania (pol: %1)\" ).arg( mWfPreviewCount );\n"
                "      }\n"
                "      return;\n"
                "    }\n"
                "  }\n"
                "\n  mImage = mJob->renderedImage();\n",
            ),
            # 5. koniec rysowania: log czasów warstw
            (
                "  mImageMapSettings = mJob->mapSettings();\n  clearPreviews();\n\n  // now we are in a slot called from mJob",
                "  mImageMapSettings = mJob->mapSettings();\n  clearPreviews();\n"
                "\n"
                "  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-LOG] — czas widoku i najwolniejsze warstwy.\n"
                "  // Wskaźniki warstw sprawdzamy na liście projektu, zanim po nie sięgniemy.\n"
                "  if ( wfPreviewLog().isInfoEnabled() )\n"
                "  {\n"
                "    QgsProject *wfProject = mMapSettings->project() ? mMapSettings->project() : QgsProject::instance();\n"
                "    const QList<QgsMapLayer *> projectLayers = wfProject->mapLayers().values();\n"
                "    const QHash<QgsMapLayer *, int> times = mJob->perLayerRenderingTime();\n"
                "    QList<QPair<int, QString>> sorted;\n"
                "    for ( auto it = times.constBegin(); it != times.constEnd(); ++it )\n"
                "    {\n"
                "      if ( it.key() && projectLayers.contains( it.key() ) )\n"
                "        sorted << qMakePair( it.value(), it.key()->name() );\n"
                "    }\n"
                "    std::sort( sorted.begin(), sorted.end(), []( const QPair<int, QString> &a, const QPair<int, QString> &b ) { return a.first > b.first; } );\n"
                "    QStringList parts;\n"
                "    for ( int i = 0; i < sorted.size() && i < 8; ++i )\n"
                "      parts << QStringLiteral( \"%1=%2ms\" ).arg( sorted.at( i ).second ).arg( sorted.at( i ).first );\n"
                "    qCInfo( wfPreviewLog ).noquote() << QStringLiteral( \"[WF-PREVIEW-LOG] widok %1 ms; warstwy: %2\" )\n"
                "                                          .arg( mJobTimer.isValid() ? mJobTimer.elapsed() : -1 )\n"
                "                                          .arg( parts.join( QStringLiteral( \", \" ) ) );\n"
                "  }\n"
                "\n  // now we are in a slot called from mJob",
            ),
            # 6. licznik pól podglądu: zerowanie
            (
                "void QgsQuickMapCanvasMap::clearPreviews()\n{\n  mPreviewImages.clear();\n",
                "void QgsQuickMapCanvasMap::clearPreviews()\n{\n  mPreviewImages.clear();\n"
                "  mWfPreviewCount = 0; // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP]\n",
            ),
            # 7. etykiety w podglądzie
            (
                "\n  jobSettings.setFlag( Qgis::MapSettingsFlag::DrawLabeling, false );\n",
                "\n  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-LABELS] — było zawsze false: etykiety\n"
                "  // dochodziły dopiero po pełnym przerysowaniu. Na łączeniach pól etykieta może\n"
                "  // chwilowo się powtórzyć albo urwać — do końca rysowania nowego widoku.\n"
                "  if ( !mWfPreviewLabels )\n"
                "    jobSettings.setFlag( Qgis::MapSettingsFlag::DrawLabeling, false );\n",
            ),
            # 8. zegar pola podglądu
            (
                "  connect( job, &QgsMapRendererJob::finished, this, &QgsQuickMapCanvasMap::previewJobFinished );\n  job->start();\n",
                "  connect( job, &QgsMapRendererJob::finished, this, &QgsQuickMapCanvasMap::previewJobFinished );\n"
                "  job->setProperty( \"wfStartMs\", QDateTime::currentMSecsSinceEpoch() ); // [WF-PREVIEW-LOG]\n"
                "  job->start();\n",
            ),
            # 9. pole gotowe: licznik i log
            (
                "\n  mPreviewImages.insert( quadrant, job->renderedImage() );\n",
                "\n  mPreviewImages.insert( quadrant, job->renderedImage() );\n"
                "  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LOG]\n"
                "  ++mWfPreviewCount;\n"
                "  qCInfo( wfPreviewLog ).noquote() << QStringLiteral( \"[WF-PREVIEW-LOG] pole %1 gotowe: %2 ms (%3/%4)\" )\n"
                "                                        .arg( quadrant )\n"
                "                                        .arg( QDateTime::currentMSecsSinceEpoch() - job->property( \"wfStartMs\" ).toLongLong() )\n"
                "                                        .arg( mWfPreviewCount )\n"
                "                                        .arg( mPreviewJobsQuadrants.size() );\n",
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
            print(f"STOP: {path} ma md5 {current}, oczekiwane {spec['md5_before']}. Nie nadpisuję cudzej pracy.")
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
        lines = text.count("\n")
        print(f"{name}: {current} -> {md5(out)} ({len(spec['edits'])} zmian, {lines} linii)")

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
