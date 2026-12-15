#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-REMEMBER-BACK] 15.12.2026 — cofnięcie pinezek „zapamiętaj” przy każdym polu i aparatu w nagłówku formularza.

Decyzja Piotra (teren Frontowa, 15.12, 13:14): „Usuwamy pinezki — zapamiętaj przy każdym polu — i przycisk aparatu
w nagłówku”. Cofa:
  [WF-REMEMBER-ALL]    a5757cb  pinezka przy każdym polu (wraca zasada QGIS: tylko pola z jawną polityką)
  [WF-REMEMBER-HEADER] b4913f3  pinezka w nagłówku (bez pinezek pól nie miałaby czego przełączać; wraca menu)
  [WF-FORM-CAMERA]     bade427  aparat w nagłówku z przeszukiwaniem formularza co 1,5 s
Zostaje [WF-REMEMBER-NO-IDENTITY] z 14.12: uuid i klucz pliku nigdy nie są zapamiętywane.

Użycie (z dowolnego katalogu):  python3 instaluj_bez_pinezek_i_aparatu.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

FORM_EDITS = [
("""        const bool canRemember = !mLayer->editFormConfig().readOnly( fieldIndex ) && !rememberFileKey && !FeatureIdentity::isIdentityField( mLayer->fields().at( fieldIndex ).name() );
""", """        // WorkFieldGIS 15.12.2026 [WF-REMEMBER-BACK] — wraca zasada sprzed 12.12: pinezka tylko przy polu z jawną
        // polityką ponownego użycia (albo w projekcie QGIS < 4); uuid i klucz pliku nadal nigdy.
        const bool canRemember = ( mLayer->editFormConfig().reuseLastValuePolicy( fieldIndex ) != Qgis::AttributeFormReuseLastValuePolicy::NotAllowed || QgsProject::instance()->lastSaveVersion().majorVersion() < 4 ) && !rememberFileKey && !FeatureIdentity::isIdentityField( mLayer->fields().at( fieldIndex ).name() );
"""),
]

MODEL_EDITS = [
("""        // WorkFieldGIS 12.12.2026 [WF-REMEMBER-ALL] — bez odrzucania pól
        // z domyślnym NotAllowed (QGIS 4); patrz qfattributeformmodelbase.cpp.
""", """        // WorkFieldGIS 15.12.2026 [WF-REMEMBER-BACK] — jak przed 12.12
        if ( config.reuseLastValuePolicy( index.row() ) == Qgis::AttributeFormReuseLastValuePolicy::NotAllowed && mProject->lastSaveVersion().majorVersion() >= 4 )
        {
          return false;
        }
"""),
]

INFO_EDITS = [
("""          // WorkFieldGIS 12.12.2026 [WF-REMEMBER-ALL] — zapamiętane pola wracają
          // także z domyślnym NotAllowed (QGIS 4); pomijamy tylko pola, których
          // już nie ma w warstwie.
          if ( vlayer->fields().indexFromName( fieldName ) >= 0 )
""", """          // WorkFieldGIS 15.12.2026 [WF-REMEMBER-BACK] — jak przed 12.12
          if ( config.reuseLastValuePolicy( vlayer->fields().indexFromName( fieldName ) ) != Qgis::AttributeFormReuseLastValuePolicy::NotAllowed || project->lastSaveVersion().majorVersion() < 4 )
"""),
]

