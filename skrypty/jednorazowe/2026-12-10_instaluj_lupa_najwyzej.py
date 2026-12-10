#!/usr/bin/env python3
"""WorkFieldGIS 10.12.2026 — lupa nad przyciskami powiększania [WF-SIDE-BUTTONS-2].

Zrzut Piotra 09:11 (komputer, pasek szybkiego zapisu z prawej): lupa stała
pod przyciskami +/−, bo [WF-ZOOM-SIDE] stawia je nad lewą kolumną. Piotr chciał
lupę jako NAJWYŻSZY przycisk. Lupa wychodzi z kolumny i staje nad tym, co jest
najwyżej po lewej (+/− albo kolumna narzędzi). Dymek ostrzeżeń z prawej idzie
za nią na tę samą wysokość.

Plik: src/app/qml/QgisMobileapp.qml (stan po 2026-12-10_instaluj_przyciski_boczne.py).
  python3 instaluj_lupa_najwyzej.py [--zapisz] [--repo <katalog>]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
PLIK = "src/app/qml/QgisMobileapp.qml"
MD5_PRZED = "5932bb08f7cd187c09c4df4ce01e3235"
MD5_PO = "cb99942167a02dc28080c032792a3245"

OLD_1 = """
      // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — Piotr 08:33: lupa jako
      // najwyższy przycisk lewej kolumny („wyszukiwanie z lewej jest bardziej
      // potrzebne”). Spod górnej belki znika, więc nic jej już nie zasłania.
      // Otwarte pole wyszukiwania nadal rozwija się u góry ekranu.
      QfToolButton {
        id: sideSearchButton
        objectName: "sideSearchButton"
        round: true
        width: QfTheme.toolButtonSize
        height: QfTheme.toolButtonSize
        iconSource: QfTheme.getThemeVectorIcon("ic_baseline_search_white")
        iconColor: QfTheme.mainOverlayColor
        bgcolor: QfTheme.mainColor
        visible: qfieldSettings.showSearchButton && !screenLocker.enabled && stateMachine.state !== 'measure' && locatorItem.state === "off"
        onClicked: locatorItem.state = "on"
        onPressAndHold: {
          locatorSettings.open();
          locatorSettings.focus = true;
        }
      }

"""
NEW_1 = """
"""
OLD_2 = """
    // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — miejsce na żółty dymek
"""
NEW_2 = """
    // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — Piotr 08:33: lupa jako
    // najwyższy przycisk lewej strony („wyszukiwanie z lewej jest bardziej
    // potrzebne”). Spod górnej belki znika, więc nic jej już nie zasłania.
    // Otwarte pole wyszukiwania nadal rozwija się u góry ekranu.
    // [WF-SIDE-BUTTONS-2] zrzut 09:11: w kolumnie stała pod +/− ([WF-ZOOM-SIDE]
    // stawia je nad kolumną). Teraz stoi nad tym, co jest najwyżej po lewej.
    QfToolButton {
      id: sideSearchButton
      objectName: "sideSearchButton"
      round: true
      x: mainWindow.sceneLeftMargin + 4
      y: (zoomToolbar.visible && zoomToolbar.onLeft ? zoomToolbar.y : lewaKolumnaNarzedzi.y) - height - 8
      width: QfTheme.toolButtonSize
      height: QfTheme.toolButtonSize
      iconSource: QfTheme.getThemeVectorIcon("ic_baseline_search_white")
      iconColor: QfTheme.mainOverlayColor
      bgcolor: QfTheme.mainColor
      visible: qfieldSettings.showSearchButton && !screenLocker.enabled && stateMachine.state !== 'measure' && locatorItem.state === "off"
      onClicked: locatorItem.state = "on"
      onPressAndHold: {
        locatorSettings.open();
        locatorSettings.focus = true;
      }
    }

    // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — miejsce na żółty dymek
"""
OLD_3 = """
      anchors.top: lewaKolumnaNarzedzi.top
      width: QfTheme.toolButtonSize
      height: QfTheme.toolButtonSize
      visible: kontrolaProjektu.badgeShown
"""
NEW_3 = """
      y: sideSearchButton.y // [WF-SIDE-BUTTONS-2] na wysokości lupy
      width: QfTheme.toolButtonSize
      height: QfTheme.toolButtonSize
      visible: kontrolaProjektu.badgeShown
"""
EDITS = [(OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3)]


def md5(b):
    return hashlib.md5(b).hexdigest()


def main():
    args = sys.argv[1:]
    repo = args[args.index("--repo") + 1] if "--repo" in args else REPO
    path = os.path.join(repo, PLIK)
    data = open(path, "rb").read()
    now = md5(data)
    if now == MD5_PO:
        print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (PLIK, now))
        return 0
    if now != MD5_PRZED:
        print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (PLIK, now, MD5_PRZED))
        return 1
    text = data.decode("utf-8")
    for i, (old, new) in enumerate(EDITS, 1):
        n = text.count(old)
        if n != 1:
            print("STOP: kotwica %d występuje %d razy (ma być 1). Nic nie zapisano." % (i, n))
            return 1
        text = text.replace(old, new)
    out = text.encode("utf-8")
    print("%s: %d zmian, md5 po zmianie %s, linii %d" % (PLIK, len(EDITS), md5(out), text.count("\n")))
    if "--zapisz" not in args:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    backup = "%s.przed_%s" % (path, time.strftime("%Y%m%d_%H%M%S"))
    shutil.copy2(path, backup)
    open(path, "wb").write(out)
    print("ZAPISANO: %s (kopia %s)" % (PLIK, os.path.basename(backup)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
