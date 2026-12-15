#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-MARK] 15.12.2026 — znaczniki czynności dla strażnika przestojów (monitoring, krok 2).

Strażnik [WF-STALL] mówił tylko „ekran stał N ms”. Teraz aplikacja zapisuje w logcat znaczniki czynności
(„WorkField [WF-MARK]: …”): wczytanie projektu, otwarcie i zamknięcie formularza, stan listy obiektów,
aparat wbudowany, przyjęcie zdjęcia, zejście aplikacji w tło i powrót. Linia przestoju podaje ostatnią
czynność i ile sekund po niej: „[WF-STALL]: 2586 ms after photo received +0.4s”.

[WF-SKY-OFF] (Piotr 15.12 16:38: „Niebo nie jest konieczne — wyłączmy je zupełnie”): dziennik nieba nic nie
zapisuje, dopóki ustawienie WorkField/nieboEnabled nie jest włączone (domyślnie wyłączone). Dotąd co 5 s
i przy każdym nowym obiekcie pisał do dane.gpkg w wątku głównym. Panel Niebo mówi, że dziennik jest wyłączony.

Użycie (z dowolnego katalogu):  python3 instaluj_znaczniki_czynnosci.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

APP_EDITS = [
("""    property double last: 0
    interval: 100
""", """    property double last: 0
    // [WF-MARK] 15.12.2026 — ostatnia czynność: przestój podaje, po czym nastąpił
    property string activity: ""
    property double activityAt: 0
    function mark(name) {
      activity = name;
      activityAt = Date.now();
      console.log("WorkField [WF-MARK]: " + name);
    }
    interval: 100
"""),
("""      if (last > 0 && now - last - interval > 300)
        console.log("WorkField [WF-STALL]: " + Math.round(now - last - interval) + " ms");
""", """      if (last > 0 && now - last - interval > 300)
        console.log("WorkField [WF-STALL]: " + Math.round(now - last - interval) + " ms" + (activity !== "" ? " after " + activity + " +" + ((last - activityAt) / 1000).toFixed(1) + "s" : ""));
"""),
("""
  Connections {
    target: Qt.application
    function onStateChanged() {
      stallGuard.last = 0;
    }
  }
""", """
  Connections {
    target: Qt.application
    function onStateChanged() {
      stallGuard.last = 0;
      stallGuard.mark(Qt.application.state === Qt.ApplicationActive ? "app active" : "app background");
    }
  }
  // [WF-MARK] 15.12.2026 — znaczniki czynności widocznych z okna głównego
  Connections {
    target: iface
    function onLoadProjectTriggered(path, name) {
      stallGuard.mark("project load start");
    }
    function onLoadProjectEnded(path, name) {
      stallGuard.mark("project load end");
    }
  }
  Connections {
    target: overlayFeatureFormDrawer
    function onOpened() {
      stallGuard.mark("form open");
    }
    function onClosed() {
      stallGuard.mark("form closed");
    }
  }
  Connections {
    target: featureListForm
    function onStateChanged() {
      stallGuard.mark("list " + featureListForm.state);
    }
  }
"""),
("""
  function displayToast(message, type, action_text, action_function, stop_function, is_animation_enabled) {
""", """
  //! [WF-MARK] 15.12.2026 — znacznik czynności z innych okien (aparat, galeria formularza)
  function wfMark(name) {
    stallGuard.mark(name);
  }

  function displayToast(message, type, action_text, action_function, stop_function, is_animation_enabled) {
"""),
]

CAMERA_EDITS = [
("""  onAboutToShow: {
    currentPath = "";
""", """  onAboutToShow: {
    if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfMark)
      mainWindow.wfMark("camera open"); // [WF-MARK] 15.12.2026
    currentPath = "";
"""),
("""  onAboutToHide: {
    captureLoaderActivated = false;
""", """  onAboutToHide: {
    if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfMark)
      mainWindow.wfMark("camera closed"); // [WF-MARK] 15.12.2026
    captureLoaderActivated = false;
"""),
]

