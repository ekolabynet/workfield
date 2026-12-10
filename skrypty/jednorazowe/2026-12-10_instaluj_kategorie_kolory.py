#!/usr/bin/env python3
"""WorkFieldGIS 10.12.2026 — czytelne okno kategorii wyszukiwania [WF-SEARCH-UI-2].

Piotr 10:37 (zrzut): w ciemnym motywie napisy przy polach wyboru
(„Włącz domyślnie lokalizator …”) były ciemne na ciemnym tle. Kolor brał
styl Material, a nie motyw aplikacji. Teraz napis ma barwę tekstu z motywu
(QfTheme.mainTextColor), więc działa w jasnym i w ciemnym. Tytuł okna
skrócony do „Kategorie wyszukiwania” (był ucięty: „Ustawienia paska wyszuki…”).

Zmiana: src/gui/qml/QfLocatorSettings.qml

Użycie (z katalogu repozytorium):
  python3 2026-12-10_instaluj_kategorie_kolory.py            # próba
  python3 2026-12-10_instaluj_kategorie_kolory.py --zapisz   # zapis (kopia .przed_<data>)
  python3 2026-12-10_instaluj_kategorie_kolory.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

T_OLD_1 = """
      title: qsTr("Search Bar Settings")
"""
T_NEW_1 = """
      title: qsTr("Kategorie wyszukiwania") // [WF-SEARCH-UI-2] było: Search Bar Settings (ucięte)
"""
T_OLD_2 = """
            CheckBox {
              Layout.fillWidth: true
              topPadding: 5
"""
T_NEW_2 = """
            CheckBox {
              id: defaultCheckBox
              Layout.fillWidth: true
              topPadding: 5
              // [WF-SEARCH-UI-2] WorkFieldGIS 10.12.2026 — napis w barwie motywu;
              // styl Material dawał ciemny tekst na ciemnym tle.
              contentItem: Text {
                leftPadding: defaultCheckBox.indicator && !defaultCheckBox.mirrored ? defaultCheckBox.indicator.width + defaultCheckBox.spacing : 0
                rightPadding: defaultCheckBox.indicator && defaultCheckBox.mirrored ? defaultCheckBox.indicator.width + defaultCheckBox.spacing : 0
                text: defaultCheckBox.text
                font: defaultCheckBox.font
                color: QfTheme.mainTextColor
                textFormat: Text.StyledText
                wrapMode: Text.WordWrap
                verticalAlignment: Text.AlignVCenter
              }
"""

FILES = [
    ("src/gui/qml/QfLocatorSettings.qml", "497aa5c80c9e84c219aeb308dd65f5f9", "T",
     [(T_OLD_1, T_NEW_1), (T_OLD_2, T_NEW_2)]),
]
MD5_PO = {"T": "6531580c6afe5acbf8b10f243d91ef45"}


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
