#!/usr/bin/env python3
"""WorkFieldGIS 10.12.2026 — pole wyszukiwania bez listy kategorii [WF-SEARCH-UI].

Piotr 10:29 (telefon, 0.14.19): po dotknięciu lupy rozwija się lista kategorii
z pełnymi opisami, a pole wpisywania znowu leży pod górną belką. Ustalenia:
  * opisy kategorii słuchają przełącznika „Pokazuj objaśnienia pod pozycjami”,
    jak reszta Ustawień;
  * kategorie wyszukiwania ustawia się w Ustawieniach;
  * pod otwartym polem zostaje tylko link do ustawień wyszukiwania.
(Przycisk filtra w polu — „schowaj pozostałe / schowaj wyszukany” — wejdzie
razem z lejkiem warstwy: to ten sam mechanizm.)

Zmiany:
  src/gui/qml/QfLocatorItem.qml     — właściwość showSettingsLink i link
                                      „Ustawienia wyszukiwania” pod pustym polem;
  src/gui/qml/QfLocatorSettings.qml — opisy kategorii tylko z włączonymi
                                      objaśnieniami;
  src/app/qml/QfSettings.qml        — w sekcji mapy wiersz „Kategorie
                                      wyszukiwania” z przyciskiem „Ustaw…”;
  src/app/qml/QgisMobileapp.qml     — bez listy kategorii, z linkiem; dziennik
                                      [WF-SEARCH-POS]: gdzie naprawdę stoi
                                      otwarte pole względem belki.

Użycie (z katalogu repozytorium):
  python3 2026-12-10_instaluj_wyszukiwanie.py            # próba
  python3 2026-12-10_instaluj_wyszukiwanie.py --zapisz   # zapis (kopie .przed_<data>)
  python3 2026-12-10_instaluj_wyszukiwanie.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

# ------------------------------------------------------------ QfLocatorItem.qml
L_OLD_1 = """
  property bool showAvailableSearchDescription: true
"""
L_NEW_1 = """
  property bool showAvailableSearchDescription: true
  // WorkFieldGIS 10.12.2026 [WF-SEARCH-UI] — pod pustym otwartym polem link
  // do ustawień wyszukiwania. Domyślnie wyłączony, jak w upstreamie.
  property bool showSettingsLink: false
