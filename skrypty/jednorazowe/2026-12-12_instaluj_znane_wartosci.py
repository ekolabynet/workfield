#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — podpowiedzi znanych wartości w polach tekstowych [WF-KNOWN-VALUES].

Piotr po terenie (Frontowa, 12.12, T3): „domyślnie w polach tekstowych
podpowiedź wcześniej wprowadzonych wartości jak rozwijana lista”; 16:50:
„mechanizm mógłby przeszukiwać kolumnę i wyszukiwać znane wartości”.

Zmiana:
  * src/core/utils/qflayerutils.{h,cpp} — nowa funkcja knownTextValues():
    niepuste, unikalne wartości tekstowe kolumny warstwy (z bazy i z bufora
    edycji), posortowane; limit sztuk;
  * src/gui/qml/editorwidgets/QfEditorWidgetTextEdit.qml — w każdym
    jednoliniowym polu tekstowym (nie liczbowym) przy pisaniu pojawia się pod
    polem lista do 6 pasujących wartości już obecnych w tej kolumnie.
    Najpierw te, które zaczynają się od wpisanego tekstu, potem te, które go
    zawierają. Wielkość liter i polskie znaki nie mają znaczenia („sosna”
    znajdzie „Sosna zwyczajna”, „zolw” znajdzie „żółw”). Dotknięcie wartości
    wpisuje ją w pole. Wpis ręczny działa jak dotąd. Lista wartości jest
    czytana na nowo przy każdym wejściu w pole, więc obejmuje też obiekty
    dodane przed chwilą.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_znane_wartosci.py            # próba
  python3 2026-12-12_instaluj_znane_wartosci.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

H_OLD_1 = '''    Q_INVOKABLE QSet<QVariant> uniqueValuesForVectorLayerFieldIndex( QgsVectorLayer *layer, int fieldIndex );
'''
H_NEW_1 = '''    Q_INVOKABLE QSet<QVariant> uniqueValuesForVectorLayerFieldIndex( QgsVectorLayer *layer, int fieldIndex );

    /**
     * WorkField 12.12.2026 — [WF-KNOWN-VALUES] Returns the non-empty, unique text
     * values of the field \\a fieldName in \\a layer (provider and edit buffer),
     * trimmed and sorted, at most \\a limit distinct source values are read.
     * Used for suggestions while typing in text fields.
     */
    Q_INVOKABLE static QStringList knownTextValues( QgsVectorLayer *layer, const QString &fieldName, int limit = 5000 );
'''

C_OLD_1 = '''#include <qgsstringutils.h>
'''
C_NEW_1 = '''#include <qgsstringutils.h>
#include <qgsvariantutils.h> // [WF-KNOWN-VALUES]
'''
C_OLD_2 = '''  return layer->uniqueValues( fieldIndex );
}
'''
C_NEW_2 = '''  return layer->uniqueValues( fieldIndex );
}

// WorkField 12.12.2026 — [WF-KNOWN-VALUES] values already present in a column,
// for suggestions while typing (Frontowa, T3).
QStringList QfLayerUtils::knownTextValues( QgsVectorLayer *layer, const QString &fieldName, int limit )
{
  QStringList result;
  if ( !layer )
    return result;

  const int fieldIndex = layer->fields().lookupField( fieldName );
  if ( fieldIndex < 0 )
    return result;

  const QSet<QVariant> values = layer->uniqueValues( fieldIndex, limit );
  QSet<QString> seen;
  for ( const QVariant &value : values )
  {
    if ( QgsVariantUtils::isNull( value ) )
      continue;
    const QString text = value.toString().trimmed();
    if ( text.isEmpty() || seen.contains( text ) )
      continue;
    seen.insert( text );
    result << text;
  }

  std::sort( result.begin(), result.end(), []( const QString &a, const QString &b ) {
    return QString::localeAwareCompare( a, b ) < 0;
  } );
  return result;
}
'''

