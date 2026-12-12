#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — ikona aparatu w nagłówku formularza [WF-FORM-CAMERA].

Piotr po terenie (Frontowa, 12.12, T2): pasek robienia zdjęć na samej górze
formularza przy dodawaniu obiektu, przyklejony do paska z przyciskami; albo
sama ikona aparatu.

Zmiana:
  * QfFeatureForm.qml — w nagłówku dodawania obiektu, po lewej obok ✕,
    ikona aparatu. Nagłówek się nie przewija, więc ikona jest zawsze pod
    ręką. Dotknięcie robi to samo, co przycisk aparatu przy polu zdjęcia
    (pierwszym widocznym w bieżącej zakładce formularza). Ikona jest widoczna
    tylko wtedy, gdy w bieżącej zakładce jest takie pole — czynność widoczna
    musi działać;
  * QfEditorWidgetExternalResource.qml — przycisk aparatu przy polu zdjęcia
    dostaje znacznik objectName "wfPhotoCapture";
  * gallery_relation_editor.qml — przycisk aparatu galerii załączników
    (relacja) dostaje ten sam znacznik.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_aparat_naglowek.py            # próba
  python3 2026-12-12_instaluj_aparat_naglowek.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

F_OLD_1 = '''
      Text {
        id: titleLabel
'''
F_NEW_1 = '''
      // WorkField 12.12.2026 — [WF-FORM-CAMERA] aparat w nagłówku (Frontowa,
      // T2). Naciska przycisk aparatu pierwszego widocznego pola zdjęcia
      // (objectName "wfPhotoCapture") w bieżącej zakładce. Widoczny tylko,
      // gdy takie pole jest — szukanie co 1,5 s, bo widoczność pól zmienia
      // się z warunkami formularza.
      QfToolButton {
        id: formCameraButton

        property var photoTarget: null

        function findPhotoCapture(item) {
          if (!item)
            return null;
          if (item.objectName === "wfPhotoCapture" && item.visible && item.enabled)
            return item;
          const kids = item.children;
          for (let i = 0; kids && i < kids.length; i++) {
            const found = findPhotoCapture(kids[i]);
            if (found)
              return found;
          }
          return null;
        }

        function refreshTarget() {
          photoTarget = form.state === 'Add' ? findPhotoCapture(swipeView.currentItem) : null;
        }

        Layout.alignment: Qt.AlignTop | Qt.AlignLeft
        visible: form.state === 'Add' && photoTarget !== null
        width: QfTheme.toolButtonSize
        height: QfTheme.toolButtonSize
        round: true

        iconSource: QfTheme.getThemeVectorIcon("ic_camera_photo_black_24dp")
        iconColor: "white"
        bgcolor: QfTheme.mainColor

        Timer {
          interval: 1500
          repeat: true
          triggeredOnStart: true
          running: form.visible && form.state === 'Add'
          onTriggered: formCameraButton.refreshTarget()
        }

        Connections {
          target: swipeView
          function onCurrentIndexChanged() {
            formCameraButton.refreshTarget();
          }
        }

        onVisibleChanged: console.log("WorkField [WF-FORM-CAMERA]: header camera " + (visible ? "shown" : "hidden"))

        onClicked: {
          refreshTarget();
          if (photoTarget) {
            console.log("WorkField [WF-FORM-CAMERA]: capture");
            photoTarget.clicked();
          }
        }
      }

      Text {
        id: titleLabel
'''
F_OLD_2 = '''        readonly property real leftSide: closeButton.width + (przyciskPodniesienia.visible ? przyciskPodniesienia.width : 0)
'''
F_NEW_2 = '''        readonly property real leftSide: closeButton.width + (przyciskPodniesienia.visible ? przyciskPodniesienia.width : 0) + (formCameraButton.visible ? formCameraButton.width : 0)
'''

E_OLD_1 = '''  QfToolButton {
    id: cameraButton
'''
E_NEW_1 = '''  QfToolButton {
    id: cameraButton
    objectName: "wfPhotoCapture" // WorkField 12.12.2026 — [WF-FORM-CAMERA] cel aparatu z nagłówka formularza
'''

G_OLD_1 = '''  headerActions: [
    QfToolButton {
'''
G_NEW_1 = '''  headerActions: [
    QfToolButton {
      objectName: "wfPhotoCapture" // WorkField 12.12.2026 — [WF-FORM-CAMERA] cel aparatu z nagłówka formularza
'''

FILES = [
    ("src/gui/qml/QfFeatureForm.qml", "edad4e89bf84514d230baa102c6adf0f", "F", [(F_OLD_1, F_NEW_1), (F_OLD_2, F_NEW_2)]),
    ("src/gui/qml/editorwidgets/QfEditorWidgetExternalResource.qml", "e952a89d366e832814732258e82b4561", "E", [(E_OLD_1, E_NEW_1)]),
    ("src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml", "e9ebce3f75ea5efe5334cbb3148c7e0b", "G", [(G_OLD_1, G_NEW_1)]),
]
MD5_PO = {"F": "30105b1dd336ccc8bc432740f12b0e81", "E": "26d55ee599045133bdf8db2c05349366", "G": "c8825175d2c65622ebc1ea9554a46f32"}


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
