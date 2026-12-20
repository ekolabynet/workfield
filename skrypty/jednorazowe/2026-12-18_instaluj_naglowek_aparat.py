#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-HEADER-ATTACH] 18.12.2026 — nagłówek formularza dodawania: nazwa warstwy w jednej linii,
obok ✓ przycisk aparatu (dodaj załącznik).

Prośba Piotra 18.12 (teren): zamiast „Dodaj obiekt na dane__rembertow_tabela_te / renowa_FR”
w trzech liniach — sama nazwa warstwy w jednej linii (najpierw mniejsza czcionka, potem skrót
w środku), a obok zielonego ✓ okrągły przycisk aparatu, który robi to samo co aparat galerii
załączników na dole formularza.
Bez zegara: galeria zgłasza się sama do formularza ([WF-FORM-CAMERA] z 12.12 szukał co 1,5 s).
Przycisk aparatu galerii i przycisk w nagłówku wołają tę samą funkcję wfStartCapture() (v2).
Pliki: src/gui/qml/QfFeatureForm.qml, …/relationeditors/gallery_relation_editor.qml (stan 0.16.0).
Użycie (z dowolnego katalogu):  python3 2026-12-18_instaluj_naglowek_aparat.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

FILES = [
    ('src/gui/qml/QfFeatureForm.qml', '28c14e2c0f84e0ae4f7fd67278a526d2', 'f0', [
        ('  property alias currentTab: swipeView.currentIndex\n',
         '  property alias currentTab: swipeView.currentIndex\n\n  // WorkFieldGIS 18.12.2026 [WF-HEADER-ATTACH] — galerie załączników w tym formularzu zgłaszają się\n  // same (gallery_relation_editor.qml), bez przeszukiwania drzewa co 1,5 s jak w [WF-FORM-CAMERA].\n  // Przycisk aparatu obok ✓ w nagłówku dodawania naciska aparat pierwszej czynnej galerii.\n  property var wfAttachTargets: []\n  readonly property var wfAttachTarget: {\n    for (let i = 0; i < wfAttachTargets.length; i++) {\n      const t = wfAttachTargets[i];\n      if (t && t.wfCanAttach)\n        return t;\n    }\n    return null;\n  }\n  function wfRegisterAttach(target) {\n    if (wfAttachTargets.indexOf(target) >= 0)\n      return;\n    const list = wfAttachTargets.slice();\n    list.push(target);\n    wfAttachTargets = list;\n  }\n  function wfUnregisterAttach(target) {\n    wfAttachTargets = wfAttachTargets.filter(function (t) {\n      return t !== target;\n    });\n  }\n'),
        ('        readonly property real rightSide: (saveButtonRight.visible ? saveButtonRight.width + 8 : 0) + (featureFormMenuButton.visible ? featureFormMenuButton.width : 0)',
         '        readonly property real rightSide: (saveButtonRight.visible ? saveButtonRight.width + 8 : 0) + (featureFormMenuButton.visible ? featureFormMenuButton.width : 0) + (attachButton.visible ? attachButton.width + 8 : 0)'),
        ("          if (form.state === 'Add')\n            qsTr('Add feature on %1').arg(layerName);",
         "          if (form.state === 'Add')\n            layerName; // [WF-HEADER-ATTACH] sama nazwa warstwy, jedna linia"),
        ('        fontSizeMode: Text.Fit\n        wrapMode: Text.Wrap\n        elide: Label.ElideRight\n        horizontalAlignment: Qt.AlignHCenter',
         '        // [WF-HEADER-ATTACH] jedna linia: najpierw mniejsza czcionka, potem skrót w środku nazwy\n        fontSizeMode: Text.HorizontalFit\n        minimumPixelSize: 12\n        wrapMode: Text.NoWrap\n        maximumLineCount: 1\n        elide: Text.ElideMiddle\n        horizontalAlignment: Qt.AlignHCenter'),
        ('\n      Item {\n        Layout.preferredWidth: 8\n        Layout.preferredHeight: 1\n        visible: saveButtonRight.visible\n      }',
         '\n      // [WF-HEADER-ATTACH] aparat (załącznik) obok ✓ przy dodawaniu obiektu\n      QfToolButton {\n        id: attachButton\n        Layout.alignment: Qt.AlignTop | Qt.AlignRight\n        Layout.leftMargin: 8\n        visible: form.state === \'Add\' && form.wfAttachTarget !== null\n        width: QfTheme.toolButtonSize\n        height: QfTheme.toolButtonSize\n        clip: true\n        round: true\n        iconSource: QfTheme.getThemeVectorIcon("ic_camera_photo_black_24dp")\n        iconColor: "white"\n        bgcolor: QfTheme.mainColor\n        onClicked: {\n          Qt.inputMethod.hide();\n          if (form.wfAttachTarget)\n            form.wfAttachTarget.wfStartCapture();\n        }\n      }\n\n      Item {\n        Layout.preferredWidth: 8\n        Layout.preferredHeight: 1\n        visible: saveButtonRight.visible\n      }'),
    ]),
    ('src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml', '44e3b76308a557929353b096288efe7b', 'f1', [
        ('  Component.onDestruction: {\n    stopAllMedia();\n    relationCameraLoader.active = false;',
         '  // WorkFieldGIS 18.12.2026 [WF-HEADER-ATTACH] — zgłoszenie do najbliższego formularza\n  // (QfFeatureForm.wfAttachTargets), żeby przycisk aparatu obok ✓ wiedział, którą galerię nacisnąć.\n  property var wfAttachForm: null\n  readonly property bool wfCanAttach: isEnabled // isEnabled pochodzi z ładowarki pola, formularz go nie widzi\n  function wfTryRegister() {\n    if (wfAttachForm)\n      return;\n    let p = relationEditor.parent;\n    while (p && p.wfAttachTargets === undefined)\n      p = p.parent;\n    if (p) {\n      wfAttachForm = p;\n      p.wfRegisterAttach(relationEditor);\n    }\n  }\n  function wfStartCapture() {\n    // [WF-TIME] 15.12.2026 — zapis obiektu nadrzędnego przed uruchomieniem aparatu\n    const wfp = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null;\n    if (wfp)\n      wfp.wfLap("");\n    const parentReady = prepareParent();\n    if (wfp)\n      wfp.wfLap("capture parent save");\n    if (!parentReady)\n      return;\n    switch (referencingFeatureListModel.attachmentDocumentViewer) {\n    case QfEditorWidgetExternalResource.DocumentVideo:\n      captureVideo();\n      break;\n    case QfEditorWidgetExternalResource.DocumentAudio:\n      captureAudio();\n      break;\n    default:\n      capturePhoto();\n      break;\n    }\n  }\n  Component.onCompleted: wfTryRegister()\n  onParentChanged: wfTryRegister()\n\n  Component.onDestruction: {\n    if (wfAttachForm)\n      wfAttachForm.wfUnregisterAttach(relationEditor);\n    stopAllMedia();\n    relationCameraLoader.active = false;'),
        ('      onClicked: {\n        // [WF-TIME] 15.12.2026 — zapis obiektu nadrzędnego przed uruchomieniem aparatu\n        const wfp = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null;\n        if (wfp)\n          wfp.wfLap("");\n        const parentReady = prepareParent();\n        if (wfp)\n          wfp.wfLap("capture parent save");\n        if (!parentReady) {\n          return;\n        }\n\n        switch (referencingFeatureListModel.attachmentDocumentViewer) {\n        case QfEditorWidgetExternalResource.DocumentVideo:\n          captureVideo();\n          break;\n        case QfEditorWidgetExternalResource.DocumentAudio:\n          captureAudio();\n          break;\n        default:\n          capturePhoto();\n          break;\n        }\n      }',
         '      // [WF-HEADER-ATTACH] ta sama funkcja co przycisk aparatu w nagłówku formularza\n      onClicked: relationEditor.wfStartCapture()'),
    ]),
]

MD5_PO = {
    'f0': '50fca14a85854628831c505c9c924885',
    'f1': '4a7504d34b15738e825dd521a4a92fa6',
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
