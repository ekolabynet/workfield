#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — przegląd i ujednolicanie wartości pól [WF-VALUE-UNIFY].

Piotr, 12.12 16:50 (T8): „przydałby się również jakiś interfejs do przeglądu
wartości, poprawiania literówek (ujednolicanie)”. Przykład z tego samego dnia:
w kolumnie gatunku stoi „Pinus silvestris” zamiast „Pinus sylvestris”.

Zmiana:
  * src/core/utils/narzedziaprojektu.{h,cpp} — trzy funkcje:
      unifyTextFields(warstwa)      pola tekstowe, które da się edytować;
      fieldValueGroups(warstwa, pole)
                                    wszystkie wartości pola z liczbą obiektów,
                                    podobne zapisy w jednej grupie (ta sama
                                    treść bez wielkości liter, polskich znaków
                                    i nadmiarowych spacji, albo różnica 1 litery
                                    — 2 przy zapisach od 10 znaków);
      replaceFieldValues(warstwa, pole, z, na)
                                    zamiana w jednej sesji edycji, PRZED nią
                                    migawka bazy do kopie/ (jak przy
                                    przeliczaniu układu); dziennik WF_JOURNAL
                                    zapisuje stare wartości;
  * src/gui/qml/QfValueUnify.qml (nowy) — okno „Ujednolicanie wartości”:
    wybór pola, grupy podobnych zapisów (albo wszystkie wartości), przy każdej
    wartości liczba obiektów; dotknięcie wartości ustawia ją jako poprawny
    zapis (można go też wpisać), zaznaczone wartości zamienia przycisk
    „Ujednolić (N)” po potwierdzeniu;
  * src/gui/qml/CMakeLists.txt — rejestracja nowego pliku;
  * src/gui/qml/QfLayerTreeItemProperties.qml — przycisk „Ujednolić
    wartości…” we właściwościach warstwy (sekcja Warstwa, nad „Duplikuj
    warstwę”).

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_ujednolicanie.py            # próba
  python3 2026-12-12_instaluj_ujednolicanie.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

H_OLD_1 = '''    Q_INVOKABLE QVariantMap migawkaBazy( const QString &gpkg, const QString &katalogDocelowy ) const;
'''
H_NEW_1 = '''    Q_INVOKABLE QVariantMap migawkaBazy( const QString &gpkg, const QString &katalogDocelowy ) const;

    // ------------------------------------------------ [WF-VALUE-UNIFY] 12.12.2026
    //
    // Piotr (12.12, T8): review the values of a field and fix typos. Values
    // are grouped by similarity; a replacement is one edit session with a
    // database snapshot before it.

    /**
     * Text fields of \\a layer that can be edited: list of maps {name, label}.
     */
    Q_INVOKABLE QVariantList unifyTextFields( QgsVectorLayer *layer ) const;

    /**
     * All non-empty values of \\a fieldName with their feature counts, grouped
     * by similarity. List of maps {values: [{value, count}], total, similar},
     * groups with more than one value first.
     */
    Q_INVOKABLE QVariantList fieldValueGroups( QgsVectorLayer *layer, const QString &fieldName ) const;

    /**
     * Sets \\a fieldName to \\a toValue in every feature whose value is one of
     * \\a fromValues. Snapshot of the GeoPackage before, one edit session.
     * Returns a map: ok, opis, zmienione, kopia.
     */
    Q_INVOKABLE QVariantMap replaceFieldValues( QgsVectorLayer *layer, const QString &fieldName, const QStringList &fromValues, const QString &toValue );
'''

