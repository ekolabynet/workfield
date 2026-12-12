#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — pinezka w nagłówku formularza [WF-REMEMBER-HEADER].

Piotr, 12.12 16:38: „Są tylko trzy kropki, w których można wybrać dwie opcje
zapamiętywania. Ale to musi być ikona, bo kropki są kompletnie
nieintuicyjne.”

Zmiana (src/gui/qml/QfFeatureForm.qml, nagłówek przy dodawaniu obiektu):
  * trzy kropki (featureFormMenuButton) zastępuje ikona pinezki — ta sama,
    która stoi przy każdym polu;
  * jedno dotknięcie: zapamiętaj wszystkie pola (pinezka na zielonym tle);
    drugie dotknięcie: wyłącz zapamiętywanie we wszystkich polach;
  * stan zapisuje się w projekcie (saveLayerRememberedFields), tak jak przy
    pinezce pojedynczego pola — menu z kropkami tego nie robiło;
  * dymek mówi, co się stało.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_pinezka_naglowek.py            # próba
  python3 2026-12-12_instaluj_pinezka_naglowek.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

OLD_1 = '''        iconSource: QfTheme.getThemeVectorIcon("ic_dot_menu_black_24dp")
        iconColor: QfTheme.mainTextColor

        onClicked: {
          featureFormMenu.popup(featureFormMenuButton.x + featureFormMenuButton.width - featureFormMenuButton.width, featureFormMenuButton.y);
        }
'''
NEW_1 = '''        // WorkField 12.12.2026 — [WF-REMEMBER-HEADER] pinezka zamiast trzech
        // kropek (Piotr: „kropki są kompletnie nieintuicyjne”). Jedno dotknięcie
        // zapamiętuje wszystkie pola, drugie wyłącza zapamiętywanie.
        property bool allRemembered: false

        iconSource: QfTheme.getThemeVectorIcon("ic_pin_black_24dp")
        iconColor: allRemembered ? "white" : QfTheme.mainTextColor
        bgcolor: allRemembered ? QfTheme.mainColor : "transparent"
        round: true

        onClicked: {
          allRemembered = !allRemembered;
          if (allRemembered) {
            form.model.activateAllRememberValues();
            displayToast(qsTr("Zapamiętywanie włączone we wszystkich polach — następny obiekt dostanie ostatnie wartości"));
          } else {
            form.model.deactivateAllRememberValues();
            displayToast(qsTr("Zapamiętywanie wyłączone we wszystkich polach"));
          }
          projectInfo.saveLayerRememberedFields(form.model.featureModel.currentLayer);
          console.log("WorkField [WF-REMEMBER-HEADER]: all remembered = " + allRemembered);
        }
'''

FILES = [
    ("src/gui/qml/QfFeatureForm.qml", "bf626ff139956f8a8b232a9163d9c464", "F", [(OLD_1, NEW_1)]),
]
MD5_PO = {"F": "edad4e89bf84514d230baa102c6adf0f"}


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
