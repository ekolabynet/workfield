#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — pomiar dużego obszaru [WF-RENDER-TEST] (na v5).

Pytanie Piotra 15:27: czy nie narysować od razu większego obszaru wokół ekranu?
Pomiar: obszar N razy szerszy i wyższy od ekranu (N×N ekranów), te same warstwy, skala
i rozdzielczość co widok; czas, rozmiar obrazu, pamięć procesu (VmRSS, szczyt VmHWM),
czas każdej warstwy. Wynik tylko w logu „workfield.preview”.

Wyzwalacz: plik wf_render_test.txt w katalogu projektu z mnożnikami, np. „2,3,4,6,8”.
Po starcie plik zmienia nazwę na wf_render_test_done_<czas>.txt (test idzie raz).
Obraz ponad 600 MB jest pomijany (zabezpieczenie przed zabiciem aplikacji).

Zmienia tylko qgsquickmapcanvasmap.cpp. Domyślnie PRÓBA; zapis: --zapisz; test: --katalog <dir>.
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_test_duzego_obszaru.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
REL_DIR = Path("src/core/qgsquick")
NAME = "qgsquickmapcanvasmap.cpp"
MD5_BEFORE = "ce0a49e6ebb307e9a24059f13e7ca5d1"
MD5_AFTER = "a71cea02d019ea78bc08e7bc3fffabbc"
H_NAME = "qgsquickmapcanvasmap.h"
H_MD5 = "12f52445300f6792b568f99ff35062af"