C_OLD_1 = '''#include <qgsvariantutils.h>       // [WF-IDENTITY]
'''
C_NEW_1 = '''#include <qgsvariantutils.h>       // [WF-IDENTITY]
#include <qgsstringutils.h>        // [WF-VALUE-UNIFY]
'''
C_OLD_2 = '''// ========================================================================
// WorkFieldGIS 24.11.2026 — [WF-CRS-DETECT] układ warstwy z wartości współrzędnych
'''
C_NEW_2 = '''// ========================================================================
// WorkFieldGIS 12.12.2026 — [WF-VALUE-UNIFY] przegląd i ujednolicanie wartości pola
// ========================================================================
// Piotr (12.12, T8): „interfejs do przeglądu wartości, poprawiania literówek
// (ujednolicanie)”. Grupy podobnych zapisów: ten sam klucz (bez wielkości liter,
// znaków diakrytycznych i nadmiarowych spacji) albo odległość Levenshteina 1
// (2 przy kluczach od 10 znaków) dla kluczy od 5 znaków. Zamiana jak przy
// przeliczaniu układu: migawka bazy, potem jedna sesja edycji.
namespace
{
  QString unifyKey( const QString &value )
  {
    const QString decomposed = value.normalized( QString::NormalizationForm_D );
    QString out;
    out.reserve( decomposed.size() );
    for ( const QChar c : decomposed )
    {
      if ( c.category() == QChar::Mark_NonSpacing )
        continue;
      out.append( c );
    }
    out = out.toLower();
    out.replace( QChar( 0x0142 ), QLatin1Char( 'l' ) ); // ł nie rozkłada się w NFD
    return out.simplified();
  }

  bool unifyEditableTextField( QgsVectorLayer *layer, int fieldIndex )
  {
    const QgsFields fields = layer->fields();
    if ( fieldIndex < 0 || fieldIndex >= fields.count() )
      return false;
    if ( fields.at( fieldIndex ).type() != QMetaType::Type::QString )
      return false;
    if ( fields.fieldOrigin( fieldIndex ) == Qgis::FieldOrigin::Expression || fields.fieldOrigin( fieldIndex ) == Qgis::FieldOrigin::Join )
      return false;
    return !layer->editFormConfig().readOnly( fieldIndex );
  }
} // namespace

QVariantList NarzedziaProjektu::unifyTextFields( QgsVectorLayer *layer ) const
{
  QVariantList result;
  if ( !layer )
    return result;
  const QgsFields fields = layer->fields();
  for ( int i = 0; i < fields.count(); ++i )
  {
    if ( !unifyEditableTextField( layer, i ) )
      continue;
    QVariantMap entry;
    entry.insert( QStringLiteral( "name" ), fields.at( i ).name() );
    const QString alias = layer->attributeDisplayName( i );
    entry.insert( QStringLiteral( "label" ), alias == fields.at( i ).name() ? alias : QStringLiteral( "%1 (%2)" ).arg( alias, fields.at( i ).name() ) );
    result << entry;
  }
  return result;
}

QVariantList NarzedziaProjektu::fieldValueGroups( QgsVectorLayer *layer, const QString &fieldName ) const
{
  QVariantList result;
  if ( !layer )
    return result;
  const int fieldIndex = layer->fields().lookupField( fieldName );
  if ( fieldIndex < 0 )
    return result;

  QMap<QString, int> counts;
  QgsFeatureRequest request;
  request.setFlags( Qgis::FeatureRequestFlag::NoGeometry );
  request.setSubsetOfAttributes( QgsAttributeList() << fieldIndex );
  QgsFeatureIterator iterator = layer->getFeatures( request );
  QgsFeature feature;
  while ( iterator.nextFeature( feature ) )
  {
    const QVariant value = feature.attribute( fieldIndex );
    if ( QgsVariantUtils::isNull( value ) )
      continue;
    const QString text = value.toString();
    if ( text.trimmed().isEmpty() )
      continue;
    counts[text]++;
  }

  const QStringList values = counts.keys();
  const int n = values.size();
  QStringList keys;
  keys.reserve( n );
  for ( const QString &value : values )
    keys << unifyKey( value );

  QVector<int> parent( n );
  for ( int i = 0; i < n; ++i )
    parent[i] = i;
  auto findRoot = [&parent]( int i ) {
    while ( parent[i] != i )
    {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  };
  auto unite = [&parent, &findRoot]( int a, int b ) {
    const int ra = findRoot( a );
    const int rb = findRoot( b );
    if ( ra != rb )
      parent[rb] = ra;
  };

  QHash<QString, int> firstByKey;
  for ( int i = 0; i < n; ++i )
  {
    const auto found = firstByKey.constFind( keys.at( i ) );
    if ( found != firstByKey.constEnd() )
      unite( found.value(), i );
    else
      firstByKey.insert( keys.at( i ), i );
  }

  // Literówki: porównanie każdy z każdym — przy kilku tysiącach różnych
  // wartości to już za długo na telefonie, wtedy tylko ten sam klucz.
  if ( n <= 2000 )
  {
    for ( int i = 0; i < n; ++i )
    {
      const QString &a = keys.at( i );
      for ( int j = i + 1; j < n; ++j )
      {
        if ( findRoot( i ) == findRoot( j ) )
          continue;
        const QString &b = keys.at( j );
        const int longer = std::max( a.size(), b.size() );
        if ( longer < 5 || std::abs( a.size() - b.size() ) > 2 )
          continue;
        const int allowed = longer >= 10 ? 2 : 1;
        if ( QgsStringUtils::levenshteinDistance( a, b, true ) <= allowed )
          unite( i, j );
      }
    }
  }

  QMap<int, QList<int>> members;
  for ( int i = 0; i < n; ++i )
    members[findRoot( i )] << i;

  QList<QVariantMap> groups;
  for ( auto it = members.constBegin(); it != members.constEnd(); ++it )
  {
    QList<int> indices = it.value();
    std::sort( indices.begin(), indices.end(), [&counts, &values]( int a, int b ) {
      const int ca = counts.value( values.at( a ) );
      const int cb = counts.value( values.at( b ) );
      if ( ca != cb )
        return ca > cb;
      return QString::localeAwareCompare( values.at( a ), values.at( b ) ) < 0;
    } );
    QVariantList entries;
    int total = 0;
    for ( int index : std::as_const( indices ) )
    {
      QVariantMap entry;
      entry.insert( QStringLiteral( "value" ), values.at( index ) );
      entry.insert( QStringLiteral( "count" ), counts.value( values.at( index ) ) );
      total += counts.value( values.at( index ) );
      entries << entry;
    }
    QVariantMap group;
    group.insert( QStringLiteral( "values" ), entries );
    group.insert( QStringLiteral( "total" ), total );
    group.insert( QStringLiteral( "similar" ), entries.size() > 1 );
    groups << group;
  }
  std::sort( groups.begin(), groups.end(), []( const QVariantMap &a, const QVariantMap &b ) {
    const bool sa = a.value( QStringLiteral( "similar" ) ).toBool();
    const bool sb = b.value( QStringLiteral( "similar" ) ).toBool();
    if ( sa != sb )
      return sa;
    return a.value( QStringLiteral( "total" ) ).toInt() > b.value( QStringLiteral( "total" ) ).toInt();
  } );
  for ( const QVariantMap &group : std::as_const( groups ) )
    result << group;

  qCWarning( wfgCrs, "WorkField [WF-VALUE-UNIFY]: %s.%s — %d values, %lld groups", qPrintable( layer->name() ), qPrintable( fieldName ), n, static_cast<long long>( groups.size() ) );
  return result;
}

QVariantMap NarzedziaProjektu::replaceFieldValues( QgsVectorLayer *layer, const QString &fieldName, const QStringList &fromValues, const QString &toValue )
{
  QVariantMap result;
  result.insert( QStringLiteral( "ok" ), false );
  const auto fail = [&result]( const QString &text ) {
    result.insert( QStringLiteral( "opis" ), text );
    qCWarning( wfgCrs, "WorkField [WF-VALUE-UNIFY]: %s", qPrintable( text ) );
    return result;
  };

  if ( !layer )
    return fail( tr( "Nie ma warstwy." ) );
  const int fieldIndex = layer->fields().lookupField( fieldName );
  if ( !unifyEditableTextField( layer, fieldIndex ) )
    return fail( tr( "Pola „%1” nie da się zmieniać." ).arg( fieldName ) );
  const QString target = toValue.trimmed();
  if ( target.isEmpty() )
    return fail( tr( "Wpisz poprawny zapis. Nic nie zmieniłem." ) );
  if ( layer->isEditable() && layer->isModified() )
    return fail( tr( "Warstwa „%1” ma niezapisane zmiany. Zapisz je albo odrzuć i spróbuj jeszcze raz." ).arg( layer->name() ) );
  const QString gpkg = JournalUtils::gpkgPath( layer );
  if ( gpkg.isEmpty() )
    return fail( tr( "Warstwa „%1” nie leży w GeoPackage — tu nie zamieniam (nie byłoby kopii przed zmianą)." ).arg( layer->name() ) );

  QSet<QString> from( fromValues.constBegin(), fromValues.constEnd() );
  from.remove( target );
  if ( from.isEmpty() )
    return fail( tr( "Nie zaznaczono żadnej wartości do zamiany. Nic nie zmieniłem." ) );

  QgsFeatureIds fids;
  QgsFeatureRequest request;
  request.setFlags( Qgis::FeatureRequestFlag::NoGeometry );
  request.setSubsetOfAttributes( QgsAttributeList() << fieldIndex );
  QgsFeatureIterator iterator = layer->getFeatures( request );
  QgsFeature feature;
  while ( iterator.nextFeature( feature ) )
  {
    const QVariant value = feature.attribute( fieldIndex );
    if ( !QgsVariantUtils::isNull( value ) && from.contains( value.toString() ) )
      fids.insert( feature.id() );
  }
  if ( fids.isEmpty() )
    return fail( tr( "Żaden obiekt nie ma już tych wartości. Nic nie zmieniłem." ) );

  // Migawka bazy PRZED zmianą: dziennik WAL do pliku, kopia, quick_check na kopii.
  const QVariantMap snapshot = migawkaBazy( gpkg, QFileInfo( gpkg ).absolutePath() + QStringLiteral( "/kopie" ) );
  if ( !snapshot.value( QStringLiteral( "ok" ) ).toBool() )
    return fail( tr( "Nie udało się zrobić kopii bazy przed zmianą (%1). Nic nie zmieniłem." )
                   .arg( snapshot.value( QStringLiteral( "blad" ) ).toString() ) );

  const bool wasEditable = layer->isEditable();
  if ( !wasEditable && !layer->startEditing() )
    return fail( tr( "Warstwy „%1” nie da się edytować. Nic nie zmieniłem." ).arg( layer->name() ) );
  {
    JournalUtils::OperationScope journalScope( layer, QStringLiteral( "unify_values" ), fieldName );
    for ( const QgsFeatureId fid : std::as_const( fids ) )
    {
      if ( !layer->changeAttributeValue( fid, fieldIndex, target ) )
      {
        layer->rollBack( !wasEditable );
        return fail( tr( "Nie udało się zmienić obiektu fid %1. Nic nie zapisałem." ).arg( fid ) );
      }
    }
    if ( !layer->commitChanges( !wasEditable ) )
    {
      const QString errors = layer->commitErrors().join( QStringLiteral( "; " ) );
      layer->rollBack( !wasEditable );
      return fail( tr( "Zapis się nie udał: %1. Kopia bazy sprzed próby: %2" )
                     .arg( errors, snapshot.value( QStringLiteral( "sciezka" ) ).toString() ) );
    }
  }
  layer->triggerRepaint();

  const QString text = tr( "Ujednolicono %1 obiektów: „%2” = „%3”. Kopia bazy sprzed zmiany: kopie/%4." )
                         .arg( fids.size() )
                         .arg( layer->attributeDisplayName( fieldIndex ), target, snapshot.value( QStringLiteral( "nazwa" ) ).toString() );
  result.insert( QStringLiteral( "ok" ), true );
  result.insert( QStringLiteral( "opis" ), text );
  result.insert( QStringLiteral( "zmienione" ), fids.size() );
  result.insert( QStringLiteral( "kopia" ), snapshot.value( QStringLiteral( "sciezka" ) ) );
  qCWarning( wfgCrs, "WorkField [WF-VALUE-UNIFY]: %s", qPrintable( text ) );
  return result;
}

// ========================================================================
// WorkFieldGIS 24.11.2026 — [WF-CRS-DETECT] układ warstwy z wartości współrzędnych
'''

