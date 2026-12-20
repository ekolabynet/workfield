#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-DEFER-FORM] [WF-NO-FILESELECTOR] 20.12.2026 — szybsze otwieranie projektu (najpierw tylko DEV).

Profil otwarcia Frontowej (19.12, 23:40) — wątek główny w przestoju po otwarciu:
  - src/app/qml/QgisMobileapp.qml: formularz dodawania nie dostaje warstwy aktywnej w chwili otwarcia projektu,
    tylko 4 s później (albo od razu, gdy zaczyna się rysowanie obiektu lub formularz się otwiera) — ok. 0,85 s;
  - src/app/qml/QfQuickCaptureBar.qml: to samo przy przywracaniu warstwy po zamknięciu formularza z paska;
  - src/app/qgismobileapp.cpp: zdjęcie przechwytywacza adresów QQmlFileSelector po wczytaniu okna głównego
    (aplikacja nie ma wariantów „+selektor”, a każda ikona szukała ich na dysku) — ok. 0,6 s.
Użycie (z dowolnego katalogu):  python3 2026-12-20_instaluj_szybsze_otwarcie.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
EDITS = [
 [
  "src/app/qml/QgisMobileapp.qml",
  "61495905e975ba4b13000521131fda46",
  [
   [
    "    function onLoadProjectTriggered(path, name) {\n      mainWindow.wfStateCache = null; // [WF-STATE-ONCE]\n      stallGuard.mark(\"project load start\");\n    }\n    function onLoadProjectEnded(path, name) {\n      stallGuard.mark(\"project load end\");\n    }\n  }\n",
    "    function onLoadProjectTriggered(path, name) {\n      mainWindow.wfStateCache = null; // [WF-STATE-ONCE]\n      mainWindow.wfFormLayerReady = false; // [WF-DEFER-FORM]\n      wfFormLayerTimer.stop();\n      stallGuard.mark(\"project load start\");\n    }\n    function onLoadProjectEnded(path, name) {\n      stallGuard.mark(\"project load end\");\n      wfFormLayerTimer.restart(); // [WF-DEFER-FORM]\n    }\n  }\n  // WorkFieldGIS 20.12.2026 [WF-DEFER-FORM] — formularz dodawania (overlayFeatureFormDrawer) był budowany\n  // dla warstwy aktywnej zaraz po otwarciu projektu, choć nikt go jeszcze nie otworzył: ok. 0,85 s wątku\n  // głównego w przestoju po otwarciu (profil 19.12, QfAttributeFormModelBase::buildForm). Teraz warstwa\n  // trafia do formularza 4 s po otwarciu, a od razu, gdy zaczyna się rysowanie obiektu albo formularz się otwiera.\n  property bool wfFormLayerReady: true\n  Timer {\n    id: wfFormLayerTimer\n    interval: 4000\n    onTriggered: {\n      mainWindow.wfFormLayerReady = true;\n      console.log(\"WorkField [WF-DEFER-FORM]: formularz dodawania dostaje warstwę\");\n    }\n  }\n"
   ],
   [
    "    featureModel.currentLayer: dashBoard.activeLayer\n",
    "    featureModel.currentLayer: (mainWindow.wfFormLayerReady || stateMachine.state === \"digitize\" || overlayFeatureFormDrawer.opened) ? dashBoard.activeLayer : null // [WF-DEFER-FORM]\n"
   ]
  ],
  "433a7ec2fa6a42450a87889f29aeb7f1"
 ],
 [
  "src/app/qgismobileapp.cpp",
  "16737ce11b66c633a192e00459afde35",
  [
   [
    "#include <QQmlFileSelector>\n",
    "#include <QQmlAbstractUrlInterceptor>\n#include <QQmlFileSelector>\n"
   ],
   [
    "  loadFromModule( \"org.qfield.app\", \"QgisMobileapp\" );\n",
    "  loadFromModule( \"org.qfield.app\", \"QgisMobileapp\" );\n  // WorkFieldGIS 20.12.2026 [WF-NO-FILESELECTOR] — QQmlApplicationEngine zakłada przy pierwszym load()\n  // przechwytywacz adresów QQmlFileSelector, który dla KAŻDEGO adresu (każda ikona) szuka na dysku\n  // wariantów „+selektor”. Aplikacja ich nie ma (brak katalogów „+…” w repozytorium), a profil 19.12\n  // pokazał ok. 0,6 s wątku głównego przy otwieraniu projektu (QQuickIconImage::load → QFileSelector::select).\n  // Zdejmujemy go po wczytaniu okna głównego (wcześniej jeszcze nie istnieje).\n  {\n    const QList<QQmlAbstractUrlInterceptor *> wfInterceptors = urlInterceptors();\n    for ( QQmlAbstractUrlInterceptor *wfInterceptor : wfInterceptors )\n      removeUrlInterceptor( wfInterceptor );\n    qInfo().noquote() << QStringLiteral( \"WorkField [WF-NO-FILESELECTOR]: zdjęte przechwytywacze adresów: %1\" ).arg( wfInterceptors.size() );\n  }\n"
   ]
  ],
  "fd32fbe501ab3ab14ab9d5100ee681c2"
 ],
 [
  "src/app/qml/QfQuickCaptureBar.qml",
  "ce53fc028ab49aabce189ebe743680df",
  [
   [
    "      overlayFeatureFormDrawer.featureModel.currentLayer = Qt.binding(() => dashBoard.activeLayer);\n",
    "      overlayFeatureFormDrawer.featureModel.currentLayer = Qt.binding(() => (mainWindow.wfFormLayerReady || stateMachine.state === \"digitize\" || overlayFeatureFormDrawer.opened) ? dashBoard.activeLayer : null); // [WF-DEFER-FORM]\n"
   ]
  ],
  "710b11ea5cfe7a9c9862a4ce880ef89a"
 ]
]


def md5(b):
    return hashlib.md5(b).hexdigest()


def main():
    args = sys.argv[1:]
    repo = args[args.index("--repo") + 1] if "--repo" in args else REPO
    write = "--zapisz" in args
    todo = []
    for rel, before, edits, after in EDITS:
        p = os.path.join(repo, rel)
        data = open(p, "rb").read()
        m = md5(data)
        if m == after:
            print("JUŻ ZAINSTALOWANE: %s" % rel)
            continue
        if m != before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, m, before))
            return 1
        t = data.decode("utf-8")
        for old, new in edits:
            if t.count(old) != 1:
                print("STOP: %s: kotwica występuje %d razy: %r" % (rel, t.count(old), old[:60]))
                return 1
            t = t.replace(old, new)
        if md5(t.encode("utf-8")) != after:
            print("STOP: %s: wynik ma inne md5 niż oczekiwane" % rel)
            return 1
        todo.append((p, rel, t))
    if not todo:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    for p, rel, t in todo:
        print("%s: zmiana gotowa, md5 po %s" % (rel, md5(t.encode("utf-8"))))
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for p, rel, t in todo:
        shutil.copy2(p, "%s.przed_%s" % (p, stamp))
        open(p, "wb").write(t.encode("utf-8"))
        print("ZAPISANO: %s" % rel)
    return 0


if __name__ == "__main__":
    sys.exit(main())
