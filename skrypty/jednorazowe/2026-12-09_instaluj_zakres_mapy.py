#!/usr/bin/env python3
"""WorkFieldGIS 09.12.2026 — mapa przy 0,0, która się nie przesuwa [WF-EXTENT-GUARD] [WF-EXTENT-FALLBACK].

Przyczyna (claude/DIAGNOZA_mapa_zablokowana_przy_0_0_0.14.16_2026-12-09.md):
pusty projekt nie ma zakresu widoku; mapa z pustym zakresem ma środek 0,0
i każdy gest przesuwa ją o 0. Aplikacja zapisywała ten pusty zakres
w ustawieniach i odtwarzała go przy każdym starcie.

Zmiany (trzy pliki, wszystkie kotwice sprawdzane przed pierwszym zapisem):
  src/core/qfprojectinfo.cpp      — pusty albo nieskończony zakres nie jest zapisywany;
  src/app/qgismobileapp.cpp       — taki zakres nie jest odtwarzany; gdy po wczytaniu
                                    widok nadal jest pusty: zasięg danych projektu,
                                    a bez danych — Polska (EPSG:2180) w układzie mapy;
  src/app/qml/QfMainDrawer.qml    — środek nowego projektu: pozycja GNSS, potem bieżący
                                    widok, ale tylko gdy leży w Polsce.

Użycie (z katalogu repozytorium):
  python3 instaluj_zakres_mapy.py            # próba, nic nie zapisuje
  python3 instaluj_zakres_mapy.py --zapisz   # zapis (z kopią .przed_<data>)
  python3 instaluj_zakres_mapy.py --repo <katalog>   # inne repozytorium (test)
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

# ---------------------------------------------------------------- qfprojectinfo.cpp
PI_OLD_1 = """
  const QgsRectangle extent = mMapSettings->extent();
  mSettings.beginGroup( QStringLiteral( "/qgis/projectInfo/%1" ).arg( mFilePath ) );
  mSettings.setValue( QStringLiteral( "extent" ),"""
PI_NEW_1 = """
  const QgsRectangle extent = mMapSettings->extent();
  // WorkFieldGIS 09.12.2026 [WF-EXTENT-GUARD] — pusty albo nieskończony zakres
  // (pusty projekt: środek 0,0, gest przesuwa o 0) ani zerowej szerokości nie trafia do ustawień.
  // Zapisany wracał przy każdym starcie i mapa zostawała martwa na stałe.
  if ( extent.isEmpty() || !extent.isFinite() || extent.width() <= 0.0 || extent.height() <= 0.0 )
    return;
  mSettings.beginGroup( QStringLiteral( "/qgis/projectInfo/%1" ).arg( mFilePath ) );
  mSettings.setValue( QStringLiteral( "extent" ),"""

# ---------------------------------------------------------------- qgismobileapp.cpp
APP_OLD_1 = """
  if ( parts.size() == 4 )
  {
    extent.setXMinimum( parts[0].toDouble() );
    extent.setXMaximum( parts[1].toDouble() );
    extent.setYMinimum( parts[2].toDouble() );
    extent.setYMaximum( parts[3].toDouble() );
    mMapCanvas->mapSettings()->setExtent( extent );
  }
  else if ( !extent.isNull() )"""
APP_NEW_1 = """
  // WorkFieldGIS 09.12.2026 [WF-EXTENT-GUARD] — zapisany zakres pusty albo
  // nieskończony (np. 0|0|0|0 z pustego projektu) jest pomijany: odtworzony
  // dawał mapę przy 0,0, której nie dało się przesunąć ani powiększyć.
  QgsRectangle restoredExtent;
  if ( parts.size() == 4 )
  {
    restoredExtent.setXMinimum( parts[0].toDouble() );
    restoredExtent.setXMaximum( parts[1].toDouble() );
    restoredExtent.setYMinimum( parts[2].toDouble() );
    restoredExtent.setYMaximum( parts[3].toDouble() );
    if ( restoredExtent.isEmpty() || !restoredExtent.isFinite() || restoredExtent.width() <= 0.0 || restoredExtent.height() <= 0.0 )
    {
      const QString text = QStringLiteral( "WorkField [WF-EXTENT-GUARD]: zapisany zakres mapy pominięty (%1)" ).arg( parts.join( '|' ).left( 120 ) );
      QgsMessageLog::logMessage( text, QStringLiteral( "WorkField" ), Qgis::Warning );
      qInfo( "%s", qPrintable( text ) ); // logcat
    }
  }
  if ( parts.size() == 4 && !restoredExtent.isEmpty() && restoredExtent.isFinite() && restoredExtent.width() > 0.0 && restoredExtent.height() > 0.0 )
  {
    extent = restoredExtent;
    mMapCanvas->mapSettings()->setExtent( extent );
  }
  else if ( !extent.isNull() )"""

APP_OLD_2 = """
    // Add a bit of buffer so datasets don't touch the very edge of the map on the screen
    mMapCanvas->mapSettings()->setExtent( extent.buffered( extent.width() * 0.02 ) );
  }

  QfProjectInfo::restoreSettings( mProjectFilePath, mProject, mMapCanvas, mFlatLayerTree );"""
APP_NEW_2 = """
    // Add a bit of buffer so datasets don't touch the very edge of the map on the screen
    mMapCanvas->mapSettings()->setExtent( extent.buffered( extent.width() * 0.02 ) );
  }

  // WorkFieldGIS 09.12.2026 [WF-EXTENT-FALLBACK] — projekt bez widoku mapy (pusty
  // projekt z createBlankProject nie ma <mapcanvas>, a fullExtent() pustego projektu
  // to Null). Mapa z pustym zakresem stoi przy 0,0 i gest przesuwa ją o 0
  // (zmierzone, QGIS 3.34). Widok: zasięg danych projektu bez podkładów, a bez
  // danych — Polska. Nowy projekt z szuflady ustawia potem widok na GNSS.
  {
    const QgsRectangle current = mMapCanvas->mapSettings()->extent();
    if ( current.isEmpty() || !current.isFinite() || current.width() <= 0.0 || current.height() <= 0.0 )
    {
      const QgsCoordinateReferenceSystem mapCrs = mMapCanvas->mapSettings()->destinationCrs();
      QgsRectangle fallback;
      QString source = QStringLiteral( "dane projektu" );
      const QMap<QString, QgsMapLayer *> projectLayers = mProject->mapLayers();
      for ( QgsMapLayer *layer : projectLayers )
      {
        if ( !layer || layer->type() == Qgis::LayerType::VectorTile || layer->providerType() == QLatin1String( "wms" ) )
          continue;
        const QgsRectangle layerExtent = layer->extent();
        if ( layerExtent.isNull() || !layerExtent.isFinite() )
          continue;
        try
        {
          const QgsCoordinateTransform transform( layer->crs(), mapCrs, mProject->transformContext() );
          const QgsRectangle mapped = transform.transformBoundingBox( layerExtent );
          if ( mapped.isNull() || !mapped.isFinite() )
            continue;
          if ( fallback.isNull() )
            fallback = mapped;
          else
            fallback.combineExtentWith( mapped );
        }
        catch ( const QgsCsException & )
        {
        }
      }
      if ( fallback.isNull() || !fallback.isFinite() )
      {
        // Polska w EPSG:2180, z zapasem
        source = QStringLiteral( "Polska" );
        fallback = QgsRectangle( 170000, 130000, 870000, 790000 );
        if ( mapCrs.isValid() )
        {
          try
          {
            const QgsCoordinateTransform transform( QgsCoordinateReferenceSystem( QStringLiteral( "EPSG:2180" ) ), mapCrs, mProject->transformContext() );
            fallback = transform.transformBoundingBox( fallback );
          }
          catch ( const QgsCsException & )
          {
          }
        }
      }
      else if ( fallback.width() == 0.0 || fallback.height() == 0.0 )
      {
        // jeden punkt albo obiekty w jednym miejscu: 100 m wokół (0,001° w stopniach)
        fallback = fallback.buffered( mapCrs.mapUnits() == Qgis::DistanceUnit::Degrees ? 0.001 : 50.0 );
      }
      fallback = fallback.buffered( fallback.width() * 0.02 );
      mMapCanvas->mapSettings()->setExtent( fallback );
      const QString text = QStringLiteral( "WorkField [WF-EXTENT-FALLBACK]: projekt bez widoku mapy — widok: %1 (%2, %3)" )
                             .arg( source, fallback.toString( 0 ), mapCrs.authid() );
      QgsMessageLog::logMessage( text, QStringLiteral( "WorkField" ), Qgis::Info );
      qInfo( "%s", qPrintable( text ) ); // logcat
    }
  }

  QfProjectInfo::restoreSettings( mProjectFilePath, mProject, mMapCanvas, mFlatLayerTree );"""

# ---------------------------------------------------------------- QfMainDrawer.qml
DR_OLD_1 = """
        const centerPoints = iface.visibleExtentPointsIn2180(dashBoard.mapSettings, 2);
        dashBoard.pendingBlankCenter = centerPoints.length > 4 ? centerPoints[4] : null;
