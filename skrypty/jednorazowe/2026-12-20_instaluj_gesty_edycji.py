#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-DOUBLETAP-EDIT] [WF-LONGPRESS-MOVE] [WF-MOVE-BUTTON] 20.12.2026 — gesty edycji na mapie (najpierw DEV).

Piotr 20.12: dwukrotne stuknięcie w obiekt przy włączonej edycji warstwy otwiera od razu formularz do edycji
(pojedyncze — do przeglądania, jak dotąd); przytrzymanie palca — przenoszenie; do tego przycisk „Przenieś”.
  - src/app/qml/QgisMobileapp.qml: w trybie rysowania (ołówek) na obiekcie warstwy rysowanej:
    dwukrotne stuknięcie = formularz w edycji, przytrzymanie = przenoszenie (celownik + zatwierdź/anuluj);
    poza takim obiektem gesty bez zmian (przybliżenie, menu mapy);
  - src/gui/qml/QfNavigationBar.qml: przycisk „Przenieś” na pasku formularza obiektu (był tylko w menu ⋮).
Użycie (z dowolnego katalogu):  python3 2026-12-20_instaluj_gesty_edycji.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"
EDITS = [
 [
  "src/app/qml/QgisMobileapp.qml",
  "433a7ec2fa6a42450a87889f29aeb7f1",
  [
   [
    "      console.log(\"WorkField [WF-DEFER-FORM]: formularz dodawania dostaje warstwę\");\n    }\n  }\n",
    "      console.log(\"WorkField [WF-DEFER-FORM]: formularz dodawania dostaje warstwę\");\n    }\n  }\n  // WorkFieldGIS 20.12.2026 [WF-DOUBLETAP-EDIT] [WF-LONGPRESS-MOVE] — w trybie rysowania (ołówek przy warstwie)\n  // gesty na obiekcie TEJ warstwy: dwukrotne stuknięcie otwiera formularz od razu do edycji, przytrzymanie palca\n  // włącza przenoszenie (mapa pod celownik i zatwierdzenie). Pojedyncze stuknięcie, gesty poza obiektem\n  // i gesty na innych warstwach działają jak dotąd (przybliżenie, menu mapy). Własne wskazanie\n  // (wfGestureIdentify) nie rusza listy obiektów, dopóki gest nie trafi w obiekt warstwy rysowanej.\n  QfMultiFeatureListModel {\n    id: wfGestureModel\n  }\n  QfIdentifyTool {\n    id: wfGestureIdentify\n    mapSettings: mapCanvas.mapSettings\n    model: wfGestureModel\n    searchRadiusMm: 3\n  }\n  function wfActiveFeatureAt(point) {\n    const layer = dashBoard.activeLayer;\n    if (stateMachine.state !== \"digitize\" || !layer || layer.readOnly)\n      return null;\n    if (featureListForm.canvasOperationRequested || overlayFeatureFormDrawer.opened || featureListForm.state === \"FeatureFormEdit\")\n      return null;\n    wfGestureIdentify.identify(point);\n    // role QfMultiFeatureListModel: FeatureIdRole = Qt::UserRole + 1 (257), LayerRole = Qt::UserRole + 6 (262)\n    for (let i = 0; i < wfGestureModel.rowCount(); i++) {\n      const idx = wfGestureModel.index(i, 0);\n      const l = wfGestureModel.data(idx, 262);\n      if (l && l.id === layer.id)\n        return wfGestureModel.data(idx, 257);\n    }\n    return null;\n  }\n  function wfDoubleTapEdit(point) {\n    const fid = wfActiveFeatureAt(point);\n    if (fid === null || fid === undefined)\n      return false;\n    const layer = dashBoard.activeLayer;\n    if (trackingModel.featureInTracking(layer, fid)) {\n      displayToast(qsTr(\"Stop tracking this feature to edit attributes\"));\n      return true;\n    }\n    featureListForm.multiSelection = false;\n    featureListForm.model.setFeatures(layer, '@id = ' + fid);\n    featureListForm.selection.focusedItem = 0;\n    featureListForm.state = \"FeatureForm\";\n    Qt.callLater(() => {\n      if (featureListForm.state === \"FeatureForm\")\n        featureListForm.state = \"FeatureFormEdit\";\n    });\n    console.log(\"WorkField [WF-DOUBLETAP-EDIT]: \" + layer.name + \" fid \" + fid);\n    return true;\n  }\n  function wfLongPressMove(point) {\n    const fid = wfActiveFeatureAt(point);\n    if (fid === null || fid === undefined)\n      return false;\n    const layer = dashBoard.activeLayer;\n    if (trackingModel.featureInTracking(layer, fid)) {\n      displayToast(qsTr(\"Stop tracking this feature to edit geometry\"));\n      return true;\n    }\n    featureListForm.model.setFeatures(layer, '@id = ' + fid);\n    featureListForm.selection.focusedItem = 0;\n    featureListForm.multiSelection = true;\n    featureListForm.selection.toggleSelectedItem(0);\n    featureListForm.state = \"FeatureList\";\n    moveFeaturesToolbar.initializeMoveFeatures();\n    displayToast(qsTr(\"Przenoszenie: przesuń mapę, aż obiekt będzie pod celownikiem, i zatwierdź\"));\n    console.log(\"WorkField [WF-LONGPRESS-MOVE]: \" + layer.name + \" fid \" + fid);\n    return true;\n  }\n"
   ],
   [
    "          mapCanvasWrapper.zoomByFactor(Qt.point(point.x, point.y), 0.8);\n",
    "          if (mainWindow.wfDoubleTapEdit(point)) // [WF-DOUBLETAP-EDIT]\n            return;\n          mapCanvasWrapper.zoomByFactor(Qt.point(point.x, point.y), 0.8);\n"
   ],
   [
    "          if (geometryEditorsToolbar.canvasLongPressed(point)) {\n            return;\n          }\n          canvasMenu.point",
    "          if (geometryEditorsToolbar.canvasLongPressed(point)) {\n            return;\n          }\n          if (mainWindow.wfLongPressMove(point)) // [WF-LONGPRESS-MOVE]\n            return;\n          canvasMenu.point"
   ]
  ],
  "d652bf79d45a54e5d860b93de8bc7039"
 ],
 [
  "src/gui/qml/QfNavigationBar.qml",
  "f18320a85a6ef1ea3131516f08e2a645",
  [
   [
    "(editGeomButton.visible ? editGeomButton.width : 0) + (digitizeToggle.visible",
    "(editGeomButton.visible ? editGeomButton.width : 0) + (moveButton.visible ? moveButton.width : 0) + (digitizeToggle.visible"
   ],
   [
    "    anchors.right: editGeomButton.left\n    anchors.top: parent.top\n    anchors.topMargin: toolBar.topMargin + 5\n\n    iconSource: Theme.getThemeVectorIcon(\"ic_create_white_24dp\")",
    "    anchors.right: moveButton.left\n    anchors.top: parent.top\n    anchors.topMargin: toolBar.topMargin + 5\n\n    iconSource: Theme.getThemeVectorIcon(\"ic_create_white_24dp\")"
   ],
   [
    "  QfToolButton {\n    id: editGeomButton\n",
    "  QfToolButton {\n    id: moveButton\n\n    // WorkFieldGIS 20.12.2026 [WF-MOVE-BUTTON] — „Przenieś” wprost na pasku formularza (było tylko w menu ⋮);\n    // widoczny tam, gdzie edycja geometrii obiektu\n    visible: editGeomButton.visible\n    anchors.right: editGeomButton.left\n    anchors.top: parent.top\n    anchors.topMargin: toolBar.topMargin + 5\n\n    iconSource: Theme.getThemeVectorIcon(\"ic_move_white_24dp\")\n    iconColor: Theme.mainOverlayColor\n\n    width: visible ? QfTheme.toolButtonSize : 0\n    height: QfTheme.toolButtonSize\n    clip: true\n\n    onClicked: toolBar.moveClicked()\n  }\n\n  QfToolButton {\n    id: editGeomButton\n"
   ]
  ],
  "d494fcf13e67c502988130f1efbed602"
 ]
]


