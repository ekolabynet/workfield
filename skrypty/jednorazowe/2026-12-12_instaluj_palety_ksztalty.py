#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — palety barw i kształty kategorii [WF-RAMPS] [WF-CATEGORY-SHAPE].

Piotr po terenie (Frontowa, 12.12): T4 „w Stylizacji przy Kategoria nie da się
wybrać symbolu”, T5 „brak palet barwnych QGIS przy kategoriach”, T6 „może
palety paletteera”. Zrzut 19:31: lista „Rampa” ma tylko 3 nasze palety —
na telefonie domyślny styl QGIS nie ma żadnych palet (biblioteka palet
QGIS nie jedzie w APK), więc lista i rampy przy kategoriach nie miały skąd
brać barw.

Zmiana:
  * src/core/utils/qflayerutils.cpp — palety wbudowane, niezależne od
    biblioteki stylów QGIS:
      - jakościowe (do kategorii): Okabe-Ito (bezpieczna dla daltonistów),
        Tableau 10, ColorBrewer Set1, Set2, Set3, Paired, Dark2, Accent,
        Pastel1, Pastel2;
      - ciągłe: Viridis, Magma, Inferno, Plasma, Cividis, Turbo;
      - pozostałe ColorBrewer (Blues, Greens, RdYlGn, Spectral…) — QGIS ma je
        wkompilowane (QgsColorBrewerColorRamp), nie potrzebują pliku;
    to te same rodziny, które zbiera paletteer (R) — ColorBrewer i viridis
    na wolnych licencjach, Okabe-Ito i Tableau 10 to listy barw. Palety
    z biblioteki QGIS (na pulpicie) dochodzą na końcu listy, bez powtórzeń.
    Nieznana nazwa palety daje Turbo zamiast niczego;
  * src/core/utils/qflayerutils.{h,cpp} — rendererCategories() podaje też
    kształt znacznika; nowa setCategoryMarkerShape(warstwa, kategoria, kształt)
    (kategoria −1 = wszystkie, także symbol dla nowych kategorii);
  * src/gui/qml/QfLayerTreeItemProperties.qml — przy kategoriach warstwy
    punktowej: wiersz „Kształt wszystkich” (Kwadrat, Trójkąt, Koło, Krzyż,
    Gwiazda) i przy każdej kategorii przycisk z nazwą kształtu — dotknięcie
    przełącza na następny.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_palety_ksztalty.py            # próba
  python3 2026-12-12_instaluj_palety_ksztalty.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

H_EDITS = [
('''    static Q_INVOKABLE void setCategoryVisible( QgsVectorLayer *layer, int categoryIndex, bool visible );
''', '''    static Q_INVOKABLE void setCategoryVisible( QgsVectorLayer *layer, int categoryIndex, bool visible );

    /**
     * [WF-CATEGORY-SHAPE] 12.12.2026 — sets the marker shape (Qgis::MarkerShape)
     * of category \\a categoryIndex of a categorized or graduated renderer;
     * -1 = every category and the source symbol (used for new categories).
     */
    static Q_INVOKABLE void setCategoryMarkerShape( QgsVectorLayer *layer, int categoryIndex, int shape );
'''),
]

