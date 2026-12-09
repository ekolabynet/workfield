#!/usr/bin/env python3
"""WorkFieldGIS 09.12.2026 — projekt otwarty na całej Polsce przechodzi do okolicy pozycji [WF-EXTENT-GNSS].

Piotr 23:52–23:53 (test 0.14.17 na telefonie): „niech się powiększy do okolicy
pozycji” — „także pozycji GPS z telefonu”.

Kiedy [WF-EXTENT-FALLBACK] ustawi widok na całą Polskę (projekt bez danych
i bez zapamiętanego widoku), aplikacja czeka do 60 s na pozycję:
  - z odbiornika ustawionego w aplikacji (positionSource), albo
  - z lokalizacji samego telefonu (QGeoPositionInfoSource systemu: ostatnia
    znana pozycja nie starsza niż 10 min, inaczej jedno zapytanie do 30 s).
Pierwsza, która przyjdzie, ustawia widok ±250 m wokół pozycji. Jednorazowo.
Jeśli w tym czasie mapa została już przybliżona (skala poniżej 1:1 000 000),
nic nie przeskakuje.

Pliki (wszystkie kotwice sprawdzane przed pierwszym zapisem):
  src/core/qfappinterface.h / .cpp — requestPhonePosition(), sygnały phonePosition*;
  src/app/qgismobileapp.cpp        — właściwość okna extentWaitsForPosition;
  src/app/qml/QgisMobileapp.qml     — czekanie na pozycję i przejście;
  src/app/qml/QfMainDrawer.qml      — nowy projekt ze znanym środkiem nie czeka.

Użycie (z katalogu repozytorium):
  python3 instaluj_zakres_gnss.py            # próba
  python3 instaluj_zakres_gnss.py --zapisz   # zapis (kopie .przed_<data>)
  python3 instaluj_zakres_gnss.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

# ---------------------------------------------------------------- qfappinterface.h
H_OLD_1 = """
    //! Zooms the map to the combined extent of non-basemap project layers.
    Q_INVOKABLE bool zoomToProjectData( QgsQuickMapSettings *mapSettings );
"""
H_NEW_1 = """
    //! Zooms the map to the combined extent of non-basemap project layers.
    Q_INVOKABLE bool zoomToProjectData( QgsQuickMapSettings *mapSettings );

    /**
     * WorkFieldGIS 09.12.2026 [WF-EXTENT-GNSS] — position of the phone itself
     * (system location, independent of the receiver set in the app). Emits
     * phonePositionReceived() with the last known position when it is at most
     * 10 min old, otherwise asks the system once (up to \\a timeoutMs).
     * On failure emits phonePositionFailed().
     */
    Q_INVOKABLE bool requestPhonePosition( int timeoutMs = 30000 );
"""
H_OLD_2 = """
    //! Emitted when a volume key is pressed while QField is set to handle those keys.
    void volumeKeyUp( int volumeKeyCode );
"""
H_NEW_2 = """
    //! Emitted when a volume key is pressed while QField is set to handle those keys.
    void volumeKeyUp( int volumeKeyCode );

    //! [WF-EXTENT-GNSS] Phone position in WGS84; \\a accuracy in metres, -1 when unknown.
    void phonePositionReceived( double longitude, double latitude, double accuracy );

    //! [WF-EXTENT-GNSS] The phone position could not be obtained.
    void phonePositionFailed( const QString &reason );
