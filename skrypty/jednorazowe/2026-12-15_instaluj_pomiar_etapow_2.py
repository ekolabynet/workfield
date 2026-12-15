#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-TIME] 15.12.2026 — pomiar etapów, część 2 (tylko pomiar, bez zmian działania).

Pierwszy pomiar etapów pokazał, gdzie ginie czas, ale nie co go zabiera:
  - odczyt projektu 5,9 s: teraz czas odczytu każdej warstwy osobno („layer NAZWA N ms”, tylko od 30 ms);
  - obsługa „projekt wczytany” 2,4 s: znacznik „ended reached X” na wejściu każdej obsługi — czas między
    kolejnymi znacznikami to czas obsługi poprzedniej (liczy się godzina wpisu w dzienniku);
  - przestój przed aparatem 1–2 s: czas zapisu obiektu nadrzędnego („capture parent save”);
  - zapis formularza: „form about-to-save / create / save / created-handlers / saved-handlers / confirmed-handlers”;
  - ostrzeżenia o stanie projektu po wczytaniu: „post-load state warnings”.
Wymaga wcześniej zainstalowanej łatki 2026-12-15_instaluj_pomiar_etapow.py.

Użycie (z dowolnego katalogu):  python3 2026-12-15_instaluj_pomiar_etapow_2.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

