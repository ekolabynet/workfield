#!/usr/bin/env python3
"""WorkFieldGIS 10.12.2026 — stała górna belka na telefonie [WF-TOPBAR-SOLID].

Pomiar z telefonu (0.14.22, 14:04, [WF-SEARCH-POS]): „belka h=0, dół belki=0,
sceneTopMargin=36”. Belka była widoczna, ale aplikacja liczyła jej wysokość
jako zero. Przyczyna: nagłówek okna to Loader z `height: item ? item.height : 0`,
a belka miała `height:` zależne od `visible`. Na starcie belka jest ukryta
(ekran powitalny) → wysokość 0 → Loader ma jawną wysokość 0 i ściska do niej
belkę, co w Qt6 zrywa jej wiązanie. Od tej chwili belka „ma” 0 px, choć rysuje
się normalnie. Stąd lupa, pole wyszukiwania i dymek chowały się pod nią
(usterka z 0.14.16 i [WF-BAR-OFFSET]).

Piotr 14:06: „zlikwidować jej pływający charakter, żeby razem z paskiem
systemu zajmowała górę ekranu”.

Zmiany (jeden plik: src/app/qml/QgisMobileapp.qml):
  * Loader nagłówka bierze `implicitHeight` elementu, belka podaje
    `implicitHeight` zamiast `height` — nic się nie zrywa; chrom pulpitu
    dostaje `implicitHeight: 30` (na pulpicie bez zmian);
  * belka na telefonie ma kryjące tło (ciemny teal) na całą szerokość, razem
    z pasem paska systemowego;
  * mapa na telefonie zaczyna się POD belką (`topBarInset`, zapamiętana
    ostatnia niezerowa wysokość belki — mapa nie skacze, gdy belkę zasłania
    ekran Warstw czy Ustawień);
  * przyciski i pole wyszukiwania, które dotąd same doliczały wysokość belki
    albo paska systemu, przestają to robić na telefonie (inaczej stałyby
    o tyle niżej).

Użycie (z katalogu repozytorium):
  python3 2026-12-10_instaluj_belka_stala.py            # próba
  python3 2026-12-10_instaluj_belka_stala.py --zapisz   # zapis (kopia .przed_<data>)
  python3 2026-12-10_instaluj_belka_stala.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

M_OLD_1 = """
    height: item ? item.height : 0
"""
M_NEW_1 = """
    // [WF-TOPBAR-SOLID] 10.12.2026 — implicitHeight, nie height. Jawna wysokość
    // Loadera ściskała belkę do 0 px na starcie (ekran powitalny), a w Qt6 to
    // zrywa jej wiązanie: belka rysowała się, ale „miała” 0 px (pomiar 14:04).
    height: item ? item.implicitHeight : 0
"""
M_OLD_2 = """
      akcje: wfAkcje
"""
M_NEW_2 = """
      akcje: wfAkcje
      implicitHeight: 30 // [WF-TOPBAR-SOLID] nagłówek bierze implicitHeight; na pulpicie bez zmian
"""
M_OLD_3 = """
    height: visible ? Math.max(64, belkaKolumna.implicitHeight + 16) + mainWindow.sceneTopMargin : 0
    topPadding: mainWindow.sceneTopMargin
"""
M_NEW_3 = """
    // [WF-TOPBAR-SOLID] implicitHeight zamiast height — patrz Loader nagłówka
    implicitHeight: visible ? Math.max(64, belkaKolumna.implicitHeight + 16) + mainWindow.sceneTopMargin : 0
    topPadding: mainWindow.sceneTopMargin
    onImplicitHeightChanged: {
      if (implicitHeight > 0)
        mainWindow.topBarInset = implicitHeight;
    }
    // [WF-TOPBAR-SOLID] Piotr 14:06: belka przestaje pływać — kryjące tło na
    // całą szerokość, razem z pasem paska systemu.
    background: Rectangle {
      color: Theme.toolButtonBackgroundColor
    }
"""
M_OLD_4 = """
  property double sceneTopMargin: SafeArea.margins.top
"""
M_NEW_4 = """
  property double sceneTopMargin: SafeArea.margins.top
  // [WF-TOPBAR-SOLID] 10.12.2026 — na telefonie mapa zaczyna się pod belką.
  // topBarInset: ostatnia niezerowa wysokość belki; nie spada do 0, gdy belkę
  // zasłania pełnoekranowy ekran (Warstwy, Ustawienia), więc mapa nie skacze.
  readonly property bool solidTopBar: Qt.platform.os === "android" || Qt.platform.os === "ios"
  property real topBarInset: 0
"""
M_OLD_5 = """
    /* Placement and size. Share right anchor with featureForm */
    anchors.top: parent.top
"""
M_NEW_5 = """
    /* Placement and size. Share right anchor with featureForm */
    anchors.top: parent.top
    anchors.topMargin: mainWindow.solidTopBar ? mainWindow.topBarInset : 0 // [WF-TOPBAR-SOLID]
"""
M_OLD_6 = """
      anchors.topMargin: mainWindow.sceneTopMargin + 4
"""
M_NEW_6 = """
      anchors.topMargin: (mainWindow.solidTopBar ? 0 : mainWindow.sceneTopMargin) + 4 // [WF-TOPBAR-SOLID]
"""
M_OLD_7 = """
      topPadding: (mainWindow.header ? mainWindow.header.height : mainWindow.sceneTopMargin) + 4
"""
M_NEW_7 = """
      // [WF-TOPBAR-SOLID] na telefonie mapa jest już pod belką — bez doliczania
      topPadding: (mainWindow.solidTopBar ? 0 : (mainWindow.header ? mainWindow.header.height : mainWindow.sceneTopMargin)) + 4
"""
M_OLD_8 = """
    return Math.max(mainWindow.sceneTopMargin, h.mapToItem(item, 0, h.height).y);
"""
M_NEW_8 = """
    // [WF-TOPBAR-SOLID] na telefonie mapa jest pod belką: pas systemu już zakryty
    return Math.max(mainWindow.solidTopBar ? 0 : mainWindow.sceneTopMargin, h.mapToItem(item, 0, h.height).y);
"""

FILES = [
    ("src/app/qml/QgisMobileapp.qml", "a8cc2ecc06ac34662d649eb8c5b29ed1", "M",
     [(M_OLD_1, M_NEW_1), (M_OLD_2, M_NEW_2), (M_OLD_3, M_NEW_3), (M_OLD_4, M_NEW_4),
      (M_OLD_5, M_NEW_5), (M_OLD_6, M_NEW_6), (M_OLD_7, M_NEW_7), (M_OLD_8, M_NEW_8)]),
]
MD5_PO = {"M": "935987ef82bd1b0bb006c353eab9c0fe"}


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
