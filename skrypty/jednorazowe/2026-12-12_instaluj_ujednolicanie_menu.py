#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — „Ujednolić wartości” w panelu Warstwy [WF-VALUE-UNIFY].

Piotr, 18:06: „Nie mogę tego znaleźć” — szukał w panelu Warstwy, w części
„Aktywna warstwa” (obok „Tabela atrybutów”), a przycisk stał tylko we
właściwościach warstwy (przytrzymanie warstwy w legendzie).

Zmiana (src/app/qml/QfMainDrawer.qml): pozycja „Ujednolić wartości” w siatce
„Aktywna warstwa”, zaraz po „Atlas obiektów”; otwiera to samo okno
(QfValueUnify) dla aktywnej warstwy.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_ujednolicanie_menu.py            # próba
  python3 2026-12-12_instaluj_ujednolicanie_menu.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

D_OLD_1 = '''            photoGallery.openAtlas(warstwa);
          }
        }
'''
D_NEW_1 = '''            photoGallery.openAtlas(warstwa);
          }
        }
        // [WF-VALUE-UNIFY] 12.12.2026 (Piotr 18:06: „Nie mogę tego znaleźć”) —
        // review the values of a field and fix typos, for the active layer
        QfPozycjaMenu {
          text: qsTr("Ujednolić wartości")
          ikona: "wfg_sprawdz"
          enabled: dashBoard.activeLayer
          onClicked: {
            const warstwa = dashBoard.activeLayer;
            dashBoard.close();
            valueUnifyWindow.openFor(warstwa);
          }
        }
'''
D_OLD_2 = '''
  QfDialog {
    id: potwierdzenieWyjscia
'''
D_NEW_2 = '''
  // [WF-VALUE-UNIFY] okno ujednolicania (własny Popup na mainWindow)
  QfValueUnify {
    id: valueUnifyWindow
  }

  QfDialog {
    id: potwierdzenieWyjscia
'''

FILES = [
    ("src/app/qml/QfMainDrawer.qml", "43d502ff9b263299996a83ccbccdb08a", "D", [(D_OLD_1, D_NEW_1), (D_OLD_2, D_NEW_2)]),
]
MD5_PO = {"D": "482ce613a8e3053c4f1535aab57fa707"}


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
