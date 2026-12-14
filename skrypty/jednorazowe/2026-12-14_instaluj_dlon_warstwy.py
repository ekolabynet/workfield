#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — dłoń „reaguje na dotknięcie”: prawdziwy stan i każda warstwa [WF-TOUCH-TRUTH].

Piotr, 14.12 08:07: „Obiekty warstw wektorowych oznaczone jako [nie do
zaznaczania] po 2–3 tąpnięciach włączają się i zaznaczają. Wskaźnik w menu
Warstwy pozostaje wyłączony.” 08:08: „To samo dzieje się z podkładem
wektorowym OSM.”

Pomiar (Konsola, 09:44): warstwa, której obiekt się zaznaczał
(„[A] Klasy wysokości — FRO”, fid 438), ma dotyk WŁĄCZONY
(workfield/selectable = true). Zaznaczanie robi więc to, co każe warstwa —
myli się wskaźnik.

Przyczyny w QfMainDrawer.qml (lista „Warstwa robocza”):
  1. Ikona dłoni czytała stan raz, a po pierwszym stuknięciu przestawała go
     czytać (przypisanie zrywało wiązanie). Gdy lista się przebudowała,
     ikona mogła pokazywać stan innej warstwy.
  2. Dla warstw, które nie są zwykłą warstwą wektorową (podkład OSM =
     kafle wektorowe), przycisk zmieniał tylko ikonę: zapisywał do pustego
     wskaźnika warstwy, a stan zawsze uznawał za „włączony”.

Zmiana:
  * ikona dłoni zawsze pokazuje stan odczytany z warstwy (licznik zmian
    odświeża wszystkie wiersze po każdym stuknięciu i po otwarciu panelu);
  * dłoń działa na każdą warstwę (QgsMapLayer), także na kafle wektorowe
    i rastry — narzędzie zaznaczania już sprawdza tę właściwość dla
    wszystkich rodzajów warstw (qfidentifytool.cpp).

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_dlon_warstwy.py            # próba
  python3 2026-12-14_instaluj_dlon_warstwy.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

D_EDITS = [
('''      id: projectLayersList

      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      model: dashBoard.layerTree
''', '''      id: projectLayersList

      // [WF-TOUCH-TRUTH] 14.12.2026 — bumped after every hand toggle and when
      // the panel opens, so every row re-reads workfield/selectable from its layer
      property int touchRevision: 0

      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      model: dashBoard.layerTree
'''),
('''            property bool selectable: isVector ? iface.layerSelectable(model.VectorLayerPointer) : true
''', '''            // [WF-TOUCH-TRUTH] 14.12.2026 — always the layer's real state (Piotr 08:07:
            // the icon showed „off” while the layer reacted), for every layer type
            // (OSM base = vector tiles had a toggle that changed only the icon)
            readonly property bool selectable: (projectLayersList.touchRevision, mapLayer ? iface.layerSelectable(mapLayer) : true)
'''),
('''            onClicked: {
              const next = !selectable;
              iface.setLayerSelectable(model.VectorLayerPointer, next);
              selectable = next;
''', '''            onClicked: {
              if (!mapLayer)
                return;
              const next = !selectable;
              iface.setLayerSelectable(mapLayer, next);
              projectLayersList.touchRevision++;
              console.log("WorkField [WF-TOUCH-TRUTH]: " + model.Name + " selectable = " + iface.layerSelectable(mapLayer));
'''),
]

D_EDITS.append(('''      projectSection.refresh();
      stanWyposazenia.odswiez(); // [WF-BAD-LAYERS] was "brak danych" until clicked
''', '''      projectSection.refresh();
      stanWyposazenia.odswiez(); // [WF-BAD-LAYERS] was "brak danych" until clicked
      projectLayersList.touchRevision++; // [WF-TOUCH-TRUTH] re-read the hand state of every layer
'''))

FILES = [
    ("src/app/qml/QfMainDrawer.qml", "482ce613a8e3053c4f1535aab57fa707", "D", D_EDITS),
]
MD5_PO = {"D": "c6fceec360f404b952c2696f7841d5b6"}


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
