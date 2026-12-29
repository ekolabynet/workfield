#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — podgląd mapy v4 (na v3: [WF-PREVIEW-KEEP3]).

Test 29.12 14:38 (log decyzji v3): podgląd zostawał 2 razy na kilkanaście. Powody:
„brak gotowych pol” (przesunięcie zaraz po narysowaniu), „brak pol 1” (jedno brakujące
pole), „poza pierscieniem” (-0,05 x 1,20 ekranu, choć 80 % widoku było gotowe).

  [WF-PREVIEW-COVER]  liczy, jaką część nowego widoku pokrywa stary obraz z gotowymi
                      polami; od 60 % obraz zostaje (WorkField/previewKeepMinCover),
                      brakujący pasek dochodzi przy końcu rysowania;
                      log: „pokrycie NN%; brak: …”.

Zmienia tylko qgsquickmapcanvasmap.cpp. Domyślnie PRÓBA; zapis: --zapisz; test: --katalog <dir>.
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_podglad_mapy_v4.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
REL_DIR = Path("src/core/qgsquick")
NAME = "qgsquickmapcanvasmap.cpp"
MD5_BEFORE = "576e091a6bb59e94050bb1f1f36627e7"
MD5_AFTER = "262e235b64b1bd5e69073b3b2fcfc28c"
H_NAME = "qgsquickmapcanvasmap.h"
H_MD5 = "12f52445300f6792b568f99ff35062af"

