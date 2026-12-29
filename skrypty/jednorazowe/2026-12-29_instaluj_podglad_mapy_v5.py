#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — podgląd mapy v5 (na v4: [WF-PREVIEW-COVER]).

Test 29.12 14:59 (log v4): podgląd zostawał ok. połowę razy. Zrzucenia: najczęściej
„gotowe: (puste)” przy przesunięciach co ok. 1,5 s oraz pokrycie 42–55 %.

  [WF-PREVIEW-COVER]  próg pokrycia 30 % zamiast 60 % (WorkField/previewKeepMinCover):
                      zrzucenie rysuje od zera także dobrą część ekranu;
  [WF-PREVIEW-START]  pierwsze pole rusza po 30 ms, nie po 250 ms
                      (WorkField/previewStartDelayMs).

Zmienia tylko qgsquickmapcanvasmap.cpp. Domyślnie PRÓBA; zapis: --zapisz; test: --katalog <dir>.
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_podglad_mapy_v5.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
REL_DIR = Path("src/core/qgsquick")
NAME = "qgsquickmapcanvasmap.cpp"
MD5_BEFORE = "262e235b64b1bd5e69073b3b2fcfc28c"
MD5_AFTER = "ce0a49e6ebb307e9a24059f13e7ca5d1"
H_NAME = "qgsquickmapcanvasmap.h"
H_MD5 = "12f52445300f6792b568f99ff35062af"

EDITS = [('      // pokrywa stary obraz z gotowymi polami. Od 60 % (WorkField/previewKeepMinCover) obraz\n', '      // pokrywa stary obraz z gotowymi polami. Od 30 % (WorkField/previewKeepMinCover; v4: 60 %) obraz\n'), ('      static const double wfMinCover = QSettings().value( QStringLiteral( "WorkField/previewKeepMinCover" ), 0.6 ).toDouble();\n', '      // v5 (test 14:59): zrzucenie pokazuje częściowy obraz rysowany od zera także tam,\n      // gdzie stary obraz był dobry — to wygląda gorzej niż pusty pasek przy krawędzi.\n      static const double wfMinCover = QSettings().value( QStringLiteral( "WorkField/previewKeepMinCover" ), 0.3 ).toDouble();\n'), ('  mPreviewTimer.setInterval( Qgis::PREVIEW_JOB_DELAY_MS );\n', '  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-START] — było 250 ms (Qgis::PREVIEW_JOB_DELAY_MS) przed\n  // pierwszym polem. Test 14:59: przesunięcia co ok. 1,5 s, pierwsze pole często nie zdążało.\n  // Dotknięcie i tak przerywa pola, więc czekanie nic nie chroni.\n  static const int wfStartDelayMs = QSettings().value( QStringLiteral( "WorkField/previewStartDelayMs" ), 30 ).toInt();\n  mPreviewTimer.setInterval( number == 0 ? wfStartDelayMs : Qgis::PREVIEW_JOB_DELAY_MS );\n')]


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
        print(f"STOP: {path} ma md5 {current}, oczekiwane {MD5_BEFORE} (stan po v4). Nie nadpisuję cudzej pracy.")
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
