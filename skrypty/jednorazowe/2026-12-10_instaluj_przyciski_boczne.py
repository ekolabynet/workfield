#!/usr/bin/env python3
"""WorkFieldGIS 10.12.2026 — lupa i dymek ostrzeżeń w bocznych kolumnach [WF-SIDE-BUTTONS].

Piotr 08:33: przyciski z górnej belki przenieść do bocznych kolumn przycisków,
jako najwyższe; wyszukiwanie z lewej (bardziej potrzebne); żółty dymek
ostrzeżeń z prawej — domyślnie ukryty. Odpowiedzi 08:3x: ukrywanie
przełącznikiem w Ustawieniach; przy ukrytym dymku ostrzeżenia tylko w menu
→ Naprawa projektu.

Zmiany:
  QfSettings.qml         — dwa przełączniki w sekcji mapy: „Przycisk wyszukiwania”
                           (domyślnie wł.) i „Dymek ostrzeżeń projektu” (domyślnie wył.);
  QgisMobileapp.qml      — przycisk lupy jako najwyższy w lewej kolumnie narzędzi;
                           samo pole wyszukiwania pokazuje się tylko otwarte (pod belką,
                           odstęp liczony na nowo przy każdym otwarciu); miejsce na
                           dymek przy prawej krawędzi na wysokości lupy;
  QfKontrolaProjektu.qml — dymek siada w tym miejscu i słucha przełącznika.
Pasek szybkiego zapisu omija nowe miejsce sam: [WF-QC-FIT] przegląda dzieci
mapCanvasOverlays.

Użycie (z katalogu repozytorium):
  python3 instaluj_przyciski_boczne.py            # próba
  python3 instaluj_przyciski_boczne.py --zapisz   # zapis (kopie .przed_<data>)
  python3 instaluj_przyciski_boczne.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

# ---------------------------------------------------------------- QfSettings.qml
S_OLD_1 = """
  property alias showZoomControls: registry.showZoomControls
"""
S_NEW_1 = """
  property alias showZoomControls: registry.showZoomControls
  // [WF-SIDE-BUTTONS] 10.12.2026 — lupa w lewej kolumnie, dymek ostrzeżeń w prawej
  property alias showSearchButton: registry.showSearchButton
  property alias showProjectCheckBadge: registry.showProjectCheckBadge
"""
S_OLD_2 = """
    property bool showZoomControls: false
    property bool fullScreenIdentifyView: false
"""
S_NEW_2 = """
    property bool showZoomControls: false
    // [WF-SIDE-BUTTONS] Piotr 10.12.2026: dymek ostrzeżeń domyślnie ukryty —
    // ostrzeżenia są zawsze w menu → Naprawa projektu
    property bool showSearchButton: true
    property bool showProjectCheckBadge: false
    property bool fullScreenIdentifyView: false
"""
S_OLD_3 = """
    ListElement {
      title: qsTr("Show zoom controls")
      description: ''
      settingAlias: "showZoomControls"
      isVisible: true
    }
"""
S_NEW_3 = """
    ListElement {
      title: qsTr("Show zoom controls")
      description: ''
      settingAlias: "showZoomControls"
      isVisible: true
    }
    ListElement {
      title: qsTr("Przycisk wyszukiwania")
      description: qsTr("Lupa jako najwyższy przycisk lewej kolumny.")
      settingAlias: "showSearchButton"
      isVisible: true
    }
    ListElement {
      title: qsTr("Dymek ostrzeżeń projektu")
      description: qsTr("Żółty dymek przy prawej krawędzi. Ostrzeżenia są zawsze w menu → Naprawa projektu.")
      settingAlias: "showProjectCheckBadge"
      isVisible: true
    }
"""

# ---------------------------------------------------------------- QgisMobileapp.qml
M_OLD_1 = """
      anchors.bottom: locationToolbar.top
      anchors.bottomMargin: 8
      spacing: 6

