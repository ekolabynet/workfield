#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — odległość etykiety od obiektu [WF-LABEL-DISTANCE].

Piotr, 20:30: „ustawienie odległości etykiety od obiektu w pikselach lub
w % wielkości etykiety”.

Zmiana:
  * src/core/utils/qflayerutils.{h,cpp} — setLabelDistance(warstwa, wartość,
    "px" | "pct"):
      px  — odległość w pikselach ekranu (Qgis::RenderUnit::Pixels);
      pct — procent wielkości czcionki etykiety, liczony w jednostce czcionki
            (np. 50 % przy 10 pt = 5 pt); procent zapamiętany we właściwości
            warstwy workfield/labelDistancePercent i przeliczany przy każdej
            zmianie rozmiaru etykiety;
    labelSettings() podaje distance, distanceMode, distancePercent;
  * src/gui/qml/QfLayerTreeItemProperties.qml — sekcja Etykiety, pod
    „Rozmiar”: „Odległość” z przełącznikiem px / % i suwakiem
    (0–30 px albo 0–200 %).

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_odleglosc_etykiety.py            # próba
  python3 2026-12-12_instaluj_odleglosc_etykiety.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

H_EDITS = [
('''    static Q_INVOKABLE bool setLabelSize( QgsVectorLayer *layer, double size );
''', '''    static Q_INVOKABLE bool setLabelSize( QgsVectorLayer *layer, double size );

    /**
     * [WF-LABEL-DISTANCE] 12.12.2026 — distance of the label from its feature:
     * \\a mode "px" = \\a value screen pixels; "pct" = \\a value percent of the
     * label font size (kept in the layer property workfield/labelDistancePercent
     * and recomputed whenever the label size changes).
     */
    static Q_INVOKABLE bool setLabelDistance( QgsVectorLayer *layer, double value, const QString &mode );
'''),
]

C_EDITS = [
('''  result.insert( QStringLiteral( "bufferColor" ), format.buffer().color() );
''', '''  result.insert( QStringLiteral( "bufferColor" ), format.buffer().color() );
  // [WF-LABEL-DISTANCE] the distance and how it was set
  const QVariant percent = layer->customProperty( QStringLiteral( "workfield/labelDistancePercent" ) );
  result.insert( QStringLiteral( "distance" ), settings.dist );
  result.insert( QStringLiteral( "distanceMode" ), percent.isValid() ? QStringLiteral( "pct" ) : ( settings.distUnits == Qgis::RenderUnit::Pixels ? QStringLiteral( "px" ) : QStringLiteral( "other" ) ) );
  result.insert( QStringLiteral( "distancePercent" ), percent.isValid() ? percent.toDouble() : 0.0 );
'''),
('''  format.setSize( size );
  format.setSizeUnit( Qgis::RenderUnit::Points );
  settings.setFormat( format );
  return applyLabelSettings( layer, settings );
}
''', '''  format.setSize( size );
  format.setSizeUnit( Qgis::RenderUnit::Points );
  settings.setFormat( format );
  // [WF-LABEL-DISTANCE] a distance given in % of the label size follows the size
  const QVariant percent = layer->customProperty( QStringLiteral( "workfield/labelDistancePercent" ) );
  if ( percent.isValid() )
  {
    settings.dist = percent.toDouble() / 100.0 * size;
    settings.distUnits = Qgis::RenderUnit::Points;
  }
  return applyLabelSettings( layer, settings );
}

// [WF-LABEL-DISTANCE] 12.12.2026 (Piotr 20:30) — in pixels or in % of the label size
bool QfLayerUtils::setLabelDistance( QgsVectorLayer *layer, double value, const QString &mode )
{
  if ( !layer || value < 0 )
    return false;

  QgsPalLayerSettings settings = currentLabelSettings( layer );
  if ( mode == QLatin1String( "pct" ) )
  {
    const QgsTextFormat format = settings.format();
    settings.dist = value / 100.0 * format.size();
    settings.distUnits = format.sizeUnit();
    layer->setCustomProperty( QStringLiteral( "workfield/labelDistancePercent" ), value );
  }
  else
  {
    settings.dist = value;
    settings.distUnits = Qgis::RenderUnit::Pixels;
    layer->removeCustomProperty( QStringLiteral( "workfield/labelDistancePercent" ) );
  }
  return applyLabelSettings( layer, settings );
}
'''),
]

