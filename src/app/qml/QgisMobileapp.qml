/***************************************************************************
                            QgisMobileapp.qml
                              -------------------
              begin                : 10.12.2014
              copyright            : (C) 2014 by Matthias Kuhn
              email                : matthias (at) opengis.ch
 ***************************************************************************/

/***************************************************************************
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 ***************************************************************************/
import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Controls.impl
import QtQuick.Controls.Material
import QtQuick.Controls.Material.impl
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import QtQml
import QtQuick.Dialogs as SystemoweOkna
import QtSensors
import QtMultimedia // [WF-SOUNDS]
import org.qgis
import org.qfield.core
import org.qfield.gui
import org.qfield.app

/**
 * \defgroup qml
 * \brief QField QML items
 */

/**
 * \ingroup qml
 */
ApplicationWindow {
  id: mainWindow
  objectName: 'mainWindow'
  visible: true

  // WorkField: warstwa akcji — jedno źródło czasowników dla obu platform
  QfAkcje {
    id: wfAkcje

    // [WF-FILE-BROWSER] 24.10.2026 — one way on both platforms: the "Files"
    // window picking a project (was: the system window on a computer, the
    // QField "local files" screen on a phone)
    otworzProjekt: function () {
      fileBrowser.pickFile({
                             "title": qsTr("Otwórz projekt"),
                             "pattern": /\.(qgs|qgz|gpkg)$/i,
                             "place": "projekty",
                             "recent": true, // [WF-RECENT-PROJECTS] 30.12.2026 — ostatnie projekty nad listą
                             // [WF-OPEN-ONLY-PROJECTS] 30.12.2026 — domyślnie widać tylko pliki projektów
                             "nameFilters": ["*.qgs", "*.qgz", "*.QGS", "*.QGZ"],
                             "confirmText": qsTr("Otwórz"),
                             "done": function (sciezka) {
                               iface.loadFile(sciezka, FileUtils.fileName(sciezka, false));
                             }
                           });
    }
    // [WF-NOWY-PROJEKT-JEDYNY] 19.10.2026: jedno okno zakładania projektu
    noweZadanie: function () { dashBoard.nowyProjekt(); }
    // WorkField 18.08.2026: sekcja Zlecen (0) stoi juz na obu platformach,
    // wiec proteza otwierajaca przegladarke plikow na telefonie znika.
    // Zostawiona byla najlepszym kandydatem na „przeciez to dziala".
    otworzZMagazynu: function () { dashBoard.otworzSekcje(0); }
    // WorkField: Studio jest na razie tylko desktopowe (QfStudioSection),
    // wiec na telefonie ta sama czynnosc otwiera dialog QfNoweZadanie.
    // WorkField: jeden kreator na obu platformach. Wczesniej komputer
    // otwieral sekcje Magazyn i trzeba bylo szukac dalej.
    nowyZSzablonu: function () { dashBoard.nowyProjekt(); }
    zbudujProjekt: function () { dashBoard.otworzSekcje(0); }
    wyslijWTeren: function () { if (typeof qfWymianaLokalna !== 'undefined') qfWymianaLokalna.open(); }
    odbierzZwrot: function () { if (typeof qfWymianaLokalna !== 'undefined') qfWymianaLokalna.open(); }
    ustawKatalogMagazynu: function () { dashBoard.otworzSekcje(0); }
    przegladProjektow: function () { dashBoard.otworzSekcje(0); }
    rejestrSprzetu: function () { displayToast(qsTr('Rejestr sprzętu — wkrótce')); }
    ktoCoRobil: function () { displayToast(qsTr('Dziennik przydziałów — wkrótce')); }
    panelWarstw: function () { dashBoard.otworzSekcje(2); }
    stylizacja: function () { dashBoard.otworzSekcje(3); }
    galeriaZdjec: function () { photoGallery.openPhotos(); }
    atlasObiektow: function () { photoGallery.openAtlas(); } // [WF-OBJECT-ATLAS]
    kontrolaPrzypisan: function () { photoGallery.openPhotos(); }
    panelDanych: function () { dataDrawer.open(); }
    stanProjektu: function () {
      // Kontrola najpierw — zrzut ma pokazywac stan BIEZACY, a nie ten
      // sprzed wczytania projektu. Sama sprawdz() tylko czyta.
      if (typeof kontrolaProjektu !== 'undefined')
        kontrolaProjektu.sprawdz();
      naprawaProjektu.open();
    }
    // Bylo `terenSettings.open()` — osobne okno nad mapa. Teraz to
    // kategoria w Ustawieniach, otwierana tak samo jak GNSS.
    ustawieniaTerenowe: function () { pokazUstawienia("teren"); }
    ustawieniaAplikacji: function () { qfieldSettings.visible = true; }
    zglosUwage: function () { Qt.openUrlExternally('https://github.com/ekolabynet/workfield/issues'); }
    oProgramie: function () { aboutDialog.open(); }
  }

  Component.onCompleted: {
    // WorkField: metryki paneli akcji z zapisanych ustawień
    Theme.gestosc = settings.valueInt('WorkField/gestosc', 1);
    Theme.ukladAkcji = settings.valueInt('WorkField/ukladAkcji', 0);
  }
  flags: Qt.platform.os === "ios" || Qt.platform.os === "android" ? Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint : Qt.Window | Qt.WindowTitleHint | Qt.WindowSystemMenuHint | Qt.WindowMinMaxButtonsHint | Qt.WindowCloseButtonHint | (sceneBorderless ? Qt.FramelessWindowHint : 0)

  topPadding: 0
  bottomPadding: 0
  leftPadding: 0
  rightPadding: 0

  // WorkField 23.08.2026 — styl Material idzie za FAKTYCZNYM tlem, nie za
  // nazwa motywu.
  //
  // Powod: "Motyw: Jasny" plus wlasna ciemna barwa tla dawaly Material w
  // trybie jasnym — a on rysuje wtedy ciemne napisy i biale plaszczyzny.
  // Stad czarne etykiety przy polach wyboru i biale zakladki w panelu wtyczek
  // na ciemnym tle. Kontrolka, ktora sama sobie dobiera barwy, musi patrzec
  // na to, na czym lezy.
  Material.theme: QfTheme.mainBackgroundColor.hslLightness < 0.5 ? Material.Dark : Material.Light
  Material.accent: QfTheme.mainColor
  // Barwa napisow z ustawien ma dosiegnac takze tego, co rysuje Material
  // sam z siebie: etykiet pol wyboru, zakladek, pozycji list rozwijanych.
  Material.foreground: QfTheme.mainTextColor
  // WorkField 23.08.2026 — TO JEST POWOD, dla ktorego barwa tla dzialala
  // "niejednolicie". Szuflady, okna i listy nie brały tla z motywu, tylko ze
  // stylu Material, ktory ma wlasna palete. Zmieniala sie wiec tylko ta
  // czesc interfejsu, ktora rysuje wlasny Rectangle z Theme.
  // Jedno wiazanie na oknie schodzi na wszystkie kontrolki potomne.
  Material.background: QfTheme.mainBackgroundColor

  // WorkField: na komputerze nagłówkiem okna jest chrom Studia (menu,
  // pasek stanu); belka dotykowa QFielda zostaje na telefonie
  header: Loader {
    sourceComponent: Qt.platform.os === "android" || Qt.platform.os === "ios"
                     ? belkaTerenowa : chromKomputera
    // Loader nie zawsze przejmuje wysokość elementu — a od niej zależy,
    // o ile okno zsunie zawartość pod nagłówek
    // [WF-TOPBAR-SOLID] 10.12.2026 — implicitHeight, nie height. Jawna wysokość
    // Loadera ściskała belkę do 0 px na starcie (ekran powitalny), a w Qt6 to
    // zrywa jej wiązanie: belka rysowała się, ale „miała” 0 px (pomiar 14:04).
    height: item ? item.implicitHeight : 0
  }

  Component {
    id: chromKomputera

    QfDesktopChrome {
      akcje: wfAkcje
      implicitHeight: 30 // [WF-TOPBAR-SOLID] nagłówek bierze implicitHeight; na pulpicie bez zmian
      ekranStartowy: welcomeScreen.visible
    }
  }

  Component {
    id: belkaTerenowa

    ToolBar {
    id: mainToolBar
    visible: !legendScreen.visible && !qfieldSettings.visible && !qfieldLocalDataPickerScreen.visible && !qfieldCloudScreen.visible && !welcomeScreen.visible && !aboutDialog.visible && !codeReader.visible && !sketcher.visible
    // WorkField 22.08: dwa wiersze zamiast trzech. Gorny: projekt (40%) i
    // warstwa, dolny: uklad wspolrzednych i jakosc pozycji. Ikony "polek"
    // zniknely — lewa dublowala okragly hamburger, prawa nie miala pary;
    // ich role przejely okragle przyciski po bokach mapy.
    // [WF-TOPBAR-SOLID] implicitHeight zamiast height — patrz Loader nagłówka
    // [WF-TOPBAR-SLIM] 10.12.2026 (Piotr 14:27: niższa belka) — było max(64, … + 16)
    implicitHeight: visible ? Math.max(48, belkaKolumna.implicitHeight + 6) + mainWindow.sceneTopMargin : 0
    topPadding: mainWindow.sceneTopMargin
    onImplicitHeightChanged: {
      if (implicitHeight > 0)
        mainWindow.topBarInset = implicitHeight;
    }
    // [WF-TOPBAR-SOLID] Piotr 14:06: belka przestaje pływać — kryjące tło na
    // całą szerokość, razem z pasem paska systemu.
    background: Rectangle {
      color: Theme.toolButtonBackgroundColor
    }
    // WorkField 22.08: sama belka jest przezroczysta — teal niesie kazdy
    // wiersz osobno. Dzieki temu tresc nie moze "wyjsc poza pasek":
    // tlo jest wielkosci tekstu, a nie odwrotnie.
    Material.background: "transparent"

    ColumnLayout {
      id: belkaKolumna

      anchors.fill: parent
      anchors.leftMargin: 12
      anchors.rightMargin: 12
      spacing: 0

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: wierszGorny.implicitHeight + 2 // [WF-TOPBAR-SLIM] było + 8
        // WorkField 23.08.2026 — ciemny teal (#00463c), ten sam co tlo
        // przyciskow na mapie. mainColor (#00695c) byl jasniejszy i belka
        // odcinala sie od reszty interfejsu zamiast do niej nalezec.
        color: Theme.toolButtonBackgroundColor
        radius: 6

      RowLayout {
        id: wierszGorny
        anchors.fill: parent
        anchors.margins: 1 // [WF-TOPBAR-SLIM] było 4
        spacing: 10

        // WorkField 17.09.2026 — nazwa projektu USUNIETA, na jej miejsce
        // wejscie do lewej szuflady. Nazwa zajmowala 28% szerokosci i byla
        // ucieta do "Inwentaryzacja b…" — nie niosla informacji.
        //
        // Przytrzymanie otwiera `mainMenu`, tak jak przy przycisku, ktory
        // stal w lewej kolumnie.
        QfToolButton {
          id: menuButtonGora

          Layout.alignment: Qt.AlignVCenter
          width: 36
          height: 36
          padding: 0
          round: true
          iconSource: Theme.getThemeVectorIcon("ic_menu_white_24dp")
          iconColor: Theme.mainOverlayColor
          bgcolor: dashBoard.opened ? Theme.mainColor : "transparent"

          onClicked: dashBoard.opened ? dashBoard.close() : dashBoard.open()
          onPressAndHold: mainMenu.popup(menuButtonGora.x, menuButtonGora.y)
        }

        Text {
          id: nazwaWarstwyMob
          Layout.fillWidth: true
          text: dashBoard.activeLayer ? dashBoard.activeLayer.name : qsTr("Brak aktywnej warstwy")
          color: Theme.mainOverlayColor
          font.pointSize: Theme.tipFont.pointSize
          font.bold: true
          elide: Text.ElideRight

          // Tapnięcie w nazwę = wybór warstwy, bez otwierania szuflady.
          MouseArea {
            anchors.fill: parent
            // Cel dotykowy sięga poza sam tekst — nazwa bywa krótka
            // („platy"), a palec w rękawicy nie jest precyzyjny.
            anchors.topMargin: -10
            anchors.bottomMargin: -10
            onClicked: {
              // Aplikacja świadomie blokuje zmianę warstwy w trakcie
              // rysowania (allowActiveLayerChange). Szanujemy to.
              if (!dashBoard.allowActiveLayerChange) {
                displayToast(qsTr("Najpierw zakończ rysowany obiekt"), "warning");
                return;
              }
              wybierakWarstwMobilny.otworz();
            }
          }
        }

        // Wskaźnik otwartej sesji edycji — wspólny komponent, bo ta sama
        // plakietka jest też na belce biurkowej (QfDesktopChrome).
        QfZnacznikEdycji {
          Layout.alignment: Qt.AlignVCenter
          warstwa: dashBoard.activeLayer
        }

        // Cofnij / przywróć — w terenie potrzebne bardziej niż na biurku,
        // bo tam awaria kosztuje dzień, a nie pięć minut.
        QfCofnijPrzywroc {
          Layout.alignment: Qt.AlignVCenter
        }

        // Ołówek: przełącza rysowanie. Ta sama funkcja, którą wołają
        // szuflada i belka biurkowa — dashBoard.przelaczRysowanie().
        //
        // 44 px, nie 26 jak na biurku: pod palcem w rękawicy mniejszy cel
        // jest nietrafialny. Tyle samo mają kafle paska szybkiego przechwytu.
        QfToolButton {
          Layout.alignment: Qt.AlignVCenter
          width: 40 // [WF-TOPBAR-SLIM] było 44
          height: 40
          padding: 0
          round: true

          readonly property bool rysujemy: stateMachine.state === "digitize"
          readonly property bool mozna: dashBoard.activeLayer && !dashBoard.activeLayer.readOnly

          iconSource: Theme.getThemeVectorIcon("ic_create_white_24dp")
          bgcolor: rysujemy ? "#00E676" : "transparent"
          iconColor: rysujemy ? "#062E12" : Theme.mainOverlayColor
          opacity: !mozna ? 0.3 : rysujemy ? 1.0 : 0.85

          onClicked: dashBoard.przelaczRysowanie(dashBoard.activeLayer)
        }

        // Wejscie do prawej szuflady (dane, narzedzia, ustawienia).
        // Przeniesione z lewej kolumny 17.09.2026: szuflada jest nawigacja,
        // a nie narzedziem uzywanym w trakcie rysowania.
        QfToolButton {
          Layout.alignment: Qt.AlignVCenter
          width: 36
          height: 36
          padding: 0
          round: true
          iconSource: Theme.getThemeVectorIcon("ic_settings_white_24dp")
          iconColor: Theme.mainOverlayColor
          bgcolor: dataDrawer.opened ? Theme.mainColor : "transparent"

          onClicked: dataDrawer.opened ? dataDrawer.close() : dataDrawer.open()
        }
      }
      }

      // [WF-TOPBAR-SLIM] Piotr 14:27: „delikatna separacja linią między
      // wierszem warstw i współrzędnych”
      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Qt.rgba(1, 1, 1, 0.18)
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: wierszDolny.implicitHeight + 4 // [WF-TOPBAR-SLIM] było + 8 i odstęp 3
        color: Theme.toolButtonBackgroundColor
        radius: 6

      RowLayout {
        id: wierszDolny
        anchors.fill: parent
        anchors.margins: 2 // [WF-TOPBAR-SLIM] było 4
        spacing: 6

        Text {
          Layout.fillWidth: true
          color: Theme.mainOverlayColor
          opacity: 0.75
          font.pointSize: Theme.tinyFont.pointSize
          elide: Text.ElideMiddle
          text: {
            let parts = [];
            if (mapCanvas.mapSettings.destinationCrs)
              parts.push(mapCanvas.mapSettings.destinationCrs.authid);
            const pos = positionSource.active ? positionSource.projectedPosition : null;
            if (pos && pos.x) {
              const isDegrees = Math.abs(pos.x) < 360 && Math.abs(pos.y) < 360;
              const digits = isDegrees ? 6 : 1;
              parts.push(pos.x.toFixed(digits) + ", " + pos.y.toFixed(digits));
            }
            if (positionSource.active && positionSource.positionInformation && positionSource.positionInformation.haccValid) {
              const acc = positionSource.positionInformation.hacc;
              if (acc < 1)
                parts.push("\u00b1" + (acc * 100).toFixed(0) + " cm");
              else if (acc < 100)
                parts.push("\u00b1" + acc.toFixed(1) + " m");
            }
            return parts.join("  \u00b7  ");
          }
        }

        Text {
          id: ntripAgeIndicator

          property double nowMs: Date.now()

          readonly property double ageSeconds: {
            const dt = positionSource.ntripLastBytesReceivedUtcDateTime;
            if (!dt || isNaN(dt.getTime()))
              return -1;
            return Math.max(0, (nowMs - dt.getTime()) / 1000);
          }

          visible: positionSource.active && positionSource.enableNtrip
          font.pointSize: Theme.tinyFont.pointSize
          font.bold: true
          text: ageSeconds < 0 ? "RTCM \u00b7" : "RTCM " + Math.round(ageSeconds) + "s"
          color: ageSeconds < 0 ? "#FFA726" : ageSeconds <= 5 ? "#00E676" : ageSeconds <= 15 ? "#FFEB3B" : "#EF5350"

          Timer {
            running: ntripAgeIndicator.visible
            interval: 1000
            repeat: true
            onTriggered: ntripAgeIndicator.nowMs = Date.now()
          }

          // Tapniecie w wiek poprawki otwiera diagnostyke GNSS — tam jest
          // stan NTRIP, liczba satelitow i jakosc pozycji. Do 17.09.2026
          // trzeba bylo po to wejsc w szuflade i przewinac Narzedzia.
          MouseArea {
            anchors.fill: parent
            anchors.margins: -10
            onClicked: {
              if (typeof dataDrawer !== "undefined")
                dataDrawer.wykonajNarzedzie("gnssDiag");
            }
          }
        }

        Text {
          id: gnssQualityClass

          readonly property real acc: positionSource.active && positionSource.positionInformation && positionSource.positionInformation.haccValid ? positionSource.positionInformation.hacc : -1

          // [WF-ALMOST-FIX] The receiver's own quality (GGA) decides first:
          // 4 = FIX, 5 = FLOAT. FLOAT within the accuracy threshold (Settings →
          // Teren, default 3 cm) is "PRAWIE FIX" — never "FIX", so the label
          // agrees with the sound. Without that information (receivers that give
          // only the accuracy) the classes by accuracy stay as they were.
          readonly property int q: positionSource.active && positionSource.positionInformation ? positionSource.positionInformation.quality : 0
          readonly property string qualityClass: {
            if (acc < 0)
              return "brak";
            if (q === 4)
              return "fix";
            if (q === 5 && acc * 100 <= rtkStraznik.thresholdCm)
              return "prawie";
            if (q !== 5 && acc <= 0.03)
              return "fix";
            return acc <= 0.10 ? "float+" : acc <= 0.25 ? "float" : acc <= 0.50 ? "float-" : "gps";
          }

          font.pointSize: Theme.tinyFont.pointSize
          font.bold: true
          text: ({ "brak": qsTr("BRAK"), "fix": "FIX", "prawie": qsTr("PRAWIE FIX"), "float+": "FLOAT+", "float": "FLOAT", "float-": "FLOAT-", "gps": "GPS" })[qualityClass]
          color: ({ "brak": "#EF5350", "fix": "#00E676", "prawie": "#C6FF00", "float+": "#B2FF59", "float": "#FFEB3B", "float-": "#FFA726", "gps": "#EF5350" })[qualityClass]

          // Tapniecie w jakosc pozycji otwiera ustawienia odbiornika —
          // stamtad wybiera sie urzadzenie i wlacza NTRIP.
          MouseArea {
            anchors.fill: parent
            anchors.margins: -10
            onClicked: {
              if (typeof dataDrawer !== "undefined")
                dataDrawer.wykonajNarzedzie("gnssSettings");
            }
          }
        }

        // WorkFieldGIS 24.10.2026 [WF-RECEIVER-BATTERY] — battery of the external
        // receiver next to FIX (Piotr 18:11). A Bluetooth LE receiver reports it
        // all the time (positionSource.deviceBatteryLevel, 0..1). The Facet over
        // classic Bluetooth does not: then the last reading from the receiver
        // terminal is shown with its time. Advanced shelf, light blue like the
        // advanced menu items (Piotr 18:13). Tap: the receiver terminal.
        Rectangle {
          id: bateriaOdbiornikaWskaznik

          readonly property bool naZywo: !isNaN(positionSource.deviceBatteryLevel) && positionSource.deviceBatteryLevel >= 0
          readonly property int proc: naZywo ? Math.round(positionSource.deviceBatteryLevel * 100) : mainWindow.bateriaOdbiornika
          property double teraz: Date.now()
          //! a reading older than 2 h is shown faded: it says little about now
          readonly property bool stary: !naZywo && (proc < 0 || teraz - mainWindow.bateriaOdbiornikaMs > 2 * 3600 * 1000)
          readonly property string czas: {
            if (naZywo || proc < 0 || mainWindow.bateriaOdbiornikaMs <= 0)
              return "";
            const d = new Date(mainWindow.bateriaOdbiornikaMs);
            const dzis = new Date(teraz);
            return d.toDateString() === dzis.toDateString() ? d.toLocaleTimeString(Qt.locale(), "HH:mm") : d.toLocaleDateString(Qt.locale(), "dd.MM");
          }
          readonly property color kolor: proc < 0 ? Theme.mainOverlayColor : proc > 20 ? "#00E676" : proc > 5 ? "#FFA726" : "#EF5350"

          visible: mainWindow.pokazujZaawansowane && positionSource.deviceId !== ""
          Layout.alignment: Qt.AlignVCenter
          implicitWidth: bateriaWiersz.implicitWidth + 10
          implicitHeight: bateriaWiersz.implicitHeight + 4
          radius: 4
          color: Qt.rgba(0.118, 0.533, 0.898, 0.22) // #1e88e5, the advanced shelf
          border.width: 1
          border.color: "#1e88e5"

          Timer {
            running: bateriaOdbiornikaWskaznik.visible
            interval: 60000
            repeat: true
            onTriggered: bateriaOdbiornikaWskaznik.teraz = Date.now()
          }

          Row {
            id: bateriaWiersz
            anchors.centerIn: parent
            spacing: 4
            opacity: bateriaOdbiornikaWskaznik.stary ? 0.55 : 1.0

            Item {
              anchors.verticalCenter: parent.verticalCenter
              width: 18
              height: 10

              Rectangle {
                id: obudowa
                width: 16
                height: 10
                color: "transparent"
                border.width: 1.5
                border.color: Theme.mainOverlayColor
                radius: 2

                Rectangle {
                  x: 2.5
                  y: 2.5
                  height: parent.height - 5
                  width: Math.max(0, (parent.width - 5) * Math.min(100, Math.max(0, bateriaOdbiornikaWskaznik.proc)) / 100)
                  color: bateriaOdbiornikaWskaznik.kolor
                }
              }
              Rectangle {
                x: 16
                y: 3
                width: 2
                height: 4
                color: Theme.mainOverlayColor
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              font.pointSize: Theme.tinyFont.pointSize
              font.bold: true
              color: bateriaOdbiornikaWskaznik.kolor
              text: bateriaOdbiornikaWskaznik.proc < 0 ? "?" : bateriaOdbiornikaWskaznik.proc + "%"
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: text !== ""
              font.pointSize: Theme.tinyFont.pointSize
              color: Theme.mainOverlayColor
              opacity: 0.75
              text: bateriaOdbiornikaWskaznik.czas
            }
          }

          MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            onClicked: {
              if (typeof dataDrawer !== "undefined")
                dataDrawer.wykonajNarzedzie("terminalOdbiornika");
            }
          }
        }
      }
      }
    }
    }
  }

  //! Rysunek CAD do dolozenia po wczytaniu pustego projektu (kreator).
  /**
   * WorkField 21.09.2026 — układ pozycji menu, WSPÓLNY dla obu szuflad:
   * "lista" | "dwie" | "kafelki" | "ikony".
   *
   * Tu, a nie w szufladzie, bo szuflady są dwie i wybór ma być jeden.
   * Wiązanie z ustawień czyta wartość raz; pierwsze przypisanie je zrywa
   * i od tej pory zapis idzie przez onUkladPozycjiChanged.
   */
  property string ukladPozycji: settings.value("WorkField/szufladaUklad", "lista")

  onUkladPozycjiChanged: settings.setValue("WorkField/szufladaUklad", ukladPozycji)

  // WorkField 6.10.2026 — FUNKCJE EKSPERYMENTALNE W MENU: pokazuj / ukryj.
  // Ten sam wzór co `ukladPozycji` wyżej: jedno ustawienie na oknie
  // głównym, czytane przez obie szuflady (QfPozycjaMenu), przełączane
  // w Ustawieniach.
  //
  // NAPIS, NIE BOOL: `settings.value()` oddaje z pliku tekst, a tekst
  // "false" jest w JavaScripcie prawdą. Przełącznik zapisany jako
  // wyłączony włączałby się po restarcie.
  //
  // Domyślnie UKRYTE — tester dostaje aplikację, która ma działać.
  property string menuEksperymentalne: settings.value("WorkField/menuEksperymentalne", "ukryj")
  onMenuEksperymentalneChanged: settings.setValue("WorkField/menuEksperymentalne", menuEksperymentalne)
  readonly property bool pokazujEksperymentalne: menuEksperymentalne === "pokazuj"
  // WorkFieldGIS 19.10.2026 [WF-EKS-GDY-SA] — ile pozycji menu jest na półce
  // eksperymentalnej (zgłaszają się same, QfPozycjaMenu). Zero = półki
  // nie pokazujemy wcale: ani kropki w szufladach, ani karty w Ustawieniach.
  property int liczbaEksperymentalnych: 0
  readonly property bool saEksperymentalne: liczbaEksperymentalnych > 0

  // WorkField 8.10.2026 [WF-POLKA-ZAAWANSOWANE] — trzecia półka: ZAAWANSOWANE.
  // Działa i jest pewne, ale nie każdy tego potrzebuje (wydruki, wtyczki,
  // moduły, diagnostyka). Ten sam wzór co `menuEksperymentalne`: napis, nie
  // bool, jedno ustawienie na oknie głównym.
  //
  // Domyślnie UKRYTE — decyzja Piotra z 8.10.2026 (zmieniona tego samego
  // dnia): „pierwsze otwarcie aplikacji powinno być w wersji CORE”. Kto
  // raz przełączył, ma swój wybór zapisany i nic mu się nie zmienia.
  // `!== "ukryj"` zostaje: każdy inny ZAPISANY napis pokazuje funkcje.
  property string menuZaawansowane: settings.value("WorkField/menuZaawansowane", "ukryj")
  onMenuZaawansowaneChanged: settings.setValue("WorkField/menuZaawansowane", menuZaawansowane)
  readonly property bool pokazujZaawansowane: menuZaawansowane !== "ukryj"

  // WorkFieldGIS 24.10.2026 [WF-RECEIVER-BATTERY] — last battery reading of the
  // external receiver from the receiver terminal (percent, -1 = none; time in ms).
  // The terminal sets both; the indicator next to FIX shows them.
  property int bateriaOdbiornika: settings.valueInt("WorkField/odbiornikBateriaProc", -1)
  property double bateriaOdbiornikaMs: Number(settings.value("WorkField/odbiornikBateriaMs", 0)) || 0

  // WorkFieldGIS 19.10.2026 — znaczniki półek (kropki) w nagłówkach szuflad:
  // "pokazuj" / "ukryj", domyślnie pokazane. Wzór jak wyżej: napis, nie bool.
  property string znacznikiPolek: settings.value("WorkField/znacznikiPolek", "pokazuj")
  onZnacznikiPolekChanged: settings.setValue("WorkField/znacznikiPolek", znacznikiPolek)

  property string cadRysunek: ""
  property string cadUklad: ""
  property string cadKatalog: ""

  /**
   * Sklada projekt z rysunku CAD: podklad + trzy warstwy robocze.
   *
   * Warstwy w `dane.gpkg` obok projektu, kazda z OPIS / DATA / ZDJECIE.
   * Nazwy po polsku i po CADowemu. „Poligony" bez dopisku "(hatch)":
   * nawiasy w nazwie warstwy wchodza potem w nazwe tabeli zalacznikow
   * (ZAL_<WARSTWA>), a tabela GeoPackage ze spacja i nawiasami gryzie
   * przy kazdym recznym SQL-u. Uwaga Piotra, 22.09.2026.
   */
  /**
   * Rysunek DXF do OTWARTEGO projektu — zwraca liczbę dodanych warstw.
   *
   * Jedna droga dla dwóch wejść: kreatora „Projekt z DXF" i okna
   * „Import z rysunku DXF", które dokłada kolejny rysunek do projektu
   * już istniejącego. Gdyby były dwie, druga nie miałaby ani układu,
   * ani stylu, ani podziału na typy geometrii — a to jest dokładnie ta
   * lista, po której chodziliśmy pięć razy 18.09.
   */
  function dodajRysunekCAD(rysunek) {
    // [WF-TREE-FREEZE] 30.12.2026 — przenosi warstwy w legendzie: lista warstw zamrożona na czas pracy.
    if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.withFrozenLayerTree)
      return mainWindow.withFrozenLayerTree("rysunek CAD", function () { return _addCadDrawingUnfrozen(rysunek); });
    console.log("WorkField [WF-TREE-FREEZE]: " + "rysunek CAD" + " — brak mainWindow, bez zamrożenia");
    return _addCadDrawingUnfrozen(rysunek);
  }

  function _addCadDrawingUnfrozen(rysunek) {
    if (!qgisProject)
      return 0;
    // RYSUNEK PRZEZ `warstwyZPliku` — ta sama droga, ktora QField idzie
    // przy otwieraniu pliku z menedzera. `new QgsVectorLayer(uri)` nie
    // wystarcza: warstwa nie ma ukladu (DXF go nie niesie), nie ma stylu
    // (kolory encji siedza w `OGR_STYLE`, wyliczanym w locie) i nie jest
    // rozdzielona na typy geometrii.
    //
    // Probowalismy pieciu obejsc — `setCrs`, `option:CRS=`, `crs=`,
    // `fallbackCrs`, import z `-a_srs`. Wszystkie leczyly objaw
    // (18.09.2026, docs/ImportDXF.md).
    let podkladow = 0;
    let warstwyCAD = [];
    let cadLayerIds = []; // [WF-CRS-DETECT]
    try {
      warstwyCAD = LayerUtils.warstwyZPliku(rysunek) || [];
    } catch (e) {
      warstwyCAD = [];
    }
    for (const c of warstwyCAD) {
      if (!c.warstwa)
        continue;
      // Nazwa po ludzku: "Rysunek CAD — linie" zamiast "entities".
      c.warstwa.name = c.typ !== "inne"
                       ? qsTr("Rysunek CAD — %1").arg(c.typ)
                       : qsTr("Rysunek CAD");
      if (!ProjectUtils.addMapLayer(qgisProject, c.warstwa))
        continue;
      podkladow++;
      cadLayerIds.push(c.warstwa.id);

      // Punkty i teksty w JEDNOSTKACH MAPY, z progiem widocznosci.
      // Rysunek ma trzydziesci tysiecy obiektow: przy widoku ogolnym maja
      // znikac same z siebie, a pojawiac sie przy zblizeniu — tak jak
      // w CADzie. Symbol w milimetrach zalalby ekran.
      //
      // Linie zostaja bez zmian: kolory i grubosci przyszly ze zrodla
      // (`loadDefaultStyle`) i sa dobre.
      if (c.typ === "punkty") {
        // Teksty w DXF to osobne encje z polem `Text`, nie atrybuty
        // punktow — same z siebie nie sa pokazywane.
        LayerUtils.doprawCAD(c.warstwa, 0.1, 2000, "Text", 0.5);
      }

      // Grupa, zeby trzy warstwy rysunku dalo sie zgasic jednym tapnieciem
      // i zeby nie mieszaly sie z warstwami roboczymi.
      if (typeof NarzedziaProjektu !== "undefined")
        NarzedziaProjektu.doGrupy(qgisProject, c.warstwa,
                                  qsTr("Rysunek CAD"), false, true);
    }
    if (podkladow === 0)
      displayToast(qsTr("Nie udało się wczytać rysunku — projekt bez podkładu"),
                   "warning");

    // [WF-OSM-VECTOR] 24.11.2026 — grupa „Rysunek CAD” wchodzi na dół legendy,
    // POD podkład OSM dodany przy otwarciu. Przesuwamy podkład z powrotem na dół
    // (obie drogi: kreator „Projekt z DXF” i „Import z rysunku DXF”).
    if (podkladow > 0)
      mainWindow.ensureOsmBasemap("cad", false);

    // [WF-CRS-DETECT] 24.11.2026 — układ rysunku po wartościach i widok na
    // główną część rysunku (Adamowizna: śmieci przy 0,0 rozciągały zasięg
    // aż po Abu Zabi). Kolizja — okno z wyborem.
    if (cadLayerIds.length > 0)
      mainWindow.crsCheckLayers(cadLayerIds, "cad", true);

    return podkladow;
  }

  function zlozProjektZCAD(rysunek, uklad, katalog) {
    if (!qgisProject)
      return;

    const podkladow = mainWindow.dodajRysunekCAD(rysunek);
    if (podkladow === 0)
      displayToast(qsTr("Nie udało się wczytać rysunku — projekt bez podkładu"),
                   "warning");

    const baza = katalog + "/dane.gpkg";
    const pola = [
      { "name": "OPIS", "type": "text" },
      { "name": "DATA", "type": "date" },
      { "name": "ZDJECIE", "type": "text" }
    ];
    const robocze = [
      { "nazwa": qsTr("Punkty"), "typ": "Point" },
      { "nazwa": qsTr("Linie"), "typ": "LineString" },
      { "nazwa": qsTr("Poligony"), "typ": "Polygon" }
    ];

    let zalozone = 0;
    // Kolejnosc ma znaczenie: punkty, linie, poligony - tak samo jak klucze
    // wfg_cad/* nizej. Pusty wpis, gdy ktoras warstwa nie wstala.
    let zalozoneWarstwy = [];
    for (const w of robocze) {
      let warstwa = null;
      try {
        warstwa = LayerUtils.createEmptyLayer(baza, w.nazwa, w.typ, uklad, pola);
      } catch (e) {
        warstwa = null;
      }
      zalozoneWarstwy.push(warstwa);
      if (!warstwa)
        continue;
      LayerUtils.setAttachmentField(warstwa, "ZDJECIE");
      // WFG-etykiety-OPIS: bez etykiet eksport DXF nie ma z czego zrobic
      // tekstow - QgsDxfExport zapisuje napisy tylko z wlaczonego etykietowania.
      // Rozmiar 0 i prog 0 = symbol i widocznosc bez zmian, same etykiety.
      LayerUtils.doprawCAD(warstwa, 0, 0, "OPIS", 0.5);
      if (ProjectUtils.addMapLayer(qgisProject, warstwa))
        zalozone++;
    }

    // Stempel modulu i ID warstw roboczych: bez nich "Wyczysc dane" odmawia,
    // a rozpoznanie szukaloby warstw po samej geometrii i trafilo w pierwsza
    // lepsza warstwe punktowa w projekcie.
    if (typeof NarzedziaProjektu !== "undefined") {
      NarzedziaProjektu.wlasciwosc(qgisProject, "wfg_moduly", "cad", "1.0");
      const kluczeRobocze = ["warstwaPunktow", "warstwaLinii", "warstwaPoligonow"];
      for (let i = 0; i < zalozoneWarstwy.length && i < kluczeRobocze.length; i++) {
        if (zalozoneWarstwy[i])
          NarzedziaProjektu.wlasciwosc(qgisProject, "wfg_cad", kluczeRobocze[i], zalozoneWarstwy[i].id);
      }
    }

    if (typeof NarzedziaProjektu !== "undefined")
      NarzedziaProjektu.zapiszProjekt(qgisProject);

    // [WF-AUTO-EQUIP] 24.11.2026 — warstwy robocze powstały PO sprawdzeniu przy
    // otwarciu; są puste, więc identyfikatory dostają od razu, bez pytania.
    mainWindow.autoEquipCheck();

    // Podklad OSM (wektorowy) jest juz w projekcie [WF-OSM-VECTOR, 24.11];
    // ortofoto i inne podklady CADowiec doklada sam w zakladce Warstwy
    // ("Dodaj podkład") — wskazujemy, gdzie to jest.
    if (zalozone === robocze.length)
      displayToast(qsTr("Projekt gotowy. Ortofotomapę i inne podkłady dodasz w zakładce Warstwy."),
                   "info",
                   qsTr("Warstwy"),
                   function () {
                     // `otworzSekcje` otwiera szuflade i przelacza sekcje
                     // jednym wywolaniem; 2 = Warstwy (Zlecenia, Projekt,
                     // Warstwy, Stylizacja).
                     dashBoard.otworzSekcje(2);
                   });
    else
      displayToast(qsTr("Projekt złożony częściowo: %1 z %2 warstw")
                    .arg(zalozone).arg(robocze.length), "warning");
  }

  // WorkField: tytul projektu do paska stanu i szuflady
  //! WorkField: interpreter przepisow widoczny jako mainWindow.przepisy
  property alias przepisy: qfPrzepis

  // WorkField 22.08: wejscie prosto w sekcje ustawien, z pominieciem ekranu
  // z indeksem — jego role przejela zakladka Ustawienia w prawej szufladzie.
  /**
   * WorkField 23.08.2026 — WEJSCIE I WYJSCIE JEDNYM PRZYCISKIEM.
   *
   * Przyciski "Close 3D view" i "Close measure tool" siedza w `mainMenuBar`,
   * ktory jest widoczny WYLACZNIE na Androidzie i iOS. Na komputerze wlaczenie
   * widoku 3D bylo wiec podrozą w jedna strone: nie bylo czym wyjsc.
   *
   * Sygnaly `toggle3DView` i `toggleMeasurementTool` mimo nazwy tylko WLACZAJA
   * (`activate3DMode`, `activateMeasurementMode`) — druga polowe przelacznika
   * dokladamy tutaj, w jednym miejscu dla wszystkich wywolan.
   */
  function przelaczWidok3D() {
    if (stateMachine.state === '3d') {
      if (mapCanvas3DLoader.item && mapCanvas3DLoader.item.playClosingAnimation) {
        mapCanvas3DLoader.item.playClosingAnimation(function () {
          mainWindow.close3DView();
        });
      } else {
        mainWindow.close3DView();
      }
      return;
    }
    activate3DMode();
  }

  function przelaczPomiar() {
    if (stateMachine.state === 'measure') {
      mainWindow.closeMeasureTool();
      return;
    }
    if (featureListForm.state === "ProcessingAlgorithmForm") {
      cancelAlgorithmDialog.visible = true;
      return;
    }
    activateMeasurementMode();
  }

  //! WorkField 23.08.2026 — pasek wyszukiwania wyszedl z ustawien do Narzedzi
  function pokazUstawieniaLokalizatora() {
    locatorSettings.open();
    locatorSettings.focus = true;
  }

  function pokazUstawienia(kategoria) {
    qfieldSettings.visible = true;
    if (kategoria) {
      qfieldSettings.wprostZSzuflady = true;
      qfieldSettings.openCategory(kategoria);
    }
  }

  // [WF-OSM-VECTOR] WorkFieldGIS 24.11.2026 — Piotr: podkład wektorowy OSM
  // (OpenFreeMap) w każdym projekcie: nowym, otwieranym, zapisywanym,
  // zapisywanym jako; zawsze na dole legendy. Jedna droga dla wszystkich
  // wywołań, żeby przełącznik w Ustawieniach → Teren działał wszędzie.
  readonly property string osmBasemapSettingKey: "WorkField/osmVectorBasemap"
  function osmBasemapAddedText() {
    return qsTr("Dodano podkład wektorowy OpenStreetMap. Możesz to wyłączyć w Ustawieniach → Teren.");
  }
  // [WF-TREE-FREEZE] WorkFieldGIS 30.12.2026 — przenosiny węzła legendy (kopia
  // i usunięcie: NarzedziaProjektu.doGrupy, grupaNaDol, moduł „załączniki”)
  // przy żywej płaskiej liście warstw to ta sama droga do wywrotki co
  // [WF-OSM-MOVE]. Jedna droga dla wszystkich: lista zamrożona na czas pracy
  // i zbudowana od nowa po niej. Cudzego zamrożenia (np. wczytywanie projektu)
  // nie ruszamy: unfreeze() zeruje licznik, więc zdjęlibyśmy je przedwcześnie.
  function withFrozenLayerTree(label, work) {
    const tree = dashBoard.layerTree;
    const ownFreeze = tree && !tree.isFrozen;
    if (ownFreeze)
      tree.freeze();
    try {
      return work();
    } finally {
      if (ownFreeze) {
        tree.unfreeze(true);
        console.log("WorkField [WF-TREE-FREEZE]: " + label + " — lista warstw zbudowana od nowa");
      }
    }
  }
  function ensureOsmBasemap(trigger, announce) {
    if (!settings.valueBool(osmBasemapSettingKey, true)) {
      console.log("WorkField [WF-OSM-VECTOR]: " + trigger + " — wyłączone w ustawieniach");
      return { "ok": true, "dodano": false, "przeniesiono": false, "opis": "", "disabled": true };
    }
    // [WF-OSM-MOVE] WorkFieldGIS 24.11.2026 — wywrotka SEGV w
    // QfFlatLayerTreeModelBase::data (QMetaObject::cast). Trzy pomiary Piotra:
    // wywraca się tylko przy otwarciu z „przeniesiono=true”. Płaska lista
    // warstw trzyma zwykłe indeksy modelu, a przenosiny kasują węzeł legendy —
    // dlatego na czas przenosin lista jest zamrożona, a po nich budowana od
    // nowa. Cudzego zamrożenia (wczytywanie projektu) nie ruszamy.
    const tree = dashBoard.layerTree;
    const ownFreeze = tree && !tree.isFrozen;
    if (ownFreeze)
      tree.freeze();
    let result;
    try {
      result = NarzedziaProjektu.ensureOsmVectorBasemap(qgisProject);
    } catch (e) {
      console.log("WorkField [WF-OSM-VECTOR]: " + trigger + " failed: " + e);
      if (ownFreeze)
        tree.unfreeze(true);
      return { "ok": false, "dodano": false, "przeniesiono": false, "opis": "", "disabled": false };
    }
    if (ownFreeze) {
      const rebuild = result.dodano || result.przeniesiono;
      tree.unfreeze(rebuild);
      if (rebuild)
        console.log("WorkField [WF-OSM-MOVE]: " + trigger + " — lista warstw zbudowana od nowa");
    } else if (result.dodano || result.przeniesiono) {
      console.log("WorkField [WF-OSM-MOVE]: " + trigger + " — lista warstw była już zamrożona, przebuduje ją właściciel");
    }
    console.log("WorkField [WF-OSM-VECTOR]: " + trigger + " ok=" + result.ok + " dodano=" + result.dodano + " przeniesiono=" + result.przeniesiono + (result.ok ? "" : " (" + result.opis + ")"));
    if (announce && result.dodano)
      displayToast(osmBasemapAddedText());
    return result;
  }

  // [WF-AUTO-EQUIP] WorkFieldGIS 24.11.2026 — Piotr: identyfikatory (uuid)
  // i wyposażenie projektu uzupełniane przy otwarciu; „telefon i tak ostrzega,
  // że tego nie ma w warstwie i zostawia użytkownika ze stresem”. Warstwy bez
  // obiektów (świeży projekt) — od razu; warstwy z danymi i moduły — po
  // pytaniu. Wyłącznik: Ustawienia → Teren (WorkField/autoEquipProject).
  readonly property string autoEquipSettingKey: "WorkField/autoEquipProject"
  property var autoEquipPlan: null
  function autoEquipModules() {
    // Only modules the app may install itself (catalog "gdzie": teren) and
    // that ask nothing — structure modules stay in the office (WYPOSAZENIE.md).
    let out = [];
    let stan = [];
    try {
      stan = autoEquipCatalog.sprawdz(qgisProject) || [];
    } catch (e) {
      stan = [];
    }
    for (const m of stan) {
      if (m.stan !== "brak" && m.stan !== "starszy")
        continue;
      // 24.11 22:28 — „klawisze” pyta o warstwy (pole `pyta`), a bez odpowiedzi
      // kończył się błędem przy każdym otwarciu. Moduły z pytaniem — tylko w oknie.
      if (autoEquipCatalog.mozeZalozyc(m.modul) !== "" || autoEquipCatalog.zapowiedzModulu(m.modul) !== "" || (m.pyta !== undefined && m.pyta !== ""))
        continue;
      out.push({ "modul": m.modul, "nazwa": m.nazwa, "stan": m.stan });
    }
    return out;
  }
  function autoEquipCheck() {
    if (autoEquipDialog.visible)
      return;
    if (!settings.valueBool(autoEquipSettingKey, true)) {
      console.log("WorkField [WF-AUTO-EQUIP]: wyłączone w ustawieniach");
      return;
    }
    let identity = { "layers": [], "withData": [], "files": [], "projectHasData": false };
    try {
      identity = NarzedziaProjektu.identityFieldsPlan(qgisProject);
    } catch (e) {
      console.log("WorkField [WF-AUTO-EQUIP]: plan failed: " + e);
    }
    const modules = autoEquipModules();
    console.log("WorkField [WF-AUTO-EQUIP]: bez uuid " + identity.layers.length + " (z danymi " + identity.withData.length + "), moduły do założenia " + modules.length);
    if (identity.layers.length === 0 && modules.length === 0)
      return;
    // A project without data (fresh, from DXF): no question. With data:
    // fields in layers with objects or a module (a new version of a module on
    // a project with data needs a yes — workfield-obieg §6) — the question.
    if (identity.withData.length === 0 && !(modules.length > 0 && identity.projectHasData)) {
      autoEquipRun({ "identity": identity, "modules": modules });
      return;
    }
    autoEquipPlan = { "identity": identity, "modules": modules };
    autoEquipDialog.open();
  }
  function autoEquipRun(plan) {
    // [WF-TREE-FREEZE] 30.12.2026 — przenosi warstwy w legendzie: lista warstw zamrożona na czas pracy.
    if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.withFrozenLayerTree)
      return mainWindow.withFrozenLayerTree("auto-wyposażenie", function () { return _autoEquipRunUnfrozen(plan); });
    console.log("WorkField [WF-TREE-FREEZE]: " + "auto-wyposażenie" + " — brak mainWindow, bez zamrożenia");
    return _autoEquipRunUnfrozen(plan);
  }

  function _autoEquipRunUnfrozen(plan) {
    let done = [];
    let failed = [];
    // Moduły NAJPIERW: „załączniki” zakłada nowe tabele zdjęć (24.11 22:28 zostały
    // bez uuid, bo identyfikatory szły przed nimi). Identyfikatory potem, z planem
    // policzonym od nowa.
    for (const m of plan.modules) {
      const w = autoEquipCatalog.zaloz(qgisProject, m.modul);
      (w.ok ? done : failed).push(m.nazwa + ": " + w.opis);
    }
    let identityNow = plan.identity;
    try {
      identityNow = NarzedziaProjektu.identityFieldsPlan(qgisProject);
    } catch (e) {
      console.log("WorkField [WF-AUTO-EQUIP]: plan failed: " + e);
    }
    if (identityNow.layers.length > 0) {
      const w = NarzedziaProjektu.repairIdentityWithBackup(qgisProject);
      (w.ok ? done : failed).push(w.opis);
    }
    const saved = ProjectUtils.saveProject(qgisProject);
    console.log("WorkField [WF-AUTO-EQUIP]: zrobione: " + done.join(" | ") + (failed.length ? " BŁĘDY: " + failed.join(" | ") : "") + ", zapis " + saved);
    if (failed.length > 0 || !saved)
      displayToast(qsTr("Uzupełnianie projektu nie w pełni się udało: %1").arg(failed.length ? failed.join("; ") : qsTr("projektu nie zapisano")), "warning");
    else
      displayToast(qsTr("Uzupełniono identyfikatory i wyposażenie projektu. Możesz to wyłączyć w Ustawieniach → Teren."));
    if (typeof dashBoard !== "undefined" && dashBoard.odswiezWyposazenie)
      dashBoard.odswiezWyposazenie();
  }

  // [WF-CRS-DETECT] 24.11.2026 — układ warstwy rozpoznany po WARTOŚCIACH
  // współrzędnych (NarzedziaProjektu.detectLayerCrs). Piotr 23:40: kolizję
  // o rzędy wielkości pokazujemy do zatwierdzenia — transformacja w locie
  // (warstwa dostaje układ, plik bez zmian) albo konwersja (kopia w układzie
  // projektu do dane.gpkg, przedtem migawka bazy). Obiekty przy 0,0
  // i współrzędne lokalne — sam komunikat. Trzy wejścia: dodanie pliku,
  // otwarcie projektu, Narzędzia → „Układy warstw — sprawdź”.
  property var crsQueue: []
  property var crsHandled: ({})
  property var crsAddedPending: []
  property bool crsBusy: false
  property bool crsProjectLoading: false

  function crsReset() {
    crsQueue = [];
    crsHandled = ({});
    crsAddedPending = [];
  }

  // QgsRectangle nie ma w QML odczytu współrzędnych — nie da się go łączyć
  // w JS. Przy kilku warstwach rysunku bierzemy tę z największą liczbą
  // obiektów w układzie (zwykle linie). Wywnioskowane, nie zmierzone.
  function crsZoomTo(extent) {
    if (!extent)
      return;
    Qt.callLater(function () {
      mapCanvas.mapSettings.extent = extent;
      console.log("WorkField [WF-CRS-DETECT]: widok przybliżony do głównej części warstwy");
    });
  }

  function crsTake(entries, trigger, zoom) {
    let notes = [];
    let zoomEntry = null;
    // [WF-CRS-AUTO] 25.11.2026 — do cichego ustawienia układu (niżej)
    const projectAuthid = qgisProject && qgisProject.crs ? qgisProject.crs.authid : "";
    const wasDirty = ProjectUtils.isProjectDirty(qgisProject);
    let autoAssigned = 0;
    for (const e of entries) {
      if (!e || !e.layerId)
        continue;
      crsHandled[e.layerId] = true;
      if (e.kind === "ok" || e.kind === "skip") {
        if (zoom && e.extent && (!zoomEntry || e.inside > zoomEntry.inside))
          zoomEntry = e;
        continue;
      }
      console.log("WorkField [WF-CRS-DETECT]: " + trigger + " — " + e.kind + " — " + e.opis);
      // [WF-CRS-AUTO] 25.11.2026 — warstwa BEZ układu (DXF go nie niesie),
      // a liczby pasują do układu projektu: to nie kolizja rzędów wielkości,
      // tylko brak metryczki. Ustawiamy w locie bez pytania, plik bez zmian.
      // Piotr 7:22: okno przy każdym rysunku prowadziło do zbędnej konwersji.
      if (e.kind === "collision" && !e.declared && e.detected === projectAuthid) {
        const a = NarzedziaProjektu.assignLayerCrs(qgisProject, e.layerId, e.detected);
        console.log("WorkField [WF-CRS-AUTO]: " + trigger + " — " + (a.ok ? "ok" : "BŁĄD") + ": " + a.opis);
        if (a.ok) {
          autoAssigned++;
          if (e.outside > 0)
            notes.push(qsTr("„%1”: %2 z %3 obiektów leży poza obszarem układu %4 (np. przy punkcie 0,0) — widok ich nie obejmuje.").arg(e.name).arg(e.outside).arg(e.total).arg(e.detected));
          if (zoom && e.extent && (!zoomEntry || e.inside > zoomEntry.inside))
            zoomEntry = e;
          continue;
        }
      }
      if (e.kind === "collision" || e.kind === "swapped") {
        if (mainWindow.crsQueue.some(q => q.layerId === e.layerId))
          continue;
        e.trigger = trigger;
        e.zoom = zoom;
        mainWindow.crsQueue.push(e);
      } else if (e.kind === "outliers") {
        notes.push(e.opis);
        if (zoom && e.extent && (!zoomEntry || e.inside > zoomEntry.inside))
          zoomEntry = e;
      } else if (e.kind === "local") {
        notes.push(e.opis);
      } else if (e.kind === "unknown" && trigger === "narzedzia") {
        // Przy otwarciu i dodaniu — tylko log: dane spoza Polski są
        // poprawne, a komunikat przy każdym otwarciu byłby szumem.
        notes.push(e.opis);
      }
    }
    // Przy otwarciu i z Narzędzi zapisujemy od razu (jak podkład OSM), żeby
    // nie powtarzało się przy każdym otwarciu. Rysunek z kreatora zapisuje
    // zlozProjektZCAD, a import do projektu i tak go zmienia.
    if (autoAssigned > 0 && !wasDirty && trigger !== "cad") {
      const saved = ProjectUtils.saveProject(qgisProject);
      console.log("WorkField [WF-CRS-AUTO]: projekt zapisany: " + saved);
    }
    if (zoomEntry)
      crsZoomTo(zoomEntry.extent);
    if (notes.length > 0)
      displayToast(notes.join("\n"), "warning");
    Qt.callLater(mainWindow.crsShowNext);
  }

  function crsCheckLayers(layerIds, trigger, zoom) {
    let entries = [];
    for (const id of layerIds) {
      try {
        entries.push(NarzedziaProjektu.detectLayerCrs(qgisProject, id));
      } catch (e) {
        console.log("WorkField [WF-CRS-DETECT]: " + trigger + " — błąd sprawdzania: " + e);
      }
    }
    crsTake(entries, trigger, zoom);
  }

  function crsCheckProject(trigger) {
    let res = { "checked": 0, "ms": 0, "entries": [] };
    try {
      res = NarzedziaProjektu.checkProjectCrs(qgisProject);
    } catch (e) {
      console.log("WorkField [WF-CRS-DETECT]: " + trigger + " — błąd sprawdzania: " + e);
    }
    const all = res.entries || [];
    // Przy otwarciu — bez warstw, o które już pytaliśmy w tej sesji projektu.
    // Z Narzędzi — wszystko, także pominięte.
    const entries = trigger === "narzedzia" ? all : all.filter(e => !crsHandled[e.layerId]);
    console.log("WorkField [WF-CRS-DETECT]: " + trigger + " — sprawdzone " + res.checked + ", do zgłoszenia " + entries.length + ", " + res.ms + " ms");
    if (trigger === "narzedzia" && entries.length === 0)
      displayToast(qsTr("Układy warstw zgodne z wartościami współrzędnych (sprawdzone: %1)").arg(res.checked));
    crsTake(entries, trigger, false);
    return res;
  }

  function crsShowNext() {
    if (crsQueue.length === 0)
      return;
    // Okno jeszcze się zamyka (animacja) albo czeka okno uzupełniania
    // projektu — dwa okna naraz zasłaniają się. Ponawiamy za chwilę.
    if (crsDialog.visible || autoEquipDialog.visible) {
      crsRetryTimer.restart();
      return;
    }
    crsDialog.entry = crsQueue.shift();
    crsDialog.open();
  }

  function crsApply(entry, action) {
    if (!entry)
      return;
    const wasDirty = ProjectUtils.isProjectDirty(qgisProject);
    let r = { "ok": false, "opis": "" };
    crsBusy = true;
    try {
      if (action === "assign") {
        r = NarzedziaProjektu.assignLayerCrs(qgisProject, entry.layerId, entry.detected);
      } else {
        // Konwersja usuwa starą warstwę i wstawia nową — lista warstw
        // zamrożona i zbudowana od nowa (lekcja z [WF-OSM-MOVE]).
        const tree = dashBoard.layerTree;
        const ownFreeze = tree && !tree.isFrozen;
        if (ownFreeze)
          tree.freeze();
        try {
          r = NarzedziaProjektu.convertLayerToProjectDb(qgisProject, entry.layerId, entry.detected, entry.swapped === true);
        } finally {
          if (ownFreeze)
            tree.unfreeze(true);
        }
      }
    } catch (e) {
      r = { "ok": false, "opis": String(e) };
    }
    crsBusy = false;
    if (r.layerId)
      crsHandled[r.layerId] = true;
    console.log("WorkField [WF-CRS-FIX]: " + action + " „" + entry.name + "” — " + (r.ok ? "ok" : "BŁĄD") + ": " + r.opis);
    if (r.ok) {
      if (entry.zoom && entry.extent)
        crsZoomTo(entry.extent);
      if (!wasDirty) {
        const saved = ProjectUtils.saveProject(qgisProject);
        console.log("WorkField [WF-CRS-FIX]: projekt zapisany: " + saved);
      }
    }
    if (r.opis)
      displayToast(r.opis, r.ok ? "info" : "warning");
    Qt.callLater(mainWindow.crsShowNext);
  }

  property string projectTitle: ""
  function refreshProjectTitle() {
    projectTitle = qgisProject && qgisProject.fileName !== "" ? iface.projectTitle() : "";
  }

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
  property bool sceneBorderless: false
  property double sceneTopMargin: SafeArea.margins.top
  // [WF-TOPBAR-SOLID] 10.12.2026 — na telefonie mapa zaczyna się pod belką.
  // topBarInset: ostatnia niezerowa wysokość belki; nie spada do 0, gdy belkę
  // zasłania pełnoekranowy ekran (Warstwy, Ustawienia), więc mapa nie skacze.
  readonly property bool solidTopBar: Qt.platform.os === "android" || Qt.platform.os === "ios"
  property real topBarInset: 0
  property double sceneBottomMargin: SafeArea.margins.bottom
  property double sceneLeftMargin: SafeArea.margins.left
  property double sceneRightMargin: SafeArea.margins.right

  onSceneLoadedChanged: {
    // WorkField: dokowany panel wraca w stanie z poprzedniej sesji
    if (sceneLoaded && Qt.platform.os !== "android" && Qt.platform.os !== "ios" && settings.valueBool('WorkField/lewyPanelOtwarty', false)) {
      dashBoard.otworzSekcje(settings.valueInt('WorkField/lewyPanelSekcja', 2));
    }
    // This requires the scene to be fully loaded not to crash due to possibility of
    // a thread blocking permission request being thrown
    if (positioningSettings.positioningActivated) {
      // WorkField: na komputerze bez automatycznego startu pozycjonowania
      // (odbiornik zwykle niepodpięty => pętla błędów Bluetooth i toasty);
      // ręczne włączenie przyciskiem działa bez zmian
      if (Qt.platform.os === "android" || Qt.platform.os === "ios") {
        positionSource.active = true;
      }
    }
  }

  Settings {
    id: mainWindowSettings

    property real x: 0
    property real y: 0
    property real width: 300
    property real height: 300

    property string screenConfiguration: ''

    Component.onCompleted: {

      if (Qt.platform.os !== "ios" && Qt.platform.os !== "android") {
        let currentScreensConfiguration = `${Qt.application.screens.length}`;
        for (let screen of Qt.application.screens) {
          currentScreensConfiguration += `:${screen.width}x${screen.height}-${screen.virtualX}-${screen.virtualY}`;
        }
        const minimumSize = 300;
        if (screenConfiguration == '') {
          screenConfiguration = currentScreensConfiguration;
          x = mainWindow.x;
          y = mainWindow.y;
          width = Math.max(mainWindow.width, minimumSize);
          height = Math.max(mainWindow.height, minimumSize);
          if (mainWindow.width !== width) {
            mainWindow.width = width;
          }
          if (mainWindow.height !== height) {
            mainWindow.height = height;
          }
        } else if (screenConfiguration != currentScreensConfiguration) {
          screenConfiguration = currentScreensConfiguration;
          mainWindow.x = Math.min(x, mainWindow.screen.width - width);
          mainWindow.y = Math.min(y, mainWindow.screen.height - height);
          mainWindow.width = Math.max(width, minimumSize);
          mainWindow.height = Math.max(height, minimumSize);
        } else {
          mainWindow.x = x;
          mainWindow.y = y;
          mainWindow.width = Math.max(width, minimumSize);
          mainWindow.height = Math.max(height, minimumSize);
        }
      }
    }

    Component.onDestruction: {
      if (Qt.platform.os !== "ios" && Qt.platform.os !== "android") {
        mainWindowSettings.x = mainWindow.x;
        mainWindowSettings.y = mainWindow.y;
        mainWindowSettings.width = mainWindow.width;
        mainWindowSettings.height = mainWindow.height;
      }
    }
  }

  /**
   * WorkField 24.08.2026 — BARWY NAPISOW NA KONTROLKACH, W JEDNYM MIEJSCU.
   *
   * Piotr: "niektore napisy na przyciskach sa ciemne na ciemnym tle".
   * To ta sama choroba co tlo paneli, tylko od strony pierwszego planu:
   * styl pulpitowy (org.kde.desktop) NIE CZYTA `Material.foreground`. Bierze
   * barwy z PALETY, a paleta byla domyslna, czyli dobrana pod jasne tlo.
   * Stad ciemnoszary napis "Odswiez" na ciemnym panelu.
   *
   * Poprawiamy w palecie okna, bo paleta dziedziczy sie w dol na wszystkie
   * kontrolki — tak samo jak `Material.background` zwiazane wyzej. Latanie
   * pojedynczych przyciskow zostawiloby setke pozostalych.
   *
   * `base` i `text` zostaja NIETKNIETE swiadomie: to role pol tekstowych,
   * ktore dzisiaj wygladaja dobrze (biale pole, ciemny napis). Zmiana jednej
   * bez drugiej dalaby jasny napis na bialym tle — czyli dokladnie ten blad,
   * ktory naprawiamy, tylko w druga strone.
   */
  palette {
    link: QfTheme.mainColor
    linkVisited: QfTheme.mainColor

    // napis na zwyklym i plaskim przycisku — to bylo zle widoczne
    buttonText: QfTheme.mainTextColor
    button: QfTheme.controlBackgroundColor
    // etykiety poza polami tekstowymi
    windowText: QfTheme.mainTextColor
    // `highlighted: true` — bez tego styl rysowal bialy prostokat
    highlight: QfTheme.mainColor
    highlightedText: QfTheme.mainOverlayColor
    // wygaszony przycisk ma byc czytelny jako WYGASZONY, a nie niewidoczny
    disabled {
      buttonText: QfTheme.mainTextDisabledColor
      windowText: QfTheme.mainTextDisabledColor
    }
  }

  Connections {
    target: QfTheme

    function onDarkThemeChanged() {
      Application.styleHints.colorScheme = QfTheme.darkTheme ? Qt.ColorScheme.Dark : Qt.ColorScheme.Light;
    }
  }

  QfLocatorModelSuperBridge {
    id: locatorBridge
    objectName: "locatorBridge"

    activeLayer: dashBoard.activeLayer
    bookmarks: bookmarkModel
    featureListController: featureListForm.extentController
    mapSettings: mapCanvas.mapSettings
    navigation: navigation
    geometryHighlighter: geometryHighlighter.geometryWrapper
    keepScale: qfieldSettings.locatorKeepScale

    onMessageEmitted: {
      displayToast(text);
    }

    onRequestJumpToPoint: function (center, scale, handleMargins) {
      mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
    }
  }

  //this keyHandler is because otherwise the back-key is not handled in the mainWindow. Probably this could be solved cuter.
  Item {
    id: keyHandler
    objectName: "keyHandler"

    visible: true
    focus: true

    Keys.onReleased: event => {
      if (event.modifiers === Qt.NoModifier) {
        if (event.key === Qt.Key_Back || event.key === Qt.Key_Escape) {
          if (featureListForm.visible) {
            featureListForm.hide();
          } else if (geometryEditingVertexModel.vertexCount > 0) {
            // WorkField: poza Androidem/iOS nie ma mainMenuBar z przyciskiem
            // "Stop editing" — Escape/Back konczy edycje geometrii
            geometryEditorsToolbar.cancelEditors();
          } else if (stateMachine.state === 'digitize') {
            // WorkField: wyjscie z trybu dodawania obiektow — pierwszy
            // Escape/Back porzuca niedokonczony ksztalt, drugi wraca
            // do Przegladania (dotad jedynym wyjsciem byl olowek w panelu)
            if (typeof digitizingRubberband !== 'undefined' && digitizingRubberband.model && digitizingRubberband.model.vertexCount > 0) {
              digitizingToolbar.cancel();
            } else {
              stateMachine.state = 'browse';
              displayToast(qsTr("Przeglądanie"));
            }
          } else if (stateMachine.state === 'measure') {
            mainWindow.closeMeasureTool();
          } else {
            mainWindow.close();
          }
          event.accepted = true;
        }
      }
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  Shortcut {
    property int previousVisibilityState: Window.Windowed
    enabled: Qt.platform.os !== "android" && Qt.platform.os !== "ios"
    sequence: "F11"
    onActivated: {
      if (mainWindow.visibility !== Window.FullScreen) {
        previousVisibilityState = mainWindow.visibility;
        mainWindow.visibility = Window.FullScreen;
      } else {
        mainWindow.visibility = Window.Windowed;
        if (previousVisibilityState === Window.Maximized) {
          mainWindow.showMaximized();
        }
      }
    }
  }

  Shortcut {
    enabled: Qt.platform.os !== "android" && Qt.platform.os !== "ios"
    sequence: "F12"
    onActivated: {
      mainWindow.sceneBorderless = !mainWindow.sceneBorderless;
      if (mainWindow.sceneBorderless) {
        displayToast(qsTr("Borderless mode activated, use the top left and botom right corner to move and resize the window"));
      }
    }
  }

  Shortcut {
    enabled: keyHandler.focus
    sequence: "Ctrl+K"
    onActivated: {
      locatorItem.state = "on";
    }
  }

  Shortcut {
    enabled: true
    sequence: "Ctrl+M"
    onActivated: {
      activateMeasurementMode();
    }
  }

  Shortcut {
    enabled: keyHandler.focus || welcomeScreen.focus
    sequence: "Ctrl+O"
    onActivated: {
      welcomeScreen.showLocalDataPicker();
    }
  }

  Shortcut {
    enabled: projectInfo.insertRights
    sequence: "Ctrl++"
    onActivated: {
      mainWindow.toggleDigitizeMode();
    }
  }

  Shortcut {
    enabled: keyHandler.focus && stateMachine.state === "digitize"
    sequence: "Ctrl+Space"
    onActivated: {
      digitizingToolbar.triggerAddVertex();
    }
  }

  //currentRubberband provides the rubberband depending on the current state (digitize or measure)
  property QfRubberband currentRubberband
  property QfLayerObserver layerObserverAlias: layerObserver
  property QgsGpkgFlusher gpkgFlusherAlias: gpkgFlusher

  signal closeMeasureTool
  signal close3DView

  signal changeMode(string mode)
  signal toggleDigitizeMode

  Item {
    id: stateMachine
    objectName: "stateMachine"

    property string lastState

    states: [
      State {
        name: "browse"
        PropertyChanges {
          target: identifyTool
          deactivated: false
        }
      },
      State {
        name: "digitize"
        PropertyChanges {
          target: identifyTool
          deactivated: false
        }
        PropertyChanges {
          target: mainWindow
          currentRubberband: digitizingRubberband
        }
      },
      State {
        name: 'measure'
        PropertyChanges {
          target: identifyTool
          deactivated: true
        }
        PropertyChanges {
          target: mainWindow
          currentRubberband: measuringTool.measuringRubberband
        }
        PropertyChanges {
          target: featureListForm
          state: "Hidden"
        }
      },
      State {
        name: '3d'
      }
    ]
    state: "browse"
  }

  onToggleDigitizeMode: {
    if (stateMachine.state === "digitize") {
      if (digitizingToolbar.rubberbandModel && digitizingToolbar.rubberbandModel.vertexCount > 1) {
        displayToast(qsTr("Finish or dimiss the digitizing feature before toggling to browse mode"));
      } else {
        changeMode("browse");
      }
    } else {
      changeMode("digitize");
    }
  }

  onChangeMode: mode => {
    if (stateMachine.state === mode) {
      return;
    }
    if (stateMachine.state !== 'measure' && stateMachine.state !== '3d') {
      stateMachine.lastState = stateMachine.state;
    }
    stateMachine.state = mode;
    switch (stateMachine.state) {
    case 'browse':
      projectInfo.stateMode = mode;
      platformUtilities.setHandleVolumeKeys(false);
      displayToast(qsTr('You are now in browse mode'));
      break;
    case 'digitize':
      projectInfo.stateMode = mode;
      platformUtilities.setHandleVolumeKeys(qfieldSettings.digitizingVolumeKeys);
      dashBoard.ensureEditableLayerSelected();
      if (dashBoard.activeLayer) {
        displayToast(qsTr('You are now in digitize mode on layer %1').arg(dashBoard.activeLayer.name));
      } else {
        displayToast(qsTr('You are now in digitize mode'));
      }
      break;
    case 'measure':
      platformUtilities.setHandleVolumeKeys(qfieldSettings.digitizingVolumeKeys);
      informationDrawer.elevationProfile.populateLayersFromProject();
      displayToast(qsTr('You are now in measure mode'));
      break;
    case '3d':
      break;
    }
  }

  onCloseMeasureTool: {
    changeMode(stateMachine.lastState);
  }

  onClose3DView: {
    // Sync 2D map to the 3D extent so we land on the same area
    if (mapCanvas3DLoader.item) {
      const ext = mapCanvas3DLoader.item.terrainExtent;
      if (ext && ext.width > 0 && ext.height > 0) {
        mapCanvas.mapSettings.extent = ext;
      }
    }
    changeMode(stateMachine.lastState);
  }

  /**
   * The position source to access GNSS devices
   */
  QfPositioning {
    id: positionSource
    objectName: "positionSource"

    // WorkField 23.08.2026 — dziennik nieba. Jedyne miejsce, w ktorym
    // NieboDziennik dowiaduje sie, skad brac satelity. Reszte (kiedy pisac,
    // gdzie pisac) zalatwia sam, po stronie C++.
    Component.onCompleted: NieboDziennik.podepnij(positionSource)

    serviceMode: trackings.count > 0// && (platformUtilities.capabilities & QfPlatformUtilities.PositioningService)
    deviceId: positioningSettings.positioningDevice
    badAccuracyThreshold: positioningSettings.accuracyBad
    excellentAccuracyThreshold: positioningSettings.accuracyExcellent
    averagedPositionFilterAccuracy: positioningSettings.accuracyIndicator && positioningSettings.accuracyRequirement

    property bool currentness: false
    property bool ntripCurrentness: false

    property bool jumpToPosition: false
    property alias destinationCrs: positionSource.coordinateTransformer.destinationCrs
    property real bearingTrueNorth: 0.0

    coordinateTransformer: CoordinateTransformer {
      destinationCrs: mapCanvas.mapSettings.destinationCrs
      transformContext: qgisProject ? qgisProject.transformContext : QfCoordinateReferenceSystemUtils.emptyTransformContext()
      deltaZ: 0
      skipAltitudeTransformation: positioningSettings.skipAltitudeCorrection
      verticalGrid: positioningSettings.verticalGrid
    }

    elevationCorrectionMode: positioningSettings.elevationCorrectionMode
    antennaHeight: positioningSettings.antennaHeightActivated ? positioningSettings.antennaHeight : 0

    loggingPath: iface.dataRoot() + "logs"
    logging: positioningSettings.logging

    enableNtrip: positioningSettings.enableNtrip
    ntripSettings: QfPositioningUtils.createNtripSettings(positioningSettings.ntripSettings)

    onPositionInformationChanged: {
      if (active) {
        if (jumpToPosition && positionSource.projectedPosition.x) {
          jumpToPosition = false;
          gnssButton.jumpToLocation();
        }
        bearingTrueNorth = QfPositioningUtils.bearingTrueNorth(positionSource.projectedPosition, mapCanvas.mapSettings.destinationCrs);
        if (gnssButton.followActive) {
          if (stateMachine.state === '3d') {
            if (mapCanvas3DLoader.item) {
              const pos3d = mapCanvas3DLoader.item.geoTo3D(positionSource.projectedPosition.x, positionSource.projectedPosition.y);
              if (pos3d !== null) {
                mapCanvas3DLoader.item.lookAtPoint(pos3d, 1000);
              } else {
                // We're now out of the 3D map extent, unfollow
                mapCanvasMap.unfreeze('follow');
                gnssButton.followActive = false;
              }
            }
          } else {
            gnssButton.followLocation(false);
            // Call followOrientation for movement direction mode
            if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndDirection) {
              gnssButton.followOrientation();
            }
          }
        }
      }
    }

    onOrientationChanged: {
      if (active && gnssButton.followActive) {
        // Call followOrientation for compass mode
        if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndCompass) {
          gnssButton.followOrientation();
        }
      }
    }

    onDeviceLastErrorChanged: {
      displayToast(qsTr('Positioning device error: %1').arg(positionSource.deviceLastError), 'error');
    }

    onBackgroundModeChanged: {
      if (trackings.count > 0) {
        if (backgroundMode) {
          trackingModel.suspendUntilReplay();
        } else {
          busyOverlay.text = qsTr("Replaying collected positions, hold on");
          busyOverlay.state = "visible";
          replayTimer.restart();
        }
      }
    }
  }

  Timer {
    id: replayTimer

    interval: 250
    repeat: false
    onTriggered: {
      mapCanvasMap.freeze('trackerreplay');
      let list = positionSource.getBackgroundPositionInformation();
      // Qt bug weirdly returns an empty list on first invokation to source, call twice to insure we've got the actual list
      list = positionSource.getBackgroundPositionInformation();
      trackingModel.replayPositionInformationList(list, positionSource.coordinateTransformer);
      mapCanvasMap.unfreeze('trackerreplay');
      busyOverlay.state = "hidden";
    }
  }

  QfPositioningSettings {
    id: positioningSettings
    objectName: "positioningSettings"

    onPositioningActivatedChanged: {
      if (mainWindow.sceneLoaded) {
        if (positioningActivated) {
          displayToast(qsTr("Activating positioning service"));
          positionSource.active = true;
        } else {
          gnssButton.followActive = false;
          gnssButton.autoRefollow = false;
          positionSource.active = false;
        }
      }
    }

    onPositionFollowModeChanged: {
      // When mode changes while locked, apply orientation immediately
      if (gnssButton.followActive && gnssButton.followOrientationActive) {
        gnssButton.followOrientation();
      }
    }
  }

  // WorkField 15.12.2026 — [WF-STALL] strażnik wątku głównego. Zegar co 100 ms mierzy
  // własne spóźnienie; ponad 300 ms = ekran stał. Linia w logcat, zbiera ją
  // skrypty/perf_watch.sh. W tle zegary stoją, więc po powrocie liczymy od nowa.
  Timer {
    id: stallGuard
    property double last: 0
    // [WF-MARK] 15.12.2026 — ostatnia czynność: przestój podaje, po czym nastąpił
    property string activity: ""
    property double activityAt: 0
    function mark(name) {
      activity = name;
      activityAt = Date.now();
      console.log("WorkField [WF-MARK]: " + name);
    }
    interval: 100
    repeat: true
    running: settings.valueBool("WorkField/diagnostics/stallLog", true)
    onTriggered: {
      const now = Date.now();
      if (Qt.application.state !== Qt.ApplicationActive) {
        last = 0;
        return;
      }
      if (last > 0 && now - last - interval > 300)
        console.log("WorkField [WF-STALL]: " + Math.round(now - last - interval) + " ms" + (activity !== "" ? " after " + activity + " +" + ((last - activityAt) / 1000).toFixed(1) + "s" : ""));
      last = now;
    }
  }
  Connections {
    target: Qt.application
    function onStateChanged() {
      stallGuard.last = 0;
      stallGuard.mark(Qt.application.state === Qt.ApplicationActive ? "app active" : "app background");
    }
  }
  // [WF-MARK] 15.12.2026 — znaczniki czynności widocznych z okna głównego
  Connections {
    target: iface
    function onLoadProjectTriggered(path, name) {
      mainWindow.wfStateCache = null; // [WF-STATE-ONCE]
      mainWindow.wfFormLayerReady = false; // [WF-DEFER-FORM]
      wfFormLayerTimer.stop();
      stallGuard.mark("project load start");
    }
    function onLoadProjectEnded(path, name) {
      stallGuard.mark("project load end");
      wfFormLayerTimer.restart(); // [WF-DEFER-FORM]
    }
  }
  // WorkFieldGIS 20.12.2026 [WF-DEFER-FORM] — formularz dodawania (overlayFeatureFormDrawer) był budowany
  // dla warstwy aktywnej zaraz po otwarciu projektu, choć nikt go jeszcze nie otworzył: ok. 0,85 s wątku
  // głównego w przestoju po otwarciu (profil 19.12, QfAttributeFormModelBase::buildForm). Teraz warstwa
  // trafia do formularza 4 s po otwarciu, a od razu, gdy zaczyna się rysowanie obiektu albo formularz się otwiera.
  property bool wfFormLayerReady: true
  Timer {
    id: wfFormLayerTimer
    interval: 4000
    onTriggered: {
      mainWindow.wfFormLayerReady = true;
      console.log("WorkField [WF-DEFER-FORM]: formularz dodawania dostaje warstwę");
    }
  }
  // WorkFieldGIS 20.12.2026 [WF-DOUBLETAP-EDIT] [WF-LONGPRESS-MOVE] — w trybie rysowania (ołówek przy warstwie)
  // gesty na obiekcie TEJ warstwy: dwukrotne stuknięcie otwiera formularz od razu do edycji, przytrzymanie palca
  // włącza przenoszenie (mapa pod celownik i zatwierdzenie). Pojedyncze stuknięcie, gesty poza obiektem
  // i gesty na innych warstwach działają jak dotąd (przybliżenie, menu mapy). Własne wskazanie
  // (wfGestureIdentify) nie rusza listy obiektów, dopóki gest nie trafi w obiekt warstwy rysowanej.
  QfMultiFeatureListModel {
    id: wfGestureModel
  }
  QfIdentifyTool {
    id: wfGestureIdentify
    mapSettings: mapCanvas.mapSettings
    model: wfGestureModel
    searchRadiusMm: 3
  }
  function wfActiveFeatureAt(point) {
    const layer = dashBoard.activeLayer;
    if (stateMachine.state !== "digitize" || !layer || layer.readOnly)
      return null;
    if (featureListForm.canvasOperationRequested || overlayFeatureFormDrawer.opened || featureListForm.state === "FeatureFormEdit")
      return null;
    wfGestureIdentify.identify(point);
    // role QfMultiFeatureListModel: FeatureIdRole = Qt::UserRole + 1 (257), LayerRole = Qt::UserRole + 6 (262)
    for (let i = 0; i < wfGestureModel.rowCount(); i++) {
      const idx = wfGestureModel.index(i, 0);
      const l = wfGestureModel.data(idx, 262);
      if (l && l.id === layer.id)
        return wfGestureModel.data(idx, 257);
    }
    return null;
  }
  function wfDoubleTapEdit(point) {
    const fid = wfActiveFeatureAt(point);
    if (fid === null || fid === undefined)
      return false;
    const layer = dashBoard.activeLayer;
    if (trackingModel.featureInTracking(layer, fid)) {
      displayToast(qsTr("Stop tracking this feature to edit attributes"));
      return true;
    }
    featureListForm.multiSelection = false;
    featureListForm.model.setFeatures(layer, '@id = ' + fid);
    featureListForm.selection.focusedItem = 0;
    featureListForm.state = "FeatureForm";
    Qt.callLater(() => {
      if (featureListForm.state === "FeatureForm")
        featureListForm.state = "FeatureFormEdit";
    });
    console.log("WorkField [WF-DOUBLETAP-EDIT]: " + layer.name + " fid " + fid);
    return true;
  }
  function wfLongPressMove(point) {
    const fid = wfActiveFeatureAt(point);
    if (fid === null || fid === undefined)
      return false;
    const layer = dashBoard.activeLayer;
    if (trackingModel.featureInTracking(layer, fid)) {
      displayToast(qsTr("Stop tracking this feature to edit geometry"));
      return true;
    }
    featureListForm.model.setFeatures(layer, '@id = ' + fid);
    featureListForm.selection.focusedItem = 0;
    featureListForm.multiSelection = true;
    featureListForm.selection.toggleSelectedItem(0);
    featureListForm.state = "FeatureList";
    moveFeaturesToolbar.initializeMoveFeatures();
    displayToast(qsTr("Przenoszenie: przesuń mapę, aż obiekt będzie pod celownikiem, i zatwierdź"));
    console.log("WorkField [WF-LONGPRESS-MOVE]: " + layer.name + " fid " + fid);
    return true;
  }
  Connections {
    target: overlayFeatureFormDrawer
    function onOpened() {
      stallGuard.mark("form open");
    }
    function onClosed() {
      stallGuard.mark("form closed");
    }
  }
  Connections {
    target: featureListForm
    function onStateChanged() {
      stallGuard.mark("list " + featureListForm.state);
    }
  }

  Timer {
    id: positionTimer

    property bool geocoderLocatorFiltersChecked: false

    interval: 2500
    repeat: true
    running: positionSource.active
    triggeredOnStart: true
    onTriggered: {
      if (positionSource.positionInformation) {
        positionSource.currentness = ((Date.now() - positionSource.positionInformation.utcDateTime.getTime()) / 1000) < 30;
        if (!geocoderLocatorFiltersChecked && positionSource.valid) {
          locatorItem.locatorFiltersModel.setGeocoderLocatorFiltersDefaulByPosition(positionSource.positionInformation);
          geocoderLocatorFiltersChecked = true;
        }
      }
      if (positionSource.ntripState === QfPositioning.NtripState.Connected) {
        positionSource.ntripCurrentness = ((Date.now() - positionSource.ntripLastBytesReceivedUtcDateTime.getTime()) / 1000) < 10;
      }
    }
  }

  Item {
    id: mapCanvas
    objectName: "mapCanvasContainer"
    clip: true

    DragHandler {
      id: freehandHandler
      property bool isDigitizing: false
      property int freehandStartVertexIndex: -1
      enabled: freehandButton.visible && freehandButton.freehandDigitizing && !digitizingToolbar.cogoEnabled && !digitizingToolbar.rubberbandModel.frozen && ((!featureListForm.visible && digitizingToolbar.digitizingAllowed) || digitizingToolbar.geometryRequested)
      // COFNIETE 24.09.2026. Palec tu byl przez kwadrans i przez ten
      // kwadrans mapa nie reagowala na dotyk.
      //
      // `dragThreshold: 0` znaczy, ze KAZDE dotkniecie od razu staje
      // sie przeciagnieciem — na rysiku to bez znaczenia, bo rysik
      // rzadko tylko stuka, ale palec stuka caly czas. Tapniecie nie
      // mialo szans dojsc.
      //
      // Rysowanie palcem wroci z progiem wiekszym od zera.
      acceptedDevices: !qfieldSettings.mouseAsTouchScreen ? PointerDevice.Stylus | PointerDevice.Mouse : PointerDevice.Stylus
      grabPermissions: PointerHandler.CanTakeOverFromHandlersOfSameType | PointerHandler.CanTakeOverFromHandlersOfDifferentType | PointerHandler.ApprovesTakeOverByAnything
      dragThreshold: 0

      onActiveChanged: {
        if (active) {
          freehandStartVertexIndex = digitizingToolbar.rubberbandModel.currentCoordinateIndex + 1;
          geometryEditorsToolbar.canvasFreehandBegin();
        } else {
          digitizingToolbar.rubberbandModel.smoothSegment(freehandStartVertexIndex, digitizingToolbar.rubberbandModel.currentCoordinateIndex, mapCanvas.mapSettings.mapUnitsPerPoint);
          geometryEditorsToolbar.canvasFreehandEnd();
          var screenLocation = centroid.position;
          var screenFraction = settings.value("/QField/Digitizing/FreehandRecenterScreenFraction", 5);
          var threshold = Math.min(mainWindow.width, mainWindow.height) / screenFraction;
          if (screenLocation.x < threshold || screenLocation.x > mainWindow.width - threshold || screenLocation.y < threshold || screenLocation.y > mainWindow.height - threshold) {
            mapCanvas.mapSettings.setCenter(mapCanvas.mapSettings.screenToCoordinate(screenLocation));
          }
        }
      }

      onCentroidChanged: {
        if (active) {
          if (centroid.position !== Qt.point(0, 0)) {
            coordinateLocator.sourceLocation = centroid.position;
            if (!geometryEditorsToolbar.canvasClicked(centroid.position, "stylus")) {
              digitizingToolbar.addVertex();
            }
          }
        }
      }
    }

    DragHandler {
      id: rotateDragHandler
      enabled: rotateFeaturesToolbar.rotateFeaturesRequested == true
      acceptedDevices: !qfieldSettings.mouseAsTouchScreen ? PointerDevice.TouchScreen | PointerDevice.Mouse : PointerDevice.TouchScreen | PointerDevice.Mouse | PointerDevice.Stylus
      grabPermissions: PointerHandler.CanTakeOverFromHandlersOfSameType | PointerHandler.CanTakeOverFromHandlersOfDifferentType | PointerHandler.ApprovesTakeOverByAnything

      property real pressClickX: 0
      property real pressClickY: 0
      property real screenCenterX: 0
      property real screenCenterY: 0

      onActiveChanged: {
        if (active) {
          pressClickX = centroid.position.x;
          pressClickY = centroid.position.y;
          screenCenterX = width / 2;
          screenCenterY = height / 2;
        }
      }

      onTranslationChanged: {
        if (active) {
          let newPositionX = pressClickX + translation.x;
          let newPositionY = pressClickY + translation.y;
          screenCenterX = mapCanvas.mapSettings.coordinateToScreen(featureListForm.extentController.getCentroidFromSelected()).x;
          screenCenterY = mapCanvas.mapSettings.coordinateToScreen(featureListForm.extentController.getCentroidFromSelected()).y;
          let angle = Math.atan2(newPositionY - screenCenterY, newPositionX - screenCenterX) - Math.atan2(pressClickY - screenCenterY, pressClickX - screenCenterX);
          if (angle != 0) {
            moveAndRotateFeaturesHighlight.originX = screenCenterX;
            moveAndRotateFeaturesHighlight.originY = screenCenterY;
            moveAndRotateFeaturesHighlight.rotationDegrees = angle * 180 / Math.PI;
          }
        }
      }
    }

    HoverHandler {
      id: hoverHandler
      enabled: !digitizingToolbar.rubberbandModel || !digitizingToolbar.rubberbandModel.frozen
      acceptedDevices: !qfieldSettings.mouseAsTouchScreen ? PointerDevice.TouchPad | PointerDevice.Stylus | PointerDevice.Mouse : PointerDevice.Stylus

      grabPermissions: PointerHandler.TakeOverForbidden

      property bool hasBeenHovered: false
      property bool skipHover: false

      function isPointOverFloatingComponents(pt) {
        return pointHandler.pointInItem(pt, digitizingToolbarContainer) || pointHandler.pointInItem(pt, zoomToolbar) || pointHandler.pointInItem(pt, mainToolbar) || pointHandler.pointInItem(pt, mainMenuBar) || pointHandler.pointInItem(pt, locationToolbar) || pointHandler.pointInItem(pt, locatorItem) || pointHandler.pointInItem(pt, informationDrawer.cogoOperationSettings) || pointHandler.pointInItem(pt, featureListForm) || overlayFeatureFormDrawer.opened;
      }

      onPointChanged: {
        if (skipHover || !mapCanvasMap.hovered) {
          return;
        }

        // Park the crosshair at the last digitized vertex when hovering the digitizing / geometry-editor toolbars
        if (!freehandHandler.active && (pointHandler.pointInItem(point.position, digitizingToolbar) || pointHandler.pointInItem(point.position, elevationProfileButton))) {
          coordinateLocator.sourceLocation = mapCanvas.mapSettings.coordinateToScreen(digitizingToolbar.rubberbandModel.lastCoordinate);
          return;
        }
        if (!freehandHandler.active && pointHandler.pointInItem(point.position, geometryEditorsToolbar)) {
          coordinateLocator.sourceLocation = mapCanvas.mapSettings.coordinateToScreen(geometryEditorsToolbar.editorRubberbandModel.lastCoordinate);
          return;
        }

        // Over any other floating component, do not move the crosshair at all
        // freeze it wherever it last was on the map.
        if (isPointOverFloatingComponents(point.position)) {
          return;
        }

        if (!freehandHandler.active && point.position !== Qt.point(0, 0)) {
          coordinateLocator.sourceLocation = point.position;
        }
      }

      onActiveChanged: {
        if (!active) {
          coordinateLocator.sourceLocation = undefined;
        }
      }

      onHoveredChanged: {
        if (mapCanvasMap.pinched) {
          return;
        }
        if (skipHover) {
          if (!hovered) {
            mapCanvasMap.hovered = false;
            dummyHoverTimer.restart();
          }
          return;
        }
        mapCanvasMap.hovered = hovered;
        if (hovered) {
          hasBeenHovered = true;
        } else {
          if (currentRubberband && currentRubberband.model.vertexCount > 1) {
            coordinateLocator.sourceLocation = mapCanvas.mapSettings.coordinateToScreen(currentRubberband.model.lastCoordinate);
          } else if (geometryEditorsToolbar.editorRubberbandModel && geometryEditorsToolbar.editorRubberbandModel.vertexCount > 1) {
            coordinateLocator.sourceLocation = mapCanvas.mapSettings.coordinateToScreen(geometryEditorsToolbar.editorRubberbandModel.lastCoordinate);
          } else {
            if (digitizingToolbar.rubberbandModel == undefined || !digitizingToolbar.rubberbandModel.frozen) {
              coordinateLocator.sourceLocation = undefined;
            }
          }
        }
      }
    }

    /* The second hover handler is a workaround what appears to be an issue with
     * Qt whereas synthesized mouse event would trigger the first HoverHandler even though
     * PointerDevice.TouchScreen was explicitly taken out of the accepted devices.
     * The timer is needed as adding additional fingers onto a device re-triggers hovered
     * changes in unpredictable order.
     *
     * Known issue: Switching between finger and stylus input within 500 milliseconds may break
     * the stylus binding to the QfCoordinateLocator.
     */
    Timer {
      id: dummyHoverTimer
      interval: 500
      repeat: false

      onTriggered: {
        hoverHandler.skipHover = false;
      }
    }

    HoverHandler {
      id: dummyHoverHandler
      enabled: !qfieldSettings.mouseAsTouchScreen && hoverHandler.enabled
      acceptedDevices: PointerDevice.TouchScreen
      grabPermissions: PointerHandler.TakeOverForbidden

      onHoveredChanged: {
        if (hovered) {
          dummyHoverTimer.stop();
          hoverHandler.skipHover = true;

          // Unfortunately, Qt fails to set the hovered property to false when stylus leaves proximity
          // of the screen, we've got to compensate for that
          mapCanvasMap.hovered = false;
          if (!qfieldSettings.fingerTapDigitizing) {
            coordinateLocator.sourceLocation = undefined;
          }
        }
      }
    }

    /* Initialize a MapSettings object. This will contain information about
     * the current canvas extent. It is shared between the base map and all
     * map canvas items and is used to transform map coordinates to pixel
     * coordinates.
     * It may change any time and items that hold a reference to this property
     * are responsible to handle this properly.
     */
    property MapSettings mapSettings: mapCanvasMap.mapSettings

    /* Placement and size. Share right anchor with featureForm */
    anchors.top: parent.top
    anchors.topMargin: mainWindow.solidTopBar ? mainWindow.topBarInset : 0 // [WF-TOPBAR-SOLID]
    anchors.left: parent.left
    // WorkField 25.09.2026 — SZUFLADA WSUWA SIĘ NAD MAPĘ.
    //
    // Było: `leftMargin: dashBoard.width * dashBoard.position`, czyli
    // mapa zwężała się o szerokość dokowanego panelu. `position` idzie
    // płynnie od 0 do 1 w trakcie animacji, więc mapa PRZELICZAŁA KADR
    // przy każdej klatce wysuwania — kilkadziesiąt przerysowań pod rząd
    // i cała treść jechała w bok. Na nagraniu z 25.09 widać to jako
    // falowanie ekranu (uwaga Piotra: „efekt jest bardzo niespokojny”).
    //
    // To nie była usterka, tylko skutek uboczny wcześniejszej decyzji
    // („szuflada nie ma zakrywać mapy”), która brzmiała rozsądnie,
    // dopóki nie zobaczyło się jej w ruchu.
    //
    // Cena jest znana i przyjęta: kawałek mapy pod szufladą jest
    // zakryty i trzeba ją zamknąć, żeby tam zajrzeć.
    //
    // Gdyby kiedyś wracać do dokowania — NIE wiązać marginesu
    // z `position`, tylko z `opened`. Mapa przeskoczy, ale RAZ,
    // zamiast przeliczać kadr przez całą animację.
    //
    // Prawa szuflada i formularz obiektu są modalne i nakładały się na
    // mapę od zawsze — nic tam nie zmieniamy.
    anchors.leftMargin: 0
    anchors.right: parent.right
    anchors.bottom: parent.bottom

    Rectangle {
      id: mapCanvasBackground
      anchors.fill: parent
      color: mapCanvas.mapSettings.backgroundColor
    }

    Item {
      id: mapCanvas3DPluginContainer
      objectName: 'mapCanvas3DPluginContainer'
      visible: false
    }

    Loader {
      id: mapCanvas3DLoader
      anchors.fill: parent
      active: stateMachine.state === '3d'
      visible: active ? true : false
      z: 100
      opacity: active ? 1.0 : 0.0

      Behavior on opacity {
        NumberAnimation {
          duration: 300
          easing.type: Easing.Linear
        }
      }

      source: "qrc:/qt/qml/org/qfield/_3d/QfMapCanvas3D.qml"

      onActiveChanged: {
        if (active) {
          mapCanvasMap.freeze('3d');
        } else {
          mapCanvasMap.unfreeze('3d');
        }
      }

      onLoaded: {
        item.objectName = 'mapCanvas3D';
        item.pluginContainer = mapCanvas3DPluginContainer;
        item.mapSettings = mapCanvas.mapSettings;
        item.trackingModel = trackingModel;
        item.eyeDomeLightingMode = settings.valueBool('3d/eyeDomeLightingMode', false);
        item.selectionColor = Qt.binding(() => QfTheme.mainColor);

        // Bind GNSS position updates
        item.gnssActive = Qt.binding(() => positionSource.active && positionSource.positionInformation && positionSource.positionInformation.latitudeValid);
        item.gnssPosition = Qt.binding(() => positionSource.projectedPosition);
        item.gnssSpeed = Qt.binding(() => positionSource.positionInformation && positionSource.positionInformation.speedValid ? positionSource.positionInformation.speed : -1);
        item.gnssDirection = Qt.binding(() => positionSource.positionInformation && positionSource.positionInformation.directionValid ? positionSource.positionInformation.direction : -1);
        item.gnssMarkerColor = Qt.binding(() => locationMarker.color);

        // Connect camera interaction signal to deactivate soft lock
        item.cameraInteractionDetected.connect(function () {
          if (gnssButton.followActive) {
            mapCanvasMap.unfreeze('follow');
            gnssButton.followActive = false;
          }
        });

        item.featureIdentifyRequested.connect(function (screenPoint) {
          if (!featureListForm.canvasOperationRequested && !overlayFeatureFormDrawer.opened && featureListForm.state !== "FeatureFormEdit") {
            identifyTool.isMenuRequest = false;
            identifyTool.identify(screenPoint);
          }
        });
        item.selectionModel = featureListForm.selection;
      }

      onStatusChanged: {
        if (status === Loader.Error) {
          mainWindow.close3DView();
          displayToast(qsTr("Failed to load 3D view"));
        }
      }
    }

    Rectangle {
      id: loadingOverlay
      anchors.fill: parent
      color: "#80000000"
      visible: stateMachine.state === '3d' && mapCanvas3DLoader.item && mapCanvas3DLoader.item.isLoading && mapCanvas3DLoader.item.isFirstLoad
      z: 1000

      Column {
        anchors.centerIn: parent
        spacing: 20

        BusyIndicator {
          anchors.horizontalCenter: parent.horizontalCenter
          running: stateMachine.state === '3d' && mapCanvas3DLoader.item && mapCanvas3DLoader.item.isLoading && mapCanvas3DLoader.item.isFirstLoad
          width: 64
          height: 64
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: qsTr("Loading terrain...")
          color: "white"
          font.pixelSize: 16
          font.bold: true
        }
      }
    }

    QfGridRenderer {
      mapSettings: mapCanvas.mapSettings
      enabled: !gridDecoration.enabled
      indeterminate: true
      prepareLines: true
      autoColor: true
      annotationFont: QfTheme.tinyFont
    }

    /* The map canvas */
    QfMapCanvas {
      id: mapCanvasMap
      objectName: "mapCanvas"

      property bool isEnabled: !mapCanvas3DLoader.active && !dashBoard.opened && !aboutDialog.visible && !welcomeScreen.visible && !qfieldSettings.visible && !qfieldLocalDataPickerScreen.visible && !qfieldCloudScreen.visible && !qfieldCloudPopup.visible && !codeReader.visible && !sketcher.visible && !overlayFeatureFormDrawer.opened && !rotateFeaturesToolbar.rotateFeaturesRequested

      interactive: isEnabled && !screenLocker.enabled && !snapToCommonAngleMenu.visible
      isMapRotationEnabled: qfieldSettings.enableMapRotation
      mouseAsTouchScreen: qfieldSettings.mouseAsTouchScreen
      incrementalRendering: true
      quality: qfieldSettings.quality
      smooth: gnssButton.followActive && !mapCanvasMap.jumping
      previewJobsEnabled: qfieldSettings.previewJobsEnabled
      forceDeferredLayersRepaint: trackings.count > 0
      // COFNIETE 24.09.2026 — i to byla grozniejsza z dwoch zmian.
      //
      // `QfMapCanvas` gasi tym swoje uchwyty przesuwania. Odkad
      // wystarczal sam przycisk, przesuwanie wylaczalo sie od razu
      // po wlaczeniu trybu — a `freehandHandler` ma wlasny, ostrzejszy
      // warunek (`freehandButton.visible`) i wcale nie musial sie
      // uaktywnic. Mapa nie przesuwala sie i nie rysowala.
      //
      // Najgorsze: ustawienie `/QField/Digitizing/FreehandActive`
      // przezywa restart, wiec stan sam sie nie naprawial.
      //
      // Zasada na przyszlosc: nie rozbrajac mapy Z WYPRZEDZENIEM.
      // Mapa ma oddawac dotyk dopiero temu, kto go NAPRAWDE wzial.
      freehandDigitizing: freehandButton.freehandDigitizing && freehandHandler.active

      property bool allowMargins: !gnssButton.followActive || !gnssButton.followOrientationActive
      rightMargin: allowMargins ? !featureListForm.isFullscreen && !featureListForm.canvasOperationRequested && featureListForm.x > 0 ? featureListForm.width : 0 : 0
      bottomMargin: allowMargins ? Math.max(informationDrawer.height > mainWindow.sceneBottomMargin ? informationDrawer.height : 0, !featureListForm.isFullscreen && !featureListForm.canvasOperationRequested && featureListForm.y > 0 ? featureListForm.height : 0) : 0

      anchors.fill: parent

      onClicked: (point, type) => {
        // Check if any registered handlers want to handle this click
        if (pointHandler.clicked(point, type)) {
          return;
        }
        if (type === "stylus" && (overlayFeatureFormDrawer.opened || (featureListForm.visible && pointHandler.pointInItem(point, featureListForm)))) {
          return;
        }
        if (!digitizingToolbar.geometryRequested && featureListForm.state == "FeatureFormEdit") {
          return;
        }
        if (locatorItem.state === "on") {
          locatorItem.state = "off";
          return;
        }

        if (type === "stylus") {
          if (pointHandler.pointInItem(point, digitizingToolbar) || pointHandler.pointInItem(point, zoomToolbar) || pointHandler.pointInItem(point, mainToolbar) || pointHandler.pointInItem(point, mainMenuBar) || pointHandler.pointInItem(point, geometryEditorsToolbar) || pointHandler.pointInItem(point, locationToolbar) || pointHandler.pointInItem(point, digitizingToolbarContainer) || pointHandler.pointInItem(point, locatorItem)) {
            return;
          }

          // Check if geometry editor is taking over
          const positionLocked = positionSource.active && coordinateLocator.positionLocked;
          if (geometryEditorsToolbar.stateVisible) {
            if (!positionLocked) {
              geometryEditorsToolbar.canvasClicked(point, type);
            }
            return;
          }
          // Check if a feature movement can be confirmed
          if (moveFeaturesToolbar.moveFeaturesRequested) {
            moveFeaturesToolbar.confirm();
            return;
          }
          if ((stateMachine.state === "digitize" && digitizingFeature.currentLayer && digitizingToolbar.digitizingAllowed) || stateMachine.state === "measure") {
            if (digitizingToolbar.cogoEnabled) {
              return;
            }
            if (!positionLocked && (!featureListForm.visible || digitizingToolbar.geometryRequested)) {
              if (Number(currentRubberband.model.geometryType) === Qgis.GeometryType.Point || Number(currentRubberband.model.geometryType) === Qgis.GeometryType.Null) {
                digitizingToolbar.confirm();
              } else {
                digitizingToolbar.addVertex();
              }
            }
          } else {
            if (!featureListForm.canvasOperationRequested && !overlayFeatureFormDrawer.opened && featureListForm.state !== "FeatureFormEdit") {
              identifyTool.isMenuRequest = false;
              identifyTool.identify(point);
            }
          }
        }
      }

      onConfirmedClicked: point => {
        // Check if any registered handlers want to handle this tap
        if (pointHandler.clicked(point, "touch")) {
          return;
        }
        // Check if geometry editor is taking over
        const positionLocked = positionSource.active && coordinateLocator.positionLocked;
        if (geometryEditorsToolbar.stateVisible) {
          if (!positionLocked) {
            geometryEditorsToolbar.canvasClicked(point, '');
          }
          return;
        }
        if (qfieldSettings.fingerTapDigitizing && ((stateMachine.state === "digitize" && digitizingFeature.currentLayer && digitizingToolbar.digitizingAllowed) || stateMachine.state === "measure")) {
          if (!positionLocked && (!featureListForm.visible || digitizingToolbar.geometryRequested)) {
            coordinateLocator.sourceLocation = point;
          }
        } else if (!featureListForm.canvasOperationRequested && !overlayFeatureFormDrawer.opened && featureListForm.state !== "FeatureFormEdit") {
          identifyTool.isMenuRequest = false;
          identifyTool.identify(point);
        }
      }

      onLongPressed: (point, type) => {
        // Check if any registered handlers want to handle this press and hold
        if (pointHandler.pressAndHold(point, type)) {
          return;
        }
        if (type === "stylus") {
          if (overlayFeatureFormDrawer.opened || (featureListForm.visible && pointHandler.pointInItem(point, featureListForm))) {
            return;
          }

          // Check if geometry editor is taking over
          if (geometryEditorsToolbar.canvasLongPressed(point, type)) {
            return;
          }
          if (stateMachine.state === "digitize" && digitizingFeature.currentLayer && digitizingToolbar.digitizingAllowed) {
            if (digitizingToolbar.cogoEnabled) {
              return;
            }
            // the sourceLocation test checks if a (stylus) hover is active
            if ((Number(currentRubberband.model.geometryType) === Qgis.GeometryType.Line && currentRubberband.model.vertexCount >= 2) || (Number(currentRubberband.model.geometryType) === Qgis.GeometryType.Polygon && currentRubberband.model.vertexCount >= 2)) {
              digitizingToolbar.addVertex();

              // When it's released, it will normally cause a release event to close the attribute form.
              // We get around this by temporarily switching the closePolicy.
              overlayFeatureFormDrawer.closePolicy = Popup.CloseOnEscape;
              digitizingToolbar.confirm();
              return;
            }
          }

          // do not use else, as if it was catch it has return before
          identifyTool.isMenuRequest = false;
          identifyTool.identify(point);
        } else {
          // Check if geometry editor is taking over
          if (geometryEditorsToolbar.canvasLongPressed(point)) {
            return;
          }
          if (mainWindow.wfLongPressMove(point)) // [WF-LONGPRESS-MOVE]
            return;
          canvasMenu.point = mapCanvas.mapSettings.screenToCoordinate(point);
          canvasMenu.popup(point.x, point.y);
          identifyTool.isMenuRequest = true;
          identifyTool.identify(point);
        }
      }

      onRightClicked: (point, type) => {
        canvasMenu.point = mapCanvas.mapSettings.screenToCoordinate(point);
        canvasMenu.popup(point.x, point.y);
        identifyTool.isMenuRequest = true;
        identifyTool.identify(point);
      }

      onLongPressReleased: type => {
        if (type === "stylus") {
          // The user has released the long press. We can re-enable the default close behavior for the feature form.
          // The next press will be intentional to close the form.
          overlayFeatureFormDrawer.closePolicy = Popup.CloseOnEscape | Popup.CloseOnPressOutside;
        }
      }

      onDoubleClicked: (point, type) => {
        // Check if any registered handlers want to handle this double click
        if (pointHandler.doubleClicked(point, type)) {
          return;
        }
        if (type === "touch") {
          if (qfieldSettings.fingerTapDigitizing && !digitizingToolbar.cogoEnabled && ((stateMachine.state === "digitize" && digitizingFeature.currentLayer && digitizingToolbar.digitizingAllowed) || stateMachine.state === "measure")) {
            const positionLocked = positionSource.active && coordinateLocator.positionLocked;
            if (!positionLocked && (!featureListForm.visible || digitizingToolbar.geometryRequested)) {
              coordinateLocator.sourceLocation = point;
              if (Number(currentRubberband.model.geometryType) === Qgis.GeometryType.Point || Number(currentRubberband.model.geometryType) === Qgis.GeometryType.Null) {
                digitizingToolbar.confirm();
              } else {
                digitizingToolbar.addVertex();
              }
              return;
            }
          }
          if (mainWindow.wfDoubleTapEdit(point)) // [WF-DOUBLETAP-EDIT]
            return;
          mapCanvasWrapper.zoomByFactor(Qt.point(point.x, point.y), 0.8);
        }
      }

      onInteractiveChanged: {
        platformUtilities.setHandleVolumeKeys(qfieldSettings.digitizingVolumeKeys && interactive);
      }

      QfGridRenderer {
        id: gridDecoration
        mapSettings: mapCanvas.mapSettings
        annotationFont: QfTheme.tinyFont
      }

      QfMapCanvasPointHandler {
        id: pointHandler
        objectName: "pointHandler"
        coordinateSpace: mainWindow.contentItem
      }
    }

    /**************************************************
   * Overlays, including:
   * - Coordinate Locator
   * - Location Marker
   * - Identify Highlight
   * - Digitizing QfRubberband
   **************************************************/

    // Model for pie menu and context menu feature identification
    QfMultiFeatureListModel {
      id: menuFeatureListModel
    }

    /** The identify tool **/
    QfIdentifyTool {
      id: identifyTool

      property bool isMenuRequest: false
      property bool isPieMenuRequest: false

      mapSettings: mapCanvas.mapSettings
      model: isPieMenuRequest || isMenuRequest ? menuFeatureListModel : featureListForm.model
      searchRadiusMm: 3

      onIdentifyFinished: {
        if (isPieMenuRequest) {
          actionsPieMenu.identifiedCount = menuFeatureListModel.count;
          isPieMenuRequest = false;
        } else if (isMenuRequest) {
          canvasMenuFeatureListInstantiator.active = true;
        } else {
          if (qfieldSettings.autoOpenFormSingleIdentify && !featureListForm.multiSelection && featureListForm.model.count === 1) {
            featureListForm.state = "FeatureForm";
            featureListForm.selection.focusedItem = 0;
          }
          if (qfieldSettings.autoZoomToIdentifiedFeature && featureListForm.model.count > 0) {
            featureListForm.extentController.zoomToAllFeatures();
          }
        }
      }
    }

    /** A rubberband for measuring **/
    QfMeasuringTool {
      id: measuringTool
      visible: stateMachine.state === 'measure'
      anchors.fill: parent

      measuringRubberband.model.currentCoordinate: coordinateLocator.currentCoordinate
      measuringRubberband.mapSettings: mapCanvas.mapSettings
    }

    /** Tracking sessions **/
    Repeater {
      id: trackings
      model: trackingModel

      onCountChanged: {
        if (count > 0) {
          // Start positioning if not yet active
          if (!positionSource.active) {
            positioningSettings.positioningActivated = true;
          }
        }
      }

      QfTrackingSession {
        positionSource: positionSource
        filterAccuracy: positioningSettings.accuracyIndicator && positioningSettings.accuracyRequirement
        project: qgisProject
        mapSettings: mapCanvas.mapSettings
        cloudUserInformation: appScopesGenerator.cloudUserInformation

        onFeatureCreated: layer => projectInfo.saveTracker(layer)
      }
    }

    /** COGO operation visual guides **/
    QfCogoOperationPreview {
      id: cogoOperationPreview
      visible: digitizingToolbar.cogoEnabled
      visualGuides: digitizingToolbar.cogoExecutor.visualGuides
    }

    /* WorkField 23.09.2026 — PODGLAD KSZTALTU.
     *
     * Druga gumka, bursztynowa, rysowana OBOK zwyklej.
     *
     * Zwykla zostaje lamana rozpieta na wskazanych punktach — jest teraz
     * linia pomocnicza i widac na niej wierzcholki. Ta pokazuje, co z tych
     * punktow wyjdzie.
     *
     * Liczy sie z punktem ZYWYM, tym chodzacym za celownikiem, wiec
     * prostokat rozciaga sie W TRAKCIE celowania, a nie dopiero po
     * tapnieciu. Do niedawna bylo odwrotnie i czlowiek widzial ksztalt
     * po fakcie — czyli wtedy, gdy nie mial juz jak go poprawic.
     */
    QfRubberband {
      id: podgladKsztaltu

      mapSettings: mapCanvas.mapSettings
      showVertices: false

      // PROPOZYCJA JEST JASKRAWA, robocza stonowana. Blekit, a nie
      // zielen: zielen ginie w koronach drzew, a wlasnie nad drzewami
      // ta wtyczka pracuje najczesciej. Ciemna otoczka, zeby bylo
      // widac takze na jasnej ortofotomapie.
      //
      // Grubsza od roboczej — to, co zaraz sie zapisze, ma dominowac.
      color: "#00E5FF"
      outlineColor: "#0D3B44"
      lineWidth: 5

      model: QfRubberbandModel {
        // Zamrozona: ta gumka nie chodzi za celownikiem sama z siebie —
        // dostaje gotowa geometrie z silnika.
        frozen: true
        crs: mapCanvas.mapSettings.destinationCrs
        // Zawsze LINIA, takze dla warstw poligonowych: rysujemy obrys
        // tego, co powstanie, a obrys jest domknietym pierscieniem.
        geometryType: Qgis.GeometryType.Line
      }

      visible: stateMachine.state === "digitize" && mainToolbar.trybKsztaltu !== ""
    }

    /** A rubberband for ditizing **/
    QfRubberband {
      id: digitizingRubberband

      // LINIA ROBOCZA JEST STONOWANA. Domyslna ceglasta czerwien
      // QFielda krzyczala tak samo glosno jak podglad ksztaltu
      // i nie bylo wiadomo, ktora jest ktora.
      //
      // Jasny szary z CIEMNA OTOCZKA, a nie sam szary: na zdjeciu
      // lotniczym pola uprawnego szary bez otoczki po prostu znika.
      color: "#E0E0E0"
      outlineColor: "#B3000000"
      lineWidth: 3

      mapSettings: mapCanvas.mapSettings
      // Przy uzbrojonym ksztalcie lamana jest LINIA POMOCNICZA, wiec
      // musi byc widac punkty, na ktorych jest rozpieta.
      showVertices: digitizingToolbar.cogoEnabled || mainToolbar.trybKsztaltu !== ""

      model: QfRubberbandModel {
        frozen: false
        currentCoordinate: digitizingToolbar.cogoEnabled ? QfGeometryUtils.emptyPoint() : coordinateLocator.currentCoordinate
        measureValue: {
          let pi;
          if (digitizingToolbar.cogoEnabled) {
            pi = digitizingToolbar.cogoOperationSettings.positionInformation;
          } else if (coordinateLocator.positionLocked) {
            pi = coordinateLocator.positionInformation;
          } else {
            return Number.NaN;
          }
          switch (positioningSettings.digitizingMeasureType) {
          case QfTracker.Timestamp:
            return pi.utcDateTime.getTime();
          case QfTracker.GroundSpeed:
            return pi.speed;
          case QfTracker.Bearing:
            return pi.direction;
          case QfTracker.HorizontalAccuracy:
            return pi.hacc;
          case QfTracker.VerticalAccuracy:
            return pi.vacc;
          case QfTracker.PDOP:
            return pi.pdop;
          case QfTracker.HDOP:
            return pi.hdop;
          case QfTracker.VDOP:
            return pi.vdop;
          }
          return Number.NaN;
        }
        vectorLayer: digitizingToolbar.geometryRequested ? digitizingToolbar.geometryRequestedLayer : dashBoard.activeLayer
        crs: mapCanvas.mapSettings.destinationCrs
      }

      visible: stateMachine.state === "digitize"
    }

    QfGeometryRenderer {
      id: geometryEditorRenderer
    }

    /** A rubberband for the different geometry editors **/
    QfRubberband {
      id: geometryEditorsRubberband
      color: '#96000000'

      mapSettings: mapCanvas.mapSettings

      model: QfRubberbandModel {
        frozen: false
        currentCoordinate: coordinateLocator.currentCoordinate
        crs: mapCanvas.mapSettings.destinationCrs
        geometryType: Qgis.GeometryType.Line
      }
    }

    QfBookmarkHighlight {
      id: bookmarkHighlight
      mapSettings: mapCanvas.mapSettings
    }

    QfNavigation {
      id: navigation
      objectName: "navigation"

      mapSettings: mapCanvas.mapSettings
      location: positionSource.active ? positionSource.projectedPosition : QfGeometryUtils.emptyPoint()

      proximityAlarm: positioningSettings.preciseViewProximityAlarm && informationDrawer.positioningPreciseView.visible && informationDrawer.positioningPreciseView.hasAcceptableAccuracy && !informationDrawer.positioningPreciseView.hasAlarmSnoozed
      proximityAlarmThreshold: positioningSettings.preciseViewPrecision
    }

    QfNavigationHighlight {
      id: navigationHighlight
      navigation: navigation
    }

    QfLinePolygon {
      id: elevationProfileHighlight

      visible: informationDrawer.elevationProfile.visible
      mapSettings: mapCanvas.mapSettings
      geometry: QfGeometryWrapper {
        crs: informationDrawer.elevationProfile.crs
        qgsGeometry: informationDrawer.elevationProfile.profileCurve
      }
      color: "#FFFFFF"
      lineWidth: 4
    }

    /** A coordinate locator for digitizing **/
    QfCoordinateLocator {
      id: coordinateLocator
      objectName: "coordinateLocator"
      anchors.fill: parent
      anchors.bottomMargin: mapCanvasMap.allowMargins ? informationDrawer.height > mainWindow.sceneBottomMargin ? informationDrawer.height : 0 : 0
      visible: (stateMachine.state === "digitize" || stateMachine.state === 'measure')
      highlightColor: digitizingToolbar.isDigitizing ? currentRubberband.color : "#CFD8DC"
      mapSettings: mapCanvas.mapSettings
      currentLayer: dashBoard.activeLayer
      positionInformation: positionSource.positionInformation
      positionLocked: !digitizingToolbar.cogoEnabled && positionSource.active && positioningSettings.positioningCoordinateLock
      rubberbandModel: geometryEditorsToolbar.stateVisible ? geometryEditorsToolbar.editorRubberbandModel : digitizingToolbar.rubberbandModel
      averagedPosition: positionSource.averagedPosition
      averagedPositionCount: positionSource.averagedPositionCount
      overrideLocation: positionLocked ? positionSource.projectedPosition : undefined
      // [WF-GNSS-SNAP] Settings → Teren → Dociąganie pomiaru GNSS/RTK
      snapGnssPosition: qfieldSettings.snapGnssPosition
      snapGnssAsk: qfieldSettings.snapGnssAsk

      snapToCommonAngles: qfieldSettings.snapToCommonAngleIsEnabled && (dashBoard.activeLayer && (dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Polygon || dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Line))
      snappingIsRelative: qfieldSettings.snapToCommonAngleIsRelative
      snappingAngleDegrees: qfieldSettings.snapToCommonAngleDegrees
      snappingTolerance: qfieldSettings.snapToCommonAngleTolerance
    }

    /* Location marker reflecting the current GNSS position */
    QfLocationMarker {
      id: locationMarker
      visible: positionSource.active && positionSource.positionInformation && positionSource.positionInformation.latitudeValid

      mapSettings: mapCanvas.mapSettings

      location: positionSource.projectedPosition
      accuracy: positionSource.projectedHorizontalAccuracy
      direction: positionSource.positionInformation && positionSource.positionInformation.directionValid ? positionSource.positionInformation.direction : -1
      speed: positionSource.positionInformation && positionSource.positionInformation.speedValid ? positionSource.positionInformation.speed : -1
      orientation: !isNaN(positionSource.orientation) ? positionSource.orientation + positionSource.bearingTrueNorth < 0 ? 360 + positionSource.orientation + positionSource.bearingTrueNorth : positionSource.orientation + positionSource.bearingTrueNorth : -1

      Component.onCompleted: {
        pointHandler.registerHandler("LocationMarker", (point, type, interactionType) => {
          if (!locationMarker.visible || !locationMarker.isOnMapCanvas || (interactionType !== "clicked" && interactionType !== "pressedAndHold")) {
            return false;
          }
          // [WF-PIE-OFF] round menu on the marker: off by default (tester 23.10)
          if (!settings.valueBool('WorkField/menuKoloweZnacznika', false)) {
            return false;
          }
          const dx = point.x - locationMarker.screenLocation.x;
          const dy = point.y - locationMarker.screenLocation.y;
          const distance = Math.sqrt(dx * dx + dy * dy);
          const markerHit = distance <= 25;
          if (markerHit) {
            if (type === "stylus" && interactionType === "clicked") {
              mainWindow.displayToast(qsTr("Long press on your location marker to show actions"));
            } else if ((type !== "stylus" && interactionType === "clicked") || (type === "stylus" && interactionType === "pressedAndHold")) {
              openPieMenu(point);
              return true;
            }
          }
          return false;
        }, QfMapCanvasPointHandler.Priority.High);
        if (settings.valueBool('WorkField/menuKoloweZnacznika', false) && !settings.valueBool("/QField/pieMenuOpenedOnce", false)) { // [WF-PIE-OFF]
          bubbleText = qsTr("Tap on your location marker\nto show actions");
          bubbleVisible = Qt.binding(() => locationMarker.isOnMapCanvas && locationMarker.visible && !mapCanvasTour.visible);
          bubbleAction = () => {
            openPieMenu(locationMarker.screenLocation);
          };
        }
      }

      function openPieMenu(point) {
        if (actionsPieMenu.tooCloseToLeft) {
          actionsPieMenu.x = actionsPieMenu.minimumDistanceToScreenEdge;
        } else if (actionsPieMenu.tooCloseToRight) {
          actionsPieMenu.x = mainWindow.width - actionsPieMenu.width - actionsPieMenu.minimumDistanceToScreenEdge;
        } else {
          actionsPieMenu.x = locationMarker.screenLocation.x - actionsPieMenu.menuHalfSize;
        }
        if (actionsPieMenu.tooCloseToTop) {
          actionsPieMenu.y = actionsPieMenu.minimumDistanceToScreenEdge;
        } else if (actionsPieMenu.tooCloseToBottom) {
          actionsPieMenu.y = mainWindow.height - actionsPieMenu.height - informationDrawer.height - actionsPieMenu.minimumDistanceToScreenEdge;
        } else {
          actionsPieMenu.y = locationMarker.screenLocation.y - actionsPieMenu.menuHalfSize;
        }
        actionsPieMenu.open();
        identifyTool.isPieMenuRequest = true;
        identifyTool.identify(locationMarker.screenLocation);
      }
    }

    QfToolButtonPie {
      id: actionsPieMenu

      readonly property int minimumDistanceToScreenEdge: 80
      readonly property real menuHalfSize: actionsPieMenu.width / 2

      readonly property bool tooCloseToLeft: locationMarker.screenLocation.x - menuHalfSize - minimumDistanceToScreenEdge < 0
      readonly property bool tooCloseToRight: locationMarker.screenLocation.x + menuHalfSize + minimumDistanceToScreenEdge > mainWindow.width
      readonly property bool tooCloseToTop: locationMarker.screenLocation.y - menuHalfSize - minimumDistanceToScreenEdge < 0
      readonly property bool tooCloseToBottom: locationMarker.screenLocation.y + menuHalfSize + minimumDistanceToScreenEdge + informationDrawer.height > mainWindow.height
      readonly property bool nearToEdge: tooCloseToLeft || tooCloseToRight || tooCloseToTop || tooCloseToBottom

      readonly property bool locationMarkerOutSidePieMenu: {
        if (!visible)
          return true;
        const dx = actionsPieMenu.x + (actionsPieMenu.width / 2) - locationMarker.screenLocation.x;
        const dy = actionsPieMenu.y + (actionsPieMenu.height / 2) - locationMarker.screenLocation.y;
        const distance = Math.sqrt(dx * dx + dy * dy);
        return distance > 20;
      }

      readonly property int segmentAngle: 360 / actionsPieMenu.numberOfButtons
      property int identifiedCount: 0

      onClosed: {
        menuFeatureListModel.clear(false);
        identifiedCount = 0;
      }

      width: Math.min(150, mapCanvasMap.width / 3)
      height: width

      targetPoint: locationMarker.screenLocation
      showConnectionLine: visible && (nearToEdge || locationMarkerOutSidePieMenu)

      centralActionVisible: identifiedCount > 0
      centralActionComponent: Component {
        QfToolButton {
          id: identifyFeaturesButton
          width: actionsPieMenu.bandWidth - 8
          height: width
          padding: 2
          round: true
          iconSource: QfTheme.getThemeVectorIcon("ic_geometry_mixed_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundColor

          QfBadge {
            width: identifyFeaturesButton.width / 2.5
            topMargin: identifyFeaturesButton.width / 20
            rightMargin: identifyFeaturesButton.width / 20
            color: QfTheme.toolButtonColor
            border.width: 1
            border.color: QfTheme.toolButtonColor
            badgeText.text: actionsPieMenu.identifiedCount > 9 ? "+" : actionsPieMenu.identifiedCount
            badgeText.color: QfTheme.toolButtonBackgroundColor
            z: 2
          }

          onClicked: {
            identifyTool.isMenuRequest = false;
            identifyTool.isPieMenuRequest = false;
            identifyTool.identify(locationMarker.screenLocation);
            actionsPieMenu.close();
          }
        }
      }

      QfToolButton {
        id: gnssCursorLockButton
        width: actionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        round: true
        checkable: true
        checked: positioningSettings.positioningCoordinateLock
        state: checked ? "On" : "Off"
        visible: actionsPieMenu.openingAngle >= actionsPieMenu.segmentAngle
        iconSource: QfTheme.getThemeVectorIcon("ic_location_cursor_lock_white_24dp")
        opacity: enabled ? 1 : 0.4

        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: gnssCursorLockButton
              iconColor: QfTheme.light
              bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: gnssCursorLockButton
              iconColor: QfTheme.positionColor
              bgcolor: QfTheme.toolButtonBackgroundColor
            }
          }
        ]

        onClicked: {
          if (positioningSettings.positioningCoordinateLock) {
            positioningSettings.positioningCoordinateLock = false;
            // deactivate any active averaged position collection
            positionSource.averagedPosition = false;
            displayToast(qsTr("Coordinate cursor unlocked"));
          } else {
            if (stateMachine.state === "browse") {
              mainWindow.changeMode("digitize");
            }
            if (freehandButton.freehandDigitizing) {
              // deactivate freehand digitizing when cursor locked is on
              freehandButton.clicked();
            }
            positioningSettings.positioningCoordinateLock = true;
            displayToast(qsTr("Coordinate cursor locked to location"));
          }
          actionsPieMenu.close();
        }
      }

      QfToolButton {
        id: gnssCanvasLockButton
        width: actionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        round: true
        checkable: true
        checked: gnssButton.autoRefollow
        state: checked ? "On" : "Off"
        visible: actionsPieMenu.openingAngle >= actionsPieMenu.segmentAngle * 2
        iconSource: QfTheme.getThemeVectorIcon("ic_location_canvas_lock_white_24dp")

        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: gnssCanvasLockButton
              iconColor: QfTheme.light
              bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: gnssCanvasLockButton
              iconColor: QfTheme.positionColor
              bgcolor: QfTheme.toolButtonBackgroundColor
            }
          }
        ]

        onClicked: {
          if (gnssButton.autoRefollow) {
            mapCanvasMap.unfreeze('follow');
            gnssButton.autoRefollow = false;
            gnssButton.followActive = false;
            displayToast(qsTr("Map canvas unlocked"));
          } else {
            mapCanvasMap.freeze('follow');
            gnssButton.autoRefollow = true;
            gnssButton.followActive = true;
            gnssButton.followLocation(true);
            if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndCompass) {
              displayToast(qsTr("Map canvas locked to location and compass orientation"));
            } else if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndDirection) {
              displayToast(qsTr("Map canvas locked to location and movement direction"));
            } else {
              displayToast(qsTr("Map canvas locked to location"));
            }
            // Apply orientation immediately if enabled
            if (gnssButton.followOrientationActive) {
              gnssButton.followOrientation();
            }
          }
          actionsPieMenu.close();
        }
      }

      QfToolButton {
        id: addBookmarkAtCurrentLocationButton
        width: actionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        iconSource: QfTheme.getThemeVectorIcon("ic_add_bookmark_black_24dp")
        round: true
        checkable: false
        checked: false
        enabled: true
        iconColor: QfTheme.light
        bgcolor: QfTheme.toolButtonBackgroundColor
        visible: actionsPieMenu.openingAngle >= actionsPieMenu.segmentAngle * 3
        onClicked: {
          var name = qsTr('My location') + ' (' + new Date().toLocaleString() + ')';
          var group = 'blue';
          var id = bookmarkModel.addBookmarkAtPoint(positionSource.projectedPosition, name, group);
          if (id !== '') {
            bookmarkProperties.bookmarkId = id;
            bookmarkProperties.bookmarkName = name;
            bookmarkProperties.bookmarkGroup = group;
            bookmarkProperties.open();
          }
          actionsPieMenu.close();
        }
      }

      QfToolButton {
        id: copyCurrentLocationButton
        width: actionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        iconSource: QfTheme.getThemeVectorIcon("ic_copy_black_24dp")
        round: true
        checkable: false
        checked: false
        enabled: true
        iconColor: QfTheme.light
        bgcolor: QfTheme.toolButtonBackgroundColor
        visible: actionsPieMenu.openingAngle >= actionsPieMenu.segmentAngle * 4
        onClicked: {
          if (!positionSource.positionInformation) {
            return;
          }

          const point = QfGeometryUtils.reprojectPoint(positionSource.sourcePosition, QfCoordinateReferenceSystemUtils.wgs84Crs(), projectInfo.coordinateDisplayCrs);
          let coordinates = QfStringUtils.pointInformation(point, projectInfo.coordinateDisplayCrs);

          let appendAccuracy = projectInfo.coordinateDisplayCrs.authid !== "EPSG:4326";
          if (projectInfo.coordinateDisplayCrs.authid === "EPSG:4326") {
            if (!positionSource.positionInformation.haccValid || positionSource.positionInformation.hacc > 10) {
              appendAccuracy = true;
            }
          }
          if (appendAccuracy) {
            coordinates += ' (' + qsTr('Accuracy') + ' ' + (positionSource.positionInformation.haccValid ? positionSource.positionInformation.hacc.toLocaleString(Qt.locale(), 'f', 3) + " " + qsTr("meters") : qsTr("N/A")) + ')';
          }

          platformUtilities.copyTextToClipboard(coordinates);
          displayToast(qsTr('Current location copied to clipboard'));
          actionsPieMenu.close();
        }
      }

      QfToolButton {
        id: showGnssInformation
        width: actionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        iconSource: QfTheme.getThemeVectorIcon("ic_info_white_24dp")
        round: true
        checkable: true
        checked: positioningSettings.showPositionInformation
        enabled: true
        iconColor: QfTheme.light
        bgcolor: QfTheme.toolButtonBackgroundColor
        state: checked ? "On" : "Off"
        visible: actionsPieMenu.openingAngle >= actionsPieMenu.segmentAngle * 5

        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: showGnssInformation
              iconColor: QfTheme.light
              bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: showGnssInformation
              iconColor: QfTheme.positionColor
              bgcolor: QfTheme.toolButtonBackgroundColor
            }
          }
        ]

        onClicked: {
          positioningSettings.showPositionInformation = checked;
          actionsPieMenu.close();
        }
      }

      QfToolButton {
        id: trackingButton
        width: actionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        iconSource: QfTheme.getThemeVectorIcon("directions_walk_24dp")
        round: true
        checkable: false
        checked: false
        enabled: true
        iconColor: QfTheme.light
        bgcolor: QfTheme.toolButtonBackgroundColor
        state: trackings.count ? "On" : "Off"
        visible: actionsPieMenu.openingAngle >= actionsPieMenu.segmentAngle * 6

        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: trackingButton
              iconColor: QfTheme.light
              bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: trackingButton
              iconColor: QfTheme.positionColor
              bgcolor: QfTheme.toolButtonBackgroundColor
            }
          }
        ]

        onClicked: {
          if (trackings.count > 0) {
            displayToast(qsTr('Tracking active on %n layer(s)', '', trackings.count), 'info', qsTr('Stop all'), function () {
              displayToast(qsTr('Tracking on %n layer(s) stopped', '', trackings.count));
              trackingModel.stopTrackers();
            });
          } else {
            trackerSettings.prepareSettings();
            if (trackerSettings.availableLayersCount > 0) {
              trackerSettings.open();
            } else {
              displayToast(qsTr('No compatible layers available to launch tracking'), 'info', qsTr('Learn more'), function () {
                Qt.openUrlExternally('https://docs.qfield.org/how-to/navigation-and-positioning/tracking/');
              });
            }
          }
          actionsPieMenu.close();
        }
      }

      Component.onCompleted: {
        onOpened.connect(() => {
          settings.setValue("/QField/pieMenuOpenedOnce", true);
          locationMarker.bubbleVisible = false;
        });
      }
    }

    QfToolButtonPie {
      id: destinationActionsPieMenu

      readonly property int minimumDistanceToScreenEdge: 80
      readonly property real menuHalfSize: destinationActionsPieMenu.width / 2

      readonly property bool tooCloseToLeft: targetPoint && targetPoint.x - menuHalfSize - minimumDistanceToScreenEdge < 0
      readonly property bool tooCloseToRight: targetPoint && targetPoint.x + menuHalfSize + minimumDistanceToScreenEdge > mainWindow.width
      readonly property bool tooCloseToTop: targetPoint && targetPoint.y - menuHalfSize - minimumDistanceToScreenEdge < 0
      readonly property bool tooCloseToBottom: targetPoint && targetPoint.y + menuHalfSize + minimumDistanceToScreenEdge + informationDrawer.height > mainWindow.height
      readonly property bool nearToEdge: tooCloseToLeft || tooCloseToRight || tooCloseToTop || tooCloseToBottom

      readonly property bool destinationOutsidePieMenu: {
        if (!visible || !targetPoint)
          return true;
        const dx = destinationActionsPieMenu.x + (destinationActionsPieMenu.width / 2) - targetPoint.x;
        const dy = destinationActionsPieMenu.y + (destinationActionsPieMenu.height / 2) - targetPoint.y;
        const distance = Math.sqrt(dx * dx + dy * dy);
        return distance > 20;
      }

      readonly property int segmentAngle: 360 / destinationActionsPieMenu.numberOfButtons

      width: Math.min(150, mapCanvasMap.width / 3)
      height: width

      showConnectionLine: visible && (nearToEdge || destinationOutsidePieMenu)
      linkColor: QfTheme.navigationColor

      function openPieMenu(screenLocation) {
        targetPoint = screenLocation;
        if (tooCloseToLeft) {
          destinationActionsPieMenu.x = minimumDistanceToScreenEdge;
        } else if (tooCloseToRight) {
          destinationActionsPieMenu.x = mainWindow.width - destinationActionsPieMenu.width - minimumDistanceToScreenEdge;
        } else {
          destinationActionsPieMenu.x = screenLocation.x - menuHalfSize;
        }
        if (tooCloseToTop) {
          destinationActionsPieMenu.y = minimumDistanceToScreenEdge;
        } else if (tooCloseToBottom) {
          destinationActionsPieMenu.y = mainWindow.height - destinationActionsPieMenu.height - informationDrawer.height - minimumDistanceToScreenEdge;
        } else {
          destinationActionsPieMenu.y = screenLocation.y - menuHalfSize;
        }
        destinationActionsPieMenu.open();
      }

      Component.onCompleted: {
        pointHandler.registerHandler("DestinationMarker", (point, type, interactionType) => {
          if (!navigation.isActive || (interactionType !== "clicked" && interactionType !== "pressedAndHold")) {
            return false;
          }
          const destinationScreenLocation = mapCanvas.mapSettings.coordinateToScreen(navigation.destination);
          const dx = point.x - destinationScreenLocation.x;
          const dy = point.y - destinationScreenLocation.y;
          const distance = Math.sqrt(dx * dx + dy * dy);
          const markerHit = distance <= 25;
          if (markerHit) {
            if (type === "stylus" && interactionType === "clicked") {
              mainWindow.displayToast(qsTr("Long press on the destination marker to show actions"));
            } else if ((type !== "stylus" && interactionType === "clicked") || (type === "stylus" && interactionType === "pressedAndHold")) {
              openPieMenu(destinationScreenLocation);
              return true;
            }
          }
          return false;
        }, QfMapCanvasPointHandler.Priority.High);
      }

      QfToolButton {
        id: clearDestinationButton
        width: destinationActionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        round: true
        iconSource: QfTheme.getThemeVectorIcon("ic_delete_forever_white_24dp")
        iconColor: QfTheme.light
        bgcolor: QfTheme.toolButtonBackgroundColor
        visible: destinationActionsPieMenu.openingAngle >= destinationActionsPieMenu.segmentAngle

        onClicked: {
          navigation.clear();
          destinationActionsPieMenu.close();
        }
      }

      QfToolButton {
        id: alwaysShowPreciseViewButton
        width: destinationActionsPieMenu.bandWidth - 8
        height: width
        padding: 2
        round: true
        checkable: true
        checked: positioningSettings.alwaysShowPreciseView
        state: checked ? "On" : "Off"
        visible: destinationActionsPieMenu.openingAngle >= destinationActionsPieMenu.segmentAngle * 2
        iconSource: QfTheme.getThemeVectorIcon("ic_radar_grey_24dp")

        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: alwaysShowPreciseViewButton
              iconColor: QfTheme.light
              bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: alwaysShowPreciseViewButton
              iconColor: QfTheme.navigationColor
              bgcolor: QfTheme.toolButtonBackgroundColor
            }
          }
        ]

        onClicked: {
          positioningSettings.alwaysShowPreciseView = !positioningSettings.alwaysShowPreciseView;
          destinationActionsPieMenu.close();
        }
      }
    }

    /* QfRubberband for vertices  */
    Item {
      // highlighting geometry (point, line, surface)
      QfRubberband {
        id: editingRubberband
        vertexModel: geometryEditingVertexModel
        mapSettings: mapCanvas.mapSettings
      }

      // highlighting vertices
      QfVertexRubberband {
        id: vertexRubberband
        model: geometryEditingVertexModel
        mapSettings: mapCanvas.mapSettings
        vertexColor: QfTheme.vertexColorSemiOpaque
        vertexBorderColor: QfTheme.vertexColor
        selectedVertexColor: QfTheme.vertexSelectedColorSemiOpaque
        selectedVertexBorderColor: QfTheme.vertexSelectedColor
        newVertexColor: QfTheme.vertexNewColorSemiOpaque
        newVertexBorderColor: QfTheme.vertexNewColor
      }
    }

    /* Highlight the currently selected item on the feature list */
    QfFeatureListSelectionHighlight {
      id: featureListHighlight
      visible: !moveFeaturesToolbar.moveFeaturesRequested && !rotateFeaturesToolbar.rotateFeaturesRequested

      selectionModel: featureListForm.selection
      mapSettings: mapCanvas.mapSettings

      color: "yellow"
      focusedColor: "#ff7777"
      selectedColor: QfTheme.mainColor
      width: 5
    }

    /* Highlight the currently selected item being moved or rotate */
    QfFeatureListSelectionHighlight {
      id: moveAndRotateFeaturesHighlight
      visible: moveFeaturesToolbar.moveFeaturesRequested || rotateFeaturesToolbar.rotateFeaturesRequested
      showSelectedOnly: true

      selectionModel: featureListForm.selection
      mapSettings: mapCanvas.mapSettings

      // take rotation into account
      property double rotationRadians: -mapSettings.rotation * Math.PI / 180
      property bool hasTranslation: moveFeaturesToolbar.moveFeaturesRequested && moveFeaturesToolbar.startPoint !== undefined
      translateX: hasTranslation ? mapToScreenTranslateX.screenDistance * Math.cos(rotationRadians) - mapToScreenTranslateY.screenDistance * Math.sin(rotationRadians) : 0
      translateY: hasTranslation ? mapToScreenTranslateY.screenDistance * Math.cos(rotationRadians) + mapToScreenTranslateX.screenDistance * Math.sin(rotationRadians) : 0
      rotationDegrees: 0

      color: "yellow"
      focusedColor: "#ff7777"
      selectedColor: QfTheme.mainColor
      width: 5
    }

    /* Highlight features identified by locator or relation editor widgets */
    QfGeometryHighlighter {
      id: geometryHighlighter
      objectName: "geometryHighlighter"
    }

    // [WF-VIEW-CONE] 24.10.2026: the view cone of the photo just taken
    QfGeometryRenderer {
      id: viewConeRenderer
      mapSettings: mapCanvas.mapSettings
      visible: viewConeDialog.visible
      color: "#ff9800"
      lineWidth: 3
    }

    // [WF-VIEW-CONE] "Popraw kierunek": a drag from where the camera stood
    // sets the direction; the map does not pan meanwhile
    MouseArea {
      id: viewConeAim
      anchors.fill: parent
      enabled: viewConeDialog.visible && viewConeDialog.correcting
      visible: enabled
      z: 1001

      function aim(mouse) {
        if (!viewConeDialog.standPoint)
          return;
        const stand = mapCanvas.mapSettings.coordinateToScreen(viewConeDialog.standPoint);
        const dx = mouse.x - stand.x;
        const dy = mouse.y - stand.y;
        if (dx * dx + dy * dy < 400)
          return;
        // screen angle clockwise from up; a map rotated clockwise by R
        // shows north R degrees to the right
        const screenAngle = Math.atan2(dx, -dy) * 180 / Math.PI;
        viewConeDialog.aimAt(screenAngle - mapCanvas.mapSettings.rotation);
      }

      onPressed: mouse => aim(mouse)
      onPositionChanged: mouse => aim(mouse)
    }

    // [WF-SPLIT-HEIR] 24.10.2026: numbers of the parts on the map while the
    // split dialog is open — the part is chosen by its number there
    Repeater {
      model: splitHeirDialog.visible ? splitHeirDialog.parts : []

      delegate: Item {
        id: partNumber
        required property var modelData
        required property int index
        readonly property bool chosen: modelData.fid === splitHeirDialog.heirFid
        x: partNumberPosition.screenPoint.x - width / 2
        y: partNumberPosition.screenPoint.y - height / 2
        width: 34
        height: 34
        z: 1000

        QfMapToScreen {
          id: partNumberPosition
          mapSettings: mapCanvas.mapSettings
          mapPoint: partNumber.modelData.labelPoint
        }

        Rectangle {
          anchors.fill: parent
          radius: width / 2
          color: partNumber.chosen ? "#43a047" : "#37474f"
          border.color: "white"
          border.width: 2
        }

        Text {
          anchors.centerIn: parent
          text: String(partNumber.index + 1)
          color: "white"
          font.pixelSize: 18
          font.bold: true
        }
      }
    }

    QfMapToScreen {
      id: mapToScreenTranslateX
      mapSettings: mapCanvas.mapSettings
      mapDistance: {
        if (moveFeaturesToolbar.moveFeaturesRequested && moveFeaturesToolbar.startPoint !== undefined && mapCanvas.mapSettings.center) {
          if (stateMachine.state === "digitize") {
            return coordinateLocator.currentCoordinate.x - moveFeaturesToolbar.startPoint.x;
          } else {
            return mapCanvas.mapSettings.getCenter(true).x - moveFeaturesToolbar.startPoint.x;
          }
        }
        return 0;
      }
    }
    QfMapToScreen {
      id: mapToScreenTranslateY
      mapSettings: mapCanvas.mapSettings
      mapDistance: {
        if (moveFeaturesToolbar.moveFeaturesRequested && moveFeaturesToolbar.startPoint !== undefined && mapCanvas.mapSettings.center) {
          if (stateMachine.state === "digitize") {
            return coordinateLocator.currentCoordinate.y - moveFeaturesToolbar.startPoint.y;
          } else {
            return mapCanvas.mapSettings.getCenter(true).y - moveFeaturesToolbar.startPoint.y;
          }
        }
        return 0;
      }
    }

    QfProcessingAlgorithmPreview {
      id: processingAlgorithmPreview
      algorithm: featureListForm.algorithm
      mapSettings: mapCanvas.mapSettings
    }
  }

  QfGeofencer {
    id: geofencer

    position: positionSource.projectedPosition
    positionCrs: mapCanvas.mapSettings.destinationCrs

    readonly property int longVibration: 1000
    readonly property int shortVibration: 500

    onIsWithinChanged: {
      if (behavior == QfGeofencer.AlertWhenInsideGeofencedArea && geofencer.isWithin) {
        platformUtilities.vibrate(longVibration);
        displayToast(qsTr("Position has trespassed into ‘%1’").arg(isWithinAreaName), 'error');
      } else if (behavior == QfGeofencer.AlertWhenOutsideGeofencedArea && !geofencer.isWithin) {
        platformUtilities.vibrate(longVibration);
        displayToast(qsTr("Position outside areas after leaving ‘%1’").arg(lastWithinAreaName), 'error');
      } else if (behavior == QfGeofencer.InformWhenEnteringLeavingGeofencedArea) {
        if (isWithin) {
          platformUtilities.vibrate(shortVibration);
          displayToast(qsTr("Position entered into ‘%1’").arg(isWithinAreaName));
        } else if (lastWithinAreaName != '') {
          platformUtilities.vibrate(shortVibration);
          displayToast(qsTr("Position left from ‘%1’").arg(lastWithinAreaName));
        }
      }
    }
  }

  MultiEffect {
    id: geofencerFeedback
    anchors.fill: geofencerFeedbackSource
    source: geofencerFeedbackSource
    visible: true
    blurEnabled: true
    blurMax: 64
    blur: 2.0
    opacity: 0

    SequentialAnimation {
      id: geofencerFeedbackAnimation
      running: geofencer.isAlerting
      loops: Animation.Infinite

      onRunningChanged: {
        if (!running) {
          geofencerFeedback.opacity = 0;
        }
      }

      OpacityAnimator {
        target: geofencerFeedback
        from: 0
        to: 0.75
        duration: 1000
      }
      OpacityAnimator {
        target: geofencerFeedback
        from: 0.75
        to: 0
        duration: 1000
      }
    }
  }

  Rectangle {
    id: geofencerFeedbackSource
    width: Math.min(250, mainWindow.width / 2)
    height: width
    radius: width / 2
    visible: false

    x: parent.width - width / 2
    y: locationToolbar.y + gnssButton.y + (gnssButton.height / 2) - height / 2

    color: QfTheme.errorColor
  }

  QfInformationDrawer {
    id: informationDrawer

    navigation: navigation
    positionSource: positionSource
    positioningSettings: positioningSettings

    cogoOperationSettings.mapSettings: mapCanvas.mapSettings
  }

  /**************************************************
   * Map Canvas Overlays
   * - Decorations
   * - Scale Bar
   * - UI elements such as QfToolButtons
   **************************************************/
  Item {
    id: mapCanvasOverlays
    anchors.fill: mapCanvas
    anchors.bottomMargin: informationDrawer.height

    QfExpressionEvaluator {
      id: decorationExpressionEvaluator
      mode: QfExpressionEvaluator.ExpressionTemplateMode
      mapSettings: mapCanvas.mapSettings
      project: qgisProject
      appExpressionContextScopesGenerator: appScopesGenerator
    }

    Connections {
      target: mapCanvasMap
      enabled: titleDecoration.isExpressionTemplate || copyrightDecoration.isExpressionTemplate

      function onIsRenderingChanged() {
        if (mapCanvasMap.isRendering) {
          if (titleDecoration.isExpressionTemplate) {
            decorationExpressionEvaluator.expressionText = titleDecoration.decorationText;
            titleDecoration.text = decorationExpressionEvaluator.evaluate();
          }
          if (copyrightDecoration.isExpressionTemplate) {
            decorationExpressionEvaluator.expressionText = copyrightDecoration.decorationText;
            copyrightDecoration.text = decorationExpressionEvaluator.evaluate();
          }
        }
      }
    }

    Connections {
      target: positionSource
      enabled: titleDecoration.isExpressionPositioning || copyrightDecoration.isExpressionPositioning

      function onPositionInformationChanged() {
        if (titleDecoration.isExpressionPositioning) {
          decorationExpressionEvaluator.expressionText = titleDecoration.decorationText;
          titleDecoration.text = decorationExpressionEvaluator.evaluate();
        }
        if (copyrightDecoration.isExpressionPositioning) {
          decorationExpressionEvaluator.expressionText = copyrightDecoration.decorationText;
          copyrightDecoration.text = decorationExpressionEvaluator.evaluate();
        }
      }
    }

    Rectangle {
      id: titleDecorationBackground

      visible: titleDecoration.text != ''
      anchors.top: parent.top
      anchors.topMargin: (mainWindow.solidTopBar ? 0 : mainWindow.sceneTopMargin) + 4 // [WF-TOPBAR-SOLID]
      anchors.left: parent.left
      anchors.leftMargin: 56 + mainWindow.sceneLeftMargin
      anchors.right: parent.right
      anchors.rightMargin: 56 + mainWindow.sceneRightMargin

      height: 48
      radius: 8

      color: '#55000000'

      Text {
        id: titleDecoration

        property string decorationText: ''
        property bool isExpressionTemplate: decorationText.match('\[%.*%\]')
        property bool isExpressionPositioning: isExpressionTemplate && decorationText.match('\[%.*(@gnss_|@position_).*%\]')

        width: parent.width - 4
        height: parent.height
        topPadding: 2
        leftPadding: 2
        rightPadding: 2
        bottomPadding: 2

        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        elide: Text.ElideRight

        font: QfTheme.strongFont
        fontSizeMode: Text.Fit

        text: ''
      }
    }

    Rectangle {
      id: copyrightDecorationBackground

      visible: copyrightDecoration.text != ''
      anchors.left: parent.left
      anchors.leftMargin: 56 + mainWindow.sceneLeftMargin
      anchors.right: parent.right
      anchors.rightMargin: 56 + mainWindow.sceneRightMargin
      anchors.bottom: parent.bottom
      anchors.bottomMargin: parent.height > 400 || stateMachine.state !== "browse" ? 56 : 6

      height: visible ? Math.min(copyrightDecoration.height, 48) : 0
      radius: 4
      clip: true

      color: '#55000000'

      Text {
        id: copyrightDecoration

        property string decorationText: ''
        property bool isExpressionTemplate: decorationText.match('\[%.*%\]')
        property bool isExpressionPositioning: isExpressionTemplate && decorationText.match('\[%.*(@gnss_|@position_).*%\]')

        anchors.bottom: parent.bottom

        width: parent.width - 4
        leftPadding: 2
        rightPadding: 2

        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignBottom
        wrapMode: Text.WordWrap
        elide: Text.ElideRight

        font: QfTheme.tinyFont

        text: ''
      }
    }

    QfParameterizedImage {
      id: imageDecoration

      visible: source != ''
      anchors.left: parent.left
      anchors.leftMargin: 56 + mainWindow.sceneLeftMargin
      anchors.right: parent.right
      anchors.rightMargin: 56 + mainWindow.sceneRightMargin
      anchors.bottom: copyrightDecorationBackground.top
      anchors.bottomMargin: 4

      width: parent.width - anchors.leftMargin * 2
      height: 48

      source: ""
    }

    Text {
      id: coordinateLocatorInformationOverlay

      property bool coordinatesIsXY: QfCoordinateReferenceSystemUtils.defaultCoordinateOrderForCrsIsXY(projectInfo.coordinateDisplayCrs)
      property bool coordinatesIsGeographic: projectInfo.coordinateDisplayCrs.isGeographic

      QfDistanceArea {
        id: digitizingGeometryMeasure

        property VectorLayer currentLayer: dashBoard.activeLayer

        rubberbandModel: currentRubberband ? currentRubberband.model : null
        project: qgisProject
        crs: qgisProject ? qgisProject.crs : QfCoordinateReferenceSystemUtils.invalidCrs()
      }

      // The position is dynamically calculated to follow the coordinate locator
      x: {
        var newX = coordinateLocator.displayPosition.x + 20;
        if (newX + width > mapCanvas.x + mapCanvas.width)
          newX -= width + 40;
        return newX;
      }
      y: {
        var newY = coordinateLocator.displayPosition.y + 14;
        if (newY + height > mapCanvas.y + mapCanvas.height)
          newY -= height - 28;
        return newY;
      }

      textFormat: Text.PlainText
      text: {
        if ((qfieldSettings.numericalDigitizingInformation && stateMachine.state === "digitize") || stateMachine.state === 'measure') {
          var point = QfGeometryUtils.reprojectPoint(coordinateLocator.currentCoordinate, coordinateLocator.mapSettings.destinationCrs, projectInfo.coordinateDisplayCrs);
          var coordinates;
          if (coordinatesIsXY) {
            coordinates = '%1: %2\n%3: %4\n'.arg(coordinatesIsGeographic ? qsTr('Lon') : 'X').arg(point.x.toLocaleString(Qt.locale(), 'f', coordinatesIsGeographic ? 5 : 2)).arg(coordinatesIsGeographic ? qsTr('Lat') : 'Y').arg(point.y.toLocaleString(Qt.locale(), 'f', coordinatesIsGeographic ? 5 : 2));
          } else {
            coordinates = '%1: %2\n%3: %4\n'.arg(coordinatesIsGeographic ? qsTr('Lat') : 'Y').arg(point.y.toLocaleString(Qt.locale(), 'f', coordinatesIsGeographic ? 5 : 2)).arg(coordinatesIsGeographic ? qsTr('Lon') : 'X').arg(point.x.toLocaleString(Qt.locale(), 'f', coordinatesIsGeographic ? 5 : 2));
          }
          return '%1%2%3%4%5%6'.arg(stateMachine.state === 'digitize' || !digitizingToolbar.isDigitizing ? coordinates : '').arg(digitizingGeometryMeasure.lengthValid && digitizingGeometryMeasure.segmentLength != 0.0 ? '%1: %2\n'.arg(digitizingGeometryMeasure.segmentLength != digitizingGeometryMeasure.length ? qsTr('Segment') : qsTr('Length')).arg(UnitTypes.formatDistance(digitizingGeometryMeasure.convertLengthMeansurement(digitizingGeometryMeasure.segmentLength, projectInfo.distanceUnits), 3, projectInfo.distanceUnits)) : '').arg(digitizingGeometryMeasure.lengthValid && digitizingGeometryMeasure.segmentLength != 0.0 ? '%1: %2\n'.arg(qsTr('Azimuth')).arg(UnitTypes.formatAngle(digitizingGeometryMeasure.azimuth < 0 ? digitizingGeometryMeasure.azimuth + 360 : digitizingGeometryMeasure.azimuth, 2, Qgis.AngleUnit.Degrees)) : '').arg(currentRubberband && currentRubberband.model && currentRubberband.model.geometryType === Qgis.GeometryType.Polygon ? digitizingGeometryMeasure.perimeterValid ? '%1: %2\n'.arg(qsTr('Perimeter')).arg(UnitTypes.formatDistance(digitizingGeometryMeasure.convertLengthMeansurement(digitizingGeometryMeasure.perimeter, projectInfo.distanceUnits), 3, projectInfo.distanceUnits)) : '' : digitizingGeometryMeasure.lengthValid && digitizingGeometryMeasure.segmentLength != digitizingGeometryMeasure.length ? '%1: %2\n'.arg(qsTr('Length')).arg(UnitTypes.formatDistance(digitizingGeometryMeasure.convertLengthMeansurement(digitizingGeometryMeasure.length, projectInfo.distanceUnits), 3, projectInfo.distanceUnits)) : '').arg(digitizingGeometryMeasure.areaValid ? '%1: %2\n'.arg(qsTr('Area')).arg(UnitTypes.formatArea(digitizingGeometryMeasure.convertAreaMeansurement(digitizingGeometryMeasure.area, projectInfo.areaUnits), 3, projectInfo.areaUnits)) : '').arg(stateMachine.state === 'measure' && digitizingToolbar.isDigitizing ? coordinates : '');
        } else {
          return '';
        }
      }

      font: QfTheme.strongTipFont
      style: Text.Outline
      styleColor: QfTheme.light
    }

    QfToolButton {
      id: compassArrow
      rotation: mapCanvas.mapSettings.rotation
      visible: rotation !== 0 && stateMachine.state !== '3d'
      anchors.left: parent.left
      anchors.bottom: parent.bottom
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4
      anchors.bottomMargin: 54
      round: true
      bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

      Shape {
        width: compassArrow.width
        height: compassArrow.height

        ShapePath {
          strokeWidth: 3
          strokeColor: "transparent"
          strokeStyle: ShapePath.SolidLine
          fillColor: QfTheme.mainColor
          joinStyle: ShapePath.MiterJoin
          startX: compassArrow.width / 2
          startY: 8
          PathLine {
            x: compassArrow.width / 2 + 6
            y: compassArrow.height / 2
          }
          PathLine {
            x: compassArrow.width / 2
            y: compassArrow.height / 2 - 2
          }
          PathLine {
            x: compassArrow.width / 2 - 6
            y: compassArrow.height / 2
          }
          PathLine {
            x: compassArrow.width / 2
            y: 8
          }
        }

        ShapePath {
          strokeWidth: 3
          strokeColor: "transparent"
          strokeStyle: ShapePath.SolidLine
          fillColor: QfTheme.toolButtonColor
          joinStyle: ShapePath.MiterJoin
          startX: compassArrow.width / 2
          startY: compassArrow.height - 8
          PathLine {
            x: compassArrow.width / 2 + 6
            y: compassArrow.height / 2
          }
          PathLine {
            x: compassArrow.width / 2
            y: compassArrow.height / 2 + 2
          }
          PathLine {
            x: compassArrow.width / 2 - 6
            y: compassArrow.height / 2
          }
          PathLine {
            x: compassArrow.width / 2
            y: compassArrow.height - 8
          }
        }
      }

      onClicked: {
        if (gnssButton.followActive) {
          mapCanvasMap.unfreeze('follow');
          gnssButton.followActive = false;
          if (gnssButton.autoRefollow) {
            showAutoLockToast();
          }
        } else if (gnssButton.autoRefollow) {
          showAutoLockToast();
        }

        mapCanvas.mapSettings.rotation = 0;
      }
    }

    QfScaleBar {
      visible: qfieldSettings.showScaleBar && stateMachine.state !== '3d'
      mapSettings: mapCanvas.mapSettings
      anchors.left: parent.left
      anchors.bottom: parent.bottom
      // WorkField 23.08.2026 — ten sam odstep co reszta lewej kolumny.
      // Podzialka stala 4 px dalej niz kazda ikona nad nia; przy jednej
      // pionowej linii widac to od razu.
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4
      anchors.bottomMargin: 10
    }

    /**
     * WorkField 23.08.2026 — LEWA KOLUMNA NARZEDZI WYROWNANA DO DOLU.
     *
     * Pytanie Piotra brzmialo "do dolu??? do srodka???". Do dolu, i to nie
     * z gustu: telefon trzyma sie jedna reka, a kciuk siega dolu ekranu,
     * nie gory. Srodek lewej krawedzi to miejsce, w ktore sie PATRZY
     * i w ktore sie TAPIE przy rysowaniu — ikona tam stojaca zabiera mape.
     *
     * Gora zostaje nawigacja (hamburger, wyszukiwarka, ustawienia geometrii),
     * bo wyszukiwarka rozwija sie w prawo z gornej belki i nie ma jak stac
     * gdzie indziej. Dol to narzedzia: wtyczki, zebatka, GNSS, podzialka.
     * Podzial przebiega wzdluz ZNACZENIA, a nie wzdluz przypadku.
     *
     * Zebatka i wtyczki w JEDNEJ kolumnie, a nie kotwiczone jedna do drugiej,
     * bo Column pomija dzieci niewidoczne. Zebatki nie ma na komputerze
     * (`visible` ograniczone do Androida i iOS) — przy kotwicach zostawilaby
     * po sobie dziure wysokosci przycisku. To ta sama pulapka, ktora dzis rano
     * posadzila zebatke na ikonie ustawien geometrii.
     */
    Column {
      id: lewaKolumnaNarzedzi

      anchors.left: parent.left
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4
      anchors.bottom: locationToolbar.top
      anchors.bottomMargin: 8
      spacing: 6

      // Przewijacz wokol paska wtyczek. Sam `pluginsToolbar` zostaje
      // `Column` o tej samej nazwie i roli — wtyczki zglaszaja sie do
      // niego przez `iface.addItemToPluginsToolbar()` i nie wiedza,
      // ze cokolwiek sie zmienilo.
      Flickable {
        id: przewijaczWtyczek

        width: pluginsToolbar.implicitWidth
        // Sufit z OKNA, nie z rodzica: `lewaKolumnaNarzedzi` mierzy sie
        // wysokoscia dzieci, wiec pytanie jej o wysokosc zapetla sie.
        height: Math.min(pluginsToolbar.implicitHeight,
                         mainWindow.height * 0.45)
        contentHeight: pluginsToolbar.implicitHeight
        clip: true
        // Bez odbicia na koncu: na krawedzi ekranu latwo pomylic
        // przewijanie z tapnieciem.
        boundsBehavior: Flickable.StopAtBounds
        // Przy kilku wtyczkach nie ma czego przewijac — niech gest
        // przechodzi do mapy pod spodem.
        interactive: contentHeight > height

        Column {
          id: pluginsToolbar
          objectName: "pluginsToolbar"
          spacing: 6
        }
      }

      // WorkField 22.08: prawa szuflada (dane) jako okragla zebatka.
    }

    // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — Piotr 08:33: lupa jako
    // najwyższy przycisk lewej strony („wyszukiwanie z lewej jest bardziej
    // potrzebne”). Spod górnej belki znika, więc nic jej już nie zasłania.
    // Otwarte pole wyszukiwania nadal rozwija się u góry ekranu.
    // [WF-SIDE-BUTTONS-2] zrzut 09:11: w kolumnie stała pod +/− ([WF-ZOOM-SIDE]
    // stawia je nad kolumną). Teraz stoi nad tym, co jest najwyżej po lewej.
    QfToolButton {
      id: sideSearchButton
      objectName: "sideSearchButton"
      round: true
      x: mainWindow.sceneLeftMargin + 4
      y: (zoomToolbar.visible && zoomToolbar.onLeft ? zoomToolbar.y : lewaKolumnaNarzedzi.y) - height - 8
      width: QfTheme.toolButtonSize
      height: QfTheme.toolButtonSize
      iconSource: QfTheme.getThemeVectorIcon("ic_baseline_search_white")
      iconColor: QfTheme.mainOverlayColor
      bgcolor: QfTheme.mainColor
      visible: qfieldSettings.showSearchButton && !screenLocker.enabled && stateMachine.state !== 'measure' && locatorItem.state === "off"
      onClicked: locatorItem.state = "on"
      onPressAndHold: {
        locatorSettings.open();
        locatorSettings.focus = true;
      }
    }

    // [WF-SIDE-BUTTONS] WorkFieldGIS 10.12.2026 — miejsce na żółty dymek
    // ostrzeżeń: najwyższy przycisk prawej strony, na wysokości lupy z lewej.
    // Dymek (QfKontrolaProjektu) siada tu sam; widoczny tylko z przełącznikiem
    // „Dymek ostrzeżeń projektu” (domyślnie wyłączony). Pasek szybkiego zapisu
    // omija to miejsce ([WF-QC-FIT] przegląda dzieci mapCanvasOverlays).
    Item {
      id: projectCheckBadgeSlot
      objectName: "projectCheckBadgeSlot"
      anchors.right: parent.right
      anchors.rightMargin: mainWindow.sceneRightMargin + 4
      y: sideSearchButton.y // [WF-SIDE-BUTTONS-2] na wysokości lupy
      width: QfTheme.toolButtonSize
      height: QfTheme.toolButtonSize
      visible: kontrolaProjektu.badgeShown
    }

    // [WF-ZOOM-SIDE] 23.10.2026 (Piotr 21:20): "ikony powiększenia trzeba
    // koniecznie przenieść, żeby nie kolidowały z Quick Capture". The zoom
    // buttons stood in the middle of the right edge — exactly where the Quick
    // Capture bar stands. When the bar is on the right, zoom goes to the left
    // tools column (above plugins and the cog, within reach of the thumb);
    // when the bar is on the left, or there is no bar, zoom stays on the right.
    Column {
      id: zoomToolbar
      readonly property bool onLeft: quickCaptureBar.visible && quickCaptureBar.qcKrawedz !== "lewa"
      // x/y instead of anchors: an anchor switched to `undefined` by a binding
      // is not released (checked in the sandbox — the column stayed on the left).
      // On the left the 36 px buttons stand centred under the 48 px buttons.
      x: onLeft ? mainWindow.sceneLeftMargin + 10 : parent.width - width - mainWindow.sceneRightMargin - 10
      y: onLeft ? lewaKolumnaNarzedzi.y - height - 8 : parent.height - height - (parent.height - height / 2) / 2
      spacing: 8
      visible: qfieldSettings.showZoomControls && (!screenLocker.enabled && (locationToolbar.height + digitizingToolbarContainer.height) / (digitizingToolbarContainer.y) < 0.41)

      QfToolButton {
        id: zoomInButton
        round: true
        anchors.right: parent.right

        bgcolor: QfTheme.toolButtonBackgroundColor
        iconSource: QfTheme.getThemeVectorIcon("ic_add_white_24dp")
        iconColor: QfTheme.toolButtonColor

        width: 36
        height: 36

        onClicked: {
          if (stateMachine.state === '3d') {
            if (mapCanvas3DLoader.item) {
              mapCanvas3DLoader.item.zoomIn();
            }
          } else {
            if (gnssButton.followActive) {
              gnssButton.followActiveSkipExtentChanged = true;
            }
            mapCanvasMap.zoomIn(Qt.point(mapCanvas.x + (mapCanvas.width - mapCanvasMap.rightMargin) / 2, mapCanvas.y + (mapCanvas.height - mapCanvasMap.bottomMargin) / 2));
            if (gnssButton.followActive) {
              // Trigger a map redraw
              gnssButton.followLocation(true);
            }
          }
        }
      }
      QfToolButton {
        id: zoomOutButton
        round: true
        anchors.right: parent.right

        bgcolor: QfTheme.toolButtonBackgroundColor
        iconSource: QfTheme.getThemeVectorIcon("ic_remove_white_24dp")
        iconColor: QfTheme.toolButtonColor

        width: 36
        height: 36

        onClicked: {
          if (stateMachine.state === '3d') {
            if (mapCanvas3DLoader.item) {
              mapCanvas3DLoader.item.zoomOut();
            }
          } else {
            if (gnssButton.followActive) {
              gnssButton.followActiveSkipExtentChanged = true;
            }
            mapCanvasMap.zoomOut(Qt.point(mapCanvas.x + (mapCanvas.width - mapCanvasMap.rightMargin) / 2, mapCanvas.y + (mapCanvas.height - mapCanvasMap.bottomMargin) / 2));
            if (gnssButton.followActive) {
              // Trigger a map redraw
              gnssButton.followLocation(true);
            }
          }
        }
      }
    }

    QfLocatorItem {
      id: locatorItem
      objectName: "locatorItem"

      locatorBridge: locatorBridge
      // [WF-SEARCH-UI] 10.12.2026 — Piotr 10:29: po otwarciu pola rozwijała się
      // lista kategorii z pełnymi opisami. Zostaje sam link do ustawień;
      // kategorie ustawia się w Ustawieniach → mapa.
      showAvailableSearchDescription: false
      showSettingsLink: true

      // WorkField 22.08: dwie ikony upstreamu (menu i wyszukiwarka) stoja
      // teraz jedna pod druga przy lewej krawedzi, pod belka terenowa
      anchors.left: parent.left
      // Bylo `mainMenuBar.bottom`. Po przeniesieniu hamburgera do gornego
      // paska (17.09.2026) ten `Row` liczy wysokosc z `childrenRect`,
      // a jego dzieci sa prawie zawsze niewidoczne — skurczyl sie do zera
      // i lupa wskoczyla pod belke terenowa.
      anchors.top: parent.top
      // [WF-BAR-OFFSET] just under the real bottom edge of the top bar.
      // [WF-SIDE-BUTTONS] `state` w wyrażeniu: odstęp liczy się na nowo przy
      // każdym otwarciu, a nie tylko przy zmianie belki.
      anchors.topMargin: (mainWindow.dolBelkiZmiana >= 0 && locatorItem.state !== "" ? mainWindow.dolBelki(locatorItem.parent) : 0) + 8
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4

      // [WF-SIDE-BUTTONS] zamknięte pole nie stoi pod belką — otwiera je lupa
      // z lewej kolumny (sideSearchButton)
      visible: !screenLocker.enabled && stateMachine.state !== 'measure' && locatorItem.state === "on"

      // [WF-SEARCH-POS] drugi pomiar, gdy klawiatura zdąży wyjechać
      Timer {
        id: searchPositionTimer
        interval: 1200
        onTriggered: mainWindow.logSearchPosition("po 1,2 s")
      }

      onStateChanged: {
        if (state == "on") {
          Qt.callLater(mainWindow.logSearchPosition, "otwarte");
          searchPositionTimer.restart();
        }
        if (state == "off") {
          focus = false;
          if (featureListForm.visible) {
            featureListForm.focus = true;
          } else {
            keyHandler.focus = true;
          }
        }
      }
    }

    QfDropShadow {
      anchors.fill: locatorItem
      visible: locatorItem.searchFieldVisible
      verticalOffset: 2
      radius: 10
      color: "#66212121"
      source: locatorItem
    }

    /* The main menu */
    Row {
      id: mainMenuBar
      // WorkField: na komputerze pływający hamburger dubluje pasek menu
      visible: !screenLocker.enabled && (Qt.platform.os === "android" || Qt.platform.os === "ios")
      width: childrenRect.width
      height: childrenRect.height
      // WorkField 22.08: na Androidzie okno ma ExpandedClientAreaHint, wiec
      // mapa siega pod belke terenowa. Odstep bierzemy z jej faktycznej
      // wysokosci, zeby nadazyl za zmiana liczby wierszy w naglowku.
      // [WF-TOPBAR-SOLID] na telefonie mapa jest już pod belką — bez doliczania
      topPadding: (mainWindow.solidTopBar ? 0 : (mainWindow.header ? mainWindow.header.height : mainWindow.sceneTopMargin)) + 4
      leftPadding: mainWindow.sceneLeftMargin + 4
      spacing: 4


      QfActionButton {
        id: closeMeasureTool
        visible: stateMachine.state === 'measure'
        toolImage: QfTheme.getThemeVectorIcon("ic_measurement_black_24dp")
        toolText: qsTr('Close measure tool')

        onClicked: mainWindow.closeMeasureTool()
      }

      QfActionButton {
        id: close3DView
        visible: stateMachine.state === '3d'
        toolImage: QfTheme.getThemeVectorIcon("ic_3d_white_24dp")
        toolText: qsTr('Close 3D view')

        onClicked: {
          if (mapCanvas3DLoader.item && mapCanvas3DLoader.item.playClosingAnimation) {
            mapCanvas3DLoader.item.playClosingAnimation(function () {
              mainWindow.close3DView();
            });
          } else {
            mainWindow.close3DView();
          }
        }
      }

      QfActionButton {
        id: closeGeometryEditorsTool
        // WorkField: zbedny duch wystajacy spod belki terenowej — edycje
        // koncza: sprzetowy "wstecz", fajka edytora (auto-powrot do
        // Przegladania) i pisaczek w naglowku formularza
        visible: false
        toolImage: geometryEditorsToolbar.image
        toolText: qsTr('Stop editing')

        onClicked: geometryEditorsToolbar.cancelEditors()
      }

      QfActionButton {
        id: abortRequestGeometry
        visible: digitizingToolbar.geometryRequested
        toolImage: QfTheme.getThemeVectorIcon("ic_edit_geometry_white_24dp")
        toolText: qsTr('Cancel addition')

        onClicked: digitizingToolbar.cancel()
      }
    }

    Column {
      id: mainToolbar
      visible: !screenLocker.enabled
      anchors.left: parent.left
      // Bylo `mainMenuBar.bottom`, tak jak przy lupie. Ten `Row` liczy
      // wysokosc z `childrenRect`, a po przeniesieniu hamburgera do gornego
      // paska (17.09.2026) nie ma juz widocznych dzieci — skurczyl sie do
      // zera i kolumna wskoczyla pod belke terenowa.
      anchors.top: locatorItem.bottom
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4
      anchors.topMargin: 8
      spacing: 4


      // ===== WorkField 23.09.2026: ksztalty rysowane trzema tapnieciami ====
      // Korona drzewa jest okregiem, plat prostokatem, sciezka krzywa —
      // a kazde z nich obchodzilo sie dotad wierzcholek po wierzcholku.
      //
      // Silnik (`Ksztalty`) LICZY geometrie i niczego nie zapisuje. Gotowy
      // ksztalt wpisujemy do gumki, a zatwierdza go ZWYKLA fajka. Dzieki
      // temu czlowiek widzi, co powstalo, zanim trafi to do bazy, i moze
      // porzucic tak samo jak kazdy inny rysunek.
      Ksztalty {
        id: silnikKsztaltow
        // GESTOSC LUKOW z karty „Teren". Wiazanie, nie odczyt raz na
        // starcie: zmiana w ustawieniach ma byc widac na nastepnym
        // ksztalcie, a nie po ponownym uruchomieniu aplikacji.
        bokMetry: qfieldSettings.ksztaltBok
        maksWierzcholkow: qfieldSettings.ksztaltMaks
        krzywaPrzezPunkty: qfieldSettings.krzywaPrzezPunkty
      }

      // Okrag z PROMIENIA — jeden tap na pien, reszta z dalmierza.
      //
      // W terenie promien korony czesciej sie ZNA, niz dochodzi sie do jego
      // konca: dalmierz, tasma, albo zwykle „to mniej wiecej piec metrow".
      // Obchodzenie korony pieszo jest przy inwentaryzacji najdrozsza
      // czynnoscia dnia i to wlasnie ona ma tu zniknac.
      QfDialog {
        id: oknoPromienia
        parent: mainWindow.contentItem
        z: 10000

        width: Math.min(mainWindow.width - Theme.popupScreenEdgeVerticalMargin * 2, 400)

        title: qsTr("Okrąg z promienia")

        // Wpisana liczba w metrach; NaN, gdy pole jest puste albo bez sensu.
        readonly property real promien: polePromienia.text.length > 0 && !isNaN(polePromienia.text) ? parseFloat(polePromienia.text) : NaN

        // Poprawki co pol metra, bo w rekawicach trafienie w pole jest
        // trudniejsze niz tapniecie w duzy przycisk.
        function zmien(o) {
          const teraz = isNaN(oknoPromienia.promien) ? 0 : oknoPromienia.promien;
          // Ponizej piatki centymetrow nie ma korony, a zaokraglamy do
          // centymetra, bo dalmierz i tak nie daje wiecej.
          polePromienia.text = Math.max(0.05, Math.round((teraz + o) * 100) / 100).toFixed(2);
        }

        Column {
          width: parent.width
          spacing: 12

          Label {
            width: parent.width
            wrapMode: Text.WordWrap
            color: Theme.mainTextColor
            text: qsTr("Środek: punkt, który przed chwilą wskazałeś. Promień wpisz albo zmierz dalmierzem.")
          }

          Row {
            width: parent.width
            spacing: 8

            QfButton {
              id: promienMniej
              width: 64
              text: "-0,5"
              onClicked: oknoPromienia.zmien(-0.5)
            }

            QfTextField {
              id: polePromienia
              width: parent.width - promienMniej.width - promienWiecej.width - 16
              font: Theme.strongFont
              horizontalAlignment: TextInput.AlignHCenter
              suffixText: qsTr("m")
              inputMethodHints: Qt.ImhFormattedNumbersOnly
              validator: DoubleValidator {
                bottom: 0
                locale: 'C'
              }
            }

            QfButton {
              id: promienWiecej
              width: 64
              text: "+0,5"
              onClicked: oknoPromienia.zmien(0.5)
            }
          }

          // Pole widac ZANIM cokolwiek powstanie. Z tej liczby idzie pozniej
          // wycena, wiec lepiej zobaczyc ja teraz, niz zdziwic sie w biurze.
          Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            font: Theme.tipFont
            color: Theme.secondaryTextColor
            text: oknoPromienia.promien > 0 ? qsTr("korona %1 m², obwód %2 m").arg((Math.PI * oknoPromienia.promien * oknoPromienia.promien).toFixed(1)).arg((2 * Math.PI * oknoPromienia.promien).toFixed(1)) : qsTr("wpisz promień w metrach")
          }
        }

        // `onOpened`, a nie `onAboutToShow`: tego drugiego uzywa juz sam
        // `QfDialog` do malowania przyciskow i nie ma powodu wchodzic mu
        // w droge. Pole dostaje OSTATNIO UZYTA wartosc, bo korony w jednym
        // drzewostanie sa do siebie podobne — czesto wystarczy tapnac OK.
        onOpened: {
          polePromienia.text = settings.value('WorkField/ksztaltPromien', '3.00');
          polePromienia.selectAll();
          polePromienia.forceActiveFocus();
        }

        onAccepted: {
          if (!(oknoPromienia.promien > 0)) {
            displayToast(qsTr("Promień musi być większy od zera"), "warning");
            return;
          }
          settings.setValue('WorkField/ksztaltPromien', oknoPromienia.promien.toFixed(2));
          mainToolbar.ksztaltNaMape("okrag", qsTr("Okrąg"), oknoPromienia.promien);
        }
      }

      // [WF-FIXED-RECT] Wymiar i orientacja prostokąta o stałym wymiarze.
      QfDialog {
        id: oknoWymiaru
        parent: mainWindow.contentItem
        z: 10000

        width: Math.min(mainWindow.width - Theme.popupScreenEdgeVerticalMargin * 2, 440)

        title: qsTr("Prostokąt o stałym wymiarze")

        property var uzyte: []

        function liczba(tekst) {
          const v = parseFloat(String(tekst).replace(",", "."));
          return isNaN(v) ? NaN : v;
        }

        // [WF-SIZE-UNITS]
        property string jednostka: "cm"

        function zmienJednostke(nowa) {
          const dl = mainToolbar.zJednostki(poleDlugosci.text, jednostka);
          const sz = mainToolbar.zJednostki(poleSzerokosci.text, jednostka);
          jednostka = nowa;
          if (!isNaN(dl))
            poleDlugosci.text = mainToolbar.wJednostce(dl, nowa);
          if (!isNaN(sz))
            poleSzerokosci.text = mainToolbar.wJednostce(sz, nowa);
        }

        function obroc(o) {
          const teraz = isNaN(liczba(poleObrotu.text)) ? 0 : liczba(poleObrotu.text);
          poleObrotu.text = String((((Math.round(teraz + o) % 360) + 360) % 360));
        }

        Column {
          width: parent.width
          spacing: 10

          Label {
            width: parent.width
            wrapMode: Text.WordWrap
            color: Theme.secondaryTextColor
            font: Theme.tipFont
            text: qsTr("Wskaż środek i zatwierdź fajką. Drugi punkt (opcjonalnie) ustawia kierunek dłuższego boku.")
          }

          // [WF-SIZE-UNITS] unit of the sizes typed below; switching converts them
          Flow {
            width: parent.width
            spacing: 6

            Repeater {
              model: [
                { "k": "m", "n": qsTr("m") },
                { "k": "cm", "n": qsTr("cm") },
                { "k": "mm", "n": qsTr("mm") },
                { "k": "cal", "n": qsTr("cale") }
              ]

              delegate: Button {
                required property var modelData
                text: modelData.n
                font: Theme.tipFont
                checkable: true
                highlighted: checked
                checked: oknoWymiaru.jednostka === modelData.k
                onClicked: oknoWymiaru.zmienJednostke(modelData.k)
              }
            }
          }

          // sizes used in this layer, most frequent first
          Flow {
            width: parent.width
            spacing: 6
            visible: oknoWymiaru.uzyte.length > 0

            Repeater {
              model: oknoWymiaru.uzyte

              delegate: QfButton {
                required property var modelData
                text: mainToolbar.wJednostce(modelData.d, oknoWymiaru.jednostka) + "×" + mainToolbar.wJednostce(modelData.s, oknoWymiaru.jednostka) + " " + mainToolbar.znakJednostki(oknoWymiaru.jednostka) // [WF-SIZE-UNITS]
                font: Theme.tipFont
                onClicked: {
                  poleDlugosci.text = mainToolbar.wJednostce(Number(modelData.d), oknoWymiaru.jednostka);
                  poleSzerokosci.text = mainToolbar.wJednostce(Number(modelData.s), oknoWymiaru.jednostka);
                }
              }
            }
          }

          GridLayout {
            width: parent.width
            columns: 2
            columnSpacing: 8
            rowSpacing: 6

            Label {
              text: qsTr("Dłuższy bok")
              color: Theme.mainTextColor
            }
            QfTextField {
              id: poleDlugosci
              Layout.fillWidth: true
              font: Theme.strongFont
              horizontalAlignment: TextInput.AlignHCenter
              suffixText: mainToolbar.znakJednostki(oknoWymiaru.jednostka) // [WF-SIZE-UNITS]
              inputMethodHints: Qt.ImhFormattedNumbersOnly
            }

            Label {
              text: qsTr("Krótszy bok")
              color: Theme.mainTextColor
            }
            QfTextField {
              id: poleSzerokosci
              Layout.fillWidth: true
              font: Theme.strongFont
              horizontalAlignment: TextInput.AlignHCenter
              suffixText: mainToolbar.znakJednostki(oknoWymiaru.jednostka) // [WF-SIZE-UNITS]
              inputMethodHints: Qt.ImhFormattedNumbersOnly
            }
          }

          // ORIENTACJA — Piotr 20:11: "Dołóż tylko orientację do prostokąta".
          Label {
            width: parent.width
            text: qsTr("Orientacja dłuższego boku (azymut od północy, w prawo)")
            color: Theme.mainTextColor
            wrapMode: Text.WordWrap
          }

          Row {
            width: parent.width
            spacing: 6

            QfButton {
              id: obrotMinus
              width: 66
              font: Theme.tipFont
              text: "−15°"
              onClicked: oknoWymiaru.obroc(-15)
            }
            QfTextField {
              id: poleObrotu
              width: parent.width - obrotMinus.width - obrotPlus.width - obrot90.width - 18
              font: Theme.strongFont
              horizontalAlignment: TextInput.AlignHCenter
              suffixText: "°"
              inputMethodHints: Qt.ImhFormattedNumbersOnly
            }
            QfButton {
              id: obrotPlus
              width: 66
              font: Theme.tipFont
              text: "+15°"
              onClicked: oknoWymiaru.obroc(15)
            }
            QfButton {
              id: obrot90
              width: 66
              font: Theme.tipFont
              text: "↻90°"
              onClicked: oknoWymiaru.obroc(90)
            }
          }

          Label {
            width: parent.width
            wrapMode: Text.WordWrap
            color: Theme.secondaryTextColor
            font: Theme.tinyFont
            text: qsTr("Po każdym obiekcie wskazanym dwoma punktami orientacja przechodzi na następny obiekt sama.")
          }

          Label {
            width: parent.width
            text: qsTr("Drugi punkt to…")
            color: Theme.mainTextColor
          }

          Flow {
            width: parent.width
            spacing: 6

            Button {
              text: qsTr("narożnik tego samego boku")
              font: Theme.tipFont
              checkable: true
              highlighted: checked
              checked: !oknoWymiaru.odSrodka
              onClicked: oknoWymiaru.odSrodka = false
            }
            Button {
              text: qsTr("kierunek od środka")
              font: Theme.tipFont
              checkable: true
              highlighted: checked
              checked: oknoWymiaru.odSrodka
              onClicked: oknoWymiaru.odSrodka = true
            }
          }

          Flow {
            width: parent.width
            spacing: 6
            visible: !oknoWymiaru.odSrodka

            Button {
              text: qsTr("dobuduj w prawo")
              font: Theme.tipFont
              checkable: true
              highlighted: checked
              checked: oknoWymiaru.poPrawej
              onClicked: oknoWymiaru.poPrawej = true
            }
            Button {
              text: qsTr("dobuduj w lewo")
              font: Theme.tipFont
              checkable: true
              highlighted: checked
              checked: !oknoWymiaru.poPrawej
              onClicked: oknoWymiaru.poPrawej = false
            }
          }

          CheckBox {
            id: wymiarDomyslnyWarstwy
            width: parent.width
            text: qsTr("Rysuj tak od razu na tej warstwie")
          }
        }

        property bool odSrodka: false
        property bool poPrawej: true

        onOpened: {
          const layer = dashBoard.activeLayer;
          mainToolbar.wczytajWymiarWarstwy(layer);
          uzyte = mainToolbar.wymiaryWarstwy(layer);
          jednostka = mainToolbar.wymiarJednostka; // [WF-SIZE-UNITS]
          poleDlugosci.text = mainToolbar.wJednostce(mainToolbar.wymiarDl, jednostka);
          poleSzerokosci.text = mainToolbar.wJednostce(mainToolbar.wymiarSz, jednostka);
          poleObrotu.text = String(Math.round(mainToolbar.wymiarAzymut));
          odSrodka = mainToolbar.wymiarOdSrodka;
          poPrawej = mainToolbar.wymiarPoPrawej;
          wymiarDomyslnyWarstwy.checked = String(mainToolbar.wlasciwosc(layer, "workfield/ksztaltDomyslny", "")) === "prostokatWymiar";
          poleDlugosci.selectAll();
          poleDlugosci.forceActiveFocus();
        }

        onAccepted: {
          // [WF-SIZE-UNITS] typed in the chosen unit, kept in metres
          let dl = mainToolbar.zJednostki(poleDlugosci.text, jednostka);
          let sz = mainToolbar.zJednostki(poleSzerokosci.text, jednostka);
          mainToolbar.wymiarJednostka = jednostka;
          settings.setValue('WorkField/wymiarJednostka', jednostka);
          if (!(dl > 0) || !(sz > 0)) {
            displayToast(qsTr("Oba boki muszą być większe od zera"), "warning");
            return;
          }
          if (sz > dl) {
            const tmp = dl;
            dl = sz;
            sz = tmp;
          }
          const ob = liczba(poleObrotu.text);
          mainToolbar.wymiarDl = dl;
          mainToolbar.wymiarSz = sz;
          mainToolbar.wymiarAzymut = isNaN(ob) ? 0 : (((ob % 360) + 360) % 360);
          mainToolbar.wymiarOdSrodka = odSrodka;
          mainToolbar.wymiarPoPrawej = poPrawej;
          const layer = dashBoard.activeLayer;
          mainToolbar.zapiszWymiarWarstwie(layer);
          const byl = String(mainToolbar.wlasciwosc(layer, "workfield/ksztaltDomyslny", ""));
          if (wymiarDomyslnyWarstwy.checked)
            mainToolbar.zapiszWarstwie(layer, "workfield/ksztaltDomyslny", "prostokatWymiar");
          else if (byl === "prostokatWymiar")
            mainToolbar.zapiszWarstwie(layer, "workfield/ksztaltDomyslny", "");
          mainToolbar.ksztaltTrwaly = "prostokatWymiar";
          mainToolbar.trybKsztaltu = "prostokatWymiar";
          mainToolbar.etykietaKsztaltu = mainToolbar.nazwaKsztaltu("prostokatWymiar");
          mainToolbar.przerysujPodglad();
          if (typeof ProjectUtils !== "undefined")
            ProjectUtils.saveProject(qgisProject);
          displayToast(qsTr("Prostokąt %1 × %2 %3, obrót %4°. Wskaż środek i zatwierdź fajką.").arg(mainToolbar.wJednostce(dl)).arg(mainToolbar.wJednostce(sz)).arg(mainToolbar.znakJednostki()).arg(Math.round(mainToolbar.wymiarAzymut))); // [WF-SIZE-UNITS]
        }
      }

      // Ile punktow czlowiek juz wskazal. `vertexCount` czytamy PO TO, zeby
      // wiazanie mialo sie od czego odswiezac: `wskazanych()` jest zwyklym
      // wywolaniem i samo z siebie niczego nie zglasza.
      readonly property int wskazanePunkty: {
        // `vertexCount` czytamy do ZMIENNEJ i naprawde jej uzywamy.
        //
        // Wczesniej bylo to napisane przecinkiem — „wez vertexCount, ale
        // zwroc wskazanych()" — co wygladalo zgrabniej i BYLO ZLE:
        // `qmlcachegen` kompiluje wiazania z wyprzedzeniem i ma pelne
        // prawo wyrzucic wyrazenie, ktorego wynik jest porzucany. Razem
        // z nim znika ZALEZNOSC, wiec wiazanie liczy sie raz, przy
        // starcie, gdy punktow jeszcze nie ma — i zostaje na zerze na
        // zawsze. Przyciski byly przez to martwe.
        // OBIE gumki czytamy naprawde, nie tylko te uzywana. Inaczej
        // wiazanie nie mialoby zaleznosci od tej drugiej i nie
        // odswiezaloby sie po przejsciu do edytora — czyli dokladnie
        // ta sama pulapka, ktora 23.09 zrobila z przyciskow martwe kolka.
        const wRysowaniu = digitizingRubberband.model ? digitizingRubberband.model.vertexCount : 0;
        const wEdycji = geometryEditorsRubberband.model ? geometryEditorsRubberband.model.vertexCount : 0;
        const rb = mainToolbar.gumkaRobocza();
        if (!rb) {
          return 0;
        }
        const wierzcholkow = rb.vertexCount;
        if (wierzcholkow <= 0) {
          return 0;
        }
        return silnikKsztaltow.wskazanych(rb);
      }

      // Okrag z promienia potrzebuje TYLKO srodka, czyli jednego tapniecia —
      // dlatego jego przycisk zapala sie juz przy jednym punkcie, a nie przy
      // dwoch jak pozostale ksztalty.
      function otworzPromien() {
        const rb = digitizingRubberband.model;
        if (!rb || silnikKsztaltow.wskazanych(rb) < 1) {
          displayToast(qsTr("Najpierw wskaż środek — jedno tapnięcie w pień"), "warning");
          return;
        }
        oknoPromienia.open();
      }

      // ===== PODGLAD KSZTALTU (23.09.2026) =====
      //
      // Przycisk ksztaltu UZBRAJA tryb, a nie buduje od razu. Od tapniecia
      // zapala sie podglad i kazdy kolejny punkt go przerysowuje; drugie
      // tapniecie w ten sam przycisk zatwierdza to, co widac.
      property string trybKsztaltu: ""

      // ===== [WF-FIXED-RECT] PROSTOKĄT O STAŁYM WYMIARZE (23.10.2026) =====
      //
      // Uwagi z terenu 10 i 11 (Pasymska): studzienki i skrzynki zaworowe mają
      // wymiary katalogowe (np. 38,5 × 26 cm). Zamiast trzech punktów — jeden
      // (środek z RTK) i fajka. Orientacja: wpisany obrót, ostatni kierunek tej
      // warstwy albo drugi punkt (narożnik tego samego dłuższego boku albo
      // kierunek osi od środka). Kształt i wymiar warstwa pamięta (customProperty
      // workfield/…), a po zapisie obiektu kształt uzbraja się sam od nowa.
      property string ksztaltTrwaly: ""
      property real wymiarDl: 0.45
      property real wymiarSz: 0.45
      property real wymiarAzymut: 0
      property bool wymiarPoPrawej: true
      property bool wymiarOdSrodka: false
      property bool wymiarUstawiony: false
      property var warstwyZDomyslnymPowiedziane: ({})
      readonly property string wymiarEtykieta: wJednostce(wymiarDl) + "×" + wJednostce(wymiarSz) + (wymiarJednostka === "cal" ? "″" : "") // [WF-SIZE-UNITS]

      // [WF-SIZE-UNITS] m / cm / mm / cale (inches). Sizes are kept in metres.
      property string wymiarJednostka: settings.value('WorkField/wymiarJednostka', 'cm')
      readonly property var jednostkiWymiaru: ({
          "m": { "f": 1.0, "miejsc": 3, "znak": "m" },
          "cm": { "f": 0.01, "miejsc": 1, "znak": "cm" },
          "mm": { "f": 0.001, "miejsc": 0, "znak": "mm" },
          "cal": { "f": 0.0254, "miejsc": 2, "znak": "″" }
        })

      //! metres → text in the chosen unit (trailing zeros dropped)
      function wJednostce(metry, jednostka) {
        const j = jednostkiWymiaru[jednostka || wymiarJednostka] || jednostkiWymiaru["m"];
        return String(parseFloat((metry / j.f).toFixed(j.miejsc)));
      }

      //! text in the chosen unit → metres (NaN when not a number)
      function zJednostki(tekst, jednostka) {
        const j = jednostkiWymiaru[jednostka || wymiarJednostka] || jednostkiWymiaru["m"];
        const v = parseFloat(String(tekst).replace(",", "."));
        return isNaN(v) ? NaN : v * j.f;
      }

      function znakJednostki(jednostka) {
        const j = jednostkiWymiaru[jednostka || wymiarJednostka];
        return j ? j.znak : "m";
      }

      function nazwaKsztaltu(k) {
        if (k === "prostokatWymiar")
          return qsTr("Prostokąt %1 %2").arg(wymiarEtykieta).arg(wymiarJednostka === "cal" ? "" : znakJednostki()); // [WF-SIZE-UNITS]
        if (k === "prostokat")
          return qsTr("Prostokąt");
        if (k === "okrag")
          return qsTr("Okrąg");
        if (k === "krzywa")
          return qsTr("Krzywa");
        if (k === "chmurka")
          return qsTr("Chmurka");
        return k;
      }

      //! The shape engine, with the fixed-size rectangle added.
      function zModeluKsztaltu(rb, nazwa, promien, zZywym) {
        if (nazwa === "prostokatWymiar")
          return silnikKsztaltow.prostokatOWymiarach(rb, wymiarDl, wymiarSz, wymiarAzymut, wymiarPoPrawej, wymiarOdSrodka);
        return silnikKsztaltow.zModelu(rb, nazwa, promien, zZywym, rb.geometryType);
      }

      function wlasciwosc(layer, klucz, domyslna) {
        if (!layer || typeof layer.customProperty !== "function")
          return domyslna;
        const v = layer.customProperty(klucz, domyslna);
        return v === undefined || v === null || v === "" ? domyslna : v;
      }

      function zapiszWarstwie(layer, klucz, wartosc) {
        if (layer && typeof NarzedziaProjektu !== "undefined")
          NarzedziaProjektu.wlasciwoscWarstwy(layer, klucz, wartosc);
      }

      function wczytajWymiarWarstwy(layer) {
        wymiarUstawiony = wlasciwosc(layer, "workfield/wymiarDl", "") !== "";
        wymiarDl = parseFloat(wlasciwosc(layer, "workfield/wymiarDl", "0.45"));
        wymiarSz = parseFloat(wlasciwosc(layer, "workfield/wymiarSz", "0.45"));
        wymiarAzymut = parseFloat(wlasciwosc(layer, "workfield/wymiarAzymut", "0"));
        wymiarPoPrawej = String(wlasciwosc(layer, "workfield/wymiarStrona", "prawo")) !== "lewo";
        wymiarOdSrodka = String(wlasciwosc(layer, "workfield/wymiarDrugiPunkt", "naroznik")) === "kierunek";
      }

      function zapiszWymiarWarstwie(layer) {
        zapiszWarstwie(layer, "workfield/wymiarDl", wymiarDl.toFixed(3));
        zapiszWarstwie(layer, "workfield/wymiarSz", wymiarSz.toFixed(3));
        zapiszWarstwie(layer, "workfield/wymiarAzymut", wymiarAzymut.toFixed(1));
        zapiszWarstwie(layer, "workfield/wymiarStrona", wymiarPoPrawej ? "prawo" : "lewo");
        zapiszWarstwie(layer, "workfield/wymiarDrugiPunkt", wymiarOdSrodka ? "kierunek" : "naroznik");
        wymiarUstawiony = true;
      }

      //! Sizes used in this layer, most frequent first: [{d, s, n}].
      function wymiaryWarstwy(layer) {
        try {
          const l = JSON.parse(String(wlasciwosc(layer, "workfield/wymiary", "[]")));
          return Array.isArray(l) ? l.sort(function (a, b) { return b.n - a.n; }) : [];
        } catch (e) {
          return [];
        }
      }

      function policzWymiar(layer) {
        const l = wymiaryWarstwy(layer);
        let jest = false;
        for (let i = 0; i < l.length; i++) {
          if (Math.abs(l[i].d - wymiarDl) < 0.0005 && Math.abs(l[i].s - wymiarSz) < 0.0005) {
            l[i].n = (l[i].n || 0) + 1;
            jest = true;
          }
        }
        if (!jest)
          l.push({ "d": wymiarDl, "s": wymiarSz, "n": 1 });
        zapiszWarstwie(layer, "workfield/wymiary", JSON.stringify(l));
        wariantyWersja++; // [WF-SHAPE-VARIANTS]
      }

      //! After a fixed-size rectangle went in: direction remembered, side length
      //! compared with the size, size counted, WYMIAR attribute prepared.
      //! Must run BEFORE setDataFromGeometry (the tapped points are gone after it).
      function poWstawieniuWymiaru(rb) {
        const layer = dashBoard.activeLayer;
        const bok = silnikKsztaltow.bokPomiaru(rb);
        if (bok.ok) {
          // the direction of this object becomes the default for the next one
          wymiarAzymut = Math.round(bok.azymut * 10) / 10;
          zapiszWarstwie(layer, "workfield/wymiarAzymut", wymiarAzymut.toFixed(1));
          if (!wymiarOdSrodka && Math.abs(bok.dlugosc - wymiarDl) > 0.05) {
            digitizingToolbar.haptyka(60);
            displayToast(qsTr("Zmierzony bok ma %1 cm, a wymiar %2 cm — może to inny typ?").arg(Math.round(bok.dlugosc * 100)).arg(Math.round(wymiarDl * 100)), "warning");
          }
        }
        policzWymiar(layer);
        mainWindow.wymiarDoOdlozenia = wymiarDl.toFixed(2) + "×" + wymiarSz.toFixed(2);
      }

      //! The layer's default shape, armed when drawing on it starts.
      function uzbrojDomyslny(powiedz) {
        const layer = dashBoard.activeLayer;
        if (!layer || stateMachine.state !== "digitize" || edycjaGeometrii)
          return;
        let d = String(wlasciwosc(layer, "workfield/ksztaltDomyslny", ""));
        const typ = typeof layer.geometryType === "function" ? layer.geometryType() : -1;
        if (typ !== Qgis.GeometryType.Polygon && typ !== Qgis.GeometryType.Line)
          d = "";
        ksztaltTrwaly = d;
        if (d === "" || trybKsztaltu === d)
          return;
        if (digitizingRubberband.model && silnikKsztaltow.wskazanych(digitizingRubberband.model) > 0)
          return; // in the middle of drawing — do not switch under the finger
        trybKsztaltu = d;
        etykietaKsztaltu = nazwaKsztaltu(d);
        przerysujPodglad();
        const klucz = String(layer.id);
        if (powiedz && warstwyZDomyslnymPowiedziane[klucz] !== true) {
          warstwyZDomyslnymPowiedziane[klucz] = true;
          displayToast(qsTr("Warstwa „%1”: rysujesz od razu kształtem „%2”. Wyłączysz go tapnięciem w podświetlony przycisk kształtu.").arg(layer.name).arg(nazwaKsztaltu(d)));
        }
      }

      //! Next object gets the same shape again (no question after every save).
      function uzbrojPonownie() {
        if (ksztaltTrwaly === "" || trybKsztaltu !== "" || stateMachine.state !== "digitize" || edycjaGeometrii)
          return;
        trybKsztaltu = ksztaltTrwaly;
        etykietaKsztaltu = nazwaKsztaltu(ksztaltTrwaly);
        przerysujPodglad();
      }

      // ===== [WF-SHAPE-VARIANTS] MENU DWUKIERUNKOWE (23.10.2026) =====
      // W prawo: figury (szuflada). W dół: wersje uzbrojonej figury
      // (`panelWariantow` w oknie głównym), otwierane samo, do zwinięcia.
      property var ostatniWariant: ({ "prostokat": "prostokat", "okrag": "okrag", "krzywa": "krzywa" })
      property int wariantyWersja: 0

      function grupaKsztaltu(k) {
        if (k === "prostokat" || k === "prostokatWymiar")
          return "prostokat";
        if (k === "okrag" || k === "krzywa" || k === "chmurka")
          return k;
        return "";
      }

      function nazwaGrupy(g) {
        return g === "prostokat" ? qsTr("Prostokąt") : (g === "okrag" ? qsTr("Okrąg") : (g === "krzywa" ? qsTr("Krzywa") : g));
      }

      //! Arms a variant directly (no toggling) and remembers it for its group.
      function uzbrojWariant(k) {
        trybKsztaltu = k;
        ksztaltTrwaly = k;
        etykietaKsztaltu = nazwaKsztaltu(k);
        const o = ostatniWariant;
        o[grupaKsztaltu(k)] = k;
        ostatniWariant = o;
        przerysujPodglad();
        displayToast(silnikKsztaltow.podpowiedz(k, silnikKsztaltow.wskazanych(gumkaRobocza(), true)));
      }

      //! Figure button: arms the last variant of the group; tapped again — off.
      function wybierzGrupe(g) {
        if (grupaKsztaltu(trybKsztaltu) === g) {
          rozbrojKsztalt();
          ksztaltTrwaly = "";
          displayToast(qsTr("%1 — wyłączony. Rysujesz zwykłą łamaną.").arg(nazwaGrupy(g)));
          return;
        }
        let k = ostatniWariant[g] || g;
        if (k === "prostokatWymiar" && !wymiarUstawiony)
          k = "prostokat";
        uzbrojWariant(k);
      }

      function etykietaWymiaru(d, s) {
        return wJednostce(d) + "×" + wJednostce(s) + (wymiarJednostka === "cal" ? "″" : " " + znakJednostki());
      }

      //! Variants shown under the armed figure.
      function wariantyGrupy(g) {
        const out = [];
        if (g === "prostokat") {
          out.push({ "k": "prostokat", "l": qsTr("z 3 punktów") });
          const uzyte = wymiaryWarstwy(dashBoard.activeLayer).slice(0, 5);
          let jestBiezacy = false;
          for (let i = 0; i < uzyte.length; i++) {
            const d = Number(uzyte[i].d);
            const s = Number(uzyte[i].s);
            if (Math.abs(d - wymiarDl) < 0.0005 && Math.abs(s - wymiarSz) < 0.0005)
              jestBiezacy = true;
            out.push({ "k": "prostokatWymiar", "d": d, "s": s, "l": "□ " + etykietaWymiaru(d, s) });
          }
          if (!jestBiezacy)
            out.splice(1, 0, { "k": "prostokatWymiar", "d": wymiarDl, "s": wymiarSz, "l": "□ " + etykietaWymiaru(wymiarDl, wymiarSz) });
          out.push({ "k": "wymiarInny", "l": qsTr("inny wymiar, orientacja…") });
        } else if (g === "okrag") {
          out.push({ "k": "okrag", "l": qsTr("środek + punkt na obwodzie") });
          out.push({ "k": "okragPromien", "l": qsTr("środek + wpisany promień…") });
        } else if (g === "krzywa") {
          out.push({ "k": "krzywaGladka", "l": qsTr("gładka — obok punktów") });
          out.push({ "k": "krzywaPrzez", "l": qsTr("przez wskazane punkty") });
        }
        return out;
      }

      function wariantWybrany(v) {
        switch (v.k) {
        case "prostokat":
          return trybKsztaltu === "prostokat";
        case "prostokatWymiar":
          return trybKsztaltu === "prostokatWymiar" && Math.abs(v.d - wymiarDl) < 0.0005 && Math.abs(v.s - wymiarSz) < 0.0005;
        case "okrag":
          return trybKsztaltu === "okrag";
        case "krzywaGladka":
          return trybKsztaltu === "krzywa" && !qfieldSettings.krzywaPrzezPunkty;
        case "krzywaPrzez":
          return trybKsztaltu === "krzywa" && qfieldSettings.krzywaPrzezPunkty;
        }
        return false;
      }

      function wybierzWariant(v) {
        switch (v.k) {
        case "prostokatWymiar":
          wymiarDl = v.d;
          wymiarSz = v.s;
          zapiszWymiarWarstwie(dashBoard.activeLayer);
          uzbrojWariant("prostokatWymiar");
          return;
        case "wymiarInny":
          oknoWymiaru.open();
          return;
        case "okragPromien":
          if (trybKsztaltu !== "okrag")
            uzbrojWariant("okrag");
          otworzPromien();
          return;
        case "krzywaGladka":
        case "krzywaPrzez":
          qfieldSettings.krzywaPrzezPunkty = v.k === "krzywaPrzez";
          settings.setValue('WorkField/krzywaPrzezPunkty', qfieldSettings.krzywaPrzezPunkty);
          uzbrojWariant("krzywa");
          return;
        default:
          uzbrojWariant(v.k);
        }
      }

      Connections {
        target: dashBoard
        function onActiveLayerChanged() {
          if (mainToolbar.trybKsztaltu !== "" && mainToolbar.trybKsztaltu === mainToolbar.ksztaltTrwaly)
            mainToolbar.rozbrojKsztalt();
          mainToolbar.ksztaltTrwaly = "";
          mainToolbar.wczytajWymiarWarstwy(dashBoard.activeLayer);
          mainToolbar.uzbrojDomyslny(true);
        }
      }

      Connections {
        target: stateMachine
        function onStateChanged() {
          if (stateMachine.state === "digitize")
            mainToolbar.uzbrojDomyslny(true);
        }
      }

      // the rubberband empties after a save — arm the remembered shape again
      Connections {
        target: digitizingRubberband.model
        function onVertexCountChanged() {
          if (digitizingRubberband.model && digitizingRubberband.model.vertexCount <= 1)
            mainToolbar.uzbrojPonownie();
        }
      }

      // ── ŁUKI A WARSTWA (25.09.2026) ───────────────────────────
      //
      // Na warstwie zwykłej (POLYGON, LINESTRING) łuk ginie BEZ SŁOWA:
      // sprawdzone — okrąg o pięciu wierzchołkach zapisuje się jako
      // dziewięćdziesiąt jeden i nikt tego nie zgłasza. Cisza jest
      // najgorszym objawem, więc mówimy o tym wprost.
      //
      // RAZ NA WARSTWĘ, nie przy każdym obiekcie. Przy dwudziestu
      // drzewach pod rząd ten sam dymek dwadzieścia razy uczy
      // przeklikiwać bez czytania — a wtedy przestaje cokolwiek znaczyć.
      property var warstwyBezLukow: ({})

      function powiedzRazOLamanej(warstwa) {
        if (!warstwa) {
          return;
        }
        const klucz = warstwa.id !== undefined ? String(warstwa.id) : "";
        if (klucz === "" || warstwyBezLukow[klucz] === true) {
          return;
        }
        warstwyBezLukow[klucz] = true;
        displayToast(qsTr("Warstwa „%1” nie przyjmuje łuków — zapisano jako łamaną").arg(warstwa.name), "warning");
      }
      property string etykietaKsztaltu: ""

      // ===== KSZTALTY TAKZE PRZY EDYCJI ISTNIEJACEGO OBIEKTU =====
      //
      // Ciecie, zmiana obrysu i dziura czytaja WSZYSTKIE z jednej
      // wspolnej gumki edytorow i wolaja `...FromRubberband`. To ta sama
      // droga, co przy rysowaniu — wiec ksztalt wchodzi tam bez zadnej
      // nowej maszynerii. Trzeba tylko celowac we wlasciwa gumke.
      readonly property bool edycjaGeometrii: geometryEditorsToolbar.stateVisible

      //! Gumka, do ktorej ma trafic ksztalt: edytora albo rysowania.
      //! JEDNO miejsce, ktore o tym wie — reszta pyta tutaj.
      function gumkaRobocza() {
        return edycjaGeometrii ? geometryEditorsRubberband.model : digitizingRubberband.model;
      }

      // Nazwa uzbrojonego ksztaltu MUSI byc widoczna spoza tego pliku:
      // czytaja ja edytory geometrii, a identyfikatory nie przechodza
      // miedzy plikami `.qml`. `settings` widzi kazdy — wiec tedy.
      onTrybKsztaltuChanged: settings.setValue('WorkField/trybKsztaltu', trybKsztaltu)

      // Gdyby aplikacje ubito z uzbrojonym ksztaltem, wpis przezylby
      // restart i pierwsze ciecie po starcie wyszloby ksztaltem bez
      // niczyjej wiedzy. Czyscimy przy kazdym uruchomieniu.
      Component.onCompleted: settings.setValue('WorkField/trybKsztaltu', '')

      // DLAWIENIE, a nie opoznienie — to byl caly problem.
      //
      // Wczesniej kazde drgniecie celownika robilo `restart()`, wiec
      // zegar odliczal od nowa i nie strzelal ANI RAZU, dopoki palec
      // sie nie zatrzymal. Podglad zjawial sie zawsze po fakcie —
      // wygladalo to na za niska czestotliwosc, a bylo dlawieniem
      // zrobionym na odwrot.
      //
      // Teraz zegar raz ruszony chodzi do konca i kolejne drgniecia
      // go nie cofaja: wychodzi rowne dwadziescia piec klatek na
      // sekunde, niezaleznie od tego, jak szybko rusza sie palec.
      Timer {
        id: zegarPodgladu
        interval: 40
        repeat: false

        onTriggered: mainToolbar.przerysujPodglad()
      }

      // Podglad musi nadazac takze za gumka EDYTORA. Osobny nasluch,
      // bo `Connections` sluchaja jednego celu.
      Connections {
        target: geometryEditorsRubberband.model
        enabled: mainToolbar.trybKsztaltu !== "" && mainToolbar.edycjaGeometrii

        function onVertexCountChanged() {
          zegarPodgladu.stop();
          mainToolbar.przerysujPodglad();
        }

        function onCurrentCoordinateChanged() {
          if (!zegarPodgladu.running) {
            zegarPodgladu.start();
          }
        }
      }

      Connections {
        target: digitizingRubberband.model
        enabled: mainToolbar.trybKsztaltu !== "" && !mainToolbar.edycjaGeometrii

        function onVertexCountChanged() {
          // Tapniecie to zdarzenie pojedyncze, nie strumien — rysujemy
          // od razu. Czekanie czterdziestu milisekund po tapnieciu widac.
          zegarPodgladu.stop();
          mainToolbar.przerysujPodglad();
        }

        function onCurrentCoordinateChanged() {
          if (!zegarPodgladu.running) {
            zegarPodgladu.start();
          }
        }
      }

      function przerysujPodglad() {
        const rb = gumkaRobocza();
        const pg = podgladKsztaltu.model;
        if (!rb || !pg || trybKsztaltu === "") {
          return;
        }
        // PODGLAD ZAWSZE JAKO LINIA — i dlatego prostokat jest w koncu
        // ZAMKNIETY w trakcie rysowania.
        //
        // Wczesniej podglad dostawal geometrie w typie warstwy. Na
        // warstwie poligonowej `createPolylines` kladzie wierzcholki po
        // kolei i NIE domyka pierscienia, a `PathPolyline` domyka tylko
        // wypelnienie, nie kreske — prostokat miał wiec trzy boki
        // i polprzezroczysta plame, przez ktora nie bylo widac terenu.
        //
        // `naTyp(..., Line)` oddaje pierscien zewnetrzny wielokata,
        // a ten JEST domkniety: Polygon ((0 0, 10 0, 10 6, 0 6, 0 0))
        // wychodzi jako LineString o pieciu punktach.
        //
        // Zapis liczy sie osobno, w typie warstwy — tego to nie rusza.
        pg.geometryType = Qgis.GeometryType.Line;
        // Typ warstwy podajemy JUZ PRZY BUDOWANIU, a nie dopiero
        // przy przerabianiu gotowej geometrii. Dzieki temu krzywa na
        // warstwie poligonowej powstaje od razu jako zamknieta
        // i gladka, zamiast byc domykana akordem — a akord zostawial
        // rog w punkcie, w ktory czlowiek tapnal najpierw.
        const wTypieWarstwy = silnikKsztaltow.naTyp(mainToolbar.zModeluKsztaltu(rb, trybKsztaltu, 0, true), rb.geometryType); // [WF-FIXED-RECT]
        const g = silnikKsztaltow.naTyp(wTypieWarstwy, Qgis.GeometryType.Line);
        if (silnikKsztaltow.pusty(g)) {
          pg.reset(false);
          return;
        }
        pg.setDataFromGeometry(g, rb.crs);
      }

      function uzbrojKsztalt(nazwa, etykieta) {
        silnikKsztaltow.powiedzOGumce("0-uzbrojenie " + nazwa + " tryb=" + trybKsztaltu + " edycja=" + edycjaGeometrii, gumkaRobocza());
        // DRUGIE TAPNIECIE GASI TRYB.
        //
        // Kiedys zatwierdzalo — z czasow, gdy fajka o ksztaltach nic
        // nie wiedziala. Od kiedy wie, ten gest byl juz tylko pulapka:
        // z triady nie dalo sie wyjsc, zawsze ktoras ikona zostawala
        // zapalona i nastepny obiekt wychodzil ksztaltem wbrew woli.
        if (trybKsztaltu === nazwa) {
          rozbrojKsztalt();
          ksztaltTrwaly = ""; // [WF-FIXED-RECT] off means off, also for the next objects
          displayToast(qsTr("%1 — wyłączony. Rysujesz zwykłą łamaną.").arg(etykieta));
          return;
        }
        trybKsztaltu = nazwa;
        etykietaKsztaltu = etykieta;
        // [WF-SHAPE-STAYS] Piotr 23.10: a chosen shape does not switch itself off —
        // it stays armed for the next objects until its button is tapped again
        // (or another layer becomes active).
        ksztaltTrwaly = nazwa;
        przerysujPodglad();
        displayToast(silnikKsztaltow.podpowiedz(nazwa, silnikKsztaltow.wskazanych(gumkaRobocza(), true)) + qsTr(" Zatwierdź fajką. Kształt zostaje włączony dla następnych obiektów — wyłączysz go, tapiąc ten przycisk ponownie."));
      }

      function rozbrojKsztalt() {
        trybKsztaltu = "";
        if (podgladKsztaltu.model) {
          podgladKsztaltu.model.reset(false);
        }
      }

      // Wklada ksztalt do gumki — i nic wiecej. Zwraca true, gdy sie udalo.
      //
      // Osobna funkcja, bo ten sam ksztalt trzeba wlozyc z DWOCH miejsc:
      // z drugiego tapniecia w przycisk ksztaltu i z FAJKI. Fajka jest
      // wazniejsza: to nia czlowiek konczy w QFieldzie kazdy obiekt, od
      // zawsze, i nikt nie zgadnie, ze akurat przy ksztalcie ma zrobic
      // cos innego. Przez ten jeden brak bylo widac ksztalt na mapie
      // (bo podglad rysuje sie od razu po uzbrojeniu), a do pliku szla
      // robocza lamana.
      //
      // Funkcja NIE wola fajki — inaczej hak przy fajce wchodzilby sam
      // w siebie.
      function wlozKsztalt(nazwa, promien) {
        const rb = gumkaRobocza();
        if (!rb) {
          displayToast(qsTr("Nie ma czego kształtować — najpierw zacznij rysować obiekt"), "warning");
          return false;
        }
        // Z punktem zywym — DOKLADNIE tak, jak liczy podglad. Inaczej
        // zapisaloby sie co innego, niz czlowiek widzial na ekranie.
        const ile = silnikKsztaltow.wskazanych(rb, true);
        const trzeba = silnikKsztaltow.potrzebaPunktow(nazwa);
        if (!(promien > 0) && ile < trzeba) {
          // Przy okregu dopisujemy druga droge, bo inaczej nikt sam nie
          // wpadnie, ze przycisk cos robi po przytrzymaniu.
          const dopisek = nazwa === "okrag" ? qsTr(" — albo przytrzymaj ten przycisk i wpisz promień") : "";
          displayToast(silnikKsztaltow.podpowiedz(nazwa, ile) + qsTr(" — wskazano %1 z %2").arg(ile).arg(trzeba) + dopisek, "warning");
          return false;
        }
        // Gumka przyjmie TYLKO geometrie swojego typu. Okrag na warstwie
        // liniowej wchodzi wiec jako okragla linia, a krzywa na poligonowej
        // domyka sie w pierscien — zamiast odmowy.
        // Ten sam typ, co w podgladzie — inaczej zapisaloby sie co
        // innego, niz czlowiek widzial na ekranie.
        const ksztalt = silnikKsztaltow.naTyp(mainToolbar.zModeluKsztaltu(rb, nazwa, promien > 0 ? promien : 0, true), rb.geometryType); // [WF-FIXED-RECT]
        silnikKsztaltow.powiedz("1-zbudowany typGumki=" + rb.geometryType, ksztalt);
        // PRAWDZIWY ŁUK — liczony TERAZ, z tych samych punktów co łamana.
        //
        // Musi powstać ZANIM `setDataFromGeometry` niżej nadpisze gumkę:
        // po tamtej linijce nie ma w niej już wskazanych punktów, tylko
        // gęsta łamana, i okrąg policzony z jej dwóch pierwszych
        // wierzchołków byłby mikroskopijny.
        //
        // Te same parametry co wyżej, z punktem żywym włącznie — inaczej
        // na ekranie byłby jeden okrąg, a w pliku drugi.
        //
        // Przy edycji geometrii łuku nie ma po co liczyć: edytory czytają
        // z gumki przez `...FromRubberband`, a gumka trzyma punkty.
        let lukDoZapisu = null;
        if (!edycjaGeometrii && silnikKsztaltow.umieLuki(nazwa)) {
          const warstwaLuku = (typeof digitizingFeature !== 'undefined' && digitizingFeature.geometry) ? digitizingFeature.geometry.vectorLayer : null;
          // PUNKT POMIAROWY (25.09.2026) — cztery liczby w jednym miejscu.
          console.log(logLuki, "WorkField/Luki: 1-umie=" + silnikKsztaltow.umieLuki(nazwa) + " edycja=" + edycjaGeometrii + " warstwa=" + (warstwaLuku ? warstwaLuku.name : "BRAK") + " przyjmie=" + silnikKsztaltow.warstwaPrzyjmieLuki(warstwaLuku));
          if (silnikKsztaltow.warstwaPrzyjmieLuki(warstwaLuku)) {
            const kandydat = silnikKsztaltow.zModeluLuk(rb, nazwa, promien > 0 ? promien : 0, true, rb.geometryType);
            silnikKsztaltow.powiedz("2-luk-kandydat", kandydat);
            if (!silnikKsztaltow.pusty(kandydat)) {
              lukDoZapisu = kandydat;
            }
          } else {
            mainToolbar.powiedzRazOLamanej(warstwaLuku);
          }
        }
        console.log(logLuki, "WorkField/Luki: 3-po-liczeniu lukDoZapisu=" + (lukDoZapisu ? "JEST" : "BRAK"));

        // ── OPIS KSZTAŁTU DO ATRYBUTU (25.09.2026, etap 2a) ─────────
        //
        // Splajn o SZEŚCIU punktach sterujących ląduje w pliku jako
        // łamana o 500 wierzchołkach — i tyle samo uchwytów widzi potem
        // edytor. Biłuki zmniejszają to tylko dwukrotnie (zmierzone,
        // `claude/SPLAJNY_pomiar_bilukow.md`), bo GeoPackage nie zna
        // żadnego typu splajnowego: QGIS ma 55 typów geometrii i ani
        // jednego.
        //
        // Geometria musi więc zostać przybliżeniem — ale PARAMETRY mogą
        // leżeć obok, w atrybucie. Wtedy kształt zostaje edytowalny
        // sześcioma punktami, jak „smart object” w CAD-zie.
        //
        // MUSI powstać TUTAJ, przed `setDataFromGeometry` — ta zamienia
        // punkty sterujące na gęstą łamaną i po niej nie ma już czego
        // opisywać. Dokładnie ten sam powód, co przy `lukDoZapisu`.
        //
        // Te same parametry, co przy budowaniu geometrii, z punktem
        // żywym włącznie — inaczej opis mówiłby o innym kształcie niż
        // ten, który poszedł do pliku.
        const opisKsztaltu = edycjaGeometrii
                             ? ""
                             : silnikKsztaltow.opisKsztaltu(rb, nazwa, promien > 0 ? promien : 0, true, rb.geometryType);
        if (silnikKsztaltow.pusty(ksztalt)) {
          displayToast(qsTr("Nie da się zbudować tego kształtu z tych punktów"), "error");
          return false;
        }
        // `setDataFromGeometry` przelicza uklad, zdejmuje zdublowany
        // wierzcholek domykajacy i sam radzi sobie z punktem zywym.
        // [WF-FIXED-RECT] direction, side check, size count — while tapped points still exist
        if (nazwa === "prostokatWymiar" && !edycjaGeometrii)
          mainToolbar.poWstawieniuWymiaru(rb);
        silnikKsztaltow.powiedzOGumce("2-gumka-PRZED", rb);
        rb.setDataFromGeometry(ksztalt, rb.crs);
        silnikKsztaltow.powiedzOGumce("3-gumka-PO-wlozeniu", rb);
        // Rozbrajamy OD RAZU, zanim ktokolwiek zawola fajke.
        rozbrojKsztalt();
        // KSZTALT DO MODELU OBIEKTU, nie tylko do gumki. Przy wlaczonym
        // autozapisie QField utworzyl obiekt juz w trakcie kreslenia,
        // z LAMANEJ, i to jego potem zapisywal.
        // Przy EDYCJI nie ma zadnego rysowanego obiektu do ruszania —
        // ksztalt ma tylko wejsc do gumki, a reszte zrobi edytor.
        if (!edycjaGeometrii && typeof digitizingFeature !== 'undefined' && digitizingFeature.geometry) {
          digitizingFeature.geometry.applyRubberband();
          // ŁUK PODKŁADANY RAZ — i ma tam ZOSTAĆ.
          //
          // Pomiar z 25.09 pokazał, że `asQgsGeometry()` woła się przy
          // jednym kształcie CZTERY razy, a obiekt zapisują dwa OSTATNIE,
          // już po tej funkcji, w drodze zatwierdzenia. Pierwsza wersja
          // podkładała łuk dwa razy i wyrzucała go na końcu — do zapisu
          // docierała łamana.
          //
          // Teraz nadpisanie nie zużywa się przy odczycie: jest ważne
          // dopóki w gumce leży ten sam kształt, i gaśnie samo, gdy
          // liczba wierzchołków się zmieni. Dlatego nie ma tu ani
          // drugiego podłożenia, ani sprzątania na końcu — jedno i
          // drugie było obejściem jednorazowości.
          if (lukDoZapisu) {
            digitizingFeature.geometry.ustawNadpisanie(lukDoZapisu);
          }
          console.log(logLuki, "WorkField/Luki: 4-przed-applyGeometry nadpisanie=" + digitizingFeature.geometry.maNadpisanie());
          digitizingFeature.applyGeometry();
          console.log(logLuki, "WorkField/Luki: 5-po-applyGeometry nadpisanie=" + digitizingFeature.geometry.maNadpisanie());

          // PARAMETRY OBOK GEOMETRII — POPRAWKA z 25.09 wieczorem.
          //
          // Pierwsza wersja wkładała opis TUTAJ i mój własny komunikat
          // mówił „ZAPISANY". Kłamał: `ustawAtrybut` oddaje prawdę już
          // wtedy, gdy warstwa MA takie pole — o zapisie do pliku nie
          // mówi nic. W pliku było `null` we wszystkich wierszach.
          //
          // Dwa niezależne powody, oba widać w `digitizingToolbar.confirm`:
          //
          //  1. Obiekt zapisuje `overlayFeatureFormDrawer.featureModel`,
          //     a NIE `digitizingFeature` — `create()` i `save()` wołane
          //     są na tamtym.
          //  2. Tamten model dostaje `resetAttributes()` TUŻ PRZED
          //     zapisem, więc cokolwiek by się w nim wcześniej położyło,
          //     i tak by znikło.
          //
          // Dlatego opis tylko ODKŁADAMY. Wkłada go `wlozOpisKsztaltu()`
          // po każdym `resetAttributes()` — w jedynym miejscu, w którym
          // wartość dożyje do zapisu.
          mainWindow.opisKsztaltuDoOdlozenia = opisKsztaltu;
          if (opisKsztaltu !== "") {
            console.log(logLuki, "WorkField/Luki: 5a-opis odlozony, dlugosc=" + opisKsztaltu.length);
          }
          if (typeof overlayFeatureFormDrawer !== 'undefined' && overlayFeatureFormDrawer.featureModel) {
            overlayFeatureFormDrawer.featureModel.geometry = digitizingFeature.geometry;
            overlayFeatureFormDrawer.featureModel.applyGeometry();
          }
          console.log(logLuki, "WorkField/Luki: 6-koniec-wlozKsztalt nadpisanie=" + digitizingFeature.geometry.maNadpisanie() + " — dalej idzie zatwierdzenie");
        }
        return true;
      }

      function ksztaltNaMape(nazwa, etykieta, promien) {
        if (!wlozKsztalt(nazwa, promien)) {
          return;
        }
        // I OD RAZU KONCZYMY OBIEKT — tak samo, jak robi to narzedzie
        // ksztaltu w QGIS-ie. Bez tego aplikacja zostawala w trybie
        // kreslenia, wiec kazde kolejne tapniecie dokladalo zwykly
        // odcinek do gotowego juz ksztaltu.
        silnikKsztaltow.powiedzOGumce("4-gumka-przed-confirm", digitizingRubberband.model);
        // Przy edycji obiekt konczy FAJKA EDYTORA, nie ta od rysowania.
        // Ksztalt siedzi juz w gumce, wiec edytor przeczyta go sam.
        if (edycjaGeometrii) {
          displayToast(qsTr("%1 gotowy — zatwierdź fajką edytora").arg(etykieta));
          return;
        }
        if (typeof digitizingToolbar !== 'undefined' && digitizingToolbar.confirm) {
          digitizingToolbar.confirm();
          silnikKsztaltow.powiedzOGumce("5-gumka-PO-confirm", digitizingRubberband.model);
          return;
        }
        displayToast(qsTr("%1 gotowy — zatwierdź fajką albo cofnij").arg(etykieta));
      }

      QfToolButtonDrawer {
        objectName: "digitizingDrawer"
        name: "digitizingDrawer"
        round: true
        // WorkField 23.08.2026 — rozwija sie W PRAWO, nie w dol. Pasek stoi
        // przy lewej krawedzi pod hamburgerem; rozwiniety w dol zachodzil na
        // przyciski GNSS w lewym dolnym rogu. W prawo idzie w pustke mapy.
        direction: QfToolButtonDrawer.Direction.Right
        bgcolor: QfTheme.toolButtonBackgroundColor
        iconSource: QfTheme.getThemeVectorIcon('ic_digitizing_settings_black_24dp')
        // Nie szerzej niz ekran — inaczej ostatnie przyciski wyjezdzaja
        // poza niego i nie da sie do nich dojsc. Reszte zalatwia
        // przewijanie `ListView` w srodku szuflady.
        maxSize: mainWindow.width - mainWindow.sceneLeftMargin - 12
        iconColor: QfTheme.toolButtonColor
        spacing: 4
        visible: stateMachine.state === "digitize" && dashBoard.activeLayer && dashBoard.activeLayer.isValid && (dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Polygon || dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Line || dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Point)

        QfToolButton {
          id: cogoButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          state: digitizingToolbar.cogoEnabled ? "On" : "Off"
          iconSource: QfTheme.getThemeVectorIcon("ic_cogo_white_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

          states: [
            State {

              name: "Off"
              PropertyChanges {
                target: cogoButton
                iconColor: QfTheme.toolButtonColor
                bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
              }
            },
            State {
              name: "On"
              PropertyChanges {
                target: cogoButton
                iconColor: "#39ff14"
                bgcolor: QfTheme.toolButtonBackgroundColor
              }
            }
          ]

          onClicked: {
            digitizingToolbar.cogoEnabled = !digitizingToolbar.cogoEnabled;
            displayToast(digitizingToolbar.cogoEnabled ? qsTr("COGO digitizing turned on") : qsTr("COGO digitizing turned off"));
          }
        }

        QfToolButton {
          id: snappingButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          state: qgisProject && qgisProject.snappingConfig.enabled ? "On" : "Off"
          iconSource: QfTheme.getThemeVectorIcon("ic_snapping_white_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

          states: [
            State {

              name: "Off"
              PropertyChanges {
                target: snappingButton
                iconColor: QfTheme.toolButtonColor
                bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
              }
            },
            State {
              name: "On"
              PropertyChanges {
                target: snappingButton
                iconColor: "#39ff14"
                bgcolor: QfTheme.toolButtonBackgroundColor
              }
            }
          ]

          onClicked: {
            var snappingConfig = qgisProject.snappingConfig;
            snappingConfig.enabled = !snappingConfig.enabled;
            qgisProject.snappingConfig = snappingConfig;
            projectInfo.snappingEnabled = snappingConfig.enabled;
            displayToast(snappingConfig.enabled ? qsTr("Snapping turned on") : qsTr("Snapping turned off"));
          }
        }

        QfToolButton {
          id: topologyButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          state: qgisProject && qgisProject.topologicalEditing ? "On" : "Off"
          iconSource: QfTheme.getThemeVectorIcon("ic_topology_white_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

          states: [
            State {

              name: "Off"
              PropertyChanges {
                target: topologyButton
                iconColor: QfTheme.toolButtonColor
                bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
              }
            },
            State {
              name: "On"
              PropertyChanges {
                target: topologyButton
                iconColor: "#39ff14"
                bgcolor: QfTheme.toolButtonBackgroundColor
              }
            }
          ]

          onClicked: {
            qgisProject.topologicalEditing = !qgisProject.topologicalEditing;
            if (qgisProject.topologicalEditing) {
              // WorkField 26.08.2026 — samo „turned on" kosztowało dzień terenu.
              //
              // 24.08 przełącznik wciśnięty jednym tapnięciem, 25.08 zniszczone
              // obrysy pięciu płatów: przy VertexMove wszystkie wierzchołki
              // znalezione w promieniu lądują w JEDNYM punkcie
              // (qffeaturemodel.cpp:1489), więc mały obiekt zwija się do zera.
              //
              // Dwie rzeczy, które wprowadziły w błąd, mówimy WPROST: nazwa
              // sugeruje pilnowanie wspólnych granic, a zakres — że działa
              // tylko przy poprawianiu. Ani jedno, ani drugie.
              // QML nie skleja sąsiednich literałów jak C++ — trzeba jawnego +.
              displayToast(qsTr("Edycja topologiczna WŁĄCZONA — przy małych obiektach zlepia sąsiednie wierzchołki w jeden punkt. Działa też przy TWORZENIU, nie tylko przy poprawianiu."), "warning");
            } else {
              displayToast(qsTr("Edycja topologiczna wyłączona"));
            }
          }
        }

        // WorkField 17.09.2026 — unikanie nakladania obok topologii.
        QfToolButton {
          id: nakladanieButton

          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true

          // Tryb czytamy przy KAZDEJ zmianie projektu — wlasciwosc siedzi
          // w `Digitizing/AvoidIntersectionsMode`, nie w `snappingConfig`.
          property int tryb: 0

          // `setAvoidIntersectionsMode()` zmienia tryb w obiekcie projektu,
          // ale NIE zapisuje go do wlasciwosci `Digitizing/...` — czytanie
          // stamtad dawalo stan sprzed zmiany i przycisk nie gasl.
          // Przy wczytaniu projektu bierzemy stan ze `stanProjektu`, potem
          // pilnujemy go sami.
          function odswiez() {
            if (!qgisProject || typeof NarzedziaProjektu === "undefined") {
              tryb = 0;
              return;
            }
            try {
              const st = mainWindow.wfProjectState(); // [WF-STATE-ONCE]
              tryb = (st && st.pomiar && st.pomiar.unikanieNakladania) ? 1 : 0;
            } catch (e) {
              tryb = 0;
            }
          }

          Component.onCompleted: odswiez()

          Connections {
            target: iface
            function onLoadProjectEnded(path, name) {
              if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached main-1"); // [WF-TIME]
              nakladanieButton.odswiez();
            }
          }

          state: tryb > 0 ? "On" : "Off"
          iconSource: QfTheme.getThemeVectorIcon("ic_cogo_intersection_circles_white_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

          states: [
            State {
              name: "Off"
              PropertyChanges {
                target: nakladanieButton
                iconColor: QfTheme.toolButtonColor
                bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
              }
            },
            State {
              name: "On"
              PropertyChanges {
                target: nakladanieButton
                iconColor: "#39ff14"
                bgcolor: QfTheme.toolButtonBackgroundColor
              }
            }
          ]

          onClicked: {
            // Tryb 1 = warstwa aktywna. To ta, na ktorej sie rysuje — tryb 2
            // (lista warstw) ustawia sie w wyposazeniu, gdy trzeba pilnowac
            // kilku warstw naraz.
            const nowy = nakladanieButton.tryb > 0 ? 0 : 1;
            NarzedziaProjektu.unikajNakladania(qgisProject, nowy, []);
            // Stan u siebie, bez ponownego odczytu — zapis zadzialal.
            nakladanieButton.tryb = nowy;
            displayToast(nowy > 0
                         ? qsTr("Unikanie nakładania WŁĄCZONE — nowy obrys zostanie docięty do sąsiadów z warstwy aktywnej. Przy domykaniu płatu pomaga, przy warstwie nakładającej się celowo przeszkadza.")
                         : qsTr("Unikanie nakładania wyłączone"),
                         nowy > 0 ? "warning" : "info");
          }
        }

        QfToolButton {
          id: freehandButton
          width: visible ? QfTheme.toolButtonSize * 5 / 6 : 0
          height: visible ? QfTheme.toolButtonSize * 5 / 6 : 0
          padding: 2
          round: true
          visible: hoverHandler.hasBeenHovered && !(positionSource.active && coordinateLocator.positionLocked) && stateMachine.state === "digitize" && ((digitizingToolbar.geometryRequested && digitizingToolbar.geometryRequestedLayer && digitizingToolbar.geometryRequestedLayer.isValid && (digitizingToolbar.geometryRequestedLayer.geometryType() === Qgis.GeometryType.Polygon || digitizingToolbar.geometryRequestedLayer.geometryType() === Qgis.GeometryType.Line)) || (!digitizingToolbar.geometryRequested && dashBoard.activeLayer && dashBoard.activeLayer.isValid && (dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Polygon || dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Line)))
          iconSource: QfTheme.getThemeVectorIcon("ic_freehand_white_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

          property bool freehandDigitizing: false
          state: freehandDigitizing ? "On" : "Off"

          states: [
            State {
              name: "Off"
              PropertyChanges {
                target: freehandButton
                iconColor: QfTheme.toolButtonColor
                bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
              }
            },
            State {
              name: "On"
              PropertyChanges {
                target: freehandButton
                iconColor: "#39ff14"
                bgcolor: QfTheme.toolButtonBackgroundColor
              }
            }
          ]

          onClicked: {
            freehandDigitizing = !freehandDigitizing;
            if (freehandDigitizing && positioningSettings.positioningCoordinateLock) {
              positioningSettings.positioningCoordinateLock = false;
            }
            displayToast(freehandDigitizing ? qsTr("Freehand digitizing turned on") : qsTr("Freehand digitizing turned off"));
            settings.setValue("/QField/Digitizing/FreehandActive", freehandDigitizing);
          }

          Component.onCompleted: {
            freehandDigitizing = settings.valueBool("/QField/Digitizing/FreehandActive", false);
          }
        }

        // --- ksztalty: prostokat, okrag, krzywa (23.09.2026) ---
        QfToolButton {
          id: ksztaltProstokatButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          // Uzbrojony ksztalt swieci jak wlaczone przyciaganie — to
          // jedyny sposob, zeby bylo widac, ktory tryb chodzi.
          iconSource: QfTheme.getThemeVectorIcon("wfg_prostokat")
          // [WF-SHAPE-VARIANTS] lit for every rectangle variant; tap = last variant / off
          iconColor: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "prostokat" ? "#39ff14" : QfTheme.toolButtonColor
          bgcolor: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "prostokat" ? QfTheme.toolButtonBackgroundColor : QfTheme.toolButtonBackgroundSemiOpaqueColor
          bottomRightIndicatorText: mainToolbar.trybKsztaltu === "prostokatWymiar" ? mainToolbar.wymiarEtykieta : ""

          onClicked: mainToolbar.wybierzGrupe("prostokat")
          onPressAndHold: oknoWymiaru.open()

          // [WF-SHAPE-VARIANTS] "▾" — this figure has a list of variants. Tap on it:
          // the figure is armed and its list unfolded (also when it was folded).
          Rectangle {
            width: 18
            height: 12
            radius: 6
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -1
            color: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "prostokat" ? "#39ff14" : QfTheme.mainColor

            Text {
              anchors.centerIn: parent
              text: "▾"
              font.pixelSize: 11
              font.bold: true
              color: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "prostokat" ? "black" : "white"
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -6
              onClicked: {
                if (mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) !== "prostokat")
                  mainToolbar.wybierzGrupe("prostokat");
                panelWariantow.zwiniete = false;
                settings.setValue('WorkField/wariantyZwiniete', false);
              }
            }
          }
        }

        // [WF-SHAPE-VARIANTS] The fixed-size rectangle is a variant of the rectangle
        // (list under its button) — no separate button any more.

        QfToolButton {
          id: ksztaltOkragButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          // Uzbrojony ksztalt swieci jak wlaczone przyciaganie — to
          // jedyny sposob, zeby bylo widac, ktory tryb chodzi.
          iconSource: QfTheme.getThemeVectorIcon("wfg_okrag")
          iconColor: mainToolbar.trybKsztaltu === "okrag" ? "#39ff14" : QfTheme.toolButtonColor
          bgcolor: mainToolbar.trybKsztaltu === "okrag" ? QfTheme.toolButtonBackgroundColor : QfTheme.toolButtonBackgroundSemiOpaqueColor

          onClicked: mainToolbar.wybierzGrupe("okrag") // [WF-SHAPE-VARIANTS]

          // [WF-SHAPE-VARIANTS] "▾" — this figure has a list of variants. Tap on it:
          // the figure is armed and its list unfolded (also when it was folded).
          Rectangle {
            width: 18
            height: 12
            radius: 6
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -1
            color: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "okrag" ? "#39ff14" : QfTheme.mainColor

            Text {
              anchors.centerIn: parent
              text: "▾"
              font.pixelSize: 11
              font.bold: true
              color: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "okrag" ? "black" : "white"
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -6
              onClicked: {
                if (mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) !== "okrag")
                  mainToolbar.wybierzGrupe("okrag");
                panelWariantow.zwiniete = false;
                settings.setValue('WorkField/wariantyZwiniete', false);
              }
            }
          }
          onPressAndHold: mainToolbar.otworzPromien()
        }

        QfToolButton {
          id: ksztaltKrzywaButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          // Uzbrojony ksztalt swieci jak wlaczone przyciaganie — to
          // jedyny sposob, zeby bylo widac, ktory tryb chodzi.
          iconSource: QfTheme.getThemeVectorIcon("wfg_krzywa")
          iconColor: mainToolbar.trybKsztaltu === "krzywa" ? "#39ff14" : QfTheme.toolButtonColor
          bgcolor: mainToolbar.trybKsztaltu === "krzywa" ? QfTheme.toolButtonBackgroundColor : QfTheme.toolButtonBackgroundSemiOpaqueColor

          onClicked: mainToolbar.wybierzGrupe("krzywa") // [WF-SHAPE-VARIANTS]

          // [WF-SHAPE-VARIANTS] "▾" — this figure has a list of variants. Tap on it:
          // the figure is armed and its list unfolded (also when it was folded).
          Rectangle {
            width: 18
            height: 12
            radius: 6
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -1
            color: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "krzywa" ? "#39ff14" : QfTheme.mainColor

            Text {
              anchors.centerIn: parent
              text: "▾"
              font.pixelSize: 11
              font.bold: true
              color: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) === "krzywa" ? "black" : "white"
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -6
              onClicked: {
                if (mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu) !== "krzywa")
                  mainToolbar.wybierzGrupe("krzywa");
                panelWariantow.zwiniete = false;
                settings.setValue('WorkField/wariantyZwiniete', false);
              }
            }
          }
          // Przytrzymanie PRZELACZA rodzaj krzywej. Dymek tylko
          // opisywal — a opis, ktory znika po dwoch sekundach, nie jest
          // do niczego potrzebny w terenie. Ustawienie jest takze
          // w karcie „Teren", ale tam nikt nie pojdzie w polowie obrysu.
          onPressAndHold: {
            const przez = !qfieldSettings.krzywaPrzezPunkty;
            qfieldSettings.krzywaPrzezPunkty = przez;
            settings.setValue('WorkField/krzywaPrzezPunkty', przez);
            mainToolbar.przerysujPodglad();
            displayToast(przez ? qsTr("Krzywa PRZEZ wskazane punkty — trafia w każdy tapnięty") : qsTr("Krzywa gładka — biegnie obok punktów, one ją tylko przyciągają"), "info");
          }
        }

        // --- chmurka rewizyjna (24.09.2026) ---
        //
        // Jak REVCLOUD w AutoCAD-zie: obrys z lancucha polokregow. Rysuje
        // sie to tam, gdzie cos wymaga sprawdzenia, i ma byc widoczne na
        // pierwszy rzut oka jako ADNOTACJA, a nie jako zmierzony obrys.
        QfToolButton {
          id: ksztaltChmurkaButton
          width: QfTheme.toolButtonSize * 5 / 6
          height: QfTheme.toolButtonSize * 5 / 6
          padding: 2
          round: true
          iconSource: QfTheme.getThemeVectorIcon("wfg_chmurka")
          iconColor: mainToolbar.trybKsztaltu === "chmurka" ? "#39ff14" : QfTheme.toolButtonColor
          bgcolor: mainToolbar.trybKsztaltu === "chmurka" ? QfTheme.toolButtonBackgroundColor : QfTheme.toolButtonBackgroundSemiOpaqueColor

          onClicked: mainToolbar.uzbrojKsztalt("chmurka", qsTr("Chmurka"))
          onPressAndHold: displayToast(qsTr("Chmurka: obrysuj miejsce do sprawdzenia. Wielkość ząbków ustawisz w Ustawieniach, w karcie Teren."), "info")
        }

        QfToolButton {
          id: snapToCommonAngleButton

          width: visible ? QfTheme.toolButtonSize * 5 / 6 : 0
          height: visible ? QfTheme.toolButtonSize * 5 / 6 : 0
          round: true
          visible: dashBoard.activeLayer && (dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Polygon || dashBoard.activeLayer.geometryType() === Qgis.GeometryType.Line)
          iconSource: QfTheme.getThemeVectorIcon("ic_common_angle_white_24dp")
          iconColor: QfTheme.toolButtonColor
          bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

          state: qfieldSettings.snapToCommonAngleIsEnabled ? "On" : "Off"

          states: [
            State {
              name: "Off"
              PropertyChanges {
                target: snapToCommonAngleButton
                iconColor: QfTheme.toolButtonColor
                bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
              }
            },
            State {
              name: "On"
              PropertyChanges {
                target: snapToCommonAngleButton
                iconColor: "#39ff14"
                bgcolor: QfTheme.toolButtonBackgroundColor
              }
            }
          ]

          onClicked: {
            qfieldSettings.snapToCommonAngleIsEnabled = !qfieldSettings.snapToCommonAngleIsEnabled;
            displayToast(qfieldSettings.snapToCommonAngleIsEnabled ? qsTr("Snap to %1° angle turned on").arg(qfieldSettings.snapToCommonAngleDegrees) : qsTr("Snap to common angle turned off"));
          }

          onPressAndHold: {
            snapToCommonAngleMenu.popup(parent.x, parent.y);
          }

          Menu {
            id: snapToCommonAngleMenu
            width: QfTheme.menuItemIconlessLeftPadding + Math.max(angles.count * 35, tolorences.count * 55) + 24

            MenuItem {
              text: qsTr("Relative angle")
              font: QfTheme.defaultFont
              height: 48
              leftPadding: QfTheme.menuItemCheckLeftPadding

              checkable: true
              checked: qfieldSettings.snapToCommonAngleIsRelative

              onTriggered: {
                qfieldSettings.snapToCommonAngleIsRelative = !qfieldSettings.snapToCommonAngleIsRelative;
              }
            }

            MenuSeparator {
              width: parent.width
            }

            Text {
              text: qsTr("Snapping to every")
              color: QfTheme.mainTextColor
              font: QfTheme.defaultFont
              leftPadding: QfTheme.menuItemIconlessLeftPadding
            }

            Item {
              width: 1
              height: 8
            }

            ListView {
              id: angles
              height: 35
              anchors {
                left: parent.left
                leftMargin: QfTheme.menuItemIconlessLeftPadding
                rightMargin: 4
              }
              spacing: 3
              orientation: ListView.Horizontal
              model: [10, 15, 30, 45, 90]
              currentIndex: Math.max(model.findIndex(q => q === qfieldSettings.snapToCommonAngleDegrees), 0)
              highlightFollowsCurrentItem: true

              highlight: Rectangle {
                width: 35
                height: parent.height
                color: QfTheme.mainColor
                radius: width / 2
              }

              delegate: Item {
                width: 35
                height: width
                enabled: !selected

                property bool selected: modelData === qfieldSettings.snapToCommonAngleDegrees

                Text {
                  text: qsTr("%1°").arg(modelData)
                  font: parent.selected ? QfTheme.strongTipFont : QfTheme.tipFont
                  anchors.centerIn: parent
                  color: parent.selected ? QfTheme.buttonColor : QfTheme.mainTextColor
                }

                Ripple {
                  clip: true
                  anchors.fill: parent
                  clipRadius: width / 2
                  pressed: angleMouseArea.pressed
                  anchor: parent
                  active: angleMouseArea.pressed
                  color: "#22aaaaaa"
                }

                MouseArea {
                  id: angleMouseArea
                  anchors.fill: parent
                  onClicked: {
                    if (parent.selected) {
                      return;
                    }
                    qfieldSettings.snapToCommonAngleIsEnabled = true;
                    qfieldSettings.snapToCommonAngleDegrees = modelData;
                    displayToast(qsTr("Snap to %1° angle turned on").arg(modelData));
                  }
                }
              }
            }

            Item {
              width: 1
              height: 8
            }

            Text {
              text: qsTr("Snapping tolerance")
              color: QfTheme.mainTextColor
              font: QfTheme.defaultFont
              leftPadding: QfTheme.menuItemIconlessLeftPadding
            }

            Item {
              width: 1
              height: 8
            }

            ListView {
              id: tolorences
              height: 35
              anchors {
                left: parent.left
                leftMargin: QfTheme.menuItemIconlessLeftPadding
                rightMargin: 4
              }
              spacing: 3
              orientation: ListView.Horizontal
              model: [qsTr("Narrow"), qsTr("Normal"), qsTr("Large")]
              highlight: Rectangle {
                width: 35
                height: parent.height
                color: QfTheme.mainColor
                radius: 4
              }
              currentIndex: qfieldSettings.snapToCommonAngleTolerance
              highlightFollowsCurrentItem: true
              delegate: Item {
                id: tolorenceDelegate
                width: (angles.contentWidth) / 3
                height: 35
                enabled: !selected

                property bool selected: index === qfieldSettings.snapToCommonAngleTolerance

                Text {
                  id: tolorenceText
                  text: modelData
                  font: parent.selected ? QfTheme.strongTipFont : QfTheme.tipFont
                  anchors.centerIn: parent
                  color: tolorenceDelegate.selected ? QfTheme.buttonColor : QfTheme.mainTextColor
                  elide: Text.ElideRight
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                }

                Ripple {
                  clip: true
                  anchors.fill: parent
                  clipRadius: 4
                  pressed: tolerancesMouseArea.pressed
                  anchor: parent
                  active: tolerancesMouseArea.pressed
                  color: "#22aaaaaa"
                }

                MouseArea {
                  id: tolerancesMouseArea
                  anchors.fill: parent
                  onClicked: {
                    if (parent.selected) {
                      return;
                    }
                    qfieldSettings.snapToCommonAngleIsEnabled = true;
                    qfieldSettings.snapToCommonAngleTolerance = index;
                    displayToast(qsTr("Snapping tolerance set to %1").arg(modelData));
                  }
                }
              }
            }
          }
        }
      }

      QfToolButton {
        id: elevationProfileButton
        round: true
        visible: stateMachine.state === 'measure'
        iconSource: QfTheme.getThemeVectorIcon("ic_elevation_white_24dp")
        iconColor: QfTheme.toolButtonColor
        bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor

        property bool elevationProfileActive: false
        state: elevationProfileActive ? "On" : "Off"

        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: elevationProfileButton
              iconColor: QfTheme.toolButtonColor
              bgcolor: QfTheme.toolButtonBackgroundSemiOpaqueColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: elevationProfileButton
              iconColor: "#39ff14"
              bgcolor: QfTheme.toolButtonBackgroundColor
            }
          }
        ]

        onClicked: {
          elevationProfileActive = !elevationProfileActive;

          // Draw an elevation profile if we have enough points to do so
          if (digitizingToolbar.rubberbandModel.vertexCount > 2) {
            // Clear the pre-existing profile to trigger a zoom to full updated profile curve
            informationDrawer.elevationProfile.clear();
            informationDrawer.elevationProfile.profileCurve = QfGeometryUtils.lineFromRubberband(digitizingToolbar.rubberbandModel, informationDrawer.elevationProfile.crs);
            informationDrawer.elevationProfile.refresh();
          }
          settings.setValue("/QField/Measuring/ElevationProfile", elevationProfileActive);
        }

        Component.onCompleted: {
          elevationProfileActive = settings.valueBool("/QField/Measuring/ElevationProfile", false);
        }
      }

      QfToolButtonDrawer {
        name: "3dDrawer"
        round: true
        // jak digitizingDrawer — ten sam pasek, ten sam kierunek
        direction: QfToolButtonDrawer.Direction.Right
        collapsed: false
        bgcolor: QfTheme.toolButtonBackgroundColor
        iconSource: QfTheme.getThemeVectorIcon('ic_3d_settings_white_24dp')
        iconColor: QfTheme.toolButtonColor
        spacing: 4
        visible: stateMachine.state === '3d' && mapCanvas3DLoader.item

        QfToolButton {
          id: extentModeButton
          width: 40
          height: 40
          padding: 2
          round: true
          iconSource: QfTheme.getThemeVectorIcon("ic_move_white_24dp")
          iconColor: checked ? QfTheme.mainColor : QfTheme.toolButtonColor
          bgcolor: checked ? QfTheme.toolButtonBackgroundColor : QfTheme.toolButtonBackgroundSemiOpaqueColor
          checkable: true
          checked: mapCanvas3DLoader.item ? mapCanvas3DLoader.item.extentMode : false

          onClicked: {
            if (mapCanvas3DLoader.item) {
              mapCanvas3DLoader.item.extentMode = !mapCanvas3DLoader.item.extentMode;
            }
          }
        }

        QfToolButton {
          id: eyeDomeLightingModeButton
          width: 40
          height: 40
          padding: 2
          round: true
          iconSource: QfTheme.getThemeVectorIcon("ic_eye_dome_lighting_white_24dp")
          iconColor: checked ? QfTheme.mainColor : QfTheme.toolButtonColor
          bgcolor: checked ? QfTheme.toolButtonBackgroundColor : QfTheme.toolButtonBackgroundSemiOpaqueColor
          checkable: true
          checked: mapCanvas3DLoader.item ? mapCanvas3DLoader.item.eyeDomeLightingMode : false

          onClicked: {
            if (mapCanvas3DLoader.item) {
              mapCanvas3DLoader.item.eyeDomeLightingMode = !mapCanvas3DLoader.item.eyeDomeLightingMode;
              settings.setValue('3d/eyeDomeLightingMode', mapCanvas3DLoader.item.eyeDomeLightingMode);
            }
          }
        }
      }
    }

    BusyIndicator {
      id: busyIndicator
      anchors.left: mainMenuBar.left
      anchors.leftMargin: mainWindow.sceneLeftMargin
      anchors.top: mainToolbar.bottom
      // Bylo `menuButton.width + 10` — hamburger przeniesiony do gornego
      // paska 17.09.2026, wiec bierzemy rozmiar wprost z motywu.
      width: QfTheme.toolButtonSize + 10
      height: width
      running: mapCanvasMap.isRendering || (stateMachine.state === '3d' && mapCanvas3DLoader.item && mapCanvas3DLoader.item.isLoading && !mapCanvas3DLoader.item.isFirstLoad)
    }

    Column {
      id: locationToolbar
      anchors.left: parent.left
      anchors.leftMargin: mainWindow.sceneLeftMargin + 4
      anchors.bottom: parent.bottom
      anchors.bottomMargin: mainWindow.sceneBottomMargin + 96

      spacing: 4

      QfToolButton {
        id: navigationButton
        visible: navigation.isActive && qfieldSettings.enableNavigation
        round: true
        anchors.right: parent.right

        property bool isFollowLocationActive: positionSource.active && gnssButton.followActive && followIncludeDestination
        iconSource: QfTheme.getThemeVectorIcon("ic_navigation_flag_purple_24dp")
        iconColor: isFollowLocationActive ? QfTheme.toolButtonColor : QfTheme.navigationColor
        bgcolor: isFollowLocationActive ? QfTheme.navigationColor : QfTheme.toolButtonBackgroundColor

        /*
        / When set to true, when the map follows the device's current position, the extent
        / will always include the destination marker.
        */
        property bool followIncludeDestination: true

        onClicked: {
          if (positionSource.active && gnssButton.followActive) {
            followIncludeDestination = !followIncludeDestination;
            settings.setValue("/QField/Navigation/FollowIncludeDestination", followIncludeDestination);
            gnssButton.followLocation(true);
          } else {
            mapCanvasMap.jumpTo(navigation.destination, -1, -1, true);
          }
        }

        onPressAndHold: {
          navigationMenu.popup(locationToolbar.x + locationToolbar.width - navigationMenu.width, locationToolbar.y + navigationButton.height - navigationMenu.height);
        }

        Component.onCompleted: {
          followIncludeDestination = settings.valueBool("/QField/Navigation/FollowIncludeDestination", true);
        }
      }

      QfToolButton {
        id: gnssButton
        readonly property bool locked: positionSource.active && positioningSettings.positioningCoordinateLock
        state: !positionSource.active ? "Off" : (locked ? "Locked" : "On")
        visible: positionSource.valid
        round: true

        anchors.right: parent.right

        /*
        / When set to true, the map will follow the device's current position; the map
        / will stop following the position whe the user manually drag the map.
        */
        property bool followActive: false
        /*
        / When set to true, map canvas extent changes will not result in the
        / deactivation of the above followActive mode.
        */
        property bool followActiveSkipExtentChanged: false
        /*
        / When set to true, the map will rotate to match the device's orientation (compass or movement direction based on setting).
        */
        property bool followOrientationActive: followActive && qfieldSettings.enableMapRotation && positioningSettings.positionFollowMode !== QfPositioningSettings.FollowMode.PositionOnly
        /*
        / When set to true, map canvas rotation changes will not result in the
        / deactivation of the above followOrientationActive mode.
        */
        property bool followActiveSkipRotationChanged: false
        /*
        / Used to have hard lock on positions
        / when we are in locked mode, and user pans the map, it will be true and after 5 seconds it will relock on position.
        */
        property bool autoRefollow: false
        states: [
          State {
            name: "Off"
            PropertyChanges {
              target: gnssButton
              iconSource: Theme.getThemeVectorIcon("ic_location_disabled_white_24dp")
              iconColor: Theme.toolButtonColor
              bgcolor: Theme.toolButtonBackgroundColor
            }
          },
          State {
            name: "On"
            PropertyChanges {
              target: gnssButton
              iconSource: trackings.count > 0 ? QfTheme.getThemeVectorIcon("ic_location_tracking_white_24dp") : positionSource.positionInformation && positionSource.positionInformation.latitudeValid ? QfTheme.getThemeVectorIcon("ic_location_valid_white_24dp") : QfTheme.getThemeVectorIcon("ic_location_white_24dp")
              iconColor: followActive ? QfTheme.toolButtonColor : QfTheme.positionColor
              bgcolor: followActive ? QfTheme.positionColor : QfTheme.toolButtonBackgroundColor
            }
          },
          State {
            name: "Locked"
            PropertyChanges {
              target: gnssButton
              iconSource: Theme.getThemeVectorIcon("ic_location_cursor_lock_white_24dp")
              iconColor: Theme.toolButtonColor
              bgcolor: Theme.mainColor
            }
          }
        ]

        onClicked: {
          // Dwa stany: kursor na pozycji GNSS albo kursor odpiety (wskazywanie na mapie).
          // Pozycjonowanie zostaje wlaczone; wylaczyc mozna z menu (dlugie przytrzymanie).
          if (!positionSource.active) {
            positionSource.jumpToPosition = true;
            positioningSettings.positioningActivated = true;
            positioningSettings.positioningCoordinateLock = true;
            displayToast(qsTr("Kursor na pozycji GNSS"));
            return;
          }

          if (!positioningSettings.positioningCoordinateLock) {
            if (!positionSource.projectedPosition.x) {
              displayToast(qsTr("Czekam na pozycję…"));
              return;
            }
            positioningSettings.positioningCoordinateLock = true;
            gnssButton.centerOnPosition();
            displayToast(qsTr("Kursor na pozycji GNSS"));
            return;
          }

          positioningSettings.positioningCoordinateLock = false;
          displayToast(qsTr("Kursor odpięty — wskazuj na mapie"));
        }

        onPressAndHold: {
          gnssMenu.popup(locationToolbar.x + locationToolbar.width - gnssMenu.width, locationToolbar.y + locationToolbar.height - gnssMenu.height);
        }

        // WorkField: kliknięcie ikony lokalizacji wraca z pozycją na środek ekranu
        function centerOnPosition() {
          if (!positionSource.projectedPosition.x)
            return;
          if (stateMachine.state === '3d') {
            gnssButton.jumpToLocation();
            return;
          }
          gnssButton.followActiveSkipExtentChanged = true;
          mapCanvas.mapSettings.setCenter(positionSource.projectedPosition, true);
        }

        property bool jumpedOnce: false

        function jumpToLocation() {
          const is3D = stateMachine.state === '3d';
          if (is3D) {
            const pos3d = mapCanvas3DLoader.item.geoTo3D(positionSource.projectedPosition.x, positionSource.projectedPosition.y);
            if (pos3d === null) {
              return;
            }
          }

          let targetScale = -1;
          if (!jumpedOnce && !is3D) {
            // The scale range and speed range aims at providing an adequate default
            // value for a range of scenarios from people walking to people being driven
            // in trains
            const scaleMin = 9028;
            const scaleMax = 144448;
            const speedMin = 2.57; // meters per second
            const speedMax = 140; // meters per second
            targetScale = scaleMin;
            if (positionSource.positionInformation.speedValid) {
              const speed = positionSource.positionInformation.speed;
              if (speed > speedMax) {
                targetScale = scaleMax;
              } else if (speed < speedMin) {
                targetScale = scaleMin;
              } else {
                const exp = 2;
                const ratio = (Math.pow(speed - speedMin, exp) - 1) / (Math.pow(speedMax - speedMin, exp) - 1);
                targetScale = (scaleMax - scaleMin) * ratio + scaleMin;
              }
            }
            jumpedOnce = true;
          }
          mapCanvasMap.jumpToPosition(positionSource, targetScale, -1, true, () => {
            gnssButton.followLocation(true);
            // Apply orientation immediately when follow mode includes orientation
            if (gnssButton.followOrientationActive) {
              gnssButton.followOrientation();
            }
          });
          if (!gnssButton.followActive) {
            mapCanvasMap.freeze('follow');
            gnssButton.followActive = true;
            if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndCompass) {
              displayToast(qsTr("Map canvas follows location and compass orientation"));
            } else if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndDirection) {
              displayToast(qsTr("Map canvas follows location and movement direction"));
            } else {
              displayToast(qsTr("Map canvas follows location"));
            }
          }
        }

        property int followLocationMinScale: 125
        property int followLocationMinMargin: 60
        property int followLocationScreenFraction: settings ? settings.value("/QField/Positioning/FollowScreenFraction", 5) : 5

        function followLocation(forceRecenter) {
          if (navigation.isActive && navigationButton.followIncludeDestination) {
            if (mapCanvas.mapSettings.scale > followLocationMinScale) {
              gnssButton.followActiveSkipExtentChanged = true;
              const points = [positionSource.projectedPosition, navigation.destination];
              mapCanvas.mapSettings.setExtentFromPoints(points, followLocationMinScale, true);
            }
          } else {
            gnssButton.followActiveSkipExtentChanged = true;
            mapCanvas.mapSettings.setCenter(positionSource.projectedPosition, true);
          }
          // WorkField 03.09.2026 — PROG ODSWIEZANIA.
          //
          // Bylo `/ 2`, czyli mapa przerysowywala sie dopiero po przesunieciu
          // o POL EKRANU. Plotno jest przy podazaniu zamrozone
          // (`freeze('follow')`), wiec nie odswieza sie samo — i wygladalo to
          // jak stanie w miejscu: wskaznik sie ruszal, wspolrzedne rosly,
          // podklad stal.
          //
          // Przy inwentaryzacji pol ekranu to kilkadziesiat metrow — czlowiek
          // przechodzi caly plat, zanim mapa drgnie.
          //
          // Domyslnie 10%. Wyzej = rzadsze rysowanie i dluzsza bateria,
          // nizej = mapa nadaza scislej. Ograniczenie 2-50 chroni przed
          // wartoscia, ktora zatrzymalaby mape na dobre.
          const udzialProgu = Math.min(50, Math.max(2, positioningSettings.progOdswiezaniaMapy || 10)) / 100;
          const triggerRecenter = Math.abs(Math.abs(mapCanvasMap.mapCanvasWrapper.scale) - 1) > 0.25 || Math.abs(mapCanvasMap.mapCanvasWrapper.x) > (mainWindow.width * udzialProgu) || Math.abs(mapCanvasMap.mapCanvasWrapper.y) > (mainWindow.height * udzialProgu);
          if (triggerRecenter || forceRecenter) {
            if (positionSource.positionInformation.directionValid) {
              // Prioritize preview quadrants based on movement direction
              const direction = (positionSource.positionInformation.direction + (mapCanvas.mapSettings.rotation + 360)) % 360;
              if (direction >= 337.5 || direction < 22.5) {
                // moving ~north
                mapCanvasMap.previewJobsQuadrants = [1, 2, 0, 5, 3, 8, 6, 7];
              } else if (direction >= 22.5 && direction < 67.5) {
                // moving ~northeast
                mapCanvasMap.previewJobsQuadrants = [2, 5, 1, 8, 0, 7, 3, 6];
              } else if (direction >= 67.5 && direction < 112.5) {
                // moving ~east
                mapCanvasMap.previewJobsQuadrants = [5, 8, 2, 7, 1, 6, 0, 3];
              } else if (direction >= 112.5 && direction < 157.5) {
                // moving ~southeast
                mapCanvasMap.previewJobsQuadrants = [8, 7, 5, 6, 2, 3, 1, 0];
              } else if (direction >= 157.5 && direction < 202.5) {
                // moving ~south
                mapCanvasMap.previewJobsQuadrants = [7, 8, 6, 5, 3, 2, 0, 1];
              } else if (direction >= 202.5 && direction < 247.5) {
                // moving ~southwest
                mapCanvasMap.previewJobsQuadrants = [6, 7, 3, 8, 0, 5, 1, 2];
              } else if (direction >= 247.5 && direction < 292.5) {
                // moving ~west
                mapCanvasMap.previewJobsQuadrants = [3, 6, 0, 7, 1, 8, 2, 5];
              } else if (direction >= 292.5 && direction < 337.5) {
                // moving ~northwest
                mapCanvasMap.previewJobsQuadrants = [0, 1, 3, 2, 6, 5, 7, 8];
              }
            }
            mapCanvasMap.refresh(true);
          }
        }

        function followOrientation() {
          if (!gnssButton.followOrientationActive) {
            return;
          }
          let targetRotation;
          if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndCompass) {
            // Follow compass orientation
            if (isNaN(positionSource.orientation)) {
              return;
            }
            targetRotation = -positionSource.orientation;
          } else if (positioningSettings.positionFollowMode === QfPositioningSettings.FollowMode.PositionAndDirection) {
            // Follow movement direction
            if (!positionSource.positionInformation || !positionSource.positionInformation.directionValid) {
              return;
            }
            targetRotation = -positionSource.positionInformation.direction;
          } else {
            return;
          }
          if (Math.abs(targetRotation - mapCanvas.mapSettings.rotation) >= 2) {
            mapCanvas.mapSettings.rotation = targetRotation;
            gnssButton.followActiveSkipRotationChanged = true;
            const triggerRefresh = Math.abs(mapCanvasMap.mapCanvasWrapper.rotation) > 60;
            if (triggerRefresh) {
              mapCanvasMap.refresh(true);
            }
          }
        }

        QfBadge {
          alignment: QfBadge.Alignment.TopRight
          width: gnssButton.width / 4
          topMargin: gnssButton.width / 24
          rightMargin: gnssButton.width / 24
          visible: positioningSettings.accuracyIndicator && gnssButton.state === "On" && positionSource.positionInformation.accuracyQuality != QfGnssPositionInformation.AccuracyUndetermined
          color: {
            if (!positionSource.positionInformation || !positionSource.positionInformation.haccValid)
              return QfTheme.accuracyBad;
            switch (positionSource.positionInformation.accuracyQuality) {
            case QfGnssPositionInformation.AccuracyExcellent:
              return QfTheme.accuracyExcellent;
            case QfGnssPositionInformation.AccuracyOk:
              return QfTheme.accuracyTolerated;
            case QfGnssPositionInformation.AccuracyBad:
            case QfGnssPositionInformation.AccuracyUndetermined:
            default:
              return QfTheme.accuracyBad;
            }
          }
        }
      }

      Connections {
        target: mapCanvas.mapSettings

        function onExtentChanged() {
          if (mapCanvasMap.jumping) {
            return;
          }
          if (gnssButton.followActive) {
            if (gnssButton.followActiveSkipExtentChanged) {
              gnssButton.followActiveSkipExtentChanged = false;
              return;
            }
            mapCanvasMap.unfreeze('follow');
            gnssButton.followActive = false;
            if (gnssButton.autoRefollow) {
              showAutoLockToast();
            }
          } else if (gnssButton.autoRefollow) {
            showAutoLockToast();
          }
        }

        function onRotationChanged() {
          if (mapCanvasMap.jumping) {
            return;
          }
          if (gnssButton.followActive) {
            if (gnssButton.followOrientationActive && gnssButton.followActiveSkipRotationChanged) {
              gnssButton.followActiveSkipRotationChanged = false;
              return;
            }
            mapCanvasMap.unfreeze('follow');
            gnssButton.followActive = false;
            if (gnssButton.autoRefollow) {
              showAutoLockToast();
            }
          } else if (gnssButton.autoRefollow) {
            showAutoLockToast();
          }
        }

        function onOutputSizeChanged() {
          if (gnssButton.followActive) {
            mapCanvasMap.refresh(true);
          }
        }
      }
    }

    Column {
      id: digitizingToolbarContainer
      anchors.right: parent.right
      anchors.rightMargin: mainWindow.sceneRightMargin + 4
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 4

      spacing: 4

      QfDigitizingToolbar {
        id: digitizingToolbar

        property bool digitizingAllowed: dashBoard.activeLayer && !dashBoard.activeLayer.readOnly && !QfLayerUtils.isFeatureAdditionLocked(dashBoard.activeLayer) && (projectInfo.editRights || projectInfo.insertRights)
        property string previousStateMachineState: ''

        stateVisible: !screenLocker.enabled && (!positioningSettings.geofencingPreventDigitizingDuringAlert || !geofencer.isAlerting) && ((stateMachine.state === "digitize" && digitizingAllowed && !geometryEditorsToolbar.stateVisible && !moveFeaturesToolbar.stateVisible && !rotateFeaturesToolbar.stateVisible) || stateMachine.state === 'measure' || (stateMachine.state === "digitize" && digitizingToolbar.geometryRequested))
        rubberbandModel: currentRubberband ? currentRubberband.model : null
        mapSettings: mapCanvas.mapSettings
        showConfirmButton: stateMachine.state === "digitize"
        onePointShape: mainToolbar.trybKsztaltu === "prostokatWymiar" // [WF-FIXED-RECT]
        screenHovering: mapCanvasMap.hovered

        cogoOperationSettings: informationDrawer.cogoOperationSettings

        digitizingLogger.type: stateMachine.state === 'measure' ? '' : 'add'

        QfFeatureModel {
          id: digitizingFeature
          project: qgisProject
          onGeometriaZniszczona: (powod, opis, bok) => dialogGeometrii.pokaz(powod, opis, bok)
          currentLayer: digitizingToolbar.geometryRequested ? digitizingToolbar.geometryRequestedLayer : dashBoard.activeLayer
          appExpressionContextScopesGenerator: appScopesGenerator
          topSnappingResult: coordinateLocator.topSnappingResult
          geometry: QfGeometry {
            id: digitizingGeometry
            rubberbandModel: digitizingRubberband.model
            vectorLayer: digitizingToolbar.geometryRequested ? digitizingToolbar.geometryRequestedLayer : dashBoard.activeLayer
          }
        }

        onVertexCountChanged: {
          if (stateMachine.state === 'measure' && elevationProfileButton.elevationProfileActive) {
            if (rubberbandModel.vertexCount > 2) {
              // Clear the pre-existing profile to trigger a zoom to full updated profile curve
              informationDrawer.elevationProfile.clear();
              informationDrawer.elevationProfile.profileCurve = QfGeometryUtils.lineFromRubberband(rubberbandModel, informationDrawer.elevationProfile.crs);
              informationDrawer.elevationProfile.refresh();
            }
          } else if (qfieldSettings.autoSave && stateMachine.state === "digitize") {
            if (digitizingToolbar.geometryValid) {
              if (digitizingRubberband.model.geometryType === Qgis.GeometryType.Null) {
                digitizingRubberband.model.reset();
              } else {
                digitizingFeature.geometry.applyRubberband();
                digitizingFeature.applyGeometry();
              }
              if (!overlayFeatureFormDrawer.featureForm.featureCreated) {
                overlayFeatureFormDrawer.featureModel.geometry = digitizingFeature.geometry;
                overlayFeatureFormDrawer.featureModel.applyGeometry();
                overlayFeatureFormDrawer.featureModel.resetAttributes();
                // Opis kształtu wchodzi PO zerowaniu atrybutów — przed nim
                // zniknąłby razem z resztą. Jednorazowo, patrz
                // `wlozOpisKsztaltu` w oknie głównym.
                mainWindow.wlozOpisKsztaltu(overlayFeatureFormDrawer.featureModel);
                if (overlayFeatureFormDrawer.featureForm.model.constraintsHardValid && !overlayFeatureFormDrawer.featureForm.featureAdditionLocked) {
                  // when the constrainst are fulfilled
                  // indirect action, no need to check for success and display a toast, the log is enough
                  overlayFeatureFormDrawer.featureForm.featureCreated = overlayFeatureFormDrawer.featureForm.create();
                }
              } else {
                // indirect action, no need to check for success and display a toast, the log is enough
                overlayFeatureFormDrawer.featureModel.geometry = digitizingFeature.geometry;
                overlayFeatureFormDrawer.featureModel.applyGeometry();
                overlayFeatureFormDrawer.featureForm.save();
              }
            } else {
              if (overlayFeatureFormDrawer.featureForm.featureCreated) {
                // delete the feature when the geometry gets invalid again
                // indirect action, no need to check for success and display a toast, the log is enough
                overlayFeatureFormDrawer.featureForm.featureCreated = !overlayFeatureFormDrawer.featureForm.deleteFeature();
              }
            }
          }
        }

        onCancel: {
          quickCaptureBar.abortGeometryCapture();
          coordinateLocator.sourceLocation = undefined;
          if (stateMachine.state === 'measure' && elevationProfileButton.elevationProfileActive) {
            informationDrawer.elevationProfile.clear();
            informationDrawer.elevationProfile.refresh();
          } else {
            if (geometryRequested) {
              if (overlayFeatureFormDrawer.isAdding) {
                overlayFeatureFormDrawer.open();
              }
              geometryRequested = false;
            }
          }
          if (dashBoard.shouldReturnHome) {
            openWelcomeScreen();
          }
        }

        onConfirmed: {
          // FAJKA ZATWIERDZA KSZTALT.
          //
          // Gdy tryb ksztaltu jest uzbrojony, to wlasnie fajka go domyka.
          // Wczesniej trzeba bylo tapnac drugi raz w przycisk ksztaltu —
          // wymyslone przeze mnie i ogloszone w dymku, ktory znika po
          // dwoch sekundach. Nikt tak nie robil: czlowiek widzial podglad
          // ksztaltu na mapie i konczyl obiekt fajka, jak zawsze, a do
          // pliku szla robocza lamana.
          //
          // Wkladamy ksztalt do gumki TERAZ, przed wszystkim innym, zeby
          // dalej plynela juz zwykla droga QFielda. `wlozKsztalt` sama
          // rozbraja tryb, wiec nie wejdziemy tu drugi raz.
          if (mainToolbar.trybKsztaltu !== "") {
            if (!mainToolbar.wlozKsztalt(mainToolbar.trybKsztaltu, 0)) {
              // Nie da sie zbudowac — ale zapisu NIE blokujemy. Czlowiek
              // tapnal fajke, czyli konczy obiekt; dymek juz mu powiedzial,
              // czego zabraklo. Gasimy tylko podglad.
              mainToolbar.rozbrojKsztalt();
            }
          }
          // WorkField: przeplyw "najpierw zdjecie, potem geometria" - obiekt
          // ze zdjeciem sklada pasek szybkiego zapisu, rdzen oddaje mu pole
          if (!geometryRequested && quickCaptureBar.pendingGeomPhoto !== "" && quickCaptureBar.finishGeometryCapture(digitizingFeature)) {
            coordinateLocator.flash();
            digitizingRubberband.model.reset();
            coordinateLocator.sourceLocation = undefined;
            return;
          }
          if (geometryRequested) {
            if (overlayFeatureFormDrawer.isAdding) {
              overlayFeatureFormDrawer.open();
            }
            coordinateLocator.flash();
            digitizingFeature.geometry.applyRubberband();
            geometryRequestedItem.requestedGeometryReceived(digitizingFeature.geometry);
            digitizingRubberband.model.reset();
            geometryRequested = false;
            coordinateLocator.sourceLocation = undefined;
            return;
          }
          if (digitizingRubberband.model.geometryType === Qgis.GeometryType.Null) {
            digitizingRubberband.model.reset();
            digitizingRubberband.model.frozen = digitizingToolbar.cogoEnabled;
          } else {
            coordinateLocator.flash();
            digitizingFeature.geometry.applyRubberband();
            digitizingFeature.applyGeometry();
            digitizingRubberband.model.frozen = true;
            digitizingFeature.updateRubberband();
          }
          if (!digitizingFeature.suppressFeatureForm()) {
            overlayFeatureFormDrawer.featureModel.geometry = digitizingFeature.geometry;
            overlayFeatureFormDrawer.featureModel.applyGeometry();
            overlayFeatureFormDrawer.featureModel.resetAttributes();
            // Opis kształtu wchodzi PO zerowaniu atrybutów — przed nim
            // zniknąłby razem z resztą. Jednorazowo, patrz
            // `wlozOpisKsztaltu` w oknie głównym.
            mainWindow.wlozOpisKsztaltu(overlayFeatureFormDrawer.featureModel);
            overlayFeatureFormDrawer.open();
            overlayFeatureFormDrawer.state = "Add";
          } else {
            if (!overlayFeatureFormDrawer.featureForm.featureCreated) {
              overlayFeatureFormDrawer.featureModel.geometry = digitizingFeature.geometry;
              overlayFeatureFormDrawer.featureModel.applyGeometry();
              overlayFeatureFormDrawer.featureModel.resetAttributes();
              // Opis kształtu wchodzi PO zerowaniu atrybutów — przed nim
              // zniknąłby razem z resztą. Jednorazowo, patrz
              // `wlozOpisKsztaltu` w oknie głównym.
              mainWindow.wlozOpisKsztaltu(overlayFeatureFormDrawer.featureModel);
              if (!overlayFeatureFormDrawer.featureForm.featureAdditionLocked) {
                if (!overlayFeatureFormDrawer.featureModel.create()) {
                  displayToast(qsTr("Failed to create feature"), 'error');
                }
              } else {
                displayToast(qsTr("Failed to create feature due to feature addition permission disabled"), 'warning');
              }
            } else {
              if (!overlayFeatureFormDrawer.featureModel.save()) {
                displayToast(qsTr("Failed to save feature"), 'error');
              }
            }
            digitizingRubberband.model.reset();
            digitizingRubberband.model.frozen = digitizingToolbar.cogoEnabled;
            digitizingFeature.resetFeature();
          }
          coordinateLocator.sourceLocation = undefined;
        }

        onGeometryRequestedChanged: {
          if (geometryRequested) {
            digitizingRubberband.model.reset();
            previousStateMachineState = stateMachine.state;
            stateMachine.state = "digitize";
          } else {
            stateMachine.state = previousStateMachineState;
          }
        }

        onRequestJumpToPoint: function (center, scale, handleMargins) {
          mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
        }

        onRequestPosition: function (item, fromCoordinateLocator) {
          if (fromCoordinateLocator) {
            item.requestedPositionReceived(coordinateLocator.currentCoordinate, undefined);
          } else {
            if (!positionSource.active) {
              displayToast(qsTr("Enable positioning service to get points at your location"));
              item.requestedPositionReceived(QfGeometryUtils.emptyPoint(), undefined);
            } else if (!positionSource.positionInformation.latitudeValid) {
              displayToast(qsTr("Positioning service has not yet received a valid location"));
              item.requestedPositionReceived(QfGeometryUtils.emptyPoint(), undefined);
            } else {
              item.requestedPositionReceived(positionSource.projectedPosition, positionSource.positionInformation);
            }
          }
        }
      }

      QfGeometryEditorsToolbar {
        id: geometryEditorsToolbar

        featureModel: geometryEditingFeature
        mapSettings: mapCanvas.mapSettings
        editorRubberbandModel: geometryEditorsRubberband.model
        editorRenderer: geometryEditorRenderer
        screenHovering: mapCanvasMap.hovered

        stateVisible: !screenLocker.enabled && (stateMachine.state === "digitize" && geometryEditingVertexModel.vertexCount > 0)

        onRequestJumpToPoint: function (center, scale, handleMargins) {
          mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
        }
      }

      QfConfirmationToolbar {
        id: moveFeaturesToolbar

        property bool moveFeaturesRequested: false
        property var startPoint: undefined // QgsPoint or undefined
        property var endPoint: undefined // QgsPoint or undefined
        signal moveConfirmed
        signal moveCanceled

        stateVisible: moveFeaturesRequested

        onConfirm: {
          endPoint = stateMachine.state === "digitize" ? coordinateLocator.currentCoordinate : mapCanvas.mapSettings.getCenter(true);
          moveFeaturesRequested = false;
          moveConfirmed();
        }

        onCancel: {
          startPoint = undefined;
          endPoint = undefined;
          moveFeaturesRequested = false;
          moveCanceled();
        }

        function initializeMoveFeatures() {
          moveFeaturesRequested = true;
          if (featureListForm && featureListForm.selection.model.selectedCount === 1) {
            featureListForm.extentController.zoomToSelected();
            let centroid = QfGeometryUtils.reprojectPoint(QfGeometryUtils.boundingBox(featureListForm.selection.model.selectedFeatures[0].geometry).center, featureListForm.selection.model.selectedLayer.crs, mapCanvas.mapSettings.destinationCrs);
            centroid = QfGeometryUtils.point(centroid.x, centroid.y);
            startPoint = centroid;
          } else {
            startPoint = mapCanvas.mapSettings.getCenter(true);
          }
          moveAndRotateFeaturesHighlight.rotationDegrees = 0;
        }
      }

      QfConfirmationToolbar {
        id: rotateFeaturesToolbar

        property bool rotateFeaturesRequested: false
        property var angle: 0.0

        signal rotateConfirmed
        signal rotateCanceled

        stateVisible: rotateFeaturesRequested

        onConfirm: {
          rotateFeaturesRequested = false;
          angle = moveAndRotateFeaturesHighlight.rotationDegrees;
          rotateConfirmed();
        }
        onCancel: {
          rotateFeaturesRequested = false;
          rotateCanceled();
        }

        function initializeRotateFeatures() {
          rotateFeaturesRequested = true;
          if (featureListForm && featureListForm.selection.model.selectedCount === 1) {
            featureListForm.extentController.zoomToSelected();
          }
          moveAndRotateFeaturesHighlight.rotationDegrees = 0;
        }
      }
    }
  }

  QfLocatorSettings {
    id: locatorSettings
    locatorFiltersModel: locatorItem.locatorFiltersModel

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfPluginManagerSettings {
    id: pluginManagerSettings

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  /**
   * WorkField 22.09.2026 - ekran pierwszego kontaktu.
   *
   * Miejsca, ktore otwiera, dostaje we wlasciwosciach, bo sam nie zna
   * zadnego z tych identyfikatorow - ma sie dac obejrzec osobno, bez
   * calej aplikacji.
   */
  QfJakZaczac {
    id: oknoJakZaczac
    wersjaQGIS: String(Qfield.qgisVersion).split("-")[0]
    szufladaLewa: dashBoard
    szufladaPrawa: dataDrawer
    oknoWtyczek: pluginManagerSettings
    podklady: basemapScreen
    daneWysokosciowe: oknoDaneWysokosciowe
    importCAD: oknoImportuCAD
    georeferencja: oknoGeoreferencji
    ekranPowitalny: welcomeScreen
  }

  /**
   * Wyzwalacz pierwszego uruchomienia. Zwloka 1,2 s, zeby ekran powitalny
   * zdazyl sie ulozyc: okno modalne rzucone w trakcie skladania sceny
   * laduje pod nia albo miga.
   */
  Timer {
    id: wyzwalaczJakZaczac
    interval: 1200
    running: true
    repeat: false
    onTriggered: {
      const pokazane = settings.valueBool('WorkField/jakZaczacPokazane2', false);
      const zawsze = settings.valueBool('WorkField/jakZaczacPokazuj', false);
      if (!pokazane || zawsze) {
        settings.setValue('WorkField/jakZaczacPokazane2', true);
        oknoJakZaczac.open();
      }
    }
  }

  QfMainDrawer {
    id: dashBoard
    objectName: "dashBoard"

    allowActiveLayerChange: !digitizingToolbar.isDigitizing
    allowInteractive: !welcomeScreen.visible && !qfieldSettings.visible && !qfieldCloudScreen.visible && !qfieldLocalDataPickerScreen.visible && !codeReader.visible && !screenLocker.enabled
    mapSettings: mapCanvas.mapSettings

    Component.onCompleted: focusstack.addFocusTaker(this)

    onReturnHome: {
      if (currentRubberband && currentRubberband.model.vertexCount > 1) {
        digitizingToolbar.cancelDialog.open();
        shouldReturnHome = true;
      } else if (!shouldReturnHome) {
        openWelcomeScreen();
        if (stateMachine.state === '3d') {
          mainWindow.close3DView();
        }
      }
    }

    onShowBookmarks: bookmarkList.show()
    onShowPluginManager: pluginManagerSettings.open()
    onPokazJakZaczac: oknoJakZaczac.open()
    onShowSettings: qfieldSettings.visible = true
    onShowMessageLog: messageLog.visible = true
    onLockScreen: screenLocker.enabled = true
    onShowAbout: aboutDialog.visible = true

    onShowMainMenu: p => {
      mainMenu.popup(p.x - mainMenu.width - 2, p.y - 2);
    }

    onShowCloudPopup: {
      qfieldCloudStatus.refresh();
      dashBoard.close();
      qfieldCloudPopup.show();
    }

    onToggleMeasurementTool: {
      if (featureListForm.state === "ProcessingAlgorithmForm") {
        cancelAlgorithmDialog.visible = true;
      } else {
        activateMeasurementMode();
      }
    }

    onToggle3DView: {
      activate3DMode();
    }

    onShowPrintLayouts: p => {
      if (layoutListInstantiator.count > 1) {
        printMenu.popup(p.x, p.y);
      } else {
        mainMenu.close();
        displayToast(qsTr('Printing...'));
        printMenu.printName = layoutListInstantiator.count === 1 ? layoutListInstantiator.model.titleAt(0) : "";
        printMenu.printTimer.restart();
      }
    }

    onShowProjectFolder: {
      dashBoard.close();
      fileBrowser.openPlace("projekt"); // [WF-FILE-BROWSER] was the QField screen
    }

    // If the user clicks the "Return home" button in the middle of digitizing, we will ask if they want to discard their changes.
    // If they press cancel, nothing will happen, but if they press discard, we will discard their digitizing.
    // We will also use `shouldReturnHome` to know that we need to return home as well or not.
    property bool shouldReturnHome: false

    function ensureEditableLayerSelected() {
      var firstEditableLayer = null;
      var activeLayerLocked = false;
      for (var i = 0; i < layerTree.rowCount(); i++) {
        var index = layerTree.index(i, 0);
        if (firstEditableLayer === null) {
          if (layerTree.data(index, QfFlatLayerTreeModel.Type) === QfFlatLayerTreeModel.Layer && layerTree.data(index, QfFlatLayerTreeModel.ReadOnly) === false && layerTree.data(index, QfFlatLayerTreeModel.FeatureAdditionLocked) === false) {
            firstEditableLayer = layerTree.data(index, QfFlatLayerTreeModel.VectorLayerPointer);
          }
        }
        if (activeLayer != null && activeLayer === layerTree.data(index, QfFlatLayerTreeModel.VectorLayerPointer)) {
          if (layerTree.data(index, QfFlatLayerTreeModel.ReadOnly) === true || layerTree.data(index, QfFlatLayerTreeModel.FeatureAdditionLocked) === true) {
            activeLayerLocked = true;
          } else {
            break;
          }
        }
        if (firstEditableLayer !== null && (activeLayer == null || activeLayerLocked === true)) {
          activeLayer = firstEditableLayer;
          break;
        }
      }
    }
  }

  QfBookmarkProperties {
    id: bookmarkProperties

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  function openWelcomeScreen() {
    mainMenu.close();
    dashBoard.close();
    welcomeScreen.visible = true;
    welcomeScreen.focus = true;
    dashBoard.shouldReturnHome = false;
  }

  function activateMeasurementMode() {
    mainMenu.close();
    dashBoard.close();
    changeMode('measure');
  }

  function activate3DMode() {
    mainMenu.close();
    dashBoard.close();
    if (stateMachine.state !== '3d') {
      changeMode('3d');
    }
  }

  QfMenu {
    id: mainMenu
    objectName: "mainMenu"

    title: qsTr("Main Menu")

    topMargin: sceneTopMargin
    bottomMargin: sceneBottomMargin
    skipFirstRow: true
    minimumRowWidth: Math.max(50, undoRedoMetrics.width + (undoButton.leftPadding + undoButton.rightPadding + 42) * 2)

    TextMetrics {
      id: undoRedoMetrics
      font: undoButton.font
      text: undoButton.text + redoButton.text
    }

    Item {
      width: mainMenu.width
      height: 48
      clip: true

      MenuItem {
        id: undoButton
        enabled: featureHistory && featureHistory.isUndoAvailable
        height: 48
        width: parent.width / 2
        anchors.left: parent.left
        text: qsTr("Undo")
        font: QfTheme.defaultFont
        icon.source: QfTheme.getThemeVectorIcon("ic_undo_black_24dp")
        leftPadding: QfTheme.menuItemLeftPadding

        onClicked: {
          if (enabled) {
            const msg = featureHistory.undoMessage();
            if (featureHistory.undo()) {
              displayToast(msg);
            }
          }
        }
      }

      MenuSeparator {
        width: 1
        height: parent.height
        anchors.right: redoButton.left
      }

      MenuItem {
        id: redoButton
        enabled: featureHistory && featureHistory.isRedoAvailable
        height: 48
        width: parent.width / 2
        anchors.right: parent.right
        text: qsTr("Redo")
        font: QfTheme.defaultFont
        icon.source: QfTheme.getThemeVectorIcon("ic_redo_black_24dp")

        contentItem: IconLabel {
          leftPadding: undoButton.leftPadding
          spacing: redoButton.spacing
          mirrored: true
          display: redoButton.display
          icon: redoButton.icon
          text: redoButton.text
          font: redoButton.font
          color: redoButton.enabled ? redoButton.Material.foreground : redoButton.Material.hintTextColor
        }

        onClicked: {
          if (enabled) {
            const msg = featureHistory.redoMessage();
            if (featureHistory.redo()) {
              displayToast(msg);
            }
          }
        }
      }
    }

    MenuSeparator {
      width: parent.width
    }

    MenuItem {
      id: sensorItem
      text: qsTr("Sensors")

      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_sensor_on_black_24dp")
      height: visible ? 48 : 0
      visible: sensorListInstantiator.count > 0 && mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      leftPadding: QfTheme.menuItemLeftPadding
      rightPadding: 40

      arrow: Shape {
        id: sensorItemArrowShape
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: width / 2
        width: 20
        height: 20
        visible: true
        opacity: sensorListInstantiator.count > 0 ? 1 : 0

        ShapePath {
          strokeWidth: 2
          strokeColor: QfTheme.mainColor
          fillColor: "transparent"

          startX: sensorItemArrowShape.width * 0.35
          startY: sensorItemArrowShape.height * 0.25

          PathLine {
            x: sensorItemArrowShape.width * 0.65
            y: sensorItemArrowShape.height * 0.5
          }
          PathLine {
            x: sensorItemArrowShape.width * 0.35
            y: sensorItemArrowShape.height * 0.75
          }
        }
      }

      onTriggered: {
        if (sensorListInstantiator.count > 0) {
          sensorMenu.popup(mainMenu.x, mainMenu.y + sensorItem.y);
        } else {
          mainMenu.close();
          toast.show(qsTr('No sensor available'), 'info', qsTr('Learn more'), function () {
            Qt.openUrlExternally('https://docs.qfield.org/how-to/advanced-how-tos/sensors/');
          });
        }
        highlighted = false;
      }
    }

    MenuSeparator {
      width: parent.width
      visible: sensorListInstantiator.count > 0
      height: visible ? undefined : 0
    }

    // WorkField 23.08.2026 — SZESC POZYCJI STAD ZNIKA.
    //
    // Zakladki, Wtyczki, Ustawienia, Dziennik, Zablokuj ekran i O programie
    // maja swoje miejsce w prawej szufladzie, na poziomie pierwszym i z
    // nazwami po polsku. Tutaj byly drugim wejsciem do tego samego, ukrytym
    // pod dlugim przytrzymaniem ikony menu — czyli miejscem, o ktorym trzeba
    // pamietac przy kazdej zmianie i ktorego nikt nie znajdzie sam.
    //
    // Zostaje Cofnij/Ponow i Czujniki, bo TYCH nie ma nigdzie indziej.
    // To nie jest stan docelowy, tylko uczciwie nazwany dlug: cofniecie
    // ostatniego zapisu nie powinno mieszkac w gescie, ktorego nie widac.
  }

  QfMenu {
    id: sensorMenu

    property alias printTimer: timer
    property alias printName: timer.printName

    title: qsTr("Sensors")

    topMargin: sceneTopMargin
    bottomMargin: sceneBottomMargin

    MenuItem {
      text: qsTr('Select sensor below')

      font: QfTheme.defaultFont
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding

      enabled: false
    }

    Instantiator {
      id: sensorListInstantiator

      model: QfSensorListModel {
        project: qgisProject

        onSensorErrorOccurred: errorString => {
          displayToast(qsTr('Sensor error: %1').arg(errorString), 'error');
        }
      }

      MenuItem {
        text: SensorName
        icon.source: SensorStatus == Qgis.DeviceConnectionStatus.Connected ? QfTheme.getThemeVectorIcon("ic_sensor_on_black_24dp") : QfTheme.getThemeVectorIcon("ic_sensor_off_black_24dp")

        font: QfTheme.defaultFont
        leftPadding: QfTheme.menuItemLeftPadding
        height: 48

        onTriggered: {
          if (SensorStatus == Qgis.DeviceConnectionStatus.Connected) {
            displayToast(qsTr('Disconnecting sensor \'%1\'...').arg(SensorName));
            sensorListInstantiator.model.disconnectSensorId(SensorId);
            highlighted = false;
          } else {
            displayToast(qsTr('Connecting sensor \'%1\'...').arg(SensorName));
            sensorListInstantiator.model.connectSensorId(SensorId);
            highlighted = false;
          }
        }
      }

      onObjectAdded: (index, object) => {
        sensorMenu.insertItem(index + 1, object);
      }
      onObjectRemoved: (index, object) => {
        sensorMenu.removeItem(object);
      }
    }
  }

  QfMenu {
    id: printMenu

    property alias printTimer: timer
    property alias printName: timer.printName

    title: qsTr("Print")

    topMargin: sceneTopMargin
    bottomMargin: sceneBottomMargin

    MenuItem {
      text: qsTr('Select layout below')

      font: QfTheme.defaultFont
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding

      enabled: false
    }

    Instantiator {
      id: layoutListInstantiator

      model: QfPrintLayoutListModel {
        project: qgisProject
      }

      MenuItem {
        text: Title

        font: QfTheme.defaultFont
        leftPadding: QfTheme.menuItemLeftPadding
        height: 48

        onTriggered: {
          highlighted = false;
          displayToast(qsTr('Printing...'));
          printMenu.printName = Title;
          printMenu.printTimer.restart();
        }
      }
      onObjectAdded: (index, object) => {
        printMenu.insertItem(index + 1, object);
      }
      onObjectRemoved: (index, object) => {
        printMenu.removeItem(object);
      }
    }

    Timer {
      id: timer

      property string printName: ''

      interval: 500
      repeat: false
      onTriggered: iface.print(printName)
    }
  }

  QfMenu {
    id: canvasMenu
    objectName: "canvasMenu"

    title: qsTr("Map Canvas Options")
    font: QfTheme.defaultFont

    property var point
    onPointChanged: {
      var displayPoint = QfGeometryUtils.reprojectPoint(canvasMenu.point, mapCanvas.mapSettings.destinationCrs, projectInfo.coordinateDisplayCrs);
      var isXY = QfCoordinateReferenceSystemUtils.defaultCoordinateOrderForCrsIsXY(projectInfo.coordinateDisplayCrs);
      var isGeographic = projectInfo.coordinateDisplayCrs.isGeographic;
      var xLabel = isGeographic ? qsTr('Lon') : 'X';
      var xValue = Number(displayPoint.x).toLocaleString(Qt.locale(), 'f', isGeographic ? 7 : 3);
      var yLabel = isGeographic ? qsTr('Lat') : 'Y';
      var yValue = Number(displayPoint.y).toLocaleString(Qt.locale(), 'f', isGeographic ? 7 : 3);
      const xItemText = isXY ? xLabel + ': ' + xValue : yLabel + ': ' + yValue;
      const yItemText = isXY ? yLabel + ': ' + yValue : xLabel + ': ' + xValue;
      cordinateItem.text = xItemText + "   " + yItemText;
    }

    topMargin: sceneTopMargin
    bottomMargin: sceneBottomMargin
    skipFirstRow: true
    minimumRowWidth: canvasMenuActionsToolbar.childrenRect.width + 4

    // Tweak the default delegate to align left padding and height of submenu items
    delegate: MenuItem {
      leftPadding: QfTheme.menuItemLeftPadding
      height: 48
    }

    readonly property bool isPasteMenuVisible: clipboardManager ? clipboardManager.holdsFeature : false

    onIsPasteMenuVisibleChanged: {
      updatePasteMenuVisibility();
    }

    function updatePasteMenuVisibility() {
      for (let i = 0; i < canvasMenu.count; i++) {
        if (canvasMenu.itemAt(i).text === pasteIntoLayers.title) {
          canvasMenu.itemAt(i).height = isPasteMenuVisible ? 48 : 0;
          canvasMenu.itemAt(i).visible = isPasteMenuVisible;
        }
      }
    }

    Component.onCompleted: {
      updatePasteMenuVisibility();
    }

    Row {
      id: canvasMenuActionsToolbar
      objectName: "canvasMenuActionsToolbar"
      leftPadding: 2
      rightPadding: 2
      spacing: 2
      // [WF-POLKA-ZAAWANSOWANE] było addBookmarkItem.height — a ta pozycja
      // potrafi teraz zniknąć (półka zaawansowana) i zabrałaby pasek wtyczek.
      height: children.length > 0 ? 48 : 0
      clip: true

      property color hoveredColor: Qt.hsla(QfTheme.mainTextColor.hslHue, QfTheme.mainTextColor.hslSaturation, QfTheme.mainTextColor.hslLightness, 0.2)
    }

    MenuSeparator {
      width: parent.width
      height: canvasMenuActionsToolbar.children.length > 0 ? undefined : 0
    }

    MenuItem {
      id: cordinateItem
      text: ""
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding
      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_copy_black_24dp")

      onTriggered: {
        const displayPoint = QfGeometryUtils.reprojectPoint(canvasMenu.point, mapCanvas.mapSettings.destinationCrs, projectInfo.coordinateDisplayCrs);
        platformUtilities.copyTextToClipboard(QfStringUtils.pointInformation(displayPoint, projectInfo.coordinateDisplayCrs));
        displayToast(qsTr('Coordinates copied to clipboard'));
      }
    }

    MenuSeparator {
      width: parent.width
      visible: mainWindow.pokazujZaawansowane
      height: visible ? undefined : 0
    }

    MenuItem {
      id: addBookmarkItem
      text: qsTr("Add Bookmark")
      icon.source: QfTheme.getThemeVectorIcon("ic_add_bookmark_black_24dp")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemLeftPadding
      font: QfTheme.defaultFont

      onTriggered: {
        var name = qsTr('Untitled bookmark');
        var group = '';
        var id = bookmarkModel.addBookmarkAtPoint(canvasMenu.point, name, group);
        if (id !== '') {
          bookmarkProperties.bookmarkId = id;
          bookmarkProperties.bookmarkName = name;
          bookmarkProperties.bookmarkGroup = group;
          bookmarkProperties.open();
        }
      }
    }

    MenuItem {
      id: setDestinationItem
      text: qsTr("Set as Destination")
      icon.source: QfTheme.getThemeVectorIcon("ic_navigation_flag_purple_24dp")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemLeftPadding
      font: QfTheme.defaultFont

      onTriggered: {
        navigation.destination = canvasMenu.point;
      }
    }

    MenuSeparator {
      width: parent.width
      visible: mainWindow.pokazujZaawansowane
      height: visible ? undefined : 0
    }

    MenuItem {
      id: lockMapRotation
      text: qsTr("Enable Map Rotation")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont
      checkable: true
      checked: qfieldSettings.enableMapRotation
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24

      onTriggered: qfieldSettings.enableMapRotation = checked
    }

    MenuItem {
      text: qsTr('Lock Screen')

      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_lock_black_24dp")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemLeftPadding

      onTriggered: {
        screenLocker.enabled = true;
      }
    }

    MenuSeparator {
      enabled: canvasMenuFeatureListInstantiator.count > 0 || canvasMenu.isPasteMenuVisible
      width: parent.width
      visible: enabled
      height: enabled ? undefined : 0
    }

    Instantiator {
      id: canvasMenuFeatureListInstantiator
      active: false

      model: menuFeatureListModel

      QfMenu {
        id: featureMenu

        property int fid: featureId
        property var featureLayer: currentLayer
        height: visible ? implicitHeight : 0

        topMargin: sceneTopMargin
        bottomMargin: sceneBottomMargin

        title: layerName + ': ' + featureName
        font: QfTheme.defaultFont

        icon.source: iconForGeometry(feature.geometry.type)

        MenuItem {
          text: qsTr('Layer:') + ' ' + layerName
          height: 48
          enabled: false
        }
        MenuItem {
          text: qsTr('Feature:') + ' ' + featureName
          height: 48
          enabled: false
        }
        MenuSeparator {
          width: parent.width
        }

        MenuItem {
          text: qsTr('Open Feature Form')
          font: QfTheme.defaultFont
          icon.source: QfTheme.getThemeVectorIcon("ic_baseline-list_white_24dp")
          leftPadding: QfTheme.menuItemLeftPadding
          visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
          height: visible ? 48 : 0

          onTriggered: {
            featureListForm.model.setFeatures(menu.featureLayer, '@id = ' + menu.fid);
            featureListForm.selection.focusedItem = 0;
            featureListForm.state = "FeatureForm";
          }
        }

        MenuItem {
          text: qsTr('Cut Feature')
          font: QfTheme.defaultFont
          icon.source: QfTheme.getThemeVectorIcon("ic_cut_black_24dp")
          leftPadding: QfTheme.menuItemLeftPadding
          height: 48

          onTriggered: {
            clipboardManager.copyFeatureToClipboard(menu.featureLayer, menu.fid, true, true);
          }
        }

        MenuItem {
          text: qsTr('Copy Feature')
          font: QfTheme.defaultFont
          icon.source: QfTheme.getThemeVectorIcon("ic_copy_black_24dp")
          leftPadding: QfTheme.menuItemLeftPadding
          height: 48

          onTriggered: {
            clipboardManager.copyFeatureToClipboard(menu.featureLayer, menu.fid, true);
          }
        }

        MenuItem {
          text: qsTr('Duplicate Feature')
          font: QfTheme.defaultFont
          enabled: projectInfo.insertRights
          icon.source: QfTheme.getThemeVectorIcon("ic_duplicate_black_24dp")
          leftPadding: QfTheme.menuItemLeftPadding
          height: 48

          onTriggered: {
            featureListForm.model.setFeatures(menu.featureLayer, '@id = ' + menu.fid);
            featureListForm.selection.focusedItem = 0;
            featureListForm.multiSelection = true;
            featureListForm.selection.toggleSelectedItem(0);
            featureListForm.state = "FeatureList";
            if (featureListForm.model.canDuplicateSelection) {
              if (featureListForm.selection.model.duplicateFeature(featureListForm.selection.focusedLayer, featureListForm.selection.focusedFeature)) {
                displayToast(qsTr('Successfully duplicated feature'));
                featureListForm.selection.focusedItem = -1;
                moveFeaturesToolbar.initializeMoveFeatures();
                return;
              }
            }
            displayToast(qsTr('Feature duplication not available'));
          }
        }
      }

      onObjectAdded: (index, object) => {
        canvasMenu.insertMenu(canvasMenu.contentData.length - 3, object);
      }
      onObjectRemoved: (index, object) => {
        canvasMenu.removeMenu(object);
      }
    }

    MenuSeparator {
      enabled: canvasMenuFeatureListInstantiator.count > 0 && canvasMenu.isPasteMenuVisible
      width: parent.width
      visible: enabled
      height: enabled ? undefined : 0
    }

    QfMenu {
      id: pasteIntoLayers

      topMargin: sceneTopMargin
      bottomMargin: sceneBottomMargin

      title: qsTr("Paste Into Layer")
      font: QfTheme.defaultFont

      icon.source: QfTheme.getThemeVectorIcon("ic_paste_black_24dp")
      icon.color: enabled ? QfTheme.mainTextColor : QfTheme.mainTextDisabledColor

      onAboutToShow: {
        layersModel.clear();
        const feature = clipboardManager.pasteFeatureFromClipboard();
        const featureGeometryType = feature.geometry.type;
        const mapLayers = QfProjectUtils.mapLayers(qgisProject);
        for (let layerId in mapLayers) {
          const layer = mapLayers[layerId];
          if (layer.type === Qgis.LayerType.Vector) {
            const layerGeometryType = layer.geometryType();
            if (layerGeometryType !== Qgis.GeometryType.Null && layerGeometryType !== Qgis.GeometryType.Unknown && (featureGeometryType !== Qgis.GeometryType.Point || layerGeometryType === Qgis.GeometryType.Point)) {
              if (layer.supportsEditing && !layer.readOnly) {
                layersModel.append({
                  "LayerType": layerGeometryType,
                  "Layer": layer
                });
              }
            }
          }
        }
      }

      Repeater {
        model: ListModel {
          id: layersModel
        }

        delegate: MenuItem {
          text: Layer.name
          font: QfTheme.defaultFont

          height: 48
          leftPadding: QfTheme.menuItemLeftPadding

          icon.source: iconForGeometry(LayerType)

          onTriggered: {
            if (Layer) {
              const result = clipboardManager.pasteFeatureFromClipboardIntoLayer(Layer);
              if (result) {
                displayToast(qsTr("Feature pasted successfully"), 'info');
              } else {
                displayToast(qsTr("Failed to paste feature into layer"), 'error');
              }
              canvasMenu.close();
            }
          }
        }
      }
    }
  }

  function iconForGeometry(type) {
    switch (type) {
    case Qgis.GeometryType.Point:
      return QfTheme.getThemeVectorIcon('ic_geometry_point_24dp');
    case Qgis.GeometryType.Line:
      return QfTheme.getThemeVectorIcon('ic_geometry_line_24dp');
    case Qgis.GeometryType.Polygon:
      return QfTheme.getThemeVectorIcon('ic_geometry_polygon_24dp');
    default:
      return QfTheme.getThemeVectorIcon('ic_info_white_24dp');
    }
  }

  QfMenu {
    id: navigationMenu
    objectName: "navigationMenu"

    title: qsTr("Navigation Options")
    font: QfTheme.defaultFont

    topMargin: sceneTopMargin
    bottomMargin: sceneBottomMargin

    MenuItem {
      text: qsTr("Always Show Precise View")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont

      checkable: true
      checked: positioningSettings.alwaysShowPreciseView
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24
      onCheckedChanged: positioningSettings.alwaysShowPreciseView = checked
    }

    MenuSeparator {
      width: parent.width
      visible: mainWindow.pokazujZaawansowane
      height: visible ? undefined : 0
    }

    MenuItem {
      id: cancelNavigationItem
      text: qsTr("Clear Destination")
      height: 48
      leftPadding: QfTheme.menuItemIconlessLeftPadding
      font: QfTheme.defaultFont

      onTriggered: {
        navigation.clear();
      }
    }
  }

  QfMenu {
    id: gnssMenu
    objectName: "gnssMenu"

    title: qsTr("Positioning Options")
    font: QfTheme.defaultFont

    topMargin: sceneTopMargin
    bottomMargin: sceneBottomMargin

    MenuItem {
      id: positioningDeviceName
      text: positioningSettings.positioningDeviceName
      height: 48
      font: QfTheme.defaultFont
      enabled: false
    }

    MenuSeparator {
      width: parent.width
    }

    MenuItem {
      id: positioningItem
      text: qsTr("Enable Positioning")
      height: 48
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont

      checkable: true
      checked: positioningSettings.positioningActivated
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24

      onTriggered: positioningSettings.positioningActivated = checked
    }

    MenuItem {
      text: qsTr("Enable NTRIP Corrections")
      // [WF-POLKA-ZAAWANSOWANE] warunek odbiornika zostaje, dochodzi półka
      visible: (positionSource.ntripSettings.isValid && (positionSource.deviceCapabilities & QfAbstractGnssReceiver.NtripCorrection) ? true : false) && mainWindow.pokazujZaawansowane
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont

      checkable: true
      checked: positioningSettings.enableNtrip && positionSource.ntripState !== QfPositioning.NtripState.Disconnected
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24

      onClicked: {
        if (positioningSettings.enableNtrip) {
          if (positionSource.ntripSettings.isValid && positionSource.ntripState === QfPositioning.NtripState.Disconnected) {
            // The server has disconnected, tapping on the toggle must indicate an intent to reconnect
            positioningSettings.enableNtrip = false;
            positioningSettings.enableNtrip = true;
          } else {
            positioningSettings.enableNtrip = false;
          }
        } else {
          positioningSettings.enableNtrip = true;
        }
      }
    }

    MenuItem {
      text: qsTr("Positioning Settings")
      height: 48
      leftPadding: QfTheme.menuItemIconlessLeftPadding
      font: QfTheme.defaultFont

      onTriggered: {
        qfieldSettings.currentPanel = "positioning";
        qfieldSettings.visible = true;
      }
    }

    MenuSeparator {
      width: parent.width
      visible: mainWindow.pokazujZaawansowane
      height: visible ? undefined : 0
    }

    MenuItem {
      text: qsTr("Show Position Information")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont

      checkable: true
      checked: positioningSettings.showPositionInformation
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24

      onTriggered: positioningSettings.showPositionInformation = checked
    }

    MenuItem {
      text: qsTr("Lock Coordinate Cursor to Location")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont
      enabled: positionSource.active && positionSource.positionInformation && positionSource.positionInformation.latitudeValid
      checkable: true
      checked: positioningSettings.positioningCoordinateLock
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24

      onTriggered: {
        gnssCursorLockButton.click();
      }
    }

    MenuItem {
      text: qsTr("Lock Map Canvas to Location")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemCheckLeftPadding
      font: QfTheme.defaultFont
      enabled: positionSource.active && positionSource.positionInformation && positionSource.positionInformation.latitudeValid
      checkable: true
      checked: gnssButton.autoRefollow
      indicator.height: 20
      indicator.width: 20
      indicator.implicitHeight: 24
      indicator.implicitWidth: 24

      onTriggered: {
        gnssCanvasLockButton.click();
      }
    }

    MenuItem {
      text: qsTr("Add Bookmark at Location")
      icon.source: QfTheme.getThemeVectorIcon("ic_add_bookmark_black_24dp")
      visible: mainWindow.pokazujZaawansowane // [WF-POLKA-ZAAWANSOWANE]
      height: visible ? 48 : 0
      leftPadding: QfTheme.menuItemLeftPadding
      font: QfTheme.defaultFont
      enabled: positionSource.active && positionSource.positionInformation && positionSource.positionInformation.latitudeValid

      onTriggered: {
        addBookmarkAtCurrentLocationButton.click();
      }
    }

    MenuItem {
      text: qsTr("Copy Location Coordinates")
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding
      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_copy_black_24dp")
      enabled: positionSource.active && positionSource.positionInformation && positionSource.positionInformation.latitudeValid

      onTriggered: {
        copyCurrentLocationButton.click();
      }
    }
  }

  /* The feature form */
  QfFeatureListForm {
    id: featureListForm
    objectName: "featureForm"

    mapSettings: mapCanvas.mapSettings
    digitizingToolbar: digitizingToolbar
    moveFeaturesToolbar: moveFeaturesToolbar
    rotateFeaturesToolbar: rotateFeaturesToolbar
    codeReader: codeReader

    focus: visible

    anchors {
      right: parent.right
      bottom: parent.bottom
    }

    allowEdit: stateMachine.state === "digitize"
    allowDelete: stateMachine.state === "digitize"

    model: QfMultiFeatureListModel {}

    selection: QfFeatureListModelSelection {
      id: featureListModelSelection
      model: featureListForm.model
    }

    extentController.keepScale: qfieldSettings.locatorKeepScale

    selectionColor: "#80FFEB3B"

    onShowMessage: displayToast(message)

    onRequestJumpToPoint: function (center, scale, handleMargins) {
      mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
    }

    onEditGeometry: {
      // Set overall selected (i.e. current) layer to that of the feature geometry being edited,
      // important for snapping settings to make sense when set to current layer
      if (dashBoard.activeLayer != featureListForm.selection.focusedLayer) {
        dashBoard.activeLayer = featureListForm.selection.focusedLayer;
        displayToast(qsTr("Current layer switched to the one holding the selected geometry."));
      }
      geometryEditingFeature.vertexModel.geometry = featureListForm.selection.focusedGeometry;
      geometryEditingFeature.vertexModel.crs = featureListForm.selection.focusedLayer.crs;
      geometryEditingFeature.currentLayer = featureListForm.selection.focusedLayer;
      geometryEditingFeature.feature = featureListForm.selection.focusedFeature;
      if (geometryEditingVertexModel.editingAllowed) {
        featureListForm.state = "Hidden";
        // WorkField: edytory geometrii i canvas widza edycje tylko w stanie
        // "digitize" — wejscie z Przegladania ustawia stan samo; wyjscie
        // przywraca browse (Connections w QfQuickCaptureBar)
        stateMachine.state = "digitize";
        geometryEditorsToolbar.init();
      } else {
        // WorkField: multipart nie jest slepa uliczka — okno daje dwie drogi
        multipartGeometryDialog.targetLayer = featureListForm.selection.focusedLayer;
        multipartGeometryDialog.targetFid = featureListForm.selection.focusedFeature.id;
        multipartGeometryDialog.partCount = NarzedziaProjektu.sprawdzGeometrie(featureListForm.selection.focusedLayer, featureListForm.selection.focusedFeature.id).czesci;
        multipartGeometryDialog.open();
        geometryEditingVertexModel.clear();
      }
    }

    onStateChanged: {
      platformUtilities.setHandleVolumeKeys(qfieldSettings.digitizingVolumeKeys && state === "Hidden");
      if (state !== "Hidden" && bookmarkList.visible) {
        bookmarkList.hide();
      }
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfDropShadow {
    anchors.fill: featureListForm
    horizontalOffset: mainWindow.width >= mainWindow.height ? -2 : 0
    verticalOffset: mainWindow.width < mainWindow.height ? -2 : 0
    radius: 6.0
    color: "#80000000"
    source: featureListForm
  }

  QfBookmarkList {
    id: bookmarkList
    objectName: "bookmarkList"

    model: bookmarkModel
    focus: visible
    anchors {
      right: parent.right
      bottom: parent.bottom
    }

    onRequestBookmarkProperties: (bookmarkId, bookmarkName, bookmarkGroup) => {
      bookmarkProperties.bookmarkId = bookmarkId;
      bookmarkProperties.bookmarkName = bookmarkName;
      bookmarkProperties.bookmarkGroup = bookmarkGroup;
      bookmarkProperties.open();
    }

    onStateChanged: {
      if (state !== "Hidden" && featureListForm.visible) {
        featureListForm.hide();
      }
    }

    onRequestBookmarkNavigation: bookmarkIndex => {
      navigation.destination = bookmarkList.model.getBookmarkPoint(bookmarkIndex);
      bookmarkList.hide();
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfDropShadow {
    anchors.fill: bookmarkList
    horizontalOffset: mainWindow.width >= mainWindow.height ? -2 : 0
    verticalOffset: mainWindow.width < mainWindow.height ? -2 : 0
    radius: 6.0
    color: "#80000000"
    source: bookmarkList
  }

  QfQuickCaptureBar {
    id: quickCaptureBar
    // WorkField: przy biurku pasek przechwytywania zwykle przeszkadza;
    // przełącznik w Ustawieniach terenowych pozwala go przywrócić.
    // Przy pełnoekranowym formularzu pasek znika (nie ma wolnej mapy).
    // WorkField: wartosc w property, zeby przelacznik w oknie Teren
    // dzialal od razu (odczyt settings nie jest reaktywny)
    property bool naKomputerze: settings.valueBool('WorkField/quickCaptureNaKomputerze', false)
    // [WF-QC-OPTIONS] 24.11.2026 — na telefonie też da się pasek ukryć
    // (Narzędzia → Pasek szybkiego zapisu); domyślnie widoczny jak dotąd.
    property bool naTelefonie: settings.valueBool('WorkField/quickCaptureNaTelefonie', true)
    visible: ((Qt.platform.os === "android" || Qt.platform.os === "ios") ? naTelefonie : naKomputerze)
             && !(featureListForm.visible && featureListForm.isFullscreen)

    // WorkField: wolny obszar mapy — formularz atrybutów może zajmować
    // dół ekranu (pion, y > 0) albo prawą stronę (poziom, x > 0);
    // pasek centruje się w tym, co zostaje, zamiast na całym ekranie.
    readonly property real wolnaSzerokosc: featureListForm.visible && !featureListForm.isFullscreen && featureListForm.x > 0 ? featureListForm.x : parent.width
    readonly property real wolnaWysokosc: featureListForm.visible && !featureListForm.isFullscreen && featureListForm.y > 0 ? featureListForm.y : parent.height

    // [WF-QC-FIT] 24.11.2026 — Piotr 22:48: pasek zasłaniał inne przyciski,
    // a strzałka zwijania ginęła pod górną belką (na telefonie mapa biegnie pod
    // nią, a pasek zaczynał się na y = 8). Wolny pas przy krawędzi paska: od
    // dolnej krawędzi górnej belki (mainWindow.dolBelki) do dołu wolnego
    // obszaru, w największej przerwie między przyciskami mapy, które stoją przy
    // tej samej krawędzi — znanymi z nazwy (szukaj, powiększanie, GNSS,
    // rysowanie) i każdym małym elementem nakładki. Sprawdzane co 0,7 s, póki
    // pasek jest widoczny; zmiana pasa idzie do dziennika z listą przeszkód.
    property real wolnaGora: 8
    property real wolnyDol: wolnaWysokosc - 8
    maxWysokosc: Math.max(0, wolnyDol - wolnaGora)

    function przeliczWolnyPas() {
      const p = quickCaptureBar.parent;
      if (!p)
        return;
      const gora0 = (mainWindow.dolBelkiZmiana >= 0 ? mainWindow.dolBelki(p) : 0) + 8;
      const dol0 = wolnaWysokosc - mainWindow.sceneBottomMargin - 8;
      const szer = Math.max(quickCaptureBar.width, quickCaptureBar.qcRozmiarDomyslny);
      const lewo = quickCaptureBar.qcKrawedz === "lewa" ? 8 : wolnaSzerokosc - szer - 8;
      const prawo = lewo + szer;
      let kandydaci = [locatorItem, zoomToolbar, locationToolbar, digitizingToolbarContainer];
      for (let i = 0; i < p.children.length; i++)
        kandydaci.push(p.children[i]);
      for (let i = 0; i < mapCanvasOverlays.children.length; i++)
        kandydaci.push(mapCanvasOverlays.children[i]);
      let zajete = [];
      let opis = [];
      for (const o of kandydaci) {
        if (!o || o === quickCaptureBar || !o.visible || o.opacity <= 0 || !(o.width > 0) || !(o.height > 0))
          continue;
        if (o.width > p.width * 0.4 || o.height > p.height * 0.6)
          continue; // the map, panels, full-screen layers — not buttons
        const r = o.mapToItem(p, 0, 0);
        if (r.x + o.width < lewo || r.x > prawo || r.y + o.height < gora0 || r.y > dol0)
          continue;
        zajete.push([r.y - 8, r.y + o.height + 8]);
        opis.push(String(o).split("(")[0] + "@" + Math.round(r.y));
      }
      zajete.sort((a, b) => a[0] - b[0]);
      let pas = [gora0, gora0];
      let start = gora0;
      for (const z of zajete) {
        if (z[0] - start > pas[1] - pas[0])
          pas = [start, z[0]];
        start = Math.max(start, z[1]);
      }
      if (dol0 - start > pas[1] - pas[0])
        pas = [start, dol0];
      if (pas[1] - pas[0] < 120)
        pas = [gora0, dol0]; // no sensible gap: at least stay under the top bar
      if (Math.abs(wolnaGora - pas[0]) > 1 || Math.abs(wolnyDol - pas[1]) > 1) {
        wolnaGora = pas[0];
        wolnyDol = pas[1];
        console.log("WorkField [WF-QC-FIT]: wolny pas " + Math.round(pas[0]) + "–" + Math.round(pas[1]) + " px, przeszkody: " + (opis.length ? opis.join(", ") : "brak"));
      }
    }

    Timer {
      interval: 700
      repeat: true
      running: quickCaptureBar.visible
      triggeredOnStart: true
      onTriggered: quickCaptureBar.przeliczWolnyPas()
    }

    x: quickCaptureBar.qcKrawedz === "lewa" ? 8 : wolnaSzerokosc - quickCaptureBar.width - 8
    y: Math.max(wolnaGora, Math.min(wolnyDol - quickCaptureBar.height, (wolnaGora + wolnyDol - quickCaptureBar.height) / 2))

    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
    Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
  }

  // [WF-WINDOW-FRAME] 24.10.2026 — common frame: ✕/✓ (or ←) in the title bar, scrolling body
  QfWindowFrame {
    id: templateGuardDialog

    property string templatePath: ""

    // WorkFieldGIS 22.10.2026 — kopia robocza to nowy projekt: najpierw „gdzie zakładać”.
    onOpened: miejsceProjektu.upewnijSie()

    preferredWidth: 420
    title: qsTr("Otwarto wzorzec szablonu")
    // ✓ = the former AcceptRole button; „Pracuj na wzorcu” stays a visible
    // choice in the body (✕ does the same, but the words must be seen)
    confirmText: qsTr("Utwórz kopię")
    onConfirmed: confirm()

    Label {
      Layout.fillWidth: true
      text: qsTr("Ten projekt jest wzorcem w katalogu szablonów. Dane dodane tutaj zmienią szablon dla wszystkich przyszłych projektów.")
      font: Theme.defaultFont
      color: Theme.mainTextColor
      wrapMode: Text.WordWrap
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      QfDecisionButton {
        role: "cancel"
        Layout.fillWidth: true
        text: qsTr("Pracuj na wzorcu")
        onClicked: templateGuardDialog.close()
      }
      QfDecisionButton {
        role: "confirm"
        Layout.fillWidth: true
        text: qsTr("Utwórz kopię roboczą")
        onClicked: templateGuardDialog.confirm()
      }
    }

    // [WF-WINDOW-FRAME] was onAccepted; the Dialog closed itself before it ran
    function confirm() {
      close();
      const dir = FileUtils.absolutePath(templatePath);
      const parts = dir.split("/").filter(part => part.length > 0);
      const templateName = parts.length > 0 ? parts[parts.length - 1] : qsTr("Szablon");
      const nazwa = templateName + " Projekt " + new Date().toISOString().slice(0, 10);

      // WorkField: szablon z przepisem budujemy od zera z aktualnego
      // wyposazenia. Kopia katalogu (createProjectFromTemplate) byla dotad
      // jedynym mechanizmem — i jedynym zrodlem dryfu (17.08.2026).
      if (FileUtils.fileExists(dir + "/przepis.json")) {
        qfPrzepis.noweZadanie(dir + "/przepis.json", iface.katalogNowychProjektow(), nazwa); // WorkFieldGIS 22.10.2026 — miejsce z wyboru
      } else {
        welcomeScreen.createProjectFromTemplate(dir, nazwa);
      }
    }
  }

  // WorkField: interpreter przepisow — buduje zadanie z przepisu zamiast
  // kopiowac katalog szablonu. Patrz docs/WYPOSAZENIE.md.
  // WorkField: przy otwarciu projektu mowi glosno, czego mu brakuje.
  // Etap 1 — tylko czyta. Patrz QfKontrolaProjektu.qml.
  // ── POMIARY ŁUKÓW SĄ CICHE, ALE ZOSTAJĄ (25.09.2026) ────────────
  //
  // Decyzja Piotra: „Tak. Wycisz.”. Pięć `console.log` poniżej opisuje
  // drogę kształtu do pliku i ani jeden NIE ZNIKA — `ZASADY_LATEK.md`
  // mówią wprost, że punkty pomiarowe zostają w kodzie, bo pomiar
  // okazał się tańszy niż trzecia próba naprawy.
  //
  // NAZWA JEST TA SAMA, CO W C++ (`qfgeometry.cpp`) — celowo. Te
  // linijki mają sens tylko czytane razem: co policzył silnik (tu),
  // co oddała geometria i co poszło na obiekt (tam). Jedna reguła ma
  // budzić całą historię:
  //
  //     QT_LOGGING_RULES="workfield.luki=true"
  //
  // Próg `Warning` znaczy, że `console.log` (poziom debug) jest pod
  // progiem, czyli domyślnie milczy. Sprawdzone w `qmltestrunner`:
  // bez reguł nie wychodzi, z regułą wraca.
  // ── OPIS KSZTAŁTU CZEKA NA SWÓJ MODEL (25.09.2026) ──────────────
  //
  // Opis nie może pójść prosto do `digitizingFeature`: obiekt zapisuje
  // `overlayFeatureFormDrawer.featureModel`, a ten dostaje
  // `resetAttributes()` tuż przed `create()`. Wartość położona
  // wcześniej ginie — sprawdzone w pliku, nie w logu.
  //
  // Więc `wlozKsztalt` tylko ODKŁADA opis tutaj, a wkłada go
  // `wlozOpisKsztaltu()` po każdym `resetAttributes()`.
  property string opisKsztaltuDoOdlozenia: ""
  //! [WF-FIXED-RECT] "0.45×0.45" for the WYMIAR field (when the layer has one).
  property string wymiarDoOdlozenia: ""

  /**
   * Wkłada odłożony opis do modelu, który NAPRAWDĘ zapisuje.
   *
   * JEDNORAZOWO — kasuje wartość, zanim jej użyje. Bez tego zwykły
   * obiekt narysowany zaraz po kształcie odziedziczyłby cudze
   * parametry, a to byłoby gorsze niż brak zapisu: nieprawdziwe.
   */
  //! [WF-SEARCH-POS] 10.12.2026 — where the open search field really stands,
  //! in window coordinates, next to the bottom edge of the top bar (Piotr 10:29,
  //! phone: the field lay under the bar).
  function logSearchPosition(when) {
    const h = mainWindow.header;
    const p = locatorItem.mapToItem(null, 0, 0);
    const hb = h ? h.mapToItem(null, 0, h.height) : null;
    console.log("WorkField [WF-SEARCH-POS] " + when + ": pole y=" + Math.round(p.y) + " (okno), dół belki=" + (hb ? Math.round(hb.y) : "brak") + ", belka h=" + (h ? Math.round(h.height) : -1) + ", topMargin=" + Math.round(locatorItem.anchors.topMargin) + ", sceneTopMargin=" + Math.round(mainWindow.sceneTopMargin) + ", okno " + Math.round(mainWindow.width) + "×" + Math.round(mainWindow.height));
  }

  //! [WF-BAR-OFFSET] Bottom edge of the top bar in the coordinates of `item`.
  //! Measured, not computed from header.height: on the phone the map runs under
  //! the two-row bar and the search and the project badge hid behind it.
  //! `dolBelkiZmiana` only makes bindings re-evaluate when the bar or window changes.
  readonly property real dolBelkiZmiana: (mainWindow.header ? mainWindow.header.height + mainWindow.header.y : 0) + mainWindow.height + mainWindow.width
  function dolBelki(item) {
    const h = mainWindow.header;
    if (!h || !item || !(h.height > 0))
      return mainWindow.sceneTopMargin;
    // [WF-TOPBAR-SOLID] na telefonie mapa jest pod belką: pas systemu już zakryty
    return Math.max(mainWindow.solidTopBar ? 0 : mainWindow.sceneTopMargin, h.mapToItem(item, 0, h.height).y);
  }

  function wlozOpisKsztaltu(model) {
    // [WF-FIXED-RECT] size into WYMIAR / wymiar, when the layer has such a field
    if (wymiarDoOdlozenia !== "" && model) {
      const wymiar = wymiarDoOdlozenia;
      wymiarDoOdlozenia = "";
      if (!model.ustawAtrybut("WYMIAR", wymiar))
        model.ustawAtrybut("wymiar", wymiar);
    }
    if (opisKsztaltuDoOdlozenia === "" || !model) {
      return;
    }
    const opis = opisKsztaltuDoOdlozenia;
    opisKsztaltuDoOdlozenia = "";
    const przyjete = model.ustawAtrybut("wfg_ksztalt", opis);
    console.log(logLuki, "WorkField/Luki: 5b-opis " + (przyjete ? "wlozony do modelu zapisujacego" : "POMINIETY (warstwa bez pola wfg_ksztalt)") + ", dlugosc=" + opis.length);
  }

  LoggingCategory {
    id: logLuki
    name: "workfield.luki"
    defaultLogLevel: LoggingCategory.Warning
  }

  QfKontrolaProjektu {
    id: kontrolaProjektu
    ekranDocelowy: ekranWyposazenia
    badgeSlot: projectCheckBadgeSlot // [WF-SIDE-BUTTONS]
  }

  QfNaprawaProjektu {
    id: naprawaProjektu
    kontrola: kontrolaProjektu
    onClosed: dashBoard.odswiezWyposazenie() // [WF-EQUIPMENT-REFRESH]
  }

  QfPrzepis {
    id: qfPrzepis

    onZbudowano: function (sciezka, nazwa) {
      displayToast(qsTr("Zadanie %1 gotowe").arg(nazwa));
    }
    onPotknieto: function (komunikat) {
      displayToast(komunikat, "error");
    }
  }

  QfOverlayFeatureFormDrawer {
    id: overlayFeatureFormDrawer
    objectName: "overlayFeatureFormDrawer"
    digitizingToolbar: digitizingToolbar
    codeReader: codeReader
    featureModel.currentLayer: (mainWindow.wfFormLayerReady || stateMachine.state === "digitize" || overlayFeatureFormDrawer.opened) ? dashBoard.activeLayer : null // [WF-DEFER-FORM]

    onRequestJumpToPoint: function (center, scale, handleMargins) {
      mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  function showAutoLockToast() {
    displayToast(qsTr('Map canvas lock paused'), 'info', qsTr('Unlock'), () => {
      gnssButton.autoRefollow = false;
    }, true, () => {
      if (positionSource.active && gnssButton.autoRefollow) {
        mapCanvasMap.freeze('follow');
        gnssButton.followActive = true;
        gnssButton.followLocation(true);
      }
    });
  }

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

  function displayToast(message, type, action_text, action_function, stop_function, is_animation_enabled) {
    toast.show(message, type, action_text, action_function, stop_function, is_animation_enabled);
  }

  //! Dymek, ktory NIE GASNIE SAM — czeka na tapniecie, ma naglowek
  //! i wlasne odsylacze. Uzywa go dymek startowy: wymienia po nazwie
  //! kilka rzeczy naraz, prowadzi do DWOCH roznych okien i leci RAZ.
  //! Reszta dymkow gasnie dalej sama po trzech sekundach.
  //!
  //! `akcje` to lista map { etykieta, akcja } — zero, jeden albo dwa
  //! odsylacze, kazdy na jasnozielonym tle.
  function displayToastTrwaly(naglowek, message, type, akcje) {
    toast.pokazTrwaly(naglowek, message, type, akcje);
  }

  function closeToast() {
    toast.close();
  }

  Timer {
    id: projectAutoSaveTimer
    interval: Math.max(1, qfieldSettings.projectAutoSaveInterval) * 60000
    repeat: true
    running: qfieldSettings.projectAutoSaveInterval > 0 && qgisProject && qgisProject.fileName !== "" && qgisProject.fileName.indexOf("/templates/") === -1
    onTriggered: {
      if (ProjectUtils.isProjectDirty(qgisProject)) {
        if (ProjectUtils.saveProject(qgisProject)) {
          displayToast(qsTr("Autozapis projektu"));
        }
      }
    }
  }

  Timer {
    id: readProjectTimer

    interval: 250
    repeat: false
    onTriggered: iface.readProject()
  }

  Connections {
    target: iface

    function onExecuteAction(action) {
      const details = QfUrlUtils.getActionDetails(action);
      if (details.type === "local" && details.import !== undefined && details.import !== "") {
        importPermissionDialog.url = details.import;
        importPermissionDialog.open();
      } else if (details.type === "cloud" && details.project !== undefined && details.project !== "") {
        qfieldCloudScreen.prepareProjectRequest(details);
      }
    }

    function onVolumeKeyUp(volumeKeyCode) {
      if (stateMachine.state === 'browse' || !mapCanvasMap.isEnabled) {
        return;
      }
      switch (volumeKeyCode) {
      case Qt.Key_VolumeDown:
        if (mapCanvasMap.interactive) {
          digitizingToolbar.removeVertex();
        }
        break;
      case Qt.Key_VolumeUp:
        if (!geometryEditorsToolbar.canvasClicked(coordinateLocator.currentCoordinate)) {
          digitizingToolbar.triggerAddVertex();
        }
        break;
      default:
        break;
      }
    }

    function onImportTriggered(name) {
      busyOverlay.text = qsTr("Importing %1").arg(name);
      busyOverlay.state = "visible";
    }

    function onImportProgress(progress) {
      busyOverlay.progress = progress;
    }

    function onImportEnded(path, originalUrl) {
      busyOverlay.state = "hidden";
      if (path !== '') {
        if (QfFileUtils.fileExists(path)) {
          // A project or dataset path is provided, load it
          iface.loadFile(path);
          welcomeScreen.model.removeRecentProject(originalUrl);
          welcomeScreen.model.reloadModel();
        } else {
          // A directory path is provided, display it
          fileBrowser.openAt(path); // [WF-FILE-BROWSER] was the QField screen
        }
        welcomeScreen.visible = false;
      } else {
        displayToast(qsTr('Import URL failed'));
      }
    }

    function onLoadProjectTriggered(path, name) {
      qfieldAuthRequestHandler.isProjectLoading = true;
      // [WF-CRS-DETECT] warstwy wczytywane z projektu nie idą przez
      // „dodanie pliku” — sprawdza je osobno koniec wczytywania.
      mainWindow.crsReset();
      mainWindow.crsProjectLoading = true;
      messageLogModel.suppress({
        "WFS": [""],
        "WMS": [""],
        "PostGIS": ["fe_sendauth: no password supplied"]
      });
      qfieldLocalDataPickerScreen.visible = false;
      qfieldLocalDataPickerScreen.focus = false;
      welcomeScreen.visible = false;
      welcomeScreen.focus = false;
      if (projectCreationScreenLoader.item) { // [WF-LAZY-WIZARD]
        projectCreationScreenLoader.item.visible = false;
        projectCreationScreenLoader.item.focus = false;
      }
      if (changelogPopup.visible)
        changelogPopup.close();
      dashBoard.layerTree.freeze();
      mapCanvasMap.stopRendering();
      mapCanvasMap.freeze('projectload');
      busyOverlay.text = qsTr("Loading %1").arg(name !== '' ? name : path);
      busyOverlay.state = "visible";
      navigation.clearDestinationFeature();
      projectInfo.filePath = '';
      readProjectTimer.start();
    }

    function onLoadProjectEnded(path, name) {
      if (typeof mainWindow !== "undefined" && mainWindow && mainWindow.wfLap) mainWindow.wfLap("ended reached main-2"); // [WF-TIME]
      mainWindow.refreshProjectTitle();
      mainWindow.crsProjectLoading = false; // [WF-CRS-DETECT]

      // [WF-IDENTITY] 24.10.2026: empty uuid / PARENT_UUID filled on every
      // open (photos added with the capture bar get PARENT_UUID here). Only
      // values, never fields — fields are added by "Uzupełnij identyfikatory".
      // Templates are skipped: they are copied, and copies must not share uuids.
      if (path.indexOf("/templates/") === -1 && path.indexOf("/szablony/") === -1) {
        // [WF-AUTO-EQUIP] 24.11 22:28 — projekt z DXF: warstwy robocze i baza
        // powstają chwilę później (zlozProjektZCAD), stempel modułu nie miał
        // gdzie się zapisać. Sprawdzenie robi wtedy zlozProjektZCAD.
        const cadComing = mainWindow.cadRysunek !== "";
        Qt.callLater(function () {
          mainWindow.wfLap(""); // [WF-TIME] etapy prac po wczytaniu projektu
          const written = NarzedziaProjektu.fillMissingIdentity(qgisProject);
          mainWindow.wfLap("post-load identity");
          if (written > 0)
            console.log("WorkField [WF-IDENTITY]: filled " + written + " identity values");
          // [WF-JOURNAL] 24.10.2026: the change journal in every GeoPackage of
          // the project — installed, or refreshed when a table got new fields
          // (also after work in QGIS with skrypty/dziennik.py --zdejmij)
          try {
            const journal = JournalUtils.installForProject(qgisProject);
            console.log("WorkField [WF-JOURNAL]: files " + journal.files + ", tables " + journal.tables + ", refreshed " + journal.refreshed + (journal.errors.length > 0 ? ", ERRORS: " + journal.errors.join("; ") : ""));
          } catch (e) {
            console.log("WorkField [WF-JOURNAL]: install failed: " + e);
          }
          mainWindow.wfLap("post-load journal");
          // [WF-ATTACHMENT-TRASH] photos of deleted objects to the trash of the project
          try {
            console.log("WorkField [WF-ATTACHMENT-TRASH]: watching " + AttachmentTrash.watchProject(qgisProject) + " attachment tables");
          } catch (e) {
            console.log("WorkField [WF-ATTACHMENT-TRASH]: watch failed: " + e);
          }
          // [WF-OSM-VECTOR] 24.11.2026 — podkład także w projekcie otwieranym.
          // Gdy go dodaliśmy, a projekt nie miał niezapisanych zmian, zapisujemy
          // od razu — inaczej wracałby (z komunikatem) przy każdym otwarciu.
          mainWindow.wfLap("post-load trash");
          const wasDirty = ProjectUtils.isProjectDirty(qgisProject);
          const basemap = mainWindow.ensureOsmBasemap("load", true);
          // [WF-OSM-MOVE] 24.11.2026 — po przeniesieniu też zapisujemy:
          // inaczej przenosiny (i ryzyko) powtarzały się przy każdym otwarciu.
          // [WF-OSM-OFFLINE] 29.12.2026 — zmiana źródła (plik kafli / sieć) też jest zapisywana
          const basemapChanged = basemap.dodano || basemap.przeniesiono || basemap.sourceChanged === true;
          if (basemapChanged && !wasDirty) {
            const saved = ProjectUtils.saveProject(qgisProject);
            console.log("WorkField [WF-OSM-VECTOR]: load — projekt zapisany z podkładem: " + saved);
          } else if (basemapChanged) {
            console.log("WorkField [WF-OSM-VECTOR]: load — projekt miał niezapisane zmiany, nie zapisuję");
          }
          mainWindow.wfLap("post-load basemap");
          // [WF-AUTO-EQUIP] 24.11.2026 — identyfikatory i wyposażenie
          try {
            if (!cadComing)
              mainWindow.autoEquipCheck();
          } catch (e) {
            console.log("WorkField [WF-AUTO-EQUIP]: failed: " + e);
          }
          mainWindow.wfLap("post-load equip");
          // [WF-CRS-DETECT] 24.11.2026 — układy warstw po wartościach. Projekt
          // z DXF sprawdza rysunek sam (dodajRysunekCAD), z przybliżeniem.
          try {
            if (!cadComing)
              mainWindow.crsCheckProject("load");
          } catch (e) {
            console.log("WorkField [WF-CRS-DETECT]: load failed: " + e);
          }
          mainWindow.wfLap("post-load crs");
        });
      }

      // Projekt z rysunku CAD: pusty projekt wlasnie wstal, dokladamy
      // podklad i warstwy robocze. `createEmptyLayer` wpina warstwe do
      // OTWARTEGO projektu, wiec nie dalo sie tego zrobic w kreatorze.
      if (mainWindow.cadRysunek !== "") {
        const rysunek = mainWindow.cadRysunek;
        const uklad = mainWindow.cadUklad;
        const katalog = mainWindow.cadKatalog;
        // Czyscimy OD RAZU: gdyby dokladanie padlo, przy nastepnym
        // otwarciu projektu nie powtorzy sie po cichu.
        mainWindow.cadRysunek = "";
        mainWindow.cadUklad = "";
        mainWindow.cadKatalog = "";
        Qt.callLater(function () {
          mainWindow.zlozProjektZCAD(rysunek, uklad, katalog);
        });
      }

      // Stan projektu WIE o zlepionych wierzcholkach i o edycji
      // topologicznej przy malych obiektach — tylko nikt go nie pytal.
      // Odkladamy na pozniej: przemiata warstwy i liczy obiekty.
      Qt.callLater(function () {
        if (typeof NarzedziaProjektu === "undefined" || !qgisProject)
          return;
        let o = [];
        mainWindow.wfLap(""); // [WF-TIME]
        try {
          const st = mainWindow.wfProjectState(); // [WF-STATE-ONCE]
          o = (st && st.ostrzezenia) ? st.ostrzezenia : [];
        } catch (e) {
          return;
        }
        mainWindow.wfLap("post-load state warnings");
        if (!o.length)
          return;
        // [WF-AUTO-EQUIP] 24.11.2026 — pytanie o uzupełnienie jest otwarte:
        // drugi komunikat o tym samym tylko by straszył.
        if (autoEquipDialog.visible)
          return;
        // Pierwsze ostrzezenie w calosci: sama liczba nie mowi, czy chodzi
        // o brakujacy plik, czy o obrys zwiniety do zera.
        const pierwsze = o[0].opis !== undefined ? o[0].opis : String(o[0]);
        // Przycisk zamiast dluzszego czasu: ostrzezenie o zwijaniu obrysu
        // to nie jest komunikat na sekunde, a wydluzony toast i tak znika
        // zanim sie go przeczyta w rekawicach.
        displayToast(o.length === 1
                     ? pierwsze
                     : qsTr("%1 — i jeszcze %2").arg(pierwsze).arg(o.length - 1),
                     "warning",
                     qsTr("Pokaż"),
                     function () {
                       if (typeof wfAkcje !== "undefined" && wfAkcje.stanProjektu)
                         wfAkcje.stanProjektu();
                     });
      });
      if (path.indexOf("/templates/") !== -1) {
        templateGuardDialog.templatePath = path;
        templateGuardDialog.open();
      }
      mapCanvasMap.unfreeze('projectload');
      busyOverlay.state = "hidden";
      dashBoard.layerTree.unfreeze(true);
      gnssButton.jumpedOnce = false;
      if (qfieldAuthRequestHandler.hasPendingAuthRequest) {
        qfieldAuthRequestHandler.handleLayerLogins();
      } else {
        // project in need of handling layer credentials
        qfieldAuthRequestHandler.isProjectLoading = true;
        messageLogModel.unsuppress({
          "WFS": [],
          "WMS": [],
          "PostGIS": []
        });
      }
      projectInfo.filePath = path;
      stateMachine.state = projectInfo.stateMode;
      platformUtilities.setHandleVolumeKeys(qfieldSettings.digitizingVolumeKeys && stateMachine.state != 'browse');
      let activeLayer = projectInfo.activeLayer;
      if (flatLayerTree.mapTheme != '') {
        const defaultActiveLayer = projectInfo.getDefaultActiveLayerForMapTheme(flatLayerTree.mapTheme);
        if (defaultActiveLayer !== null) {
          activeLayer = defaultActiveLayer;
        }
      }
      if (!qfieldAuthRequestHandler.hasPendingAuthRequest) {
        // only set active layer when not handling layer credentials
        dashBoard.activeLayer = activeLayer;
      }
      drawingTemplateModel.projectFilePath = path;
      mapCanvasBackground.color = mapCanvas.mapSettings.backgroundColor;
      const titleDecorationConfiguration = projectInfo.getTitleDecorationConfiguration();
      titleDecoration.color = titleDecorationConfiguration["color"];
      titleDecoration.style = titleDecorationConfiguration["hasOutline"] === true ? Text.Outline : Text.Normal;
      titleDecoration.styleColor = titleDecorationConfiguration["outlineColor"];
      titleDecorationBackground.color = titleDecorationConfiguration["backgroundColor"];
      titleDecoration.decorationText = titleDecorationConfiguration["text"];
      if (!titleDecoration.isExpressionTemplate) {
        titleDecoration.text = titleDecorationConfiguration["text"];
      }
      const copyrightDecorationConfiguration = projectInfo.getCopyrightDecorationConfiguration();
      copyrightDecoration.color = copyrightDecorationConfiguration["color"];
      copyrightDecoration.style = copyrightDecorationConfiguration["hasOutline"] === true ? Text.Outline : Text.Normal;
      copyrightDecoration.styleColor = copyrightDecorationConfiguration["outlineColor"];
      copyrightDecorationBackground.color = copyrightDecorationConfiguration["backgroundColor"];
      copyrightDecoration.decorationText = copyrightDecorationConfiguration["text"];
      if (!titleDecoration.isExpressionTemplate) {
        copyrightDecoration.text = copyrightDecorationConfiguration["text"];
      }
      const imageDecorationConfiguration = projectInfo.getImageDecorationConfiguration();
      imageDecoration.source = imageDecorationConfiguration["source"];
      imageDecoration.fillColor = imageDecorationConfiguration["fillColor"];
      imageDecoration.strokeColor = imageDecorationConfiguration["strokeColor"];
      const gridDecorationConfiguration = projectInfo.getGridDecorationConfiguration();
      gridDecoration.enabled = false;
      gridDecoration.xInterval = gridDecorationConfiguration["xInterval"];
      gridDecoration.yInterval = gridDecorationConfiguration["yInterval"];
      gridDecoration.xOffset = gridDecorationConfiguration["xOffset"];
      gridDecoration.yOffset = gridDecorationConfiguration["yOffset"];
      gridDecoration.prepareLines = gridDecorationConfiguration["hasLines"];
      gridDecoration.majorLineColor = gridDecorationConfiguration["lineColor"];
      gridDecoration.prepareMarkers = gridDecorationConfiguration["hasMarkers"];
      gridDecoration.markerColor = gridDecorationConfiguration["markerColor"];
      gridDecoration.prepareAnnotations = gridDecorationConfiguration["hasAnnotations"];
      gridDecoration.annotationPrecision = gridDecorationConfiguration["annotationPrecision"];
      gridDecoration.annotationColor = gridDecorationConfiguration["annotationColor"];
      gridDecoration.annotationHasOutline = gridDecorationConfiguration["annotationHasOutline"];
      gridDecoration.annotationOutlineColor = gridDecorationConfiguration["annotationOutlineColor"];
      gridDecoration.enabled = gridDecorationConfiguration["hasLines"] || gridDecorationConfiguration["hasMarkers"];
      recentProjectListModel.reloadModel();
      const cloudProjectId = QfCloudUtils.getProjectId(qgisProject.fileName);
      cloudProjectsModel.currentProjectId = cloudProjectId;
      if (cloudProjectsModel.currentProject) {
        const forceAutoPush = iface.readProjectBoolEntry("qfieldsync", "forceAutoPush", false);
        if (forceAutoPush) {
          cloudProjectsModel.currentProject.forceAutoPush = true;
          cloudProjectsModel.currentProject.autoPushEnabled = true;
          cloudProjectsModel.currentProject.autoPushIntervalMins = iface.readProjectNumEntry("qfieldsync", "forceAutoPushIntervalMins", 30);
        } else {
          cloudProjectsModel.currentProject.forceAutoPush = false;
        }
        switch (cloudProjectsModel.currentProject.userRole) {
        case 'reader':
          stateMachine.state = "browse";
          projectInfo.hasInsertRights = false;
          projectInfo.hasEditRights = false;
          break;
        case 'reporter':
          projectInfo.hasInsertRights = true;
          projectInfo.hasEditRights = false;
          break;
        case 'editor':
        case 'manager':
        case 'admin':
          projectInfo.hasInsertRights = true;
          projectInfo.hasEditRights = true;
          break;
        default:
          projectInfo.hasInsertRights = true;
          projectInfo.hasEditRights = true;
          break;
        }
        if (cloudProjectsModel.layerObserver.deltaFileWrapper.hasError) {
          qfieldCloudPopup.show();
        }
        if (cloudConnection.status === QfCloudConnection.LoggedIn) {
          projectInfo.cloudUserInformation = cloudConnection.userInformation;
          // Refresh cloud project details
          cloudProjectsModel.appendProject(cloudProjectId);
        } else {
          projectInfo.restoreCloudUserInformation();
        }
      } else {
        projectInfo.hasInsertRights = true;
        projectInfo.hasEditRights = true;
      }
      if (stateMachine.state === "digitize" && !qfieldAuthRequestHandler.hasPendingAuthRequest) {
        dashBoard.ensureEditableLayerSelected();
      }
      const distanceString = iface.readProjectEntry("Measurement", "/DistanceUnits", "");
      const decodedDistanceUnits = distanceString !== "" ? UnitTypes.decodeDistanceUnit(distanceString) : Qgis.DistanceUnit.Meters;
      projectInfo.distanceUnits = decodedDistanceUnits !== Qgis.DistanceUnit.Unknown ? decodedDistanceUnits : mapCanvas.mapSettings.destinationCrs.mapUnits;
      const areaString = iface.readProjectEntry("Measurement", "/AreaUnits", "");
      const decodedAreaUnits = areaString !== "" ? UnitTypes.decodeAreaUnit(areaString) : Qgis.AreaUnit.SquareMeters;
      projectInfo.areaUnits = decodedAreaUnits !== Qgis.AreaUnit.Unknown ? decodedAreaUnits : UnitTypes.distanceToAreaUnit(mapCanvas.mapSettings.destinationCrs.mapUnits);
      if (qgisProject.displaySettings) {
        projectInfo.coordinateDisplayCrs = qgisProject.displaySettings.coordinateCrs;
      } else {
        projectInfo.coordinateDisplayCrs = !mapCanvas.mapSettings.destinationCrs.isGeographic && iface.readProjectEntry("PositionPrecision", "/DegreeFormat", "MU") !== "MU" ? QfCoordinateReferenceSystemUtils.wgs84Crs() : mapCanvas.mapSettings.destinationCrs;
      }
      layoutListInstantiator.model.reloadModel();
      geofencer.applyProjectSettings(qgisProject);
      positioningSettings.geofencingPreventDigitizingDuringAlert = iface.readProjectBoolEntry("qfieldsync", "/geofencingShouldPreventDigitizing", false);

      // Location arrow customization
      const locationArrowFillColor = iface.readProjectEntry("qfieldsync", "/locationArrowFillColor", "");
      if (locationArrowFillColor !== "") {
        locationMarker.color = locationArrowFillColor;
      } else {
        locationMarker.color = Qt.darker(QfTheme.positionColor, 1.25);
      }
      const locationArrowOutlineColor = iface.readProjectEntry("qfieldsync", "/locationArrowOutlineColor", "");
      if (locationArrowOutlineColor !== "") {
        locationMarker.strokeColor = locationArrowOutlineColor;
      } else {
        locationMarker.strokeColor = "white";
      }
      const locationArrowSize = iface.readProjectEntry("qfieldsync", "/locationArrowSize", "normal");
      switch (locationArrowSize) {
      case "tiny":
        locationMarker.sizeScale = 0.7;
        break;
      case "big":
        locationMarker.sizeScale = 1.5;
        break;
      case "biggest":
        locationMarker.sizeScale = 2.0;
        break;
      default:
        locationMarker.sizeScale = 1.0;
        break;
      }

      // Coordinate cursor customization
      const coordinateCursorFillColor = iface.readProjectEntry("qfieldsync", "/coordinateCursorFillColor", "");
      if (coordinateCursorFillColor !== "") {
        coordinateLocator.cursorFillColor = coordinateCursorFillColor;
      } else {
        coordinateLocator.cursorFillColor = "#000000";
      }
      const coordinateCursorOutlineColor = iface.readProjectEntry("qfieldsync", "/coordinateCursorOutlineColor", "");
      if (coordinateCursorOutlineColor !== "") {
        coordinateLocator.cursorOutlineColor = coordinateCursorOutlineColor;
      } else {
        coordinateLocator.cursorOutlineColor = "#FFFFFF";
      }
      const coordinateCursorShapeOverride = parseInt(iface.readProjectEntry("qfieldsync", "/coordinateCursorShape", ""));
      coordinateLocator.cursorShape = Qt.binding(() => isNaN(coordinateCursorShapeOverride) ? qfieldSettings.coordinateCursorShape : coordinateCursorShapeOverride);
      const coordinateCursorSize = iface.readProjectEntry("qfieldsync", "/coordinateCursorSize", "normal");
      switch (coordinateCursorSize) {
      case "tiny":
        coordinateLocator.cursorSizeScale = 0.7;
        break;
      case "big":
        coordinateLocator.cursorSizeScale = 1.5;
        break;
      case "biggest":
        coordinateLocator.cursorSizeScale = 2.0;
        break;
      default:
        coordinateLocator.cursorSizeScale = 1.0;
        break;
      }

      mapCanvasTour.startOnFreshRun();
    }

    function onSetMapExtent(extent) {
      mapCanvas.mapSettings.extent = extent;
    }
  }

  Connections {
    target: flatLayerTree

    function onMapThemeChanged() {
      if (!flatLayerTree.isFrozen && flatLayerTree.mapTheme != '') {
        const defaultActiveLayer = projectInfo.getDefaultActiveLayerForMapTheme(flatLayerTree.mapTheme);
        if (defaultActiveLayer !== null) {
          dashBoard.activeLayer = defaultActiveLayer;
        }
      }
    }
  }

  Connections {
    target: bookmarkModel

    function onRequestJumpToPoint(center, scale, handleMargins) {
      mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
    }
  }

  QfProjectInfo {
    id: projectInfo
    objectName: "projectInfo"

    mapSettings: mapCanvas.mapSettings
    layerTree: dashBoard.layerTree
    trackingModel: trackings.model

    property var distanceUnits: Qgis.DistanceUnit.Meters
    property var areaUnits: Qgis.AreaUnit.SquareMeters
    property var coordinateDisplayCrs: QfCoordinateReferenceSystemUtils.wgs84Crs()

    property bool hasInsertRights: true
    property bool hasEditRights: true

    property bool insertRights: hasInsertRights
    property bool editRights: hasEditRights
  }

  QfMessageLog {
    id: messageLog
    objectName: 'messageLog'

    anchors.fill: parent

    model: messageLogModel

    onFinished: {
      visible = false;
    }

    Component.onCompleted: {
      focusstack.addFocusTaker(this);
      unreadMessages = messageLogModel.rowCount() !== 0;
    }
  }

  // [WF-SHAPE-VARIANTS] Wersje uzbrojonej figury — lista w dół pod jej przyciskiem
  // w szufladzie kształtów. Otwiera się sama; zakładka pod spodem ją zwija.
  Item {
    id: panelWariantow

    readonly property string grupa: mainToolbar.grupaKsztaltu(mainToolbar.trybKsztaltu)
    readonly property var przycisk: grupa === "prostokat" ? ksztaltProstokatButton : (grupa === "okrag" ? ksztaltOkragButton : (grupa === "krzywa" ? ksztaltKrzywaButton : null))
    property bool zwiniete: settings.valueBool('WorkField/wariantyZwiniete', false)
    property real px: 0
    property real py: 0

    function przelicz() {
      if (!przycisk || !panelWariantow.parent)
        return;
      const p = przycisk.mapToItem(panelWariantow.parent, 0, przycisk.height + 6);
      px = p.x;
      py = p.y;
    }

    z: 900
    visible: przycisk !== null && przycisk.visible && stateMachine.state === "digitize" && !mainToolbar.edycjaGeometrii && !screenLocker.enabled
    x: px
    y: py
    width: kolumnaWariantow.width
    height: kolumnaWariantow.height

    // follows the drawer (it slides and scrolls)
    Timer {
      interval: 250
      repeat: true
      running: panelWariantow.visible
      triggeredOnStart: true
      onTriggered: panelWariantow.przelicz()
    }

    Column {
      id: kolumnaWariantow
      spacing: 4

      Repeater {
        model: !panelWariantow.zwiniete && mainToolbar.wariantyWersja >= 0 ? mainToolbar.wariantyGrupy(panelWariantow.grupa) : []

        delegate: Rectangle {
          required property var modelData
          readonly property bool wybrany: mainToolbar.wariantWybrany(modelData)

          width: Math.max(150, etykietaWariantu.implicitWidth + 32)
          height: 40
          radius: 20
          color: wybrany ? QfTheme.mainColor : QfTheme.toolButtonBackgroundColor
          border.width: wybrany ? 2 : 0
          border.color: "#39ff14"

          Text {
            id: etykietaWariantu
            anchors.centerIn: parent
            text: modelData.l
            color: "white"
            font: QfTheme.tipFont
          }

          MouseArea {
            anchors.fill: parent
            onClicked: {
              digitizingToolbar.haptyka(15);
              mainToolbar.wybierzWariant(modelData);
            }
          }
        }
      }

      // fold / unfold
      Rectangle {
        width: 44
        height: 26
        radius: 13
        color: QfTheme.toolButtonBackgroundColor

        Text {
          anchors.centerIn: parent
          text: panelWariantow.zwiniete ? "▾" : "▴"
          color: "white"
          font: QfTheme.strongTipFont
        }

        MouseArea {
          anchors.fill: parent
          onClicked: {
            panelWariantow.zwiniete = !panelWariantow.zwiniete;
            settings.setValue('WorkField/wariantyZwiniete', panelWariantow.zwiniete);
          }
        }
      }
    }
  }

  // ===== [WF-SHOW-ME] „POKAŻ MNIE” (23.10.2026) =====
  //
  // Uwaga z terenu 12: po przesunięciu mapy albo zoomie pozycja ucieka z ekranu
  // i nie wiadomo, gdzie się stoi. Gdy pozycja z odbiornika jest poza ekranem,
  // na krawędzi mapy stoi strzałka w jej stronę z odległością, w kolorze jakości
  // (FIX zielony, FLOAT żółty, gorzej czerwony). Tapnięcie: mapa wraca na pozycję.
  Item {
    id: pokazMnie

    readonly property var stan: {
      const out = { "poza": false };
      const ms = mapCanvas.mapSettings;
      // read only to re-evaluate on pan and zoom
      const zasieg = ms ? ms.visibleExtent : null;
      const pos = positionSource.projectedPosition;
      if (!ms || !zasieg || !positionSource.active || !pos || !pos.x || stateMachine.state === "3d")
        return out;
      const w = mapCanvas.width;
      const h = mapCanvas.height;
      const p = ms.coordinateToScreen(pos);
      const m = 24;
      if (p.x >= m && p.x <= w - m && p.y >= m && p.y <= h - m)
        return out;
      // the arrow stands on a frame kept clear of the toolbars on the sides
      const cx = w / 2;
      const cy = h / 2;
      const dx = p.x - cx;
      const dy = p.y - cy;
      const l = 84, r = w - 84, t = 76, b = h - 120;
      let s = 1e9;
      if (dx > 0)
        s = Math.min(s, (r - cx) / dx);
      if (dx < 0)
        s = Math.min(s, (l - cx) / dx);
      if (dy > 0)
        s = Math.min(s, (b - cy) / dy);
      if (dy < 0)
        s = Math.min(s, (t - cy) / dy);
      const c = ms.screenToCoordinate(Qt.point(cx, cy));
      let dist = Math.sqrt(Math.pow(pos.x - c.x, 2) + Math.pow(pos.y - c.y, 2));
      if (ms.destinationCrs && ms.destinationCrs.isGeographic)
        dist = dist * 111320 * Math.cos(pos.y * Math.PI / 180);
      return { "poza": true, "x": cx + dx * s, "y": cy + dy * s, "kat": Math.atan2(dy, dx) * 180 / Math.PI, "dist": dist };
    }

    readonly property int jakosc: positionSource.positionInformation ? positionSource.positionInformation.quality : 0
    readonly property bool almostFix: jakosc === 5 && rtkStraznik.stan === 6 // [WF-ALMOST-FIX]
    readonly property color kolor: jakosc === 4 ? "#43a047" : (almostFix ? "#9ccc65" : (jakosc === 5 ? "#fbc02d" : (rtkStraznik.bylRtk ? "#e53935" : QfTheme.positionColor)))
    readonly property color tusz: jakosc === 5 ? "black" : "white"

    function odleglosc(d) {
      if (d >= 1000)
        return (d / 1000).toFixed(d >= 10000 ? 0 : 1) + " km";
      if (d >= 1)
        return Math.round(d) + " m";
      return Math.round(d * 100) + " cm";
    }

    x: mapCanvas.x
    y: mapCanvas.y
    width: mapCanvas.width
    height: mapCanvas.height
    visible: stan.poza === true && !screenLocker.enabled

    Rectangle {
      id: strzalkaPokazMnie

      // [WF-SHOW-ME] kept fully on screen (was cut at the right edge)
      x: Math.max(8, Math.min(pokazMnie.width - width - 8, (pokazMnie.stan.x || 0) - width / 2))
      y: Math.max(8, Math.min(pokazMnie.height - height - 8, (pokazMnie.stan.y || 0) - height / 2))
      width: wierszPokazMnie.implicitWidth + 24
      height: 48
      radius: 24
      color: pokazMnie.kolor
      border.width: 2
      border.color: "white"

      Row {
        id: wierszPokazMnie
        anchors.centerIn: parent
        spacing: 8

        // [WF-SHOW-ME] drawn arrow — "➤" became a colour emoji on Android
        Shape {
          anchors.verticalCenter: parent.verticalCenter
          width: 26
          height: 26
          rotation: pokazMnie.stan.kat || 0

          ShapePath {
            fillColor: pokazMnie.tusz
            strokeColor: "transparent"
            startX: 25
            startY: 13
            PathLine {
              x: 2
              y: 2
            }
            PathLine {
              x: 8
              y: 13
            }
            PathLine {
              x: 2
              y: 24
            }
            PathLine {
              x: 25
              y: 13
            }
          }
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: qsTr("Pokaż mnie · %1").arg(pokazMnie.odleglosc(pokazMnie.stan.dist || 0))
          font: QfTheme.strongTipFont
          color: pokazMnie.tusz
        }
      }

      MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        onClicked: {
          const sila = settings.valueInt('WorkField/haptykaSila', 3);
          if (sila > 0)
            platformUtilities.vibrate(30 * sila);
          gnssButton.centerOnPosition();
        }
      }
    }
  }

  // ===== [WF-SOUNDS] DŹWIĘKI I OSTRZEŻENIA RTK (23.10.2026) =====
  //
  // Uwagi z terenu 8 i 9 (tester: „WAŻNE”). Zestaw „WTK” zatwierdzony 23.10, 14:25:
  // zdarzenie dobre = fraza z rozwiązaniem, złe = fraza urwana przed akordem.
  // Ustawienia → Teren: dźwięk (głośność, długość ostrzeżeń) i haptyka (siła)
  // niezależnie od siebie. Dwa odtwarzacze: przycisk nie przerywa ostrzeżenia RTK.
  Item {
    id: dzwieki

    readonly property var pliki: ({
        "start": "rtk_start",
        "fix": "rtk_fix",
        "utrataFix": "rtk_utrata_fix",
        "float": "rtk_float",
        "almostFix": "rtk_prawie_fix", // [WF-ALMOST-FIX]
        "prog": "rtk_prog",
        "brak": "rtk_brak",
        "bezFix": "pkt_bez_fix",
        "wierzcholek": "btn_wierzcholek",
        "magnes": "btn_magnes",
        "ok": "btn_ok",
        "anuluj": "btn_anuluj",
        "cofnij": "btn_cofnij",
        "usun": "btn_usun"
      })
    readonly property var rtk: ["start", "fix", "utrataFix", "float", "almostFix", "prog", "brak", "bezFix"]

    function czyWlaczone(nazwa) {
      if (!settings.valueBool('WorkField/dzwiekiWlaczone', true))
        return false;
      if (rtk.indexOf(nazwa) >= 0)
        return settings.valueBool('WorkField/ostrzezeniaRtk', true);
      return settings.valueBool('WorkField/dzwiekiPrzyciskow', true);
    }

    //! Plays one sound. `wymus` — also when sounds are off (the test buttons).
    function zagraj(nazwa, wymus) {
      if (!pliki[nazwa] || (!wymus && !czyWlaczone(nazwa)))
        return;
      const ostrzezenie = rtk.indexOf(nazwa) >= 0;
      const gracz = ostrzezenie ? graczRtk : graczPrzyciskow;
      gracz.zatrzymaj();
      const player = gracz.player(); // [WF-LAZY-SOUNDS]
      player.audioOutput.volume = Math.max(0, Math.min(100, settings.valueInt('WorkField/dzwiekiGlosnosc', 70))) / 100;
      player.source = "qrc:/sounds/wtk/" + pliki[nazwa] + ".mp3";
      player.play();
      // the length setting cuts long RTK phrases with a short fade
      if (ostrzezenie && nazwa !== "bezFix")
        gracz.wycisz(parseFloat(settings.value('WorkField/dzwiekiDlugosc', '4')) * 1000);
    }

    function wibruj(baza) {
      const sila = settings.valueInt('WorkField/haptykaSila', 3);
      if (sila > 0 && typeof platformUtilities !== "undefined")
        platformUtilities.vibrate(baza * sila);
    }

    //! Sound + haptics (RTK) + one plain sentence.
    function zdarzenie(nazwa, tekst, rodzaj) {
      zagraj(nazwa, false);
      if (rtk.indexOf(nazwa) >= 0)
        wibruj(nazwa === "fix" || nazwa === "start" ? 40 : (nazwa === "almostFix" ? 60 : 100)); // [WF-ALMOST-FIX]
      if (tekst)
        displayToast(tekst, rodzaj || "info");
    }

    // WorkFieldGIS 24.11.2026 — [WF-LAZY-SOUNDS] odtwarzacz powstaje przy pierwszym dźwięku,
    // nie przy starcie. Pierwszy MediaPlayer uruchamia silnik Qt Multimedia: w profilu startu
    // (qmlprofiler, laptop) kosztowało to ok. 0,5 s, czyli ok. 20% tworzenia okna. Przy
    // wyłączonych dźwiękach silnik nie startuje wcale. Pierwszy dźwięk w sesji zagra z tym
    // jednorazowym opóźnieniem.
    component Gracz: Item {
      function player() {
        playerLoader.active = true;
        return playerLoader.item;
      }

      function zatrzymaj() {
        wyciszanie.stop();
        zegar.stop();
        if (playerLoader.item)
          playerLoader.item.stop();
      }

      function wycisz(ms) {
        zegar.interval = Math.max(300, ms - 600);
        zegar.restart();
      }

      Loader {
        id: playerLoader
        active: false
        sourceComponent: Component {
          MediaPlayer {
            audioOutput: AudioOutput {}
          }
        }
      }

      Timer {
        id: zegar
        repeat: false
        onTriggered: wyciszanie.start()
      }

      NumberAnimation {
        id: wyciszanie
        target: playerLoader.item ? playerLoader.item.audioOutput : null
        property: "volume"
        to: 0
        duration: 600
        onFinished: {
          if (playerLoader.item)
            playerLoader.item.stop();
        }
      }
    }

    Gracz {
      id: graczRtk
    }

    Gracz {
      id: graczPrzyciskow
    }
  }

  // [WF-SOUNDS] Strażnik jakości RTK — co sekundę patrzy na jakość (GGA):
  // 4 = FIX, 5 = FLOAT, 2 = DGPS, 1 = pojedyncza, 0 = brak. Ostrzega dopiero,
  // gdy w tej sesji odbiornik podał RTK (telefon bez RTK nie dostaje alarmów).
  // Zmiana stanu liczy się po 2 s — chwilowe mignięcie FIX/FLOAT nie gra.
  Item {
    id: rtkStraznik

    property int stan: -2
    property int kandydat: -2
    property int powtorzen: 0
    property bool bylRtk: false
    property double ostatniFloat: 0
    property double ostatniProg: 0
    // [WF-ALMOST-FIX] accuracy threshold [cm] (Settings → Teren); read again every
    // second, so the label and the guard follow a change in the settings at once
    property int thresholdCm: settings.valueInt('WorkField/rtkProgCm', 3)

    //! 4 = FIX, 5 = FLOAT, 6 = almost FIX (FLOAT within the accuracy threshold),
    //! 2 = DGPS, 1 = single, 0 = nothing
    function klasa() {
      const pi = positionSource.positionInformation;
      if (!positionSource.active || !pi || !pi.latitudeValid)
        return 0;
      const q = pi.quality;
      if (q === 5) {
        // [WF-ALMOST-FIX] 1 cm of hysteresis: accuracy wavering around the
        // threshold does not switch the sound every few seconds
        const c = cm();
        if (c >= 0 && (c <= thresholdCm || (stan === 6 && c <= thresholdCm + 1)))
          return 6;
        return 5;
      }
      if (q === 4)
        return q;
      if (q === 2 || q === 9)
        return 2;
      return q > 0 ? 1 : 0;
    }

    function cm() {
      const pi = positionSource.positionInformation;
      return pi && pi.haccValid ? Math.round(pi.hacc * 100) : -1;
    }

    function zCm(c) {
      return c >= 0 ? qsTr(", %1 cm").arg(c) : "";
    }

    function sprawdz() {
      thresholdCm = settings.valueInt('WorkField/rtkProgCm', 3); // [WF-ALMOST-FIX]
      const k = klasa();
      if (!bylRtk) {
        if (k >= 4) {
          bylRtk = true;
          stan = k;
          ostatniFloat = Date.now();
          dzwieki.zdarzenie("start", k === 4 ? qsTr("Odbiornik RTK: FIX%1.").arg(zCm(cm())) : (k === 6 ? qsTr("Odbiornik RTK: prawie FIX — FLOAT, ale dokładność %1 cm mieści się w progu %2 cm.").arg(cm()).arg(thresholdCm) : qsTr("Odbiornik RTK: FLOAT%1 — poczekaj na FIX.").arg(zCm(cm()))), k === 5 ? "warning" : "info");
        }
        return;
      }
      if (k !== stan) {
        if (k === kandydat) {
          powtorzen++;
        } else {
          kandydat = k;
          powtorzen = 1;
        }
        if (powtorzen < 2)
          return;
        const previous = stan; // [WF-ALMOST-FIX]
        stan = k;
        ostatniFloat = Date.now();
        if (k === 4)
          dzwieki.zdarzenie("fix", qsTr("FIX odzyskany%1. Możesz mierzyć.").arg(zCm(cm())), "info");
        else if (k === 6)
          dzwieki.zdarzenie("almostFix", qsTr("Prawie FIX — odbiornik podaje FLOAT, ale dokładność %1 cm mieści się w progu %2 cm.").arg(cm()).arg(thresholdCm), "info"); // [WF-ALMOST-FIX]
        else if (k === 5 && previous === 6)
          dzwieki.zdarzenie("float", qsTr("FLOAT%1 — dokładność ponad próg %2 cm. Poczekaj na FIX.").arg(zCm(cm())).arg(thresholdCm), "warning");
        else if (k === 5)
          dzwieki.zdarzenie("utrataFix", qsTr("Utrata FIX — FLOAT%1. Odejdź na chwilę na otwarty teren.").arg(zCm(cm())), "warning");
        else if (k === 0)
          dzwieki.zdarzenie("brak", qsTr("Brak pozycji z odbiornika."), "error");
        else
          dzwieki.zdarzenie("utrataFix", qsTr("Utrata FIX — %1. Nie mierz teraz.").arg(k === 2 ? "DGPS" : qsTr("pozycja pojedyncza")), "warning");
        return;
      }
      kandydat = k;
      powtorzen = 0;
      const teraz = Date.now();
      if (k === 5 && teraz - ostatniFloat > settings.valueInt('WorkField/rtkFloatCo', 20) * 1000) {
        ostatniFloat = teraz;
        dzwieki.zdarzenie("float", qsTr("Nadal FLOAT%1.").arg(zCm(cm())), "warning");
      }
      // [WF-ALMOST-FIX] the same reminder interval, its own (calmer) sound
      if (k === 6 && teraz - ostatniFloat > settings.valueInt('WorkField/rtkFloatCo', 20) * 1000) {
        ostatniFloat = teraz;
        dzwieki.zdarzenie("almostFix", qsTr("Nadal prawie FIX — FLOAT, %1 cm.").arg(cm()), "info");
      }
      const prog = thresholdCm;
      if (k === 4 && cm() > prog && teraz - ostatniProg > 30000) {
        ostatniProg = teraz;
        dzwieki.zdarzenie("prog", qsTr("FIX, ale dokładność %1 cm — ponad próg %2 cm.").arg(cm()).arg(prog), "warning");
      }
    }

    function wyzeruj() {
      stan = -2;
      kandydat = -2;
      powtorzen = 0;
      bylRtk = false;
    }

    Timer {
      interval: 1000
      repeat: true
      running: positionSource.active
      onTriggered: rtkStraznik.sprawdz()
    }

    Connections {
      target: positionSource
      function onActiveChanged() {
        if (!positionSource.active)
          rtkStraznik.wyzeruj();
      }
    }
  }

  QfBadLayerItem {
    id: badLayersView
    visible: false
  }

  Item {
    id: layerLogin

    Connections {
      target: qfieldAuthRequestHandler

      function onShowLoginDialog(realm, title) {
        loginDialog.realm = realm || "";
        loginDialog.credentialTitle = title;
        badLayersView.visible = false;
        loginDialogPopup.open();
      }

      function onReloadEverything() {
        iface.reloadProject();
      }

      function onShowLoginBrowser(url) {
        if (qfieldAuthRequestHandler.isProjectLoading) {
          browserPopup.url = url;
          browserPopup.fullscreen = false;
          browserPopup.clearCookiesOnOpen = true;
          browserPopup.open();
        } else {
          Qt.openUrlExternally(url);
        }
      }

      function onHideLoginBrowser() {
        browserPopup.close();
      }
    }

    Connections {
      target: browserPopup

      function onCancel() {
        qfieldAuthRequestHandler.abortAuthBrowser();
        browserPopup.close();
      }
    }

    QfBrowserPanel {
      id: browserPopup
      objectName: "browserPopup"
      parent: Overlay.overlay
    }

    QfPopup {
      id: loginDialogPopup
      parent: Overlay.overlay
      width: parent.width - QfTheme.popupScreenEdgeHorizontalMargin * 2
      height: parent.height - Math.max(QfTheme.popupScreenEdgeVerticalMargin * 2, mainWindow.sceneTopMargin * 2 + 4, mainWindow.sceneBottomMargin * 2 + 4)
      x: QfTheme.popupScreenEdgeHorizontalMargin
      y: (mainWindow.height - height) / 2
      closePolicy: Popup.CloseOnEscape

      QfLayerLoginDialog {
        id: loginDialog
        anchors.fill: parent
        visible: true
        inCancelation: false

        property string realm: ""

        onEnter: (username, password) => {
          qfieldAuthRequestHandler.enterCredentials(loginDialog.realm, username, password);
          inCancelation = false;
          loginDialogPopup.close();
        }

        onCancel: {
          inCancelation = true;
          loginDialogPopup.close();
        }
      }

      onClosed: {
        // handled here with parameter inCancelation because the loginDialog needs to be closed before the signal is fired
        qfieldAuthRequestHandler.loginDialogClosed(loginDialog.realm, loginDialog.inCancelation);
      }
    }
  }

  QfTrackerSettings {
    id: trackerSettings
    objectName: "trackerSettings"

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfTrackerFeatureForm {
    id: trackerFeatureForm

    onRequestJumpToPoint: function (center, scale, handleMargins) {
      mapCanvasMap.jumpTo(center, scale, -1, handleMargins);
    }
  }

  QfCloudConnection {
    id: cloudConnection
    objectName: "cloudConnection"

    property int previousStatus: QfCloudConnection.Disconnected

    onStatusChanged: {
      if (cloudConnection.status === QfCloudConnection.Disconnected && previousStatus === QfCloudConnection.LoggedIn) {
        displayToast(qsTr('Signed out'));
        qfieldCloudStatus.refresh();
      } else if (cloudConnection.status === QfCloudConnection.Connecting) {
        displayToast(qsTr('Connecting...'));
      } else if (cloudConnection.status === QfCloudConnection.LoggedIn) {
        displayToast(qsTr('Signed in'));
        if (QfCloudUtils.hasPendingAttachments(cloudConnection.username)) {
          // Go ahead and upload pending attachments in the background
          platformUtilities.uploadPendingAttachments(cloudConnection);
        }
        const cloudProjectId = QfCloudUtils.getProjectId(qgisProject.fileName);
        if (cloudProjectId) {
          projectInfo.cloudUserInformation = userInformation;
          // Refresh cloud project details
          cloudProjectsModel.appendProject(cloudProjectId);
        }
        // Reload recent projects to insure only current user projects are visible
        recentProjectListModel.reloadModel();
      }
      previousStatus = cloudConnection.status;
    }

    onLoginFailed: function (reason) {
      qfieldCloudStatus.refresh();
      displayToast(reason);
    }
  }

  QfCloudProjectsModel {
    id: cloudProjectsModel
    objectName: "cloudProjectsModel"

    cloudConnection: cloudConnection
    layerObserver: layerObserverAlias
    gpkgFlusher: gpkgFlusherAlias

    onProjectDownloaded: (projectId, projectName, projectOwner, hasError, errorString) => {
      if (hasError) {
        const ownerIsUser = cloudConnection.username === projectOwner;
        if (errorString.indexOf(`"code":"${QFieldCloudUtils.errorCodeOverQuota}"`) >= 0) {
          if (ownerIsUser && cloudConnection.url == cloudConnection.defaultUrl && Qt.platform !== "ios") {
            displayToast(qsTr("Project %1 cannot be packaged as your available storage is full.").arg(projectName), 'info', qsTr('Upgrade storage'), function () {
              Qt.openUrlExternally('https://app.qfield.cloud/plans');
            });
          } else {
            displayToast(qsTr("Project %1 cannot be packaged as the project owner's available storage is full.").arg(projectName), 'warning');
          }
        } else if (errorString.indexOf(`"code":"${QFieldCloudUtils.errorCodePlanInsufficient}"`) >= 0) {
          if (ownerIsUser && cloudConnection.url == cloudConnection.defaultUrl && Qt.platform !== "ios") {
            displayToast(qsTr("Project %1 cannot be downloaded as your subscription plan is insufficient.").arg(projectName), 'info', qsTr('Upgrade plan'), function () {
              Qt.openUrlExternally('https://app.qfield.cloud/plans');
            });
          } else {
            displayToast(qsTr("Project %1 cannot be downloaded as the project owner's subscription plan is insufficient.").arg(projectName), 'warning');
          }
        } else {
          displayToast(qsTr("Project %1 failed to download").arg(projectName), 'error');
          qfieldCloudStatus.refresh();
        }
      } else if (qfieldCloudScreen.visible || qfieldCloudPopup.visible || welcomeScreen.visible) {
        displayToast(qsTr("Project %1 successfully downloaded, it's now available to open").arg(projectName));
      }
    }

    onPushFinished: (projectId, isDownloadingProject, hasError, errorString) => {
      if (hasError) {
        qfieldCloudStatus.refresh();
        displayToast(qsTr("Changes failed to reach QFieldCloud: %1").arg(errorString), 'error');
        return;
      }
      if (!isDownloadingProject && (qfieldCloudScreen.visible || qfieldCloudPopup.visible || welcomeScreen.visible)) {
        displayToast(qsTr("Changes successfully pushed to QFieldCloud"));
      }
      if (QfCloudUtils.hasPendingAttachments(cloudConnection.username)) {
        // Go ahead and upload pending attachments in the background
        platformUtilities.uploadPendingAttachments(cloudConnection);
      }
    }

    onWarning: message => {
      displayToast(message);
    }
  }

  QfCloudDeltaHistory {
    id: qfieldCloudDeltaHistory
    objectName: "qfieldCloudDeltaHistory"

    model.cloudConnection: cloudConnection

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfCloudStatus {
    id: qfieldCloudStatus
    objectName: "qfieldCloudStatus"
    url: cloudConnection.url
  }

  QfWelcomeScreen {
    id: welcomeScreen
    objectName: "welcomeScreen"
    visible: !iface.hasProjectOnLaunch()

    model: QfRecentProjectListModel {
      id: recentProjectListModel
    }

    anchors.fill: parent

    onShowAbout: {
      aboutDialog.visible = true;
    }

    // [WF-FILE-BROWSER] 24.10.2026 — the start screen opens a project the
    // same way as the menu: the "Files" window (was the QField "local files")
    onShowLocalDataPicker: wfAkcje.otworzProjekt()

    onShowQFieldCloudScreen: {
      qfieldCloudStatus.refresh();
      qfieldCloudScreen.visible = true;
    }

    onShowSettings: {
      qfieldSettings.reset();
      qfieldSettings.visible = true;
    }

    onShowProjectCreationScreen: {
      projectCreationScreenLoader.active = true; // [WF-LAZY-WIZARD]
      projectCreationScreenLoader.item.show();
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  // WorkFieldGIS 24.11.2026 — [WF-LAZY-WIZARD] kreator „Utwórz nowy projekt” z QField
  // powstaje dopiero przy pierwszym otwarciu. W WFG nie ma do niego przycisku
  // (QfWelcomeScreen nie emituje showProjectCreationScreen), a dotąd jego 632 linie
  // QML tworzyły się przy każdym starcie aplikacji. Pierwszy krok refaktoryzacji
  // okna głównego (claude/REFAKTOR_okno_glowne_plan_2026-11-24.md, R2.1).
  Loader {
    id: projectCreationScreenLoader
    active: false
    width: parent.width
    height: parent.height
    sourceComponent: Component {
      QfProjectCreationScreen {
        id: projectCreationScreen
        objectName: "projectCreationScreen"

        visible: false
        focus: visible
        width: parent.width
        height: parent.height

        onTriggerConnection: {
          qfieldCloudPopup.pendingAction = "connect";
          qfieldCloudPopup.show();
        }

        onTriggerCloudify: (title, path) => {
          iface.clearProject();
          cloudProjectsModel.currentProjectId = "";
          qfieldCloudPopup.cloudify(title, QfFileUtils.absolutePath(path));
        }

        onTriggerProjectLoad: (title, path) => {
          iface.loadFile(path, title);
        }

        Component.onCompleted: focusstack.addFocusTaker(this)
      }
    }
  }

  QfCloudScreen {
    id: qfieldCloudScreen
    objectName: "qfieldCloudScreen"

    anchors.fill: parent
    visible: false
    focus: visible

    cloudServiceStatus: qfieldCloudStatus

    onFinished: {
      visible = false;
    }

    Component.onCompleted: focusstack.addFocusTaker(this)

    onViewProjectFolder: projectPath => fileBrowser.openAt(projectPath) // [WF-FILE-BROWSER]
  }

  QfCloudPopup {
    id: qfieldCloudPopup
    objectName: "qfieldCloudPopup"

    visible: false
    focus: visible
    parent: Overlay.overlay

    width: parent.width
    height: parent.height

    cloudServiceStatus: qfieldCloudStatus

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfCloudPackageLayersFeedback {
    id: cloudPackageLayersFeedback
    visible: false
  }

  QfLocalDataPickerScreen {
    id: qfieldLocalDataPickerScreen

    readonly property var rasterExtensions: ["tif", "tiff", "asc", "vrt", "jp2", "img", "jpg", "png", "webp"]

    onDatasetPicked: path => {
      const ext = path.split(".").pop().toLowerCase();
      if (rasterExtensions.indexOf(ext) !== -1) {
        const layerName = path.split("/").pop();
        if (iface.addRasterLayerToProject(path, layerName, "")) {
          displayToast(qsTr("Wczytano warstwę rastrową: %1").arg(layerName));
        } else {
          displayToast(qsTr("Nie udało się wczytać rastra %1").arg(layerName), "error");
        }
        qfieldLocalDataPickerScreen.visible = false;
        return;
      }
      subLayerPicker.openFor(path);
    }

    onVisibleChanged: {
      if (!visible)
        pickerMode = false;
    }
    objectName: "qfieldLocalDataPickerScreen"

    anchors.fill: parent
    visible: false
    focus: visible

    onFinished: loading => {
      visible = false;
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfLegendScreen {
    id: legendScreen
    t: Theme
    layerTree: flatLayerTree
    activeLayer: dashBoard.activeLayer
    allowActiveLayerChange: !digitizingToolbar.isDigitizing
    mapSettings: mapCanvas.mapSettings
    anchors.fill: parent
    focus: visible

    onFinished: visible = false
  }

  QfDataDrawer {
    id: dataDrawer
    t: Theme
    layerTree: flatLayerTree
    activeLayer: dashBoard.activeLayer

    onLayerActivated: layer => {
      dashBoard.activeLayer = layer;
      projectInfo.activeLayer = layer;
    }

    // [WF-FILE-BROWSER] 24.10.2026 — "Dodaj z pliku": the "Files" window;
    // the chosen file goes the old way (datasetPicked: raster or sublayers)
    onAddExistingRequested: {
      fileBrowser.pickFile({
                             "title": qsTr("Dodaj dane z pliku"),
                             "pattern": /\.(gpkg|shp|geojson|json|kml|kmz|gpx|csv|fgb|sqlite|mbtiles|dxf|tif|tiff|asc|vrt|jp2|img|webp)$/i,
                             "place": "projekt",
                             "confirmText": qsTr("Dodaj"),
                             "done": function (sciezka) {
                               qfieldLocalDataPickerScreen.datasetPicked(sciezka);
                             }
                           });
    }

  }

  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-ENTRY] — jedno okno podkładów (katalog). Wejść jest kilka
  // (lewa szuflada, karta modułu, „Jak zacząć”); okno pośrednie QfPodklady usunięte z drogi.
  QfBasemapScreen {
    id: basemapScreen
    t: Theme
  }

  QfDaneWysokosciowe {
    id: oknoDaneWysokosciowe
    t: Theme
  }

  QfLayerFieldsScreen {
    id: layerFieldsScreen
    t: Theme
  }

  QfNoweZadanie {
    id: noweZadanie
    t: Theme
    onUtworzono: sciezka => {
      iface.loadFile(sciezka + "/projekt.qgs");
    }
  }

  // WorkField 18.08.2026: drugi czasownik tworzenia — projekt w istniejacym
  // zleceniu (kaskada zleceniodawca→teren→zlecenie). claude/MODEL_ZLECENIA.md
  QfNowyProjekt {
    id: nowyProjekt
    t: Theme
    onUtworzono: sciezka => {
      iface.loadFile(sciezka + "/projekt.qgs");
    }
  }

  QfWymianaLokalna {
    id: wymianaLokalna
    t: Theme
  }

  QfPhotoGallery {
    id: photoGallery
    t: Theme
  }

  QfColorPicker {
    id: colorPicker
    t: Theme
  }

  QfProjektZCAD {
    id: kreatorCAD
    objectName: "kreatorCAD"
  }

  QfWarstwyRysunku {
    id: oknoWarstwRysunku
  }

  QfBlokiCAD {
    id: oknoBlokowCAD
  }

  QfOpisyCAD {
    id: oknoOpisowCAD
  }

  QfWarstwiceCAD {
    id: oknoWarstwicCAD
  }

  QfImportCAD {
    id: oknoImportuCAD
  }

  QfGeoreferencja {
    id: oknoGeoreferencji
  }

  // WorkFieldGIS 22.10.2026 — „Gdzie zakładać projekty?”. Pytamy RAZ, przy
  // pierwszym nowym projekcie, i tylko gdy telefon ma kartę SD. Okna
  // zakładania projektu wołają `miejsceProjektu.upewnijSie()` przy otwarciu,
  // a katalog biorą z `iface.katalogNowychProjektow()` dopiero przy „Utwórz”.
  // [WF-WINDOW-FRAME] 24.10.2026 — common frame: ✕/✓ (or ←) in the title bar, scrolling body
  QfWindowFrame {
    id: miejsceProjektu

    title: qsTr("Gdzie zakładać projekty?")
    // each place button chooses and closes at once — nothing to confirm;
    // as before (NoAutoClose) a place must be chosen: no ← here
    exitMode: "close"
    leaveVisible: false
    closePolicy: Popup.NoAutoClose

    property var miejsca: []

    function upewnijSie() {
      if (!iface.trzebaZapytacOMiejsce())
        return;
      miejsca = iface.miejscaProjektow();
      zapamietajMiejsce.checked = true;
      open();
    }

    function wybierz(rodzaj) {
      if (zapamietajMiejsce.checked)
        iface.ustawMiejsceDomyslne(rodzaj);
      else
        iface.ustawMiejsceSesji(rodzaj);
      close();
      displayToast(rodzaj === "karta" ? qsTr("Nowe projekty: na karcie SD") : qsTr("Nowe projekty: w pamięci telefonu"));
    }

    // opened over other windows (templateGuardDialog.onOpened, project creation)
    z: 10000
    bodySpacing: 10

    Label {
      Layout.fillWidth: true
      text: qsTr("Telefon ma kartę SD. Na karcie jest zwykle więcej miejsca, ale bywa wolniejsza, a po jej wyjęciu projekty są niedostępne. Odinstalowanie aplikacji kasuje projekty w obu miejscach.")
      font: Theme.tipFont
      color: Theme.secondaryTextColor
      wrapMode: Text.WordWrap
    }

    Repeater {
      model: miejsceProjektu.miejsca

      delegate: Button {
        required property var modelData
        Layout.fillWidth: true
        Layout.preferredHeight: 56
        text: modelData.nazwa + " — " + Number(modelData.wolneGb).toFixed(1) + qsTr(" GB wolne")
        font: Theme.defaultFont
        onClicked: miejsceProjektu.wybierz(modelData.rodzaj)
      }
    }

    CheckBox {
      id: zapamietajMiejsce
      Layout.fillWidth: true
      text: qsTr("Zapamiętaj jako domyślne (zmienisz w Ustawieniach → Zaawansowane)")
      font: Theme.tipFont
      checked: true
    }
  }

  // ── znaczniki punktow dopasowania NA MAPIE ──────────────────────
  // Trwale, przez caly czas dopasowywania - inaczej nie widac, ktore
  // miejsca w terenie sa juz wziete i latwo wskazac drugi raz to samo.
  // Krzyz z kropka w srodku i numerem obok; biala podkladka, bo pod
  // spodem moze byc wszystko - ortofoto, ciemna mapa, biala kartka.
  Item {
    anchors.fill: mapCanvas
    visible: oknoGeoreferencji.obraz !== ""
    z: 999

    Repeater {
      model: oknoGeoreferencji.punkty

      delegate: Item {
        required property int index
        required property var modelData

        // `visibleExtent` w warunku NIE JEST ozdoba: bez niego wiazanie
        // nie przelicza sie przy przesunieciu mapy i znaczniki stoja.
        readonly property point ekran: !!mapCanvas.mapSettings.visibleExtent
                                       ? mapCanvas.mapSettings.coordinateToScreen(Qt.point(modelData.x, modelData.y))
                                       : Qt.point(0, 0)
        readonly property color barwa: index === oknoGeoreferencji.poprawiany ? "#ffb300" : "#d81b60"

        x: ekran.x
        y: ekran.y

        Rectangle {
          x: -11
          y: -2
          width: 22
          height: 4
          color: "#ffffff"
          opacity: 0.8
        }

        Rectangle {
          x: -2
          y: -11
          width: 4
          height: 22
          color: "#ffffff"
          opacity: 0.8
        }

        Rectangle {
          x: -10
          y: -1
          width: 20
          height: 2
          color: parent.barwa
        }

        Rectangle {
          x: -1
          y: -10
          width: 2
          height: 20
          color: parent.barwa
        }

        Rectangle {
          x: -4
          y: -4
          width: 8
          height: 8
          radius: 4
          color: parent.barwa
          border.width: 1
          border.color: "#ffffff"
        }

        Text {
          x: 12
          y: -20
          text: index + 1
          font: Theme.tinyFont
          style: Text.Outline
          styleColor: "#ffffff"
          color: parent.barwa
        }
      }
    }
  }

  // ── celownik i pasek georeferencjonowania ───────────────────────
  // Drugi krok pary: okno jest zamkniete, mapa zywa, a uzytkownik
  // PRZESUWA MAPE pod nieruchomym krzyzykiem. Tak dziala digitalizacja
  // w QField, wiec reka juz to zna - i trafia lepiej niz palcem.
  Item {
    anchors.fill: mapCanvas
    visible: oknoGeoreferencji.oczekujacy !== null
    z: 1000

    Rectangle {
      anchors.centerIn: parent
      width: 2
      height: 40
      color: "#d81b60"
    }

    Rectangle {
      anchors.centerIn: parent
      width: 40
      height: 2
      color: "#d81b60"
    }

    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.leftMargin: 8
      anchors.rightMargin: 8
      // Nad paskiem nawigacji Androida, nie pod nim - inaczej "Dodaj"
      // laduje pod systemowym przyciskiem i nie da sie w niego trafic.
      anchors.bottomMargin: 12 + mainWindow.sceneBottomMargin
      height: pasekGeoref.implicitHeight + 16
      radius: 8
      color: Theme.mainBackgroundColor
      opacity: 0.96

      RowLayout {
        id: pasekGeoref

        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        Text {
          Layout.fillWidth: true
          text: oknoGeoreferencji.poprawiany >= 0
                ? qsTr("Poprawiasz punkt %1 — ustaw krzyżyk na tym samym miejscu i naciśnij Dodaj").arg(oknoGeoreferencji.poprawiany + 1)
                : qsTr("Ustaw krzyżyk na tym samym miejscu i naciśnij Dodaj")
          font: Theme.tipFont
          color: Theme.mainTextColor
          wrapMode: Text.WordWrap
        }

        QfDecisionButton {
          role: "cancel" // [WF-BUTTONS]
          text: qsTr("Anuluj")
          font.pointSize: Theme.tinyFont.pointSize
          onClicked: {
            oknoGeoreferencji.oczekujacy = null;
            oknoGeoreferencji.open();
          }
        }

        QfDecisionButton {
          role: "confirm" // [WF-BUTTONS]
          text: qsTr("Dodaj")
          font.pointSize: Theme.tinyFont.pointSize
          onClicked: oknoGeoreferencji.dodajZeSrodka()
        }
      }
    }
  }

  QfNewLayerDialog {
    id: newLayerDialog
    t: Theme
  }

  QfCaptureSettings {
    id: captureSettings
    t: Theme
  }

  // [WF-QC-OPTIONS] 24.11.2026 — okno ustawień paska szybkiego zapisu
  // (Narzędzia → Pasek szybkiego zapisu i zębatka na pasku).
  QfQuickCaptureOptions {
    id: quickCaptureOptions
  }

  // WorkField 24.09.2026 — okno „Teren" przeniesione do Ustawien
  // (kategoria „teren", plik `QfSettingsTeren.qml`).
  //
  // `QfTerenSettings.qml` ZOSTAJE na dysku i na liscie CMake, tylko
  // nikt go juz nie tworzy. Gdyby okno nad mapa okazalo sie jednak
  // wygodniejsze w terenie, powrot to trzy linijki.

  // WorkField 09.09.2026 — ODBIORNIK sygnalu `geometriaZniszczona`.
  // C++ wykrywa to od 25.08 (przyciecie do zera przez unikanie nakladania,
  // zlepek po edycji topologicznej) i EMITOWAL W PROZNIE: commit d5066311c
  // odlozyl odbiornik. PZE ma przez to 17 platow z pelnym opisem i bez
  // ksztaltu — praca zapisana, obiekt niewidoczny na mapie.
  //
  // Dialog, nie toast: toast znika po dwoch sekundach, a to jest rzecz,
  // ktora czlowiek MUSI przeczytac, zanim odejdzie od platu.
  // [WF-DIALOG-OK] QfDialog: green OK + haptics (field test 23.10).
  QfDialog {
    id: dialogGeometrii

    property string powod: ""

    function pokaz(powodSygnalu, opis, bok) {
      powod = powodSygnalu;
      trescGeometrii.text = opis;
      open();
    }

    parent: mainWindow.contentItem
    anchors.centerIn: parent
    width: Math.min(520, mainWindow.width - 32)
    modal: true
    closePolicy: Popup.NoAutoClose
    title: powod === "nakladanie" ? qsTr("Obiekt przycięty do zera") : qsTr("Obiekt bez kształtu")
    standardButtons: Dialog.Ok

    Text {
      id: trescGeometrii
      width: parent.width
      wrapMode: Text.Wrap
      color: "white"
      font: Theme.tipFont
    }
  }

  QfTextEditor {
    id: textEditor
  }

  // [WF-AUTO-EQUIP] 24.11.2026 — ten sam katalog modułów co okno Wyposażenia.
  Wyposazenie {
    id: autoEquipCatalog
  }

  QfDialog {
    id: autoEquipDialog
    parent: mainWindow.contentItem
    anchors.centerIn: parent
    width: Math.min(520, mainWindow.width - 32)
    modal: true
    closePolicy: Popup.NoAutoClose
    title: qsTr("Uzupełnić projekt?")
    standardButtons: Dialog.Ok | Dialog.Cancel

    function planText() {
      const p = mainWindow.autoEquipPlan;
      if (!p)
        return "";
      let lines = [];
      if (p.identity.layers.length > 0)
        lines.push(qsTr("• identyfikatory obiektów (pole uuid) w warstwach: %1").arg(p.identity.layers.join(", ")));
      for (const m of p.modules)
        lines.push(m.stan === "starszy" ? qsTr("• %1 — nowsza wersja").arg(m.nazwa) : qsTr("• %1").arg(m.nazwa));
      return lines.join("\n");
    }

    // QfDialog shows the answers in its title bar: ✕ = not now, ✓ + this text = yes.
    onAboutToShow: {
      const ok = standardButton(Dialog.Ok);
      if (ok)
        ok.text = qsTr("Uzupełnij");
      _yesText = qsTr("Uzupełnij");
    }
    onAccepted: {
      const p = mainWindow.autoEquipPlan;
      mainWindow.autoEquipPlan = null;
      if (p)
        mainWindow.autoEquipRun(p);
    }
    onRejected: {
      mainWindow.autoEquipPlan = null;
      console.log("WorkField [WF-AUTO-EQUIP]: odłożone przez użytkownika");
    }

    Column {
      width: parent.width
      spacing: 10

      Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: Theme.mainTextColor
        font: Theme.tipFont
        text: qsTr("W projekcie brakuje:") + "\n" + autoEquipDialog.planText()
      }

      Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: Theme.secondaryTextColor
        font: Theme.tinyFont
        text: qsTr("Atrybuty i geometria się nie zmieniają. Przedtem powstaje kopia bazy i projektu w katalogu „kopie” obok projektu. Jeśli projekt jest też na innych telefonach, uzupełnij go na wszystkich — wtedy wszystkie mają tę samą budowę bazy. Automat wyłączysz w Ustawieniach → Teren.")
      }
    }
  }

  // [WF-CRS-DETECT] 24.11.2026 — jedno zgłoszenie naraz; następne po decyzji.
  QfDialog {
    id: crsDialog
    property var entry: null
    parent: mainWindow.contentItem
    anchors.centerIn: parent
    width: Math.min(560, mainWindow.width - 32)
    modal: true
    closePolicy: Popup.NoAutoClose
    title: entry && entry.kind === "swapped" ? qsTr("Zamienione osie współrzędnych") : qsTr("Układ warstwy się nie zgadza")
    standardButtons: Dialog.Cancel

    function projectAuthid() {
      return qgisProject && qgisProject.crs ? qgisProject.crs.authid : "";
    }

    onAboutToShow: {
      const cancel = standardButton(Dialog.Cancel);
      if (cancel)
        cancel.text = qsTr("Pomiń");
    }
    onRejected: {
      if (entry)
        console.log("WorkField [WF-CRS-FIX]: pominięte „" + entry.name + "” (" + entry.kind + ")");
      entry = null;
      Qt.callLater(mainWindow.crsShowNext);
    }

    Column {
      width: parent.width
      spacing: 10

      Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: Theme.mainTextColor
        font: Theme.tipFont
        text: crsDialog.entry ? crsDialog.entry.opis : ""
      }

      Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: Theme.secondaryTextColor
        font: Theme.tinyFont
        text: qsTr("W locie: warstwa dostaje układ wykryty z liczb, plik się nie zmienia — szybkie i odwracalne. Konwertuj: obiekty przeliczone do układu projektu trafiają do nowej tabeli w dane.gpkg (przedtem migawka bazy), a warstwa w projekcie zostaje podmieniona w tym samym miejscu listy.")
      }

      QfButton {
        width: parent.width
        visible: crsDialog.entry !== null && crsDialog.entry.kind === "collision"
        text: crsDialog.entry ? qsTr("W locie (ustaw %1)").arg(crsDialog.entry.detected) : ""
        onClicked: {
          const e = crsDialog.entry;
          crsDialog.entry = null;
          crsDialog.close();
          mainWindow.crsApply(e, "assign");
        }
      }

      QfButton {
        width: parent.width
        visible: crsDialog.entry !== null && crsDialog.entry.canConvert === true
        text: qsTr("Konwertuj do bazy projektu (%1)").arg(crsDialog.projectAuthid())
        onClicked: {
          const e = crsDialog.entry;
          crsDialog.entry = null;
          crsDialog.close();
          mainWindow.crsApply(e, "convert");
        }
      }
    }
  }

  Timer {
    id: crsRetryTimer
    interval: 1500
    repeat: false
    onTriggered: mainWindow.crsShowNext()
  }

  // [WF-CRS-DETECT] dodanie pliku: warstwa po warstwie, zebrane w jedną
  // paczkę (plik z kilkoma warstwami = jedno sprawdzenie). Pomijamy wczytywanie
  // projektu, własne konwersje i dokładanie przy zamrożonej liście (podkład OSM).
  Timer {
    id: crsAddedTimer
    interval: 400
    repeat: false
    onTriggered: {
      const ids = mainWindow.crsAddedPending.filter(id => !mainWindow.crsHandled[id]);
      mainWindow.crsAddedPending = [];
      if (ids.length > 0)
        mainWindow.crsCheckLayers(ids, "plik", false);
    }
  }

  Connections {
    target: qgisProject

    function onLayerWasAdded(layer) {
      if (!layer || mainWindow.crsBusy || mainWindow.crsProjectLoading)
        return;
      if (dashBoard.layerTree && dashBoard.layerTree.isFrozen)
        return;
      mainWindow.crsAddedPending.push(layer.id);
      crsAddedTimer.restart();
    }
  }

  QfWyposazenie {
    id: ekranWyposazenia
    ekranUstawien: naprawaProjektu
    onClosed: dashBoard.odswiezWyposazenie() // [WF-EQUIPMENT-REFRESH]
  }

  // WorkFieldGIS 24.10.2026 [WF-FILE-BROWSER] — one "Files" window instead of
  // the gallery tab, the QField screen and the "where from?" chooser (step 1)
  // WorkFieldGIS 24.11.2026 — [WF-LAZY-FILE-BROWSER] okno „Pliki” (QfFileBrowser,
  // 1 301 linii QML) powstaje przy pierwszym użyciu, nie przy starcie. Wołają je okno
  // główne i 9 innych plików QML, zawsze tymi czterema funkcjami — ten obiekt ma te same
  // funkcje i to samo id, więc wywołujący zostają bez zmian. Krok R2.2 refaktoryzacji
  // (claude/REFAKTOR_okno_glowne_plan_2026-11-24.md).
  QtObject {
    id: fileBrowser

    function browser() {
      fileBrowserLoader.active = true;
      return fileBrowserLoader.item;
    }
    function openPlace(key) {
      return browser().openPlace(key);
    }
    function openAt(path) {
      return browser().openAt(path);
    }
    function pickFile(opts) {
      return browser().pickFile(opts);
    }
    function pickFolder(opts) {
      return browser().pickFolder(opts);
    }
  }

  Loader {
    id: fileBrowserLoader
    active: false
    sourceComponent: Component {
      QfFileBrowser {}
    }
  }

  QfSubLayerPicker {
    id: subLayerPicker
    t: Theme

    // WorkField 23.08.2026 — decyzja z 21.08 wreszcie wykonana.
    //
    // "Dodaj z pliku" PODPINALO plik tam, gdzie lezy. Stad siedem plikow GPKG
    // w katalogu jednego zlecenia (20.08) i stad warstwa, ktora znika po
    // wyjeciu karty albo po skopiowaniu samego katalogu projektu.
    //
    // Teraz pytamy raz i wprost, bo to jest pytanie o KLASE DANYCH, a nie
    // o wygode: dane robocze sa nieodtwarzalne i musza wrocic ze zwrotem,
    // podklad sciaga sie ponownie (claude/DANE_workflow.md).
    onLayersChosen: uris => {
      dialogImportuWarstw.uris = uris;
      dialogImportuWarstw.open();
    }
  }

  /**
   * Import wybranych warstw do bazy projektu albo podpiecie ich w miejscu.
   */
  function importujWarstwyDoBazy(uris) {
    // WorkField 23.08.2026 — ekran wyboru pliku ZNIKA, kiedy wybor zostal
    // dokonany. Zostawal otwarty nad mapa i przykrywal ja az do restartu.
    qfieldLocalDataPickerScreen.visible = false;

    const baza = NarzedziaProjektu.plikDanych(qgisProject);
    if (baza === "") {
      displayToast(qsTr("Projekt nie ma pliku z danymi — podpinam w miejscu."), "warning");
      podepnijWarstwyWMiejscu(uris);
      return;
    }

    let dodane = 0;
    const bledy = [];
    const udane = [];
    for (const u of uris) {
      const w = NarzedziaProjektu.importujWarstwe(u.uri, baza, u.name);
      if (!w.ok) {
        bledy.push(u.name + ": " + w.blad);
        continue;
      }
      const vl = LayerUtils.loadVectorLayer(baza + "|layername=" + u.name, u.name, "ogr");
      if (vl && vl.isValid && ProjectUtils.addMapLayer(qgisProject, vl)) {
        dodane++;
        udane.push(qsTr("%1 — obiektów: %2").arg(u.name).arg(w.obiektow));
      } else {
        bledy.push(u.name + ": " + qsTr("zaimportowana, ale nie weszła do projektu"));
      }
    }

    // WorkField 23.08.2026 — WYNIK NA EKRANIE, NIE W TOASCIE.
    //
    // Import jest jedyna czynnoscia w calym obiegu, ktora KOPIUJE dane miedzy
    // plikami. Jesli sie nie uda, powod musi da sie przeczytac — a toast
    // gasnie po dwoch sekundach i nie ma go gdzie odzyskac. Liczbe obiektow
    // pokazujemy razem z nazwa, zeby dalo sie ja porownac z oryginalem
    // ZANIM ktos skasuje plik zrodlowy.
    wynikImportu.wiersze = udane.concat(bledy.map(function (b) { return "\u26a0 " + b; }));
    wynikImportu.udanych = dodane;
    wynikImportu.bledow = bledy.length;
    wynikImportu.gpkg = FileUtils.fileName(baza);
    wynikImportu.open();

  }

  function podepnijWarstwyWMiejscu(uris) {
    qfieldLocalDataPickerScreen.visible = false;

    let dodane = 0;
    for (const u of uris) {
      const vl = LayerUtils.loadVectorLayer(u.uri, u.name, u.provider);
      if (vl && vl.isValid && ProjectUtils.addMapLayer(qgisProject, vl))
        dodane++;
    }
    displayToast(dodane > 0 ? qsTr("Podpięto warstw: %1").arg(dodane) : qsTr("Nie udało się dodać warstw"), dodane > 0 ? "info" : "error");
  }

  /**
   * WorkField 23.08.2026 — co dokladnie sie zaimportowalo, i co nie.
   *
   * Osobne okno, a nie toast, bo import KOPIUJE dane miedzy plikami: jest to
   * ta jedna czynnosc, po ktorej ktos moze skasowac oryginal. Liczba obiektow
   * przy nazwie jest po to, zeby dalo sie ja porownac z tym, co bylo — zanim
   * skasuje.
   */
  // [WF-WINDOW-FRAME] 24.10.2026 — common frame: ✕/✓ (or ←) in the title bar, scrolling body
  QfWindowFrame {
    id: wynikImportu

    property var wiersze: []
    property int udanych: 0
    property int bledow: 0
    property string gpkg: ""

    // information only: ← closes (was the „Zamknij” button)
    exitMode: "close"
    title: wynikImportu.bledow === 0
           ? qsTr("Zaimportowano do %1").arg(wynikImportu.gpkg)
           : wynikImportu.udanych === 0
             ? qsTr("Import się nie udał")
             : qsTr("Zaimportowano częściowo do %1").arg(wynikImportu.gpkg)
    titleTextColor: wynikImportu.bledow === 0 ? QfTheme.mainTextColor : QfTheme.warningColor

    Repeater {
      model: wynikImportu.wiersze

      Text {
        Layout.fillWidth: true
        text: modelData
        font: QfTheme.tipFont
        color: QfTheme.mainTextColor
        wrapMode: Text.WordWrap
      }
    }

    Text {
      Layout.fillWidth: true
      visible: wynikImportu.udanych > 0
      text: qsTr("Porównaj liczby z oryginałem, zanim go skasujesz.")
      font: QfTheme.tinyFont
      color: QfTheme.secondaryTextColor
      wrapMode: Text.WordWrap
    }
  }

  // [WF-WINDOW-FRAME] 24.10.2026 — common frame: ✕/✓ (or ←) in the title bar, scrolling body
  QfWindowFrame {
    id: dialogImportuWarstw

    property var uris: []

    /**
     * WorkField 23.08.2026 — TO SAMO WIAZANIE NA WYWOLANIU FUNKCJI, TRZECI RAZ.
     *
     * Bylo: `readonly property string bazaProjektu: NarzedziaProjektu.plikDanych(qgisProject)`.
     * Wiazanie QML przelicza sie, gdy zmieni sie WLASCIWOSC, od ktorej zalezy.
     * `plikDanych()` jest funkcja — nie ma zadnego sygnalu zmiany, wiec liczylo
     * sie RAZ, przy tworzeniu okna, czyli przy starcie aplikacji, zanim
     * jakikolwiek projekt byl wczytany. Wynik: pusto na zawsze, przycisk
     * "Importuj do bazy" wygaszony w projekcie, ktory ma dane.gpkg z osmioma
     * warstwami.
     *
     * Ten sam ksztalt bledu co `highlighted: settings.valueInt(...)` przy masce
     * elewacji. Regula, ktorej brakowalo w sitach: WYWOLANIE FUNKCJI PO PRAWEJ
     * STRONIE DWUKROPKA TO NIE JEST WIAZANIE, tylko jednorazowe przypisanie.
     * Liczymy w chwili otwarcia okna, kiedy wiadomo, co jest wczytane.
     */
    property string bazaProjektu: ""

    onAboutToShow: {
      bazaProjektu = NarzedziaProjektu.plikDanych(qgisProject);
    }

    title: qsTr("Dodać %1 warstw(y) do projektu").arg(dialogImportuWarstw.uris.length)
    // two equal-rank choices (attach / import) stay in the body; ← = the former „Anuluj”
    exitMode: "close"
    bodySpacing: 10

    Text {
      Layout.fillWidth: true
      text: dialogImportuWarstw.bazaProjektu !== ""
            ? qsTr("Import kopiuje dane do %1 — warstwa jedzie razem z projektem i wraca ze zwrotem. Podpięcie zostawia plik tam, gdzie leży: zniknie po wyjęciu karty albo po skopiowaniu samego katalogu.").arg(FileUtils.fileName(dialogImportuWarstw.bazaProjektu))
            : qsTr("Projekt nie ma pliku z danymi, więc zostaje samo podpięcie.")
      font: QfTheme.tipFont
      color: QfTheme.secondaryTextColor
      wrapMode: Text.WordWrap
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 6

      Item {
        Layout.fillWidth: true
      }

      QfDecisionButton {
        role: "confirm" // [WF-BUTTONS]
        text: qsTr("Tylko podepnij")
        font: QfTheme.tipFont
        onClicked: {
          dialogImportuWarstw.close();
          mainWindow.podepnijWarstwyWMiejscu(dialogImportuWarstw.uris);
        }
      }

      QfDecisionButton {
        role: "confirm" // [WF-BUTTONS]
        text: qsTr("Importuj do bazy")
        font: QfTheme.tipFont
        enabled: dialogImportuWarstw.bazaProjektu !== ""
        onClicked: {
          dialogImportuWarstw.close();
          mainWindow.importujWarstwyDoBazy(dialogImportuWarstw.uris);
        }
      }
    }
  }

  QfLayerExportDialog {
    id: exportDialog
    t: Theme
  }


  // WorkField 23.08.2026 — przyciemnienie pod oknem ustawien. Zadeklarowane
  // TUZ PRZED nimi, wiec rysuje sie pod nimi i nad mapa, bez zabawy w `z`.
  // MouseArea lyka klikniecia, zeby przez uchylone okno nie dalo sie rysowac
  // po mapie.
  Rectangle {
    anchors.fill: parent
    visible: qfieldSettings.visible && qfieldSettings.wOknie
    color: "#99000000"

    MouseArea {
      anchors.fill: parent
    }
  }

  QfSettings {
    id: qfieldSettings
    objectName: "qfieldSettings"

    // Na komputerze ustawienia sa OKNEM, nie ekranem. Peloekranowe przejmowanie
    // calej aplikacji na zmiane jednego przelacznika bylo glowna pretensja
    // do tego menu (23.08) — i slusznie: to jest nawigacja telefonu wstawiona
    // w okno z myszka. Na telefonie zostaje pelny ekran, bo tam ma sens.
    readonly property bool wOknie: !(Qt.platform.os === "android" || Qt.platform.os === "ios")

    width: wOknie ? Math.min(mainWindow.width - 80, 1040) : parent.width
    height: wOknie ? Math.min(mainWindow.height - 80, 720) : parent.height
    x: wOknie ? (parent.width - width) / 2 : 0
    y: wOknie ? (parent.height - height) / 2 : 0

    background: Rectangle {
      // Ta sama barwa co szuflady — jedna wartosc dla calego interfejsu,
      // ustawialna w Wygladzie.
      color: Theme.mainBackgroundColor
      radius: qfieldSettings.wOknie ? 8 : 0
      border.color: Theme.controlBorderColor
      border.width: qfieldSettings.wOknie ? 1 : 0
    }

    onFinished: {
      visible = false;
    }

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfChangelog {
    id: changelogPopup
    objectName: 'changelogPopup'
    parent: Overlay.overlay

    Component.onCompleted: {
      if (Qfield.name === "QField") {
        const changelogVersion = settings.value("/QField/ChangelogVersion", "");
        if (changelogVersion === "") {
          settings.setValue("/QField/ChangelogVersion", Qfield.version);
        } else if (changelogVersion !== Qfield.version) {
          open();
        }
      }
    }
  }

  QfAbout {
    id: aboutDialog
    anchors.fill: parent

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfToast {
    id: toast
    bottomSpacing: Math.max(60, mainWindow.sceneBottomMargin, informationDrawer.height, overlayFeatureFormDrawer.opened && !overlayFeatureFormDrawer.fullScreenView && overlayFeatureFormDrawer.y > 0 ? overlayFeatureFormDrawer.height : 0, !featureListForm.isFullscreen && !featureListForm.canvasOperationRequested && featureListForm.y > 0 ? featureListForm.height : 0)
  }

  MouseArea {
    id: codeReaderCatcher
    anchors.fill: parent
    enabled: codeReader.visible

    onClicked: mouse => {
      // Needed to avoid people interacting with the UI while the barcode reader is visible
      // (e.g. close the feature form while scanning a code to fill an attribute)
      return;
    }
  }

  QfCodeReader {
    id: codeReader
    objectName: 'codeReader'
    visible: false
  }

  QfSketcher {
    id: sketcher
    objectName: 'sketcher'
    visible: false

    Component.onCompleted: focusstack.addFocusTaker(this)
  }

  QfAppExpressionContextScopesGenerator {
    id: appScopesGenerator
    objectName: "appScopesGenerator"

    positionInformation: positionSource.positionInformation
    positionLocked: coordinateLocator.positionLocked
    cloudUserInformation: projectInfo.cloudUserInformation
  }

  Connections {
    target: locatorItem

    function onSearchTermChanged(searchTerm) {
      var lowered = searchTerm.toLowerCase();
      if (lowered === 'hello nyuki') {
        Qt.inputMethod.hide();
        locatorItem.searchTermHandled = true;
        nyuki.state = "shown";
      } else if (lowered === 'bye nyuki') {
        Qt.inputMethod.hide();
        locatorItem.searchTermHandled = true;
        nyuki.state = "hidden";
      }
    }
  }

  QfNyuki {
    id: nyuki
    anchors.bottom: parent.bottom
    anchors.bottomMargin: -200
    anchors.left: parent.left
    width: 200
    height: 200
  }

  DropArea {
    id: dropArea
    anchors.fill: parent
    onEntered: drag => {
      if (drag.urls.length !== 1 || !iface.isFileExtensionSupported(drag.urls[0])) {
        drag.accepted = false;
      } else {
        drag.accept(Qt.CopyAction);
        drag.accepted = true;
      }
    }
    onDropped: drop => {
      iface.loadFile(drop.urls[0]);
    }
  }

  QfBusyOverlay {
    id: busyOverlay
    objectName: 'busyOverlay'
    state: iface.hasProjectOnLaunch() ? "visible" : "hidden"
  }

  property bool closeAlreadyRequested: false

  onClosing: close => {
    if (screenLocker.enabled) {
      close.accepted = false;
      displayToast(qsTr("Unlock the screen to close project and app"));
      return;
    }
    if (!closeAlreadyRequested) {
      close.accepted = false;
      closeAlreadyRequested = true;
      displayToast(qsTr("Press back again to close project and app"));
      closingTimer.start();
    } else {
      close.accepted = true;
    }
  }

  Timer {
    id: closingTimer
    interval: 2000
    onTriggered: {
      closeAlreadyRequested = false;
    }
  }

  // ! MODELS !
  QfFeatureModel {
    id: geometryEditingFeature
    project: qgisProject
    currentLayer: null
    appExpressionContextScopesGenerator: appScopesGenerator
    vertexModel: geometryEditingVertexModel
  }

  QfVertexModel {
    id: geometryEditingVertexModel
    currentPoint: coordinateLocator.currentCoordinate
    mapSettings: mapCanvas.mapSettings
    isHovering: mapCanvasMap.hovered
  }

  QfScreenLocker {
    id: screenLocker
    objectName: "screenLocker"
    enabled: false
  }

  // WorkField: wyjscie z geometrii wieloczesciowej (patrz latka 30).
  // Edytor wierzcholkow obsluguje wylacznie obiekty jednoczesciowe
  // (VertexModel::editingAllowed == !mIsMulti), wiec zamiast komunikatu
  // bez wyjscia dajemy dwa czasowniki, ktore ten stan zdejmuja.
  // [WF-SPLIT-HEIR] 24.10.2026: after a split — which part is the old object
  // and where its photos go. Both split tools announce through SplitHeirUtils.
  QfSplitHeirDialog {
    id: splitHeirDialog
    highlighter: geometryHighlighter.geometryWrapper
    mapSettings: mapCanvas.mapSettings
  }

  // [WF-VIEW-CONE] 24.10.2026: after a photo attached to an object — the
  // cone on the map, to confirm (setting "ask") or saved without asking.
  QfViewConeDialog {
    id: viewConeDialog
    renderer: viewConeRenderer.geometryWrapper
    mapSettings: mapCanvas.mapSettings
  }

  // [WF-ATTACHMENT-TRASH] 24.10.2026: say where the photos of a deleted object went
  Connections {
    target: AttachmentTrash

    function onFilesTrashed(count) {
      displayToast(qsTr("Zdjęcia usuniętego obiektu (%1) przeniesiono do kosza projektu").arg(count));
    }

    function onFilesRestored(count) {
      displayToast(qsTr("Przywrócono zdjęcia z kosza (%1)").arg(count));
    }
  }

  Connections {
    target: ViewConeUtils

    function onConeRequested(parentLayer, photo, sensor, ask) {
      if (ask && !viewConeDialog.visible) {
        viewConeDialog.offer(parentLayer, photo, sensor);
        return;
      }
      const built = viewConeDialog.saveQuietly(parentLayer, photo, sensor);
      // a short glimpse on the map, without a question
      if (built && !viewConeDialog.visible) {
        geometryHighlighter.geometryWrapper.qgsGeometry = built.geometry;
        geometryHighlighter.geometryWrapper.crs = mapCanvas.mapSettings.destinationCrs;
      }
    }
  }

  Connections {
    target: SplitHeirUtils

    function onChoiceRequested(layer, originalFid, newUuids) {
      splitHeirDialog.openFor(layer, originalFid, newUuids);
    }
  }

  QfDialog {
    id: multipartGeometryDialog
    parent: mainWindow.contentItem
    z: 10000

    width: Math.min(mainWindow.width - Theme.popupScreenEdgeVerticalMargin * 2, 400)

    property var targetLayer: null
    property var targetFid: -1
    property int partCount: 0

    title: qsTr("Geometria wieloczęściowa")

    Column {
      width: parent.width
      spacing: 12

      Label {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Theme.mainTextColor
        text: qsTr("Obiekt składa się z %1 części. Edytor wierzchołków obsługuje tylko obiekty jednoczęściowe.").arg(multipartGeometryDialog.partCount)
      }

      QfButton {
        width: parent.width
        text: qsTr("Scal w jedną część")
        onClicked: {
          const wynik = NarzedziaProjektu.mergeParts(multipartGeometryDialog.targetLayer, multipartGeometryDialog.targetFid, true);
          displayToast(wynik.message, wynik.ok ? 'info' : 'warning');
          multipartGeometryDialog.close();
        }
      }

      QfButton {
        width: parent.width
        text: qsTr("Rozdziel na osobne obiekty")
        onClicked: {
          const wynik = NarzedziaProjektu.splitParts(multipartGeometryDialog.targetLayer, multipartGeometryDialog.targetFid, true);
          displayToast(wynik.message, wynik.ok ? 'info' : 'warning');
          multipartGeometryDialog.close();
        }
      }

      Label {
        width: parent.width
        wrapMode: Text.WordWrap
        font: Theme.tipFont
        color: Theme.secondaryTextColor
        text: qsTr("Scalanie działa, gdy części się stykają. Rozdzielenie kopiuje atrybuty; potem wybierzesz, który kawałek jest dawnym obiektem i do którego idą zdjęcia.")
      }
    }

    standardButtons: Dialog.Cancel
  }

  QfDialog {
    id: importPermissionDialog
    parent: mainWindow.contentItem
    z: 10000 // 1000s are embedded feature forms, user a higher value to insure the dialog will always show above embedded feature forms

    width: Math.min(mainWindow.width - QfTheme.popupScreenEdgeVerticalMargin * 2, 400)

    property string url: ""
    property string serverName: ""
    property string fileName: ""

    onAboutToShow: {
      serverName = QfUrlUtils.urlDetail(url, "authority");
      fileName = QfUrlUtils.urlDetail(url, "filename");
      if (fileName === "") {
        fileName = QfUrlUtils.urlDetail(url, "path");
      }
    }

    title: qsTr("Import Confirmation")

    Column {
      width: parent.width

      Label {
        width: parent.width
        wrapMode: Text.WordWrap
        text: qsTr("Do you want to import <b>%1</b> from <b>%2</b> into %3?").arg(importPermissionDialog.fileName).arg(importPermissionDialog.serverName).arg(Qfield.name)
      }
    }

    onAccepted: {
      iface.importUrl(importPermissionDialog.url, "", true);
    }

    standardButtons: Dialog.Yes | Dialog.No
  }

  QfDialog {
    id: pluginPermissionDialog
    parent: mainWindow.contentItem
    z: 10000 // 1000s are embedded feature forms, user a higher value to insure the dialog will always show above embedded feature forms

    width: Math.min(mainWindow.width - QfTheme.popupScreenEdgeVerticalMargin * 2, 400)

    property string pluginName: ""
    property bool isProjectPlugin: false
    property alias permanent: permanentCheckBox.checked

    title: pluginPermissionDialog.isProjectPlugin ? pluginName + qsTr(" Project Plugin") : qsTr("Plugin Permission")

    Column {
      width: parent.width
      Label {
        width: parent.width
        wrapMode: Text.WordWrap
        text: pluginPermissionDialog.isProjectPlugin ? qsTr("Do you grant permission to activate the plugin?") : qsTr("Do you grant permission to activate `%1`?").arg(pluginPermissionDialog.pluginName)
      }

      CheckBox {
        id: permanentCheckBox
        text: qsTr('Remember my choice')
        font: QfTheme.defaultFont
      }
    }

    onAccepted: {
      pluginManager.grantRequestedPluginPermission(permanent);
      permanent = false;
    }

    onRejected: {
      pluginManager.denyRequestedPluginPermission(permanent);
      permanent = false;
    }
    standardButtons: Dialog.Yes | Dialog.No
  }

  QfDialog {
    id: cancelAlgorithmDialog
    parent: mainWindow.contentItem

    visible: false
    modal: true
    font: QfTheme.defaultFont

    z: 10000 // 1000s are embedded feature forms, user a higher value to insure the dialog will always show above embedded feature forms

    title: qsTr("Cancel algorithm operation")
    Label {
      width: parent.width
      wrapMode: Text.WordWrap
      text: qsTr("You are about to dismiss the ongoing algorithm operation, proceed?")
    }

    standardButtons: Dialog.Ok | Dialog.Cancel
    onAccepted: {
      featureListForm.state = "Hidden";
      mentMode();
    }
    onDiscarded: {
      cancelAlgorithmDialog.visible = false;
    }
  }

  Connections {
    target: pluginManager

    function onPluginPermissionRequested(pluginName, isProjectPlugin) {
      pluginPermissionDialog.pluginName = isProjectPlugin ? QfProjectUtils.title(qgisProject) : pluginName;
      pluginPermissionDialog.isProjectPlugin = isProjectPlugin;
      pluginPermissionDialog.open();
    }

    function onProjectPluginEnabled() {
      displayToast(qsTr("Project plugin loaded"));
    }
  }

  QfGuide {
    id: mapCanvasTour
    baseRoot: mainWindow
    objectName: 'mapCanvasTour'

    steps: [
      {
        "type": "information",
        "title": qsTr("Projekt, warstwy, stylizacja"),
        "description": qsTr("Ten przycisk otwiera <b>lewą szufladę</b>. Zakładka <b>Projekt</b> — otwieranie i właściwości projektu, tytuł widoczny w pasku, galeria zdjęć. <b>Warstwy</b> — widoczność, przezroczystość, przybliżanie do warstwy (przytrzymaj warstwę, by otworzyć jej ustawienia). <b>Stylizacja</b> — wygląd warstw na mapie."),
        "target": () => [dashBoard]
      },
      {
        "type": "information",
        "title": qsTr("Narzędzia i ustawienia"),
        "description": qsTr("<b>Prawa szuflada</b> to narzędzia pomiarowe, algorytmy przetwarzania, ustawienia GNSS i systemowe opcje aplikacji. Tutaj włączysz też pozycjonowanie i skonfigurujesz odbiornik zewnętrzny."),
        "target": () => [mainMenuBar]
      },
      {
        "type": "information",
        "title": qsTr("Szybkie przechwytywanie"),
        "description": qsTr("Kolorowe przyciski odpowiadają warstwom szablonu: <b>jedno dotknięcie tworzy obiekt w bieżącej pozycji GNSS</b> i otwiera formularz, gdzie dopiszesz szczegóły i zrobisz zdjęcie. Przycisk FOTO otwiera galerię zdjęć projektu wraz z tagowaniem gatunków."),
        "target": () => [iface.findItemByObjectName('quickCaptureBar')]
      },
      {
        "type": "information",
        "title": qsTr("Tryb szybki"),
        "description": qsTr("Żółty przycisk przełącza <b>tryb szybki</b>: obiekty powstają bez otwierania formularza, wprost z pozycji GNSS — do pracy w marszu, w rękawicach, gdy liczy się tempo. W trybie dokładnym każdy obiekt potwierdzasz formularzem."),
        "target": () => [iface.findItemByObjectName('fastModeButton')]
      }
    ]

    function startOnFreshRun() {
      const startupGuide = settings.valueBool("/QField/showMapCanvasGuide", true);
      if (startupGuide) {
        runTour();
      }
      settings.setValue("/QField/showMapCanvasGuide", false);
    }
  }

  QfGuide {
    id: dashboardTour
    baseRoot: mainWindow
    objectName: 'dashboardTour'
    z: dashBoard.z + 1
    index: -1

    steps: [
      {
        "type": "information",
        "title": qsTr("Digitizing toggle"),
        "description": qsTr("Switch between browse and digitize modes. Browse mode focuses on delivering the best experience viewing the map and its features, while digitize mode enables you to create features and edit geometries."),
        "target": () => [iface.findItemByObjectName('modeSwitch')]
      },
      {
        "type": "information",
        "title": qsTr("Legend"),
        "description": qsTr("The legend shows map layers and allows you to toggle visibility and opacity properties by <b>long-pressing on a layer to open a properties popup</b>. The popup offers additional functionalities such as zooming to layer extent and displaying features contained within vector layers."),
        "target": () => [iface.findItemByObjectName('legend')]
      },
      {
        "type": "information",
        "title": qsTr("Measurement"),
        "description": qsTr("Toggle the measurement tool to calculate distances and areas on the map."),
        "target": () => [iface.findItemByObjectName('measurementButton')]
      },
      {
        "type": "information",
        "title": qsTr("Zgłoś uwagę"),
        "description": qsTr("Coś nie działa albo czegoś brakuje? Zakładka Projekt → <b>Zgłoś uwagę</b> otwiera wiadomość z automatycznie dołączonym kontekstem (wersja, projekt). Zrzut ekranu bardzo pomaga."),
        "target": () => [iface.findItemByObjectName('printItemButton')]
      },
      {
        "type": "information",
        "title": qsTr("Galeria i tagowanie"),
        "description": qsTr("Zakładka Warstwy → <b>Galeria</b> pokazuje wszystkie zdjęcia projektu. W podglądzie zdjęcia przycisk 🏷 otwiera panel tagowania: przypisujesz gatunek (podpowiedzi ze słownika projektu) i pokrycie w procentach. Tagi zapisują się osobno, dane terenowe pozostają nietknięte."),
        "target": () => [iface.findItemByObjectName('projectFolderButton')]
      },
      {
        "type": "information",
        "title": qsTr("Project folder"),
        "description": qsTr("Open the project folder to access project files, data sources, and related documents. Useful for managing project resources, manually uploading data to QFieldCloud, and sharing datasets, attachments, and layouts."),
        "target": () => [iface.findItemByObjectName('projectFolderButton')]
      }
    ]

    Connections {
      id: dashBoardConnections
      target: dashBoard
      // WorkField: wlasny przewodnik startowy zastapil ten zestaw
      enabled: false

      function onOpened() {
        dashBoardConnections.enabled = false;
        dashboardTour.index = 0;
        dashboardTour.runTour();
        settings.setValue("/QField/showDashboardGuide", false);
      }
    }
  }

  Item {
    objectName: 'toursController'

    function blockGuides() {
      mapCanvasTour.blockGuide();
      settings.setValue("/QField/showMapCanvasGuide", false);
      settings.setValue("/QField/showDashBoardGuide", false);
    }
  }

  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left

    width: 14
    height: 14
    color: "transparent"

    MouseArea {
      enabled: mainWindow.sceneBorderless
      anchors.fill: parent
      cursorShape: enabled ? Qt.DragMoveCursor : Qt.ArrowCursor
      onPressed: mouse => {
        mainWindow.startSystemMove();
      }
    }
  }

  Rectangle {
    anchors.bottom: parent.bottom
    anchors.right: parent.right

    width: 14
    height: 14
    color: "transparent"

    MouseArea {
      enabled: mainWindow.sceneBorderless
      anchors.fill: parent
      cursorShape: enabled ? Qt.SizeFDiagCursor : Qt.ArrowCursor
      onPressed: mouse => {
        mainWindow.startSystemResize(Qt.RightEdge | Qt.BottomEdge);
      }
    }
  }

  // Wybór aktywnej warstwy z górnej belki — wersja terenowa.
  //
  // Arkusz z wierszami po 48 px, nie Menu: pozycje menu biurkowego są pod
  // palcem za małe. Lista FILTROWANA przez warstwyRobocze() — w projekcie
  // ZZW jest 19 warstw, roboczych dziesięć; reszta to podkłady, słownik
  // i tabele ZAL_.
  // [WF-WINDOW-FRAME] 24.10.2026 — common frame: ✕/✓ (or ←) in the title bar, scrolling body
  QfWindowFrame {
    id: wybierakWarstwMobilny

    // a tap on a row applies at once; ← = the former Cancel standard button
    exitMode: "close"
    title: qsTr("Warstwa robocza")

    function otworz() {
      listaWarstwMob.clear();
      const warstwy = NarzedziaProjektu.warstwyRobocze(qgisProject);
      for (let i = 0; i < warstwy.length; i++)
        listaWarstwMob.append(warstwy[i]);
      if (listaWarstwMob.count === 0) {
        displayToast(qsTr("Projekt nie ma warstw roboczych"), "warning");
        return;
      }
      open();
    }

    ListModel {
      id: listaWarstwMob
    }

    // bounded height: scrolls by itself, the frame body does not overflow
    ListView {
      Layout.fillWidth: true
      implicitHeight: Math.min(contentHeight, mainWindow.height * 0.6)
      clip: true
      model: listaWarstwMob

      delegate: ItemDelegate {
        width: ListView.view.width
        height: 48

        // Warstwa właśnie aktywna — żeby nie szukać jej wzrokiem na liście.
        readonly property bool biezaca: dashBoard.activeLayer
                                        && dashBoard.activeLayer.name === model.nazwa

        contentItem: Row {
          spacing: 10
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: model.nazwa
            font.pointSize: Theme.tipFont.pointSize
            font.bold: biezaca
            color: Theme.mainTextColor
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            // Typ geometrii w nawiasie, bo „platy" i „platy_zalazki" łatwo
            // pomylić, a różnią się właśnie typem.
            text: "(" + model.geometria + ")"
            font.pointSize: Theme.tinyFont.pointSize
            color: Theme.secondaryTextColor
          }
        }

        onClicked: {
          const w = NarzedziaProjektu.warstwaPoNazwie(qgisProject, model.nazwa);
          if (w)
            dashBoard.activeLayer = w;
          else
            displayToast(qsTr("Nie znalazłem warstwy %1").arg(model.nazwa), "warning");
          wybierakWarstwMobilny.close();
        }
      }
    }
  }
}