"""
M_NEW_1 = """
      anchors.bottom: locationToolbar.top
      anchors.bottomMargin: 8
      spacing: 6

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
M_OLD_2 = """
      // [WF-BAR-OFFSET] just under the real bottom edge of the top bar
      anchors.topMargin: (mainWindow.dolBelkiZmiana >= 0 ? mainWindow.dolBelki(locatorItem.parent) : 0) + 8
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4

      visible: !screenLocker.enabled && stateMachine.state !== 'measure'
"""
M_NEW_2 = """
      // [WF-BAR-OFFSET] just under the real bottom edge of the top bar.
      // [WF-SIDE-BUTTONS] `state` w wyrażeniu: odstęp liczy się na nowo przy
      // każdym otwarciu, a nie tylko przy zmianie belki.
      anchors.topMargin: (mainWindow.dolBelkiZmiana >= 0 && locatorItem.state !== "" ? mainWindow.dolBelki(locatorItem.parent) : 0) + 8
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4

      // [WF-SIDE-BUTTONS] zamknięte pole nie stoi pod belką — otwiera je lupa
      // z lewej kolumny (sideSearchButton)
      visible: !screenLocker.enabled && stateMachine.state !== 'measure' && locatorItem.state === "on"
"""
M_OLD_3 = """
    // [WF-ZOOM-SIDE] 23.10.2026 (Piotr 21:20): "ikony powiększenia trzeba
"""
M_NEW_3 = """
    // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — miejsce na żółty dymek
    // ostrzeżeń: najwyższy przycisk prawej strony, na wysokości lupy z lewej.
    // Dymek (QfKontrolaProjektu) siada tu sam; widoczny tylko z przełącznikiem
    // „Dymek ostrzeżeń projektu” (domyślnie wyłączony). Pasek szybkiego zapisu
    // omija to miejsce ([WF-QC-FIT] przegląda dzieci mapCanvasOverlays).
    Item {
      id: projectCheckBadgeSlot
      objectName: "projectCheckBadgeSlot"
      anchors.right: parent.right
      anchors.rightMargin: mainWindow.sceneRightMargin + 4
      anchors.top: lewaKolumnaNarzedzi.top
      width: QfTheme.toolButtonSize
      height: QfTheme.toolButtonSize
      visible: kontrolaProjektu.badgeShown
    }

    // [WF-ZOOM-SIDE] 23.10.2026 (Piotr 21:20): "ikony powiększenia trzeba
"""
M_OLD_4 = """
  QfKontrolaProjektu {
    id: kontrolaProjektu
    ekranDocelowy: ekranWyposazenia
  }
"""
M_NEW_4 = """
  QfKontrolaProjektu {
    id: kontrolaProjektu
    ekranDocelowy: ekranWyposazenia
    badgeSlot: projectCheckBadgeSlot // [WF-SIDE-BUTTONS]
  }
"""

# ---------------------------------------------------------------- QfKontrolaProjektu.qml
K_OLD_1 = """
  readonly property bool czysto: braki.length === 0 && bledyDanych.length === 0
"""
K_NEW_1 = """
  readonly property bool czysto: braki.length === 0 && bledyDanych.length === 0

  // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — dymek siada w miejscu podanym
  // przez okno główne (prawa kolumna, na wysokości lupy). Bez miejsca stoi jak
  // dotąd pod górną belką. Widoczny tylko z przełącznikiem w Ustawieniach
  // (domyślnie wyłączony); ostrzeżenia są zawsze w menu → Naprawa projektu.
  property Item badgeSlot: null
  readonly property bool badgeShown: !czysto && typeof qfieldSettings !== "undefined" && qfieldSettings.showProjectCheckBadge === true
"""
K_OLD_2 = """
    anchors.topMargin: (typeof mainWindow.dolBelki === "function" && mainWindow.dolBelkiZmiana >= 0 ? mainWindow.dolBelki(plakietka.parent) : mainWindow.sceneTopMargin) + 8
    anchors.rightMargin: mainWindow.sceneRightMargin + 4
"""
K_NEW_2 = """
    // [WF-SIDE-BUTTONS] w miejscu z prawej kolumny: bez odstępów
    parent: kontrola.badgeSlot ? kontrola.badgeSlot : kontrola
    anchors.topMargin: kontrola.badgeSlot ? 0 : (typeof mainWindow.dolBelki === "function" && mainWindow.dolBelkiZmiana >= 0 ? mainWindow.dolBelki(plakietka.parent) : mainWindow.sceneTopMargin) + 8
    anchors.rightMargin: kontrola.badgeSlot ? 0 : mainWindow.sceneRightMargin + 4
"""
K_OLD_3 = """
    visible: !kontrola.czysto
"""
K_NEW_3 = """
    visible: kontrola.badgeShown // [WF-SIDE-BUTTONS] było: !kontrola.czysto
"""

FILES = [
    ("src/app/qml/QfSettings.qml", "f77de1bec1cadfec1d3d38b02c9b9511", "S",
     [(S_OLD_1, S_NEW_1), (S_OLD_2, S_NEW_2), (S_OLD_3, S_NEW_3)]),
    ("src/app/qml/QgisMobileapp.qml", "1ee88c757b82330c2c5991a57c8d9f53", "M",
     [(M_OLD_1, M_NEW_1), (M_OLD_2, M_NEW_2), (M_OLD_3, M_NEW_3), (M_OLD_4, M_NEW_4)]),
    ("src/app/qml/QfKontrolaProjektu.qml", "6dec01b52b8efdecdc198fafa2136d34", "K",
     [(K_OLD_1, K_NEW_1), (K_OLD_2, K_NEW_2), (K_OLD_3, K_NEW_3)]),
]
MD5_PO = {"S": "f3369a83dfe0e71caf746c2358e20c3f", "M": "5932bb08f7cd187c09c4df4ce01e3235", "K": "a03ac6d93a8844280fd3ba397210631a"}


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
        backup = "%s.przed_%s" % (path, stamp)
        shutil.copy2(path, backup)
        with open(path, "wb") as f:
            f.write(out)
        print("ZAPISANO: %s (kopia %s)" % (rel, os.path.basename(backup)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