"""
DR_NEW_1 = """
        // WorkFieldGIS 09.12.2026 [WF-EXTENT-FALLBACK] — środek nowego projektu:
        // najpierw pozycja GNSS, potem bieżący widok, ale tylko gdy leży w Polsce
        // (okno EPSG:2180 z [WF-CRS-DETECT]). Dotąd brany był sam widok — z mapy
        // zablokowanej przy 0,0 nowy projekt dziedziczył ten sam zły środek.
        let blankCenter = null;
        const pozycja = positionSource.positionInformation;
        if (positionSource.active && pozycja && pozycja.latitudeValid && pozycja.longitudeValid && isFinite(pozycja.longitude) && isFinite(pozycja.latitude)) {
          blankCenter = { "x": pozycja.longitude, "y": pozycja.latitude, "crs": "EPSG:4326" };
        } else {
          const centerPoints = iface.visibleExtentPointsIn2180(dashBoard.mapSettings, 2);
          const c2180 = centerPoints.length > 4 ? centerPoints[4] : null;
          if (c2180 && isFinite(c2180.x) && isFinite(c2180.y) && c2180.x >= 100000 && c2180.x <= 900000 && c2180.y >= 100000 && c2180.y <= 820000)
            blankCenter = { "x": c2180.x, "y": c2180.y, "crs": "EPSG:2180" };
        }
        // bez GNSS i bez dobrego widoku: cała Polska (EPSG:2180, ±350 km)
        if (!blankCenter)
          blankCenter = { "x": 520000, "y": 460000, "crs": "EPSG:2180", "span": 350000 };
        console.log("WorkField [WF-EXTENT-FALLBACK]: środek nowego projektu: " + blankCenter.crs + " " + blankCenter.x.toFixed(5) + " " + blankCenter.y.toFixed(5) + (blankCenter.span ? " (Polska — brak GNSS i widok poza Polską)" : ""));
        dashBoard.pendingBlankCenter = blankCenter;
