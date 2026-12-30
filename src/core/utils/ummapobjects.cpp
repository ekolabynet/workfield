/***************************************************************************
  ummapobjects.cpp - UmMapObjects

 ---------------------
 WorkFieldGIS 30.12.2026 [WF-UM-OBJECTS] — patrz ummapobjects.h.
 ***************************************************************************/

#include "ummapobjects.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonValue>
#include <QLocale>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <QUrlQuery>
#include <algorithm>
#include <cmath>
#include <tuple>
#include <memory>

#include <qgscoordinatereferencesystem.h>
#include <qgscoordinatetransform.h>
#include <qgsexception.h>
#include <qgsfeature.h>
#include <qgsfields.h>
#include <qgsfillsymbol.h>
#include <qgsfillsymbollayer.h>
#include <qgslayermetadata.h>
#include <qgslayertree.h>
#include <qgslayertreegroup.h>
#include <qgslinesymbol.h>
#include <qgsmarkersymbollayer.h>
#include <qgscategorizedsymbolrenderer.h>
#include <qgspallabeling.h>
#include <qgsproperty.h>
#include <qgstextbuffersettings.h>
#include <qgstextformat.h>
#include <qgsvectorlayerlabeling.h>
#include <qgsmarkersymbol.h>
#include <qgsnetworkaccessmanager.h>
#include <qgsproject.h>
#include <qgssinglesymbolrenderer.h>
#include <qgsvectorfilewriter.h>
#include <qgsvectorlayer.h>
#include <qgswkbtypes.h>

// QGIS 3.38 zmienił typ pola na QMetaType; WorkField buduje z 4.2 i 4.4, test w kontenerze — z 3.34.
#if _QGIS_VERSION_INT >= 33800
#define WF_UM_TYPE_STRING QMetaType::QString
#define WF_UM_TYPE_INT QMetaType::Int
#else
#define WF_UM_TYPE_STRING QVariant::String
#define WF_UM_TYPE_INT QVariant::Int
#endif

namespace
{
  const QString kBase = QStringLiteral( "https://mapa.um.warszawa.pl" );
  const QString kDataserver = QStringLiteral( "https://mapa.um.warszawa.pl/mapviewer/dataserver/DANE_WAWA" );
  // Mapa „Elementy mapy zasadniczej” portalu (Urban zasadnicza_um.MAP_ZASADNICZA)
  const QString kMapZasadnicza = QStringLiteral( "https://mapa.um.warszawa.pl/mapa/f0e244d2-0c08-4054-a3d8-93a8f09a090b" );
  // Te same nagłówki co Urban um_dataserver.HEADERS: z tym Referer odpowiadała też mapa zasadnicza (08.11.2026)
  const QByteArray kReferer = QByteArrayLiteral( "https://mapa.um.warszawa.pl/mapa/02d55473-1130-4ee4-afd5-61ad9cddf8c4" );
  const QString kTermsUrl = QStringLiteral( "https://mapa.um.warszawa.pl/strony/Warunki-ponownego-wykorzystania-informacji-publicznej" );
  const QString kTermsEmail = QStringLiteral( "BG-informacjapubliczna@um.warszawa.pl" );
  const QString kTermsVersion = QStringLiteral( "2026-11-11" ); // odczytanie warunków Urzędu (Urban terms.TERMS_VERSION)
  const QString kPromptVersion = QStringLiteral( "2026-12-30" ); // tekst do przyjęcia w aplikacji (z GESUT i gestorami)
  const QString kEpsg = QStringLiteral( "EPSG:2178" );

  // Urban terms.PREVIEW_MAX_KM2: zapis małego obszaru podglądu to nieistotna część bazy
  constexpr double kMaxKm2 = 1.0;
  constexpr double kTile = 250.0;   // Urban zasadnicza_um.TILE
  constexpr int kSplitAt = 1000;    // kafel tak pełny mógł zostać ucięty przez serwer -> 4 mniejsze
  constexpr int kMaxDepth = 4;
  constexpr int kPauseMs = 150;     // Urban um_dataserver.PAUSE
  constexpr int kTimeoutMs = 30000;

  // Warszawa z zapasem, EPSG:2178 — portal nie ma danych poza miastem
  const QgsRectangle kWarsaw( 7477000.0, 5763000.0, 7527000.0, 5813000.0 );

  // Wpis = jedna pozycja do zaznaczenia: zbiór, klucz, nazwa, [(element, temat serwera)]
  // (Urban zasadnicza_um.SETS: BDOT500, GESUT — jeden temat; gestorzy — kilka tematów na sieć)
  struct EntryDef
  {
      QString set;
      QString key;
      QString label;
      QList<QPair<QString, QString>> elements;
  };

  const QVector<EntryDef> &entries()
  {
    static const QVector<EntryDef> list = [] {
      QVector<EntryDef> out;
      auto e = [&out]( const char *set, const char *key, const char *label, std::initializer_list<std::pair<const char *, const char *>> elements ) {
        EntryDef d { QString::fromUtf8( set ), QString::fromUtf8( key ), QString::fromUtf8( label ), {} };
        for ( const auto &el : elements )
          d.elements << qMakePair( QString::fromUtf8( el.first ), QString::fromUtf8( el.second ) );
        out << d;
      };
      // Urban zasadnicza_um.BDOT500
      e( "bdot500", "komunikacja", "Komunikacja (jezdnie, chodniki)", { { "", "NMZ_ZGIK_BDOT500_KOMUNIKACJA" } } );
      e( "bdot500", "tory", "Tory", { { "", "NMZ_ZGIK_TORY_CLIP" } } );
      e( "bdot500", "ogrodzenia", "Ogrodzenia", { { "", "NMZ_ZGIK_BDOT500_OGRODZENIA" } } );
      e( "bdot500", "zagospodarowanie", "Trawniki, drzewa, zadrzewienia", { { "", "NMZ_ZGIK_BDOT500_ZAGOSPODAROWANIE" } } );
      e( "bdot500", "wody", "Wody", { { "", "NMZ_ZGIK_BDOT500_WODY" } } );
      e( "bdot500", "budowle", "Części budynków, budowle", { { "", "NMZ_ZGIK_BDOT500_BUDYNKI" } } );
      // Urban zasadnicza_um.GESUT i OWNERS
  e( "gesut", "wodociagowa", "Sieć wodociągowa", { { "", "NMZ_ZGIK_WODA_CLIP_N" } } );
      e( "gesut", "kanalizacyjna", "Sieć kanalizacyjna", { { "", "NMZ_ZGIK_KANALIZACJA_CLIP_N" } } );
      e( "gesut", "elektroenergetyczna", "Sieć elektroenergetyczna", { { "", "NMZ_ZGIK_ENERGIA_CLIP_N" } } );
      e( "gesut", "gazowa", "Sieć gazowa", { { "", "NMZ_ZGIK_GAZ_CLIP_N" } } );
      e( "gesut", "cieplownicza", "Sieć ciepłownicza", { { "", "NMZ_ZGIK_CO_CLIP_N" } } );
      e( "gesut", "telekomunikacyjna", "Sieć telekomunikacyjna", { { "", "NMZ_ZGIK_TELEFON_CLIP_N" } } );
      e( "gesut", "specjalna", "Sieć specjalna", { { "", "NMZ_ZGIK_SPECJALNA_CLIP_N" } } );
      e( "gesut", "niezidentyfikowana", "Sieć niezidentyfikowana", { { "", "NMZ_ZGIK_NIEZIDENTYF_CLIP_N" } } );
      e( "gesut", "urzadzenia", "Inne urządzenia towarzyszące", { { "", "NMZ_ZGIK_EL_UZBR_CLIP_N" } } );
      e( "gesut", "projektowane", "Projektowane sieci (uzgodnienia)", { { "", "NMZ_ZGIK_ZUD_CLIP" } } );
      e( "gestorzy", "mpwik_woda", "MPWiK: wodociągi", { { "przewody_magistralne", "SMAPA_WODOCIAGI_MAGISTRALA_GESTOR_OKNO" }, { "przewody_rozdzielcze", "SMAPA_WODOCIAGI_ODC_ROZD_GESTOR_OKNO" }, { "hydranty", "SMAPA_WODOCIAGI_HYDRANT_GESTOR" }, { "zasuwy", "SMAPA_WODOCIAGI_ZASUWA_GESTOR" }, { "odpowietrzniki", "SMAPA_WODOCIAGI_ODPOWIETRZNIK_GESTOR" }, { "studnie", "SMAPA_WODOCIAGI_STUDNIA_WODOCIAGOWA_GESTOR" }, { "komory", "SMAPA_WODOCIAGI_KOMORA_WODOCIAGOWA_GESTOR" } } );
      e( "gestorzy", "mpwik_kanalizacja", "MPWiK: kanalizacja", { { "kanaly", "SMAPA_MPWIK_K_PRZEWOD_GESTOR_OKNO" }, { "przykanaliki", "SMAPA_MPWIK_K_PRZYKANALIK_GESTOR_OKNO" }, { "studnie", "SMAPA_MPWIK_K_STUDNIA_GESTOR" }, { "wpusty", "SMAPA_MPWIK_K_WPUST_GESTOR" }, { "komory", "SMAPA_MPWIK_K_KOMORA_GESTOR" }, { "pompownie", "SMAPA_MPWIK_K_POMPOWNIA_GESTOR" }, { "zasuwy", "SMAPA_MPWIK_K_ZASUWA_GESTOR" }, { "odpowietrzniki", "SMAPA_MPWIK_K_ODPOW_GESTOR" } } );
      e( "gestorzy", "psg_gaz", "PSG: gazociągi", { { "gazociagi", "SMAPA_PSG_GAZOCIAGI_GESTOR_OKNO" }, { "przylacza", "SMAPA_PSG_PRZYLACZA_GAZOWE_GESTOR_OKNO" } } );
      e( "gestorzy", "veolia_cieplo", "Veolia: ciepłownictwo", { { "odcinki", "SMAPA_VEOLIA_ODCINKI_GESTOR_OKNO" }, { "kanaly", "SMAPA_VEOLIA_KANALY_CIEPL_GESTOR" }, { "komory", "SMAPA_VEOLIA_KOMORY_GESTOR" }, { "armatura", "SMAPA_VEOLIA_ARMATURA_GESTOR" }, { "wezly", "SMAPA_VEOLIA_WEZLY_GESTOR" }, { "rozdzielnie", "SMAPA_VEOLIA_ROZDZIELNIE_GESTOR" }, { "obrysy", "SMAPA_VEOLIA_OBRYSY_GESTOR" } } );
      e( "gestorzy", "veolia_teletechnika", "Veolia: teletechnika", { { "kanaly", "SMAPA_VEOLIA_KANALY_TELETECH_GESTOR" }, { "kable", "SMAPA_VEOLIA_KABLE_OPTYCZNE_GESTOR" }, { "laczniki", "SMAPA_VEOLIA_LACZNIKI_KABLI_OPT_GESTOR" } } );
      e( "gestorzy", "stoen_energia", "Stoen (RWE): energia, schemat", { { "linie_n", "SMAPA_RWE_LINIA_SCHEMAT_N_GESTOR_OKNO" }, { "linie_s", "SMAPA_RWE_LINIA_SCHEMAT_S_GESTOR_OKNO" }, { "linie_w", "SMAPA_RWE_LINIA_SCHEMAT_W_GESTOR_OKNO" }, { "mufy", "SMAPA_RWE_MUFA_SCHEMAT_GESTOR" }, { "slupy", "SMAPA_RWE_SLUP_GESTOR" }, { "stacje", "SMAPA_RWE_STACJA_GESTOR" }, { "zlacza", "SMAPA_RWE_ZLACZE_GESTOR" } } );
      return out;
    }();
    return list;
  }

  // Tematy serwera, które 08.11.2026 odpowiedziały z obiektami (Urban SEEN_WITH_OBJECTS); reszta „niesprawdzone”
  bool seenWithObjects( const QString &theme )
  {
    static const QSet<QString> seen {
      QStringLiteral( "NMZ_ZGIK_BDOT500_BUDYNKI" ),
      QStringLiteral( "NMZ_ZGIK_BDOT500_KOMUNIKACJA" ),
      QStringLiteral( "NMZ_ZGIK_BDOT500_OGRODZENIA" ),
      QStringLiteral( "NMZ_ZGIK_BDOT500_WODY" ),
      QStringLiteral( "NMZ_ZGIK_BDOT500_ZAGOSPODAROWANIE" ),
      QStringLiteral( "NMZ_ZGIK_CO_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_EL_UZBR_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_ENERGIA_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_GAZ_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_KANALIZACJA_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_NIEZIDENTYF_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_TELEFON_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_WODA_CLIP_N" ),
      QStringLiteral( "NMZ_ZGIK_ZUD_CLIP" ),
      QStringLiteral( "SMAPA_MPWIK_K_PRZEWOD_GESTOR_OKNO" ),
      QStringLiteral( "SMAPA_MPWIK_K_PRZYKANALIK_GESTOR_OKNO" ),
      QStringLiteral( "SMAPA_PSG_GAZOCIAGI_GESTOR_OKNO" ),
      QStringLiteral( "SMAPA_PSG_PRZYLACZA_GAZOWE_GESTOR_OKNO" ),
      QStringLiteral( "SMAPA_VEOLIA_KANALY_CIEPL_GESTOR" ),
      QStringLiteral( "SMAPA_VEOLIA_KANALY_TELETECH_GESTOR" ),
      QStringLiteral( "SMAPA_WODOCIAGI_HYDRANT_GESTOR" ),
      QStringLiteral( "SMAPA_WODOCIAGI_MAGISTRALA_GESTOR_OKNO" ),
      QStringLiteral( "SMAPA_WODOCIAGI_ODC_ROZD_GESTOR_OKNO" ),
      QStringLiteral( "SMAPA_WODOCIAGI_ODPOWIETRZNIK_GESTOR" ),
      QStringLiteral( "SMAPA_WODOCIAGI_STUDNIA_WODOCIAGOWA_GESTOR" ),
      QStringLiteral( "SMAPA_WODOCIAGI_ZASUWA_GESTOR" )
    };
    return seen.contains( theme );
  }

