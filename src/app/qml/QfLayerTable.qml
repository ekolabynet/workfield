/***************************************************************************
  QfLayerTable.qml - zwarta tabela atrybutów warstwy

 ---------------------
 WorkField 12.12.2026 [WF-LAYER-TABLE] — Piotr po terenie (Frontowa, T7):
 węższe kolumny, mniejsza i regulowana czcionka, kolumna 1 — miniatura mapy
 obiektu, kolumna 2 — mikrominiatury zdjęć, dalej atrybuty, na końcu przycisk
 działań. „Nie chcę, żeby to chodziło skrajnie wolno” i „pasek filtru na
 górze” (18:48).

 Szybkość: tekst wszystkich wierszy jednym odczytem w C++
 (NarzedziaProjektu.layerTableData, bez geometrii); filtr w pamięci;
 miniatury mapy (ObjectAtlas.renderMap) i zdjęcia (ObjectAtlas.describe) tylko
 dla wierszy na ekranie, po jednej naraz, najpierw ostatnio pokazane;
 miniatury mapy da się wyłączyć („Mapki”).
 ***************************************************************************/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore
import org.qfield
import org.qfield.core
import org.qfield.gui
import Theme

QfWindowFrame {
  id: table

  title: layer ? qsTr("Tabela atrybutów") + "  ·  " + layer.name : qsTr("Tabela atrybutów")
  exitMode: "close"
  scrollable: false
  forceFullScreen: true
  bodySpacing: 6

  property var layer: null
  property var columns: []
  property var rows: []
  property var searchKeys: []
  property var shownRows: []
  //! longest value per column (first 300 rows, capped) and the header lengths
  property var maxLengths: []
  property var labelLengths: []
  //! columns widened by a tap on the header (index -> true), Piotr 19:09
  property var expandedColumns: ({})
  readonly property int headerHeight: Math.round(metrics.height * 3) + 8
  property bool truncated: false
  //! fid -> { thumb: url or "", photos: [path, …], photoCount }
  property var extras: ({})
  property var queue: []
  property string busySlot: ""
  property int menuFid: -1

  Settings {
    id: tableSettings
    category: "WorkField/layerTable"
    property int fontSize: 11
    property bool mapThumbnails: true
  }

  FontMetrics {
    id: metrics
    font.pointSize: tableSettings.fontSize
  }

  readonly property real charWidth: metrics.averageCharacterWidth
  readonly property int rowHeight: Math.max(44, Math.round(metrics.height * 2.7))
  readonly property int thumbWidth: tableSettings.mapThumbnails ? Math.round(rowHeight * 1.35) : 0
  readonly property int microSize: Math.round(rowHeight * 0.48)
  readonly property int photosWidth: 3 * (microSize + 2) + Math.round(charWidth * 3) + 6
  readonly property int actionWidth: 44
  readonly property var columnWidths: {
    const out = [];
    for (let i = 0; i < maxLengths.length; i++) {
      if (expandedColumns[i] === true) {
        const n = Math.max(maxLengths[i], labelLengths[i] || 0);
        out.push(Math.round(Math.max(44, Math.min(360, n * charWidth + 14))));
      } else {
        // narrow: as wide as the values need; the name wraps in the header
        out.push(Math.round(Math.max(34, Math.min(160, maxLengths[i] * charWidth + 10))));
      }
    }
    return out;
  }
  readonly property real totalWidth: {
    let w = thumbWidth + photosWidth + actionWidth + 8;
    for (let i = 0; i < columnWidths.length; i++)
      w += columnWidths[i];
    return w;
  }

  function foldText(text) {
    const from = "ąćęłńóśźż";
    const to = "acelnoszz";
    const lower = String(text).toLowerCase();
    let out = "";
    for (let i = 0; i < lower.length; i++) {
      const pos = from.indexOf(lower[i]);
      out += pos >= 0 ? to[pos] : lower[i];
    }
    return out;
  }

  function openFor(vl) {
    layer = vl;
    extras = {};
    queue = [];
    busySlot = "";
    filterField.text = "";
    load();
    open();
  }

  function load() {
    const data = layer ? NarzedziaProjektu.layerTableData(layer) : null;
    const cols = data && data.columns ? data.columns : [];
    const rs = data && data.rows ? data.rows : [];
    const lengths = [];
    const labels = [];
    for (let c = 0; c < cols.length; c++) {
      labels.push(Math.min(40, String(cols[c].label).length));
      // narrow by default: the values decide, the name wraps (at least 4 letters)
      lengths.push(Math.min(4, labels[c]));
    }
    const keys = [];
    for (let r = 0; r < rs.length; r++) {
      const values = rs[r].values;
      if (r < 300) {
        for (let c = 0; c < values.length && c < lengths.length; c++)
          lengths[c] = Math.max(lengths[c], Math.min(28, String(values[c]).length));
      }
      keys.push(foldText(values.join(" \u0001 ")));
    }
    columns = cols;
    rows = rs;
    searchKeys = keys;
    maxLengths = lengths;
    labelLengths = labels;
    expandedColumns = {};
    truncated = data ? data.truncated === true : false;
    applyFilter();
    console.log("WorkField [WF-LAYER-TABLE]: " + (layer ? layer.name : "-") + " — " + rs.length + " rows, " + cols.length + " columns");
  }

  function applyFilter() {
    const query = foldText(filterField.text.trim());
    if (query === "") {
      shownRows = rows;
      return;
    }
    const out = [];
    for (let i = 0; i < rows.length; i++)
      if (searchKeys[i].indexOf(query) >= 0)
        out.push(rows[i]);
    shownRows = out;
  }

  // ── lazy extras: one row at a time, the latest shown first ──────────
  function need(fid) {
    if (extras[fid] !== undefined || queue.indexOf(fid) >= 0)
      return;
    const q = queue.slice();
    q.push(fid);
    if (q.length > 60)
      q.shift();
    queue = q;
    Qt.callLater(pump);
  }

  function drop(fid) {
    const i = queue.indexOf(fid);
    if (i < 0)
      return;
    const q = queue.slice();
    q.splice(i, 1);
    queue = q;
  }

  function store(fid, part) {
    const e = Object.assign({}, extras);
    e[fid] = Object.assign({}, e[fid] || {}, part);
    extras = e;
  }

  function pump() {
    if (busySlot !== "" || queue.length === 0 || !layer || !table.opened)
      return;
    const q = queue.slice();
    const fid = q.pop();
    queue = q;
    const d = engine.describe(qgisProject, layer, fid);
    const photos = [];
    const list = d && d.photos ? d.photos : [];
    for (let i = 0; i < list.length && photos.length < 3; i++)
      if (list[i].absolutePath)
        photos.push(list[i].absolutePath);
    store(fid, {
            "photos": photos,
            "photoCount": list.length,
            "thumb": ""
          });
    if (tableSettings.mapThumbnails && d && d.objectExtent && d.objectExtent.length === 4) {
      busySlot = "lt_" + fid;
      engine.renderMap(qgisProject, layer, d.objectExtent, thumbWidth, rowHeight - 6, Screen.devicePixelRatio, busySlot);
    } else {
      Qt.callLater(pump);
    }
  }

  ObjectAtlas {
    id: engine

    onMapRendered: function (result) {
      if (result.slot !== table.busySlot)
        return;
      const fid = parseInt(result.slot.substring(3));
      table.busySlot = "";
      if (result.ok)
        table.store(fid, {
                      "thumb": result.image
                    });
      Qt.callLater(table.pump);
    }
  }

  // rows are created before open() finishes, so their thumbnails wait in the
  // queue — start it once the window is open (Piotr 19:09)
  onOpened: Qt.callLater(pump)

  onClosed: {
    queue = [];
    busySlot = "";
  }

  // ── actions ─────────────────────────────────────────────────────────
  function openFeature(fid, state) {
    const l = layer;
    close();
    featureListForm.model.setFeatures(l, '@id = ' + fid);
    featureListForm.selection.focusedItem = 0;
    featureListForm.state = state;
  }

  function act(what) {
    const fid = menuFid;
    console.log("WorkField [WF-LAYER-TABLE]: " + what + " fid " + fid);
    if (what === "show") {
      openFeature(fid, "FeatureForm");
      featureListForm.extentController.zoomToSelected();
    } else if (what === "edit") {
      openFeature(fid, "FeatureFormEdit");
    } else if (what === "geometry") {
      openFeature(fid, "FeatureForm");
      featureListForm.editGeometry();
    } else if (what === "atlas") {
      const l = layer;
      close();
      photoGallery.openAtlas(l, fid);
    } else if (what === "delete") {
      deleteDialog.open();
    }
  }

  function deleteNow() {
    const ok = featureListForm.model.deleteFeature(layer, menuFid);
    displayToast(ok ? qsTr("Usunięto obiekt %1").arg(menuFid) : qsTr("Nie udało się usunąć obiektu %1").arg(menuFid), ok ? "info" : "error");
    if (ok)
      load();
  }

  // ── top bar: filter, font size, map thumbnails, file browser ────────
  RowLayout {
    Layout.fillWidth: true
    spacing: 6

    TextField {
      id: filterField
      Layout.fillWidth: true
      placeholderText: qsTr("Filtr — szuka we wszystkich kolumnach")
      font: Theme.defaultFont
      onTextChanged: filterTimer.restart()
    }

    Text {
      text: (table.shownRows.length === table.rows.length ? String(table.rows.length) : table.shownRows.length + " / " + table.rows.length) + (table.truncated ? "+" : "")
      font: Theme.tipFont
      color: Theme.secondaryTextColor
    }
  }

  Timer {
    id: filterTimer
    interval: 200
    onTriggered: table.applyFilter()
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: 6

    Button {
      text: "A−"
      enabled: tableSettings.fontSize > 7
      onClicked: tableSettings.fontSize = tableSettings.fontSize - 1
    }
    Button {
      text: "A+"
      enabled: tableSettings.fontSize < 18
      onClicked: tableSettings.fontSize = tableSettings.fontSize + 1
    }
    CheckBox {
      text: qsTr("Mapki")
      checked: tableSettings.mapThumbnails
      font: Theme.defaultFont
      onToggled: {
        tableSettings.mapThumbnails = checked;
        table.extras = {};
        table.queue = [];
        table.busySlot = "";
      }
    }
    Item {
      Layout.fillWidth: true
    }
    Button {
      text: qsTr("Pliki…")
      onClicked: {
        const l = table.layer;
        table.close();
        photoGallery.openTableBrowser(l);
      }
    }
  }

  Text {
    Layout.fillWidth: true
    visible: table.rows.length === 0
    text: qsTr("Warstwa nie ma jeszcze obiektów.")
    font: Theme.defaultFont
    color: Theme.mainTextColor
  }

  // ── header (moves with the horizontal scroll) ───────────────────────
  Item {
    Layout.fillWidth: true
    Layout.preferredHeight: table.headerHeight
    clip: true

    Row {
      x: 4 - hflick.contentX
      height: parent.height

      Repeater {
        model: [{
            "label": qsTr("Mapa"),
            "width": table.thumbWidth
          }, {
            "label": qsTr("Zdjęcia"),
            "width": table.photosWidth
          }]
        Rectangle {
          width: modelData.width
          height: table.headerHeight
          visible: width > 0
          color: Theme.mainColor
          Text {
            anchors.fill: parent
            anchors.leftMargin: 4
            verticalAlignment: Text.AlignVCenter
            text: modelData.label
            color: "white"
            font.pointSize: tableSettings.fontSize
            font.bold: true
            elide: Text.ElideRight
          }
        }
      }

      Repeater {
        model: table.columns
        Rectangle {
          width: table.columnWidths[index] || 60
          height: table.headerHeight
          color: Theme.mainColor
          border.color: Qt.darker(Theme.mainColor, 1.15)
          Text {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            verticalAlignment: Text.AlignVCenter
            text: modelData.label
            color: "white"
            font.pointSize: tableSettings.fontSize
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
          }
          // tap: widen the column to its full name, tap again: narrow it back
          TapHandler {
            onTapped: {
              const e = Object.assign({}, table.expandedColumns);
              if (e[index] === true)
                delete e[index];
              else
                e[index] = true;
              table.expandedColumns = e;
            }
          }
        }
      }
    }

    Rectangle {
      anchors.right: parent.right
      width: table.actionWidth
      height: parent.height
      color: Theme.mainColor
    }
  }

  // ── rows: horizontal flick outside, vertical list inside ────────────
  Flickable {
    id: hflick
    Layout.fillWidth: true
    Layout.fillHeight: true
    clip: true
    contentWidth: table.totalWidth
    contentHeight: height
    flickableDirection: Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.horizontal: ScrollBar {}

    ListView {
      id: rowList
      width: table.totalWidth
      height: hflick.height
      clip: true
      model: table.shownRows
      boundsBehavior: Flickable.StopAtBounds
      cacheBuffer: 0
      ScrollBar.vertical: ScrollBar {
        parent: hflick
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
      }

      delegate: Rectangle {
        id: rowItem

        required property var modelData
        required property int index
        readonly property var extra: table.extras[modelData.fid]

        width: table.totalWidth
        height: table.rowHeight
        color: index % 2 === 1 ? Qt.alpha(Theme.mainColor, 0.07) : "transparent"

        Component.onCompleted: table.need(modelData.fid)
        Component.onDestruction: table.drop(modelData.fid)

        Row {
          x: 4
          height: parent.height

          Item {
            width: table.thumbWidth
            height: rowItem.height
            visible: width > 0

            Rectangle {
              anchors.fill: parent
              anchors.margins: 3
              radius: 3
              color: Theme.controlBackgroundColor
              clip: true

              Image {
                anchors.fill: parent
                source: rowItem.extra && rowItem.extra.thumb ? rowItem.extra.thumb : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
              }
            }
          }

          Item {
            width: table.photosWidth
            height: rowItem.height

            Row {
              anchors.verticalCenter: parent.verticalCenter
              x: 3
              spacing: 2

              Repeater {
                model: rowItem.extra && rowItem.extra.photos ? rowItem.extra.photos : []
                Image {
                  width: table.microSize
                  height: table.microSize
                  source: "file://" + modelData
                  sourceSize: Qt.size(96, 96)
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                }
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: rowItem.extra !== undefined && rowItem.extra.photoCount > 3
                text: "+" + (rowItem.extra ? rowItem.extra.photoCount - 3 : 0)
                font.pointSize: Math.max(6, tableSettings.fontSize - 1)
                color: Theme.secondaryTextColor
              }
            }
          }

          Repeater {
            model: table.columns.length
            Text {
              width: table.columnWidths[index] || 60
              height: rowItem.height
              leftPadding: 4
              rightPadding: 4
              verticalAlignment: Text.AlignVCenter
              text: rowItem.modelData.values[index] !== undefined ? rowItem.modelData.values[index] : ""
              font.pointSize: tableSettings.fontSize
              color: Theme.mainTextColor
              wrapMode: Text.Wrap
              maximumLineCount: 2
              elide: Text.ElideRight
            }
          }
        }

        TapHandler {
          onTapped: {
            table.menuFid = rowItem.modelData.fid;
            rowMenu.popup();
          }
        }

        // ⋮ pinned to the right edge of the visible part
        Rectangle {
          x: hflick.contentX + hflick.width - width
          width: table.actionWidth
          height: rowItem.height
          color: Theme.mainBackgroundColor

          QfToolButton {
            anchors.centerIn: parent
            width: 40
            height: 40
            bgcolor: "transparent"
            iconSource: Theme.getThemeVectorIcon("ic_dot_menu_black_24dp")
            iconColor: Theme.mainTextColor
            onClicked: {
              table.menuFid = rowItem.modelData.fid;
              rowMenu.popup();
            }
          }
        }
      }
    }
  }

  QfMenu {
    id: rowMenu

    MenuItem {
      text: qsTr("Pokaż na mapie")
      font: Theme.defaultFont
      height: 48
      onTriggered: table.act("show")
    }
    MenuItem {
      text: qsTr("Edytuj atrybuty")
      font: Theme.defaultFont
      height: 48
      onTriggered: table.act("edit")
    }
    MenuItem {
      text: qsTr("Edytuj geometrię")
      font: Theme.defaultFont
      height: 48
      onTriggered: table.act("geometry")
    }
    MenuItem {
      text: qsTr("W atlasie")
      font: Theme.defaultFont
      height: 48
      onTriggered: table.act("atlas")
    }
    MenuItem {
      text: qsTr("Usuń…")
      font: Theme.defaultFont
      height: 48
      onTriggered: table.act("delete")
    }
  }

  QfDialog {
    id: deleteDialog
    parent: mainWindow.contentItem
    title: qsTr("Usunąć obiekt?")
    confirmRole: "danger"

    Label {
      width: parent ? parent.width : 300
      wrapMode: Text.WordWrap
      font: Theme.defaultFont
      text: qsTr("Obiekt %1 z warstwy „%2” zostanie usunięty razem z jego zdjęciami w tabeli załączników.").arg(table.menuFid).arg(table.layer ? table.layer.name : "")
    }

    onAccepted: table.deleteNow()
  }
}
