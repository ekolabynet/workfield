#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — lista „Warstwa robocza”: nazwy widoczne [WF-LAYER-LIST-ROWS].

Piotr 10.12 22:12: „w oknie Warstwy już nie widać nazw warstw”. Zrzut 12.12
15:15 (0.14.25): nazwy ucięte do kilku liter („dan…_FR”, „Bet…la”), a pod
warstwą dane_FR osiem zielonych wierszy z tym samym licznikiem 52.

Dwie przyczyny (z kodu QfMainDrawer.qml, lista projectLayersList):
  1. Lista bierze płaski model drzewa warstw razem z wierszami LEGENDY.
     Wiersz kategorii stylu („Betula…”, „Pinus…”, „Quercus…”) zwraca wskaźnik
     warstwy-rodzica, więc wyglądał jak osobna warstwa: ten sam licznik 52,
     zaznaczony jak warstwa robocza. Pojawiło się, gdy warstwa dostała styl
     kategoryzowany. Teraz pokazujemy tylko wiersze typu Warstwa (Type 0).
  2. W jednym rzędzie stoi osiem przycisków (ołówek, układ, geometria,
     licznik, magnes, dotyk, pola, kosz) — na nazwę zostawało ok. 70 px.
     Teraz nazwa ma własną linię na całą szerokość, przyciski linię niżej.

Zmiana: src/app/qml/QfMainDrawer.qml

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_lista_warstw.py            # próba
  python3 2026-12-12_instaluj_lista_warstw.py --zapisz   # zapis (kopia .przed_<data>)
  python3 2026-12-12_instaluj_lista_warstw.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

D_OLD_1 = """
        readonly property bool isLayerRow: mapLayer !== null && model.Name !== undefined && model.Name !== ""
"""
D_NEW_1 = """
        // [WF-LAYER-LIST-ROWS] 12.12.2026 — tylko wiersze typu Warstwa (Type 0 =
        // QfFlatLayerTreeModel.Layer). Wiersz kategorii stylu zwraca wskaźnik
        // warstwy-rodzica i udawał osobną warstwę (zrzut Piotra 12.12 15:15).
        readonly property bool isLayerRow: mapLayer !== null && model.Type === 0 && model.Name !== undefined && model.Name !== ""
"""
D_OLD_2 = """
        height: isLayerRow ? Math.max(44, layerNameText.implicitHeight + 16) : 0
"""
D_NEW_2 = """
        // [WF-LAYER-LIST-ROWS] dwie linie: nazwa + rząd przycisków (30 px)
        height: isLayerRow ? layerNameLine.implicitHeight + 30 + 14 : 0
"""
D_OLD_3 = """
        contentItem: RowLayout {
          // 25.09.2026"""
D_NEW_3 = """
        // [WF-LAYER-LIST-ROWS] 12.12.2026 — nazwa w osobnej linii na całą
        // szerokość. W jednym rzędzie z ośmioma przyciskami zostawało jej
        // ok. 70 px („dan…_FR”, zrzut Piotra 12.12). Rząd przycisków niżej
        // bez zmian (wcięcia wewnątrz zostawione jak były).
        contentItem: ColumnLayout {
          spacing: 2

          Text {
            id: layerNameLine
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            text: model.Name
            font: t.tipFont
            color: isCurrent ? t.mainOverlayColor : t.mainTextColor
            elide: Text.ElideMiddle
          }

          RowLayout {
          Layout.fillWidth: true
          // 25.09.2026"""
D_OLD_4 = """
            id: layerNameText
            Layout.fillWidth: true
            text: model.Name
"""
D_NEW_4 = """
            id: layerNameText
            Layout.fillWidth: true
            text: "" // [WF-LAYER-LIST-ROWS] nazwa jest linię wyżej; tu tylko wypełnia rząd
"""
D_OLD_5 = """
              removeLayerConfirm.targetName = model.Name;
              removeLayerConfirm.open();
            }
          }
        }

        onClicked: {
          if (isWritable)
"""
D_NEW_5 = """
              removeLayerConfirm.targetName = model.Name;
              removeLayerConfirm.open();
            }
          }
        }
        } // [WF-LAYER-LIST-ROWS] koniec ColumnLayout

        onClicked: {
          if (isWritable)
"""

FILES = [
    ("src/app/qml/QfMainDrawer.qml", "878f15b8b8797a133200bc2e48e769a4", "D",
     [(D_OLD_1, D_NEW_1), (D_OLD_2, D_NEW_2), (D_OLD_3, D_NEW_3), (D_OLD_4, D_NEW_4), (D_OLD_5, D_NEW_5)]),
]
MD5_PO = {"D": "43d502ff9b263299996a83ccbccdb08a"}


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
