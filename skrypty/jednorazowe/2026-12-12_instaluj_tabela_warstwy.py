#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — nowa, zwarta tabela atrybutów warstwy [WF-LAYER-TABLE].

Piotr po terenie (Frontowa, 12.12, T7): nowe okno tabeli atrybutów,
dostępne przy edycji warstwy; węższe kolumny, mniejsza i regulowana
czcionka; kolumna 1 — miniatura mapy obiektu, kolumna 2 — mikrominiatury
zdjęć, dalej atrybuty; ostatnia — przycisk działań (powiększ do, edytuj,
usuń, atlas, formularz edycji, edycja geometrii). 18:31: zamiast obecnej
tabeli; miniatura = wycinek mapy z podkładem. 18:48: „dostosuj do realiów”,
„nie chcę, żeby to chodziło skrajnie wolno”, „dodaj pasek filtru na górze”.

Jak, żeby nie było wolno:
  * tekst wszystkich wierszy jednym odczytem w C++ (bez geometrii), wartości
    sformatowane jak w formularzu (słowniki, daty), pola ukryte pominięte;
  * filtr na górze szuka we wszystkich kolumnach w pamięci, bez bazy;
  * miniatury mapy i zdjęć tylko dla wierszy na ekranie, po jednej naraz,
    najpierw te ostatnio pokazane, zapamiętane do zamknięcia okna;
  * miniatury mapy można wyłączyć (przełącznik „Mapki”), wtedy tabela jest
    natychmiastowa.

Zmiana:
  * src/core/utils/narzedziaprojektu.{h,cpp} — layerTableData(warstwa);
  * src/app/qml/QfLayerTable.qml (nowy) — okno tabeli: filtr, A−/A+,
    „Mapki”, „Pliki…” (dawna przeglądarka tabel GPKG/CSV), wiersze z
    miniaturą mapy, do 3 zdjęć, atrybutami i przyciskiem ⋮ przypiętym
    z prawej (stuknięcie wiersza też otwiera menu): Pokaż na mapie, Edytuj
    atrybuty, Edytuj geometrię, W atlasie, Usuń…;
  * src/app/qml/CMakeLists.txt — rejestracja nowego pliku;
  * src/app/qml/QfPhotoGallery.qml — openTableFor() otwiera nową tabelę
    (panel Warstwy → „Tabela atrybutów” i właściwości warstwy → „Tabela”);
    dawna przeglądarka zostaje jako openTableBrowser().

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_tabela_warstwy.py            # próba
  python3 2026-12-12_instaluj_tabela_warstwy.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

H_OLD_1 = '''    Q_INVOKABLE QVariantMap replaceFieldValues( QgsVectorLayer *layer, const QString &fieldName, const QStringList &fromValues, const QString &toValue );
'''
H_NEW_1 = '''    Q_INVOKABLE QVariantMap replaceFieldValues( QgsVectorLayer *layer, const QString &fieldName, const QStringList &fromValues, const QString &toValue );

    /**
     * [WF-LAYER-TABLE] 12.12.2026 — the text of the compact attribute table in
     * one read, without geometry: { columns: [{name, label}], rows: [{fid,
     * values: [text, …]}], total, truncated }. Values formatted as in the form
     * (value maps, dates); hidden fields left out; at most \\a limit rows.
     */
    Q_INVOKABLE QVariantMap layerTableData( QgsVectorLayer *layer, int limit = 20000 ) const;
'''

