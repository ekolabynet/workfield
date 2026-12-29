#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — podkład OSM z pliku kafli w katalogu projektu [WF-OSM-OFFLINE].

Pomiar 29.12: OSM z sieci w nowym miejscu ok. 2,5 raza wolniej niż z pamięci podręcznej
(×4: 1,10 s wobec 0,45 s), rano 13 s na widok. W terenie sieci często nie ma.

  src/core/utils/narzedziaprojektu.cpp — ensureOsmVectorBasemap:
    • szuka KAFLE_*.mbtiles (kafle wektorowe, format pbf) w katalogu projektu
      i w podkatalogu „kafle”; przy kilku — ostatni po nazwie (data w nazwie);
    • istniejący podkład przechodzi na plik (ten sam styl i ta sama warstwa);
      nowy podkład powstaje z pliku także bez sieci;
    • gdy pliku już nie ma — wraca do kafli z sieci (jeśli jest sieć);
    • log „[WF-OSM-OFFLINE]”: plik, MB, poziomy, zasięg.
  src/app/qml/QgisMobileapp.qml — po zmianie źródła projekt jest zapisywany
    (jak po dodaniu podkładu), jeśli nie miał niezapisanych zmian.

Sprawdzone w PyQGIS 3.34: setDataSource xyz → mbtiles zachowuje styl, identyfikator i
właściwość wfg/basemap; projekt zapisuje ścieżkę względną; powrót do sieci działa.

