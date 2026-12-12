import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQml.Models
import QtQml
import QtCharts
import QtWebView
import org.qgis
import org.qfield.core
import org.qfield.gui

/**
 * \ingroup qml
 */
Page {
  id: form

  signal confirmed
  signal cancelled
  signal temporaryStored
  signal valueChanged(var field, var oldValue, var newValue)
  signal created
  signal saved
  signal aboutToSave

  signal toolbarDragged(var deltaX, var deltaY)
  signal toolbarDragAcquired
  signal toolbarDragReleased

  signal requestGeometry(var item, var layer)
  signal requestBarcode(var item)
  signal requestJumpToPoint(var center, real scale, bool handleMargins)

  property QfDigitizingToolbar digitizingToolbar
  property QfCodeReader codeReader

  property QfAttributeFormModel model

  property alias currentTab: swipeView.currentIndex
  property alias toolbarVisible: toolbar.visible
  //! if embedded form called by RelationEditor or RelationReferenceWidget
  property bool embedded: false
  property int embeddedLevel: 0
  //setupOnly means data would be neither saved nor cleared (feature creation is handled elsewhere like e.g. in the tracking)
  property bool setupOnly: false
  property bool featureCreated: false
  property bool isVertical: false
  property bool isDraggable: false

  // WorkField: how much of this form the on-screen keyboard covers.
  // Feeds the form Flickable's bottom margin, so the content has somewhere
  // to scroll to instead of hiding the caret behind the keyboard.
  //
  // Qt is ambiguous about the units of keyboardRectangle on Android
  // (physical vs logical pixels). We do not guess: a rectangle that does
  // not fit inside the window must have arrived in physical pixels.
  readonly property real keyboardInset: {
    if (!Qt.inputMethod.visible)
      return 0;
    const kr = Qt.inputMethod.keyboardRectangle;
    if (!kr || kr.height <= 0)
      return 0;
    let scale = 1;
    const windowHeight = form.Window.height;
    if (windowHeight > 0 && kr.y > windowHeight)
      scale = Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1;
    const keyboardTop = kr.y / scale;
    const formBottom = form.mapToItem(null, 0, form.height).y;
    return Math.max(0, formBottom - keyboardTop);
  }

  property double topMargin: 0.0
  property double leftMargin: 0.0
  property double rightMargin: 0.0
  property double bottomMargin: 0.0

  // ------------------------------------------------ rozpoznanie gatunku
  //
  // Silnik (QfPlantNet) wydzielony z galerii, żeby nie pisać go drugi raz.
  // Tutaj: uruchomienie, lista kandydatów i zapis do pola.

  QfPlantNet {
    id: silnikGatunku

    onGotowe: kandydaci => {
      listaGatunkow.wyniki = kandydaci;
      listaGatunkow.open();
    }
    onBlad: tekst => displayToast(tekst, "warning")
  }

  function rozpoznajGatunek(sciezka) {
    displayToast(qsTr("Rozpoznaję gatunek…"));
    silnikGatunku.identyfikuj(sciezka);
  }

  //! Klucz ustawienia z nazwą warstwy — `gatunki` i `zdjecia_fito` mogą
  //! mieć różne pola docelowe.
  function kluczPolaGatunku() {
    const w = form.model && form.model.featureModel && form.model.featureModel.currentLayer
            ? form.model.featureModel.currentLayer.name : "?";
    return "WorkFieldPlantNet/poleGatunku/" + w;
  }

  function wpiszGatunek(lacina) {
    const m = form.model ? form.model.featureModel : null;
    console.log("GATUNEK: lacina =", lacina,
                "| model =", (form.model ? "jest" : "BRAK"),
                "| featureModel =", (m ? "jest" : "BRAK"),
                "| ustawAtrybut =", (m ? typeof m.ustawAtrybut : "-"),
                "| warstwa =", (m && m.currentLayer ? m.currentLayer.name : "BRAK"),
                "| zapamietane =", String(settings.value(kluczPolaGatunku(), "(puste)")));
    if (!m || m.ustawAtrybut === undefined) {
      displayToast(qsTr("Nie mogę zapisać nazwy — brak dostępu do pól obiektu"), "warning");
      return;
    }

    const zapamietane = String(settings.value(kluczPolaGatunku(), ""));
    if (zapamietane !== "") {
      if (m.ustawAtrybut(zapamietane, lacina)) {
        displayToast(qsTr("%1 → %2").arg(lacina).arg(zapamietane));
        return;
      }
      // Pole zniknęło ze schematu — pytamy od nowa, zamiast milczeć.
      settings.setValue(kluczPolaGatunku(), "");
    }

    // Pola do wyboru: tekstowe, bez systemowych i identyfikatorów.
    // Nazwa ZAWSZE trafia do schowka — nawet gdyby dalej coś zawiodło,
    // człowiek ma ją pod ręką i wklei ręcznie. Wynik rozpoznania jest
    // zbyt cenny, żeby przepaść przy potknięciu interfejsu.
    platformUtilities.copyTextToClipboard(lacina);

    // Pola przez LayerUtils.layerFields(), NIE przez `warstwa.fields.at(i)`.
    // Ta druga droga rzucała wyjątkiem, który QML połyka po cichu —
    // funkcja kończyła się w środku, lista pól nigdy się nie pokazywała
    // i wyglądało to jak „nic się nie dzieje". (Zmierzone: count = 16,
    // ale pętla nie doszła do końca.)
    const kandydaci = [];
    const w = m.currentLayer;
    const pola = w ? LayerUtils.layerFields(w) : [];
    for (let i = 0; i < pola.length; i++) {
      const n = pola[i].name !== undefined ? String(pola[i].name) : String(pola[i]);
      if (n === "fid" || n === "geom" || n.startsWith("ID_"))
        continue;
      kandydaci.push(n);
    }
    if (kandydaci.length === 0) {
      displayToast(qsTr("Warstwa nie ma pola, do którego można wpisać nazwę"), "warning");
      return;
    }
    wyborPolaGatunku.lacina = lacina;
    wyborPolaGatunku.pola = kandydaci;
    wyborPolaGatunku.open();
  }

  // Lista kandydatów. NIE wpisujemy najlepszego automatycznie: przy trawach
  // pierwszy bywa nietrafny, a nazwa wpisana bez sprawdzenia wygląda jak
  // oznaczenie i nikt jej już nie zweryfikuje.
  QfDialog {
    id: listaGatunkow

    property var wyniki: []

    parent: mainWindow.contentItem
    z: 10000
    modal: true
    title: qsTr("Co to za gatunek?")
    standardButtons: Dialog.Cancel
    width: Math.min(mainWindow.width - 40, 460)

    background: Rectangle {
      color: QfTheme.mainBackgroundColor
      radius: 6
      border.width: 1
      border.color: QfTheme.controlBorderColor
    }

    contentItem: ListView {
      implicitHeight: Math.min(contentHeight, mainWindow.height * 0.55)
      clip: true
      model: listaGatunkow.wyniki

      delegate: ItemDelegate {
        required property var modelData
        width: ListView.view.width
        height: 58

        contentItem: Column {
          spacing: 2
          Row {
            spacing: 8
            Text {
              // Procent PRZED nazwą: od razu widać, czy to pewne
              // rozpoznanie, czy zgadywanie.
              text: modelData.score + "%"
              font.bold: true
              font.pointSize: QfTheme.tipFont.pointSize
              color: modelData.score >= 50 ? QfTheme.mainColor
                     : modelData.score >= 20 ? QfTheme.warningColor
                                             : QfTheme.secondaryTextColor
            }
            Text {
              text: modelData.lacina
              font.italic: true
              font.pointSize: QfTheme.tipFont.pointSize
              color: QfTheme.mainTextColor
            }
          }
          Text {
            text: modelData.ludowa
            visible: text !== ""
            font.pointSize: QfTheme.tinyFont.pointSize
            color: QfTheme.secondaryTextColor
          }
        }

        onClicked: {
          listaGatunkow.close();
          form.wpiszGatunek(modelData.lacina);
        }
      }
    }
  }

  // Pytamy RAZ na warstwę. Ustawienie zapamiętane W APLIKACJI, nie
  // w projekcie — bo projekt przy każdym wydaniu jedzie z biura
  // i nadpisałby wybór zrobiony w terenie.
  QfDialog {
    id: wyborPolaGatunku

    property string lacina: ""
    property var pola: []

    parent: mainWindow.contentItem
    z: 10000
    modal: true
    title: qsTr("Do którego pola wpisać nazwę?")
    standardButtons: Dialog.Cancel
    width: Math.min(mainWindow.width - 40, 420)

    background: Rectangle {
      color: QfTheme.mainBackgroundColor
      radius: 6
      border.width: 1
      border.color: QfTheme.controlBorderColor
    }

    contentItem: ListView {
      implicitHeight: Math.min(contentHeight, mainWindow.height * 0.5)
      clip: true
      model: wyborPolaGatunku.pola

      delegate: ItemDelegate {
        required property var modelData
        width: ListView.view.width
        height: 48
        contentItem: Text {
          text: modelData
          color: QfTheme.mainTextColor
          font.pointSize: QfTheme.tipFont.pointSize
          verticalAlignment: Text.AlignVCenter
        }
        onClicked: {
          settings.setValue(form.kluczPolaGatunku(), modelData);
          wyborPolaGatunku.close();
          form.wpiszGatunek(wyborPolaGatunku.lacina);
        }
      }
    }
  }

  function requestCancel() {
    if (!qfieldSettings.autoSave) {
      cancelDialog.open();
    } else {
      cancel();
    }
  }

  function resetTabs() {
    tabRow.currentIndex = 0;
    if (contentRepeater.itemAt(0) && contentRepeater.itemAt(0).length > 0) {
      contentRepeater.itemAt(0).children[0].contentY = 0;
    }
  }

  clip: true
  states: [
    State {
      name: 'ReadOnly'
    },
    State {
      name: 'Edit'
    },
    State {
      name: 'Add'
    }
  ]

  /**
   * This is a relay to forward private signals to internal components.
   */
  QtObject {
    id: master

    /**
     * When set to true, changed value signals are ignored to avoid double feature creation / save when in fast editing mode
     */
    property bool ignoreChanges: false
  }

  ColumnLayout {
    id: container
    anchors.fill: parent
    anchors.leftMargin: form.leftMargin
    anchors.rightMargin: form.rightMargin

    // [WF-OBJECT-NUMBER] 24.10.2026 (Piotr): the number of the object is basic
    // in an inventory, so it stands at the very top of the form, read only,
    // whatever the layout of the form made in QGIS. Not shown for a new object
    // (the number is given on saving) nor when several objects are edited at
    // once. Source chosen in Settings → „Obiekty i zdjęcia” (per layer or the
    // application default: field NR when filled, otherwise fid); an empty
    // chosen field falls back to fid.
    Rectangle {
      id: objectNumberBar

      // Changed in Settings while the same object stays open — the header
      // did not follow (Piotr 10:00). The setting and the layer property
      // announce changes; the counter makes the binding read them again.
      property int revision: 0

      Connections {
        target: typeof settings !== "undefined" ? settings : null
        ignoreUnknownSignals: true

        function onSettingChanged(key) {
          if (key === "WorkField/objectNumberDefault")
            objectNumberBar.revision++;
        }
      }

      Connections {
        target: form.model && form.model.featureModel ? form.model.featureModel.currentLayer : null
        ignoreUnknownSignals: true

        function onCustomPropertyChanged(key) {
          if (key === "workfield/objectNumberField")
            objectNumberBar.revision++;
        }
      }

      readonly property var objectNumber: {
        objectNumberBar.revision; // re-read after a change in Settings
        const featureModel = form.model ? form.model.featureModel : null;
        if (!featureModel || form.state === 'Add' || featureModel.modelMode === QfFeatureModel.MultiFeatureModel)
          return null;
        const feature = featureModel.feature;
        const layer = featureModel.currentLayer;
        if (!layer || !feature || !(feature.id >= 0))
          return null;
        // [WF-OBJECT-NUMBER-SETTING] Settings → „Obiekty i zdjęcia”: per layer
        // (saved with the project), else the application default.
        const perLayer = String(layer.customProperty("workfield/objectNumberField", "") || "");
        const choice = perLayer !== "" ? perLayer : String(typeof settings !== "undefined" ? settings.value("WorkField/objectNumberDefault", "auto") : "auto");
        if (choice !== "fid") {
          const wanted = (choice === "auto" ? "NR" : choice).toUpperCase();
          const fields = LayerUtils.layerFields(layer);
          for (let i = 0; i < fields.length; i++) {
            const name = String(fields[i].name);
            if (name.toUpperCase() === wanted) {
              const value = feature.attribute(name);
              if (value !== undefined && value !== null && String(value) !== "") {
                console.log("WorkField [WF-OBJECT-NUMBER-SETTING]: header " + layer.name + " choice \"" + choice + "\" → " + name);
                return {
                  "source": name,
                  "value": String(value)
                };
              }
            }
          }
        }
        console.log("WorkField [WF-OBJECT-NUMBER-SETTING]: header " + layer.name + " choice \"" + choice + "\" → fid");
        return {
          "source": "fid",
          "value": String(feature.id)
        };
      }

      visible: objectNumber !== null
      Layout.fillWidth: true
      Layout.preferredHeight: visible ? 34 : 0
      color: QfTheme.controlBackgroundAlternateColor

      Text {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: objectNumberBar.objectNumber ? qsTr("Nr obiektu (%1): %2").arg(objectNumberBar.objectNumber.source).arg(objectNumberBar.objectNumber.value) : ""
        font: QfTheme.strongFont
        color: QfTheme.mainTextColor
      }
    }

    QfTabBar {
      id: tabRow
      objectName: "tabRow"
      visible: form.model.hasTabs
      model: form.model.hasTabs ? form.model : 0
      Layout.fillWidth: true
      Layout.preferredHeight: defaultHeight

      delegate: TabButton {
        id: tabButton

        property bool isCurrentIndex: index == tabRow.currentIndex
        property bool constraintHardValid: !!ConstraintHardValid
        property bool constraintSoftValid: !!ConstraintSoftValid

        objectName: "tabRowdDelegate_" + index
        text: Name
        topPadding: 0
        bottomPadding: 0
        leftPadding: !form.model.isWizard && (!ConstraintHardValid || !ConstraintSoftValid) ? 22 : 8
        rightPadding: 8
        width: form.model.isWizard ? tabRow.width : contentItem.width + leftPadding + rightPadding
        height: 48

        onClicked: {
          tabRow.currentIndex = index;
        }

        background: Rectangle {
          implicitWidth: parent.width
          implicitHeight: parent.height
          color: "transparent"

          Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 10
            height: 10
            radius: 5
            color: !ConstraintHardValid ? QfTheme.errorColor : QfTheme.warningColor
            visible: !form.model.isWizard && (!ConstraintHardValid || !ConstraintSoftValid)
          }
        }

        contentItem: Text {
          id: tabText
          // Make sure the width is derived from the text so we can get wider
          // than the parent item and the Flickable is useful
          width: form.model.isWizard ? parent.width : paintedWidth
          height: parent.height
          leftPadding: form.model.isWizard ? 4 : 0
          text: tabButton.text
          color: !tabButton.enabled ? QfTheme.mainTextDisabledColor : tabButton.down ? Qt.darker(QfTheme.mainColor, 1.5) : isCurrentIndex ? QfTheme.mainColor : QfTheme.mainTextColor
          font.pointSize: QfTheme.tipFont.pointSize
          font.weight: isCurrentIndex ? Font.DemiBold : Font.Normal

          horizontalAlignment: form.model.isWizard ? Text.AlignLeft : Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
      }

      onCurrentIndexChanged: if (swipeView.currentIndex != tabRow.currentIndex) {
        swipeView.currentIndex = tabRow.currentIndex;
      }
    }

    /**
     * The main form content area
     */
    SwipeView {
      id: swipeView
      Layout.fillWidth: true
      Layout.fillHeight: true
      currentIndex: tabRow.currentIndex
      onCurrentIndexChanged: if (tabRow.currentIndex != swipeView.currentIndex) {
        tabRow.currentIndex = swipeView.currentIndex;
      }
      clip: true

      Repeater {
        id: contentRepeater
        // One page per tab in tabbed forms, 1 page in auto forms
        model: form.model.hasTabs ? form.model : 1

        Loader {
          id: contentLoader

          property bool activeNeeded: SwipeView.isCurrentItem || SwipeView.isNextItem || SwipeView.isPreviousItem
          onActiveNeededChanged: {
            if (activeNeeded && !active) {
              active = true;
            }
          }
          active: false
          asynchronous: false

          sourceComponent: Flickable {
            id: contentView

            property int contentIndex: index

            width: form.width - form.leftMargin - form.rightMargin
            contentWidth: content.width
            contentHeight: content.height
            // WorkField: keyboardInset is read back by TextEdit.qml, which
            // needs to know how much of this Flickable is actually covered.
            property real keyboardInset: form.keyboardInset
            // WorkField 31.08.2026 — ZAPAS na kursor przy koncu tekstu.
            //
            // `scrollCaretIntoView` (latka 31) chce przewinac tak, zeby kursor
            // mial margines jednej linii nad krawedzia:
            //     target = caretBottom + margin - visibleHeight
            // ...po czym przycina to do:
            //     maxY = contentHeight + bottomMargin - height
            //
            // Bez zapasu maxY to DOKLADNIE koniec tresci, wiec kursor na
            // ostatniej linii ladowal na samej krawedzi — widac bylo pol
            // linii albo nic. Przy krotszym tekscie problemu nie ma, bo
            // kursor jest w srodku i target nie siega maxY. Stad wrazenie,
            // ze wina jest klawiatura albo dlugosc pola.
            //
            // Upstream ma ten sam kod — to niedopatrzenie latki 31, ktora
            // dodala przewijanie, ale nie dala mu DOKAD przewinac.
            bottomMargin: form.bottomMargin + (form.model.isWizard ? wizardNavigationContainer.height : 0) + keyboardInset + Math.max(200, form.height * 0.5)
            clip: true
            ScrollBar.vertical: QfScrollBar {}
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {
              anchors.fill: parent
              color: QfTheme.mainBackgroundColor
            }

            Flow {
              id: content
              width: form.width - form.leftMargin - form.rightMargin
              bottomPadding: 10

              QfSubModel {
                id: contentModel
                model: form.model
                rootIndex: form.model.index(form.model.hasTabs ? contentIndex : -1, 0)
              }

              Repeater {
                // Note: digitizing a child geometry will temporarily hide the feature form,
                // we need to preserve items so signal connections are kept alive
                model: form.model.hasTabs ? contentModel : form.model
                objectName: "fieldRepeater"
                delegate: fieldItem
              }
            }
          }
        }
      }
    }
  }

  Rectangle {
    id: wizardNavigationContainer
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom

    height: wizardNavigationLayout.childrenRect.height + form.bottomMargin + 20
    color: QfTheme.darkTheme ? QfTheme.mainBackgroundColorSemiOpaque : QfTheme.lightestGraySemiOpaque
    visible: form.model.isWizard && (tabRow.count > 1 || form.state !== 'ReadOnly')

    RowLayout {
      id: wizardNavigationLayout
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.leftMargin: 10
      anchors.rightMargin: 10
      anchors.bottomMargin: form.bottomMargin + 10
      spacing: 10

      QfButton {
        id: previousPageButton

        property bool isFirstPage: tabRow.currentIndex === 0

        Layout.preferredWidth: (parent.width - progressRing.size - 20) / 2
        visible: tabRow.count > 1
        borderColor: QfTheme.secondaryTextColor
        bgcolor: "transparent"
        color: QfTheme.mainTextColor
        text: qsTr("Previous page")
        opacity: isFirstPage ? 0.5 : 1.0

        onClicked: {
          if (!isFirstPage) {
            tabRow.currentIndex--;
          }
        }
      }

      QfProgressRing {
        id: progressRing
        Layout.preferredWidth: size
        Layout.preferredHeight: size
        Layout.alignment: Qt.AlignVCenter
        visible: tabRow.count > 1
        value: tabRow.currentIndex > 0 ? tabRow.currentIndex / (tabRow.count - 1) : 0.0
        size: 24
        color: {
          if (form.state !== 'ReadOnly') {
            if (nextPageButton.isLastPage) {
              return nextPageButton.bgcolor;
            }
            if (tabRow.currentItem) {
              if (!tabRow.currentItem.constraintHardValid) {
                return QfTheme.errorColor;
              } else if (!tabRow.currentItem.constraintSoftValid) {
                return QfTheme.warningColor;
              }
            }
          }
          return QfTheme.mainTextColor;
        }
        backgroundColor: Qt.hsla(color.hslHue, color.hslSaturation, color.hslLightness, 0.2)
      }

      QfButton {
        id: nextPageButton

        property bool isLastPage: tabRow.currentIndex >= (tabRow.count - 1)
        property bool isCurrentPageConstraintHardValid: !tabRow.currentItem || tabRow.currentItem.constraintHardValid

        Layout.fillWidth: tabRow.count <= 1
        Layout.preferredWidth: (parent.width - progressRing.size - 20) / 2
        borderColor: isLastPage && form.state !== 'ReadOnly' ? bgcolor : QfTheme.secondaryTextColor
        bgcolor: isLastPage && form.state !== 'ReadOnly' ? !form.model.constraintsHardValid ? QfTheme.errorColor : !form.model.constraintsSoftValid ? QfTheme.warningColor : QfTheme.mainColor : "transparent"
        color: isLastPage && form.state !== 'ReadOnly' ? QfTheme.mainOverlayColor : QfTheme.mainTextColor
        text: isLastPage && form.state !== 'ReadOnly' ? qsTr("Save") : qsTr("Next page")
        opacity: (isLastPage && form.state === 'ReadOnly') ? 0.5 : 1.0

        onClicked: {
          if (!isCurrentPageConstraintHardValid && form.state !== 'ReadOnly') {
            displayToast(qsTr('Hard constraints not satisfied'), 'error');
          } else if (isLastPage && form.state !== 'ReadOnly') {
            if (!form.model.constraintsHardValid) {
              displayToast(qsTr('Hard constraints not satisfied'), 'error');
            } else {
              form.confirm();
            }
          } else if (!isLastPage) {
            tabRow.currentIndex++;
          }
        }
      }
    }
  }

  Component {
    id: spacerContainer

    Item {
      height: childrenRect.height
      anchors {
        left: parent.left
        right: parent.right
        leftMargin: 12
        rightMargin: 12
      }

      Item {
        width: parent.width
        height: 36

        Rectangle {
          anchors.centerIn: parent
          width: parent.width * 0.66
          height: 3
          radius: 1
          color: QfTheme.controlBackgroundAlternateColor
          visible: containerName !== ""
        }
      }
    }
  }

  Component {
    id: textContainer

    Item {
      height: childrenRect.height
      anchors {
        left: parent.left
        right: parent.right
        leftMargin: 12
        rightMargin: 12
      }

      Label {
        id: textLabel
        width: parent.width
        height: containerName !== '' ? undefined : topPadding + bottomPadding
        text: containerName
        wrapMode: Text.WordWrap
        font.pointSize: QfTheme.tinyFont.pointSize
        font.bold: true
        topPadding: 10
        bottomPadding: 5
        color: labelOverrideColor !== undefined && labelOverrideColor ? labelColor : QfTheme.mainTextColor
      }

      Text {
        id: textContent
        text: containerCode
        wrapMode: Text.WordWrap
        font: QfTheme.defaultFont
        anchors {
          left: parent.left
          right: parent.right
          top: textLabel.bottom
        }
        bottomPadding: 10
        opacity: textLabel.opacity
        color: QfTheme.mainTextColor
        linkColor: QfTheme.mainColor
        onLinkActivated: link => {
          Qt.openUrlExternally(link);
        }
      }
    }
  }

  Component {
    id: qmlContainer

    Item {
      property QfExpressionEvaluator expression: QfExpressionEvaluator {
        attributeFormModel: form.model

        feature: form.model.featureModel.feature
        onFeatureChanged: {
          expressionChanged();
        }
      }

      height: childrenRect.height
      anchors {
        left: parent.left
        right: parent.right
        leftMargin: 12
      }

      Label {
        id: qmlLabel
        width: parent.width
        height: containerName !== '' ? undefined : topPadding + bottomPadding
        text: containerName
        wrapMode: Text.WordWrap
        font.pointSize: QfTheme.tinyFont.pointSize
        font.bold: true
        topPadding: 10
        bottomPadding: 5
        color: labelOverrideColor !== undefined && labelOverrideColor ? labelColor : QfTheme.mainTextColor
      }

      Item {
        id: qmlItem

        property string code: containerCode
        property var obj: undefined

        onCodeChanged: {
          if (obj !== undefined) {
            obj.destroy();
          }
          obj = Qt.createQmlObject(code, qmlItem, 'qmlContent');
        }

        height: childrenRect.height
        anchors {
          left: parent.left
          rightMargin: 12
          right: parent.right
          top: qmlLabel.bottom
        }
      }
    }
  }

  Component {
    id: htmlContainer

    Item {
      property string htmlCode: containerCode
      property var htmlItem: undefined

      height: childrenRect.height
      anchors {
        left: parent.left
        right: parent.right
        leftMargin: 12
      }

      Label {
        id: htmlLabel
        width: parent.width
        height: containerName !== '' ? undefined : topPadding + bottomPadding
        text: containerName
        wrapMode: Text.WordWrap
        font.pointSize: QfTheme.tinyFont.pointSize
        font.bold: true
        topPadding: 10
        bottomPadding: 5
        color: labelOverrideColor !== undefined && labelOverrideColor ? labelColor : QfTheme.mainTextColor
      }

      Item {
        id: htmlContent
        height: childrenRect.height
        anchors {
          left: parent.left
          rightMargin: 12
          right: parent.right
          top: htmlLabel.bottom
        }
      }

      onHtmlCodeChanged: {
        if (htmlItem === undefined) {
          htmlItem = Qt.createQmlObject('import QtWebView;
            WebView {
              id: htmlItem;
              height: 0;
              opacity: 0;
              anchors { top: parent.top; left: parent.left; right: parent.right; }
              onLoadingChanged: {
                if (!loading) {
                  runJavaScript("document.body.offsetHeight", function(result) {
                    anchors.left = parent.left;
                    width = parent.width;
                    height = (result + 18);
                    opacity = 1.0;
                  });
                }
              }
            }', htmlContent);
        }
        htmlItem.loadHtml(htmlCode);
      }
    }
  }

  Component {
    id: innerContainer

    Item {
      height: childrenRect.height
      anchors {
        left: parent.left
        right: parent.right
      }

      Flow {
        id: innerContainerContent
        anchors {
          left: parent.left
          right: parent.right
        }

        Repeater {
          model: QfSubModel {
            id: innerSubModel
            model: form.model
            rootIndex: form.model.mapFromSource(containerGroupIndex)
          }
          delegate: fieldItem
        }

        Connections {
          target: form.model

          function onModelReset() {
            if (containerGroupIndex !== undefined && innerContainer.visible) {
              innerSubModel.rootIndex = form.model.mapFromSource(containerGroupIndex);
            }
          }
        }
      }
    }
  }

  DelegateChooser {
    id: fieldItem
    role: "Type"

    DelegateChoice {
      roleValue: "field"
      delegate: editorItem
    }
    DelegateChoice {
      roleValue: "relation"
      delegate: editorItem
    }
    DelegateChoice {
      roleValue: "container"
      delegate: containerItem
    }
    DelegateChoice {
      roleValue: "qml"
      delegate: widgetItem
    }
    DelegateChoice {
      roleValue: "html"
      delegate: widgetItem
    }
    DelegateChoice {
      roleValue: "text"
      delegate: widgetItem
    }
    DelegateChoice {
      roleValue: "spacer"
      delegate: widgetItem
    }
  }

  Component {
    id: dummyContainer

    Item {}
  }

  /**
   * A QML/HTML/text/spacer widget
   */
  Component {
    id: widgetItem

    Item {
      width: parent && parent.width > 0 ? parent.width / ColumnCount > 190 ? parent.width / ColumnCount : parent.width : form.width
      height: widgetLoader.height

      Loader {
        id: widgetLoader

        property string containerName: Name || ''
        property string containerCode: EditorWidgetCode || ''
        property var labelOverrideColor: LabelOverrideColor
        property var labelColor: LabelColor
        property string itemType: Type

        active: form.model.featureModel.modelMode !== QfFeatureModel.MultiFeatureModel
        height: status == Loader.Ready ? item.childrenRect.height : 0
        anchors {
          left: parent.left
          right: parent.right
        }

        sourceComponent: {
          if (Type === 'qml') {
            return qmlContainer;
          } else if (Type === 'html') {
            return htmlContainer;
          } else if (Type === 'text') {
            return textContainer;
          } else if (Type === 'spacer') {
            return spacerContainer;
          }
          return dummyContainer;
        }
      }
    }
  }

  /**
   * A container
   */
  Component {
    id: containerItem

    Item {
      width: parent && parent.width > 0 ? parent.width / ColumnCount > 190 ? parent.width / ColumnCount : parent.width : form.width
      height: fieldGroupTitle.height + containerLoader.height

      Rectangle {
        id: fieldGroupBackground

        anchors.fill: parent
        visible: GroupColor ? true : false
        color: GroupColor ? Qt.hsla(GroupColor.hslHue, GroupColor.hslSaturation, GroupColor.hslLightness, 0.05) : "transparent"
      }

      Rectangle {
        id: fieldGroupTitle

        width: parent.width
        height: GroupName !== '' ? childrenRect.height : 0
        color: GroupColor ? Qt.hsla(GroupColor.hslHue, GroupColor.hslSaturation, GroupColor.hslLightness, 0.5) : QfTheme.controlBorderColor

        Rectangle {
          width: 5
          height: parent.height
          anchors.top: parent.top
          anchors.left: parent.left
          color: GroupColor ? GroupColor : "transparent"
        }

        Text {
          leftPadding: 10
          rightPadding: 10
          topPadding: 5
          bottomPadding: 5
          width: parent.width
          font.pointSize: QfTheme.tipFont.pointSize
          font.bold: true
          color: QfTheme.mainTextColor
          text: GroupName || ''
          wrapMode: Text.WordWrap
        }
      }

      Loader {
        id: containerLoader

        property var containerGroupIndex: GroupIndex
        property var labelOverrideColor: LabelOverrideColor
        property var labelColor: LabelColor
        property string itemType: Type

        active: GroupIndex !== undefined && GroupIndex.valid
        height: status == Loader.Ready ? item.childrenRect.height : 0
        anchors {
          left: parent.left
          right: parent.right
          top: fieldGroupTitle.bottom
        }

        sourceComponent: innerContainer
      }
    }
  }

  /**
   * A field editor
   */
  Component {
    id: editorItem

    Item {
      width: parent && parent.width > 0 ? parent.width / ColumnCount > 190 ? parent.width / ColumnCount : parent.width : form.width
      height: fieldContainer.height

      Item {
        id: fieldContainer

        property bool isVisible: (Type === 'field' && EditorWidget !== "Hidden") || Type === 'relation'

        visible: isVisible
        height: isVisible ? childrenRect.height : 0
        anchors {
          left: parent.left
          right: parent.right
          leftMargin: 12
        }

        Label {
          id: fieldLabel
          width: parent.width
          height: Name !== '' ? undefined : topPadding + bottomPadding
          text: Name || ''
          wrapMode: Text.WordWrap
          font.family: LabelOverrideFont ? LabelFont.family : QfTheme.tinyFont.family
          font.pointSize: QfTheme.tinyFont.pointSize
          font.bold: LabelOverrideFont ? LabelFont.bold : true
          font.italic: LabelOverrideFont ? LabelFont.italic : false
          font.underline: LabelOverrideFont ? LabelFont.underline : false
          font.strikeout: LabelOverrideFont ? LabelFont.strikeout : false
          topPadding: 10
          bottomPadding: 5
          opacity: !AttributeEditable && form.state === "Edit" ? (LabelOverrideColor ? 0.5 : 1.0) : 1.0
          color: LabelOverrideColor ? LabelColor : (!AttributeEditable && form.state !== "ReadOnly" ? QfTheme.mainTextDisabledColor : QfTheme.mainTextColor)
        }

        Label {
          id: constraintDescriptionLabel
          anchors {
            left: parent.left
            right: parent.right
            top: fieldLabel.bottom
            rightMargin: 10
          }

          font.pointSize: fieldLabel.font.pointSize * 0.8
          text: {
            if (ConstraintHardValid && ConstraintSoftValid)
              return '';
            return ConstraintDescription || '';
          }
          height: !ConstraintHardValid || !ConstraintSoftValid ? undefined : 0
          visible: !ConstraintHardValid || !ConstraintSoftValid
          opacity: fieldLabel.opacity
          color: !ConstraintHardValid ? QfTheme.errorColor : QfTheme.warningColor
          wrapMode: Text.WordWrap
        }

        Item {
          id: placeholder
          height: attributeEditorLoader.childrenRect.height
          anchors {
            left: parent.left
            right: fieldMenuButton.left
            top: constraintDescriptionLabel.bottom
            rightMargin: fieldMenuButton.visible ? 5 : 0
          }

          Loader {
            id: attributeEditorLoader
            objectName: "attributeEditorLoader" + Name

            anchors {
              left: parent.left
              right: parent.right
            }

            //disable widget if it's:
            // - not activated in multi edit mode
            // - not set to editable in the widget configuration
            // - not in edit mode (ReadOnly)
            // - a relation in multi edit mode
            property bool isAdding: form.state === 'Add'
            property bool isEditing: form.state !== 'ReadOnly'
            property bool isEnabled: !!AttributeEditable && form.state !== 'ReadOnly' && !(Type === 'relation' && form.model.featureModel.modelMode == QfFeatureModel.MultiFeatureModel)
            property bool isEditable: !!AttributeEditable && !(Type === 'relation' && form.model.featureModel.modelMode == QfFeatureModel.MultiFeatureModel)

            property var value: AttributeValue
            property var config: (EditorWidgetConfig || {})
            property var widget: EditorWidget
            property var relationEditorWidget: RelationEditorWidget
            property var relationEditorWidgetConfig: RelationEditorWidgetConfig
            property var field: Field
            property var fieldLabel: Name
            property var relationId: RelationId
            property var nmRelationId: NmRelationId
            property var constraintHardValid: ConstraintHardValid
            property var constraintSoftValid: ConstraintSoftValid
            property bool constraintsHardValid: form.model.constraintsHardValid
            property bool constraintsSoftValid: form.model.constraintsSoftValid
            property var currentFeature: form.model.featureModel.feature
            property var currentLayer: form.model.featureModel.currentLayer
            property bool autoSave: qfieldSettings.autoSave

            active: widget !== undefined && widget !== "Hidden"
            source: {
              if (widget === 'RelationEditor') {
                return 'editorwidgets/relationeditors/' + (RelationEditorWidget || 'relation_editor') + '.qml';
              }
              // WorkField 02.09.2026 — dlugi tekst do OSOBNEGO widgetu.
              //
              // `TextEdit` z wielolinia rosnie razem z trescia i po 600-800
              // znakach kursor schodzi pod krawedz — nie widac, co sie pisze.
              // Dziewiec prob naprawy w miejscu nie zdjelo problemu
              // (patrz claude/KURSOR_dlugi_tekst.md).
              //
              // Nowego TYPU widgetu nie da sie dodac: nazwa pliku bierze sie
              // wprost z typu ustawionego w QGIS, a jego listy nie rozszerzymy.
              // Wiec przekierowujemy TextEdit z wlaczona wielolinia —
              // w projekcie nie zmienia sie nic.
              //
              // Gdy plik sie nie wczyta, linia 1083 wraca do TextEdit,
              // wiec pole nie zniknie nawet przy bledzie.
              if (widget === 'TextEdit' && config && config['IsMultiline'] === true) {
                return 'editorwidgets/QfEditorWidgetLongText.qml';
              }
              return 'editorwidgets/QfEditorWidget' + (widget || 'TextEdit') + '.qml';
            }

            onLoaded: {
              item.isLoaded = true;
            }

            onStatusChanged: {
              if (attributeEditorLoader.status === Loader.Error) {
                source = (widget === 'RelationEditor') ? 'editorwidgets/relationeditors/relation_editor.qml' : 'editorwidgets/QfEditorWidgetTextEdit.qml';
              }
            }
          }

          Connections {
            target: attributeEditorLoader.item

            function onValueChangeRequested(value, isNull) {
              //do not compare AttributeValue and value with strict comparison operators
              if ((AttributeValue != value || (AttributeValue !== undefined && isNull)) && !(AttributeValue === undefined && isNull)) {
                let oldValue = AttributeValue;
                AttributeValue = isNull ? undefined : value;
                valueChanged(Field, oldValue, AttributeValue);
                if (!AttributeAllowEdit && form.model.featureModel.modelMode == QfFeatureModel.MultiFeatureModel) {
                  AttributeAllowEdit = true;
                }
                if (qfieldSettings.autoSave && !setupOnly && !master.ignoreChanges) {
                  // indirect action, no need to check for success and display a toast, the log is enough
                  save();
                }
              }
            }
            function onRequestGeometry(item, layer) {
              form.digitizingToolbar.geometryRequested = true;
              form.digitizingToolbar.geometryRequestedItem = item;
              form.digitizingToolbar.geometryRequestedLayer = layer;
            }

            function onRequestBarcode(item) {
              form.codeReader.barcodeRequestedItem = item;
              form.codeReader.open();
            }

            // WorkField 01.09.2026 — rozpoznanie gatunku ze zdjęcia.
            // Widget zgłasza, formularz wykonuje: tylko on ma dostęp do
            // wszystkich pól obiektu.
            function onRequestSpeciesName(sciezkaZdjecia) {
              form.rozpoznajGatunek(sciezkaZdjecia);
            }

            function onRequestJumpToPoint(center, scale, handleMargins) {
              form.requestJumpToPoint(center, scale, handleMargins);
            }
          }
        }

        QfToolButton {
          id: fieldMenuButton
          anchors {
            right: rememberButton.left
            top: constraintDescriptionLabel.bottom
            rightMargin: 5
          }

          visible: attributeEditorLoader.isEnabled && attributeEditorLoader.item && attributeEditorLoader.item.hasMenu
          enabled: visible
          width: visible ? QfTheme.toolButtonSize : 0

          iconSource: QfTheme.getThemeVectorIcon("ic_dot_menu_black_24dp")
          iconColor: QfTheme.mainTextColor
          bgcolor: "transparent"

          onClicked: {
            attributeEditorLoader.item.menu.popup(fieldMenuButton.x, fieldMenuButton.y);
          }
        }

        QfToolButton {
          id: rememberButton
          visible: !!CanRememberValue && form.state === "Add" && EditorWidget !== "Hidden" && EditorWidget !== 'RelationEditor'
          width: visible ? QfTheme.toolButtonSize : 0

          iconSource: QfTheme.getThemeVectorIcon("ic_pin_black_24dp")
          iconColor: RememberValue ? QfTheme.mainColor : QfTheme.mainTextColor
          bgcolor: "transparent"

          anchors {
            right: parent.right
            top: constraintDescriptionLabel.bottom
            verticalCenter: fieldMenuButton.verticalCenter
            rightMargin: visible ? 15 : 10
          }

          onClicked: {
            RememberValue = !RememberValue;
            if (RememberValue) {
              displayToast(qsTr("The last entered value for this field will be remembered and reused when creating new features"));
            } else {
              displayToast(qsTr("The last entered value for this field will not be reused when creating new features"));
            }
            projectInfo.saveLayerRememberedFields(form.model.featureModel.currentLayer);
          }
        }

        Label {
          id: multiEditAttributeLabel
          text: (AttributeAllowEdit ? qsTr("Value applied") : qsTr("Value skipped")) + qsTr(" (click to toggle)")
          visible: form.model.featureModel.modelMode == QfFeatureModel.MultiFeatureModel && Type !== 'relation'
          height: form.model.featureModel.modelMode == QfFeatureModel.MultiFeatureModel ? undefined : 0
          bottomPadding: form.model.featureModel.modelMode == QfFeatureModel.MultiFeatureModel ? 15 : 0
          anchors {
            left: parent.left
            top: placeholder.bottom
            rightMargin: 10
          }
          font: QfTheme.tipFont
          color: AttributeAllowEdit ? QfTheme.mainColor : QfTheme.secondaryTextColor

          MouseArea {
            anchors.fill: parent
            onClicked: {
              AttributeAllowEdit = !AttributeAllowEdit;
            }
          }
        }
      }
    }
  }

  // WorkField: haptyka o sile z karty Teren (0 = wylaczona)
  function haptyka(baza) {
    const sila = typeof settings !== 'undefined' ? settings.valueInt('WorkField/haptykaSila', 3) : 3;
    if (sila > 0 && typeof platformUtilities !== 'undefined') {
      platformUtilities.vibrate(baza * sila);
    }
  }

  function confirm() {
    if (form.state === "ReadOnly") {
      return;
    }

    //if this is not handled before (e.g. when this is called because the drawer is closed by tipping on the map)
    if (!model.constraintsHardValid) {
      displayToast(qsTr('Hard constraints not satisfied'), 'error');
      cancel();
      return;
    } else if (!model.constraintsSoftValid) {
      displayToast(qsTr('Soft constraints were not satisified'));
    }
    parent.focus = true;
    if (setupOnly) {
      temporaryStored();
      return;
    }
    if (!save()) {
      featureCreated = false;
      return;
    }
    state = 'Edit';
    featureCreated = false;
    confirmed();
  }

  function save() {
    if (!model.constraintsHardValid) {
      return false;
    }
    aboutToSave();
    master.ignoreChanges = true;
    let isSuccess = false;
    let errorPushed = false;
    if (form.state === 'Add' && !featureCreated) {
      if (!model.featureModel.featureAdditionLocked) {
        isSuccess = model.create();
        featureCreated = isSuccess;
        if (isSuccess) {
          created();
        }
      } else {
        isSuccess = false;
        errorPushed = true;
        displayToast(qsTr('Feature addition disabled'), 'warning');
      }
    } else {
      isSuccess = model.save();
      if (isSuccess) {
        saved();
      }
    }
    master.ignoreChanges = false;
    if (isSuccess) {
      // WorkField: silne potwierdzenie zapisu obiektu — wyczuwalne w rekawicy
      haptyka(80);
    }
    if (!isSuccess && !errorPushed) {
      displayToast(qsTr('Unable to save changes'), 'error');
    }
    return isSuccess;
  }

  //! Wyjście nastąpiło PO UDANYM ZAPISIE, nie przez porzucenie zmian.
  //! `cancel()` sprząta stan formularza także wtedy — a odbiorca sygnału
  //! `cancelled()` mówi wprost „Changes discarded"
  //! (QfOverlayFeatureFormDrawer.qml:181). Bez tego znacznika komunikat
  //! kłamie: zmiany SĄ zapisane, a człowiek czyta, że przepadły.
  property bool wyjscieZZapisem: false

  function cancel() {
    if (form.state === 'Add' && featureCreated) {
      // indirect action, no need to check for success and display a toast, the log is enough
      model.deleteFeature();
    }

    form.state = 'ReadOnly';

    cancelled();
    featureCreated = false;
  }

  Connections {
    target: Qt.inputMethod

    function onVisibleChanged() {
      Qt.inputMethod.commit();
    }
  }

  /** The title toolbar **/
  header: ToolBar {
    id: toolbar

    topPadding: 0
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0

    height: visible ? form.topMargin + QfTheme.toolButtonSize + 10 : 0
    visible: form.state === 'Add'
    objectName: "toolbar"
    background: Rectangle {
      color: "transparent"
    }

    Rectangle {
      width: parent.width * 0.3
      height: 5
      radius: 10

      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: form.topMargin + 6

      color: QfTheme.controlBorderColor
      visible: isDraggable
    }

    RowLayout {
      anchors.fill: parent
      anchors.topMargin: form.topMargin + 10
      anchors.leftMargin: form.leftMargin
      anchors.rightMargin: form.rightMargin

      QfToolButton {
        id: closeButton

        Layout.alignment: Qt.AlignTop | Qt.AlignLeft
        width: QfTheme.toolButtonSize
        height: QfTheme.toolButtonSize
        clip: true

        // [WF-WINDOW-FRAME] ✕ orange on the LEFT = leave without saving (a new
        // object is discarded — the same meaning the bin icon had)
        iconSource: QfTheme.getThemeVectorIcon('ic_close_white_24dp')
        iconColor: "white"
        bgcolor: "#fb8c00"
        round: true

        onClicked: {
          Qt.inputMethod.hide();
          if ((form.state === 'Add' || form.state === 'Edit')) {
            form.requestCancel();
          } else {
            cancel();
          }
        }
      }

      QfToolButton {
        id: saveButton

        property bool isVisible: !form.model.isWizard && (form.state === 'Add' || form.state === 'Edit')

        Layout.alignment: Qt.AlignTop | Qt.AlignLeft
        // [WF-WINDOW-FRAME] one ✓ only, on the RIGHT (saveButtonRight)
        visible: false
        width: QfTheme.toolButtonSize
        height: QfTheme.toolButtonSize
        clip: true

        iconSource: QfTheme.getThemeVectorIcon("ic_check_white_24dp")
        iconColor: (form.state === 'Add' && model.featureModel.featureAdditionLocked) || !model.constraintsHardValid ? QfTheme.mainOverlayColor : QfTheme.mainTextColor
        bgcolor: (form.state === 'Add' && model.featureModel.featureAdditionLocked) || !model.constraintsHardValid ? QfTheme.errorColor : !model.constraintsSoftValid ? QfTheme.warningColor : model.hasConstraints ? QfTheme.goodColor : "transparent"
        borderColor: QfTheme.mainBackgroundColor
        roundborder: true
        round: true

        onClicked: {
          if (model.constraintsHardValid) {
            if (!model.constraintsSoftValid) {
              displayToast(qsTr('Soft constraints were not satisified'));
            }
            confirm();
          } else {
            displayToast(qsTr('Hard constraints not satisfied'), 'error');
          }
        }
      }

      // WorkField 28.08.2026 — podniesienie formularza nad klawiaturę.
      //
      // Ręcznie, bo automatyka zawiodła: keyboardRectangle daje zero,
      // parent.height się nie zmienia, SafeArea reaguje raz na dwa razy.
      // Sześć prób, sześć nietrafień — zamiast siódmego domysłu przycisk,
      // który człowiek naciska, gdy widzi, że pole jest zasłonięte.
      QfToolButton {
        id: przyciskPodniesienia

        // Tylko tam, gdzie formularz jest szufladą — w osadzonych
        // formularzach relacji nie ma czego podnosić.
        property var szuflada: {
          let p = form.parent;
          while (p && p.podniesiony === undefined)
            p = p.parent;
          return p;
        }

        Layout.alignment: Qt.AlignTop | Qt.AlignRight
        visible: szuflada !== null && szuflada !== undefined
        width: QfTheme.toolButtonSize
        height: QfTheme.toolButtonSize
        round: true
        roundborder: true

        // Znak zamiast ikony: w motywie nie ma strzalek, a rysowanie
        // wlasnego SVG dla jednego przycisku to praca bez wartosci.
        // Trojkat jest przy tym czytelniejszy w rekawicy niz cienka kreska.
        bgcolor: szuflada && szuflada.podniesiony ? QfTheme.mainColor : "transparent"
        borderColor: QfTheme.mainBackgroundColor

        Text {
          anchors.centerIn: parent
          text: przyciskPodniesienia.szuflada && przyciskPodniesienia.szuflada.podniesiony
                ? "\u25BC" : "\u25B2"
          color: QfTheme.mainTextColor
          font.pointSize: QfTheme.tipFont.pointSize
        }

        onClicked: {
          if (!szuflada)
            return;
          szuflada.podniesiony = !szuflada.podniesiony;
          displayToast(szuflada.podniesiony
                       ? qsTr("Formularz podniesiony nad klawiaturę")
                       : qsTr("Formularz opuszczony"));
        }
      }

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

        Layout.fillWidth: true
        Layout.preferredHeight: parent.height
        // [WF-WINDOW-FRAME] centred: pad the shorter side
        readonly property real leftSide: closeButton.width + (przyciskPodniesienia.visible ? przyciskPodniesienia.width : 0) + (formCameraButton.visible ? formCameraButton.width : 0)
        readonly property real rightSide: (saveButtonRight.visible ? saveButtonRight.width + 8 : 0) + (featureFormMenuButton.visible ? featureFormMenuButton.width : 0)
        Layout.leftMargin: Math.max(0, rightSide - leftSide)
        Layout.rightMargin: Math.max(0, leftSide - rightSide)
        objectName: "titleLabel"

        font: QfTheme.strongFont
        color: QfTheme.mainTextColor

        text: {
          const featureModel = model.featureModel;
          var currentLayer = featureModel ? featureModel.currentLayer : null;
          var layerName = 'N/A';
          if (currentLayer !== null)
            layerName = currentLayer.name;
          if (form.state === 'Add')
            qsTr('Add feature on %1').arg(layerName);
          else if (form.state === 'Edit')
            qsTr('Edit feature on %1').arg(layerName);
          else
            qsTr('View feature on %1').arg(layerName);
        }

        fontSizeMode: Text.Fit
        wrapMode: Text.Wrap
        elide: Label.ElideRight
        horizontalAlignment: Qt.AlignHCenter
        verticalAlignment: Qt.AlignVCenter

        DragHandler {
          enabled: true
          target: null
          acceptedButtons: Qt.LeftButton
          grabPermissions: PointerHandler.CanTakeOverFromAnything
          dragThreshold: 5

          property var oldPos

          onActiveChanged: {
            if (active) {
              form.toolbarDragAcquired();
              oldPos = centroid.scenePosition;
            } else {
              form.toolbarDragReleased();
            }
          }

          onCentroidChanged: {
            if (active) {
              var dx = centroid.scenePosition.x - oldPos.x;
              var dy = centroid.scenePosition.y - oldPos.y;
              if (dx !== 0 || dy !== 0) {
                form.toolbarDragged(dx, dy);
                oldPos = centroid.scenePosition;
              }
            }
          }
        }
      }

      Item {
        Layout.preferredWidth: 8
        Layout.preferredHeight: 1
        visible: saveButtonRight.visible
      }
      QfToolButton {
        id: saveButtonRight
        property bool isVisible: !form.model.isWizard && (form.state === 'Add' || form.state === 'Edit')
        Layout.alignment: Qt.AlignTop | Qt.AlignRight
        visible: isVisible
        width: Theme.toolButtonSize
        height: Theme.toolButtonSize
        clip: true
        iconSource: Theme.getThemeVectorIcon("ic_check_white_24dp")
        iconColor: "white"
        bgcolor: (form.state === 'Add' && model.featureModel.featureAdditionLocked) || !model.constraintsHardValid ? Theme.errorColor : !model.constraintsSoftValid ? Theme.warningColor : "#43a047" // [WF-WINDOW-FRAME] green ✓
        borderColor: Theme.mainBackgroundColor
        roundborder: true
        round: true
        onClicked: {
          if (model.constraintsHardValid) {
            if (!model.constraintsSoftValid) {
              displayToast(qsTr('Soft constraints were not satisified'));
            }
            confirm();
          } else {
            displayToast(qsTr('Hard constraints not satisfied'), 'error');
          }
        }
      }
      QfToolButton {
        id: featureFormMenuButton

        property bool isVisible: !setupOnly && form.model.hasRemembrance && form.state === 'Add'

        Layout.alignment: Qt.AlignTop | Qt.AlignRight

        width: QfTheme.toolButtonSize
        height: QfTheme.toolButtonSize
        clip: true
        visible: isVisible

        // WorkField 12.12.2026 — [WF-REMEMBER-HEADER] pinezka zamiast trzech
        // kropek (Piotr: „kropki są kompletnie nieintuicyjne”). Jedno dotknięcie
        // zapamiętuje wszystkie pola, drugie wyłącza zapamiętywanie.
        property bool allRemembered: false

        iconSource: QfTheme.getThemeVectorIcon("ic_pin_black_24dp")
        iconColor: allRemembered ? "white" : QfTheme.mainTextColor
        bgcolor: allRemembered ? QfTheme.mainColor : "transparent"
        round: true

        onClicked: {
          allRemembered = !allRemembered;
          if (allRemembered) {
            form.model.activateAllRememberValues();
            displayToast(qsTr("Zapamiętywanie włączone we wszystkich polach — następny obiekt dostanie ostatnie wartości"));
          } else {
            form.model.deactivateAllRememberValues();
            displayToast(qsTr("Zapamiętywanie wyłączone we wszystkich polach"));
          }
          projectInfo.saveLayerRememberedFields(form.model.featureModel.currentLayer);
          console.log("WorkField [WF-REMEMBER-HEADER]: all remembered = " + allRemembered);
        }
      }
    }
  }

  QfMenu {
    id: featureFormMenu
    objectName: "featureFormMenu"

    title: qsTr("Feature Form Menu")

    topMargin: mainWindow.sceneTopMargin
    bottomMargin: mainWindow.sceneBottomMargin

    MenuItem {
      text: qsTr('Remember All Reusable Values')

      font: QfTheme.defaultFont
      height: 48
      leftPadding: QfTheme.menuItemCheckLeftPadding

      onTriggered: form.model.activateAllRememberValues()
    }

    MenuItem {
      text: qsTr('Forget All Reusable Values')

      font: QfTheme.defaultFont
      height: 48
      leftPadding: QfTheme.menuItemCheckLeftPadding

      onTriggered: form.model.deactivateAllRememberValues()
    }
  }

  QfDialog {
    id: cancelDialog
    parent: mainWindow.contentItem
    z: 10000 // 1000s are embedded feature forms, user a higher value to insure the dialog will always show above embedded feature forms
    title: qsTr("Wyjście z formularza")

    // Escape (na telefonie: wstecz systemowy) domyślnie woła reject()
    // i zamyka dialog BEZ DECYZJI — a formularz zostaje zamknięty tak,
    // jakby decyzja zapadła. Przy dwóch przyciskach było to bezpieczne,
    // bo reject znaczyło „Cancel". Teraz nie ma czego odrzucić, więc
    // wyłączamy i obsługujemy sami: Escape = „Wstecz".
    closePolicy: Popup.NoAutoClose

    // Gdyby coś jednak zamknęło dialog inną drogą — NIE zamykaj formularza.
    // Decyzja o utracie pracy zapada wyłącznie przyciskiem.
    onRejected: cancelDialog.close()

    // WorkField 28.08.2026 — było DWA przyciski, a „OK" kasowało wszystko.
    // Przycisk, którego nazwa mówi „zgadzam się", a działanie znaczy
    // „wyrzuć moją pracę". Po godzinie wpisywania w terenie to strata
    // danych z jednego tapnięcia — i nie było żadnej drogi „zapisz i wyjdź".
    //
    // Kolejność nie jest przypadkowa: bezpieczne po lewej, niszczące po
    // prawej i z dala od kciuka. Domyślny jest ZAPIS, więc przypadkowe
    // potwierdzenie prowadzi do zachowania pracy, nie do jej utraty.
    standardButtons: Dialog.Cancel | Dialog.Save | Dialog.Discard

    // WorkField 28.08.2026 — WŁASNA stopka, nie standardButtons.
    //
    // Poprzednia wersja ustawiała kolory przez Material.background, a żeby
    // wymusić kolejność — buttonRole na ActionRole. I to był błąd: zmiana
    // roli ODBIERA przyciskom powiązanie z sygnałami accepted/discarded.
    // Wyglądały poprawnie i nie robiły nic.
    //
    // Własna stopka woła funkcje wprost. Nie ma pośrednika, więc nie ma
    // czego zepsuć — i kolejność jest ta, którą się napisze.
    //
    // Kolor niesie znaczenie: czerwony = tracisz pracę, pomarańczowy =
    // nic się nie dzieje, zielony = zachowane. Niszczące po lewej,
    // zachowujące po prawej, neutralne pośrodku — w zasięgu kciuka.
    footer: Row {
      spacing: 8
      padding: 16
      layoutDirection: Qt.LeftToRight

      Button {
        text: qsTr("Porzuć zmiany")
        implicitHeight: 40
        padding: 14
        contentItem: Text {
          text: parent.text
          color: "white"
          font: QfTheme.defaultFont
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
          color: parent.down ? "#8e1f1f" : "#c62828"
          radius: 4
        }
        onClicked: {
          cancelDialog.close();
          form.cancel();
        }
      }

      Button {
        text: qsTr("Wstecz")
        implicitHeight: 40
        padding: 14
        contentItem: Text {
          text: parent.text
          color: "white"
          font: QfTheme.defaultFont
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
          color: parent.down ? "#b35300" : "#ef6c00"
          radius: 4
        }
        onClicked: cancelDialog.close()
      }

      Button {
        text: qsTr("Zapisz i wyjdź")
        implicitHeight: 40
        padding: 14
        contentItem: Text {
          text: parent.text
          color: "white"
          font: QfTheme.defaultFont
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
          color: parent.down ? "#1b5e20" : "#2e7d32"
          radius: 4
        }
        onClicked: {
          if (form.save()) {
            cancelDialog.close();
            form.wyjscieZZapisem = true;
            form.cancel();
            form.wyjscieZZapisem = false;
            return;
          }
          // save() odmawia przy niespełnionych ograniczeniach twardych
          // (QfFeatureForm.qml:1019). Zostajemy w dialogu i MÓWIMY dlaczego.
          displayToast(qsTr("Nie mogę zapisać: brakuje wymaganych pól."), "warning");
        }
      }
    }

    Label {
      width: parent.width
      wrapMode: Text.WordWrap
      text: {
        if (setupOnly) {
          return qsTr("Przerwać zakładanie obiektu?");
        } else if (form.state === 'Add') {
          return qsTr("Nowy obiekt nie został jeszcze zapisany.");
        }
        return qsTr("Masz niezapisane zmiany.");
      }
    }

    // Save = zachowaj i wyjdź.
    onAccepted: {
      if (form.save()) {
        form.cancel();
        return;
      }
      // save() zwraca false przy niespełnionych ograniczeniach twardych
      // (QfFeatureForm.qml:1019). Wracamy do formularza i MÓWIMY dlaczego —
      // ciche zamknięcie udawałoby, że zapis się udał.
      displayToast(qsTr("Nie mogę zapisać: brakuje wymaganych pól. Uzupełnij je albo porzuć zmiany."), "warning");
    }

    // Discard = porzuć. Ta sama czynność, którą wcześniej robiło „OK" —
    // ale teraz nazwana tym, czym jest.
    onDiscarded: {
      form.cancel();
      cancelDialog.close();
    }
  }
}
