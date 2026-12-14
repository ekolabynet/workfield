#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — „Wczytaj styl” z pliku nazywa się „Importuj styl” [WF-STYLE-IMPORT-NAME].

Piotr, 14.12 17:01: są dwie pary czynności na stylach, a nazywają się tak samo:
  * Warstwy → [Zaawansowane] Zapisz styl / Wczytaj styl — ta druga bierze
    plik z dowolnego miejsca na dysku (także z Pobranych);
  * okno stylizacji warstwy → Styl → Wczytaj styl / Zapisz styl — lista
    stylów zapisanych w projekcie.
„Wczytaj styl” z pliku powinno się nazywać „Importuj styl”.

Zmiana (tylko napisy, QfMainDrawer.qml): pozycja menu „Importuj styl”,
tytuł okna „Importuj styl warstwy z pliku”, przycisk „Importuj”. Działanie
bez zmian. Okno stylizacji (lista stylów projektu) zostaje „Wczytaj styl”.

Wymaga wcześniej zainstalowanego 2026-12-14_instaluj_dlon_warstwy.py
(md5 wejściowe QfMainDrawer.qml to stan po nim).

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_importuj_styl.py            # próba
  python3 2026-12-14_instaluj_importuj_styl.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

DRAWER_EDITS = [
('''            text: qsTr("Wczytaj styl")
            polka: "zaawansowana" // [WF-POLKA-ZAAWANSOWANE]
''', '''            // [WF-STYLE-IMPORT-NAME] 14.12.2026 — Piotr 17:01: a file from anywhere on disk
            // (also Downloads) is an import; „Wczytaj styl” stays for the project's style list
            text: qsTr("Importuj styl")
            polka: "zaawansowana" // [WF-POLKA-ZAAWANSOWANE]
'''),
('''                                              "title": qsTr("Wczytaj styl warstwy"),
                                              "pattern": /\\.qml$/i,
                                              "place": "projekt",
                                              "confirmText": qsTr("Wczytaj"),
''', '''                                              "title": qsTr("Importuj styl warstwy z pliku"),
                                              "pattern": /\\.qml$/i,
                                              "place": "projekt",
                                              "confirmText": qsTr("Importuj"),
'''),
]

FILES = [
    ("src/app/qml/QfMainDrawer.qml", "c6fceec360f404b952c2696f7841d5b6", "drawer", DRAWER_EDITS),
]

MD5_PO = {
    "drawer": "3eb756544f4739d1ae860ca1eac0218f",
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