EDITS = [('#include <QDateTime>\n', '#include <QDateTime>\n#include <QFile>\n#include <QFileInfo>\n'), ('Q_LOGGING_CATEGORY( wfPreviewLog, "workfield.preview" )\n', 'Q_LOGGING_CATEGORY( wfPreviewLog, "workfield.preview" )\n\n// WorkFieldGIS 29.12.2026 [WF-RENDER-TEST] — pomiar: ile czasu i pamięci kosztuje narysowanie\n// obszaru N razy szerszego i wyższego od ekranu (N×N ekranów), z tymi samymi warstwami,\n// skalą i rozdzielczością co widok. Wyzwalacz: plik wf_render_test.txt w katalogu projektu\n// (np. „2,3,4,6,8”); po uruchomieniu zmienia nazwę na wf_render_test_done_<czas>.txt.\n// Kolejne rysowania idą po sobie, w tle; wynik tylko w logu „workfield.preview”.\nnamespace\n{\n  long wfProcStatusKb( const char *key )\n  {\n    QFile f( QStringLiteral( "/proc/self/status" ) );\n    if ( !f.open( QIODevice::ReadOnly ) )\n      return -1;\n    const QList<QByteArray> lines = f.readAll().split( \'\\n\' );\n    for ( const QByteArray &line : lines )\n    {\n      if ( line.startsWith( key ) )\n        return line.mid( static_cast<int>( qstrlen( key ) ) ).trimmed().split( \' \' ).value( 0 ).toLong();\n    }\n    return -1;\n  }\n\n  void wfRunRenderTest( const QgsMapSettings &base, QList<double> factors )\n  {\n    if ( factors.isEmpty() )\n    {\n      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] koniec; RSS %1 MB, szczyt procesu %2 MB" )\n                                            .arg( wfProcStatusKb( "VmRSS:" ) / 1024 )\n                                            .arg( wfProcStatusKb( "VmHWM:" ) / 1024 );\n      return;\n    }\n    const double factor = factors.takeFirst();\n    QgsMapSettings settings = base;\n    const QSize baseSize = base.outputSize();\n    settings.setOutputSize( QSize( qRound( baseSize.width() * factor ), qRound( baseSize.height() * factor ) ) );\n    QgsRectangle extent = base.extent();\n    extent.scale( factor );\n    settings.setExtent( extent );\n    const QSize devSize = settings.deviceOutputSize();\n    const qint64 imageBytes = static_cast<qint64>( devSize.width() ) * devSize.height() * 4;\n    if ( devSize.width() > 20000 || devSize.height() > 20000 || imageBytes > 600LL * 1024 * 1024 )\n    {\n      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] x%1 pominiete: obraz %2 x %3 px = %4 MB (limit testu 600 MB)" )\n                                            .arg( factor )\n                                            .arg( devSize.width() )\n                                            .arg( devSize.height() )\n                                            .arg( imageBytes / ( 1024 * 1024 ) );\n      wfRunRenderTest( base, factors );\n      return;\n    }\n    const long rssBefore = wfProcStatusKb( "VmRSS:" );\n    const long hwmBefore = wfProcStatusKb( "VmHWM:" );\n    QgsMapRendererParallelJob *job = new QgsMapRendererParallelJob( settings );\n    const qint64 startMs = QDateTime::currentMSecsSinceEpoch();\n    QObject::connect( job, &QgsMapRendererJob::finished, job, [job, base, factors, factor, devSize, imageBytes, rssBefore, hwmBefore, startMs]() {\n      QImage image = job->renderedImage();\n      const long rssAfter = wfProcStatusKb( "VmRSS:" );\n      const long hwmAfter = wfProcStatusKb( "VmHWM:" );\n      QgsProject *project = QgsProject::instance();\n      const QList<QgsMapLayer *> projectLayers = project->mapLayers().values();\n      const QHash<QgsMapLayer *, int> times = job->perLayerRenderingTime();\n      QStringList parts;\n      for ( auto it = times.constBegin(); it != times.constEnd(); ++it )\n      {\n        if ( it.key() && projectLayers.contains( it.key() ) )\n          parts << QStringLiteral( "%1=%2ms" ).arg( it.key()->name() ).arg( it.value() );\n      }\n      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] x%1 (%2 ekranow): %3 x %4 px, obraz %5 MB, czas %6 ms, RSS %7 -> %8 MB, szczyt %9 -> %10 MB, obraz pusty: %11; warstwy: %12" )\n                                            .arg( factor )\n                                            .arg( factor * factor )\n                                            .arg( devSize.width() )\n                                            .arg( devSize.height() )\n                                            .arg( imageBytes / ( 1024 * 1024 ) )\n                                            .arg( QDateTime::currentMSecsSinceEpoch() - startMs )\n                                            .arg( rssBefore / 1024 )\n                                            .arg( rssAfter / 1024 )\n                                            .arg( hwmBefore / 1024 )\n                                            .arg( hwmAfter / 1024 )\n                                            .arg( image.isNull() ? QStringLiteral( "TAK" ) : QStringLiteral( "nie" ) )\n                                            .arg( parts.join( QStringLiteral( ", " ) ) );\n      image = QImage();\n      job->deleteLater();\n      QTimer::singleShot( 500, [base, factors]() { wfRunRenderTest( base, factors ); } );\n    } );\n    job->start();\n  }\n} // namespace\n'), ('  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-ORDER] — pola podglądu najpierw w kierunku\n', '  // WorkFieldGIS 29.12.2026 [WF-RENDER-TEST] — wyzwalacz pomiaru (plik w katalogu projektu)\n  {\n    QgsProject *wfTestProject = mMapSettings->project() ? mMapSettings->project() : QgsProject::instance();\n    const QString wfHome = wfTestProject->homePath();\n    const QString wfTrigger = wfHome + QStringLiteral( "/wf_render_test.txt" );\n    static QDateTime wfLastTrigger;\n    if ( !wfHome.isEmpty() && QFileInfo::exists( wfTrigger ) && QFileInfo( wfTrigger ).lastModified() != wfLastTrigger )\n    {\n      wfLastTrigger = QFileInfo( wfTrigger ).lastModified();\n      QString spec;\n      QFile triggerFile( wfTrigger );\n      if ( triggerFile.open( QIODevice::ReadOnly ) )\n        spec = QString::fromUtf8( triggerFile.readAll() ).trimmed();\n      triggerFile.close();\n      QFile::rename( wfTrigger, wfHome + QStringLiteral( "/wf_render_test_done_%1.txt" ).arg( QDateTime::currentDateTime().toString( QStringLiteral( "yyyyMMdd_HHmmss" ) ) ) );\n      QList<double> factors;\n      const QStringList tokens = spec.split( QRegularExpression( QStringLiteral( "[,;\\\\s]+" ) ), Qt::SkipEmptyParts );\n      for ( const QString &token : tokens )\n      {\n        bool ok = false;\n        const double value = token.toDouble( &ok );\n        if ( ok && value >= 1.0 && value <= 12.0 )\n          factors << value;\n      }\n      if ( factors.isEmpty() )\n        factors = { 2, 3, 4, 6, 8 };\n      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] start: ekran %1 x %2 px, skala 1:%3, RSS %4 MB, szczyt %5 MB, mnozniki %6" )\n                                            .arg( mImageMapSettings.deviceOutputSize().width() )\n                                            .arg( mImageMapSettings.deviceOutputSize().height() )\n                                            .arg( qRound( mImageMapSettings.scale() ) )\n                                            .arg( wfProcStatusKb( "VmRSS:" ) / 1024 )\n                                            .arg( wfProcStatusKb( "VmHWM:" ) / 1024 )\n                                            .arg( spec.isEmpty() ? QStringLiteral( "2,3,4,6,8" ) : spec );\n      wfRunRenderTest( mImageMapSettings, factors );\n    }\n  }\n\n  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-ORDER] — pola podglądu najpierw w kierunku\n'), ('#include <QSettings>\n', '#include <QSettings>\n#include <QRegularExpression>\n')]


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    base = REPO / REL_DIR
    if "--katalog" in args:
        base = Path(args[args.index("--katalog") + 1])
    path = base / NAME
    hpath = base / H_NAME
    for p in (path, hpath):
        if not p.is_file():
            print(f"STOP: brak pliku {p}")
            return 1
    hcur = md5(hpath.read_bytes())
    if hcur != H_MD5:
        print(f"STOP: {hpath} ma md5 {hcur}, oczekiwane {H_MD5} (stan po v2).")
        return 1
    data = path.read_bytes()
    current = md5(data)
    if current == MD5_AFTER:
        print(f"JUŻ ZAINSTALOWANE: {path}")
        return 0
    if current != MD5_BEFORE:
        print(f"STOP: {path} ma md5 {current}, oczekiwane {MD5_BEFORE} (stan po v5). Nie nadpisuję cudzej pracy.")
        return 1
    text = data.decode("utf-8")
    for number, (old, new) in enumerate(EDITS, 1):
        count = text.count(old)
        if count != 1:
            print(f"STOP: zmiana {number}: kotwica występuje {count} razy (ma być 1).")
            return 1
        text = text.replace(old, new, 1)
    out = text.encode("utf-8")
    print(f"{NAME}: {current} -> {md5(out)} ({len(EDITS)} zmiany, {text.count(chr(10))} linii)")
    if md5(out) != MD5_AFTER:
        print("STOP: wynik ma inne md5 niż oczekiwane — nic nie zapisuję.")
        return 1
    if "--zapisz" not in args:
        print("PRÓBA zakończona — nic nie zapisano. Zapis: --zapisz")
        return 0
    backup = path.with_name(f"{NAME}.przed_{time.strftime('%Y%m%d_%H%M%S')}")
    shutil.copy2(path, backup)
    path.write_bytes(out)
    print(f"ZAPISANO {path} (kopia: {backup.name})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