C_EDITS = [
('''#include <qgscolorramp.h>
''', '''#include <qgscolorramp.h>
#include <qgscolorrampimpl.h> // [WF-RAMPS] QgsColorBrewerColorRamp, QgsGradientColorRamp, QgsPresetSchemeColorRamp
'''),
('''      entry.insert( QStringLiteral( "visible" ), category.renderState() );
''', '''      entry.insert( QStringLiteral( "visible" ), category.renderState() );
      // [WF-CATEGORY-SHAPE] the marker shape of the category (-1: not a simple marker)
      int shape = -1;
      if ( category.symbol() )
      {
        for ( int s = 0; s < category.symbol()->symbolLayerCount(); ++s )
        {
          if ( const QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<const QgsSimpleMarkerSymbolLayer *>( category.symbol()->symbolLayer( s ) ) )
          {
            shape = static_cast<int>( marker->shape() );
            break;
          }
        }
      }
      entry.insert( QStringLiteral( "shape" ), shape );
'''),
('''static QgsColorRamp *rampByName( const QString &rampName )
{
  // WorkFieldGIS 24.11.2026 — QGIS 4.4 zwraca tu std::unique_ptr; ten zapis działa z 4.2 (Android) i z 4.4 (desktop).
  QgsStyle *style = QgsStyle::defaultStyle();
  if ( style && style->colorRampNames().contains( rampName ) )
    return std::unique_ptr<QgsColorRamp>( style->colorRamp( rampName ) ).release();

  if ( style && !style->colorRampNames().isEmpty() )
    return std::unique_ptr<QgsColorRamp>( style->colorRamp( style->colorRampNames().first() ) ).release();

  return nullptr;
}
''', '''// [WF-CATEGORY-SHAPE] 12.12.2026 — the shape of one category or of all of them
void QfLayerUtils::setCategoryMarkerShape( QgsVectorLayer *layer, int categoryIndex, int shape )
{
  if ( !layer )
    return;

  const auto reshaped = [shape]( const QgsSymbol *source ) -> QgsSymbol * {
    if ( !source || source->type() != Qgis::SymbolType::Marker )
      return nullptr;
    QgsSymbol *symbol = source->clone();
    for ( int i = 0; i < symbol->symbolLayerCount(); ++i )
    {
      if ( QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( symbol->symbolLayer( i ) ) )
      {
        marker->setShape( static_cast<Qgis::MarkerShape>( shape ) );
        return symbol;
      }
    }
    // an SVG or font marker: a simple marker in its place, same colour and size
    const double size = static_cast<QgsMarkerSymbol *>( symbol )->size();
    const QColor color = symbol->color();
    symbol->changeSymbolLayer( 0, new QgsSimpleMarkerSymbolLayer( static_cast<Qgis::MarkerShape>( shape ), size, 0.0, Qgis::ScaleMethod::ScaleArea, color ) );
    return symbol;
  };

  bool changed = false;
  if ( QgsCategorizedSymbolRenderer *renderer = dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) )
  {
    const int count = renderer->categories().size();
    for ( int i = 0; i < count; ++i )
    {
      if ( categoryIndex >= 0 && i != categoryIndex )
        continue;
      if ( QgsSymbol *symbol = reshaped( renderer->categories().at( i ).symbol() ) )
      {
        renderer->updateCategorySymbol( i, symbol );
        changed = true;
      }
    }
    if ( categoryIndex < 0 )
    {
      if ( QgsSymbol *symbol = reshaped( renderer->sourceSymbol() ) )
        renderer->setSourceSymbol( symbol );
    }
  }
  else if ( QgsGraduatedSymbolRenderer *renderer = dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) )
  {
    const int count = renderer->ranges().size();
    for ( int i = 0; i < count; ++i )
    {
      if ( categoryIndex >= 0 && i != categoryIndex )
        continue;
      if ( QgsSymbol *symbol = reshaped( renderer->ranges().at( i ).symbol() ) )
      {
        renderer->updateRangeSymbol( i, symbol );
        changed = true;
      }
    }
    if ( categoryIndex < 0 )
    {
      if ( QgsSymbol *symbol = reshaped( renderer->sourceSymbol() ) )
        renderer->setSourceSymbol( symbol );
    }
  }

  if ( changed )
  {
    layer->triggerRepaint();
    emit layer->styleChanged();
  }
}

// [WF-RAMPS] 12.12.2026 — palettes that do not depend on the QGIS style library.
// On the phone QgsStyle::defaultStyle() has no colour ramps at all (Piotr's
// screenshot 19:31: only our three synthetic ones), so categories had nothing
// to colour from. ColorBrewer is compiled into QGIS; viridis (CC0), Okabe-Ito
// and Tableau 10 are plain colour lists — the families paletteer (R) gathers.
namespace
{
  QStringList builtinQualitativeRamps()
  {
    return { QStringLiteral( "Okabe-Ito" ), QStringLiteral( "Tableau 10" ) };
  }

  QStringList builtinGradientRamps()
  {
    return { QStringLiteral( "Viridis" ), QStringLiteral( "Magma" ), QStringLiteral( "Inferno" ), QStringLiteral( "Plasma" ), QStringLiteral( "Cividis" ), QStringLiteral( "Turbo" ) };
  }

  QList<QColor> colorsFrom( std::initializer_list<const char *> hex )
  {
    QList<QColor> out;
    for ( const char *h : hex )
      out << QColor( QString::fromLatin1( h ) );
    return out;
  }

  QList<QColor> builtinRampColors( const QString &name )
  {
    if ( name == QLatin1String( "Okabe-Ito" ) )
      return colorsFrom( { "#E69F00", "#56B4E9", "#009E73", "#F0E442", "#0072B2", "#D55E00", "#CC79A7", "#999999", "#000000" } );
    if ( name == QLatin1String( "Tableau 10" ) )
      return colorsFrom( { "#4E79A7", "#F28E2B", "#E15759", "#76B7B2", "#59A14F", "#EDC948", "#B07AA1", "#FF9DA7", "#9C755F", "#BAB0AC" } );
    if ( name == QLatin1String( "Viridis" ) )
      return colorsFrom( { "#440154", "#472D7B", "#3B528B", "#2C728E", "#21918C", "#28AE80", "#5EC962", "#ADDC30", "#FDE725" } );
    if ( name == QLatin1String( "Magma" ) )
      return colorsFrom( { "#000004", "#1C1044", "#4F127B", "#812581", "#B5367A", "#E55064", "#FB8761", "#FEC287", "#FCFDBF" } );
    if ( name == QLatin1String( "Inferno" ) )
      return colorsFrom( { "#000004", "#1F0C48", "#550F6D", "#88226A", "#BA3655", "#E35933", "#F98C0A", "#F9C932", "#FCFFA4" } );
    if ( name == QLatin1String( "Plasma" ) )
      return colorsFrom( { "#0D0887", "#4C02A1", "#7E03A8", "#A92395", "#CC4778", "#E56B5D", "#F89441", "#FDC328", "#F0F921" } );
    if ( name == QLatin1String( "Cividis" ) )
      return colorsFrom( { "#00204D", "#31446B", "#666970", "#958F78", "#CBBA69", "#FFEA46" } );
    if ( name == QLatin1String( "Turbo" ) )
      return colorsFrom( { "#30123B", "#4662D7", "#36AAF9", "#1AE4B6", "#72FE5E", "#C8EF34", "#FABA39", "#F66B19", "#CB2A04", "#7A0403" } );
    return QList<QColor>();
  }

  //! qualitative first (they suit categories), then the gradients, then the rest of ColorBrewer
  QStringList builtinRampNames()
  {
    QStringList names = builtinQualitativeRamps();
    const QStringList brewer = QgsColorBrewerColorRamp::listSchemeNames();
    const QStringList preferred = { QStringLiteral( "Set1" ), QStringLiteral( "Set2" ), QStringLiteral( "Set3" ), QStringLiteral( "Paired" ), QStringLiteral( "Dark2" ), QStringLiteral( "Accent" ), QStringLiteral( "Pastel1" ), QStringLiteral( "Pastel2" ) };
    for ( const QString &name : preferred )
    {
      if ( brewer.contains( name ) )
        names << name;
    }
    names << builtinGradientRamps();
    for ( const QString &name : brewer )
    {
      if ( !names.contains( name ) )
        names << name;
    }
    return names;
  }

  QgsColorRamp *builtinRamp( const QString &name )
  {
    const QList<QColor> colors = builtinRampColors( name );
    if ( !colors.isEmpty() && builtinQualitativeRamps().contains( name ) )
      return new QgsPresetSchemeColorRamp( colors );
    if ( colors.size() >= 2 )
    {
      QgsGradientStopsList stops;
      for ( int i = 1; i < colors.size() - 1; ++i )
        stops << QgsGradientStop( static_cast<double>( i ) / ( colors.size() - 1 ), colors.at( i ) );
      return new QgsGradientColorRamp( colors.first(), colors.last(), false, stops );
    }
    if ( QgsColorBrewerColorRamp::listSchemeNames().contains( name ) )
    {
      int most = 0;
      const QList<int> variants = QgsColorBrewerColorRamp::listSchemeVariants( name );
      for ( int v : variants )
        most = std::max( most, v );
      return new QgsColorBrewerColorRamp( name, most > 0 ? most : 9 );
    }
    return nullptr;
  }
} // namespace

static QgsColorRamp *rampByName( const QString &rampName )
{
  // WorkFieldGIS 24.11.2026 — QGIS 4.4 zwraca tu std::unique_ptr; ten zapis działa z 4.2 (Android) i z 4.4 (desktop).
  QgsStyle *style = QgsStyle::defaultStyle();
  if ( style && style->colorRampNames().contains( rampName ) )
    return std::unique_ptr<QgsColorRamp>( style->colorRamp( rampName ) ).release();

  // [WF-RAMPS] the built-in palettes; an unknown name gives Turbo instead of nothing
  if ( QgsColorRamp *builtin = builtinRamp( rampName ) )
    return builtin;
  return builtinRamp( QStringLiteral( "Turbo" ) );
}
'''),
('''  QgsStyle *style = QgsStyle::defaultStyle();
  if ( !style )
    return result;

  const QStringList names = style->colorRampNames();
  for ( const QString &name : names )
    result.append( name );
  return result;
}
''', '''  // [WF-RAMPS] 12.12.2026 — the built-in palettes, then the QGIS style library
  // (empty on the phone) without repeating a name
  const QStringList builtin = builtinRampNames();
  for ( const QString &name : builtin )
    result.append( name );

  QgsStyle *style = QgsStyle::defaultStyle();
  if ( !style )
    return result;

  const QStringList names = style->colorRampNames();
  for ( const QString &name : names )
  {
    if ( !builtin.contains( name ) )
      result.append( name );
  }
  return result;
}
'''),
]