M_OLD_1 = '''    QfLayerTreeItemProperties.qml
'''
M_NEW_1 = '''    QfLayerTreeItemProperties.qml
    QfValueUnify.qml
'''

P_OLD_1 = '''          // WorkField 6.10.2026 [WF-DUPLIKAT-PANEL] — „Duplikuj warstwę”.
'''
P_NEW_1 = '''          // WorkField 12.12.2026 [WF-VALUE-UNIFY] — przegląd wartości pól
          // i poprawianie literówek (Piotr, T8).
          QfButton {
            Layout.fillWidth: true
            visible: jestWektor
            text: qsTr("Ujednolić wartości…")
            onClicked: {
              const vl = layerTree.data(index, QfFlatLayerTreeModel.VectorLayerPointer);
              close();
              dashBoard.visible = false;
              valueUnify.openFor(vl);
            }
          }

          // WorkField 6.10.2026 [WF-DUPLIKAT-PANEL] — „Duplikuj warstwę”.
'''
P_OLD_2 = '''
  function isShowVisibleFeaturesListDropdownVisible() {
'''
P_NEW_2 = '''
  // [WF-VALUE-UNIFY] okno ujednolicania — własny Popup na mainWindow, zostaje
  // otwarte po zamknięciu właściwości warstwy
  QfValueUnify {
    id: valueUnify
  }

  function isShowVisibleFeaturesListDropdownVisible() {
'''

