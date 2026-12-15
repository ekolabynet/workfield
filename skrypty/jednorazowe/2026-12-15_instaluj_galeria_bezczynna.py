#!/usr/bin/env python3
"""[WF-GALLERY-IDLE] 15.12.2026 — galeria zdjęć nie obserwuje folderów DCIM, gdy jest zamknięta.

Pomiar na telefonie (Frontowa, 15.12 15:38): aplikacja trzymała 137 wątków FileInfoThread — po jednym
FolderListModel na każdy ze 136 folderów DCIM/<warstwa>_<fid> — przez cały czas, także przy zamkniętej galerii.
Po dodaniu zdjęcia katalog DCIM się zmieniał, modele folderów były tworzone od nowa (seria nowych FileInfoThread
o 15:38:20), a każdy z nich wołał rebuildPhotos(), czyli złożenie listy wszystkich zdjęć — ponad sto razy
z rzędu, w wątku głównym, z odczytem folderów z karty SD. Koszt rósł z liczbą drzew (12.12: 52, 15.12: 136).

Teraz: modele folderów działają tylko, gdy okno galerii jest widoczne; zmiany w folderach składają listę
raz (zegar 200 ms), nie raz na każdy folder. Otwarcie galerii buduje listę jak dotąd.

Użycie (z katalogu repozytorium):  python3 instaluj_galeria_bezczynna.py [--zapisz] [--plik ŚCIEŻKA]
"""
import hashlib, os, shutil, sys, time

PLIK = "src/app/qml/QfPhotoGallery.qml"
MD5_PRZED = "986ed253f72ae82206027d88a891a592"
MD5_PO = "072e047f4f17c8455177636bd64f5ff8"

A = '    folder: photoGallery.projectDir !== "" ? "file://" + photoGallery.projectDir + "/DCIM" : ""\n'
B = '    folder: photoGallery.visible && photoGallery.projectDir !== "" ? "file://" + photoGallery.projectDir + "/DCIM" : "" // [WF-GALLERY-IDLE]\n'
EDYCJE = [
    ("\n  FolderListModel {\n    id: dcimModel\n    // QDir::Time = najnowsze pierwsze; odwrocenie: sortReversed: true\n" + A +
     '    nameFilters: ["*.jpg", "*.jpeg", "*.JPG", "*.JPEG", "*.png", "*.PNG"]\n    showDirs: false\n    sortField: FolderListModel.Time\n    onCountChanged: photoGallery.rebuildPhotos()\n',
     "\n  // WorkField 15.12.2026 — [WF-GALLERY-IDLE] modele folderów DCIM (jeden na folder obiektu)\n"
     "  // działają tylko przy widocznej galerii, a ich zmiany składają listę zdjęć raz, nie raz na\n"
     "  // folder. Pomiar 15.12: 137 wątków FileInfoThread i seria rebuildPhotos() po każdym zdjęciu.\n"
     "  Timer {\n    id: rebuildTimer\n    interval: 200\n    repeat: false\n    onTriggered: photoGallery.rebuildPhotos()\n  }\n"
     "\n  FolderListModel {\n    id: dcimModel\n    // QDir::Time = najnowsze pierwsze; odwrocenie: sortReversed: true\n" + B +
     '    nameFilters: ["*.jpg", "*.jpeg", "*.JPG", "*.JPEG", "*.png", "*.PNG"]\n    showDirs: false\n    sortField: FolderListModel.Time\n    onCountChanged: rebuildTimer.restart()\n'),
    ("\n    id: katalogiDcim\n" + A + "    showDirs: true\n    showFiles: false\n    showDotAndDotDot: false\n    sortField: FolderListModel.Name\n    onCountChanged: photoGallery.rebuildPhotos()\n",
     "\n    id: katalogiDcim\n" + B + "    showDirs: true\n    showFiles: false\n    showDotAndDotDot: false\n    sortField: FolderListModel.Name\n    onCountChanged: rebuildTimer.restart()\n"),
    ("\n          sortField: FolderListModel.Time\n          onCountChanged: photoGallery.rebuildPhotos()\n",
     "\n          sortField: FolderListModel.Time\n          onCountChanged: rebuildTimer.restart() // [WF-GALLERY-IDLE]\n"),
]


def md5(b):
    return hashlib.md5(b).hexdigest()


def main():
    args = sys.argv[1:]
    zapisz = "--zapisz" in args
    plik = args[args.index("--plik") + 1] if "--plik" in args else PLIK
    if not os.path.isfile(plik):
        print("STOP: nie ma pliku %s — uruchom z katalogu repozytorium WorkFieldGIS." % plik)
        return 1
    raw = open(plik, "rb").read()
    m = md5(raw)
    if m == MD5_PO:
        print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (plik, m))
        return 0
    if m != MD5_PRZED:
        print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy — przyślij ten plik." % (plik, m, MD5_PRZED))
        return 1
    s = raw.decode("utf-8")
    for stare, _nowe in EDYCJE:
        n = s.count(stare)
        if n != 1:
            print("STOP: kotwica występuje %d razy (ma być 1): %r" % (n, stare[:60]))
            return 1
    for stare, nowe in EDYCJE:
        s = s.replace(stare, nowe, 1)
    out = s.encode("utf-8")
    print("plik: %s\nmd5 przed: %s\nmd5 po:    %s\nlinie: %d → %d" % (plik, m, md5(out), raw.count(b"\n"), out.count(b"\n")))
    if not zapisz:
        print("PRÓBA — nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    kopia = "%s.przed_%s" % (plik, time.strftime("%Y%m%d_%H%M%S"))
    shutil.copy2(plik, kopia)
    open(plik, "wb").write(out)
    print("ZAPISANO. Kopia: %s" % kopia)
    return 0


if __name__ == "__main__":
    sys.exit(main())