QML_EDITS = [('\n        onClicked: {\n          allRemembered = !allRemembered;\n          if (allRemembered) {\n            form.model.activateAllRememberValues();\n            displayToast(qsTr("Zapamiętywanie włączone we wszystkich polach — następny obiekt dostanie ostatnie wartości"));\n          } else {\n            form.model.deactivateAllRememberValues();\n            displayToast(qsTr("Zapamiętywanie wyłączone we wszystkich polach"));\n          }\n          projectInfo.saveLayerRememberedFields(form.model.featureModel.currentLayer);\n          console.log("WorkField [WF-REMEMBER-HEADER]: all remembered = " + allRemembered);\n        }\n      }\n', '\n        onClicked: {\n          featureFormMenu.popup(featureFormMenuButton.x + featureFormMenuButton.width - featureFormMenuButton.width, featureFormMenuButton.y);\n        }\n      }\n'), ('        visible: isVisible\n\n        // WorkField 12.12.2026 — [WF-REMEMBER-HEADER] pinezka zamiast trzech\n        // kropek (Piotr: „kropki są kompletnie nieintuicyjne”). Jedno dotknięcie\n        // zapamiętuje wszystkie pola, drugie wyłącza zapamiętywanie.\n        property bool allRemembered: false\n\n        iconSource: QfTheme.getThemeVectorIcon("ic_pin_black_24dp")\n        iconColor: allRemembered ? "white" : QfTheme.mainTextColor\n        bgcolor: allRemembered ? QfTheme.mainColor : "transparent"\n        round: true\n\n        onClicked: {\n', '        visible: isVisible\n\n        iconSource: QfTheme.getThemeVectorIcon("ic_dot_menu_black_24dp")\n        iconColor: QfTheme.mainTextColor\n\n        onClicked: {\n'), ('        Layout.preferredHeight: parent.height\n        // [WF-WINDOW-FRAME] centred: pad the shorter side\n        readonly property real leftSide: closeButton.width + (przyciskPodniesienia.visible ? przyciskPodniesienia.width : 0) + (formCameraButton.visible ? formCameraButton.width : 0)\n        readonly property real rightSide: (saveButtonRight.visible ? saveButtonRight.width + 8 : 0) + (featureFormMenuButton.visible ? featureFormMenuButton.width : 0)\n        Layout.leftMargin: Math.max(0, rightSide - leftSide)\n', '        Layout.preferredHeight: parent.height\n        // [WF-WINDOW-FRAME] centred: pad the shorter side\n        readonly property real leftSide: closeButton.width + (przyciskPodniesienia.visible ? przyciskPodniesienia.width : 0)\n        readonly property real rightSide: (saveButtonRight.visible ? saveButtonRight.width + 8 : 0) + (featureFormMenuButton.visible ? featureFormMenuButton.width : 0)\n        Layout.leftMargin: Math.max(0, rightSide - leftSide)\n'), ('      }\n\n      // WorkField 12.12.2026 — [WF-FORM-CAMERA] aparat w nagłówku (Frontowa,\n      // T2). Naciska przycisk aparatu pierwszego widocznego pola zdjęcia\n      // (objectName "wfPhotoCapture") w bieżącej zakładce. Widoczny tylko,\n      // gdy takie pole jest — szukanie co 1,5 s, bo widoczność pól zmienia\n      // się z warunkami formularza.\n      QfToolButton {\n        id: formCameraButton\n\n        property var photoTarget: null\n\n        function findPhotoCapture(item) {\n          if (!item)\n            return null;\n          if (item.objectName === "wfPhotoCapture" && item.visible && item.enabled)\n            return item;\n          const kids = item.children;\n          for (let i = 0; kids && i < kids.length; i++) {\n            const found = findPhotoCapture(kids[i]);\n            if (found)\n              return found;\n          }\n          return null;\n        }\n\n        function refreshTarget() {\n          photoTarget = form.state === \'Add\' ? findPhotoCapture(swipeView.currentItem) : null;\n        }\n\n        Layout.alignment: Qt.AlignTop | Qt.AlignLeft\n        visible: form.state === \'Add\' && photoTarget !== null\n        width: QfTheme.toolButtonSize\n        height: QfTheme.toolButtonSize\n        round: true\n\n        iconSource: QfTheme.getThemeVectorIcon("ic_camera_photo_black_24dp")\n        iconColor: "white"\n        bgcolor: QfTheme.mainColor\n\n        Timer {\n          interval: 1500\n          repeat: true\n          triggeredOnStart: true\n          running: form.visible && form.state === \'Add\'\n          onTriggered: formCameraButton.refreshTarget()\n        }\n\n        Connections {\n          target: swipeView\n          function onCurrentIndexChanged() {\n            formCameraButton.refreshTarget();\n          }\n        }\n\n        onVisibleChanged: console.log("WorkField [WF-FORM-CAMERA]: header camera " + (visible ? "shown" : "hidden"))\n\n        onClicked: {\n          refreshTarget();\n          if (photoTarget) {\n            console.log("WorkField [WF-FORM-CAMERA]: capture");\n            photoTarget.clicked();\n          }\n        }\n      }\n\n      Text {\n        id: titleLabel\n', '      }\n\n      Text {\n        id: titleLabel\n')]

FILES = [
    ("src/gui/qfattributeformmodelbase.cpp", "d56f7cce18c7e36b2a08f121ecbf5bb8", "form", FORM_EDITS),
    ("src/core/qffeaturemodel.cpp", "668c9429807945e77ada3eda796c26b6", "model", MODEL_EDITS),
    ("src/core/qfprojectinfo.cpp", "ce2a91b97bb354879e1d7347b9567a62", "info", INFO_EDITS),
    ("src/gui/qml/QfFeatureForm.qml", "30105b1dd336ccc8bc432740f12b0e81", "qml", QML_EDITS),
]

MD5_PO = {
    "form": "3b8e885e116f39294c9ad7fb8f552e44",
    "model": "5d263775de512283aa8527c783b5249e",
    "info": "10bef7e7cb2cbd2f96efe763e495b96b",
    "qml": "bf626ff139956f8a8b232a9163d9c464",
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