P_EDITS = [
('''  property color labelBufferColor: "white"
''', '''  property color labelBufferColor: "white"
  //! [WF-LABEL-DISTANCE] 12.12.2026 — "px" or "pct", and the value in that mode
  property string labelDistanceMode: "px"
  property real labelDistanceValue: 0
'''),
('''      labelBufferColor = ls.bufferColor !== undefined ? ls.bufferColor : "white";
''', '''      labelBufferColor = ls.bufferColor !== undefined ? ls.bufferColor : "white";
      labelDistanceMode = ls.distanceMode === "pct" ? "pct" : "px";
      labelDistanceValue = ls.distanceMode === "pct" ? ls.distancePercent : (ls.distanceMode === "px" ? ls.distance : 0);
'''),
('''                  LayerUtils.setLabelSize(vl, value);
                  labelPanel.persist();
                }
              }
            }
''', '''                  LayerUtils.setLabelSize(vl, value);
                  labelPanel.persist();
                }
              }
            }

            // [WF-LABEL-DISTANCE] 12.12.2026 (Piotr 20:30: „odległość etykiety od
            // obiektu w pikselach lub w % wielkości etykiety”)
            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 8
              Layout.rightMargin: 8
              spacing: 6
              visible: labelsOn

              Text {
                text: qsTr("Odległość")
                font: Theme.defaultFont
                color: Theme.mainTextColor
              }

              Repeater {
                model: [{
                    "m": "px",
                    "n": "px"
                  }, {
                    "m": "pct",
                    "n": "%"
                  }]

                delegate: QfButton {
                  required property var modelData
                  Layout.preferredWidth: 48
                  text: modelData.n
                  font.pointSize: Theme.tipFont.pointSize
                  bgcolor: labelDistanceMode === modelData.m ? Theme.mainColor : Theme.controlBackgroundAlternateColor
                  color: labelDistanceMode === modelData.m ? Theme.mainOverlayColor : Theme.mainTextColor
                  onClicked: {
                    if (labelDistanceMode === modelData.m)
                      return;
                    const vl = labelPanel.currentLayer();
                    if (!vl)
                      return;
                    // a sensible start in the other unit: 2 px, 50 %
                    labelDistanceMode = modelData.m;
                    labelDistanceValue = modelData.m === "pct" ? 50 : 2;
                    LayerUtils.setLabelDistance(vl, labelDistanceValue, labelDistanceMode);
                    labelPanel.persist();
                  }
                }
              }

              QfSlider {
                Layout.fillWidth: true
                from: 0
                to: labelDistanceMode === "pct" ? 200 : 30
                stepSize: labelDistanceMode === "pct" ? 10 : 1
                value: labelDistanceValue
                suffixText: labelDistanceMode === "pct" ? " %" : " px"
                height: 40

                onMoved: function () {
                  const vl = labelPanel.currentLayer();
                  if (!vl)
                    return;
                  labelDistanceValue = value;
                  LayerUtils.setLabelDistance(vl, value, labelDistanceMode);
                  labelPanel.persist();
                }
              }
            }
'''),
]

FILES = [
    ("src/core/utils/qflayerutils.h", "a08e8cff1037ba55b1078a920b9c6cab", "H", H_EDITS),
    ("src/core/utils/qflayerutils.cpp", "17505fdcae6c5aacc788b4fcf77ed085", "C", C_EDITS),
    ("src/gui/qml/QfLayerTreeItemProperties.qml", "2efb8863e7c14c3301c19f4ab41dc128", "P", P_EDITS),
]
MD5_PO = {"H": "206fbb4d438e0581f2f065aea212b63d", "C": "080cf4ffbd929b785672a8861a78734a", "P": "d581eb089d0a73ae88c64bfbe1333b1d"}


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
