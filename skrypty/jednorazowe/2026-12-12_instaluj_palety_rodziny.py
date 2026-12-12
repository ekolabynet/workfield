#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — palety z paletteera w rodzinach (jak cpt-city) [WF-RAMPS].

Piotr 19:50: „To wybierz i podziel na rodziny, podobnie jak w QGIS jest
cpt-city.” Palety wyciągnięte z pakietu R paletteer 1.7.1 skryptem
skrypty/jednorazowe/2026-12-12_eksport_palet_paletteer.R na komputerze
Piotra (palety_paletteer.json, md5 de0886e91372515c7908d522da2a62bc,
53 palety w 9 rodzinach, z pakietem źródłowym i licencją z CRAN):
  Tol (khroma, GPL ≥ 3), CARTOColors (rcartocolor, MIT), Crameri (scico,
  MIT), MetBrewer (CC0), Nord (MIT), Teren i woda (grDevices, R).

Wymaga wcześniejszej łatki 2026-12-12_instaluj_palety_ksztalty.py.

Zmiana:
  * src/core/utils/qflayerutils.{h,cpp} — 53 palety wbudowane (kolory
    w kodzie, bez R na telefonie); rodziny: Wszystkie, Nasze — kontrastowe,
    Do kategorii, Ciągłe — viridis, ColorBrewer, dziewięć rodzin z
    paletteera, Biblioteka QGIS (gdy jest, na pulpicie); nowe funkcje
    colorRampFamilies() i colorRampNamesInFamily(rodzina). Palety jakościowe
    (Tol, CARTOColors kategorie, MetBrewer, Nord) jako osobne barwy, reszta
    jako płynne przejście;
  * src/gui/qml/QfLayerTreeItemProperties.qml — nad „Rampa” lista
    „Rodzina”, która zawęża listę palet.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_palety_rodziny.py            # próba
  python3 2026-12-12_instaluj_palety_rodziny.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

H_EDITS = [
('''    static Q_INVOKABLE QVariantList colorRampNames();
''', '''    static Q_INVOKABLE QVariantList colorRampNames();

    /**
     * [WF-RAMPS] 12.12.2026 — families of colour ramps, like cpt-city in QGIS:
     * "Wszystkie" first, then ours, ColorBrewer, the paletteer families and the
     * QGIS style library (when it has ramps).
     */
    static Q_INVOKABLE QVariantList colorRampFamilies();

    //! [WF-RAMPS] the ramp names of one family ("Wszystkie" = colorRampNames())
    static Q_INVOKABLE QVariantList colorRampNamesInFamily( const QString &family );
'''),
]