"""
H_OLD_3 = """
    QList<QPointer<QObject>> mModulyWtyczek;
};
"""
H_NEW_3 = """
    QList<QPointer<QObject>> mModulyWtyczek;
    QObject *mPhonePositionSource = nullptr; // [WF-EXTENT-GNSS] QGeoPositionInfoSource, created on first use
};
"""

# ---------------------------------------------------------------- qfappinterface.cpp
CPP_OLD_1 = """
QVariantMap QfAppInterface::transformPointToProjectCrs( double x, double y, const QString &fromAuthid ) const
{"""
CPP_NEW_1 = """
// WorkFieldGIS 09.12.2026 [WF-EXTENT-GNSS] — lokalizacja samego telefonu, niezależnie
// od odbiornika ustawionego w aplikacji (Piotr 23:53: „także pozycji GPS z telefonu”).
#include <QDateTime>
#include <QGeoPositionInfoSource>
#include <QTimer>

bool QfAppInterface::requestPhonePosition( int timeoutMs )
{
  QGeoPositionInfoSource *source = qobject_cast<QGeoPositionInfoSource *>( mPhonePositionSource );
  if ( !source )
  {
    source = QGeoPositionInfoSource::createDefaultSource( { { "desktopId", "ch.opengis.qfield" } }, this );
    if ( !source )
    {
      QTimer::singleShot( 0, this, [this]() { emit phonePositionFailed( QStringLiteral( "system nie udostępnia lokalizacji" ) ); } );
      return false;
    }
    mPhonePositionSource = source;
    source->setPreferredPositioningMethods( QGeoPositionInfoSource::AllPositioningMethods );
    connect( source, &QGeoPositionInfoSource::positionUpdated, this, [this]( const QGeoPositionInfo &info ) {
      if ( !info.isValid() )
        return;
      const double accuracy = info.hasAttribute( QGeoPositionInfo::HorizontalAccuracy ) ? info.attribute( QGeoPositionInfo::HorizontalAccuracy ) : -1.0;
      emit phonePositionReceived( info.coordinate().longitude(), info.coordinate().latitude(), accuracy );
    } );
    connect( source, qOverload<QGeoPositionInfoSource::Error>( &QGeoPositionInfoSource::errorOccurred ), this, [this]( QGeoPositionInfoSource::Error error ) {
      emit phonePositionFailed( QStringLiteral( "błąd lokalizacji telefonu (kod %1)" ).arg( static_cast<int>( error ) ) );
    } );
  }
  const QGeoPositionInfo last = source->lastKnownPosition( false );
  if ( last.isValid() && last.timestamp().isValid() && last.timestamp().secsTo( QDateTime::currentDateTimeUtc() ) < 600 )
  {
    const double longitude = last.coordinate().longitude();
    const double latitude = last.coordinate().latitude();
    const double accuracy = last.hasAttribute( QGeoPositionInfo::HorizontalAccuracy ) ? last.attribute( QGeoPositionInfo::HorizontalAccuracy ) : -1.0;
    QTimer::singleShot( 0, this, [this, longitude, latitude, accuracy]() { emit phonePositionReceived( longitude, latitude, accuracy ); } );
    return true;
  }
  source->requestUpdate( timeoutMs );
  return true;
}

QVariantMap QfAppInterface::transformPointToProjectCrs( double x, double y, const QString &fromAuthid ) const
{"""

# ---------------------------------------------------------------- qgismobileapp.cpp
APP_OLD_1 = """
  // WorkFieldGIS 09.12.2026 [WF-EXTENT-FALLBACK] — projekt bez widoku mapy (pusty
"""
APP_NEW_1 = """
  // WorkFieldGIS 09.12.2026 [WF-EXTENT-GNSS] — okno czeka na pozycję tylko po
  // widoku „Polska” niżej; każde wczytanie zaczyna od „nie czeka”.
  if ( !rootObjects().isEmpty() )
    rootObjects().first()->setProperty( "extentWaitsForPosition", false );

  // WorkFieldGIS 09.12.2026 [WF-EXTENT-FALLBACK] — projekt bez widoku mapy (pusty
"""
APP_OLD_2 = """
      mMapCanvas->mapSettings()->setExtent( fallback );
"""
APP_NEW_2 = """
      mMapCanvas->mapSettings()->setExtent( fallback );
      if ( source == QLatin1String( "Polska" ) && !rootObjects().isEmpty() )
        rootObjects().first()->setProperty( "extentWaitsForPosition", true ); // [WF-EXTENT-GNSS]
"""

# ---------------------------------------------------------------- QgisMobileapp.qml
QML_OLD_1 = """
  property bool sceneLoaded: false
"""
QML_NEW_1 = """
  property bool sceneLoaded: false

  // WorkFieldGIS 09.12.2026 [WF-EXTENT-GNSS] — Piotr 23:52: projekt, który otworzył
  // się na całej Polsce ([WF-EXTENT-FALLBACK]: bez danych i bez zapamiętanego
  // widoku), „niech się powiększy do okolicy pozycji” — „także pozycji GPS
  // z telefonu”. Czeka do 60 s na pierwszą pozycję: z odbiornika ustawionego
  // w aplikacji albo z lokalizacji telefonu. Jednorazowo; jeśli mapa jest już
  // przybliżona ręcznie (skala poniżej 1:1 000 000), nie przeskakuje.
  // Właściwość ustawia qgismobileapp.cpp przy każdym wczytaniu projektu.
  property bool extentWaitsForPosition: false

  onExtentWaitsForPositionChanged: {
    if (!extentWaitsForPosition) {
      extentWaitTimer.stop();
      return;
    }
    console.log("WorkField [WF-EXTENT-GNSS]: widok na całą Polskę — czekam do 60 s na pozycję (odbiornik albo telefon)");
    extentWaitTimer.restart();
    iface.requestPhonePosition(30000);
    Qt.callLater(function () {
      mainWindow.zoomToReceiverPositionWhileWaiting();
    });
  }

  function zoomToPositionWhileWaiting(longitude, latitude, origin) {
    if (!extentWaitsForPosition || !isFinite(longitude) || !isFinite(latitude))
      return;
    extentWaitsForPosition = false;
    if (mapCanvas.mapSettings.scale < 1000000) {
      console.log("WorkField [WF-EXTENT-GNSS]: pozycja przyszła (" + origin + "), ale mapa jest już przybliżona — zostawiam widok");
      return;
    }
    const c = iface.transformPointToProjectCrs(longitude, latitude, "EPSG:4326");
    if (c.x === undefined) {
      console.log("WorkField [WF-EXTENT-GNSS]: nie umiem przeliczyć pozycji do układu projektu");
      return;
    }
    const s = mapCanvas.mapSettings.destinationCrs.isGeographic ? 0.003 : 250;
    mapCanvas.mapSettings.setExtentFromPoints([GeometryUtils.point(c.x - s, c.y - s), GeometryUtils.point(c.x + s, c.y + s)]);
    console.log("WorkField [WF-EXTENT-GNSS]: widok na pozycję (" + origin + "): " + longitude.toFixed(5) + " " + latitude.toFixed(5));
  }

  function zoomToReceiverPositionWhileWaiting() {
    const p = positionSource.positionInformation;
    if (positionSource.active && p && p.latitudeValid && p.longitudeValid)
      zoomToPositionWhileWaiting(p.longitude, p.latitude, "odbiornik");
  }

  Timer {
    id: extentWaitTimer
    interval: 60000
    repeat: false
    onTriggered: {
      if (mainWindow.extentWaitsForPosition) {
        console.log("WorkField [WF-EXTENT-GNSS]: 60 s bez pozycji — zostaje widok na całą Polskę");
        mainWindow.extentWaitsForPosition = false;
      }
    }
  }

  Connections {
    target: positionSource
    enabled: mainWindow.extentWaitsForPosition

    function onPositionInformationChanged() {
      mainWindow.zoomToReceiverPositionWhileWaiting();
    }
  }

  Connections {
    target: iface
    enabled: mainWindow.extentWaitsForPosition

    function onPhonePositionReceived(longitude, latitude, accuracy) {
      mainWindow.zoomToPositionWhileWaiting(longitude, latitude, "telefon" + (accuracy >= 0 ? ", ±" + Math.round(accuracy) + " m" : ""));
    }

    function onPhonePositionFailed(reason) {
      console.log("WorkField [WF-EXTENT-GNSS]: lokalizacja telefonu: " + reason);
    }
  }
"""

# ---------------------------------------------------------------- QfMainDrawer.qml
DR_OLD_1 = """
          mapCanvas.mapSettings.setExtentFromPoints([GeometryUtils.point(c.x - s, c.y - s), GeometryUtils.point(c.x + s, c.y + s)]);
"""
DR_NEW_1 = """
          mapCanvas.mapSettings.setExtentFromPoints([GeometryUtils.point(c.x - s, c.y - s), GeometryUtils.point(c.x + s, c.y + s)]);
          // [WF-EXTENT-GNSS] środek znany (GNSS albo widok w Polsce) — okno nie czeka na pozycję
          if (!dashBoard.pendingBlankCenter.span)
            mainWindow.extentWaitsForPosition = false;
"""

FILES = [
    ("src/core/qfappinterface.h", "7df95b0bb485ce65fe553a466184ace7", "H",
     [(H_OLD_1, H_NEW_1), (H_OLD_2, H_NEW_2), (H_OLD_3, H_NEW_3)]),
    ("src/core/qfappinterface.cpp", "1f341733be52b268e975b36e390f4709", "CPP",
     [(CPP_OLD_1, CPP_NEW_1)]),
    ("src/app/qgismobileapp.cpp", "a578f0ef3d6efa9213e280b1d0634264", "APP",
     [(APP_OLD_1, APP_NEW_1), (APP_OLD_2, APP_NEW_2)]),
    ("src/app/qml/QgisMobileapp.qml", "f431553b6728caa04e391f412468ff17", "QML",
     [(QML_OLD_1, QML_NEW_1)]),
    ("src/app/qml/QfMainDrawer.qml", "ced445652fe2e476800ac7cdf896d34c", "DR",
     [(DR_OLD_1, DR_NEW_1)]),
]
MD5_PO = {
    "H": "649f77a0450cf13ea9aaf4d1d4bf5dd7",
    "CPP": "bcf7d9e0285088b41d59d69e8fd20f13",
    "APP": "c3bc38b25ff24b53f2144bd9c388d8fa",
    "QML": "1ee88c757b82330c2c5991a57c8d9f53",
    "DR": "878f15b8b8797a133200bc2e48e769a4",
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