GALLERY_EDITS = [
("""    function onResourceReceived(path) {
""", """    function onResourceReceived(path) {
      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfMark)
        mainWindow.wfMark("photo received"); // [WF-MARK] 15.12.2026
"""),
]

SKY_EDITS = [
("""int NieboDziennik::zapisz( const QString &powod, const QString &warstwa, qint64 idObiektu )
{
""", """int NieboDziennik::zapisz( const QString &powod, const QString &warstwa, qint64 idObiektu )
{
  // WorkFieldGIS 15.12.2026 [WF-SKY-OFF] — dziennik nieba wyłączony (Piotr: „nie jest
  // konieczne”). Każdy zapis (rytm, nowy obiekt, na żądanie) przechodzi tędy; pisał do
  // dane.gpkg w wątku głównym. Włączenie: ustawienie WorkField/nieboEnabled = true.
  if ( !QSettings().value( QStringLiteral( "WorkField/nieboEnabled" ), false ).toBool() )
  {
    ustawPrzeszkode( tr( "Dziennik nieba jest wyłączony." ) );
    return 0;
  }
"""),
]

FILES = [
    ("src/core/utils/niebodziennik.cpp", "127f3a80ab0d3c675ba54db4e8dff85f", "sky", SKY_EDITS),
    ("src/app/qml/QgisMobileapp.qml", "7547f874a651f828b1253a1edecc3ff4", "app", APP_EDITS),
    ("src/gui/qml/QfCamera.qml", "f05d231955cb914b2d0a41ab99947a48", "camera", CAMERA_EDITS),
    ("src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml", "36217c3a08968529a8d2820cfbbd8fa6", "gallery", GALLERY_EDITS),
]

MD5_PO = {
    "sky": "00ab9c17582e6d2549a529c847d5a583",
    "app": "554e35fbf32c36d482cb3d61456ed760",
    "camera": "01153a3ad8e1ebdeb9557f74485ae963",
    "gallery": "e8b644186bc98673f052fff1fd09784f",
}

def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    write = "--zapisz" in args
    repo = REPO
    if "--repo" in args:
        repo = args[args.index("--repo") + 1]

    plan = []
    stop = False
    for rel, md5_before, key, edits in FILES:
        path = os.path.join(repo, rel)
        if md5_before is None:
            # nowy plik: tworzony, gdy go nie ma; gdy jest — musi mieć md5 po instalacji
            if os.path.exists(path):
                now = md5(open(path, "rb").read())
                if now == MD5_PO[key]:
                    print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (rel, now))
                else:
                    print("STOP: %s już istnieje i ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, MD5_PO[key]))
                    stop = True
                continue
            out = edits.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: nowy plik, md5 %s, linii %d" % (rel, md5(out), edits.count("\n")))
            continue
        if not os.path.isfile(path):
            print("STOP: nie ma pliku %s" % path)
            stop = True
            continue
        data = open(path, "rb").read()
        now = md5(data)
        if now == MD5_PO[key]:
            print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (rel, now))
            continue
        if now != md5_before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, md5_before))
            stop = True
            continue
        text = data.decode("utf-8")
        ok = True
        for i, (old, new) in enumerate(edits, 1):
            n = text.count(old)
            if n != 1:
                print("STOP: %s — kotwica %d występuje %d razy (ma być 1)." % (rel, i, n))
                stop = True
                ok = False
                break
            text = text.replace(old, new)
        if ok:
            out = text.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: %d zmian, md5 po zmianie %s, linii %d" % (rel, len(edits), md5(out), text.count("\n")))

    if stop:
        print("Nic nie zapisano.")
        return 1
    if not plan:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for path, rel, out in plan:
        if os.path.exists(path):
            backup = "%s.przed_%s" % (path, stamp)
            shutil.copy2(path, backup)
            note = "kopia %s" % os.path.basename(backup)
        else:
            note = "nowy plik"
        with open(path, "wb") as f:
            f.write(out)
        print("ZAPISANO: %s (%s)" % (rel, note))
    return 0


if __name__ == "__main__":
    sys.exit(main())
