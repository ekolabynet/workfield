import QtQuick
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