C_OLD_1 = '''#include <qgseditorwidgetsetup.h>
'''
C_NEW_1 = '''#include <qgseditorwidgetsetup.h>
#include <qgsapplication.h>           // [WF-LAYER-TABLE]
#include <qgsfieldformatter.h>        // [WF-LAYER-TABLE]
#include <qgsfieldformatterregistry.h> // [WF-LAYER-TABLE]
'''
C_OLD_2 = '''  qCWarning( wfgCrs, "WorkField [WF-VALUE-UNIFY]: %s", qPrintable( text ) );
  return result;
}
'''
C_NEW_2 = '''  qCWarning( wfgCrs, "WorkField [WF-VALUE-UNIFY]: %s", qPrintable( text ) );
  return result;
}

// [WF-LAYER-TABLE] 12.12.2026 — the text of the compact attribute table (Frontowa,
// T7). One pass over the layer without geometry; the photos and map thumbnails
// are loaded by the window only for the rows on screen.
QVariantMap NarzedziaProjektu::layerTableData( QgsVectorLayer *layer, int limit ) const
{
  QVariantMap result;
  QVariantList columns;
  QVariantList rows;
  if ( !layer )
  {
    result.insert( QStringLiteral( "columns" ), columns );
    result.insert( QStringLiteral( "rows" ), rows );
    return result;
  }

  struct Column
  {
      int index = -1;
      QgsFieldFormatter *formatter = nullptr;
      QVariantMap config;
      QVariant cache;
  };
  QVector<Column> used;
  QgsAttributeList attributes;
  QgsFieldFormatterRegistry *registry = QgsApplication::fieldFormatterRegistry();
  const QgsFields fields = layer->fields();
  for ( int i = 0; i < fields.count(); ++i )
  {
    const QgsEditorWidgetSetup setup = layer->editorWidgetSetup( i );
    if ( setup.type() == QLatin1String( "Hidden" ) )
      continue;
    Column column;
    column.index = i;
    column.formatter = registry ? registry->fieldFormatter( setup.type() ) : nullptr;
    column.config = setup.config();
    if ( column.formatter )
      column.cache = column.formatter->createCache( layer, i, column.config );
    used << column;
    attributes << i;
    QVariantMap entry;
    entry.insert( QStringLiteral( "name" ), fields.at( i ).name() );
    entry.insert( QStringLiteral( "label" ), layer->attributeDisplayName( i ) );
    columns << entry;
  }

  QgsFeatureRequest request;
  request.setFlags( Qgis::FeatureRequestFlag::NoGeometry );
  request.setSubsetOfAttributes( attributes );
  if ( limit > 0 )
    request.setLimit( limit + 1 );
  QgsFeatureIterator iterator = layer->getFeatures( request );
  QgsFeature feature;
  bool truncated = false;
  while ( iterator.nextFeature( feature ) )
  {
    if ( limit > 0 && rows.size() >= limit )
    {
      truncated = true;
      break;
    }
    QVariantList values;
    values.reserve( used.size() );
    for ( const Column &column : std::as_const( used ) )
    {
      const QVariant value = feature.attribute( column.index );
      if ( QgsVariantUtils::isNull( value ) )
        values << QString();
      else if ( column.formatter )
        values << column.formatter->representValue( layer, column.index, column.config, column.cache, value );
      else
        values << value.toString();
    }
    QVariantMap row;
    row.insert( QStringLiteral( "fid" ), feature.id() );
    row.insert( QStringLiteral( "values" ), values );
    rows << row;
  }

  result.insert( QStringLiteral( "columns" ), columns );
  result.insert( QStringLiteral( "rows" ), rows );
  result.insert( QStringLiteral( "total" ), layer->featureCount() );
  result.insert( QStringLiteral( "truncated" ), truncated );
  qCWarning( wfgCrs, "WorkField [WF-LAYER-TABLE]: %s — %lld rows, %lld columns", qPrintable( layer->name() ), static_cast<long long>( rows.size() ), static_cast<long long>( columns.size() ) );
  return result;
}
'''

M_OLD_1 = '''    QfPhotoGallery.qml
'''
M_NEW_1 = '''    QfPhotoGallery.qml
    QfLayerTable.qml
'''

G_OLD_1 = '''  //! [WF-ATTRIBUTE-TABLE] the attribute table of \\a layer (from the layer's properties)
  function openTableFor(layer) {
    startowyKatalog = "";
'''
G_NEW_1 = '''  //! [WF-LAYER-TABLE] 12.12.2026 — the compact attribute table of a map layer
  //! (Piotr, Frontowa T7: „zamiast obecnej”); the file browser of tables below
  function openTableFor(layer) {
    if (layer) {
      layerTable.openFor(layer);
      return;
    }
    openTableBrowser(layer);
  }

  //! [WF-ATTRIBUTE-TABLE] the table browser (GPKG/CSV files) on \\a layer's table
  function openTableBrowser(layer) {
    startowyKatalog = "";
'''
G_OLD_2 = '''  onLayerFilterChanged: rebuildPhotos()
'''
G_NEW_2 = '''  onLayerFilterChanged: rebuildPhotos()

  // [WF-LAYER-TABLE] the compact attribute table (its own Popup on mainWindow)
  QfLayerTable {
    id: layerTable
  }
'''

T_NEW = r'''/***************************************************************************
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
  property var maxLengths: []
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
    for (let i = 0; i < maxLengths.length; i++)
      out.push(Math.round(Math.max(44, Math.min(240, maxLengths[i] * charWidth + 12))));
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
    for (let c = 0; c < cols.length; c++)
      lengths.push(Math.min(28, String(cols[c].label).length));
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
    Layout.preferredHeight: 30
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
          height: 30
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
          height: 30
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
            elide: Text.ElideRight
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
'''

FILES = [
    ("src/core/utils/narzedziaprojektu.h", "f035e58182a6c9b40a989aa7ac4beb00", "H", [(H_OLD_1, H_NEW_1)]),
    ("src/core/utils/narzedziaprojektu.cpp", "dcfb38b36d85f4fc6c780c7e66c81460", "C", [(C_OLD_1, C_NEW_1), (C_OLD_2, C_NEW_2)]),
    ("src/app/qml/CMakeLists.txt", "bdde490114f120afd4f38805cb0e041f", "M", [(M_OLD_1, M_NEW_1)]),
    ("src/app/qml/QfPhotoGallery.qml", "986ed253f72ae82206027d88a891a592", "G", [(G_OLD_1, G_NEW_1), (G_OLD_2, G_NEW_2)]),
    ("src/app/qml/QfLayerTable.qml", None, "T", T_NEW),
]
MD5_PO = {"H": "d95357fa79d4d8fa33d3157d28481048", "C": "32f2f213d1b5cbccb4bc37f71b64a424", "M": "00837130324db1e818cf8a4a3846dc6e", "G": "b981e529172314b741c70082dd0ee873", "T": "ca9117e5cff6d6fd929cb63c817ddd95"}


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