  QString setTitle( const QString &set )
  {
    if ( set == QLatin1String( "gesut" ) )
      return QStringLiteral( "GESUT" );
    if ( set == QLatin1String( "gestorzy" ) )
      return QObject::tr( "Gestorzy" );
    return QStringLiteral( "BDOT500" );
  }

  // Urban zasadnicza_um.OWNER_NAMES, OWNERS_NOTE
  QString ownerName( const QString &key )
  {
    const QString prefix = key.section( QLatin1Char( '_' ), 0, 0 );
    if ( prefix == QLatin1String( "mpwik" ) )
      return QStringLiteral( "MPWiK w m.st. Warszawie" );
    if ( prefix == QLatin1String( "psg" ) )
      return QStringLiteral( "Polska Spółka Gazownictwa" );
    if ( prefix == QLatin1String( "veolia" ) )
      return QStringLiteral( "Veolia" );
    if ( prefix == QLatin1String( "stoen" ) )
      return QStringLiteral( "Stoen Operator" );
    return QString();
  }

  QString ownersNote()
  {
    return QObject::tr( "dane gestorów sieci pokazywane przez portal (warunki UM, pkt 2c: dane podmiotów niepublicznych); "
                        "korzystanie z zastrzeżeniem praw gestorów (pkt 4c); przed przekazaniem plików dalej — zapytaj "
                        "gestora albo Biuro Geodezji i Katastru" );
  }

  // Formy bbox (Urban um_dataserver.BBOX_VARIANTS, tylko GET): 08.11.2026 serwer przyjął
  // przecinki z jednym miejscem po przecinku, dwukropki odrzucił — przecinki pierwsze.
  struct BboxForm
  {
      int decimals;
      char separator;
      const char *label;
  };
  const BboxForm kForms[] = {
    { 1, ',', "1 miejsce po przecinku, przecinki (sprawdzone 08.11.2026)" },
    { 1, ':', "1 miejsce po przecinku, dwukropki" },
    { 0, ',', "współrzędne całkowite, przecinki" },
    { 0, ':', "współrzędne całkowite, dwukropki" },
  };
  constexpr int kFormCount = int( sizeof( kForms ) / sizeof( kForms[0] ) );

  QString bboxText( const QgsRectangle &box, const BboxForm &form )
  {
    const QString sep( QChar( form.separator ) );
    if ( form.decimals == 0 )
      return QStringList { QString::number( std::floor( box.xMinimum() ), 'f', 0 ), QString::number( std::floor( box.yMinimum() ), 'f', 0 ),
                           QString::number( std::ceil( box.xMaximum() ), 'f', 0 ), QString::number( std::ceil( box.yMaximum() ), 'f', 0 ) }
        .join( sep );
    return QStringList { QString::number( box.xMinimum(), 'f', form.decimals ), QString::number( box.yMinimum(), 'f', form.decimals ),
                         QString::number( box.xMaximum(), 'f', form.decimals ), QString::number( box.yMaximum(), 'f', form.decimals ) }
      .join( sep );
  }

  // [x1, y1, x2, y2, …] albo [[x1, y1], …] -> punkty; false przy nieparzystej liczbie
  bool toPoints( const QJsonArray &array, QgsPolylineXY &points )
  {
    points.clear();
    if ( array.isEmpty() )
      return false;
    if ( array.at( 0 ).isArray() )
    {
      for ( const QJsonValue &v : array )
      {
        const QJsonArray p = v.toArray();
        if ( p.size() < 2 )
          return false;
        points << QgsPointXY( p.at( 0 ).toDouble(), p.at( 1 ).toDouble() );
      }
      return true;
    }
    if ( array.size() % 2 )
      return false;
    for ( int i = 0; i + 1 < array.size(); i += 2 )
      points << QgsPointXY( array.at( i ).toDouble(), array.at( i + 1 ).toDouble() );
    return true;
  }

  bool toRing( const QJsonArray &array, QgsPolylineXY &ring )
  {
    if ( !toPoints( array, ring ) || ring.size() < 3 )
      return false;
    if ( ring.first() != ring.last() )
      ring << ring.first();
    return true;
  }

  // Serwer mógłby podać punkt jako N,E — zamiana jak w Urbanie (_swap_point)
  QgsPointXY swappedIfNeeded( double a, double b )
  {
    if ( a > 5.7e6 && a < 5.9e6 && b > 7.4e6 && b < 7.6e6 )
      return QgsPointXY( b, a );
    return QgsPointXY( a, b );
  }

  QString slug( const QString &text )
  {
    QString s = text;
    s.replace( QChar( 0x0142 ), QLatin1Char( 'l' ) ).replace( QChar( 0x0141 ), QLatin1Char( 'L' ) );
    s = s.normalized( QString::NormalizationForm_KD );
    QString ascii;
    for ( const QChar c : std::as_const( s ) )
      if ( c.category() != QChar::Mark_NonSpacing )
        ascii += c;
    ascii = ascii.toLower();
    ascii.replace( QRegularExpression( QStringLiteral( "[^a-z0-9]+" ) ), QStringLiteral( "_" ) );
    while ( ascii.startsWith( QLatin1Char( '_' ) ) )
      ascii.remove( 0, 1 );
    while ( ascii.endsWith( QLatin1Char( '_' ) ) )
      ascii.chop( 1 );
    return ascii.left( 40 );
  }

  // Kolejność kolumn jak w Urbanie (zasadnicza_um.COLUMNS); w pliku tylko te, które mają wartości
  const QStringList &preferredColumns()
  {
    static const QStringList columns { QStringLiteral( "TYP" ), QStringLiteral( "KOD" ), QStringLiteral( "obiekt" ), QStringLiteral( "srednica" ), QStringLiteral( "material" ),
                                       QStringLiteral( "rodzaj_sieci" ), QStringLiteral( "wlasnosc" ), QStringLiteral( "profil" ), QStringLiteral( "STATUS" ), QStringLiteral( "siec" ),
                                       QStringLiteral( "etykieta" ), QStringLiteral( "id_serwera" ), QStringLiteral( "warstwa_um" ) };
    return columns;
  }

  QString kindOfLayer( const QString &layerName )
  {
    return layerName.section( QLatin1Char( '_' ), -1 );
  }

  Qgis::WkbType wkbOfKind( const QString &kind )
  {
    if ( kind == QLatin1String( "punkty" ) )
      return Qgis::WkbType::MultiPoint;
    if ( kind == QLatin1String( "linie" ) )
      return Qgis::WkbType::MultiLineString;
    return Qgis::WkbType::MultiPolygon;
  }

  QString kindLabel( const QString &kind )
  {
    if ( kind == QLatin1String( "punkty" ) )
      return QObject::tr( "punkty" );
    if ( kind == QLatin1String( "linie" ) )
      return QObject::tr( "linie" );
    return QObject::tr( "powierzchnie" );
  }

  // ---- styl jak we wtyczce Urban (qgis_glue.py, 08.11.2026: wygląd „Elementów mapy zasadniczej” portalu
  // przy 1:500, kody z rozporządzenia Dz.U. 2021 poz. 1385). Znaki BDOT500 w METRACH — trzymają rozmiar jak
  // na arkuszu. Kolory sieci GESUT i gestorów: GESUT_COLOURS.
  // createSimple: QGIS 4.2 zwraca std::unique_ptr, 3.34 (test w kontenerze) — wskaźnik; to przejmie oba
  template<typename T, typename R> T *takeSymbol( R &&symbol )
  {
    return std::unique_ptr<T>( std::forward<R>( symbol ) ).release();
  }

  QColor colourOf( const QString &text )
  {
    const QStringList p = text.split( QLatin1Char( ',' ) );
    if ( p.size() < 3 )
      return QColor( 110, 110, 110 );
    return QColor( p.at( 0 ).toInt(), p.at( 1 ).toInt(), p.at( 2 ).toInt(), p.size() > 3 ? p.at( 3 ).toInt() : 255 );
  }

  QString networkColour( const QString &key )
  {
    static const QHash<QString, QString> colours {
      { QStringLiteral( "wodociagowa" ), QStringLiteral( "0,90,220" ) }, { QStringLiteral( "kanalizacyjna" ), QStringLiteral( "140,80,30" ) },
      { QStringLiteral( "elektroenergetyczna" ), QStringLiteral( "220,30,30" ) }, { QStringLiteral( "gazowa" ), QStringLiteral( "200,160,0" ) },
      { QStringLiteral( "cieplownicza" ), QStringLiteral( "150,40,170" ) }, { QStringLiteral( "telekomunikacyjna" ), QStringLiteral( "240,130,0" ) },
      { QStringLiteral( "specjalna" ), QStringLiteral( "40,40,40" ) }, { QStringLiteral( "niezidentyfikowana" ), QStringLiteral( "110,110,110" ) },
      { QStringLiteral( "urzadzenia" ), QStringLiteral( "90,90,90" ) }, { QStringLiteral( "projektowane" ), QStringLiteral( "0,150,140" ) },
      // sieci gestorów: kolor rodzaju sieci
      { QStringLiteral( "mpwik_woda" ), QStringLiteral( "0,90,220" ) }, { QStringLiteral( "mpwik_kanalizacja" ), QStringLiteral( "140,80,30" ) },
      { QStringLiteral( "psg_gaz" ), QStringLiteral( "200,160,0" ) }, { QStringLiteral( "veolia_cieplo" ), QStringLiteral( "150,40,170" ) },
      { QStringLiteral( "veolia_teletechnika" ), QStringLiteral( "240,130,0" ) }, { QStringLiteral( "stoen_energia" ), QStringLiteral( "220,30,30" ) },
    };
    return colours.value( key, QStringLiteral( "70,70,70" ) );
  }