C_EDITS = [
('''  //! qualitative first (they suit categories), then the gradients, then the rest of ColorBrewer
''', '''  // [WF-RAMPS] 12.12.2026 — palettes chosen from the R package paletteer 1.7.1
  // (Piotr 19:50: „podziel na rodziny, jak cpt-city”), exported on Piotr's
  // computer by skrypty/jednorazowe/2026-12-12_eksport_palet_paletteer.R
  // (palety_paletteer.json, md5 de0886e91372515c7908d522da2a62bc). After each
  // palette: the source R package and its licence on CRAN.
  struct PaletteerRamp
  {
      const char *family;
      const char *name;
      bool qualitative;
      const char *colors[16];
  };

  const PaletteerRamp PALETTEER_RAMPS[] = {
      { "Tol (khroma) — dla daltonistów", "bright", true, { "#4477AA", "#EE6677", "#228833", "#CCBB44", "#66CCEE", "#AA3377", "#BBBBBB" } }, // khroma, GPL (>= 3)
      { "Tol (khroma) — dla daltonistów", "vibrant", true, { "#EE7733", "#0077BB", "#33BBEE", "#EE3377", "#CC3311", "#009988", "#BBBBBB" } }, // khroma, GPL (>= 3)
      { "Tol (khroma) — dla daltonistów", "muted", true, { "#CC6677", "#332288", "#DDCC77", "#117733", "#88CCEE", "#882255", "#44AA99", "#999933", "#AA4499" } }, // khroma, GPL (>= 3)
      { "Tol (khroma) — dla daltonistów", "light", true, { "#77AADD", "#EE8866", "#EEDD88", "#FFAABB", "#99DDFF", "#44BB99", "#BBCC33", "#AAAA00", "#DDDDDD" } }, // khroma, GPL (>= 3)
      { "Tol (khroma) — dla daltonistów", "highcontrast", true, { "#004488", "#DDAA33", "#BB5566" } }, // khroma, GPL (>= 3)
      { "CARTOColors — kategorie", "Bold", true, { "#7F3C8D", "#11A579", "#3969AC", "#F2B701", "#E73F74", "#80BA5A", "#E68310", "#008695", "#CF1C90", "#F97B72", "#4B4B8F", "#A5AA99" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — kategorie", "Prism", true, { "#5F4690", "#1D6996", "#38A6A5", "#0F8554", "#73AF48", "#EDAD08", "#E17C05", "#CC503E", "#94346E", "#6F4070", "#994E95", "#666666" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — kategorie", "Safe", true, { "#88CCEE", "#CC6677", "#DDCC77", "#117733", "#332288", "#AA4499", "#44AA99", "#999933", "#882255", "#661100", "#6699CC", "#888888" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — kategorie", "Vivid", true, { "#E58606", "#5D69B1", "#52BCA3", "#99C945", "#CC61B0", "#24796C", "#DAA51B", "#2F8AC4", "#764E9F", "#ED645A", "#CC3A8E", "#A5AA99" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — kategorie", "Pastel", true, { "#66C5CC", "#F6CF71", "#F89C74", "#DCB0F2", "#87C55F", "#9EB9F3", "#FE88B1", "#C9DB74", "#8BE0A4", "#B497E7", "#D3B484", "#B3B3B3" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — kategorie", "Antique", true, { "#855C75", "#D9AF6B", "#AF6458", "#736F4C", "#526A83", "#625377", "#68855C", "#9C9C5E", "#A06177", "#8C785D", "#467378", "#7C7C7C" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — sekwencyjne", "Teal", false, { "#D1EEEA", "#A8DBD9", "#85C4C9", "#68ABB8", "#4F90A6", "#3B738F", "#2A5674" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — sekwencyjne", "Emrld", false, { "#D3F2A3", "#97E196", "#6CC08B", "#4C9B82", "#217A79", "#105965", "#074050" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — sekwencyjne", "BluYl", false, { "#F7FEAE", "#B7E6A5", "#7CCBA2", "#46AEA0", "#089099", "#00718B", "#045275" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — sekwencyjne", "Sunset", false, { "#F3E79B", "#FAC484", "#F8A07E", "#EB7F86", "#CE6693", "#A059A0", "#5C53A5" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — sekwencyjne", "Peach", false, { "#FDE0C5", "#FACBA6", "#F8B58B", "#F59E72", "#F2855D", "#EF6A4C", "#EB4A40" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — sekwencyjne", "BurgYl", false, { "#FBE6C5", "#F5BA98", "#EE8A82", "#DC7176", "#C8586C", "#9C3F5D", "#70284A" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — rozbieżne", "Earth", false, { "#A16928", "#BD925A", "#D6BD8D", "#EDEAC2", "#B5C8B8", "#79A7AC", "#2887A1" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — rozbieżne", "Geyser", false, { "#008080", "#70A494", "#B4C8A8", "#F6EDBD", "#EDBB8A", "#DE8A5A", "#CA562C" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — rozbieżne", "Temps", false, { "#009392", "#39B185", "#9CCB86", "#E9E29C", "#EEB479", "#E88471", "#CF597E" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — rozbieżne", "TealRose", false, { "#009392", "#72AAA1", "#B1C7B3", "#F1EAC8", "#E5B9AD", "#D98994", "#D0587E" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — rozbieżne", "Fall", false, { "#3D5941", "#778868", "#B5B991", "#F6EDBD", "#EDBB8A", "#DE8A5A", "#CA562C" } }, // rcartocolor, MIT + file LICENSE
      { "CARTOColors — rozbieżne", "ArmyRose", false, { "#798234", "#A3AD62", "#D0D3A2", "#FDFBE4", "#F0C6C3", "#DF91A3", "#D46780" } }, // rcartocolor, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "batlow", false, { "#001959", "#0F3C5F", "#185461", "#30685B", "#577646", "#818231", "#B28D2E", "#E09651", "#FAA588", "#FDB8C1", "#F9CCF9" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "hawaii", false, { "#8C0172", "#90275A", "#944046", "#985935", "#9B7424", "#9B951B", "#8EB63B", "#77CB70", "#61DCA9", "#70EBDF", "#B2F2FD" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "imola", false, { "#1933B2", "#2244AA", "#2C54A0", "#346598", "#41738B", "#53857E", "#6A9D78", "#83B672", "#9FD26B", "#C8EB67", "#FFFF66" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "bamako", false, { "#003A46", "#0C4240", "#1A4C37", "#2E582A", "#46671B", "#61790A", "#808700", "#A3930D", "#C5AD39", "#E4CA74", "#FFE5AC" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "lapaz", false, { "#190C64", "#212A78", "#27468B", "#315E98", "#4177A1", "#5B8BA2", "#7B9A9E", "#A0A695", "#CAB79D", "#F1D5C4", "#FEF2F2" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "oslo", false, { "#000000", "#0C1926", "#122C47", "#1A446D", "#2C5D96", "#4F7ABB", "#7393C9", "#92A6C9", "#B2BBCC", "#D7D9DD", "#FFFFFF" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "davos", false, { "#00054A", "#0F286D", "#224A8C", "#3A679B", "#537D9B", "#6B8D93", "#849E88", "#A4B689", "#D3DAA7", "#F4F4D6", "#FEFEFE" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — naukowe", "lajolla", false, { "#191900", "#30210D", "#512C1E", "#7D3B35", "#B24846", "#D85F4D", "#E37F50", "#E99D53", "#F0BD57", "#F8E283", "#FFFECB" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — rozbieżne", "roma", false, { "#7E1700", "#974D13", "#AC7726", "#C1A443", "#D2D384", "#C0E9C2", "#88D9D7", "#4BB2CE", "#2C87BE", "#1E5FAC", "#023198" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — rozbieżne", "vik", false, { "#001260", "#01397A", "#116496", "#5596B7", "#A6C9D9", "#EBE5E0", "#E0B89F", "#CC875F", "#B75926", "#862206", "#590007" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — rozbieżne", "berlin", false, { "#9EB0FF", "#60A5DF", "#327FA5", "#1F5169", "#112632", "#180B09", "#371000", "#5F1F0A", "#964A35", "#C87970", "#FFACAC" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — rozbieżne", "broc", false, { "#2C194C", "#273F73", "#3F6B99", "#7697B7", "#B2C5D7", "#EAEDEB", "#DCDAB8", "#B5B57A", "#80804C", "#505023", "#262600" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — rozbieżne", "cork", false, { "#2C194C", "#284074", "#3D6B98", "#6F92B3", "#ACC0D3", "#E5ECEC", "#B7CEB7", "#79A678", "#438041", "#195715", "#0E2802" } }, // scico, MIT + file LICENSE
      { "Crameri (scico) — rozbieżne", "bam", false, { "#65014B", "#99377F", "#C064A9", "#DD9BCB", "#F0D1E7", "#F5F0F0", "#E1ECD1", "#ACCC87", "#709E4B", "#407726", "#0C4C00" } }, // scico, MIT + file LICENSE
      { "MetBrewer — malarstwo", "Hiroshige", true, { "#E76254", "#EF8A47", "#F7AA58", "#FFD06F", "#FFE6B7", "#AADCE0", "#72BCD5", "#528FAD", "#376795", "#1E466E" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Hokusai1", true, { "#6D2F20", "#B75347", "#DF7E66", "#E09351", "#EDC775", "#94B594", "#224B5E" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Hokusai3", true, { "#D8D97A", "#95C36E", "#74C8C3", "#5A97C1", "#295384", "#0A2E57" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Cassatt2", true, { "#2D223C", "#574571", "#90719F", "#B695BC", "#DEC5DA", "#C1D1AA", "#7FA074", "#466C4B", "#2C4B27", "#0E2810" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Johnson", true, { "#A00E00", "#D04E00", "#F6C200", "#0086A8", "#132B69" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Archambault", true, { "#88A0DC", "#381A61", "#7C4B73", "#ED968C", "#AB3329", "#E78429", "#F9D14A" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Renoir", true, { "#17154F", "#2F357C", "#6C5D9E", "#9D9CD5", "#B0799A", "#F6B3B0", "#E48171", "#BF3729", "#E69B00", "#F5BB50", "#ADA43B", "#355828" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "VanGogh2", true, { "#BD3106", "#D9700E", "#E9A00E", "#EEBE04", "#5B7314", "#C3D6CE", "#89A6BB", "#454B87" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Signac", true, { "#FBE183", "#F4C40F", "#FE9B00", "#D8443C", "#9B3441", "#DE597C", "#E87B89", "#E6A2A6", "#AA7AA1", "#9F5691", "#633372", "#1F6E9C", "#2B9B81", "#92C051" } }, // MetBrewer, CC0
      { "MetBrewer — malarstwo", "Egypt", true, { "#DD5129", "#0F7BA2", "#43B284", "#FAB255" } }, // MetBrewer, CC0
      { "Nord — stonowane", "aurora", true, { "#BF616A", "#D08770", "#EBCB8B", "#A3BE8C", "#B48EAD" } }, // nord, MIT + file LICENSE
      { "Nord — stonowane", "frost", true, { "#8FBCBB", "#88C0D0", "#81A1C1", "#5E81AC" } }, // nord, MIT + file LICENSE
      { "Nord — stonowane", "polarnight", true, { "#2E3440", "#3B4252", "#434C5E", "#4C566A" } }, // nord, MIT + file LICENSE
      { "Nord — stonowane", "snowstorm", true, { "#D8DEE9", "#E5E9F0", "#ECEFF4" } }, // nord, MIT + file LICENSE
      { "Teren i woda", "terrain.colors", false, { "#00A600", "#2DB600", "#63C600", "#A0D600", "#E6E600", "#E8C727", "#EAB64E", "#ECB176", "#EEB99F", "#F0CFC8", "#F2F2F2" } }, // grDevices, R (grDevices)
      { "Teren i woda", "topo.colors", false, { "#4C00FF", "#0000FF", "#004CFF", "#0099FF", "#00E5FF", "#00FF4D", "#4DFF00", "#E6FF00", "#FFFF00", "#FFDE59", "#FFE0B3" } }, // grDevices, R (grDevices)
  };

  const PaletteerRamp *paletteerRamp( const QString &name )
  {
    for ( const PaletteerRamp &ramp : PALETTEER_RAMPS )
    {
      if ( name == QString::fromUtf8( ramp.name ) )
        return &ramp;
    }
    return nullptr;
  }

  //! qualitative first (they suit categories), then the gradients, then the rest of ColorBrewer
'''),
('''    for ( const QString &name : brewer )
    {
      if ( !names.contains( name ) )
        names << name;
    }
    return names;
  }
''', '''    for ( const QString &name : brewer )
    {
      if ( !names.contains( name ) )
        names << name;
    }
    // [WF-RAMPS] the paletteer families
    for ( const PaletteerRamp &ramp : PALETTEER_RAMPS )
    {
      const QString name = QString::fromUtf8( ramp.name );
      if ( !names.contains( name ) )
        names << name;
    }
    return names;
  }
'''),
('''  QgsColorRamp *builtinRamp( const QString &name )
  {
''', '''  QgsColorRamp *builtinRamp( const QString &name )
  {
    // [WF-RAMPS] paletteer: separate colours for the qualitative ones, a smooth
    // gradient through the colours for the rest
    if ( const PaletteerRamp *ramp = paletteerRamp( name ) )
    {
      QList<QColor> colors;
      for ( int i = 0; i < 16 && ramp->colors[i]; ++i )
        colors << QColor( QString::fromLatin1( ramp->colors[i] ) );
      if ( ramp->qualitative || colors.size() < 2 )
        return new QgsPresetSchemeColorRamp( colors );
      QgsGradientStopsList stops;
      for ( int i = 1; i < colors.size() - 1; ++i )
        stops << QgsGradientStop( static_cast<double>( i ) / ( colors.size() - 1 ), colors.at( i ) );
      return new QgsGradientColorRamp( colors.first(), colors.last(), false, stops );
    }

'''),
('''    if ( !builtin.contains( name ) )
      result.append( name );
  }
  return result;
}
''', '''    if ( !builtin.contains( name ) )
      result.append( name );
  }
  return result;
}

// [WF-RAMPS] 12.12.2026 — families of ramps (Piotr: „jak cpt-city w QGIS”)
QVariantList QfLayerUtils::colorRampFamilies()
{
  QVariantList result;
  result << QStringLiteral( "Wszystkie" ) << QStringLiteral( "Nasze — kontrastowe" ) << QStringLiteral( "Do kategorii" ) << QStringLiteral( "Ciągłe — viridis" ) << QStringLiteral( "ColorBrewer" );
  for ( const PaletteerRamp &ramp : PALETTEER_RAMPS )
  {
    const QString family = QString::fromUtf8( ramp.family );
    if ( !result.contains( family ) )
      result << family;
  }
  QgsStyle *style = QgsStyle::defaultStyle();
  if ( style && !style->colorRampNames().isEmpty() )
    result << QStringLiteral( "Biblioteka QGIS" );
  return result;
}

QVariantList QfLayerUtils::colorRampNamesInFamily( const QString &family )
{
  QVariantList result;
  if ( family == QStringLiteral( "Nasze — kontrastowe" ) )
  {
    result << RAMPA_ZLOTY_KAT << RAMPA_LOSOWA_KONTRAST << RAMPA_LOSOWA;
  }
  else if ( family == QStringLiteral( "Do kategorii" ) )
  {
    for ( const QString &name : builtinQualitativeRamps() )
      result << name;
    const QStringList brewer = QgsColorBrewerColorRamp::listSchemeNames();
    for ( const QString &name : { QStringLiteral( "Set1" ), QStringLiteral( "Set2" ), QStringLiteral( "Set3" ), QStringLiteral( "Paired" ), QStringLiteral( "Dark2" ), QStringLiteral( "Accent" ), QStringLiteral( "Pastel1" ), QStringLiteral( "Pastel2" ) } )
    {
      if ( brewer.contains( name ) )
        result << name;
    }
  }
  else if ( family == QStringLiteral( "Ciągłe — viridis" ) )
  {
    for ( const QString &name : builtinGradientRamps() )
      result << name;
  }
  else if ( family == QStringLiteral( "ColorBrewer" ) )
  {
    for ( const QString &name : QgsColorBrewerColorRamp::listSchemeNames() )
      result << name;
  }
  else if ( family == QStringLiteral( "Biblioteka QGIS" ) )
  {
    QgsStyle *style = QgsStyle::defaultStyle();
    if ( style )
    {
      for ( const QString &name : style->colorRampNames() )
        result << name;
    }
  }
  else
  {
    for ( const PaletteerRamp &ramp : PALETTEER_RAMPS )
    {
      if ( family == QString::fromUtf8( ramp.family ) )
        result << QString::fromUtf8( ramp.name );
    }
  }
  if ( result.isEmpty() )
    return colorRampNames();
  return result;
}
'''),
]

