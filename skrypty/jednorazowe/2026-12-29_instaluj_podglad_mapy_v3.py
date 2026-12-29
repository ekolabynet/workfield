#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — podgląd mapy v3 (na v2: [WF-PREVIEW-KEEP2/ORDER]).

Test 29.12 14:14: po ustawieniu północy kolejność pól działała (7,8,6,5 przy ruchu na
południe), ale podgląd prawie nigdy nie zostawał. v2 wymagała mapy bez obrotu i każdego
pola dotkniętego nawet paskiem jednego piksela.

  [WF-PREVIEW-KEEP3]  pola liczone w układzie ekranu — działa także przy obróconej mapie;
                      pasek węższy niż 3 % ekranu nie wymaga pola;
                      log decyzji: [WF-PREVIEW-KEEP] potrzebne/gotowe albo
                      [WF-PREVIEW-DROP] powód (brak pól, poza pierścieniem, skala, obrót);
  [WF-PREVIEW-ORDER]  kierunek przesunięcia także przy obróconej mapie.

Zmienia tylko qgsquickmapcanvasmap.cpp. Domyślnie PRÓBA; zapis: --zapisz; test: --katalog <dir>.
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_podglad_mapy_v3.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
REL_DIR = Path("src/core/qgsquick")
NAME = "qgsquickmapcanvasmap.cpp"
MD5_BEFORE = "75071a619100e1551c43abe024362eb9"
MD5_AFTER = "576e091a6bb59e94050bb1f1f36627e7"
H_NAME = "qgsquickmapcanvasmap.h"
H_MD5 = "12f52445300f6792b568f99ff35062af"