  // Znaki drzew arkusza (Urban symbols/), wbudowane w styl („base64:”) — projekt pokazuje je i bez plików obok
  const char kSvgDeciduous[] = R"svg(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100"><g fill="none" stroke="#0e7a24" stroke-width="7" stroke-linecap="round"><path d="M 65.01 20.02 A 17 17 0 0 0 34.99 20.02"/><path d="M 26.12 26.46 A 17 17 0 0 0 16.85 55.01"/><path d="M 20.23 65.43 A 17 17 0 0 0 44.52 83.08"/><path d="M 55.48 83.08 A 17 17 0 0 0 79.77 65.43"/><path d="M 83.15 55.01 A 17 17 0 0 0 73.88 26.46"/></g><circle cx="50" cy="50" r="3.2" fill="#0e7a24"/></svg>)svg";
  const char kSvgConiferous[] = R"svg(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100"><polygon points="50.00,6.00 38.83,36.63 6.25,37.79 31.93,57.87 22.96,89.21 50.00,71.00 77.04,89.21 68.07,57.87 93.75,37.79 61.17,36.63" fill="none" stroke="#0e7a24" stroke-width="6" stroke-linejoin="miter"/><circle cx="50" cy="52" r="3.2" fill="#0e7a24"/></svg>)svg";
  constexpr double kTreeSymbolM = 2.2;       // Urban TREE_SYMBOL_M
  constexpr double kLabelHeightM = 0.8;      // Urban LABEL_HEIGHT_M
  constexpr double kNetworkLabelScale = 2500; // Urban LABEL_MAX_SCALE
  constexpr double kSurfaceLabelScale = 1000; // Urban SURFACE_LABEL_MAX_SCALE
  // WorkField: wzór trawnika i zadrzewień rysowany dopiero od 1:2500 — w metrach przy oddaleniu dawałby
  // tysiące znaczków na płat (telefon); Urban na pulpicie rysuje go zawsze.
  constexpr double kPatternScale = 2500;

  QPair<QString, QString> bdotFill( const QString &code )
  {
    static const QHash<QString, QPair<QString, QString>> byCode {
      { QStringLiteral( "OTKJ" ), { QStringLiteral( "240,240,238" ), QStringLiteral( "80,80,80" ) } },
      { QStringLiteral( "OTKC" ), { QStringLiteral( "247,247,245" ), QStringLiteral( "110,110,110" ) } },
      { QStringLiteral( "OTKG" ), { QStringLiteral( "245,225,220" ), QStringLiteral( "150,100,90" ) } },
      { QStringLiteral( "OTZC" ), { QStringLiteral( "226,232,224" ), QStringLiteral( "110,140,100" ) } },
    };
    static const QHash<QString, QPair<QString, QString>> byGroup {
      { QStringLiteral( "K" ), { QStringLiteral( "244,244,242" ), QStringLiteral( "100,100,100" ) } },
      { QStringLiteral( "Z" ), { QStringLiteral( "232,234,232" ), QStringLiteral( "90,170,90" ) } },
      { QStringLiteral( "W" ), { QStringLiteral( "185,215,245" ), QStringLiteral( "60,120,200" ) } },
      { QStringLiteral( "B" ), { QStringLiteral( "215,215,215" ), QStringLiteral( "90,90,90" ) } },
      { QStringLiteral( "D" ), { QStringLiteral( "200,200,200" ), QStringLiteral( "90,90,90" ) } },
      { QStringLiteral( "S" ), { QStringLiteral( "235,225,190" ), QStringLiteral( "150,130,80" ) } },
      { QStringLiteral( "R" ), { QStringLiteral( "0,0,0,0" ), QStringLiteral( "140,100,60" ) } },
      { QStringLiteral( "O" ), { QStringLiteral( "0,0,0,0" ), QStringLiteral( "60,60,60" ) } },
    };
    if ( byCode.contains( code ) )
      return byCode.value( code );
    return byGroup.value( code.mid( 2, 1 ), qMakePair( QStringLiteral( "244,244,242" ), QStringLiteral( "110,110,110" ) ) );
  }

  void enableFromScale( QgsSymbolLayer *layer, double scale )
  {
#if _QGIS_VERSION_INT >= 33600
    layer->setDataDefinedProperty( QgsSymbolLayer::Property::LayerEnabled, QgsProperty::fromExpression( QStringLiteral( "@map_scale <= %1" ).arg( scale ) ) );
#else
    layer->setDataDefinedProperty( QgsSymbolLayer::PropertyLayerEnabled, QgsProperty::fromExpression( QStringLiteral( "@map_scale <= %1" ).arg( scale ) ) );
#endif
  }

  //! Urban _green_pattern: trawnik — kreski „ıı”, zadrzewienia — kółka; w metrach, rzędy przesunięte
  QgsSymbolLayer *greenPattern( bool ticks, double step )
  {
    const QString green = QStringLiteral( "60,180,60" );
    std::unique_ptr<QgsMarkerSymbol> marker;
    if ( ticks )
    {
      marker.reset( takeSymbol<QgsMarkerSymbol>( QgsMarkerSymbol::createSimple( QVariantMap { { QStringLiteral( "name" ), QStringLiteral( "line" ) }, { QStringLiteral( "size" ), QStringLiteral( "0.7" ) }, { QStringLiteral( "size_unit" ), QStringLiteral( "MapUnit" ) }, { QStringLiteral( "outline_color" ), green }, { QStringLiteral( "outline_width" ), QStringLiteral( "0.08" ) }, { QStringLiteral( "outline_width_unit" ), QStringLiteral( "MapUnit" ) }, { QStringLiteral( "offset" ), QStringLiteral( "-0.18,0" ) }, { QStringLiteral( "offset_unit" ), QStringLiteral( "MapUnit" ) } } ) ) );
      QgsSymbolLayer *second = marker->symbolLayer( 0 )->clone();
      if ( QgsMarkerSymbolLayer *m = dynamic_cast<QgsMarkerSymbolLayer *>( second ) )
        m->setOffset( QPointF( 0.18, 0 ) );
      marker->appendSymbolLayer( second );
    }
    else
    {
      marker.reset( takeSymbol<QgsMarkerSymbol>( QgsMarkerSymbol::createSimple( QVariantMap { { QStringLiteral( "name" ), QStringLiteral( "circle" ) }, { QStringLiteral( "color" ), QStringLiteral( "0,0,0,0" ) }, { QStringLiteral( "outline_color" ), green }, { QStringLiteral( "outline_width" ), QStringLiteral( "0.06" ) }, { QStringLiteral( "outline_width_unit" ), QStringLiteral( "MapUnit" ) }, { QStringLiteral( "size" ), QStringLiteral( "0.6" ) }, { QStringLiteral( "size_unit" ), QStringLiteral( "MapUnit" ) } } ) ) );
    }
    auto *pattern = new QgsPointPatternFillSymbolLayer();
    pattern->setSubSymbol( marker.release() );
    pattern->setDistanceX( step );
    pattern->setDistanceY( step );
    pattern->setDisplacementX( step / 2 );
    pattern->setDistanceXUnit( Qgis::RenderUnit::MapUnits );
    pattern->setDistanceYUnit( Qgis::RenderUnit::MapUnits );
    pattern->setDisplacementXUnit( Qgis::RenderUnit::MapUnits );
    enableFromScale( pattern, kPatternScale );
    return pattern;
  }

  //! Urban _bdot_symbol: symbol według kodu obiektu BDOT500 (grupa z trzeciej litery, wyjątki po kodzie)
  QgsSymbol *bdotSymbol( const QString &code, const QString &kind )
  {
    if ( kind == QLatin1String( "punkty" ) )
    {
      if ( code == QLatin1String( "OTZL" ) || code == QLatin1String( "OTZG" ) )
      {
        const QByteArray svg( code == QLatin1String( "OTZL" ) ? kSvgDeciduous : kSvgConiferous );
        auto *layer = new QgsSvgMarkerSymbolLayer( QStringLiteral( "base64:" ) + QString::fromLatin1( svg.toBase64() ), kTreeSymbolM );
        layer->setSizeUnit( Qgis::RenderUnit::MapUnits );
        auto *symbol = new QgsMarkerSymbol();
        symbol->changeSymbolLayer( 0, layer );
        return symbol;
      }
      return takeSymbol<QgsMarkerSymbol>( QgsMarkerSymbol::createSimple( QVariantMap { { QStringLiteral( "name" ), QStringLiteral( "circle" ) }, { QStringLiteral( "color" ), QStringLiteral( "0,0,0,0" ) }, { QStringLiteral( "outline_color" ), QStringLiteral( "90,90,90" ) }, { QStringLiteral( "outline_width" ), QStringLiteral( "0.12" ) }, { QStringLiteral( "outline_width_unit" ), QStringLiteral( "MapUnit" ) }, { QStringLiteral( "size" ), QString::number( kTreeSymbolM ) }, { QStringLiteral( "size_unit" ), QStringLiteral( "MapUnit" ) } } ) );
    }
    if ( kind == QLatin1String( "linie" ) )
    {
      static const QHash<QString, QStringList> lines {
        { QStringLiteral( "OTOO" ), { QStringLiteral( "60,60,60" ), QStringLiteral( "0.3" ), QStringLiteral( "solid" ) } },
        { QStringLiteral( "OTOB" ), { QStringLiteral( "60,60,60" ), QStringLiteral( "0.6" ), QStringLiteral( "solid" ) } },
        { QStringLiteral( "OTOF" ), { QStringLiteral( "60,60,60" ), QStringLiteral( "0.6" ), QStringLiteral( "dash" ) } },
        { QStringLiteral( "OTKK" ), { QStringLiteral( "110,110,110" ), QStringLiteral( "0.25" ), QStringLiteral( "solid" ) } },
        { QStringLiteral( "OTKT" ), { QStringLiteral( "40,40,40" ), QStringLiteral( "0.4" ), QStringLiteral( "solid" ) } },
        { QStringLiteral( "OTRU" ), { QStringLiteral( "140,100,60" ), QStringLiteral( "0.3" ), QStringLiteral( "solid" ) } },
        { QStringLiteral( "OTRK" ), { QStringLiteral( "140,100,60" ), QStringLiteral( "0.3" ), QStringLiteral( "dash" ) } },
      };
      const QStringList l = lines.value( code, { QStringLiteral( "120,120,120" ), QStringLiteral( "0.2" ), QStringLiteral( "solid" ) } );
      return takeSymbol<QgsLineSymbol>( QgsLineSymbol::createSimple( QVariantMap { { QStringLiteral( "line_color" ), l.at( 0 ) }, { QStringLiteral( "line_width" ), l.at( 1 ) }, { QStringLiteral( "line_style" ), l.at( 2 ) } } ) );
    }
    QPair<QString, QString> fill = bdotFill( code );
    const QString group = code.mid( 2, 1 );
    // przerywany obrys: kondygnacja podziemna (bez wypełnienia) i zieleń, jak na arkuszu
    const bool dashed = code == QLatin1String( "OTBP" ) || group == QLatin1String( "Z" );
    if ( code == QLatin1String( "OTBP" ) )
      fill.first = QStringLiteral( "0,0,0,0" );
    std::unique_ptr<QgsFillSymbol> symbol( takeSymbol<QgsFillSymbol>( QgsFillSymbol::createSimple( QVariantMap { { QStringLiteral( "color" ), fill.first }, { QStringLiteral( "outline_color" ), fill.second }, { QStringLiteral( "outline_width" ), QStringLiteral( "0.2" ) }, { QStringLiteral( "outline_style" ), dashed ? QStringLiteral( "dash" ) : QStringLiteral( "solid" ) } } ) ) );
    // trawnik (OTZT): kreski co ok. 1,8 m; zadrzewienia i zakrzewienia (OTZK, OTZZ): kółka
    if ( code == QLatin1String( "OTZT" ) )
      symbol->insertSymbolLayer( 1, greenPattern( true, 1.8 ) );
    else if ( code == QLatin1String( "OTZK" ) )
      symbol->insertSymbolLayer( 1, greenPattern( false, 1.8 ) );
    else if ( code == QLatin1String( "OTZZ" ) )
      symbol->insertSymbolLayer( 1, greenPattern( false, 1.5 ) );
    return symbol.release();
  }

  void setLabels( QgsVectorLayer *layer, const QString &field, bool isExpression, const QColor &colour, double buffer, double scale, bool curved )
  {
    QgsPalLayerSettings settings;
    settings.fieldName = field;
    settings.isExpression = isExpression;
    if ( curved )
      settings.placement = Qgis::LabelPlacement::Curved;
    settings.scaleVisibility = true;
    settings.minimumScale = scale; // najbardziej oddalona skala z opisami
    settings.maximumScale = 0;
    QgsTextFormat format;
    format.setSize( kLabelHeightM );
    format.setSizeUnit( Qgis::RenderUnit::MapUnits );
    format.setColor( colour );
    QgsTextBufferSettings bufferSettings;
    bufferSettings.setEnabled( true );
    bufferSettings.setSize( buffer );
    bufferSettings.setSizeUnit( Qgis::RenderUnit::MapUnits );
    bufferSettings.setColor( QColor( 255, 255, 255 ) );
    format.setBuffer( bufferSettings );
    settings.setFormat( format );
    layer->setLabeling( new QgsVectorLayerSimpleLabeling( settings ) );
    layer->setLabelsEnabled( true );
  }

  //! Urban _style_bdot: kategorie według KOD dla kodów obecnych w warstwie, obiekty bez kodu osobno
  void styleBdot( QgsVectorLayer *layer, const QString &kind )
  {
    const int index = layer->fields().indexOf( QStringLiteral( "KOD" ) );
    if ( index < 0 )
    {
      layer->setRenderer( new QgsSingleSymbolRenderer( bdotSymbol( QString(), kind ) ) );
    }
    else
    {
      QStringList codes;
      for ( const QVariant &v : layer->uniqueValues( index ) )
        if ( !v.isNull() && !v.toString().isEmpty() )
          codes << v.toString();
      codes.sort();
      QgsCategoryList categories;
      for ( const QString &code : std::as_const( codes ) )
        categories << QgsRendererCategory( code, bdotSymbol( code, kind ), QStringLiteral( "%1 (%2)" ).arg( UmMapObjects::objectName( code ), code ) );
      categories << QgsRendererCategory( QVariant(), bdotSymbol( QString(), kind ), QObject::tr( "bez kodu" ) );
      layer->setRenderer( new QgsCategorizedSymbolRenderer( QStringLiteral( "KOD" ), categories ) );
    }
    // opisy nawierzchni jak na arkuszu (ch.bt., j.mb.), ciemnoszare, od 1:1000
    if ( kind != QLatin1String( "punkty" ) && layer->fields().indexOf( QStringLiteral( "etykieta" ) ) >= 0 )
      setLabels( layer, QStringLiteral( "etykieta" ), false, QColor( 70, 70, 70 ), 0.1, kSurfaceLabelScale, false );
  }

  //! Urban _style_reference dla gesut_* i gestorzy_*: kolor sieci, opisy przewodów wzdłuż linii od 1:2500
  void styleNetwork( QgsVectorLayer *layer, const QString &key, const QString &kind )
  {
    const QString rgb = networkColour( key );
    QgsSymbol *symbol = nullptr;
    if ( kind == QLatin1String( "punkty" ) )
      symbol = takeSymbol<QgsMarkerSymbol>( QgsMarkerSymbol::createSimple( QVariantMap { { QStringLiteral( "name" ), QStringLiteral( "circle" ) }, { QStringLiteral( "color" ), rgb + QStringLiteral( ",230" ) }, { QStringLiteral( "outline_color" ), rgb }, { QStringLiteral( "outline_width" ), QStringLiteral( "0" ) }, { QStringLiteral( "size" ), QStringLiteral( "1.2" ) } } ) );
    else if ( kind == QLatin1String( "linie" ) )
      symbol = takeSymbol<QgsLineSymbol>( QgsLineSymbol::createSimple( QVariantMap { { QStringLiteral( "line_color" ), rgb + QStringLiteral( ",230" ) }, { QStringLiteral( "line_width" ), QStringLiteral( "0.3" ) } } ) );
    else
      symbol = takeSymbol<QgsFillSymbol>( QgsFillSymbol::createSimple( QVariantMap { { QStringLiteral( "color" ), rgb + QStringLiteral( ",35" ) }, { QStringLiteral( "outline_color" ), rgb + QStringLiteral( ",200" ) }, { QStringLiteral( "outline_width" ), QStringLiteral( "0.2" ) } } ) );
    layer->setRenderer( new QgsSingleSymbolRenderer( symbol ) );
    if ( kind != QLatin1String( "linie" ) )
      return;
    // tekst drukowany przez portal (wo150, kB600, eND); sieci gestorów — z ich kolumn (Urban OWNER_LABELS)
    const QgsFields fields = layer->fields();
    if ( fields.indexOf( QStringLiteral( "etykieta" ) ) >= 0 )
      setLabels( layer, QStringLiteral( "etykieta" ), false, colourOf( rgb ), 0.15, kNetworkLabelScale, true );
    else if ( fields.indexOf( QStringLiteral( "srednica" ) ) >= 0 && fields.indexOf( QStringLiteral( "material" ) ) >= 0 )
      setLabels( layer, QStringLiteral( "trim(concat(\"srednica\", ' ', \"material\"))" ), true, colourOf( rgb ), 0.15, kNetworkLabelScale, true );
    else if ( fields.indexOf( QStringLiteral( "srednica" ) ) >= 0 )
      setLabels( layer, QStringLiteral( "\"srednica\"" ), true, colourOf( rgb ), 0.15, kNetworkLabelScale, true );
    else if ( fields.indexOf( QStringLiteral( "napiecie" ) ) >= 0 )
      setLabels( layer, QStringLiteral( "if(\"napiecie\" is null, '', replace(\"napiecie\", '.', ',') || ' kV')" ), true, colourOf( rgb ), 0.15, kNetworkLabelScale, true );
    else if ( fields.indexOf( QStringLiteral( "technoligia" ) ) >= 0 && fields.indexOf( QStringLiteral( "funkcja" ) ) >= 0 ) // sic: nazwa kolumny serwera
      setLabels( layer, QStringLiteral( "concat(\"funkcja\", ', ', lower(\"technoligia\"))" ), true, colourOf( rgb ), 0.15, kNetworkLabelScale, true );
  }

  void styleLayer( QgsVectorLayer *layer, const QString &set, const QString &key, const QString &kind )
  {
    if ( set == QLatin1String( "bdot500" ) )
      styleBdot( layer, kind );
    else
      styleNetwork( layer, key, kind );
  }

  QString previewNote()
  {
    // Urban terms.PREVIEW_NOTE
    return QObject::tr( "podgląd z portalu mapa.um.warszawa.pl (geometria i opis z mapy, w formie, w jakiej podaje je Urząd — "
                        "odpowiednik obrazu z usługi przeglądania), nie materiał zasobu geodezyjnego: bez identyfikatorów, "
                        "wersji i operatów; do opracowań wymagających mapy zasadniczej potrzebna jest licencja Biura Geodezji i Katastru" );
  }

  QString fullDataNote()
  {
    // Urban terms.FULL_DATA_NOTE
    return QObject::tr( "pełne dane: mapa zasadnicza albo pełna baza BDOT500 i GESUT z zasobu geodezyjnego, zamawiane w Biurze Geodezji "
                        "i Katastru (dla Warszawy) albo u starosty" );
  }
} // namespace

