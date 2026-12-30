import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.Material.impl
import QtQuick.Layouts
import org.qgis
import org.qfield.core
import org.qfield.gui

/**
 * \ingroup qml
 */
ListView {
  id: legend

  // WorkFieldGIS 30.12.2026 [WF-LEGEND-ARROWS] — rozmiar trójkąta strzałek przestawiania z ustawień
  // (Teren → Panele warstw), od razu po zmianie: settingChanged. `settings` bywa cudzym obiektem
  // (QfToolButton, 18.08.2026), stąd sprawdzenie valueInt.
  readonly property var appSettings: typeof settings !== "undefined" && settings !== null && typeof settings.valueInt === "function" ? settings : null
  property int arrowSize: readArrowSize()

  function readArrowSize() {
    return appSettings ? Math.max(8, Math.min(24, appSettings.valueInt("WorkField/legendArrowSize", 12))) : 12;
  }

  Connections {
    target: legend.appSettings
    ignoreUnknownSignals: true
    function onSettingChanged(key) {
      if (key === "WorkField/legendArrowSize")
        legend.arrowSize = legend.readArrowSize();
    }
  }

  property QfInformationPopup informationPopup
  property bool isVisible: false
  property VectorLayer activeLayer
  property bool allowActiveLayerChange

  model: flatLayerTree
  flickableDirection: Flickable.VerticalFlick
  boundsBehavior: Flickable.StopAtBounds
  clip: true
  spacing: 0

  function openProperties(index) {
    itemProperties.index = legend.model.index(index, 0);
    itemProperties.open();
  }

  delegate: Rectangle {
    id: rectangle
    property int itemPadding: 30 * TreeLevel
    property bool isSelectedLayer: Type === QfFlatLayerTreeModel.Layer && VectorLayerPointer && VectorLayerPointer == activeLayer
    width: parent ? parent.width : undefined
    height: line.height + 7
    color: isSelectedLayer ? QfTheme.mainColor : "transparent"
    radius: 2

    MouseArea {
      id: mouseArea
      anchors.fill: parent
      enabled: (allowActiveLayerChange || (projectInfo.activeLayer != VectorLayerPointer))
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: mouse => {
        if (!allowActiveLayerChange)
          return;
        if (VectorLayerPointer && VectorLayerPointer.isValid) {
          activeLayer = VectorLayerPointer;
          projectInfo.activeLayer = VectorLayerPointer;
        }
      }

      onDoubleClicked: {
        openProperties(index);
      }

      onPressAndHold: {
        openProperties(index);
      }

      onReleased: mouse => {
        if (mouse.button === Qt.RightButton) {
          pressAndHold(mouse);
        }
      }
    }

    Ripple {
      clip: true
      width: parent.width
      height: parent.height
      pressed: mouseArea.pressed
      anchor: parent
      active: mouseArea.pressed
      color: Material.rippleColor
    }

    Row {
      id: line
      anchors.verticalCenter: parent.verticalCenter
      leftPadding: itemPadding
      spacing: 0

      // Collapsed state visual feedback
      Row {
        id: collapsedState
        anchors.verticalCenter: parent.verticalCenter
        height: 24

        Item {
          height: 24
          width: 24
          clip: true
          anchors.verticalCenter: parent.verticalCenter

          QfToolButton {
            height: 35
            width: height
            anchors.centerIn: parent
            iconSource: QfTheme.getThemeVectorIcon('ic_legend_collapsed_state_24dp')
            iconColor: isSelectedLayer ? QfTheme.mainOverlayColor : QfTheme.mainTextColor
            bgcolor: "transparent"
            visible: HasChildren
            enabled: HasChildren
            rotation: !IsCollapsed ? 90 : 0

            Behavior on rotation {
              NumberAnimation {
                duration: 100
              }
            }

            onClicked: {
              if (HasChildren) {
                IsCollapsed = !IsCollapsed;
                projectInfo.saveLayerTreeState();
              }
            }
          }
        }

        // spacing item only when collapse button available
        Item {
          width: 5
          height: parent.height
        }
      }

      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5

        Rectangle {
          visible: Type == QfFlatLayerTreeModel.Image
          width: rectangle.width - itemPadding - 36
          height: legendImage.height + 8
          color: "#f2f2f2" // hard-coded color as most legends are intented to be displayed against white backgrounds
          radius: 4

          Flickable {
            anchors.fill: parent
            anchors.margins: 4
            contentWidth: legendImage.width
            contentHeight: legendImage.height
            clip: true
            ScrollBar.horizontal: QfScrollBar {}

            Image {
              id: legendImage
              fillMode: Image.PreserveAspectFit
              cache: true
              smooth: true
              mipmap: true
              source: {
                if (!legend.isVisible || Type != QfFlatLayerTreeModel.Image)
                  return '';
                return LegendImage;
              }
            }
          }
        }

        Item {
          id: layerVisibility
          property bool isVisible: Checkable
          height: 24
          width: visible ? parent.height : 0
          anchors.verticalCenter: parent.verticalCenter
          visible: isVisible

          QfToolButton {
            height: 35
            width: height
            opacity: Visible ? 1 : 0.25
            anchors.centerIn: parent
            iconSource: !Visible ? QfTheme.getThemeVectorIcon('ic_hide_green_48dp') : QfTheme.getThemeVectorIcon('ic_show_green_48dp')
            iconColor: isSelectedLayer ? QfTheme.mainOverlayColor : QfTheme.mainTextColor
            bgcolor: "transparent"
            enabled: (allowActiveLayerChange || (projectInfo.activeLayer != VectorLayerPointer))
            onClicked: {
              layerTree.setData(legend.model.index(index, 0), !Visible, QfFlatLayerTreeModel.Visible);
              projectInfo.saveLayerTreeState();
              flatLayerTree.mapTheme = '';
            }
          }
        }

        QfToolButton {
          id: activeLayerMarker
          visible: isSelectedLayer
          height: 22
          width: 22
          padding: 0
          enabled: false
          bgcolor: "transparent"
          anchors.verticalCenter: parent.verticalCenter
          iconSource: QfTheme.getThemeVectorIcon('ic_create_white_24dp')
          iconColor: QfTheme.mainOverlayColor
        }

        // Legend icon
        Item {
          height: 24
          width: 24
          anchors.verticalCenter: parent.verticalCenter
          visible: Type != QfFlatLayerTreeModel.Image

          Image {
            anchors.fill: parent
            anchors.margins: 4
            fillMode: Image.PreserveAspectFit
            cache: false
            smooth: true
            mipmap: true
            source: {
              if (!legend.isVisible || Type == QfFlatLayerTreeModel.Image)
                return '';
              if (LegendImage != '') {
                return LegendImage;
              } else if (Type == QfFlatLayerTreeModel.Layer) {
                if (LayerType == "vectorlayer") {
                  switch (VectorLayerPointer.geometryType()) {
                  case Qgis.GeometryType.Point:
                    return QfTheme.getThemeVectorIcon('ic_vectorlayer_point_18dp');
                  case Qgis.GeometryType.Line:
                    return QfTheme.getThemeVectorIcon('ic_vectorlayer_line_18dp');
                  case Qgis.GeometryType.Polygon:
                    return QfTheme.getThemeVectorIcon('ic_vectorlayer_polygon_18dp');
                  case Qgis.GeometryType.Null:
                  case Qgis.GeometryType.Unknown:
                    return QfTheme.getThemeVectorIcon('ic_vectorlayer_table_18dp');
                  }
                } else if (LayerType == "rasterlayer") {
                  return QfTheme.getThemeVectorIcon('ic_rasterlayer_18dp');
                } else if (LayerType == "meshlayer") {
                  return QfTheme.getThemeVectorIcon('ic_meshlayer_18dp');
                } else if (LayerType == "vectortilelayer") {
                  return QfTheme.getThemeVectorIcon('ic_vectortilelayer_18dp');
                } else if (LayerType == "annotationlayer") {
                  return QfTheme.getThemeVectorIcon('ic_annotationlayer_18dp');
                }
              } else if (Type == QfFlatLayerTreeModel.Group) {
                return QfTheme.getThemeVectorIcon('ic_group_18dp');
              } else {
                return '';
              }
            }
            opacity: Visible ? 1 : 0.25
          }
        }

        Text {
          id: layerName
          visible: Type != QfFlatLayerTreeModel.Image
          width: rectangle.width - itemPadding - 46 // legend icon + right padding
          - collapsedState.width - (layerVisibility.isVisible ? layerVisibility.width : -5) - badges.width
          // 30.12.2026 [WF-LEGEND-ARROWS]: ołówek aktywnej warstwy (22 px + odstęp 5) też zabiera miejsce —
          // bez tego w zaznaczonym wierszu dolna strzałka wypadała za krawędź panelu (zrzut Piotra 07:00)
          - (activeLayerMarker.visible ? activeLayerMarker.width + 5 : 0)
          padding: 3
          leftPadding: 0
          text: Name
          horizontalAlignment: Text.AlignLeft
          font.pointSize: QfTheme.tipFont.pointSize
          font.bold: Type == QfFlatLayerTreeModel.Group || (Type == QfFlatLayerTreeModel.Layer && VectorLayerPointer && VectorLayerPointer == activeLayer) ? true : false
          elide: Text.ElideMiddle
          opacity: Visible ? 1 : 0.25
          color: {
            if (isSelectedLayer)
              return QfTheme.mainOverlayColor;
            else if (IsValid)
              return QfTheme.mainTextColor;
            else
              return QfTheme.secondaryTextColor;
          }
        }

        RowLayout {
          id: badges
          visible: Type != QfFlatLayerTreeModel.Image
          anchors.verticalCenter: parent.verticalCenter
          spacing: 4

          QfToolButton {
            id: trackingBadge
            property bool isVisible: InTracking ? true : false
            visible: isVisible
            height: 24
            width: 24
            padding: 4
            enabled: isVisible
            round: true
            bgcolor: QfTheme.mainColor
            icon.source: QfTheme.getThemeVectorIcon('directions_walk_24dp')
            icon.color: QfTheme.mainTextColor

            onClicked: {
              displayToast(qsTr('Tracking active on this layer.'), 'info', qsTr('Stop'), function () {
                if (trackingModel.layerInActiveTracking(VectorLayerPointer)) {
                  trackingModel.stopTracker(VectorLayerPointer);
                  displayToast(qsTr('Tracking on layer %1 stopped').arg(VectorLayerPointer.name));
                }
              });
            }

            SequentialAnimation on bgcolor {
              running: isVisible && legend.isVisible
              loops: Animation.Infinite
              ColorAnimation {
                from: QfTheme.mainColor
                to: "#5a8725"
                duration: 2000
                easing.type: Easing.InOutQuad
              }
              ColorAnimation {
                from: "#5a8725"
                to: QfTheme.mainColor
                duration: 1000
                easing.type: Easing.InOutQuad
              }
            }
          }

          // WorkField 18.09.2026 — PRZESTAWIANIE WARSTW.
          //
          // Kolejnosc w drzewie to kolejnosc rysowania. Przy rysunku CAD
          // pod ortofotomapa znaczylo to, ze podkladu nie widac wcale.
          //
          // Strzalki 32 px, nie przeciaganie: w rekawicach przeciaganie
          // po liscie z grupami jest nietrafialne.
          QfToolButton {
            property bool isVisible: Type == QfFlatLayerTreeModel.Layer || Type == QfFlatLayerTreeModel.Group
            visible: isVisible
            // 28 px, nie 40: `layerName` liczy swoja szerokosc odejmujac
            // `badges.width`, wiec kazdy piksel strzalek zabiera nazwie.
            // Przy 40 nazwa gubila 80 px i podglady stylu sie nie miescily.
            height: Math.max(28, legend.arrowSize + 8)
            width: Math.max(28, legend.arrowSize + 8)
            padding: 0
            enabled: isVisible
            bgcolor: 'transparent'
            opacity: 0.7
            // WorkFieldGIS 30.12.2026 [WF-LEGEND-ARROWS] — trójkąt ok. 3× większy (Piotr): ikona
            // 48dp ma trójkąt na ok. 40% pola, a przycisk rysuje ją na połowie wysokości — wychodziło
            // ok. 6 px. Sam trójkąt 1:1, rozmiar z ustawień (domyślnie 12 px), przycisk co najmniej 28 px.
            contentItem: Canvas {
              property color fill: QfTheme.mainTextColor
              property real half: legend.arrowSize / 2
              onFillChanged: requestPaint()
              onHalfChanged: requestPaint()
              onWidthChanged: requestPaint()
              onHeightChanged: requestPaint()
              onPaint: {
                const ctx = getContext("2d");
                const w = width;
                const h = height;
                ctx.reset();
                ctx.fillStyle = fill;
                ctx.beginPath();
                ctx.moveTo(w / 2, h / 2 - half);
                ctx.lineTo(w / 2 + half, h / 2 + half);
                ctx.lineTo(w / 2 - half, h / 2 + half);
                ctx.closePath();
                ctx.fill();
              }
            }

            onClicked: {
              const w = VectorLayerPointer ? VectorLayerPointer : MapLayerPointer;
              if (!w || typeof NarzedziaProjektu === "undefined")
                return;
              // ZAMRAZAMY MODEL. Przestawienie usuwa wezel i wstawia klon,
              // a model trzyma wskaznik na stary — przy odswiezeniu wiersza
              // siega po nieistniejacy i aplikacja pada w
              // `QfFlatLayerTreeModelBase::data()` (19.09.2026).
              if (typeof flatLayerTree !== "undefined")
                flatLayerTree.freeze();
              NarzedziaProjektu.przesunWarstwe(qgisProject, w, true);
              if (typeof flatLayerTree !== "undefined")
                flatLayerTree.unfreeze(true);
              // Most przelicza kolejnosc rysowania. Slucha sygnalow modelu,
              // a ten byl zamrozony — bez tego mapa zostawala przy starej
              // kolejnosci az do ponownego otwarcia projektu.
              // 30.12.2026: na telefonie layerTreeBridge istnieje, ale bywa pusty (TypeError 29.12)
              if (typeof layerTreeBridge !== "undefined" && layerTreeBridge)
                layerTreeBridge.setCanvasLayers();
            }
          }

          QfToolButton {
            property bool isVisible: Type == QfFlatLayerTreeModel.Layer || Type == QfFlatLayerTreeModel.Group
            visible: isVisible
            // 28 px, nie 40: `layerName` liczy swoja szerokosc odejmujac
            // `badges.width`, wiec kazdy piksel strzalek zabiera nazwie.
            // Przy 40 nazwa gubila 80 px i podglady stylu sie nie miescily.
            height: Math.max(28, legend.arrowSize + 8)
            width: Math.max(28, legend.arrowSize + 8)
            padding: 0
            enabled: isVisible
            bgcolor: 'transparent'
            opacity: 0.7
            // WorkFieldGIS 30.12.2026 [WF-LEGEND-ARROWS] — trójkąt ok. 3× większy (Piotr): ikona
            // 48dp ma trójkąt na ok. 40% pola, a przycisk rysuje ją na połowie wysokości — wychodziło
            // ok. 6 px. Sam trójkąt 1:1, rozmiar z ustawień (domyślnie 12 px), przycisk co najmniej 28 px.
            contentItem: Canvas {
              property color fill: QfTheme.mainTextColor
              property real half: legend.arrowSize / 2
              onFillChanged: requestPaint()
              onHalfChanged: requestPaint()
              onWidthChanged: requestPaint()
              onHeightChanged: requestPaint()
              onPaint: {
                const ctx = getContext("2d");
                const w = width;
                const h = height;
                ctx.reset();
                ctx.fillStyle = fill;
                ctx.beginPath();
                ctx.moveTo(w / 2 - half, h / 2 - half);
                ctx.lineTo(w / 2 + half, h / 2 - half);
                ctx.lineTo(w / 2, h / 2 + half);
                ctx.closePath();
                ctx.fill();
              }
            }

            onClicked: {
              const w = VectorLayerPointer ? VectorLayerPointer : MapLayerPointer;
              if (!w || typeof NarzedziaProjektu === "undefined")
                return;
              // ZAMRAZAMY MODEL. Przestawienie usuwa wezel i wstawia klon,
              // a model trzyma wskaznik na stary — przy odswiezeniu wiersza
              // siega po nieistniejacy i aplikacja pada w
              // `QfFlatLayerTreeModelBase::data()` (19.09.2026).
              if (typeof flatLayerTree !== "undefined")
                flatLayerTree.freeze();
              NarzedziaProjektu.przesunWarstwe(qgisProject, w, false);
              if (typeof flatLayerTree !== "undefined")
                flatLayerTree.unfreeze(true);
              // Most przelicza kolejnosc rysowania. Slucha sygnalow modelu,
              // a ten byl zamrozony — bez tego mapa zostawala przy starej
              // kolejnosci az do ponownego otwarcia projektu.
              // 30.12.2026: na telefonie layerTreeBridge istnieje, ale bywa pusty (TypeError 29.12)
              if (typeof layerTreeBridge !== "undefined" && layerTreeBridge)
                layerTreeBridge.setCanvasLayers();
            }
          }

          // WorkField 23.10.2026 [WF-NEW-LAYER] — layer OUTSIDE the project database.
          // Such a layer does not travel with dane.gpkg, has no photos and is easy
          // to lose. CAD drawings (DXF/DWG) live outside on purpose — no badge.
          // Refreshed by the model reset after a move (see moveToDatabase()).
          QfToolButton {
            id: externalFileBadge
            property var dataSource: Type == QfFlatLayerTreeModel.Layer && LayerType === "vectorlayer" && typeof NarzedziaProjektu !== "undefined" && NarzedziaProjektu.dataSourcesRevision >= 0 ? NarzedziaProjektu.zrodloWarstwy(MapLayerPointer) : null
            property bool isVisible: dataSource !== null && dataSource.istnieje === true && dataSource.wBazieProjektu !== true && !/\.(dxf|dwg)$/i.test(String(dataSource.plik))
            visible: isVisible
            height: 24
            width: 24
            padding: 4
            enabled: isVisible
            bgcolor: 'transparent'
            icon.source: QfTheme.getThemeVectorIcon('ic_file_black_24dp')
            icon.color: QfTheme.warningColor

            onClicked: {
              const layer = VectorLayerPointer;
              const layerName = Name;
              displayToast(qsTr('Warstwa „%1” leży w osobnym pliku, poza bazą projektu.').arg(layerName), 'warning', qsTr('Przenieś do bazy'), function () {
                const result = NarzedziaProjektu.moveLayerToProjectDatabase(qgisProject, layer, NarzedziaProjektu.tableNameFor(layer.name));
                if (!result.ok) {
                  displayToast(result.error || qsTr('Nie udało się przenieść warstwy'), 'error');
                  return;
                }
                const saved = typeof ProjectUtils !== 'undefined' && ProjectUtils.saveProject(qgisProject);
                displayToast(saved ? qsTr('Warstwa %1 jest w bazie projektu (obiektów: %2). Projekt zapisany.').arg(layerName).arg(result.features) : qsTr('Warstwa %1 przeniesiona, ale projektu NIE zapisano.').arg(layerName), saved ? 'info' : 'error');
              });
            }
          }

          QfToolButton {
            id: invalidBadge
            property bool isVisible: Type == QfFlatLayerTreeModel.Layer && !IsValid
            visible: isVisible
            height: 24
            width: 24
            padding: 4
            enabled: isVisible
            bgcolor: 'transparent'
            opacity: 0.5
            icon.source: QfTheme.getThemeVectorIcon('ic_error_outline_24dp')
            icon.color: QfTheme.errorColor

            onClicked: {
              displayToast(qsTr('This layer is invalid. This might be due to a network issue, a missing file or a misconfiguration of the project.'));
            }
          }

          QfToolButton {
            id: lockedBadge
            property bool isVisible: ReadOnly || FeatureAdditionLocked
            visible: isVisible
            height: 24
            width: 24
            padding: 4
            enabled: isVisible
            bgcolor: 'transparent'
            opacity: 0.5

            icon.source: QfTheme.getThemeVectorIcon('ic_lock_black_24dp')
            icon.color: QfTheme.mainTextColor

            onClicked: {
              if (ReadOnly) {
                displayToast(qsTr('Warstwa jest oznaczona jako "tylko do odczytu" — dodawanie, usuwanie i edycja obiektów są wyłączone.'));
              } else {
                displayToast(qsTr('The permissions configuration of this layer disables feature addition.'));
              }
            }
          }

          QfToolButton {
            id: notesBadge
            property bool isVisible: HasNotes
            visible: isVisible
            height: 24
            width: 24
            padding: 4
            enabled: isVisible
            bgcolor: 'transparent'
            opacity: 0.5

            icon.source: QfTheme.getThemeVectorIcon('ic_note_white_24dp')
            icon.color: QfTheme.mainTextColor

            onClicked: {
              informationPopup.header = MapLayerPointer.name;
              informationPopup.title = "";
              informationPopup.descriptionFormat = Text.RichText;
              informationPopup.description = Notes;
              informationPopup.author = "";
              informationPopup.open();
            }
          }

          QfToolButton {
            id: snappingBadge
            property bool isVisible: stateMachine.state === "digitize" && qgisProject.snappingConfig.mode === Qgis.SnappingMode.AdvancedConfiguration && Type === QfFlatLayerTreeModel.Layer && LayerType === "vectorlayer" && VectorLayerPointer.geometryType() !== Qgis.GeometryType.Null && VectorLayerPointer.geometryType() !== Qgis.GeometryType.Unknown
            visible: isVisible
            height: 24
            width: 24
            padding: 4
            enabled: isVisible
            round: true
            bgcolor: SnappingEnabled ? QfTheme.mainColor : QfTheme.controlBackgroundColor
            opacity: SnappingEnabled ? 1.0 : 0.5
            icon.source: QfTheme.getThemeVectorIcon('ic_snapping_white_24dp')
            icon.color: SnappingEnabled ? 'white' : QfTheme.mainTextColor

            onClicked: {
              SnappingEnabled = !SnappingEnabled;
              projectInfo.saveLayerSnappingConfiguration(VectorLayerPointer);
            }
          }
        }
      }
    }
  }

  QfLayerTreeItemProperties {
    id: itemProperties
    layerTree: legend.model
  }
}
