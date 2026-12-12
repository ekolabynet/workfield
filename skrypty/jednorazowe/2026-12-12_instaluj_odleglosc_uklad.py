#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — odległość etykiety: suwak w osobnym wierszu [WF-LABEL-DISTANCE].

Zrzut Piotra 20:40: wiersz „Odległość” (napis, px, %, suwak, wartość) był
szerszy niż panel, więc cała zawartość sekcji Etykiety przesunęła się
w lewo i obcięła początki napisów („zmiar”, „ległość”).

Zmiana (src/gui/qml/QfLayerTreeItemProperties.qml): w pierwszym wierszu
„Odległość” i przyciski px / %, suwak z wartością w wierszu pod spodem,
na całą szerokość — jak „Rozmiar”.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_odleglosc_uklad.py            # próba
  python3 2026-12-12_instaluj_odleglosc_uklad.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

P_EDITS = [
('''                    LayerUtils.setLabelDistance(vl, labelDistanceValue, labelDistanceMode);
                    labelPanel.persist();
                  }
                }
              }

              QfSlider {
''', '''                    LayerUtils.setLabelDistance(vl, labelDistanceValue, labelDistanceMode);
                    labelPanel.persist();
                  }
                }
              }

              Item {
                Layout.fillWidth: true
              }
            }

            // the slider on its own row: in one row with the buttons it made the
            // panel wider than the screen (Piotr's screenshot 20:40)
            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 8
              Layout.rightMargin: 8
              spacing: 6
              visible: labelsOn

              QfSlider {
'''),
]

FILES = [
    ("src/gui/qml/QfLayerTreeItemProperties.qml", "d581eb089d0a73ae88c64bfbe1333b1d", "P", P_EDITS),
]
MD5_PO = {"P": "f0a5b71d6e3eba5514f73e41876d4f9b"}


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