int UmMapObjects::sVariant = -1;
QString UmMapObjects::sServiceUrl = kDataserver;

void UmMapObjects::setServiceUrlForTests( const QString &url )
{
  sServiceUrl = url.isEmpty() ? kDataserver : url;
  sVariant = -1;
}

UmMapObjects::UmMapObjects( QObject *parent )
  : QObject( parent )
{
}

UmMapObjects::~UmMapObjects()
{
  if ( mReply )
    mReply->abort();
}

QVariantList UmMapObjects::sets() const
{
  return {
    QVariantMap { { QStringLiteral( "set" ), QStringLiteral( "bdot500" ) }, { QStringLiteral( "label" ), tr( "BDOT500 — obiekty topograficzne" ) }, { QStringLiteral( "note" ), QString() } },
    QVariantMap { { QStringLiteral( "set" ), QStringLiteral( "gesut" ) }, { QStringLiteral( "label" ), tr( "GESUT — sieci uzbrojenia terenu" ) }, { QStringLiteral( "note" ), QString() } },
    QVariantMap { { QStringLiteral( "set" ), QStringLiteral( "gestorzy" ) }, { QStringLiteral( "label" ), tr( "Gestorzy sieci (średnica, materiał)" ) }, { QStringLiteral( "note" ), tr( "Dane właścicieli sieci: z zastrzeżeniem ich praw; przed przekazaniem plików dalej zapytaj gestora albo Biuro Geodezji i Katastru." ) } },
  };
}

QVariantList UmMapObjects::themes( const QString &set ) const
{
  QVariantList out;
  for ( const EntryDef &e : entries() )
  {
    if ( e.set != set )
      continue;
    QStringList themes;
    bool seen = true;
    for ( const auto &el : e.elements )
    {
      themes << el.second;
      seen = seen && seenWithObjects( el.second );
    }
    out << QVariantMap { { QStringLiteral( "set" ), e.set }, { QStringLiteral( "key" ), e.key }, { QStringLiteral( "id" ), e.set + QLatin1Char( ':' ) + e.key }, { QStringLiteral( "label" ), tr( e.label.toUtf8().constData() ) }, { QStringLiteral( "themes" ), themes.size() }, { QStringLiteral( "seen" ), seen } };
  }
  return out;
}

QVariantList UmMapObjects::bdot500Themes() const
{
  return themes( QStringLiteral( "bdot500" ) );
}

double UmMapObjects::maxKm2() const
{
  return kMaxKm2;
}

QString UmMapObjects::termsVersion() const
{
  return kPromptVersion;
}

QString UmMapObjects::termsText() const
{
  // Urban terms.notice_text, skrócone do mapy zasadniczej
  return tr( "Obiekty BDOT500, GESUT i dane gestorów sieci pochodzą z portalu mapa.um.warszawa.pl. To publiczny podgląd mapy "
             "zasadniczej, nie pełne bazy BDOT500 i GESUT: geometria i opis z mapy, bez identyfikatorów, wersji i operatów.\n\n"
             "Jedno pobranie obejmuje najwyżej %1 km². Plik trafia do folderu „podklady” projektu, z metryczką: źródło, "
             "data pobrania, warunki Urzędu.\n\n"
             "Warunki Urzędu m.st. Warszawy proszą korzystającego, żeby:\n"
             "- podawał źródło („Urząd m.st. Warszawy”), aktualność danych i datę pozyskania,\n"
             "- informował dalszych odbiorców, że dane zmieniono i w jakim zakresie,\n"
             "- nie zakłócał innym dostępu do usług,\n"
             "- informował e-mailem (%2) o przetworzeniu danych.\n\n"
             "Dane gestorów sieci (MPWiK, PSG, Veolia, Stoen) należą do nich: korzystanie z zastrzeżeniem ich praw, "
             "przed przekazaniem plików dalej zapytaj gestora albo Biuro Geodezji i Katastru.\n\n"
             "Do opracowań wymagających mapy zasadniczej potrzebna jest licencja Biura Geodezji i Katastru.\n\n"
             "Warunki: %3" )
    .arg( QString::number( kMaxKm2, 'f', 0 ), kTermsEmail, kTermsUrl );
}

QVariantMap UmMapObjects::checkArea( const QVariantList &bbox2180 ) const
{
  QVariantMap out { { QStringLiteral( "ok" ), false }, { QStringLiteral( "km2" ), 0.0 }, { QStringLiteral( "tiles" ), 0 } };
  if ( bbox2180.size() != 4 )
  {
    out[QStringLiteral( "message" )] = tr( "Nie udało się wyznaczyć zasięgu mapy." );
    return out;
  }
  const QgsRectangle box( bbox2180.at( 0 ).toDouble(), bbox2180.at( 1 ).toDouble(), bbox2180.at( 2 ).toDouble(), bbox2180.at( 3 ).toDouble() );
  const double km2 = box.width() * box.height() / 1e6;
  out[QStringLiteral( "km2" )] = km2;
  if ( box.isEmpty() || km2 <= 0 )
  {
    out[QStringLiteral( "message" )] = tr( "Nie udało się wyznaczyć zasięgu mapy." );
    return out;
  }
  if ( km2 > kMaxKm2 )
  {
    out[QStringLiteral( "message" )] = tr( "Widok mapy obejmuje %1 km², a jedno pobranie może mieć najwyżej %2 km². Przybliż mapę." )
                                         .arg( QLocale().toString( km2, 'f', 2 ), QString::number( kMaxKm2, 'f', 0 ) );
    return out;
  }
  QgsRectangle area;
  try
  {
    const QgsCoordinateTransform transform( QgsCoordinateReferenceSystem( QStringLiteral( "EPSG:2180" ) ), QgsCoordinateReferenceSystem( kEpsg ), QgsCoordinateTransformContext() );
    area = transform.transformBoundingBox( box );
  }
  catch ( const QgsCsException & )
  {
    out[QStringLiteral( "message" )] = tr( "Nie udało się przeliczyć zasięgu mapy do układu Warszawy (EPSG:2178)." );
    return out;
  }
  if ( !area.intersects( kWarsaw ) )
  {
    out[QStringLiteral( "message" )] = tr( "Widok mapy jest poza Warszawą. Portal mapa.um.warszawa.pl ma dane tylko dla Warszawy." );
    return out;
  }
  const int tiles = int( std::ceil( area.width() / kTile ) * std::ceil( area.height() / kTile ) );
  out[QStringLiteral( "tiles" )] = tiles;
  out[QStringLiteral( "ok" )] = true;
  return out;
}

QVariantMap UmMapObjects::start( QgsProject *project, const QVariantList &bbox2180, const QStringList &keys )
{
  QVariantMap out { { QStringLiteral( "ok" ), false } };
  if ( mBusy )
  {
    out[QStringLiteral( "message" )] = tr( "Pobieranie już trwa." );
    return out;
  }
  if ( !project || project->absolutePath().isEmpty() )
  {
    out[QStringLiteral( "message" )] = tr( "Najpierw otwórz albo zapisz projekt: obiekty zapisuję w jego folderze." );
    return out;
  }
  const QVariantMap check = checkArea( bbox2180 );
  if ( !check.value( QStringLiteral( "ok" ) ).toBool() )
  {
    out[QStringLiteral( "message" )] = check.value( QStringLiteral( "message" ) );
    return out;
  }

  // klucze „zbiór:klucz”; sam klucz znaczy BDOT500 (pierwsza wersja okna)
  QSet<QString> wanted;
  for ( const QString &k : keys )
    wanted.insert( k.contains( QLatin1Char( ':' ) ) ? k : QStringLiteral( "bdot500:" ) + k );
  mJobs.clear();
  QStringList setsChosen;
  for ( const EntryDef &e : entries() )
  {
    if ( !wanted.contains( e.set + QLatin1Char( ':' ) + e.key ) )
      continue;
    for ( const auto &el : e.elements )
      mJobs << Job { e.set, e.key, tr( e.label.toUtf8().constData() ), el.first, el.second };
    if ( !setsChosen.contains( e.set ) )
      setsChosen << e.set;
  }
  if ( mJobs.isEmpty() )
  {
    out[QStringLiteral( "message" )] = tr( "Zaznacz co najmniej jedną warstwę BDOT500, GESUT albo gestora sieci." );
    return out;
  }
  QStringList tags;
  for ( const QString &set : { QStringLiteral( "bdot500" ), QStringLiteral( "gesut" ), QStringLiteral( "gestorzy" ) } )
    if ( setsChosen.contains( set ) )
      tags << setTitle( set );
  mSetTitles = tags;

  const QDir folder( QDir( project->absolutePath() ).filePath( QStringLiteral( "podklady" ) ) );
  if ( !folder.exists() && !QDir().mkpath( folder.absolutePath() ) )
  {
    out[QStringLiteral( "message" )] = tr( "Nie udało się założyć folderu %1." ).arg( folder.absolutePath() );
    return out;
  }
  const QDateTime now = QDateTime::currentDateTime();
  const QString stem = QStringLiteral( "%1_UM_%2" ).arg( tags.join( QLatin1Char( '_' ) ).toUpper(), now.toString( QStringLiteral( "yyyy-MM-dd_HHmm" ) ) );
  QString path = folder.filePath( stem + QStringLiteral( ".gpkg" ) );
  for ( int i = 2; QFileInfo::exists( path ); ++i ) // gotowego pliku nie nadpisujemy
    path = folder.filePath( QStringLiteral( "%1_%2.gpkg" ).arg( stem ).arg( i ) );

  const QgsRectangle box( bbox2180.at( 0 ).toDouble(), bbox2180.at( 1 ).toDouble(), bbox2180.at( 2 ).toDouble(), bbox2180.at( 3 ).toDouble() );
  try
  {
    const QgsCoordinateTransform transform( QgsCoordinateReferenceSystem( QStringLiteral( "EPSG:2180" ) ), QgsCoordinateReferenceSystem( kEpsg ), project->transformContext() );
    mArea = transform.transformBoundingBox( box );
  }
  catch ( const QgsCsException & )
  {
    out[QStringLiteral( "message" )] = tr( "Nie udało się przeliczyć zasięgu mapy do układu Warszawy (EPSG:2178)." );
    return out;
  }
  mKm2 = box.width() * box.height() / 1e6;
  mContext = project->transformContext();
  mPath = path;
  mStartedAt = now.toString( QStringLiteral( "yyyy-MM-dd HH:mm" ) );
  mCancelled = false;
  mFormTry = 0;
  mRetry = 0;
  mRequests = 0;
  mDone = 0;
  mLost = 0;
  mSeen.clear();
  mLayers.clear();
  mLayerInfo.clear();
  mQueue.clear();
  for ( int j = 0; j < mJobs.size(); ++j )
    for ( double x = mArea.xMinimum(); x < mArea.xMaximum(); x += kTile )
      for ( double y = mArea.yMinimum(); y < mArea.yMaximum(); y += kTile )
        mQueue << Tile { j, QgsRectangle( x, y, std::min( x + kTile, mArea.xMaximum() ), std::min( y + kTile, mArea.yMaximum() ) ), 0 };
  mTotal = mQueue.size();

  qInfo() << "WorkField [WF-UM-OBJECTS]: start" << mJobs.size() << "tematów," << mTotal << "zapytań, obszar" << mKm2 << "km² ->" << mPath;
  setBusy( true );
  emit progress( 0, mTotal, mJobs.first().label );
  QTimer::singleShot( 0, this, &UmMapObjects::sendNext );
  out[QStringLiteral( "ok" )] = true;
  out[QStringLiteral( "path" )] = mPath;
  out[QStringLiteral( "tiles" )] = mTotal;
  return out;
}