EDITS = [('  if ( mPreviewJobsEnabled && mWfKeepPreviewMs > 0 && mWfPreviewCount > 0 && mJobTimer.isValid() && mJobTimer.elapsed() < mWfKeepPreviewMs )\n  {\n    const QgsMapSettings &newSettings = mJob->mapSettings();\n    const QgsRectangle oldExtent = mImageMapSettings.visibleExtent();\n    const QgsRectangle ring( oldExtent.xMinimum() - oldExtent.width(), oldExtent.yMinimum() - oldExtent.height(),\n                             oldExtent.xMaximum() + oldExtent.width(), oldExtent.yMaximum() + oldExtent.height() );\n    const double scaleRatio = mImageMapSettings.scale() > 0 ? newSettings.scale() / mImageMapSettings.scale() : 0;\n    bool covered = qgsDoubleNear( newSettings.rotation(), mImageMapSettings.rotation() )\n                   && scaleRatio > 0.5 && scaleRatio < 2.0\n                   && ring.contains( newSettings.visibleExtent() );\n    if ( covered && qgsDoubleNear( mImageMapSettings.rotation(), 0.0 ) && oldExtent.width() > 0 && oldExtent.height() > 0 )\n    {\n      // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP2] — wystarczą pola, które pokrywają\n      // nowy widok. Kolumny 0..2 od zachodu, wiersze 0..2 od północy, jak w startPreviewJob.\n      const QgsRectangle ne = newSettings.visibleExtent();\n      const double w = oldExtent.width();\n      const double h = oldExtent.height();\n      const int c0 = static_cast<int>( std::floor( ( ne.xMinimum() - oldExtent.xMinimum() ) / w ) ) + 1;\n      const int c1 = static_cast<int>( std::floor( ( ne.xMaximum() - oldExtent.xMinimum() ) / w - 1e-9 ) ) + 1;\n      const int r0 = 1 - static_cast<int>( std::floor( ( ne.yMaximum() - oldExtent.yMinimum() ) / h - 1e-9 ) );\n      const int r1 = 1 - static_cast<int>( std::floor( ( ne.yMinimum() - oldExtent.yMinimum() ) / h ) );\n      for ( int r = std::max( 0, r0 ); covered && r <= std::min( 2, r1 ); ++r )\n      {\n        for ( int c = std::max( 0, c0 ); covered && c <= std::min( 2, c1 ); ++c )\n        {\n          const int q = r * 3 + c;\n          if ( q != 4 && !mWfReadyQuadrants.contains( q ) )\n            covered = false;\n        }\n      }\n    }\n    else\n    {\n      covered = covered && mWfPreviewCount >= mPreviewJobsQuadrants.size();\n    }\n    if ( covered )\n    {\n      if ( !mWfKeepLogged )\n      {\n        mWfKeepLogged = true;\n        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-KEEP] podglad zostaje do konca rysowania (pol: %1)" ).arg( mWfPreviewCount );\n      }\n      return;\n    }\n  }\n', '  if ( mPreviewJobsEnabled && mWfKeepPreviewMs > 0 && mJobTimer.isValid() && mJobTimer.elapsed() < mWfKeepPreviewMs )\n  {\n    // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP3] — pola liczone w układzie ekranu, tak jak\n    // układa je startPreviewJob, więc także dla obróconej mapy (v2 wyłączała się przy\n    // każdym obrocie). Pasek węższy niż 3 % ekranu przy krawędzi nie wymaga pola —\n    // przesunięcie palcem zawsze trochę zbacza w bok. Decyzja trafia do logu raz na rysowanie.\n    const QgsMapSettings &newSettings = mJob->mapSettings();\n    const double scaleRatio = mImageMapSettings.scale() > 0 ? newSettings.scale() / mImageMapSettings.scale() : 0;\n    bool covered = true;\n    QString reason;\n    QStringList neededList;\n    if ( mWfPreviewCount == 0 )\n    {\n      covered = false;\n      reason = QStringLiteral( "brak gotowych pol" );\n    }\n    else if ( std::abs( newSettings.rotation() - mImageMapSettings.rotation() ) > 0.01 )\n    {\n      covered = false;\n      reason = QStringLiteral( "zmieniony obrot" );\n    }\n    else if ( scaleRatio <= 0.5 || scaleRatio >= 2.0 )\n    {\n      covered = false;\n      reason = QStringLiteral( "skala x%1" ).arg( scaleRatio, 0, \'f\', 2 );\n    }\n    else\n    {\n      const double wfSliver = 0.03;\n      QgsMapSettings oldUnrotated = mImageMapSettings;\n      oldUnrotated.setRotation( 0 );\n      const QgsRectangle oldRect = oldUnrotated.visibleExtent();\n      const double W = oldRect.width();\n      const double H = oldRect.height();\n      const QgsPointXY oldCenter = oldRect.center();\n      const QgsPointXY newCenter = newSettings.visibleExtent().center();\n      const double rad = mImageMapSettings.rotation() * M_PI / 180.0;\n      const double ddx = newCenter.x() - oldCenter.x();\n      const double ddy = newCenter.y() - oldCenter.y();\n      const double u = ddx * std::cos( rad ) + ddy * std::sin( rad );\n      const double v = -ddx * std::sin( rad ) + ddy * std::cos( rad );\n      const double hw = 0.5 * W * scaleRatio - wfSliver * W;\n      const double hh = 0.5 * H * scaleRatio - wfSliver * H;\n      if ( W <= 0 || H <= 0 )\n      {\n        covered = false;\n        reason = QStringLiteral( "pusty zasieg" );\n      }\n      else\n      {\n        const int c0 = static_cast<int>( std::floor( ( u - hw ) / W + 0.5 ) ) + 1;\n        const int c1 = static_cast<int>( std::floor( ( u + hw ) / W + 0.5 ) ) + 1;\n        const int r0 = 1 - static_cast<int>( std::floor( ( v + hh ) / H + 0.5 ) );\n        const int r1 = 1 - static_cast<int>( std::floor( ( v - hh ) / H + 0.5 ) );\n        if ( c0 < 0 || c1 > 2 || r0 < 0 || r1 > 2 )\n        {\n          covered = false;\n          reason = QStringLiteral( "poza pierscieniem (przesuniecie %1 x %2 ekranu)" ).arg( u / W, 0, \'f\', 2 ).arg( v / H, 0, \'f\', 2 );\n        }\n        else\n        {\n          QStringList missing;\n          for ( int r = r0; r <= r1; ++r )\n          {\n            for ( int c = c0; c <= c1; ++c )\n            {\n              const int q = r * 3 + c;\n              if ( q == 4 )\n                continue;\n              neededList << QString::number( q );\n              if ( !mWfReadyQuadrants.contains( q ) )\n                missing << QString::number( q );\n            }\n          }\n          if ( !missing.isEmpty() )\n          {\n            covered = false;\n            reason = QStringLiteral( "brak pol %1" ).arg( missing.join( \',\' ) );\n          }\n        }\n      }\n    }\n    if ( !mWfKeepLogged )\n    {\n      mWfKeepLogged = true;\n      QList<int> ready = mWfReadyQuadrants.values();\n      std::sort( ready.begin(), ready.end() );\n      QStringList readyList;\n      for ( int q : std::as_const( ready ) )\n        readyList << QString::number( q );\n      if ( covered )\n        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-KEEP] podglad zostaje (potrzebne: %1; gotowe: %2)" )\n                                              .arg( neededList.isEmpty() ? QStringLiteral( "-" ) : neededList.join( \',\' ), readyList.join( \',\' ) );\n      else\n        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-DROP] %1 (gotowe: %2; obrot %3)" )\n                                              .arg( reason, readyList.join( \',\' ) )\n                                              .arg( mImageMapSettings.rotation(), 0, \'f\', 2 );\n    }\n    if ( covered )\n      return;\n  }\n'), ('  if ( mWfPrevValid && qgsDoubleNear( mImageMapSettings.rotation(), 0.0 ) )\n  {\n    const QgsRectangle wfNewExtent = mImageMapSettings.visibleExtent();\n    const double ddx = wfNewExtent.center().x() - mWfPrevCenter.x();\n    const double ddy = wfNewExtent.center().y() - mWfPrevCenter.y();\n    if ( std::hypot( ddx, ddy ) > 0.1 * wfNewExtent.width() )\n    {\n      double direction = std::atan2( ddx, ddy ) * 180.0 / M_PI;\n      if ( direction < 0 )\n        direction += 360.0;\n      static const QList<QList<int>> wfOrders = {\n        { 1, 2, 0, 5, 3, 8, 6, 7 }, // N\n        { 2, 5, 1, 8, 0, 7, 3, 6 }, // NE\n        { 5, 8, 2, 7, 1, 6, 0, 3 }, // E\n        { 8, 7, 5, 6, 2, 3, 1, 0 }, // SE\n        { 7, 8, 6, 5, 3, 2, 0, 1 }, // S\n        { 6, 7, 3, 8, 0, 5, 1, 2 }, // SW\n        { 3, 6, 0, 7, 1, 8, 2, 5 }, // W\n        { 0, 1, 3, 2, 6, 5, 7, 8 }, // NW\n      };\n      const int sector = static_cast<int>( std::floor( std::fmod( direction + 22.5, 360.0 ) / 45.0 ) ) % 8;\n      setPreviewJobsQuadrants( wfOrders.at( sector ) );\n    }\n  }\n', '  if ( mWfPrevValid )\n  {\n    // [WF-PREVIEW-ORDER] v3: kierunek w układzie ekranu, także dla obróconej mapy\n    QgsMapSettings wfUnrotated = mImageMapSettings;\n    wfUnrotated.setRotation( 0 );\n    const QgsRectangle wfNewExtent = wfUnrotated.visibleExtent();\n    const double ddx = wfNewExtent.center().x() - mWfPrevCenter.x();\n    const double ddy = wfNewExtent.center().y() - mWfPrevCenter.y();\n    const double rad = mImageMapSettings.rotation() * M_PI / 180.0;\n    const double u = ddx * std::cos( rad ) + ddy * std::sin( rad );\n    const double v = -ddx * std::sin( rad ) + ddy * std::cos( rad );\n    if ( std::hypot( u, v ) > 0.1 * wfNewExtent.width() )\n    {\n      double direction = std::atan2( u, v ) * 180.0 / M_PI;\n      if ( direction < 0 )\n        direction += 360.0;\n      static const QList<QList<int>> wfOrders = {\n        { 1, 2, 0, 5, 3, 8, 6, 7 }, // N\n        { 2, 5, 1, 8, 0, 7, 3, 6 }, // NE\n        { 5, 8, 2, 7, 1, 6, 0, 3 }, // E\n        { 8, 7, 5, 6, 2, 3, 1, 0 }, // SE\n        { 7, 8, 6, 5, 3, 2, 0, 1 }, // S\n        { 6, 7, 3, 8, 0, 5, 1, 2 }, // SW\n        { 3, 6, 0, 7, 1, 8, 2, 5 }, // W\n        { 0, 1, 3, 2, 6, 5, 7, 8 }, // NW\n      };\n      const int sector = static_cast<int>( std::floor( std::fmod( direction + 22.5, 360.0 ) / 45.0 ) ) % 8;\n      setPreviewJobsQuadrants( wfOrders.at( sector ) );\n    }\n  }\n')]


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
        print(f"STOP: {path} ma md5 {current}, oczekiwane {MD5_BEFORE} (stan po v2). Nie nadpisuję cudzej pracy.")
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
