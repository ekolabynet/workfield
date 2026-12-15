#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-TIME] 15.12.2026 — pomiar etapów (otwarcie projektu, pierwsze zdjęcie) i trzy proste oszczędności.

Po wydaniu 0.14.51 zostały przestoje raz na sesję: otwarcie projektu ok. 9,5 s, pierwsze zdjęcie 4,7 s + 2,4 s.
Żeby nie zgadywać, co w nich trwa, aplikacja zapisuje czasy etapów w logcat jako „WorkField [WF-TIME]: etap N ms”:
  - wczytanie projektu (C++): odczyt pliku, przywrócenie ustawień, obsługa sygnału „projekt wczytany”, całość;
  - prace po wczytaniu (QML): identyfikatory, dziennik, kosz, podkład, wyposażenie, układy;
  - zdjęcie z galerii formularza: przygotowanie obiektu, nazwa pliku, uruchomienie aparatu, przyjęcie zdjęcia.
Oszczędności:
  - [WF-STATE-ONCE] stan projektu (przegląd danych) liczony raz przy wczytaniu, nie trzy razy (wynik ważny 5 s);
  - [WF-GDAL-CACHE] pamięć podręczna rastrów GDAL ograniczona do 64 MB (domyślnie 5% pamięci telefonu);
  - [WF-SENSOR-RATE] czujnik położenia telefonu (akcelerometr) próbkowany 10 razy na sekundę zamiast pełną częstością.

Użycie (z dowolnego katalogu):  python3 instaluj_pomiar_etapow.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

APP_EDITS = [
("""
  //! [WF-MARK] 15.12.2026 — znacznik czynności z innych okien (aparat, galeria formularza)
  function wfMark(name) {
    stallGuard.mark(name);
  }
""", """
  //! [WF-MARK] 15.12.2026 — znacznik czynności z innych okien (aparat, galeria formularza)
  function wfMark(name) {
    stallGuard.mark(name);
  }

  //! [WF-TIME] 15.12.2026 — czas etapu: od poprzedniego wywołania do tego; "" tylko zeruje
  property double wfLapAt: 0
  function wfLap(name) {
    const now = Date.now();
    if (name !== "")
      console.log("WorkField [WF-TIME]: " + name + " " + Math.round(now - wfLapAt) + " ms");
    wfLapAt = now;
  }

  //! [WF-STATE-ONCE] 15.12.2026 — stan projektu liczony raz przy wczytaniu (było trzy razy:
  //! po wczytaniu, przycisk nakładania, kontrola projektu). Wynik ważny 5 s i do zmiany projektu.
  property var wfStateCache: null
  property double wfStateAt: 0
  function wfProjectState() {
    const started = Date.now();
    if (wfStateCache === null || started - wfStateAt > 5000) {
      wfStateCache = NarzedziaProjektu.stanProjektu(qgisProject);
      wfStateAt = Date.now();
      console.log("WorkField [WF-TIME]: stanProjektu " + Math.round(wfStateAt - started) + " ms");
    }
    return wfStateCache;
  }
"""),
("""    function onLoadProjectTriggered(path, name) {
      stallGuard.mark("project load start");
""", """    function onLoadProjectTriggered(path, name) {
      mainWindow.wfStateCache = null; // [WF-STATE-ONCE]
      stallGuard.mark("project load start");
"""),
("""              const st = NarzedziaProjektu.stanProjektu(qgisProject);
              tryb = """, """              const st = mainWindow.wfProjectState(); // [WF-STATE-ONCE]
              tryb = """),
("""          const st = NarzedziaProjektu.stanProjektu(qgisProject);
          o = (st && st.ostrzezenia) ? st.ostrzezenia : [];
""", """          const st = mainWindow.wfProjectState(); // [WF-STATE-ONCE]
          o = (st && st.ostrzezenia) ? st.ostrzezenia : [];
"""),
("""          const written = NarzedziaProjektu.fillMissingIdentity(qgisProject);
""", """          mainWindow.wfLap(""); // [WF-TIME] etapy prac po wczytaniu projektu
          const written = NarzedziaProjektu.fillMissingIdentity(qgisProject);
          mainWindow.wfLap("post-load identity");
"""),
("""          // [WF-ATTACHMENT-TRASH] photos of deleted objects to the trash of the project
""", """          mainWindow.wfLap("post-load journal");
          // [WF-ATTACHMENT-TRASH] photos of deleted objects to the trash of the project
"""),
("""          const wasDirty = ProjectUtils.isProjectDirty(qgisProject);
""", """          mainWindow.wfLap("post-load trash");
          const wasDirty = ProjectUtils.isProjectDirty(qgisProject);
"""),
("""          // [WF-AUTO-EQUIP] 24.11.2026""", """          mainWindow.wfLap("post-load basemap");
          // [WF-AUTO-EQUIP] 24.11.2026"""),
("""          // [WF-CRS-DETECT] 24.11.2026""", """          mainWindow.wfLap("post-load equip");
          // [WF-CRS-DETECT] 24.11.2026"""),
("""            console.log("WorkField [WF-CRS-DETECT]: load failed: " + e);
          }
        });
""", """            console.log("WorkField [WF-CRS-DETECT]: load failed: " + e);
          }
          mainWindow.wfLap("post-load crs");
        });
"""),
]