void UmMapObjects::cancel()
{
  if ( !mBusy )
    return;
  mCancelled = true;
  if ( mReply )
    mReply->abort();
  else
    fail( tr( "Pobieranie przerwane." ) );
}

void UmMapObjects::setBusy( bool busy )
{
  if ( mBusy == busy )
    return;
  mBusy = busy;
  emit busyChanged();
}

void UmMapObjects::sendNext()
{
  if ( !mBusy )
    return;
  if ( mCancelled )
  {
    fail( tr( "Pobieranie przerwane." ) );
    return;
  }
  if ( mQueue.isEmpty() )
  {
    finishDownload();
    return;
  }
  mCurrent = mQueue.first();
  const int index = sVariant >= 0 ? sVariant : mFormTry;
  const Job &job = mJobs.at( mCurrent.job );

  QUrl url( sServiceUrl );
  QUrlQuery query;
  query.addQueryItem( QStringLiteral( "t" ), job.theme );
  query.addQueryItem( QStringLiteral( "bbox" ), bboxText( mCurrent.box, kForms[index] ) );
  query.addQueryItem( QStringLiteral( "bbox_srid" ), QStringLiteral( "2178" ) );
  query.addQueryItem( QStringLiteral( "dst_srid" ), QStringLiteral( "2178" ) );
  query.addQueryItem( QStringLiteral( "include_label_box" ), QStringLiteral( "false" ) );
  query.addQueryItem( QStringLiteral( "simplify" ), QStringLiteral( "false" ) );
  url.setQuery( query );

  QNetworkRequest request( url );
  request.setRawHeader( "Referer", kReferer );
  request.setRawHeader( "Origin", kBase.toUtf8() );
  request.setTransferTimeout( kTimeoutMs );
  mReply = QgsNetworkAccessManager::instance()->get( request );
  connect( mReply, &QNetworkReply::finished, this, &UmMapObjects::onReply );
}

QString UmMapObjects::parseAnswer( const QByteArray &data, QJsonArray &features, QJsonObject &columnMap )
{
  features = QJsonArray();
  columnMap = QJsonObject();
  QJsonParseError error;
  const QJsonDocument doc = QJsonDocument::fromJson( data, &error );
  if ( error.error != QJsonParseError::NoError || !doc.isObject() )
  {
    const QString head = QString::fromUtf8( data.left( 300 ) ).simplified();
    return QObject::tr( "Usługa UM zwróciła odpowiedź w nieoczekiwanym formacie: %1" ).arg( head );
  }
  const QJsonObject root = doc.object();
  if ( root.contains( QStringLiteral( "mds_error" ) ) )
  {
    const QString message = root.value( QStringLiteral( "mds_error" ) ).toObject().value( QStringLiteral( "message" ) ).toVariant().toString();
    if ( message.contains( QLatin1String( "07141" ) ) && message.contains( QLatin1String( "bbox" ) ) )
      return QStringLiteral( "bbox" );
    return QObject::tr( "Usługa UM zwróciła błąd: %1" ).arg( message );
  }
  features = root.value( QStringLiteral( "features" ) ).toArray();
  columnMap = root.value( QStringLiteral( "columnMap" ) ).toObject();
  return QString();
}

void UmMapObjects::onReply()
{
  QNetworkReply *reply = mReply;
  mReply = nullptr;
  if ( !reply )
    return;
  reply->deleteLater();
  if ( mCancelled )
  {
    fail( tr( "Pobieranie przerwane." ) );
    return;
  }
  const Job &job = mJobs.at( mCurrent.job );
  if ( reply->error() != QNetworkReply::NoError )
  {
    // jedna powtórka na kafel: sieć w terenie bywa kapryśna
    if ( mRetry < 1 )
    {
      ++mRetry;
      qInfo() << "WorkField [WF-UM-OBJECTS]: powtarzam zapytanie po błędzie sieci:" << reply->errorString();
      QTimer::singleShot( 1000, this, &UmMapObjects::sendNext );
      return;
    }
    fail( tr( "Brak odpowiedzi serwera UM (%1): %2" ).arg( job.label, reply->errorString() ) );
    return;
  }
  mRetry = 0;
  ++mRequests;

  QJsonArray features;
  QJsonObject columnMap;
  const QString error = parseAnswer( reply->readAll(), features, columnMap );
  if ( error == QLatin1String( "bbox" ) && sVariant < 0 )
  {
    const int next = mFormTry + 1;
    if ( next < kFormCount )
    {
      qInfo() << "WorkField [WF-UM-OBJECTS]: serwer odrzucił bbox w formie" << kForms[next - 1].label << "— próbuję:" << kForms[next].label;
      mFormTry = next;
      QTimer::singleShot( kPauseMs, this, &UmMapObjects::sendNext );
      return;
    }
    fail( tr( "Usługa UM nie przyjęła zapytania w żadnej ze znanych form. Serwer mógł zmienić format zapytań." ) );
    return;
  }
  if ( !error.isEmpty() )
  {
    fail( error == QLatin1String( "bbox" ) ? tr( "Usługa UM odrzuciła zasięg zapytania (%1)." ).arg( job.theme ) : error );
    return;
  }
  if ( sVariant < 0 )
  {
    sVariant = mFormTry;
    qInfo() << "WorkField [WF-UM-OBJECTS]: serwer przyjął bbox w formie:" << kForms[sVariant].label;
  }

  mQueue.removeFirst();
  if ( features.size() >= kSplitAt && mCurrent.depth < kMaxDepth )
  {
    const QgsRectangle b = mCurrent.box;
    const double xm = ( b.xMinimum() + b.xMaximum() ) / 2;
    const double ym = ( b.yMinimum() + b.yMaximum() ) / 2;
    const QList<QgsRectangle> parts { QgsRectangle( b.xMinimum(), b.yMinimum(), xm, ym ), QgsRectangle( xm, b.yMinimum(), b.xMaximum(), ym ),
                                      QgsRectangle( b.xMinimum(), ym, xm, b.yMaximum() ), QgsRectangle( xm, ym, b.xMaximum(), b.yMaximum() ) };
    for ( int i = parts.size() - 1; i >= 0; --i )
      mQueue.prepend( Tile { mCurrent.job, parts.at( i ), mCurrent.depth + 1 } );
    mTotal += parts.size();
  }
  else
  {
    for ( const QJsonValue &value : std::as_const( features ) )
    {
      const QJsonObject feature = value.toObject();
      const QJsonValue idValue = feature.value( QStringLiteral( "_id" ) );
      const QString id = idValue.isUndefined() || idValue.isNull()
                           ? QString::fromUtf8( QJsonDocument( feature.value( QStringLiteral( "geometry" ) ).toObject() ).toJson( QJsonDocument::Compact ) )
                           : idValue.toVariant().toString();
      const QString seenKey = job.theme + QLatin1Char( '|' ) + id;
      if ( mSeen.contains( seenKey ) )
        continue;
      mSeen.insert( seenKey );
      const QgsGeometry geometry = geometryFromServer( feature.value( QStringLiteral( "geometry" ) ).toObject() );
      const QString kind = kindOf( geometry );
      if ( geometry.isNull() || kind.isEmpty() )
      {
        ++mLost; // liczone i zgłaszane: nic nie znika bez słowa
        continue;
      }
      // całe obiekty dotykające zakresu (bez przycinania), jak w Urbanie (keep_inside). Serwer wybiera
      // po prostokącie otaczającym, więc oddaje też obiekty obok zakresu. Geometrii niepoprawnej GEOS
      // nie oceni — taka zostaje, jeśli jej prostokąt dotyka zakresu (nic nie znika po cichu).
      if ( !geometry.intersects( mArea ) && ( geometry.isGeosValid() || !geometry.boundingBox().intersects( mArea ) ) )
        continue;
      // nazwa warstwy jak w Urbanie (zasadnicza_um.layer_name): zbiór_klucz[_element]_rodzaj
      const QString layerName = QStringList { job.set, job.key, job.element, kind }.filter( QRegularExpression( QStringLiteral( "." ) ) ).join( QLatin1Char( '_' ) );
      mLayers[layerName] << Record { geometry, attributesFromServer( feature, columnMap, job.theme, job.set == QLatin1String( "bdot500" ) ) };
      if ( !mLayerInfo.contains( layerName ) )
      {
        const QString what = job.element.isEmpty() ? job.label : QStringLiteral( "%1: %2" ).arg( job.label, QString( job.element ).replace( QLatin1Char( '_' ), QLatin1Char( ' ' ) ) );
        mLayerInfo.insert( layerName, QVariantMap { { QStringLiteral( "name" ), layerName }, { QStringLiteral( "set" ), job.set }, { QStringLiteral( "key" ), job.key }, { QStringLiteral( "kind" ), kind }, { QStringLiteral( "label" ), QStringLiteral( "%1 UM — %2 (%3)" ).arg( setTitle( job.set ), what, kindLabel( kind ) ) } } );
      }
    }
  }
  ++mDone;
  emit progress( mDone, mTotal, mQueue.isEmpty() ? tr( "zapis do pliku" ) : mJobs.at( mQueue.first().job ).label );
  QTimer::singleShot( kPauseMs, this, &UmMapObjects::sendNext );
}

QgsGeometry UmMapObjects::geometryFromServer( const QJsonObject &geometry )
{
  const QString type = geometry.value( QStringLiteral( "type" ) ).toString();
  const QJsonArray c = geometry.value( QStringLiteral( "coordinates" ) ).toArray();
  if ( c.isEmpty() )
    return QgsGeometry();
  if ( type == QLatin1String( "Point" ) || type == QLatin1String( "OrientedPoint" ) )
  {
    const QJsonArray xy = c.at( 0 ).isArray() ? c.at( 0 ).toArray() : c;
    if ( xy.size() < 2 )
      return QgsGeometry();
    return QgsGeometry::fromPointXY( swappedIfNeeded( xy.at( 0 ).toDouble(), xy.at( 1 ).toDouble() ) );
  }
  if ( type == QLatin1String( "LineString" ) )
  {
    QgsPolylineXY line;
    if ( !toPoints( c, line ) || line.size() < 2 )
      return QgsGeometry();
    return QgsGeometry::fromPolylineXY( line );
  }
  if ( type == QLatin1String( "MultiPoint" ) )
  {
    QgsPolylineXY points;
    if ( !toPoints( c, points ) )
      return QgsGeometry();
    return QgsGeometry::fromMultiPointXY( points );
  }
  if ( type == QLatin1String( "Polygon" ) )
  {
    QgsPolygonXY polygon;
    for ( const QJsonValue &r : c )
    {
      QgsPolylineXY ring;
      if ( !toRing( r.toArray(), ring ) )
        return QgsGeometry();
      polygon << ring;
    }
    return QgsGeometry::fromPolygonXY( polygon );
  }
  if ( type == QLatin1String( "MultiLineString" ) )
  {
    QgsMultiPolylineXY lines;
    for ( const QJsonValue &part : c )
    {
      QgsPolylineXY line;
      if ( !toPoints( part.toArray(), line ) || line.size() < 2 )
        return QgsGeometry();
      lines << line;
    }
    return QgsGeometry::fromMultiPolylineXY( lines );
  }
  if ( type == QLatin1String( "MultiPolygon" ) )
  {
    QgsMultiPolygonXY polygons;
    for ( const QJsonValue &poly : c )
    {
      QgsPolygonXY polygon;
      for ( const QJsonValue &r : poly.toArray() )
      {
        QgsPolylineXY ring;
        if ( !toRing( r.toArray(), ring ) )
          return QgsGeometry();
        polygon << ring;
      }
      polygons << polygon;
    }
    return QgsGeometry::fromMultiPolygonXY( polygons );
  }
  return QgsGeometry();
}