def md5(b):
    return hashlib.md5(b).hexdigest()


def main():
    args = sys.argv[1:]
    repo = args[args.index("--repo") + 1] if "--repo" in args else REPO
    write = "--zapisz" in args
    todo = []
    for rel, before, edits, after in EDITS:
        p = os.path.join(repo, rel)
        data = open(p, "rb").read()
        m = md5(data)
        if m == after:
            print("JUŻ ZAINSTALOWANE: %s" % rel)
            continue
        if m != before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, m, before))
            return 1
        t = data.decode("utf-8")
        for old, new in edits:
            if t.count(old) != 1:
                print("STOP: %s: kotwica występuje %d razy: %r" % (rel, t.count(old), old[:60]))
                return 1
            t = t.replace(old, new)
        if md5(t.encode("utf-8")) != after:
            print("STOP: %s: wynik ma inne md5 niż oczekiwane" % rel)
            return 1
        todo.append((p, rel, t))
    if not todo:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    for p, rel, t in todo:
        print("%s: zmiana gotowa, md5 po %s" % (rel, md5(t.encode("utf-8"))))
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for p, rel, t in todo:
        shutil.copy2(p, "%s.przed_%s" % (p, stamp))
        open(p, "wb").write(t.encode("utf-8"))
        print("ZAPISANO: %s" % rel)
    return 0


if __name__ == "__main__":
    sys.exit(main())