FILES = [
    ('src/app/qml/QfSettingsObjects.qml', 'adbee3e9bc0c43aaf1e7245f585f036c', 'f0', [
        ('\n    function onLoadProjectEnded(path, name) {\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached settings-objects"); // [WF-TIME]\n'),
    ]),
    ('src/app/qml/QfPrzepis.qml', 'f123a8637a5fdc676867ee11aca9a74f', 'f1', [
        ('\n    function onLoadProjectEnded(path, name) {\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached recipe"); // [WF-TIME]\n'),
    ]),
    ('src/app/qml/QfDashBoard.qml', 'f291e576f254d343daf339c8d0ed2aad', 'f2', [
        ('\n            function onLoadProjectEnded() {\n',
         '\n            function onLoadProjectEnded() {\n              if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached dashboard"); // [WF-TIME]\n'),
    ]),
    ('src/app/qml/QfQuickCaptureBar.qml', 'eff252796ca3bddd5c50b4064d25bc37', 'f3', [
        ('\n    function onLoadProjectEnded(path, name) {\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached capture-bar"); // [WF-TIME]\n'),
    ]),
    ('src/app/qml/QfMainDrawer.qml', '878f15b8b8797a133200bc2e48e769a4', 'f4', [
        ('\n    function onLoadProjectEnded(path, name) {\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached drawer-1"); // [WF-TIME]\n'),
        ('\n        function onLoadProjectEnded(path, name) {\n',
         '\n        function onLoadProjectEnded(path, name) {\n          if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached drawer-2"); // [WF-TIME]\n'),
        ('\n          function onLoadProjectEnded(path, name) { snapStan.odswiez(); }\n',
         '\n          function onLoadProjectEnded(path, name) {\n            if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached drawer-3"); // [WF-TIME]\n            snapStan.odswiez();\n          }\n'),
    ]),
    ('src/app/qml/QfSekcjaModulow.qml', '67dc3fc1e65cb888bbd6f4a76be457d9', 'f5', [
        ('\n    function onLoadProjectEnded(path, name) {\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached modules"); // [WF-TIME]\n'),
    ]),
    ('src/app/qml/QfKontrolaProjektu.qml', '0dae921dee1a07f4f336c5efd017e61c', 'f6', [
        ('\n    function onLoadProjectEnded(path, name) {\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached project-check"); // [WF-TIME]\n'),
    ]),
    ('src/app/qml/QgisMobileapp.qml', '90d44ac9a04a9657f5157d523f6c8d10', 'f7', [
        ('\n            function onLoadProjectEnded(path, name) { nakladanieButton.odswiez(); }\n',
         '\n            function onLoadProjectEnded(path, name) {\n              if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached main-1"); // [WF-TIME]\n              nakladanieButton.odswiez();\n            }\n'),
        ('\n    function onLoadProjectEnded(path, name) {\n      mainWindow.refreshProjectTitle();\n',
         '\n    function onLoadProjectEnded(path, name) {\n      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached main-2"); // [WF-TIME]\n      mainWindow.refreshProjectTitle();\n'),
        ('\n        let o = [];\n        try {\n          const st = mainWindow.wfProjectState(); // [WF-STATE-ONCE]\n          o = (st && st.ostrzezenia) ? st.ostrzezenia : [];\n        } catch (e) {\n          return;\n        }\n',
         '\n        let o = [];\n        mainWindow.wfLap(""); // [WF-TIME]\n        try {\n          const st = mainWindow.wfProjectState(); // [WF-STATE-ONCE]\n          o = (st && st.ostrzezenia) ? st.ostrzezenia : [];\n        } catch (e) {\n          return;\n        }\n        mainWindow.wfLap("post-load state warnings");\n'),
    ]),
    ('src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml', '07d0d85fd17cbee0afc268e0adb7c2f1', 'f8', [
        ('\n      onClicked: {\n        if (!prepareParent()) {\n          return;\n        }\n\n        switch (referencingFeatureListModel.attachmentDocumentViewer) {\n',
         '\n      onClicked: {\n        // [WF-TIME] 15.12.2026 — zapis obiektu nadrzędnego przed uruchomieniem aparatu\n        const wfp = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null;\n        if (wfp)\n          wfp.wfLap("");\n        const parentReady = prepareParent();\n        if (wfp)\n          wfp.wfLap("capture parent save");\n        if (!parentReady) {\n          return;\n        }\n\n        switch (referencingFeatureListModel.attachmentDocumentViewer) {\n'),
    ]),
    ('src/gui/qml/QfFeatureForm.qml', 'bf626ff139956f8a8b232a9163d9c464', 'f9', [
        ("\n    aboutToSave();\n    master.ignoreChanges = true;\n    let isSuccess = false;\n    let errorPushed = false;\n    if (form.state === 'Add' && !featureCreated) {\n      if (!model.featureModel.featureAdditionLocked) {\n        isSuccess = model.create();\n        featureCreated = isSuccess;\n        if (isSuccess) {\n          created();\n        }\n",
         '\n    // [WF-TIME] 15.12.2026 — etapy zapisu formularza\n    const wf = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null;\n    if (wf)\n      wf.wfLap("");\n    aboutToSave();\n    if (wf)\n      wf.wfLap("form about-to-save");\n    master.ignoreChanges = true;\n    let isSuccess = false;\n    let errorPushed = false;\n    if (form.state === \'Add\' && !featureCreated) {\n      if (!model.featureModel.featureAdditionLocked) {\n        isSuccess = model.create();\n        if (wf)\n          wf.wfLap("form create");\n        featureCreated = isSuccess;\n        if (isSuccess) {\n          created();\n          if (wf)\n            wf.wfLap("form created-handlers");\n        }\n'),
        ('\n      isSuccess = model.save();\n      if (isSuccess) {\n        saved();\n      }\n    }\n    master.ignoreChanges = false;\n',
         '\n      isSuccess = model.save();\n      if (wf)\n        wf.wfLap("form save");\n      if (isSuccess) {\n        saved();\n        if (wf)\n          wf.wfLap("form saved-handlers");\n      }\n    }\n    master.ignoreChanges = false;\n'),
        ("\n    state = 'Edit';\n    featureCreated = false;\n    confirmed();\n  }\n",
         '\n    state = \'Edit\';\n    featureCreated = false;\n    const wfc = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null; // [WF-TIME]\n    if (wfc)\n      wfc.wfLap("");\n    confirmed();\n    if (wfc)\n      wfc.wfLap("form confirmed-handlers");\n  }\n'),
    ]),
    ('src/app/qgismobileapp.cpp', '38884f1ed592ce7c18c6105393778689', 'f10', [
        ('\n    qInfo( "WorkField [WF-TIME]: load before-read %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );\n    mProject->read( mProjectFilePath, Qgis::ProjectReadFlag::DontLoadProjectStyles | Qgis::ProjectReadFlag::DontLoad3DViews );\n',
         '\n    qInfo( "WorkField [WF-TIME]: load before-read %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );\n    // WorkFieldGIS 15.12.2026 [WF-TIME] — czas odczytu każdej warstwy (tylko te od 30 ms)\n    QElapsedTimer wfLayerTimer;\n    wfLayerTimer.start();\n    int wfLayerCount = 0;\n    const QMetaObject::Connection wfLayerConnection = connect( mProject, &QgsProject::readMapLayer, this, [&wfLayerTimer, &wfLayerCount]( QgsMapLayer *layer, const QDomElement & ) {\n      const qint64 elapsed = wfLayerTimer.restart();\n      ++wfLayerCount;\n      if ( elapsed >= 30 )\n        qInfo( "WorkField [WF-TIME]: layer %s %lld ms", layer ? qPrintable( layer->name() ) : "?", static_cast<long long>( elapsed ) );\n    } );\n    mProject->read( mProjectFilePath, Qgis::ProjectReadFlag::DontLoadProjectStyles | Qgis::ProjectReadFlag::DontLoad3DViews );\n    disconnect( wfLayerConnection );\n    qInfo( "WorkField [WF-TIME]: load after-last-layer (%d layers) %lld ms", wfLayerCount, static_cast<long long>( wfLayerTimer.elapsed() ) );\n'),
        ('\n#include <QElapsedTimer> // [WF-PERF-START]\n',
         '\n#include <QDomElement> // [WF-TIME]\n#include <QElapsedTimer> // [WF-PERF-START]\n'),
    ]),
]

MD5_PO = {
    'f0': '890ef2825628b0904b5936c48737c8e7',
    'f1': 'a31dfb0786cca20bef9b8e8d64411f13',
    'f2': 'c4d8ac9327731b2976971c5c824eeada',
    'f3': 'ce53fc028ab49aabce189ebe743680df',
    'f4': 'e24e96fd8d47dceddc2aa0a61113d754',
    'f5': 'e9cae914563dc03c9bf50bf9f862abed',
    'f6': '786ea8cc25cf94696dc6c3f095dfa567',
    'f7': '61495905e975ba4b13000521131fda46',
    'f8': '44e3b76308a557929353b096288efe7b',
    'f9': '28c14e2c0f84e0ae4f7fd67278a526d2',
    'f10': '16737ce11b66c633a192e00459afde35',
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
