#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — usunięcie podpowiedzi wartości w polach tekstowych [WF-KNOWN-VALUES].

Piotr w terenie, 14.12 13:09–13:10: „Podpowiedzi wartości z kolumn: na ich
wyszukiwaniu zatrzymuje się formularz.” — „Czy można je wyłączyć?” — „Nie,
to szukanie nie będzie konieczne. W ogóle to usuńmy.”

Cofa łatkę z 12.12 (commit a2a914b94):
  * src/gui/qml/editorwidgets/QfEditorWidgetTextEdit.qml — wraca do stanu
    sprzed łatki (md5 9983a9df25b5312dfc11af8a2ae8c724): bez listy
    podpowiedzi, bez czytania wartości kolumny przy wejściu w pole, bez
    przewijania formularza;
  * src/core/utils/qflayerutils.{h,cpp} — bez funkcji knownTextValues()
    (nic innego jej nie używa; dołączenie qgsvariantutils.h zostaje).
Ujednolicanie wartości (okno „Ujednolić wartości”) działa dalej — ma własne
funkcje w narzedziaprojektu.cpp.

Użycie (z katalogu repozytorium):
  python3 2026-12-14_usun_podpowiedzi.py            # próba
  python3 2026-12-14_usun_podpowiedzi.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

Q_OLD = '\n        commitValue(text);\n      }\n    }\n  }\n\n  // WorkField 12.12.2026 — [WF-KNOWN-VALUES] podpowiedzi wartości już\n  // obecnych w tej kolumnie (Frontowa, T3). Tylko jednoliniowe pole tekstowe,\n  // nie liczbowe. Lista czytana przy każdym wejściu w pole (obejmuje obiekty\n  // dodane przed chwilą); wielkość liter i polskie znaki bez znaczenia.\n  property var knownValues: []\n  property var knownValuesFolded: []\n  property bool suggestionsSuppressed: false\n\n  function foldText(text) {\n    const from = "ąćęłńóśźż";\n    const to = "acelnoszz";\n    const lower = String(text).toLowerCase();\n    let out = "";\n    for (let i = 0; i < lower.length; i++) {\n      const pos = from.indexOf(lower[i]);\n      out += pos >= 0 ? to[pos] : lower[i];\n    }\n    return out;\n  }\n\n  function loadKnownValues() {\n    if (!currentLayer || !field || field.isNumeric) {\n      knownValues = [];\n      knownValuesFolded = [];\n      return;\n    }\n    const values = QfLayerUtils.knownTextValues(currentLayer, field.name, 5000);\n    const folded = [];\n    for (let i = 0; i < values.length; i++)\n      folded.push(foldText(values[i]));\n    knownValues = values;\n    knownValuesFolded = folded;\n    console.log("WorkField [WF-KNOWN-VALUES]: " + field.name + " — " + values.length + " known values");\n  }\n\n  readonly property var suggestions: {\n    if (!textField.visible || !textField.activeFocus || suggestionsSuppressed)\n      return [];\n    const typed = textField.text.trim();\n    if (typed.length < 1)\n      return [];\n    const query = foldText(typed);\n    const starts = [];\n    const contains = [];\n    for (let i = 0; i < knownValues.length && starts.length < 6; i++) {\n      if (knownValues[i] === typed)\n        continue;\n      const pos = knownValuesFolded[i].indexOf(query);\n      if (pos === 0)\n        starts.push(knownValues[i]);\n      else if (pos > 0 && contains.length < 6)\n        contains.push(knownValues[i]);\n    }\n    return starts.concat(contains).slice(0, 6);\n  }\n\n  onSuggestionsChanged: {\n    if (suggestions.length > 0)\n      Qt.callLater(scrollSuggestionsIntoView);\n  }\n\n  function scrollSuggestionsIntoView() {\n    if (!suggestionList.visible)\n      return;\n    let flick = topItem.parent;\n    while (flick && (flick.contentY === undefined || flick.contentHeight === undefined))\n      flick = flick.parent;\n    if (!flick)\n      return;\n    const inset = flick.keyboardInset !== undefined ? flick.keyboardInset : 0;\n    const visibleHeight = flick.height - inset;\n    if (visibleHeight <= 0)\n      return;\n    const fieldTop = textField.mapToItem(flick.contentItem, 0, 0).y;\n    const listBottom = suggestionList.mapToItem(flick.contentItem, 0, suggestionList.height).y;\n    if (listBottom <= flick.contentY + visibleHeight)\n      return;\n    // keep the field itself on screen even when the list is taller than the room left\n    const target = Math.min(listBottom + 8 - visibleHeight, fieldTop - 8);\n    const maxY = Math.max(0, flick.contentHeight + flick.bottomMargin - flick.height);\n    flick.contentY = Math.max(0, Math.min(Math.max(flick.contentY, target), maxY));\n  }\n\n  Connections {\n    target: textField\n    function onTextEdited() {\n      topItem.suggestionsSuppressed = false;\n    }\n    function onActiveFocusChanged() {\n      if (textField.activeFocus) {\n        topItem.suggestionsSuppressed = false;\n        topItem.loadKnownValues();\n      }\n    }\n  }\n\n  Column {\n    id: suggestionList\n    y: textField.height + 2\n    anchors.left: parent.left\n    anchors.right: parent.right\n    visible: topItem.suggestions.length > 0\n    height: visible ? implicitHeight : 0\n    spacing: 1\n\n    Repeater {\n      model: topItem.suggestions\n\n      Rectangle {\n        width: suggestionList.width\n        height: 44\n        radius: 4\n        color: suggestionMouse.pressed ? QfTheme.mainColor : QfTheme.controlBackgroundColor\n        border.color: QfTheme.controlBorderColor\n        border.width: 1\n\n        Text {\n          anchors.fill: parent\n          anchors.leftMargin: 12\n          anchors.rightMargin: 12\n          verticalAlignment: Text.AlignVCenter\n          elide: Text.ElideRight\n          font: QfTheme.defaultFont\n          color: QfTheme.mainTextColor\n          text: modelData\n        }\n\n        MouseArea {\n          id: suggestionMouse\n          anchors.fill: parent\n          onClicked: {\n            console.log("WorkField [WF-KNOWN-VALUES]: picked " + modelData);\n            topItem.suggestionsSuppressed = true;\n            // through the model, not textField.text = …, so the field\'s\n            // binding to the value stays intact\n            valueChangeRequested(modelData, false);\n            Qt.callLater(function() {\n              textField.cursorPosition = textField.text.length;\n            });\n          }\n        }'
Q_NEW = '\n        commitValue(text);'
C_OLD = '// WorkField 12.12.2026 — [WF-KNOWN-VALUES] values already present in a column,\n// for suggestions while typing (Frontowa, T3).\nQStringList QfLayerUtils::knownTextValues( QgsVectorLayer *layer, const QString &fieldName, int limit )\n{\n  QStringList result;\n  if ( !layer )\n    return result;\n\n  const int fieldIndex = layer->fields().lookupField( fieldName );\n  if ( fieldIndex < 0 )\n    return result;\n\n  const QSet<QVariant> values = layer->uniqueValues( fieldIndex, limit );\n  QSet<QString> seen;\n  for ( const QVariant &value : values )\n  {\n    if ( QgsVariantUtils::isNull( value ) )\n      continue;\n    const QString text = value.toString().trimmed();\n    if ( text.isEmpty() || seen.contains( text ) )\n      continue;\n    seen.insert( text );\n    result << text;\n  }\n\n  std::sort( result.begin(), result.end(), []( const QString &a, const QString &b ) {\n    return QString::localeAwareCompare( a, b ) < 0;\n  } );\n  return result;\n}\n\n'
H_OLD = '    /**\n     * WorkField 12.12.2026 — [WF-KNOWN-VALUES] Returns the non-empty, unique text\n     * values of the field \\a fieldName in \\a layer (provider and edit buffer),\n     * trimmed and sorted, at most \\a limit distinct source values are read.\n     * Used for suggestions while typing in text fields.\n     */\n    Q_INVOKABLE static QStringList knownTextValues( QgsVectorLayer *layer, const QString &fieldName, int limit = 5000 );\n\n'

FILES = [
    ("src/gui/qml/editorwidgets/QfEditorWidgetTextEdit.qml", "95ad29f1092beff923a8ebdd267a2c84", "Q", [(Q_OLD, Q_NEW)]),
    ("src/core/utils/qflayerutils.h", "206fbb4d438e0581f2f065aea212b63d", "H", [(H_OLD, "")]),
    ("src/core/utils/qflayerutils.cpp", "229eb147876ae9ebc7292f3702ab2e2a", "C", [(C_OLD, "")]),
]
MD5_PO = {"Q": "9983a9df25b5312dfc11af8a2ae8c724", "H": "2191ec5e4f96ccf6d7ec0bef2dc92c6b", "C": "a3348dab638a55f214d8efda03cf2f3a"}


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