Domyślnie PRÓBA; zapis: --zapisz; test: --katalog <dir> (pliki obok siebie).
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_osm_offline.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
FILES = [
    ("src/core/utils/narzedziaprojektu.cpp", "9cadd6c3c733379f7b92c0b2a739bdc5", "6021f33e46830acb2ecc3b924950df65", [('#include <qgsvectortilerenderer.h>      // [WF-OSM-VECTOR]\n', '#include <qgsvectortilerenderer.h>      // [WF-OSM-VECTOR]\n#include <qgsmbtiles.h>                 // [WF-OSM-OFFLINE]\n'), ('    cached = tileTemplate;\n    age.start();\n    return cached;\n  }\n} // namespace\n', '    cached = tileTemplate;\n    age.start();\n    return cached;\n  }\n\n  //! WorkFieldGIS 29.12.2026 [WF-OSM-OFFLINE] — kafle wektorowe OSM zapisane w katalogu\n  //! projektu (wtyczka Urban, zakładka „Kafle OSM”: KAFLE_<źródło>_<data>_<obszar>.mbtiles),\n  //! także w podkatalogu „kafle”. Tylko format pbf (kafle wektorowe). Przy kilku plikach\n  //! wygrywa ostatni po nazwie — nazwa niesie datę pobrania. Pomiar 29.12: OSM z sieci\n  //! w nowym miejscu ok. 2,5 raza wolniejszy niż z pamięci podręcznej, rano 13 s na widok.\n  QString osmLocalMbtiles( const QString &projectDir )\n  {\n    if ( projectDir.isEmpty() )\n      return QString();\n    QStringList candidates;\n    const QStringList folders = { projectDir, projectDir + QStringLiteral( "/kafle" ) };\n    for ( const QString &folder : folders )\n    {\n      const QDir dir( folder );\n      const QStringList names = dir.entryList( QStringList() << QStringLiteral( "KAFLE_*.mbtiles" ), QDir::Files, QDir::Name );\n      for ( const QString &name : names )\n        candidates << dir.filePath( name );\n    }\n    std::sort( candidates.begin(), candidates.end(), []( const QString &a, const QString &b ) { return QFileInfo( a ).fileName() > QFileInfo( b ).fileName(); } );\n    for ( const QString &path : std::as_const( candidates ) )\n    {\n      QgsMbTiles mbtiles( path );\n      if ( !mbtiles.open() )\n      {\n        QgsMessageLog::logMessage( QStringLiteral( "[WF-OSM-OFFLINE] pomijam %1: plik się nie otwiera" ).arg( path ), QStringLiteral( "WorkField" ), Qgis::MessageLevel::Warning );\n        continue;\n      }\n      const QString format = mbtiles.metadataValue( QStringLiteral( "format" ) );\n      if ( format == QLatin1String( "pbf" ) )\n        return path;\n      QgsMessageLog::logMessage( QStringLiteral( "[WF-OSM-OFFLINE] pomijam %1: to nie są kafle wektorowe (format: %2)" ).arg( path, format ), QStringLiteral( "WorkField" ), Qgis::MessageLevel::Warning );\n    }\n    return QString();\n  }\n\n  //! [WF-OSM-OFFLINE] opis pliku kafli do logu: rozmiar, poziomy, zasięg\n  QString osmMbtilesInfo( const QString &path )\n  {\n    QgsMbTiles mbtiles( path );\n    const bool opened = mbtiles.open();\n    return QStringLiteral( "%1, %2 MB, poziomy %3-%4, zasieg %5" )\n      .arg( QFileInfo( path ).fileName() )\n      .arg( QFileInfo( path ).size() / ( 1024.0 * 1024.0 ), 0, \'f\', 1 )\n      .arg( opened ? mbtiles.metadataValue( QStringLiteral( "minzoom" ) ) : QStringLiteral( "?" ) )\n      .arg( opened ? mbtiles.metadataValue( QStringLiteral( "maxzoom" ) ) : QStringLiteral( "?" ) )\n      .arg( opened ? mbtiles.metadataValue( QStringLiteral( "bounds" ) ) : QStringLiteral( "?" ) );\n  }\n} // namespace\n'), ('  if ( !layer )\n  {\n    QString error;\n    const QString tileTemplate = osmTileTemplate( &error );\n    if ( tileTemplate.isEmpty() )\n    {', '  // WorkFieldGIS 29.12.2026 [WF-OSM-OFFLINE] — plik kafli w katalogu projektu ma\n  // pierwszeństwo przed siecią; nowy podkład powstaje z pliku także bez sieci.\n  const QString osmLocalPath = osmLocalMbtiles( QFileInfo( project->fileName() ).absolutePath() );\n  result.insert( QStringLiteral( "sourceChanged" ), false );\n\n  if ( !layer )\n  {\n    QString error;\n    const QString tileTemplate = osmLocalPath.isEmpty() ? osmTileTemplate( &error ) : QString();\n    if ( osmLocalPath.isEmpty() && tileTemplate.isEmpty() )\n    {'), ('    QgsDataSourceUri uri;\n    uri.setParam( QStringLiteral( "type" ), QStringLiteral( "xyz" ) );\n    uri.setParam( QStringLiteral( "url" ), tileTemplate );\n    uri.setParam( QStringLiteral( "zmin" ), QStringLiteral( "0" ) );\n    uri.setParam( QStringLiteral( "zmax" ), QStringLiteral( "14" ) );\n', '    QgsDataSourceUri uri;\n    if ( !osmLocalPath.isEmpty() )\n    {\n      // [WF-OSM-OFFLINE]\n      uri.setParam( QStringLiteral( "type" ), QStringLiteral( "mbtiles" ) );\n      uri.setParam( QStringLiteral( "url" ), osmLocalPath );\n    }\n    else\n    {\n      uri.setParam( QStringLiteral( "type" ), QStringLiteral( "xyz" ) );\n      uri.setParam( QStringLiteral( "url" ), tileTemplate );\n      uri.setParam( QStringLiteral( "zmin" ), QStringLiteral( "0" ) );\n      uri.setParam( QStringLiteral( "zmax" ), QStringLiteral( "14" ) );\n    }\n'), ('tr( "Podkład OpenStreetMap (wektorowy) nie powstał: nieprawidłowe źródło %1." ).arg( tileTemplate )', 'tr( "Podkład OpenStreetMap (wektorowy) nie powstał: nieprawidłowe źródło %1." ).arg( osmLocalPath.isEmpty() ? tileTemplate : osmLocalPath )'), ('  // Zawsze na samym dole legendy (ostatni węzeł korzenia, także spoza grup).\n', '  // WorkFieldGIS 29.12.2026 [WF-OSM-OFFLINE] — istniejący podkład: gdy w katalogu projektu\n  // jest plik kafli, warstwa przechodzi na niego (ten sam styl, ta sama warstwa w legendzie);\n  // gdy pliku już nie ma, wraca do kafli z sieci (jeśli jest sieć).\n  {\n    const bool isLocal = layer->providerType() == QLatin1String( "mbtilesvectortiles" );\n    QgsDataSourceUri currentUri;\n    currentUri.setEncodedUri( layer->source() );\n    const QString currentPath = currentUri.param( QStringLiteral( "url" ) );\n    if ( !osmLocalPath.isEmpty() && ( !isLocal || QFileInfo( currentPath ).canonicalFilePath() != QFileInfo( osmLocalPath ).canonicalFilePath() ) )\n    {\n      QgsDataSourceUri localUri;\n      localUri.setParam( QStringLiteral( "type" ), QStringLiteral( "mbtiles" ) );\n      localUri.setParam( QStringLiteral( "url" ), osmLocalPath );\n      layer->setDataSource( QString::fromUtf8( localUri.encodedUri() ), layer->name(), QStringLiteral( "mbtilesvectortiles" ) );\n      result.insert( QStringLiteral( "sourceChanged" ), true );\n      const QString line = QStringLiteral( "[WF-OSM-OFFLINE] podkład z pliku: %1; warstwa poprawna: %2" ).arg( osmMbtilesInfo( osmLocalPath ), layer->isValid() ? QStringLiteral( "tak" ) : QStringLiteral( "NIE" ) );\n      QgsMessageLog::logMessage( line, QStringLiteral( "WorkField" ), Qgis::MessageLevel::Info );\n      qInfo().noquote() << "WorkField" << line;\n    }\n    else if ( osmLocalPath.isEmpty() && isLocal && !QFileInfo::exists( currentPath ) )\n    {\n      QString error;\n      const QString tileTemplate = osmTileTemplate( &error );\n      if ( !tileTemplate.isEmpty() )\n      {\n        QgsDataSourceUri onlineUri;\n        onlineUri.setParam( QStringLiteral( "type" ), QStringLiteral( "xyz" ) );\n        onlineUri.setParam( QStringLiteral( "url" ), tileTemplate );\n        onlineUri.setParam( QStringLiteral( "zmin" ), QStringLiteral( "0" ) );\n        onlineUri.setParam( QStringLiteral( "zmax" ), QStringLiteral( "14" ) );\n        layer->setDataSource( QString::fromUtf8( onlineUri.encodedUri() ), layer->name(), QStringLiteral( "xyzvectortiles" ) );\n        result.insert( QStringLiteral( "sourceChanged" ), true );\n        const QString line = QStringLiteral( "[WF-OSM-OFFLINE] pliku %1 już nie ma — podkład z sieci" ).arg( currentPath );\n        QgsMessageLog::logMessage( line, QStringLiteral( "WorkField" ), Qgis::MessageLevel::Info );\n        qInfo().noquote() << "WorkField" << line;\n      }\n      else\n      {\n        QgsMessageLog::logMessage( QStringLiteral( "[WF-OSM-OFFLINE] pliku %1 już nie ma, a sieci brak (%2) — podkład zostaje bez zmian" ).arg( currentPath, error ),\n                                   QStringLiteral( "WorkField" ), Qgis::MessageLevel::Warning );\n      }\n    }\n    else if ( isLocal )\n    {\n      qInfo().noquote() << "WorkField [WF-OSM-OFFLINE] podkład z pliku:" << osmMbtilesInfo( currentPath );\n    }\n  }\n\n  // Zawsze na samym dole legendy (ostatni węzeł korzenia, także spoza grup).\n')]),
    ("src/app/qml/QgisMobileapp.qml", "d652bf79d45a54e5d860b93de8bc7039", "fd9af52859f78d576240bb5ec5488d39", [('          const basemapChanged = basemap.dodano || basemap.przeniesiono;\n', '          // [WF-OSM-OFFLINE] 29.12.2026 — zmiana źródła (plik kafli / sieć) też jest zapisywana\n          const basemapChanged = basemap.dodano || basemap.przeniesiono || basemap.sourceChanged === true;\n')]),
]


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    test_dir = Path(args[args.index("--katalog") + 1]) if "--katalog" in args else None
    plans = []
    done = 0
    for rel, before, after, edits in FILES:
        path = (test_dir / Path(rel).name) if test_dir else (REPO / rel)
        if not path.is_file():
            print(f"STOP: brak pliku {path}")
            return 1
        data = path.read_bytes()
        cur = md5(data)
        if cur == after:
            print(f"JUŻ ZAINSTALOWANE: {path}")
            done += 1
            continue
        if cur != before:
            print(f"STOP: {path} ma md5 {cur}, oczekiwane {before}. Nie nadpisuję cudzej pracy.")
            return 1
        text = data.decode("utf-8")
        for n, (old, new) in enumerate(edits, 1):
            c = text.count(old)
            if c != 1:
                print(f"STOP: {path.name}, zmiana {n}: kotwica występuje {c} razy (ma być 1).")
                return 1
            text = text.replace(old, new, 1)
        out = text.encode("utf-8")
        if md5(out) != after:
            print(f"STOP: {path.name}: wynik ma md5 {md5(out)}, oczekiwane {after} — nic nie zapisuję.")
            return 1
        plans.append((path, out))
        print(f"{path.name}: {cur} -> {after} ({len(edits)} zmian)")
    if done == len(FILES):
        return 0
    if done:
        print("STOP: tylko część plików jest zmieniona — sprawdź stan ręcznie.")
        return 1
    if "--zapisz" not in args:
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