P_EDITS = [
('''  property int currentMarkerShape: -1
''', '''  property int currentMarkerShape: -1
  //! [WF-CATEGORY-SHAPE] 12.12.2026 — marker shapes offered for categories
  //! (Qgis::MarkerShape: 0 square, 4 triangle, 8 circle, 9 cross, 6 star)
  readonly property var markerShapeChoices: [{
      "s": 0,
      "n": qsTr("Kwadrat")
    }, {
      "s": 4,
      "n": qsTr("Trójkąt")
    }, {
      "s": 8,
      "n": qsTr("Koło")
    }, {
      "s": 9,
      "n": qsTr("Krzyż")
    }, {
      "s": 6,
      "n": qsTr("Gwiazda")
    }]

  function markerShapeName(shape) {
    for (let i = 0; i < markerShapeChoices.length; i++)
      if (markerShapeChoices[i].s === shape)
        return markerShapeChoices[i].n;
    return qsTr("Kształt");
  }

  function nextMarkerShape(shape) {
    for (let i = 0; i < markerShapeChoices.length; i++)
      if (markerShapeChoices[i].s === shape)
        return markerShapeChoices[(i + 1) % markerShapeChoices.length].s;
    return markerShapeChoices[0].s;
  }

  function setCategoryShape(categoryIndex, shape) {
    if (!styleTargetLayer)
      return;
    LayerUtils.setCategoryMarkerShape(styleTargetLayer, categoryIndex, shape);
    categoryEntries = LayerUtils.rendererCategories(styleTargetLayer);
    if (styleTargetMapLayer)
      projectInfo.saveLayerStyle(styleTargetMapLayer);
  }
'''),
('''              text: qsTr("Kategorie (%1)").arg(categoryEntries.length)
              font: Theme.strongTipFont
              color: Theme.mainTextColor
            }
''', '''              text: qsTr("Kategorie (%1)").arg(categoryEntries.length)
              font: Theme.strongTipFont
              color: Theme.mainTextColor
            }

            // [WF-CATEGORY-SHAPE] 12.12.2026 (Frontowa, T4: „przy Kategoria nie da
            // się wybrać symbolu”) — one shape for every category of a point layer
            Flow {
              Layout.fillWidth: true
              Layout.leftMargin: 4
              spacing: 6
              visible: rodzajStylu === 0

              Text {
                height: 32
                verticalAlignment: Text.AlignVCenter
                text: qsTr("Kształt wszystkich:")
                font: Theme.tipFont
                color: Theme.mainTextColor
              }

              Repeater {
                model: markerShapeChoices

                delegate: QfButton {
                  required property var modelData
                  text: modelData.n
                  font.pointSize: Theme.tinyFont.pointSize
                  bgcolor: Theme.controlBackgroundAlternateColor
                  color: Theme.mainTextColor
                  onClicked: setCategoryShape(-1, modelData.s)
                }
              }
            }
'''),
('''                  Text {
                    Layout.fillWidth: true
                    text: modelData.label !== "" ? modelData.label : qsTr("(puste)")
''', '''                  // [WF-CATEGORY-SHAPE] the shape of this category; a tap gives the next one
                  QfButton {
                    visible: rodzajStylu === 0
                    Layout.preferredWidth: 84
                    text: markerShapeName(modelData.shape)
                    font.pointSize: Theme.tinyFont.pointSize
                    bgcolor: Theme.controlBackgroundAlternateColor
                    color: Theme.mainTextColor
                    onClicked: setCategoryShape(index, nextMarkerShape(modelData.shape))
                  }

                  Text {
                    Layout.fillWidth: true
                    text: modelData.label !== "" ? modelData.label : qsTr("(puste)")
'''),
]

FILES = [
    ("src/core/utils/qflayerutils.h", "dcf6cc693cbd3f010620dca5584434c9", "H", H_EDITS),
    ("src/core/utils/qflayerutils.cpp", "ea510993f6fcbea45cff268624303474", "C", C_EDITS),
    ("src/gui/qml/QfLayerTreeItemProperties.qml", "864728c335c6466db6c45ae93f49aea3", "P", P_EDITS),
]
MD5_PO = {"H": "55228c90d694b0e2dd932673b3b1e31e", "C": "81731140b19ab5be883c77ec66bd8f66", "P": "801cb68d6cbd2e9dd5a3a66d41a22ff5"}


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