QString UmMapObjects::kindOf( const QgsGeometry &geometry )
{
  if ( geometry.isNull() )
    return QString();
  switch ( QgsWkbTypes::geometryType( geometry.wkbType() ) )
  {
    case Qgis::GeometryType::Point:
      return QStringLiteral( "punkty" );
    case Qgis::GeometryType::Line:
      return QStringLiteral( "linie" );
    case Qgis::GeometryType::Polygon:
      return QStringLiteral( "powierzchnie" );
    default:
      return QString();
  }
}

QVariantMap UmMapObjects::attributesFromServer( const QJsonObject &feature, const QJsonObject &columnMap, const QString &theme, bool bdotCodes )
{
  QVariantMap props = feature.value( QStringLiteral( "properties" ) ).toObject().toVariantMap();
  // columnMap {"STATUS": "NAZWA_SERWIS"}: wartość STATUS jedzie jako NAZWA_SERWIS (Urban server_columns)
  static const QRegularExpression plainName( QStringLiteral( "^[A-Za-z_][A-Za-z0-9_]*$" ) );
  for ( auto it = columnMap.constBegin(); it != columnMap.constEnd(); ++it )
  {
    const QString served = it.value().toString();
    if ( props.contains( served ) )
    {
      const QVariant value = props.take( served );
      props.insert( plainName.match( it.key() ).hasMatch() ? it.key() : QStringLiteral( "siec" ), value );
    }
  }
  const QVariant label = props.take( QStringLiteral( "_label_" ) );
  QVariantMap fromLabel;
  for ( const QString &line : label.toString().split( QLatin1Char( '\n' ) ) )
  {
    const int colon = line.indexOf( QLatin1Char( ':' ) );
    if ( colon <= 0 )
      continue;
    const QString key = slug( line.left( colon ).trimmed() );
    const QString value = line.mid( colon + 1 ).trimmed();
    if ( key.isEmpty() )
      continue;
    fromLabel.insert( key, value.isEmpty() || value.contains( QLatin1String( "brak danych" ), Qt::CaseInsensitive ) ? QVariant() : QVariant( value ) );
  }
  if ( !fromLabel.isEmpty() )
  {
    for ( auto it = fromLabel.constBegin(); it != fromLabel.constEnd(); ++it )
      props.insert( it.key(), it.value() );
  }
  else if ( !label.toString().isEmpty() )
  {
    props.insert( QStringLiteral( "etykieta" ), label.toString().simplified() ); // tekst drukowany na mapie
  }
  const QString code = props.value( QStringLiteral( "KOD" ) ).toString();
  if ( bdotCodes && !code.isEmpty() ) // kody OT… tylko w BDOT500
    props.insert( QStringLiteral( "obiekt" ), objectName( code ) );
  if ( props.contains( QStringLiteral( "TYP" ) ) )
  {
    const QVariant typ = props.value( QStringLiteral( "TYP" ) );
    bool ok = false;
    const double d = typ.toDouble( &ok );
    props.insert( QStringLiteral( "TYP" ), ok && std::floor( d ) == d ? QVariant( int( d ) ) : typ );
  }
  const QJsonValue id = feature.value( QStringLiteral( "_id" ) );
  props.insert( QStringLiteral( "id_serwera" ), id.isUndefined() || id.isNull() ? QVariant() : QVariant( id.toVariant().toString() ) );
  props.insert( QStringLiteral( "warstwa_um" ), theme );
  return props;
}

QString UmMapObjects::objectName( const QString &code )
{
  // Dz.U. 2021 poz. 1385 (rozporządzenie w sprawie BDOT500 i GESUT), zał. 1 — wszystkie 80 kodów OT…
  // (Urban zasadnicza_um.BDOT500_CODES)
  static const QHash<QString, QString> names {
    { QStringLiteral( "OTBU" ), QStringLiteral( "budynek" ) },
    { QStringLiteral( "OTBB" ), QStringLiteral( "budynek w budowie" ) },
    { QStringLiteral( "OTBN" ), QStringLiteral( "kondygnacja nadziemna" ) },
    { QStringLiteral( "OTBP" ), QStringLiteral( "kondygnacja podziemna" ) },
    { QStringLiteral( "OTBL" ), QStringLiteral( "łącznik" ) },
    { QStringLiteral( "OTBA" ), QStringLiteral( "nawis" ) },
    { QStringLiteral( "OTBZ" ), QStringLiteral( "przejazd przez budynek" ) },
    { QStringLiteral( "OTBY" ), QStringLiteral( "inny rodzaj bloku" ) },
    { QStringLiteral( "OTBT" ), QStringLiteral( "taras" ) },
    { QStringLiteral( "OTBW" ), QStringLiteral( "weranda lub ganek" ) },
    { QStringLiteral( "OTBI" ), QStringLiteral( "wiatrołap" ) },
    { QStringLiteral( "OTBS" ), QStringLiteral( "schody" ) },
    { QStringLiteral( "OTBO" ), QStringLiteral( "podpora związana z budynkiem" ) },
    { QStringLiteral( "OTBR" ), QStringLiteral( "rampa" ) },
    { QStringLiteral( "OTBJ" ), QStringLiteral( "wjazd do podziemia" ) },
    { QStringLiteral( "OTBD" ), QStringLiteral( "podjazd dla osób niepełnosprawnych" ) },
    { QStringLiteral( "OTDK" ), QStringLiteral( "chłodnia kominowa" ) },
    { QStringLiteral( "OTDO" ), QStringLiteral( "komin przemysłowy" ) },
    { QStringLiteral( "OTDC" ), QStringLiteral( "wieża ciśnień" ) },
    { QStringLiteral( "OTDZ" ), QStringLiteral( "wieża przeciwpożarowa" ) },
    { QStringLiteral( "OTDS" ), QStringLiteral( "wieża szybu kopalnianego" ) },
    { QStringLiteral( "OTDW" ), QStringLiteral( "wieża widokowa" ) },
    { QStringLiteral( "OTDB" ), QStringLiteral( "zbiornik lub silos" ) },
    { QStringLiteral( "OTDA" ), QStringLiteral( "wiata" ) },
    { QStringLiteral( "OTDM" ), QStringLiteral( "śmietnik" ) },
    { QStringLiteral( "OTDF" ), QStringLiteral( "figura, krzyż" ) },
    { QStringLiteral( "OTDT" ), QStringLiteral( "fontanna" ) },
    { QStringLiteral( "OTDP" ), QStringLiteral( "pomnik" ) },
    { QStringLiteral( "OTDR" ), QStringLiteral( "ruina zabytkowa" ) },
    { QStringLiteral( "OTDN" ), QStringLiteral( "ściana oporowa" ) },
    { QStringLiteral( "OTDD" ), QStringLiteral( "podpora" ) },
    { QStringLiteral( "OTDI" ), QStringLiteral( "inna budowla" ) },
    { QStringLiteral( "OTOO" ), QStringLiteral( "ogrodzenie trwałe" ) },
    { QStringLiteral( "OTOB" ), QStringLiteral( "brama" ) },
    { QStringLiteral( "OTOF" ), QStringLiteral( "furtka" ) },
    { QStringLiteral( "OTKJ" ), QStringLiteral( "jezdnia" ) },
    { QStringLiteral( "OTKK" ), QStringLiteral( "krawężnik" ) },
    { QStringLiteral( "OTKC" ), QStringLiteral( "chodnik" ) },
    { QStringLiteral( "OTKG" ), QStringLiteral( "droga dla rowerów" ) },
    { QStringLiteral( "OTKU" ), QStringLiteral( "obszar utwardzony" ) },
    { QStringLiteral( "OTKR" ), QStringLiteral( "rów przydrożny" ) },
    { QStringLiteral( "OTKS" ), QStringLiteral( "schody w ciągu komunikacyjnym" ) },
    { QStringLiteral( "OTKM" ), QStringLiteral( "most" ) },
    { QStringLiteral( "OTKZ" ), QStringLiteral( "przepust" ) },
    { QStringLiteral( "OTKW" ), QStringLiteral( "wiadukt" ) },
    { QStringLiteral( "OTKE" ), QStringLiteral( "estakada" ) },
    { QStringLiteral( "OTKB" ), QStringLiteral( "bariera ochronna" ) },
    { QStringLiteral( "OTKY" ), QStringLiteral( "ekran akustyczny" ) },
    { QStringLiteral( "OTKT" ), QStringLiteral( "tor" ) },
    { QStringLiteral( "OTKN" ), QStringLiteral( "peron" ) },
    { QStringLiteral( "OTKA" ), QStringLiteral( "rampa" ) },
    { QStringLiteral( "OTKL" ), QStringLiteral( "kolej linowa" ) },
    { QStringLiteral( "OTKI" ), QStringLiteral( "inny obiekt komunikacyjny" ) },
    { QStringLiteral( "OTZZ" ), QStringLiteral( "teren zalesiony" ) },
    { QStringLiteral( "OTZK" ), QStringLiteral( "zadrzewienie, zakrzewienie" ) },
    { QStringLiteral( "OTZC" ), QStringLiteral( "cmentarz" ) },
    { QStringLiteral( "OTZT" ), QStringLiteral( "trawnik" ) },
    { QStringLiteral( "OTZL" ), QStringLiteral( "drzewo liściaste" ) },
    { QStringLiteral( "OTZG" ), QStringLiteral( "drzewo iglaste" ) },
    { QStringLiteral( "OTZI" ), QStringLiteral( "inny obiekt zagospodarowania terenu" ) },
    { QStringLiteral( "OTSB" ), QStringLiteral( "basen odkryty" ) },
    { QStringLiteral( "OTSP" ), QStringLiteral( "plac sportowy" ) },
    { QStringLiteral( "OTSZ" ), QStringLiteral( "plac gier i zabaw" ) },
    { QStringLiteral( "OTSW" ), QStringLiteral( "wyciąg narciarski" ) },
    { QStringLiteral( "OTSI" ), QStringLiteral( "inny obiekt sportowy" ) },
    { QStringLiteral( "OTWP" ), QStringLiteral( "woda płynąca" ) },
    { QStringLiteral( "OTWS" ), QStringLiteral( "woda stojąca" ) },
    { QStringLiteral( "OTWW" ), QStringLiteral( "wał przeciwpowodziowy" ) },
    { QStringLiteral( "OTWM" ), QStringLiteral( "rów melioracyjny" ) },
    { QStringLiteral( "OTWJ" ), QStringLiteral( "jaz" ) },
    { QStringLiteral( "OTWL" ), QStringLiteral( "śluza" ) },
    { QStringLiteral( "OTWG" ), QStringLiteral( "grobla" ) },
    { QStringLiteral( "OTWZ" ), QStringLiteral( "zapora" ) },
    { QStringLiteral( "OTWT" ), QStringLiteral( "ostroga" ) },
    { QStringLiteral( "OTWO" ), QStringLiteral( "pomost lub molo" ) },
    { QStringLiteral( "OTWI" ), QStringLiteral( "inny obiekt związany z wodą" ) },
    { QStringLiteral( "OTRU" ), QStringLiteral( "skarpa umocniona" ) },
    { QStringLiteral( "OTRK" ), QStringLiteral( "skarpa nieumocniona" ) },
    { QStringLiteral( "OTRS" ), QStringLiteral( "pikieta sztuczna" ) },
    { QStringLiteral( "OTRN" ), QStringLiteral( "pikieta naturalna" ) },
  };
  return names.value( code, QObject::tr( "kod spoza rozporządzenia" ) );
}

void UmMapObjects::fail( const QString &message )
{
  if ( !mBusy )
    return;
  qInfo() << "WorkField [WF-UM-OBJECTS]: przerwane:" << message;
  setBusy( false );
  emit finished( QVariantMap { { QStringLiteral( "ok" ), false }, { QStringLiteral( "message" ), message }, { QStringLiteral( "requests" ), mRequests } } );
}