CHECK_EDITS = [
("""      const st = NarzedziaProjektu.stanProjektu(qgisProject);
""", """      // [WF-STATE-ONCE] 15.12.2026 — wspólny wynik z okna głównego (ważny 5 s)
      const st = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfProjectState) ? mainWindow.wfProjectState() : NarzedziaProjektu.stanProjektu(qgisProject);
"""),
]

GALLERY_EDITS = [
("""  function capturePhoto() {
    stopAllMedia();
    Qt.inputMethod.hide();
    prepareFeature();
    platformUtilities.createDir(qgisProject.homePath, 'DCIM');
    attachmentNamingEvaluator.expressionText = photoNamingExpression();
""", """  function capturePhoto() {
    // [WF-TIME] 15.12.2026 — etapy uruchomienia aparatu z galerii formularza
    const wf = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null;
    if (wf)
      wf.wfLap("");
    stopAllMedia();
    Qt.inputMethod.hide();
    prepareFeature();
    if (wf)
      wf.wfLap("capture prepare");
    platformUtilities.createDir(qgisProject.homePath, 'DCIM');
    attachmentNamingEvaluator.expressionText = photoNamingExpression();
    if (wf)
      wf.wfLap("capture naming");
"""),
("""      resourceSource = platformUtilities.getCameraPicture(imagePrefix, filepath, QfFileUtils.fileSuffix(filepath), relationEditor);
    } else {
      relationCameraLoader.isVideo = false;
      relationCameraLoader.active = true;
    }
""", """      if (wf)
        wf.wfLap("capture path");
      resourceSource = platformUtilities.getCameraPicture(imagePrefix, filepath, QfFileUtils.fileSuffix(filepath), relationEditor);
      if (wf)
        wf.wfLap("capture launch");
    } else {
      relationCameraLoader.isVideo = false;
      relationCameraLoader.active = true;
      if (wf)
        wf.wfLap("capture camera loader");
    }
"""),
("""        mainWindow.wfMark("photo received"); // [WF-MARK] 15.12.2026
      if (path) {
""", """        mainWindow.wfMark("photo received"); // [WF-MARK] 15.12.2026
      const wf = (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) ? mainWindow : null; // [WF-TIME]
      if (wf)
        wf.wfLap("");
      if (path) {
"""),
("""        showAddFeaturePopup(undefined, path);
      }
    }
  }

  readonly property int visibleCards""", """        if (wf)
          wf.wfLap("photo resize");
        showAddFeaturePopup(undefined, path);
        if (wf)
          wf.wfLap("photo add row");
      }
    }
  }

  readonly property int visibleCards"""),
]

