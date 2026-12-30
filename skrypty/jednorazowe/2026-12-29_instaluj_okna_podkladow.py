#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
WorkFieldGIS 29.12.2026 — przebudowa okien podkładów [WF-BASEMAP-ORDER] (łatka 1 z 2).

Piotr 17:16: okno podkładów i pobierania NMT nieintuicyjne; na górze GUGiK, a powinny
być XYZ i kafle wektorowe.

  QfPodklady.qml        okno „Podkłady”: części „Z sieci” i „Do pracy bez sieci”;
                        ortofotomapa offline widoczna osobno (była w „Dane wysokościowe”);
  QfBasemapScreen.qml   katalog: najpierw „Mapy świata” (OpenStreetMap — wektorowa,
                        OSM, OpenTopoMap, Esri, Google), potem „Polska — GUGiK”;
                        nowa pozycja „OpenStreetMap — wektorowa” = domyślny podkład projektu;
  QfDaneWysokosciowe.qml  tytuł „Pobieranie do projektu”, zakładka Ortofoto pierwsza.

Łatka 2 (osobno): pobieranie kafli OSM do projektu i przycisk przy warstwie podkładu.

Domyślnie PRÓBA; zapis: --zapisz; test: --katalog <dir> (pliki obok siebie).
Miejsce w repozytorium: skrypty/jednorazowe/2026-12-29_instaluj_okna_podkladow.py
"""
import hashlib
import shutil
import sys
import time
from pathlib import Path

REPO = Path("/DATA/SOFT/GIS/QFIELD_Pro/QField")
FILES = [('src/app/qml/QfPodklady.qml', '85d9e99175900d154cb2ed29b0835b9e', '1db158d2cfa014654d21f10d7d0ad8e9', [('  Text {\n    Layout.fillWidth: true\n    text: qsTr("Wszystko, co kładzie się POD dane zebrane w terenie. Nowy podkład wchodzi na sam dół listy warstw.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Podkład mapowy: ortofoto, mapy, XYZ, WMS…")\n    ikona: "wfg_podklad"\n    onClicked: {\n      oknoPodkladow.close();\n      basemapScreen.open();\n    }\n  }\n\n  Text {\n    Layout.fillWidth: true\n    Layout.leftMargin: 8\n    text: qsTr("Rysuje się z sieci i nie zostaje w telefonie — bez zasięgu zniknie.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Dane wysokościowe: NMT, NMPT, CHM…")\n    ikona: "wfg_rzezba"\n    onClicked: {\n      oknoPodkladow.close();\n      oknoDaneWysokosciowe.open();\n    }\n  }\n\n  Text {\n    Layout.fillWidth: true\n    Layout.leftMargin: 8\n    text: qsTr("Pobierają się arkuszami do projektu i działają bez zasięgu.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Zdjęcie mapy lub plan bez georeferencji…")\n    ikona: "wfg_zdjecia"\n    onClicked: {\n      oknoPodkladow.close();\n      oknoGeoreferencji.otworz(null);\n    }\n  }\n\n  Text {\n    Layout.fillWidth: true\n    Layout.leftMargin: 8\n    text: qsTr("Dopasowanie po punktach. Podkład do orientacji w terenie, nie materiał pomiarowy.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n}\n', '  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-ORDER] — dwie wyraźne części: z sieci i do pracy\n  // bez sieci. Ortofotomapa offline była schowana w oknie „Dane wysokościowe”.\n  Text {\n    Layout.fillWidth: true\n    text: qsTr("Wszystko, co kładzie się POD dane zebrane w terenie. Nowy podkład wchodzi na sam dół listy warstw.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n\n  // ── A. z sieci ────────────────────────────────────────────────────\n  Text {\n    Layout.fillWidth: true\n    topPadding: 10\n    text: qsTr("Z sieci")\n    font: oknoPodkladow.t.strongFont\n    color: oknoPodkladow.t.mainTextColor\n  }\n\n  Text {\n    Layout.fillWidth: true\n    text: qsTr("Rysują się na bieżąco i nie zostają w telefonie — bez zasięgu znikają.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Podkład mapowy: mapy świata, GUGiK, WMS, XYZ…")\n    ikona: "wfg_podklad"\n    onClicked: {\n      oknoPodkladow.close();\n      basemapScreen.open();\n    }\n  }\n\n  Rectangle {\n    Layout.fillWidth: true\n    Layout.topMargin: 6\n    Layout.preferredHeight: 1\n    color: oknoPodkladow.t.controlBorderColor\n  }\n\n  // ── B. do pracy bez sieci ─────────────────────────────────────────\n  Text {\n    Layout.fillWidth: true\n    topPadding: 6\n    text: qsTr("Do pracy bez sieci")\n    font: oknoPodkladow.t.strongFont\n    color: oknoPodkladow.t.mainTextColor\n  }\n\n  Text {\n    Layout.fillWidth: true\n    text: qsTr("Pobierają się do katalogu projektu i działają bez zasięgu.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Ortofotomapa GUGiK…")\n    ikona: "wfg_podklad"\n    onClicked: {\n      oknoPodkladow.close();\n      oknoDaneWysokosciowe.rodzaj = "ORTO";\n      oknoDaneWysokosciowe.open();\n    }\n  }\n\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Dane wysokościowe: NMT, NMPT, CHM, warstwice…")\n    ikona: "wfg_rzezba"\n    onClicked: {\n      oknoPodkladow.close();\n      if (oknoDaneWysokosciowe.rodzaj === "ORTO")\n        oknoDaneWysokosciowe.rodzaj = "NMT";\n      oknoDaneWysokosciowe.open();\n    }\n  }\n\n  Rectangle {\n    Layout.fillWidth: true\n    Layout.topMargin: 6\n    Layout.preferredHeight: 1\n    color: oknoPodkladow.t.controlBorderColor\n  }\n\n  // ── C. inne ───────────────────────────────────────────────────────\n  QfPozycjaMenu {\n    Layout.fillWidth: true\n    t: oknoPodkladow.t\n    text: qsTr("Zdjęcie mapy lub plan bez georeferencji…")\n    ikona: "wfg_zdjecia"\n    onClicked: {\n      oknoPodkladow.close();\n      oknoGeoreferencji.otworz(null);\n    }\n  }\n\n  Text {\n    Layout.fillWidth: true\n    Layout.leftMargin: 8\n    text: qsTr("Dopasowanie po punktach. Podkład do orientacji w terenie, nie materiał pomiarowy.")\n    font: oknoPodkladow.t.tinyFont\n    color: oknoPodkladow.t.secondaryTextColor\n    wrapMode: Text.WordWrap\n  }\n}\n'), ('  title: qsTr("Podkłady i dane wysokościowe")\n', '  title: qsTr("Podkłady")\n')]), ('src/app/qml/QfBasemapScreen.qml', '4202e9fea6e61b0b3b9394266c92c138', '3fb733b2e7961b4e51a51148a34502ce', [('    {\n      group: qsTr("Mapy świata (XYZ)"),\n      items: [\n        { name: "OpenStreetMap", kind: "xyz", url: "https://tile.openstreetmap.org/{z}/{x}/{y}.png", zmax: 19 },\n        { name: "OpenTopoMap", kind: "xyz", url: "https://a.tile.opentopomap.org/{z}/{x}/{y}.png", zmax: 17 },\n        { name: "Esri World Imagery", kind: "xyz", url: "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", zmax: 19 },\n        { name: "Google Satellite", kind: "xyz", url: "https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}", zmax: 20 },\n        { name: "Google Hybrid", kind: "xyz", url: "https://mt1.google.com/vt/lyrs=y&x={x}&y={y}&z={z}", zmax: 20 },\n        { name: "Google Roads", kind: "xyz", url: "https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}", zmax: 20 }\n      ]\n    },\n', ''), ('  readonly property var presets: [\n    {\n      dzial: qsTr("Obraz terenu"),\n      opis: qsTr("Co widać z góry: zdjęcia lotnicze, cieniowanie, mapy."),\n      group: qsTr("Ortofotomapa i wskaźniki"),', '  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-ORDER] — najpierw kafle całego świata (z nich\n  // podkład wektorowy OSM, który projekt ma domyślnie), potem usługi GUGiK.\n  readonly property var presets: [\n    {\n      dzial: qsTr("Mapy świata"),\n      opis: qsTr("Kafle z sieci dla całego świata. Do pracy bez sieci: okno „Podkłady” → „Do pracy bez sieci”."),\n      group: qsTr("Kafle (wektorowe i XYZ)"),\n      items: [\n        { name: qsTr("OpenStreetMap — wektorowa (OpenFreeMap)"), kind: "osmvector", badge: "WEKTOR" },\n        { name: "OpenStreetMap", kind: "xyz", url: "https://tile.openstreetmap.org/{z}/{x}/{y}.png", zmax: 19 },\n        { name: "OpenTopoMap", kind: "xyz", url: "https://a.tile.opentopomap.org/{z}/{x}/{y}.png", zmax: 17 },\n        { name: "Esri World Imagery", kind: "xyz", url: "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", zmax: 19 },\n        { name: "Google Satellite", kind: "xyz", url: "https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}", zmax: 20 },\n        { name: "Google Hybrid", kind: "xyz", url: "https://mt1.google.com/vt/lyrs=y&x={x}&y={y}&z={z}", zmax: 20 },\n        { name: "Google Roads", kind: "xyz", url: "https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}", zmax: 20 }\n      ]\n    },\n    {\n      dzial: qsTr("Polska — GUGiK"),\n      opis: qsTr("Usługi Głównego Urzędu Geodezji i Kartografii (WMS), układ EPSG:2180: zdjęcia lotnicze, rzeźba, mapy."),\n      kreska: true,\n      group: qsTr("Ortofotomapa i wskaźniki"),'), ('  function addPreset(item) {\n    if (item.kind === "browse") {', '  function addPreset(item) {\n    // [WF-BASEMAP-ORDER] podkład wektorowy OSM — ten sam, który projekt ma domyślnie\n    if (item.kind === "osmvector") {\n      const wynik = mainWindow.ensureOsmBasemap("katalog", false);\n      if (wynik.disabled === true)\n        displayToast(qsTr("Podkład wektorowy OSM jest wyłączony w Ustawieniach → Teren"), "warning");\n      else\n        displayToast(wynik.opis !== undefined && wynik.opis !== "" ? wynik.opis : qsTr("Nie udało się dodać podkładu"), wynik.ok ? "info" : "warning");\n      if (wynik.ok)\n        basemapScreen.close();\n      return;\n    }\n    if (item.kind === "browse") {'), ('              text: modelData.kind.toUpperCase()\n', '              text: modelData.badge !== undefined ? modelData.badge : modelData.kind.toUpperCase()\n')]), ('src/app/qml/QfDaneWysokosciowe.qml', '6fdef8bc3cbfc277a361def47e107083', '69a65ee87468450ab5d0f5c77c9c6b1f', [('  title: oknoDaneWysokosciowe.rodzaj === "ORTO" ? qsTr("Ortofotomapa GUGiK") : qsTr("Dane wysokościowe")\n', '  // [WF-BASEMAP-ORDER] 29.12.2026 — jedno okno pobierania do pracy bez sieci\n  title: qsTr("Pobieranie do projektu")\n'), ('      model: [\n        {\n          "klucz": "NMT",\n          "etykieta": qsTr("NMT")\n        },\n        {\n          "klucz": "NMPT",\n          "etykieta": qsTr("NMPT")\n        },\n        {\n          "klucz": "CHM",\n          "etykieta": qsTr("CHM")\n        },\n        {\n          "klucz": "WARSTWICE",\n          "etykieta": qsTr("Warstwice")\n        },\n        {\n          "klucz": "ORTO",\n          "etykieta": qsTr("Ortofoto")\n        }\n      ]\n\n', '      model: [\n        {\n          "klucz": "ORTO",\n          "etykieta": qsTr("Ortofoto")\n        },\n        {\n          "klucz": "NMT",\n          "etykieta": qsTr("NMT")\n        },\n        {\n          "klucz": "NMPT",\n          "etykieta": qsTr("NMPT")\n        },\n        {\n          "klucz": "CHM",\n          "etykieta": qsTr("CHM")\n        },\n        {\n          "klucz": "WARSTWICE",\n          "etykieta": qsTr("Warstwice")\n        }\n      ]\n\n')])]


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    test_dir = Path(args[args.index("--katalog") + 1]) if "--katalog" in args else None
    plans = []
    done = 0
    for rel, before, after, edits in FILES:
        path = (test_dir / Path(rel).name) if test_dir else (REPO / rel)
        if not path.is_file():
            print(f"STOP: brak pliku {path}")
            return 1
        data = path.read_bytes()
        cur = md5(data)
        if cur == after:
            print(f"JUŻ ZAINSTALOWANE: {path}")
            done += 1
            continue
        if cur != before:
            print(f"STOP: {path} ma md5 {cur}, oczekiwane {before}. Nie nadpisuję cudzej pracy.")
            return 1
        text = data.decode("utf-8")
        for n, (old, new) in enumerate(edits, 1):
            c = text.count(old)
            if c != 1:
                print(f"STOP: {path.name}, zmiana {n}: kotwica występuje {c} razy (ma być 1).")
                return 1
            text = text.replace(old, new, 1)
        out = text.encode("utf-8")
        if md5(out) != after:
            print(f"STOP: {path.name}: wynik ma md5 {md5(out)}, oczekiwane {after} — nic nie zapisuję.")
            return 1
        plans.append((path, out))
        print(f"{path.name}: {cur} -> {after} ({len(edits)} zmian)")
    if done == len(FILES):
        return 0
    if done:
        print("STOP: tylko część plików jest zmieniona — sprawdź stan ręcznie.")
        return 1
    if "--zapisz" not in args:
        print("PRÓBA zakończona — nic nie zapisano. Zapis: --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for path, out in plans:
        backup = path.with_name(f"{path.name}.przed_{stamp}")
        shutil.copy2(path, backup)
        path.write_bytes(out)
        print(f"ZAPISANO {path} (kopia: {backup.name})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
