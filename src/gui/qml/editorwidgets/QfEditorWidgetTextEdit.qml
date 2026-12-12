import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material.impl
import org.qfield.core
import org.qfield.gui

QfEditorWidgetBase {
  id: topItem

  readonly property bool isEditable: isEnabled && QfLayerUtils.fieldType(field) !== 'QStringList' && QfLayerUtils.fieldType(field) !== 'QVariantList' && QfLayerUtils.fieldType(field) !== 'QVariantMap'

  height: childrenRect.height

  // Due to QTextEdit::onLinkActivated does not work on Android & iOS, we need a separate `Text` element to support links https://bugreports.qt.io/browse/QTBUG-38487
  Label {
    id: textReadonlyValue
    height: !textArea.visible ? textField.height : 0
    topPadding: 10
    bottomPadding: 10
    leftPadding: 0
    visible: height !== 0 && !isEditing
    anchors.left: parent.left
    anchors.right: parent.right
    font: QfTheme.defaultFont
    color: isNull || isEmpty ? QfTheme.mainTextDisabledColor : QfTheme.mainTextColor
    opacity: 1
    wrapMode: Text.Wrap
    textFormat: (config['IsMultiline'] === true && config['UseHtml'] === true) || QfStringUtils.hasLinks(value) ? TextEdit.RichText : TextEdit.AutoText

    text: {
      if (isEmpty) {
        return qsTr("Empty");
      } else if (isNull) {
        return qsTr("NULL");
      } else if (config['IsMultiline'] === true) {
        if (config['UseHtml'] === true) {
          return value;
        }
        return QfStringUtils.hasLinks(value) ? QfStringUtils.insertLinks(value).replace(/\n/g, '<br>') : value;
      } else {
        return QfStringUtils.insertLinks(value).replace(/\n/g, '');
      }
    }

    onLinkActivated: link => {
      Qt.openUrlExternally(link);
    }
  }

  TextField {
    id: textField

    // WorkField: caret above the keyboard (patch 31)
    onCursorRectangleChanged: topItem.scrollCaretIntoView(textField)
    onActiveFocusChanged: {
      if (activeFocus)
        Qt.callLater(topItem.scrollCaretIntoView, textField);
    }
    leftPadding: isEditing ? 10 : 0
    visible: (config['IsMultiline'] === undefined || config['IsMultiline'] == false)
             && isEditing && !topItem.dlugaTresc
    enabled: isEditable
    anchors.left: parent.left
    anchors.right: parent.right
    font: QfTheme.defaultFont
    color: (!isEditable && isEditing) ? QfTheme.mainTextDisabledColor : QfTheme.mainTextColor
    maximumLength: field != undefined && field.length > 0 ? field.length : -1
    wrapMode: TextInput.Wrap
    background.visible: enabled || (!isEditable && isEditing)

    text: isNull ? '' : value

    validator: {
      if (field && field.isNumeric)
        if (QfLayerUtils.fieldType(field) === 'double') {
          doubleValidator;
        } else {
          intValidator;
        }
      else {
        null;
      }
    }

    IntValidator {
      id: intValidator
    }

    DoubleValidator {
      id: doubleValidator
      locale: 'C'
    }

    inputMethodHints: field && field.isNumeric ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone

    onTextChanged: {
      if (enabled) {
        commitValue(text);
      }
    }
  }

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

    // WorkField: caret above the keyboard (patch 31) — this is the variant
    // the UWAGI field uses, so this is the one that matters in the field.
    onCursorRectangleChanged: topItem.scrollCaretIntoView(textArea)
    onActiveFocusChanged: {
      if (activeFocus)
        Qt.callLater(topItem.scrollCaretIntoView, textArea);
    }
    leftPadding: isEditing ? 10 : 0

    // WorkField 28.08.2026 — pole ROSLO BEZ KONCA.
    //
    // `height: undefined` znaczy „wysokosc z tresci", wiec przy dlugim
    // opisie TextArea rozpychalo zawartosc formularza. Szuflada widziala
    // wtedy `height >= 0.95 * parent.height`, uznawala sie za pelnoekranowa
    // i MAKSYMALIZOWALA — zabierajac gorny pasek z przyciskiem zapisu
    // i uchwytem. Nie bylo jak wyjsc.
    //
    // Klawiatura tylko przyspieszala: zmniejszala okno, wiec prog 95%
    // wypadal wczesniej. Stad wrazenie, ze winna jest klawiatura.
    //
    // Teraz pole ma SUFIT (polowa wysokosci okna) i przewija sie w srodku.
    // Piszesz dowolnie duzo, formularz zostaje na miejscu.
    property real sufit: Math.max(120, mainWindow.height * 0.5)

    height: {
      if (config['IsMultiline'] !== true && !topItem.dlugaTresc)
        return 0;
      return Math.min(implicitHeight, sufit);
    }

    // Bez tego dlugi tekst po prostu znikalby pod krawedzia pola.
    // TextArea sam nie przewija — musi siedziec w Flickable.
    Flickable {
      anchors.fill: parent
      contentWidth: parent.width
      contentHeight: textArea.implicitHeight
      clip: true
      interactive: textArea.implicitHeight > textArea.sufit
      boundsBehavior: Flickable.StopAtBounds
      z: -1
    }
    visible: (config['IsMultiline'] === true || topItem.dlugaTresc) && isEditing
    enabled: isEditable
    anchors.left: parent.left
    anchors.right: parent.right
    wrapMode: Text.Wrap
    font: QfTheme.defaultFont
    color: (!isEditable && isEditing) ? QfTheme.mainTextDisabledColor : QfTheme.mainTextColor

    text: isNull ? '' : value
    textFormat: config['UseHtml'] ? TextEdit.RichText : TextEdit.PlainText

    onTextChanged: {
      if (enabled) {
        commitValue(text);
      }
    }

    background.visible: enabled || (!isEditable && isEditing)
  }

  // WorkField: keep the caret above the on-screen keyboard while typing.
  // The enclosing Flickable is found by walking up the parent chain, so this
  // works in the feature form, in embedded relation forms and anywhere else
  // a text widget is placed inside a scrollable view.
  // WorkField 28.08.2026 — powyzej tego progu pole jednoliniowe USTEPUJE
  // miejsca wieloliniowemu.
  //
  // `TextField` z `wrapMode: Wrap` rosnie z trescia i przy dlugim opisie
  // zajmowal cala szuflade — kursor na koncu ladowal pod jej krawedzia.
  //
  // ZMIERZONE na piatce obiektow PZE: dziala przy 149, 393, 502 i 516
  // znakach, NIE dziala przy 829. Po skasowaniu polowy tekstu w obiekcie
  // 13 zaczelo dzialac.
  //
  // TextArea ma przewijanie z natury, wiec zamiast dorabiac je do
  // TextField — oddajemy jej pole.
  readonly property bool dlugaTresc: !isNull && value !== undefined
                                     && String(value).length > 200

  function scrollCaretIntoView(editor) {
    if (!editor || !editor.activeFocus)
      return;

    let flick = topItem.parent;
    while (flick && (flick.contentY === undefined || flick.contentHeight === undefined))
      flick = flick.parent;
    if (!flick)
      return;

    const inset = flick.keyboardInset !== undefined ? flick.keyboardInset : 0;
    const caret = editor.cursorRectangle;
    const caretTop = editor.mapToItem(flick.contentItem, 0, caret.y).y;
    const caretBottom = caretTop + caret.height;
    const margin = caret.height;

    const visibleHeight = flick.height - inset;
    if (visibleHeight <= 0)
      return;

    let target = flick.contentY;
    if (caretBottom + margin > flick.contentY + visibleHeight)
      target = caretBottom + margin - visibleHeight;
    else if (caretTop - margin < flick.contentY)
      target = caretTop - margin;

    const maxY = Math.max(0, flick.contentHeight + flick.bottomMargin - flick.height);
    flick.contentY = Math.max(0, Math.min(target, maxY));
  }

  FontMetrics {
    id: fontMetrics
    font: textField.font
  }

  Component.onCompleted: {
    menu.addItem(copyTextItem);
    menu.addItem(cutTextItem);
    menu.addItem(pasteTextItem);
    menu.addItem(separatorItem);
    menu.addItem(scanCodeItem);
    hasMenu = true;
  }

  Item {
    visible: false

    MenuItem {
      id: copyTextItem
      text: qsTr('Copy Text')

      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_copy_black_24dp")
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding

      onTriggered: {
        platformUtilities.copyTextToClipboard(value);
      }
    }

    // WorkField 31.08.2026 — „Wytnij".
    //
    // Menu mialo tylko kopiowanie i wklejanie, a menu kontekstowe Androida
    // przy formularzu chowa sie poza ekranem — wiec nie bylo jak przeniesc
    // tekstu z pola do pola. Piotr wpisal spis gatunkowy w OPIS_PŁATU
    // zamiast w ZAPIS_SUROWY_GATUNKI i nie mial jak go stamtad zabrac.
    //
    // Bierze ZAZNACZENIE, jesli jest; cale pole, jesli go nie ma. Bo
    // w rekawicy zaznaczanie palcem jest uciazliwe, a w formularzu czesciej
    // chce sie zabrac calosc niz fragment.
    MenuItem {
      id: cutTextItem
      text: qsTr('Wytnij tekst')
      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_copy_black_24dp")
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding
      enabled: isEditable && !isNull && value !== undefined && String(value) !== ''
      onTriggered: {
        const edytor = textArea.visible ? textArea : textField;
        const zaznaczone = edytor.selectedText;
        if (zaznaczone !== '') {
          platformUtilities.copyTextToClipboard(zaznaczone);
          edytor.remove(edytor.selectionStart, edytor.selectionEnd);
        } else {
          platformUtilities.copyTextToClipboard(String(value));
          edytor.text = '';
        }
        // Bez tego wartosc zostaje w modelu, choc pole jest juz puste.
        commitValue(edytor.text);
        displayToast(zaznaczone !== '' ? qsTr('Wycięto zaznaczenie')
                                       : qsTr('Wycięto całą zawartość'));
      }
    }
    MenuItem {
      id: pasteTextItem
      text: qsTr('Paste Text')

      font: QfTheme.defaultFont
      icon.source: QfTheme.getThemeVectorIcon("ic_paste_black_24dp")
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding

      onTriggered: {
        var text = platformUtilities.getTextFromClipboard();
        text = text.trim();
        valueChangeRequested(text, text == '');
      }
    }

    MenuSeparator {
      id: separatorItem
      width: parent.width
    }

    MenuItem {
      id: scanCodeItem
      text: qsTr('Scan Code')

      font: QfTheme.defaultFont
      icon.source: Qfield.hasNfc ? QfTheme.getThemeVectorIcon("ic_qr_nfc_code_black_24dp") : QfTheme.getThemeVectorIcon("ic_qr_code_black_24dp")
      height: 48
      leftPadding: QfTheme.menuItemLeftPadding

      onTriggered: {
        requestBarcode(topItem);
      }
    }
  }

  function commitValue(text) {
    if (text !== '') {
      if (field.isNumeric) {
        let value = parseFloat(text);
        // Only trigger value change for valid numerical values to insure we do not
        // interfere with 'Autogenerate' value
        if (!isNaN(value)) {
          valueChangeRequested(value, false);
        }
      } else {
        valueChangeRequested(text, false);
      }
    } else if (!isNull) {
      valueChangeRequested(text, true);
    }
  }

  function requestedBarcodeReceived(string) {
    valueChangeRequested(string, false);
  }
}