LOAD_EDITS = [
("""void QgisMobileapp::readProjectFile()
{
  QFileInfo fi( mProjectFilePath );
""", """void QgisMobileapp::readProjectFile()
{
  // WorkFieldGIS 15.12.2026 [WF-TIME] — czasy etapów wczytania projektu w logcat
  QElapsedTimer wfLoadTimer;
  wfLoadTimer.start();
  QFileInfo fi( mProjectFilePath );
"""),
("""    prepareLocalizedDataPaths( mProjectFilePath );

    mProject->read( mProjectFilePath, Qgis::ProjectReadFlag::DontLoadProjectStyles | Qgis::ProjectReadFlag::DontLoad3DViews );
    projectLoaded = true;
""", """    prepareLocalizedDataPaths( mProjectFilePath );

    qInfo( "WorkField [WF-TIME]: load before-read %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );
    mProject->read( mProjectFilePath, Qgis::ProjectReadFlag::DontLoadProjectStyles | Qgis::ProjectReadFlag::DontLoad3DViews );
    qInfo( "WorkField [WF-TIME]: load project-read %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );
    projectLoaded = true;
"""),
("""  QfProjectInfo::restoreSettings( mProjectFilePath, mProject, mMapCanvas, mFlatLayerTree );
  emit loadProjectEnded( mProjectFilePath, mProjectFileName );
  mTrackingModel->createProjectTrackers( mProject );
""", """  qInfo( "WorkField [WF-TIME]: load after-read %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );
  QfProjectInfo::restoreSettings( mProjectFilePath, mProject, mMapCanvas, mFlatLayerTree );
  qInfo( "WorkField [WF-TIME]: load restore-settings %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );
  emit loadProjectEnded( mProjectFilePath, mProjectFileName );
  qInfo( "WorkField [WF-TIME]: load ended-handlers %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );
  mTrackingModel->createProjectTrackers( mProject );
  qInfo( "WorkField [WF-TIME]: load trackers %lld ms", static_cast<long long>( wfLoadTimer.restart() ) );
"""),
]

MAIN_EDITS = [
("""  qputenv( "QT_ANDROID_DISABLE_ACCESSIBILITY", "1" );
""", """  qputenv( "QT_ANDROID_DISABLE_ACCESSIBILITY", "1" );
  // WorkFieldGIS 15.12.2026 [WF-GDAL-CACHE] — pamięć podręczna bloków rastrów: 64 MB zamiast
  // domyślnych 5% pamięci urządzenia (na telefonie 6 GB to ok. 300 MB, których GDAL nie oddaje).
  if ( qEnvironmentVariableIsEmpty( "GDAL_CACHEMAX" ) )
    qputenv( "GDAL_CACHEMAX", "64" );
"""),
]

SENSOR_EDITS = [
("""  mAccelerometer.setAccelerationMode( QAccelerometer::Gravity );
  mAccelerometer.start();
""", """  mAccelerometer.setAccelerationMode( QAccelerometer::Gravity );
  // WorkFieldGIS 15.12.2026 [WF-SENSOR-RATE] — 10 odczytów na sekundę wystarcza do pozy aparatu;
  // bez tego czujnik pracował pełną częstością przez cały czas (QtSensorsLooper 3–7% procesora).
  mAccelerometer.setDataRate( 10 );
  mAccelerometer.start();
"""),
]

FILES = [
    ("src/app/qml/QgisMobileapp.qml", "554e35fbf32c36d482cb3d61456ed760", "app", APP_EDITS),
    ("src/app/qml/QfKontrolaProjektu.qml", "a03ac6d93a8844280fd3ba397210631a", "check", CHECK_EDITS),
    ("src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml", "e8b644186bc98673f052fff1fd09784f", "gallery", GALLERY_EDITS),
    ("src/app/qgismobileapp.cpp", "c3bc38b25ff24b53f2144bd9c388d8fa", "load", LOAD_EDITS),
    ("src/app/main.cpp", "ff11fcd6027286ad792ab290d4160dbe", "main", MAIN_EDITS),
    ("src/core/captureattitude.cpp", "f30d277a52653923cc40cd13fb954d7a", "sensor", SENSOR_EDITS),
]

MD5_PO = {
    "app": "90d44ac9a04a9657f5157d523f6c8d10",
    "check": "0dae921dee1a07f4f336c5efd017e61c",
    "gallery": "07d0d85fd17cbee0afc268e0adb7c2f1",
    "load": "38884f1ed592ce7c18c6105393778689",
    "main": "02153b09196da948ec9ce3e45921dd42",
    "sensor": "38878034c74c055cfe931d28c856a8db",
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