Q_OLD_1 = '''
  TextArea {
    id: textArea
'''
Q_NEW_1 = '''
  // WorkField 12.12.2026 — [WF-KNOWN-VALUES] podpowiedzi wartości już
  // obecnych w tej kolumnie (Frontowa, T3). Tylko jednoliniowe pole tekstowe,
  // nie liczbowe. Lista czytana przy każdym wejściu w pole (obejmuje obiekty
  // dodane przed chwilą); wielkość liter i polskie znaki bez znaczenia.
  property var knownValues: []
  property var knownValuesFolded: []
  property bool suggestionsSuppressed: false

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

  function loadKnownValues() {
    if (!currentLayer || !field || field.isNumeric) {
      knownValues = [];
      knownValuesFolded = [];
      return;
    }
    const values = QfLayerUtils.knownTextValues(currentLayer, field.name, 5000);
    const folded = [];
    for (let i = 0; i < values.length; i++)
      folded.push(foldText(values[i]));
    knownValues = values;
    knownValuesFolded = folded;
    console.log("WorkField [WF-KNOWN-VALUES]: " + field.name + " — " + values.length + " known values");
  }

  readonly property var suggestions: {
    if (!textField.visible || !textField.activeFocus || suggestionsSuppressed)
      return [];
    const typed = textField.text.trim();
    if (typed.length < 1)
      return [];
    const query = foldText(typed);
    const starts = [];
    const contains = [];
    for (let i = 0; i < knownValues.length && starts.length < 6; i++) {
      if (knownValues[i] === typed)
        continue;
      const pos = knownValuesFolded[i].indexOf(query);
      if (pos === 0)
        starts.push(knownValues[i]);
      else if (pos > 0 && contains.length < 6)
        contains.push(knownValues[i]);
    }
    return starts.concat(contains).slice(0, 6);
  }

  onSuggestionsChanged: {
    if (suggestions.length > 0)
      Qt.callLater(scrollSuggestionsIntoView);
  }

  function scrollSuggestionsIntoView() {
    if (!suggestionList.visible)
      return;
    let flick = topItem.parent;
    while (flick && (flick.contentY === undefined || flick.contentHeight === undefined))
      flick = flick.parent;
    if (!flick)
      return;
    const inset = flick.keyboardInset !== undefined ? flick.keyboardInset : 0;
    const visibleHeight = flick.height - inset;
    if (visibleHeight <= 0)
      return;
    const fieldTop = textField.mapToItem(flick.contentItem, 0, 0).y;
    const listBottom = suggestionList.mapToItem(flick.contentItem, 0, suggestionList.height).y;
    if (listBottom <= flick.contentY + visibleHeight)
      return;
    // keep the field itself on screen even when the list is taller than the room left
    const target = Math.min(listBottom + 8 - visibleHeight, fieldTop - 8);
    const maxY = Math.max(0, flick.contentHeight + flick.bottomMargin - flick.height);
    flick.contentY = Math.max(0, Math.min(Math.max(flick.contentY, target), maxY));
  }

  Connections {
    target: textField
    function onTextEdited() {
      topItem.suggestionsSuppressed = false;
    }
    function onActiveFocusChanged() {
      if (textField.activeFocus) {
        topItem.suggestionsSuppressed = false;
        topItem.loadKnownValues();
      }
    }
  }

  Column {
    id: suggestionList
    y: textField.height + 2
    anchors.left: parent.left
    anchors.right: parent.right
    visible: topItem.suggestions.length > 0
    height: visible ? implicitHeight : 0
    spacing: 1

    Repeater {
      model: topItem.suggestions

      Rectangle {
        width: suggestionList.width
        height: 44
        radius: 4
        color: suggestionMouse.pressed ? QfTheme.mainColor : QfTheme.controlBackgroundColor
        border.color: QfTheme.controlBorderColor
        border.width: 1

        Text {
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 12
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
          font: QfTheme.defaultFont
          color: QfTheme.mainTextColor
          text: modelData
        }

        MouseArea {
          id: suggestionMouse
          anchors.fill: parent
          onClicked: {
            console.log("WorkField [WF-KNOWN-VALUES]: picked " + modelData);
            topItem.suggestionsSuppressed = true;
            // through the model, not textField.text = …, so the field's
            // binding to the value stays intact
            valueChangeRequested(modelData, false);
            Qt.callLater(function() {
              textField.cursorPosition = textField.text.length;
            });
          }
        }
      }
    }
  }

  TextArea {
    id: textArea
'''

FILES = [
    ("src/core/utils/qflayerutils.h", "e0f3fe640d2a7780b8a407c56e561b98", "H", [(H_OLD_1, H_NEW_1)]),
    ("src/core/utils/qflayerutils.cpp", "047a3027cb606adf942f54b4550d22a3", "C", [(C_OLD_1, C_NEW_1), (C_OLD_2, C_NEW_2)]),
    ("src/gui/qml/editorwidgets/QfEditorWidgetTextEdit.qml", "9983a9df25b5312dfc11af8a2ae8c724", "Q", [(Q_OLD_1, Q_NEW_1)]),
]
MD5_PO = {"H": "dcf6cc693cbd3f010620dca5584434c9", "C": "ea510993f6fcbea45cff268624303474", "Q": "95ad29f1092beff923a8ebdd267a2c84"}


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