QVariantMap UmMapObjects::metadata() const
{
  QStringList themes;
  for ( const Job &j : mJobs )
    themes << j.theme;
  QVariantMap meta {
    { QStringLiteral( "zrodlo" ), kDataserver },
    { QStringLiteral( "mapa" ), kMapZasadnicza },
    { QStringLiteral( "uklad" ), kEpsg },
    { QStringLiteral( "obszar_km2" ), QString::number( mKm2, 'f', 3 ) },
    { QStringLiteral( "zakres_2178" ), QStringLiteral( "%1 %2 %3 %4" ).arg( mArea.xMinimum(), 0, 'f', 0 ).arg( mArea.yMinimum(), 0, 'f', 0 ).arg( mArea.xMaximum(), 0, 'f', 0 ).arg( mArea.yMaximum(), 0, 'f', 0 ) },
    { QStringLiteral( "zasada" ), tr( "obiekty dotykające zakresu, w całości (bez przycinania)" ) },
    { QStringLiteral( "warstwy_um" ), themes.join( QLatin1Char( ',' ) ) },
    { QStringLiteral( "zapytan" ), QString::number( mRequests ) },
    { QStringLiteral( "pobrano" ), mStartedAt },
    { QStringLiteral( "zrodlo_danych" ), tr( "Urząd m.st. Warszawy" ) },
    { QStringLiteral( "aktualnosc_danych" ), tr( "według serwisu w dniu pobrania" ) },
    { QStringLiteral( "warunki" ), kTermsUrl },
    { QStringLiteral( "warunki_odczytane" ), kTermsVersion },
    { QStringLiteral( "obowiazki" ), tr( "podać źródło (Urząd m.st. Warszawy), aktualność danych i datę pozyskania; dalszym odbiorcom "
                                         "przetworzonych danych podać, że je zmieniono i w jakim zakresie; nie zakłócać dostępu innym "
                                         "(warunki, pkt 3a-c, f, g)" ) },
    { QStringLiteral( "powiadomienie" ), tr( "warunki Urzędu (pkt 3e) proszą o informację e-mailem na adres %1 o przetworzeniu danych" ).arg( kTermsEmail ) },
    { QStringLiteral( "przetworzenie" ), tr( "pobranie, scalenie kafli i zapis w projekcie (WorkFieldGIS)" ) },
    { QStringLiteral( "charakter_danych" ), previewNote() },
    { QStringLiteral( "pelne_dane" ), fullDataNote() },
    { QStringLiteral( "pominiete_geometrie" ), QString::number( mLost ) },
  };
  for ( auto it = mLayers.constBegin(); it != mLayers.constEnd(); ++it )
    meta.insert( QStringLiteral( "liczba_" ) + it.key(), QString::number( it.value().size() ) );
  // dane gestorów: właściciel zbioru (Urban zasadnicza_um.OWNER_NAMES, OWNERS_NOTE)
  QStringList owners;
  for ( const Job &j : mJobs )
  {
    const QString owner = j.set == QLatin1String( "gestorzy" ) ? ownerName( j.key ) : QString();
    if ( !owner.isEmpty() && !owners.contains( owner ) )
      owners << owner;
  }
  if ( !owners.isEmpty() )
  {
    owners.sort();
    meta.insert( QStringLiteral( "wlasciciel_zbioru" ), owners.join( QStringLiteral( ", " ) ) );
    meta.insert( QStringLiteral( "dane_gestorow" ), ownersNote() );
  }
  return meta;
}

void UmMapObjects::finishDownload()
{
  int total = 0;
  for ( auto it = mLayers.constBegin(); it != mLayers.constEnd(); ++it )
    total += it.value().size();
  if ( total == 0 )
  {
    fail( mLost > 0 ? tr( "Serwer oddał %1 obiektów, ale żadnej geometrii nie udało się odczytać." ).arg( mLost )
                    : tr( "W tym widoku mapy serwer nie ma obiektów wybranych tematów BDOT500." ) );
    return;
  }
  emit progress( mDone, mTotal, tr( "zapis do pliku" ) );
  const QString path = mPath;
  const QHash<QString, QVector<Record>> layers = mLayers;
  const QVariantMap meta = metadata();
  const QgsCoordinateTransformContext context = mContext;
  auto error = std::make_shared<QString>();
  // Zapis poza głównym wątkiem: ekran nie zastyga (claude/DIAGNOZA_wywrotka_dodanie_podkladu_2026-12-29.md, okienko czekania)
  QThread *thread = QThread::create( [path, layers, meta, context, error]() {
    *error = UmMapObjects::writeGeoPackage( path, layers, meta, context );
  } );
  connect( thread, &QThread::finished, this, [this, thread, error]() {
    thread->deleteLater();
    finishWrite( *error );
  } );
  thread->start();
}

void UmMapObjects::finishWrite( const QString &error )
{
  if ( !error.isEmpty() )
  {
    fail( tr( "Nie udało się zapisać pliku %1: %2" ).arg( QFileInfo( mPath ).fileName(), error ) );
    return;
  }
  // kolejność: tematy jak w katalogu, w temacie punkty, linie, powierzchnie
  QVariantList layers;
  QSet<QString> listed;
  int total = 0;
  for ( const Job &job : std::as_const( mJobs ) )
    for ( const QString &kind : { QStringLiteral( "punkty" ), QStringLiteral( "linie" ), QStringLiteral( "powierzchnie" ) } )
    {
      const QString name = QStringList { job.set, job.key, job.element, kind }.filter( QRegularExpression( QStringLiteral( "." ) ) ).join( QLatin1Char( '_' ) );
      if ( !mLayers.contains( name ) || listed.contains( name ) )
        continue;
      listed.insert( name );
      QVariantMap info = mLayerInfo.value( name );
      info[QStringLiteral( "count" )] = mLayers.value( name ).size();
      total += mLayers.value( name ).size();
      layers << info;
    }
  QString message = tr( "Pobrano %1 obiektów (%2) z mapy UM: %3 km², %4 zapytań." ).arg( total ).arg( mSetTitles.join( QStringLiteral( ", " ) ) ).arg( QLocale().toString( mKm2, 'f', 2 ) ).arg( mRequests );
  if ( mLost > 0 )
    message += QLatin1Char( ' ' ) + tr( "Pominięto %1 obiektów, których geometrii nie udało się odczytać." ).arg( mLost );
  qInfo() << "WorkField [WF-UM-OBJECTS]:" << message << mPath;
  setBusy( false );
  emit finished( QVariantMap {
    { QStringLiteral( "ok" ), true },
    { QStringLiteral( "message" ), message },
    { QStringLiteral( "path" ), mPath },
    { QStringLiteral( "date" ), mStartedAt },
    { QStringLiteral( "group" ), tr( "%1 z mapy UM (%2)" ).arg( mSetTitles.join( QStringLiteral( ", " ) ), mStartedAt ) },
    { QStringLiteral( "layers" ), layers },
    { QStringLiteral( "total" ), total },
    { QStringLiteral( "requests" ), mRequests },
    { QStringLiteral( "lost" ), mLost },
    { QStringLiteral( "km2" ), mKm2 },
  } );
}

QString UmMapObjects::writeGeoPackage( const QString &path, const QHash<QString, QVector<Record>> &layers, const QVariantMap &meta, const QgsCoordinateTransformContext &context )
{
  const QgsCoordinateReferenceSystem crs( kEpsg );
  bool first = true;
  QStringList names = layers.keys();
  names.sort();
  for ( const QString &name : std::as_const( names ) )
  {
    const QVector<Record> &records = layers.value( name );
    // kolumny: znane w kolejności Urbana (zasadnicza_um.COLUMNS), potem reszta tego, co podał serwer; TYP liczbą
    QSet<QString> present;
    for ( const Record &r : records )
      for ( auto it = r.attributes.constBegin(); it != r.attributes.constEnd(); ++it )
        present.insert( it.key() );
    QStringList columns;
    for ( const QString &column : preferredColumns() )
      if ( present.contains( column ) )
        columns << column;
    QStringList extra;
    for ( const QString &column : std::as_const( present ) )
      if ( !preferredColumns().contains( column ) )
        extra << column;
    extra.sort();
    columns << extra;
    QgsFields fields;
    for ( const QString &column : std::as_const( columns ) )
      fields.append( QgsField( column, column == QLatin1String( "TYP" ) ? WF_UM_TYPE_INT : WF_UM_TYPE_STRING ) );

    QgsVectorFileWriter::SaveVectorOptions options;
    options.driverName = QStringLiteral( "GPKG" );
    options.fileEncoding = QStringLiteral( "UTF-8" );
    options.layerName = name;
    options.actionOnExistingFile = first ? QgsVectorFileWriter::CreateOrOverwriteFile : QgsVectorFileWriter::CreateOrOverwriteLayer;
    // QGIS 4.4 zwraca tu std::unique_ptr, 4.2 — wskaźnik; ten zapis działa z obydwoma (jak w qfprojectutils.cpp)
    std::unique_ptr<QgsVectorFileWriter> writer( QgsVectorFileWriter::create( path, fields, wkbOfKind( kindOfLayer( name ) ), crs, context, options ) );
    if ( !writer || writer->hasError() != QgsVectorFileWriter::NoError )
      return writer ? writer->errorMessage() : QObject::tr( "nie udało się utworzyć warstwy %1" ).arg( name );
    first = false;
    for ( const Record &r : records )
    {
      QgsFeature feature( fields );
      QgsGeometry geometry = r.geometry;
      geometry.convertToMultiType();
      feature.setGeometry( geometry );
      for ( int i = 0; i < fields.count(); ++i )
      {
        const QVariant value = r.attributes.value( fields.at( i ).name() );
        if ( !value.isValid() || value.isNull() )
          continue;
        feature.setAttribute( i, fields.at( i ).name() == QLatin1String( "TYP" ) ? QVariant( value.toInt() ) : QVariant( value.toString() ) );
      }
      if ( !writer->addFeature( feature ) )
        return writer->errorMessage();
    }
  }

  QgsFields metaFields;
  metaFields.append( QgsField( QStringLiteral( "klucz" ), WF_UM_TYPE_STRING ) );
  metaFields.append( QgsField( QStringLiteral( "wartosc" ), WF_UM_TYPE_STRING ) );
  QgsVectorFileWriter::SaveVectorOptions options;
  options.driverName = QStringLiteral( "GPKG" );
  options.fileEncoding = QStringLiteral( "UTF-8" );
  options.layerName = QStringLiteral( "metryczka" );
  options.actionOnExistingFile = first ? QgsVectorFileWriter::CreateOrOverwriteFile : QgsVectorFileWriter::CreateOrOverwriteLayer;
  std::unique_ptr<QgsVectorFileWriter> writer( QgsVectorFileWriter::create( path, metaFields, Qgis::WkbType::NoGeometry, QgsCoordinateReferenceSystem(), context, options ) );
  if ( !writer || writer->hasError() != QgsVectorFileWriter::NoError )
    return writer ? writer->errorMessage() : QObject::tr( "nie udało się utworzyć tabeli metryczki" );
  QStringList keys = meta.keys();
  keys.sort();
  for ( const QString &key : std::as_const( keys ) )
  {
    QgsFeature feature( metaFields );
    feature.setAttribute( 0, key );
    feature.setAttribute( 1, meta.value( key ).toString() );
    if ( !writer->addFeature( feature ) )
      return writer->errorMessage();
  }
  return QString();
}

namespace
{
  // Wyrażenie wyświetlania z kolumn, które warstwa ma (brakująca kolumna psułaby wyrażenie)
  QString displayExpression( const QgsFields &fields )
  {
    QStringList present;
    for ( const QString &name : { QStringLiteral( "obiekt" ), QStringLiteral( "etykieta" ), QStringLiteral( "srednica" ), QStringLiteral( "siec" ), QStringLiteral( "warstwa_um" ) } )
      if ( fields.indexOf( name ) >= 0 )
        present << QStringLiteral( "\"%1\"" ).arg( name );
    if ( present.isEmpty() )
      return QString();
    return present.size() == 1 ? present.first() : QStringLiteral( "coalesce(%1)" ).arg( present.join( QStringLiteral( ", " ) ) );
  }

  // zbiór, klucz, rodzaj z nazwy warstwy w pliku (bdot500_komunikacja_linie, gestorzy_mpwik_woda_hydranty_punkty)
  bool partsOfLayerName( const QString &name, QString &set, QString &key, QString &kind )
  {
    const QStringList parts = name.split( QLatin1Char( '_' ) );
    if ( parts.size() < 3 )
      return false;
    set = parts.first();
    kind = parts.last();
    if ( set == QLatin1String( "gestorzy" ) && parts.size() >= 4 )
      key = parts.at( 1 ) + QLatin1Char( '_' ) + parts.at( 2 );
    else
      key = parts.at( 1 );
    static const QStringList sets { QStringLiteral( "bdot500" ), QStringLiteral( "gesut" ), QStringLiteral( "gestorzy" ) };
    static const QStringList kinds { QStringLiteral( "punkty" ), QStringLiteral( "linie" ), QStringLiteral( "powierzchnie" ) };
    return sets.contains( set ) && kinds.contains( kind );
  }

  void finishLayer( QgsVectorLayer *layer, const QString &set, const QString &key, const QString &kind )
  {
    styleLayer( layer, set, key, kind );
    const QString expression = displayExpression( layer->fields() );
    if ( !expression.isEmpty() )
      layer->setDisplayExpression( expression );
    layer->setCustomProperty( QStringLiteral( "workfield/umSet" ), set );
    layer->setCustomProperty( QStringLiteral( "workfield/umKey" ), key );
    layer->setCustomProperty( QStringLiteral( "workfield/umKind" ), kind );
  }