EDITS = [('    if ( mWfPreviewCount == 0 )\n    {\n      covered = false;\n      reason = QStringLiteral( "brak gotowych pol" );\n    }\n    else if ( std::abs( newSettings.rotation()', '    if ( std::abs( newSettings.rotation()'), ('    QStringList neededList;\n', '    double wfCover = -1;\n    QStringList missingList;\n'), ('      const double wfSliver = 0.03;\n      QgsMapSettings oldUnrotated = mImageMapSettings;\n      oldUnrotated.setRotation( 0 );\n      const QgsRectangle oldRect = oldUnrotated.visibleExtent();\n      const double W = oldRect.width();\n      const double H = oldRect.height();\n      const QgsPointXY oldCenter = oldRect.center();\n      const QgsPointXY newCenter = newSettings.visibleExtent().center();\n      const double rad = mImageMapSettings.rotation() * M_PI / 180.0;\n      const double ddx = newCenter.x() - oldCenter.x();\n      const double ddy = newCenter.y() - oldCenter.y();\n      const double u = ddx * std::cos( rad ) + ddy * std::sin( rad );\n      const double v = -ddx * std::sin( rad ) + ddy * std::cos( rad );\n      const double hw = 0.5 * W * scaleRatio - wfSliver * W;\n      const double hh = 0.5 * H * scaleRatio - wfSliver * H;\n      if ( W <= 0 || H <= 0 )\n      {\n        covered = false;\n        reason = QStringLiteral( "pusty zasieg" );\n      }\n      else\n      {\n        const int c0 = static_cast<int>( std::floor( ( u - hw ) / W + 0.5 ) ) + 1;\n        const int c1 = static_cast<int>( std::floor( ( u + hw ) / W + 0.5 ) ) + 1;\n        const int r0 = 1 - static_cast<int>( std::floor( ( v + hh ) / H + 0.5 ) );\n        const int r1 = 1 - static_cast<int>( std::floor( ( v - hh ) / H + 0.5 ) );\n        if ( c0 < 0 || c1 > 2 || r0 < 0 || r1 > 2 )\n        {\n          covered = false;\n          reason = QStringLiteral( "poza pierscieniem (przesuniecie %1 x %2 ekranu)" ).arg( u / W, 0, \'f\', 2 ).arg( v / H, 0, \'f\', 2 );\n        }\n        else\n        {\n          QStringList missing;\n          for ( int r = r0; r <= r1; ++r )\n          {\n            for ( int c = c0; c <= c1; ++c )\n            {\n              const int q = r * 3 + c;\n              if ( q == 4 )\n                continue;\n              neededList << QString::number( q );\n              if ( !mWfReadyQuadrants.contains( q ) )\n                missing << QString::number( q );\n            }\n          }\n          if ( !missing.isEmpty() )\n          {\n            covered = false;\n            reason = QStringLiteral( "brak pol %1" ).arg( missing.join( \',\' ) );\n          }\n        }\n      }\n', '      // WorkFieldGIS 29.12.2026 [WF-PREVIEW-COVER] — v3 zrzucała podgląd, gdy brakowało\n      // choć jednego pola, którego dotyka nowy widok, a pola przepadały przy każdym kolejnym\n      // przesunięciu (test 14:38: 6 razy na 7). Teraz liczy się, jaką część nowego widoku\n      // pokrywa stary obraz z gotowymi polami. Od 60 % (WorkField/previewKeepMinCover) obraz\n      // zostaje, a brakujący pasek dochodzi przy końcu rysowania — częściowy obraz jednej\n      // wolnej warstwy i tak byłby w tym miejscu pusty.\n      static const double wfMinCover = QSettings().value( QStringLiteral( "WorkField/previewKeepMinCover" ), 0.6 ).toDouble();\n      QgsMapSettings oldUnrotated = mImageMapSettings;\n      oldUnrotated.setRotation( 0 );\n      const QgsRectangle oldRect = oldUnrotated.visibleExtent();\n      const double W = oldRect.width();\n      const double H = oldRect.height();\n      const QgsPointXY oldCenter = oldRect.center();\n      const QgsPointXY newCenter = newSettings.visibleExtent().center();\n      const double rad = mImageMapSettings.rotation() * M_PI / 180.0;\n      const double ddx = newCenter.x() - oldCenter.x();\n      const double ddy = newCenter.y() - oldCenter.y();\n      const double u = ddx * std::cos( rad ) + ddy * std::sin( rad );\n      const double v = -ddx * std::sin( rad ) + ddy * std::cos( rad );\n      if ( W <= 0 || H <= 0 )\n      {\n        covered = false;\n        reason = QStringLiteral( "pusty zasieg" );\n      }\n      else\n      {\n        // nowy widok w jednostkach starego ekranu, od jego środka; pola jak w startPreviewJob\n        const double x0 = u / W - 0.5 * scaleRatio;\n        const double x1 = u / W + 0.5 * scaleRatio;\n        const double y0 = v / H - 0.5 * scaleRatio;\n        const double y1 = v / H + 0.5 * scaleRatio;\n        const double total = ( x1 - x0 ) * ( y1 - y0 );\n        double have = 0;\n        for ( int r = 0; r <= 2; ++r )\n        {\n          for ( int c = 0; c <= 2; ++c )\n          {\n            const double ix = std::max( 0.0, std::min( x1, c - 0.5 ) - std::max( x0, c - 1.5 ) );\n            const double iy = std::max( 0.0, std::min( y1, 1.5 - r ) - std::max( y0, 0.5 - r ) );\n            if ( ix * iy <= 0 )\n              continue;\n            const int q = r * 3 + c;\n            if ( q == 4 || mWfReadyQuadrants.contains( q ) )\n              have += ix * iy;\n            else\n              missingList << QString::number( q );\n          }\n        }\n        wfCover = total > 0 ? have / total : 0;\n        if ( wfCover < wfMinCover )\n        {\n          covered = false;\n          reason = QStringLiteral( "pokrycie %1% (brak pol %2; przesuniecie %3 x %4 ekranu)" )\n                     .arg( qRound( wfCover * 100 ) )\n                     .arg( missingList.isEmpty() ? QStringLiteral( "-" ) : missingList.join( \',\' ) )\n                     .arg( u / W, 0, \'f\', 2 )\n                     .arg( v / H, 0, \'f\', 2 );\n        }\n      }\n'), ('        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-KEEP] podglad zostaje (potrzebne: %1; gotowe: %2)" )\n                                              .arg( neededList.isEmpty() ? QStringLiteral( "-" ) : neededList.join( \',\' ), readyList.join( \',\' ) );', '        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-KEEP] podglad zostaje (pokrycie %1%; brak: %2; gotowe: %3)" )\n                                              .arg( qRound( wfCover * 100 ) )\n                                              .arg( missingList.isEmpty() ? QStringLiteral( "-" ) : missingList.join( \',\' ), readyList.join( \',\' ) );')]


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
        print(f"STOP: {path} ma md5 {current}, oczekiwane {MD5_BEFORE} (stan po v3). Nie nadpisuję cudzej pracy.")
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