"""
L_OLD_2 = """
  Rectangle {
    id: resultsBox
"""
L_NEW_2 = """
  // [WF-SEARCH-UI] WorkFieldGIS 10.12.2026 — Piotr 10:29: „w otwieranym polu
  // wyszukiwania zostawiamy tylko pod nim link do ustawień”.
  Rectangle {
    id: settingsLink
    objectName: "locatorSettingsLink"
    z: 1
    visible: locatorItem.showSettingsLink && searchFieldRect.visible && searchField.displayText === ''
    anchors.top: searchFieldRect.bottom
    anchors.topMargin: 6
    anchors.left: searchFieldRect.left
    anchors.leftMargin: 12
    width: settingsLinkText.implicitWidth + 28
    height: settingsLinkText.implicitHeight + 14
    radius: height / 2
    color: QfTheme.controlBackgroundColor

    Text {
      id: settingsLinkText
      anchors.centerIn: parent
      text: qsTr("Ustawienia wyszukiwania")
      font.pointSize: QfTheme.tipFont.pointSize
      font.underline: true
      color: QfTheme.mainTextColor
    }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        locatorSettings.open();
        locatorSettings.focus = true;
      }
    }
  }

  Rectangle {
    id: resultsBox
"""

# -------------------------------------------------------- QfLocatorSettings.qml
T_OLD_1 = """
  property alias locatorFiltersModel: locatorfiltersList.model
"""
T_NEW_1 = """
  property alias locatorFiltersModel: locatorfiltersList.model
  // WorkFieldGIS 10.12.2026 [WF-SEARCH-UI] — opisy kategorii jak w reszcie
  // Ustawień: tylko z włączonym „Pokazuj objaśnienia pod pozycjami”.
  readonly property bool showDescriptions: typeof qfieldSettings === "undefined" || qfieldSettings.pokazujObjasnienia === true
"""
T_OLD_2 = """
            Text {
              Layout.fillWidth: true
              bottomPadding: 5
              text: Description
"""
T_NEW_2 = """
            Text {
              visible: popup.showDescriptions // [WF-SEARCH-UI]
              Layout.fillWidth: true
              bottomPadding: 5
              text: Description
"""
T_OLD_3 = """
              visible: Default ? false : true
"""
T_NEW_3 = """
              visible: popup.showDescriptions && !Default // [WF-SEARCH-UI] było: Default ? false : true
"""

# --------------------------------------------------------------- QfSettings.qml
S_OLD_1 = """
            settingsModel: canvasSettingsModel
            rowDelegate: listItem
          }
"""
S_NEW_1 = """
            settingsModel: canvasSettingsModel
            rowDelegate: listItem
          }
          // [WF-SEARCH-UI] WorkFieldGIS 10.12.2026 — Piotr 10:29: kategorie
          // wyszukiwania ustawia się tutaj, a nie w samym polu wyszukiwania.
          RowLayout {
            visible: page.kategoria === "mapaRysowanie"
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.topMargin: 5
            Layout.bottomMargin: 5
            spacing: 10

            Label {
              Layout.fillWidth: true
              text: qsTr("Kategorie wyszukiwania")
              font: QfTheme.defaultFont
              color: QfTheme.mainTextColor
              wrapMode: Text.WordWrap
            }

            QfButton {
              leftPadding: 10
              rightPadding: 10
              text: qsTr("Ustaw…")
              onClicked: {
                locatorSettings.open();
                locatorSettings.focus = true;
              }
            }
          }
"""

# ------------------------------------------------------------ QgisMobileapp.qml
M_OLD_1 = """
      locatorBridge: locatorBridge

      // WorkField 22.08: dwie ikony upstreamu"""
M_NEW_1 = """
      locatorBridge: locatorBridge
      // [WF-SEARCH-UI] 10.12.2026 — Piotr 10:29: po otwarciu pola rozwijała się
      // lista kategorii z pełnymi opisami. Zostaje sam link do ustawień;
      // kategorie ustawia się w Ustawieniach → mapa.
      showAvailableSearchDescription: false
      showSettingsLink: true

      // WorkField 22.08: dwie ikony upstreamu"""
M_OLD_2 = """
      onStateChanged: {
        if (state == "off") {
          focus = false;
          if (featureListForm.visible) {
"""
M_NEW_2 = """
      // [WF-SEARCH-POS] drugi pomiar, gdy klawiatura zdąży wyjechać
      Timer {
        id: searchPositionTimer
        interval: 1200
        onTriggered: mainWindow.logSearchPosition("po 1,2 s")
      }

      onStateChanged: {
        if (state == "on") {
          Qt.callLater(mainWindow.logSearchPosition, "otwarte");
          searchPositionTimer.restart();
        }
        if (state == "off") {
          focus = false;
          if (featureListForm.visible) {
"""
M_OLD_3 = """
  //! [WF-BAR-OFFSET] Bottom edge of the top bar in the coordinates of `item`.
"""
M_NEW_3 = """
  //! [WF-SEARCH-POS] 10.12.2026 — where the open search field really stands,
  //! in window coordinates, next to the bottom edge of the top bar (Piotr 10:29,
  //! phone: the field lay under the bar).
  function logSearchPosition(when) {
    const h = mainWindow.header;
    const p = locatorItem.mapToItem(null, 0, 0);
    const hb = h ? h.mapToItem(null, 0, h.height) : null;
    console.log("WorkField [WF-SEARCH-POS] " + when + ": pole y=" + Math.round(p.y) + " (okno), dół belki=" + (hb ? Math.round(hb.y) : "brak") + ", belka h=" + (h ? Math.round(h.height) : -1) + ", topMargin=" + Math.round(locatorItem.anchors.topMargin) + ", sceneTopMargin=" + Math.round(mainWindow.sceneTopMargin) + ", okno " + Math.round(mainWindow.width) + "×" + Math.round(mainWindow.height));
  }

  //! [WF-BAR-OFFSET] Bottom edge of the top bar in the coordinates of `item`.
"""

FILES = [
    ("src/gui/qml/QfLocatorItem.qml", "61c7a87d30aa105741c002d7aba41830", "L",
     [(L_OLD_1, L_NEW_1), (L_OLD_2, L_NEW_2)]),
    ("src/gui/qml/QfLocatorSettings.qml", "03e231b5c953ac5c4e61d266733981dd", "T",
     [(T_OLD_1, T_NEW_1), (T_OLD_2, T_NEW_2), (T_OLD_3, T_NEW_3)]),
    ("src/app/qml/QfSettings.qml", "f3369a83dfe0e71caf746c2358e20c3f", "S",
     [(S_OLD_1, S_NEW_1)]),
    ("src/app/qml/QgisMobileapp.qml", "cb99942167a02dc28080c032792a3245", "M",
     [(M_OLD_1, M_NEW_1), (M_OLD_2, M_NEW_2), (M_OLD_3, M_NEW_3)]),
]
MD5_PO = {"L": "d896b88eb0374a1c0faa378adb215a6f", "T": "497aa5c80c9e84c219aeb308dd65f5f9",
          "S": "d3d71f44c740e128af036331ce0293e0", "M": "a8cc2ecc06ac34662d649eb8c5b29ed1"}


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