U_NEW = r'''import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.qfield.core
import org.qfield.gui
import Theme

/**
 * WorkFieldGIS 12.12.2026 [WF-VALUE-UNIFY] — przegląd wartości pola
 * i ujednolicanie zapisów (Piotr, Frontowa, T8).
 *
 * Wybór pola tekstowego, potem grupy podobnych zapisów (albo wszystkie
 * wartości) z liczbą obiektów. Dotknięcie wartości ustawia ją jako poprawny
 * zapis; można go też wpisać. Zaznaczone wartości zamienia przycisk
 * „Ujednolić (N)” po potwierdzeniu — w C++ najpierw migawka bazy, potem jedna
 * sesja edycji (NarzedziaProjektu.replaceFieldValues).
 *
 * \ingroup qml
 */
QfWindowFrame {
  id: unify

  title: qsTr("Ujednolicanie wartości")
  exitMode: "close"
  scrollable: false
  forceFullScreen: true
  bodySpacing: 8

  property var layer: null
  property var fields: []
  property string fieldName: ""
  property var groups: []
  property bool onlySimilar: true
  property bool working: false

  property var pendingFrom: []
  property string pendingTo: ""
  property int pendingCount: 0

  readonly property int similarCount: {
    let n = 0;
    for (let i = 0; i < groups.length; i++)
      if (groups[i].similar)
        n++;
    return n;
  }

  readonly property var shownGroups: {
    if (!onlySimilar)
      return groups;
    const out = [];
    for (let i = 0; i < groups.length; i++)
      if (groups[i].similar)
        out.push(groups[i]);
    return out;
  }

  function foldText(text) {
    const from = "ąćęłńóśźż";
    const to = "acelnoszz";
    const lower = String(text).toLowerCase().replace(/\s+/g, " ").trim();
    let out = "";
    for (let i = 0; i < lower.length; i++) {
      const pos = from.indexOf(lower[i]);
      out += pos >= 0 ? to[pos] : lower[i];
    }
    return out;
  }

  function openFor(vl) {
    layer = vl;
    fields = vl ? NarzedziaProjektu.unifyTextFields(vl) : [];
    fieldName = fields.length > 0 ? fields[0].name : "";
    fieldBox.currentIndex = fields.length > 0 ? 0 : -1;
    reload();
    open();
  }

  function reload() {
    groups = layer && fieldName !== "" ? NarzedziaProjektu.fieldValueGroups(layer, fieldName) : [];
    console.log("WorkField [WF-VALUE-UNIFY]: " + fieldName + " — " + groups.length + " groups, similar " + similarCount);
  }

  function askReplace(fromValues, toValue, count) {
    pendingFrom = fromValues;
    pendingTo = toValue.trim();
    pendingCount = count;
    confirmDialog.open();
  }

  function doReplace() {
    working = true;
    const result = NarzedziaProjektu.replaceFieldValues(layer, fieldName, pendingFrom, pendingTo);
    working = false;
    displayToast(result.opis, result.ok ? "info" : "error");
    reload();
  }

  Text {
    Layout.fillWidth: true
    text: unify.layer ? qsTr("Warstwa: %1").arg(unify.layer.name) : ""
    font: QfTheme.tipFont
    color: QfTheme.secondaryTextColor
    elide: Text.ElideRight
  }

  ComboBox {
    id: fieldBox
    Layout.fillWidth: true
    model: unify.fields
    textRole: "label"
    font: QfTheme.defaultFont
    onActivated: {
      unify.fieldName = unify.fields[currentIndex].name;
      unify.reload();
    }
  }

  CheckBox {
    Layout.fillWidth: true
    text: qsTr("Tylko podobne zapisy (%1)").arg(unify.similarCount)
    checked: unify.onlySimilar
    font: QfTheme.defaultFont
    onToggled: unify.onlySimilar = checked
  }

  Text {
    Layout.fillWidth: true
    visible: unify.shownGroups.length === 0
    wrapMode: Text.WordWrap
    font: QfTheme.defaultFont
    color: QfTheme.mainTextColor
    text: unify.fields.length === 0 ? qsTr("Ta warstwa nie ma pól tekstowych, które da się zmieniać.")
          : unify.groups.length === 0 ? qsTr("To pole nie ma jeszcze żadnych wartości.")
          : qsTr("Nie znalazłem podobnych zapisów. Odznacz „Tylko podobne zapisy”, aby zobaczyć wszystkie wartości.")
  }

  ListView {
    id: groupList
    Layout.fillWidth: true
    Layout.fillHeight: true
    clip: true
    spacing: 10
    model: unify.shownGroups
    ScrollBar.vertical: QfScrollBar {}

    delegate: Rectangle {
      id: card

      property var values: modelData.values
      property var checks: []

      function selectedFrom() {
        const out = [];
        const target = targetField.text.trim();
        for (let i = 0; i < values.length; i++)
          if (checks[i] && values[i].value !== target)
            out.push(values[i].value);
        return out;
      }

      readonly property int affected: {
        const target = targetField.text.trim();
        let n = 0;
        for (let i = 0; i < values.length; i++)
          if (checks[i] && values[i].value !== target)
            n += values[i].count;
        return n;
      }

      width: groupList.width - 12
      height: cardColumn.implicitHeight + 16
      radius: 6
      color: QfTheme.controlBackgroundColor
      border.color: QfTheme.controlBorderColor
      border.width: 1

      // Zaznaczone z góry tylko te, które różnią się wielkością liter,
      // polskimi znakami albo spacjami — literówki (różnica liter) człowiek
      // zaznacza sam, bo „podobne” bywa też innym gatunkiem.
      Component.onCompleted: {
        const c = [];
        const first = values.length > 0 ? unify.foldText(values[0].value) : "";
        for (let i = 0; i < values.length; i++)
          c.push(i > 0 && unify.foldText(values[i].value) === first);
        checks = c;
        targetField.text = values.length > 0 ? values[0].value : "";
      }

      ColumnLayout {
        id: cardColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 2

        Repeater {
          model: card.values

          RowLayout {
            Layout.fillWidth: true
            spacing: 4

            CheckBox {
              checked: card.checks[index] === true
              onToggled: {
                const c = card.checks.slice();
                c[index] = checked;
                card.checks = c;
              }
            }

            Text {
              Layout.fillWidth: true
              text: modelData.value
              font: QfTheme.defaultFont
              color: modelData.value === targetField.text.trim() ? QfTheme.mainColor : QfTheme.mainTextColor
              elide: Text.ElideRight

              MouseArea {
                anchors.fill: parent
                onClicked: targetField.text = modelData.value
              }
            }

            Text {
              text: "×" + modelData.count
              font: QfTheme.tipFont
              color: QfTheme.secondaryTextColor
            }
          }
        }

        Text {
          Layout.fillWidth: true
          Layout.topMargin: 4
          wrapMode: Text.WordWrap
          text: qsTr("Poprawny zapis (dotknij wartości albo wpisz):")
          font: QfTheme.tipFont
          color: QfTheme.secondaryTextColor
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: 6

          TextField {
            id: targetField
            Layout.fillWidth: true
            font: QfTheme.defaultFont
          }

          QfButton {
            text: qsTr("Ujednolić (%1)").arg(card.affected)
            enabled: card.affected > 0 && !unify.working
            onClicked: unify.askReplace(card.selectedFrom(), targetField.text, card.affected)
          }
        }
      }
    }
  }

  QfDialog {
    id: confirmDialog
    parent: mainWindow.contentItem
    title: qsTr("Ujednolić wartości?")

    Label {
      width: parent ? parent.width : 300
      wrapMode: Text.WordWrap
      font: QfTheme.defaultFont
      text: qsTr("%1 obiektów dostanie w polu „%2” wartość „%3”.\n\nZamieniane: %4\n\nPrzed zmianą zrobię kopię bazy (katalog kopie/).")
            .arg(unify.pendingCount).arg(unify.fieldName).arg(unify.pendingTo).arg(unify.pendingFrom.join(", "))
    }

    onAccepted: unify.doReplace()
  }
}
'''

FILES = [
    ("src/core/utils/narzedziaprojektu.h", "a3ce537c9361790d6c48ded658c8da41", "H", [(H_OLD_1, H_NEW_1)]),
    ("src/core/utils/narzedziaprojektu.cpp", "9cadd6c3c733379f7b92c0b2a739bdc5", "C", [(C_OLD_1, C_NEW_1), (C_OLD_2, C_NEW_2)]),
    ("src/gui/qml/CMakeLists.txt", "2c15d762c591a9b60f3a467b18cea490", "M", [(M_OLD_1, M_NEW_1)]),
    ("src/gui/qml/QfLayerTreeItemProperties.qml", "4e71e0df0f70699e480437775880b6d1", "P", [(P_OLD_1, P_NEW_1), (P_OLD_2, P_NEW_2)]),
    ("src/gui/qml/QfValueUnify.qml", None, "U", U_NEW),
]
MD5_PO = {"H": "f035e58182a6c9b40a989aa7ac4beb00", "C": "dcfb38b36d85f4fc6c780c7e66c81460", "M": "193698ac05aab8b5d978f22efe1713cf", "P": "864728c335c6466db6c45ae93f49aea3", "U": "e75db8a097cdd55799df477ae9c57ee1"}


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