"""
DR_OLD_2 = """
        const c = iface.transformPointToProjectCrs(dashBoard.pendingBlankCenter.x, dashBoard.pendingBlankCenter.y, "EPSG:2180");
        if (c.x !== undefined) {
          // extent oczekuje QgsRectangle - Qt.rect() daje QRectF i nie przechodzi
          mapCanvas.mapSettings.setExtentFromPoints([GeometryUtils.point(c.x - 50, c.y - 50), GeometryUtils.point(c.x + 50, c.y + 50)]);
"""
DR_NEW_2 = """
        const c = iface.transformPointToProjectCrs(dashBoard.pendingBlankCenter.x, dashBoard.pendingBlankCenter.y, dashBoard.pendingBlankCenter.crs || "EPSG:2180"); // [WF-EXTENT-FALLBACK]
        const s = dashBoard.pendingBlankCenter.span || 50; // [WF-EXTENT-FALLBACK] Polska: ±350 km
        if (c.x !== undefined) {
          // extent oczekuje QgsRectangle - Qt.rect() daje QRectF i nie przechodzi
          mapCanvas.mapSettings.setExtentFromPoints([GeometryUtils.point(c.x - s, c.y - s), GeometryUtils.point(c.x + s, c.y + s)]);
"""

FILES = [
    ("src/core/qfprojectinfo.cpp",
     "d312d3c71cd93780bb0c239773214a64", "MD5_PO_PI",
     [(PI_OLD_1, PI_NEW_1)]),
    ("src/app/qgismobileapp.cpp",
     "03e7e0ed521a0f8a6da8b453f4f052c8", "MD5_PO_APP",
     [(APP_OLD_1, APP_NEW_1), (APP_OLD_2, APP_NEW_2)]),
    ("src/app/qml/QfMainDrawer.qml",
     "b362bcd8bb63a7a392f2fb3e4286f535", "MD5_PO_DR",
     [(DR_OLD_1, DR_NEW_1), (DR_OLD_2, DR_NEW_2)]),
]
MD5_PO = {
    "MD5_PO_PI": "04e35abad3c0ba33cf816559ec82e3b3",
    "MD5_PO_APP": "a578f0ef3d6efa9213e280b1d0634264",
    "MD5_PO_DR": "ced445652fe2e476800ac7cdf896d34c",
}


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    write = "--zapisz" in args
    repo = REPO
    if "--repo" in args:
        repo = args[args.index("--repo") + 1]

    plan = []          # (path, new bytes)
    installed = 0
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
            installed += 1
            continue
        if now != md5_before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, md5_before))
            stop = True
            continue
        text = data.decode("utf-8")
        for i, (old, new) in enumerate(edits, 1):
            n = text.count(old)
            if n != 1:
                print("STOP: %s — kotwica %d występuje %d razy (ma być 1)." % (rel, i, n))
                stop = True
                break
            text = text.replace(old, new)
        else:
            out = text.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: %d zmian, md5 po zmianie %s, linii %d" % (rel, len(edits), md5(out), text.count("\n")))

    if stop:
        print("Nic nie zapisano.")
        return 1
    if not plan:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    if installed:
        print("UWAGA: część plików już zainstalowana, część nie — zapisuję brakujące.")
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