  // ---- drzewo warstw: zbiór → pozycja (zwinięta) → warstwy (30.12, 13:03: „hierarchiczne zwijanie tych
  // warstw w menu Stylizacja … żeby się w nich dobrze orientować”). Kolejność w drzewie to kolejność
  // rysowania: GESUT, gestorzy, na dole BDOT500 (powierzchnie jezdni nie zakrywają przewodów); w pozycji
  // punkty nad liniami, linie nad powierzchniami.
  struct TreeItem
  {
      QgsVectorLayer *layer = nullptr;
      QString set;
      QString key;
      QString element;
      QString kind;
  };

  QString elementOf( const QString &layerName, const QString &set, const QString &key, const QString &kind )
  {
    const QString prefix = set + QLatin1Char( '_' ) + key + QLatin1Char( '_' );
    if ( !layerName.startsWith( prefix ) )
      return QString();
    QString rest = layerName.mid( prefix.size() );
    if ( rest == kind )
      return QString();
    if ( rest.endsWith( QLatin1Char( '_' ) + kind ) )
      rest.chop( kind.size() + 1 );
    return rest;
  }

  const EntryDef *entryOf( const QString &set, const QString &key )
  {
    for ( const EntryDef &e : entries() )
      if ( e.set == set && e.key == key )
        return &e;
    return nullptr;
  }

  int setRank( const QString &set )
  {
    return set == QLatin1String( "gesut" ) ? 0 : set == QLatin1String( "gestorzy" ) ? 1 : 2;
  }

  QString setGroupName( const QString &set )
  {
    if ( set == QLatin1String( "gesut" ) )
      return QObject::tr( "GESUT — sieci uzbrojenia terenu" );
    if ( set == QLatin1String( "gestorzy" ) )
      return QObject::tr( "Gestorzy sieci" );
    return QObject::tr( "BDOT500 — obiekty topograficzne" );
  }

  // BDOT500 w kolejności, w której mniej się zasłania: drzewa i trawniki, ogrodzenia, tory, wody, budowle,
  // na dole komunikacja (nieprzezroczyste jezdnie i chodniki)
  int entryRank( const QString &set, const QString &key )
  {
    if ( set == QLatin1String( "bdot500" ) )
    {
      static const QStringList order { QStringLiteral( "zagospodarowanie" ), QStringLiteral( "ogrodzenia" ), QStringLiteral( "tory" ), QStringLiteral( "wody" ), QStringLiteral( "budowle" ), QStringLiteral( "komunikacja" ) };
      const int i = order.indexOf( key );
      return i < 0 ? order.size() : i;
    }
    int i = 0;
    for ( const EntryDef &e : entries() )
    {
      if ( e.set == set )
      {
        if ( e.key == key )
          return i;
        ++i;
      }
    }
    return i;
  }

  int elementRank( const QString &set, const QString &key, const QString &element )
  {
    const EntryDef *e = entryOf( set, key );
    if ( !e )
      return 0;
    for ( int i = 0; i < e->elements.size(); ++i )
      if ( e->elements.at( i ).first == element )
        return i;
    return e->elements.size();
  }

  int kindRank( const QString &kind )
  {
    return kind == QLatin1String( "punkty" ) ? 0 : kind == QLatin1String( "linie" ) ? 1 : 2;
  }

  QString entryLabel( const QString &set, const QString &key )
  {
    const EntryDef *e = entryOf( set, key );
    return e ? QObject::tr( e->label.toUtf8().constData() ) : key;
  }

  // krótka nazwa w grupie; u gestorów element na początku (widać go, gdy panel ucina nazwę)
  QString shortName( const TreeItem &item )
  {
    const QString label = entryLabel( item.set, item.key );
    if ( item.set == QLatin1String( "gestorzy" ) && !item.element.isEmpty() )
      return QStringLiteral( "%1 — %2 (%3)" ).arg( QString( item.element ).replace( QLatin1Char( '_' ), QLatin1Char( ' ' ) ), label.section( QLatin1Char( ':' ), 0, 0 ), kindLabel( item.kind ) );
    return QStringLiteral( "%1 (%2)" ).arg( label, kindLabel( item.kind ) );
  }

  QgsLayerTreeGroup *buildTree( QgsLayerTreeGroup *parent, int index, const QString &name, QList<TreeItem> items, QgsProject *project, bool addLayers )
  {
    std::stable_sort( items.begin(), items.end(), []( const TreeItem &a, const TreeItem &b ) {
      const auto ka = std::make_tuple( setRank( a.set ), entryRank( a.set, a.key ), kindRank( a.kind ), elementRank( a.set, a.key, a.element ) );
      const auto kb = std::make_tuple( setRank( b.set ), entryRank( b.set, b.key ), kindRank( b.kind ), elementRank( b.set, b.key, b.element ) );
      return ka < kb;
    } );
    QgsLayerTreeGroup *top = parent->insertGroup( index, name );
    QgsLayerTreeGroup *setGroup = nullptr;
    QgsLayerTreeGroup *entryGroup = nullptr;
    QString currentSet;
    QString currentKey;
    for ( const TreeItem &item : std::as_const( items ) )
    {
      if ( !setGroup || item.set != currentSet )
      {
        setGroup = top->addGroup( setGroupName( item.set ) );
        currentSet = item.set;
        currentKey.clear();
      }
      if ( !entryGroup || item.key != currentKey )
      {
        entryGroup = setGroup->addGroup( entryLabel( item.set, item.key ) );
        entryGroup->setExpanded( false ); // zwinięte: w panelu widać zbiory i pozycje, warstwy po rozwinięciu
        currentKey = item.key;
      }
      item.layer->setName( shortName( item ) );
      if ( addLayers )
        project->addMapLayer( item.layer, false );
      QgsLayerTreeLayer *node = entryGroup->addLayer( item.layer );
      if ( node )
        node->setExpanded( false ); // kategorie (kody BDOT500) dopiero po rozwinięciu warstwy
    }
    return top;
  }

  // zbiór, klucz, rodzaj, element warstwy pobranej wcześniej
  bool treeItemOf( QgsVectorLayer *layer, TreeItem &item )
  {
    if ( !layer || layer->customProperty( QStringLiteral( "workfield/umObjects" ) ).toString().isEmpty() )
      return false;
    const QString source = layer->source();
    const int at = source.indexOf( QLatin1String( "layername=" ) );
    const QString layerName = at < 0 ? QString() : source.mid( at + 10 ).section( QLatin1Char( '|' ), 0, 0 );
    item.layer = layer;
    item.set = layer->customProperty( QStringLiteral( "workfield/umSet" ) ).toString();
    item.key = layer->customProperty( QStringLiteral( "workfield/umKey" ) ).toString();
    item.kind = layer->customProperty( QStringLiteral( "workfield/umKind" ) ).toString();
    if ( item.set.isEmpty() && !partsOfLayerName( layerName, item.set, item.key, item.kind ) )
      return false;
    item.element = elementOf( layerName, item.set, item.key, item.kind );
    return true;
  }
} // namespace


int UmMapObjects::addToProject( QgsProject *project, const QVariantMap &result )
{
  const QString path = result.value( QStringLiteral( "path" ) ).toString();
  const QVariantList layers = result.value( QStringLiteral( "layers" ) ).toList();
  if ( !project || path.isEmpty() || layers.isEmpty() )
    return 0;
  QList<TreeItem> created;
  for ( const QVariant &v : layers )
  {
    const QVariantMap info = v.toMap();
    const QString set = info.value( QStringLiteral( "set" ), QStringLiteral( "bdot500" ) ).toString();
    const QString kind = info.value( QStringLiteral( "kind" ) ).toString();
    const QString name = info.value( QStringLiteral( "name" ) ).toString();
    auto *layer = new QgsVectorLayer( QStringLiteral( "%1|layername=%2" ).arg( path, name ), info.value( QStringLiteral( "label" ) ).toString(), QStringLiteral( "ogr" ) );
    if ( !layer->isValid() )
    {
      qInfo() << "WorkField [WF-UM-OBJECTS]: warstwa niepoprawna:" << name << path;
      delete layer;
      continue;
    }
    finishLayer( layer, set, info.value( QStringLiteral( "key" ) ).toString(), kind );
    QgsLayerMetadata metadata = layer->metadata();
    metadata.setTitle( layer->name() );
    metadata.setAbstract( previewNote() );
    QStringList rights { tr( "Źródło: Urząd m.st. Warszawy (mapa.um.warszawa.pl), pobrano %1" ).arg( result.value( QStringLiteral( "date" ) ).toString() ), fullDataNote(), kTermsUrl };
    if ( set == QLatin1String( "gestorzy" ) )
      rights.insert( 1, tr( "Właściciel zbioru: %1; %2" ).arg( ownerName( info.value( QStringLiteral( "key" ) ).toString() ), ownersNote() ) );
    metadata.setRights( rights );
    layer->setMetadata( metadata );
    layer->setCustomProperty( QStringLiteral( "workfield/umObjects" ), path );
    const QString key = info.value( QStringLiteral( "key" ) ).toString();
    created << TreeItem { layer, set, key, elementOf( name, set, key, kind ), kind };
  }
  if ( created.isEmpty() )
    return 0;
  // grupa na górze drzewa: obiekty widać nad podkładami; w niej zbiory i zwinięte pozycje
  const QString groupName = result.value( QStringLiteral( "group" ) ).toString();
  buildTree( project->layerTreeRoot(), 0, groupName.isEmpty() ? tr( "Mapa zasadnicza UM (%1)" ).arg( result.value( QStringLiteral( "date" ) ).toString() ) : groupName, created, project, true );
  return created.size();
}

int UmMapObjects::organizeLayers( QgsProject *project ) const
{
  if ( !project )
    return 0;
  QgsLayerTreeGroup *root = project->layerTreeRoot();
  int done = 0;
  const QList<QgsLayerTreeNode *> children = root->children();
  for ( QgsLayerTreeNode *node : children )
  {
    QgsLayerTreeGroup *group = QgsLayerTree::isGroup( node ) ? QgsLayerTree::toGroup( node ) : nullptr;
    if ( !group )
      continue;
    const QList<QgsLayerTreeLayer *> layers = group->findLayers();
    if ( layers.isEmpty() )
      continue;
    // tylko grupy z samymi warstwami z mapy UM: cudzych grup nie ruszamy
    QList<TreeItem> items;
    bool ours = true;
    for ( QgsLayerTreeLayer *l : layers )
    {
      TreeItem item;
      if ( !treeItemOf( qobject_cast<QgsVectorLayer *>( l->layer() ), item ) )
      {
        ours = false;
        break;
      }
      items << item;
    }
    if ( !ours )
      continue;
    const int index = root->children().indexOf( group );
    const QString name = group->name();
    const bool expanded = group->isExpanded();
    const bool visible = group->itemVisibilityChecked();
    // najpierw nowe węzły, potem usunięcie starej grupy: warstwa cały czas jest w drzewie, więc projekt jej nie usuwa
    QgsLayerTreeGroup *rebuilt = buildTree( root, index, name, items, project, false );
    rebuilt->setExpanded( expanded );
    rebuilt->setItemVisibilityChecked( visible );
    root->removeChildNode( group );
    ++done;
  }
  qInfo() << "WorkField [WF-UM-OBJECTS]: uporządkowano grup:" << done;
  return done;
}

QVariantList UmMapObjects::downloadedLayers( QgsProject *project ) const
{
  QVariantList out;
  if ( !project )
    return out;
  const QMap<QString, QgsMapLayer *> layers = project->mapLayers();
  for ( QgsMapLayer *layer : layers )
  {
    QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer );
    if ( !vl || vl->customProperty( QStringLiteral( "workfield/umObjects" ) ).toString().isEmpty() )
      continue;
    out << QVariantMap { { QStringLiteral( "id" ), vl->id() }, { QStringLiteral( "name" ), vl->name() } };
  }
  return out;
}

int UmMapObjects::restyleLayers( QgsProject *project ) const
{
  int done = 0;
  if ( !project )
    return 0;
  const QMap<QString, QgsMapLayer *> layers = project->mapLayers();
  for ( QgsMapLayer *layer : layers )
  {
    QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer );
    if ( !vl || vl->customProperty( QStringLiteral( "workfield/umObjects" ) ).toString().isEmpty() )
      continue;
    QString set = vl->customProperty( QStringLiteral( "workfield/umSet" ) ).toString();
    QString key = vl->customProperty( QStringLiteral( "workfield/umKey" ) ).toString();
    QString kind = vl->customProperty( QStringLiteral( "workfield/umKind" ) ).toString();
    if ( set.isEmpty() )
    {
      // warstwy z pierwszej wersji (30.12, 12:36): zbiór i rodzaj z nazwy warstwy w pliku
      const QString source = vl->source();
      const int at = source.indexOf( QLatin1String( "layername=" ) );
      if ( at < 0 || !partsOfLayerName( source.mid( at + 10 ).section( QLatin1Char( '|' ), 0, 0 ), set, key, kind ) )
        continue;
    }
    finishLayer( vl, set, key, kind );
    vl->triggerRepaint();
    ++done;
  }
  qInfo() << "WorkField [WF-UM-OBJECTS]: nowy styl dla" << done << "warstw";
  return done;
}
