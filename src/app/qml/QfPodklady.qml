import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.qfield
import org.qfield.gui
import Theme

/**
 * \ingroup qml
 *
 * WorkField 21.09.2026 — PODKŁADY I DANE WYSOKOŚCIOWE: jedno wejście.
 *
 * „Dołóż tło pod swoje dane” to jedna czynność, a była rozsypana po trzech
 * miejscach: ekran podkładów w lewej szufladzie, NMT i NMPT osobnymi
 * pozycjami, CHM jeszcze gdzie indziej. To okno niczego nie robi samo —
 * tylko ROZDZIELA: otwiera okna, które już są.
 *
 * Dzięki temu wejść może być kilka (lewa szuflada, karta modułu, prawa
 * szuflada), a okno pozostaje jedno. Zasada z 23.08.2026: dwa wejścia to
 * nie problem, dwie KOPIE są.
 */
// [WF-WINDOW-FRAME] 24.10.2026 — common frame: ← in the title bar, scrolling body
QfWindowFrame {
  id: oknoPodkladow

  title: qsTr("Podkłady")
  exitMode: "close"

  property var t: Theme

  /**
   * Otwarcie z szuflady. Szuflada na telefonie jest modalna i jej
   * przyciemnienie gaśnie z opóźnieniem — okno otwarte spod niej wychodzi
   * wyblakłe (notatka z 24.08.2026). Dlatego najpierw zamknięcie szuflady,
   * potem okno.
   */
  function otworz(szuflada) {
    if (szuflada && szuflada.modal && szuflada.opened) {
      const potem = function () {
        szuflada.closed.disconnect(potem);
        oknoPodkladow.open();
      };
      szuflada.closed.connect(potem);
      szuflada.close();
    } else {
      open();
    }
  }

  focus: true

  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-ORDER] — dwie wyraźne części: z sieci i do pracy
  // bez sieci. Ortofotomapa offline była schowana w oknie „Dane wysokościowe”.
  Text {
    Layout.fillWidth: true
    text: qsTr("Wszystko, co kładzie się POD dane zebrane w terenie. Nowy podkład wchodzi na sam dół listy warstw.")
    font: oknoPodkladow.t.tinyFont
    color: oknoPodkladow.t.secondaryTextColor
    wrapMode: Text.WordWrap
  }

  // ── A. z sieci ────────────────────────────────────────────────────
  Text {
    Layout.fillWidth: true
    topPadding: 10
    text: qsTr("Z sieci")
    font: oknoPodkladow.t.strongFont
    color: oknoPodkladow.t.mainTextColor
  }

  Text {
    Layout.fillWidth: true
    text: qsTr("Rysują się na bieżąco i nie zostają w telefonie — bez zasięgu znikają.")
    font: oknoPodkladow.t.tinyFont
    color: oknoPodkladow.t.secondaryTextColor
    wrapMode: Text.WordWrap
  }

  QfPozycjaMenu {
    Layout.fillWidth: true
    t: oknoPodkladow.t
    text: qsTr("Podkład mapowy: mapy świata, GUGiK, WMS, XYZ…")
    ikona: "wfg_podklad"
    onClicked: {
      oknoPodkladow.close();
      basemapScreen.open();
    }
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.topMargin: 6
    Layout.preferredHeight: 1
    color: oknoPodkladow.t.controlBorderColor
  }

  // ── B. do pracy bez sieci ─────────────────────────────────────────
  Text {
    Layout.fillWidth: true
    topPadding: 6
    text: qsTr("Do pracy bez sieci")
    font: oknoPodkladow.t.strongFont
    color: oknoPodkladow.t.mainTextColor
  }

  Text {
    Layout.fillWidth: true
    text: qsTr("Pobierają się do katalogu projektu i działają bez zasięgu.")
    font: oknoPodkladow.t.tinyFont
    color: oknoPodkladow.t.secondaryTextColor
    wrapMode: Text.WordWrap
  }

  QfPozycjaMenu {
    Layout.fillWidth: true
    t: oknoPodkladow.t
    text: qsTr("Ortofotomapa GUGiK…")
    ikona: "wfg_podklad"
    onClicked: {
      oknoPodkladow.close();
      oknoDaneWysokosciowe.rodzaj = "ORTO";
      oknoDaneWysokosciowe.open();
    }
  }

  QfPozycjaMenu {
    Layout.fillWidth: true
    t: oknoPodkladow.t
    text: qsTr("Dane wysokościowe: NMT, NMPT, CHM, warstwice…")
    ikona: "wfg_rzezba"
    onClicked: {
      oknoPodkladow.close();
      if (oknoDaneWysokosciowe.rodzaj === "ORTO")
        oknoDaneWysokosciowe.rodzaj = "NMT";
      oknoDaneWysokosciowe.open();
    }
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.topMargin: 6
    Layout.preferredHeight: 1
    color: oknoPodkladow.t.controlBorderColor
  }

  // ── C. inne ───────────────────────────────────────────────────────
  QfPozycjaMenu {
    Layout.fillWidth: true
    t: oknoPodkladow.t
    text: qsTr("Zdjęcie mapy lub plan bez georeferencji…")
    ikona: "wfg_zdjecia"
    onClicked: {
      oknoPodkladow.close();
      oknoGeoreferencji.otworz(null);
    }
  }

  Text {
    Layout.fillWidth: true
    Layout.leftMargin: 8
    text: qsTr("Dopasowanie po punktach. Podkład do orientacji w terenie, nie materiał pomiarowy.")
    font: oknoPodkladow.t.tinyFont
    color: oknoPodkladow.t.secondaryTextColor
    wrapMode: Text.WordWrap
  }
}