P_EDITS = [
('''  property string pendingRamp: "Turbo"
''', '''  property string pendingRamp: "Turbo"
  //! [WF-RAMPS] 12.12.2026 — the family that narrows the ramp list (like cpt-city)
  property string rampFamily: "Wszystkie"
'''),
('''            // WorkField 19.08.2026: wybor rampy kolorow. Rampa jest AUTOMATEM —
''', '''            // [WF-RAMPS] 12.12.2026 (Piotr 19:50: „podziel na rodziny, jak cpt-city”)
            RowLayout {
              Layout.fillWidth: true
              Layout.leftMargin: 8
              Layout.rightMargin: 8
              spacing: 6
              visible: trybWidoku === "categorized" || trybWidoku === "graduated"

              Text {
                Layout.preferredWidth: 52
                text: qsTr("Rodzina")
                font: Theme.defaultFont
                color: Theme.mainTextColor
              }

              ComboBox {
                id: rampFamilyCombo
                Layout.fillWidth: true
                font: Theme.defaultFont
                model: LayerUtils.colorRampFamilies()
                currentIndex: Math.max(0, model.indexOf(rampFamily))
                onActivated: rampFamily = currentText
              }
            }

            // WorkField 19.08.2026: wybor rampy kolorow. Rampa jest AUTOMATEM —
'''),
('''                            model: LayerUtils.colorRampNames()
''', '''                            model: LayerUtils.colorRampNamesInFamily(rampFamily)
'''),
]

FILES = [
    ("src/core/utils/qflayerutils.h", "55228c90d694b0e2dd932673b3b1e31e", "H", H_EDITS),
    ("src/core/utils/qflayerutils.cpp", "81731140b19ab5be883c77ec66bd8f66", "C", C_EDITS),
    ("src/gui/qml/QfLayerTreeItemProperties.qml", "801cb68d6cbd2e9dd5a3a66d41a22ff5", "P", P_EDITS),
]
MD5_PO = {"H": "a08e8cff1037ba55b1078a920b9c6cab", "C": "17505fdcae6c5aacc788b4fcf77ed085", "P": "2efb8863e7c14c3301c19f4ab41dc128"}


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
