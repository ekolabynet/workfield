/***************************************************************************
  narzedziaprojektu.h - NarzedziaProjektu

 ---------------------
 WorkField: czasowniki do budowania i doposazania projektu, wystawione do QML.

 Powod istnienia. Do 17.08.2026 kazda zmiana struktury projektu — warstwa,
 tabela zalacznikow, relacja, zakladka formularza, widget pola — byla
 skryptem PyQGIS uruchamianym w konsoli QGIS Desktop. W terenie oznaczalo to
 „wracaj do biura". WorkField jest budowany bez Pythona (vcpkg/ports/qgis:
 -DWITH_PYTHON=OFF, brak cechy bindings), ale CALE API, ktorego te skrypty
 uzywaly, jest w QGIS core — a QGIS core siedzi w aplikacji. Brakowalo
 wylacznie Q_INVOKABLE.

 Ta klasa jest tym brakujacym kawalkiem: cienka warstwa czasownikow, bez
 wlasnej logiki i bez wiedzy o tym, po co ktos ich uzywa. Sens skladaja
 dopiero przepisy — pliki JSON czytane z karty (patrz docs/WYPOSAZENIE.md).
 Dzieki temu nowe narzedzie jest plikiem, a nie kolejnym buildem Androida.

 Inwentarz czasownikow powstal z przejrzenia skryptow w skrypty/ i zamyka
 sie w okolicach dwudziestu pozycji.

 Patrz docs/WYPOSAZENIE.md.
 ***************************************************************************/

#ifndef NARZEDZIAPROJEKTU_H
#define NARZEDZIAPROJEKTU_H

#include <QObject>
#include <QVariantList>
#include <QVariantMap>

#include <qgsproject.h>
#include <qgsvectorlayer.h>

/**
 * \ingroup core
 */
class NarzedziaProjektu : public QObject
{
    Q_OBJECT

    //! [WF-NEW-LAYER] Bumped whenever a layer's data source is moved; QML bindings
    //! that show where a layer's data lives depend on it and re-read the source.
    Q_PROPERTY( int dataSourcesRevision READ dataSourcesRevision NOTIFY dataSourcesRevisionChanged )

  public:
    explicit NarzedziaProjektu( QObject *parent = nullptr );

    //! [WF-NEW-LAYER] See the property of the same name.
    int dataSourcesRevision() const { return mDataSourcesRevision; }

    // ------------------------------------------------------------- pola i formularz

    //! Alias (opis) pola widoczny w formularzu i na wydruku.
    Q_INVOKABLE bool alias( QgsVectorLayer *warstwa, const QString &pole, const QString &tekst ) const;

    /**
     * Widget edycyjny pola: \a typ to nazwa widgetu QGIS ("TextEdit", "Hidden",
     * "ValueMap", "ExternalResource", "DateTime", "CheckBox", "Range"...),
     * \a opcje to jego konfiguracja.
     */
    Q_INVOKABLE bool widget( QgsVectorLayer *warstwa, const QString &pole, const QString &typ, const QVariantMap &opcje = QVariantMap() ) const;

    /**
     * Wartosc domyslna pola jako wyrazenie QGIS. \a przyAktualizacji = true
     * przelicza ja przy kazdej edycji obiektu (tak liczy sie SZEROKOSC_M).
     */
    Q_INVOKABLE bool wartoscDomyslna( QgsVectorLayer *warstwa, const QString &pole, const QString &wyrazenie, bool przyAktualizacji = false ) const;

    /**
     * Ograniczenie MIEKKIE: ostrzega, nie blokuje zapisu. Twarde ograniczenia
     * w terenie sa zakazane — rekord ma wyjsc z pola nawet niedoskonaly.
     */
    Q_INVOKABLE bool ograniczenieMiekkie( QgsVectorLayer *warstwa, const QString &pole, const QString &wyrazenie, const QString &opis ) const;

    //! Wyrazenie wyswietlania obiektu (podpis na liscie i w tytule formularza).
    Q_INVOKABLE bool wyrazenieWyswietlania( QgsVectorLayer *warstwa, const QString &wyrazenie ) const;

    /**
     * Uklad formularza z zakladkami. \a zakladki to lista map:
     *   { "tytul": "Pomiary", "pola": ["OBW_5", "OBW_130"] }
     *   { "tytul": "Zalaczniki", "relacja": "<id relacji>" }
     * Pola nieistniejace sa pomijane po cichu — przepis moze byc szerszy
     * niz warstwa, na ktora go zakladamy.
     */
    Q_INVOKABLE bool ukladFormularza( QgsVectorLayer *warstwa, const QVariantList &zakladki ) const;

    //! Ukrywa formularz potwierdzenia po zapisie (QGIS pyta, QField nie ma gdzie).
    Q_INVOKABLE bool bezPotwierdzenia( QgsVectorLayer *warstwa ) const;

    // ------------------------------------------------------------------- relacje

    /**
     * Zaklada relacje rodzic -> dziecko. \a opis:
     *   id           QString  identyfikator relacji (nadawany, nie losowany)
     *   nazwa        QString  tytul widoczny w formularzu
     *   rodzic       QString  nazwa albo id warstwy-rodzica
     *   dziecko      QString  nazwa albo id warstwy-dziecka
     *   poleDziecka  QString  klucz obcy w dziecku (np. ID_RODZICA)
     *   poleRodzica  QString  pole rodzica, na ktore wskazuje (np. fid)
     *   kompozycja   bool     true = kasowanie rodzica kasuje dzieci
     *
     * Zwraca identyfikator relacji albo pusty string. Idempotentna: relacja
     * o tym samym id nie jest zakladana drugi raz.
     */
    Q_INVOKABLE QString relacja( QgsProject *projekt, const QVariantMap &opis ) const;

    // ---------------------------------------------------------------- projekt

    //! Wlasciwosc projektu, np. ("Digitizing", "AvoidIntersectionsMode", 2).
    Q_INVOKABLE bool wlasciwosc( QgsProject *projekt, const QString &grupa, const QString &klucz, const QVariant &wartosc ) const;

    //! Odczyt wlasciwosci projektu; nieprawidlowy QVariant, gdy brak.
    Q_INVOKABLE QVariant czytajWlasciwosc( QgsProject *projekt, const QString &grupa, const QString &klucz ) const;

    //! Zmienna projektu widoczna w wyrazeniach jako @nazwa.
    Q_INVOKABLE bool zmiennaProjektu( QgsProject *projekt, const QString &nazwa, const QVariant &wartosc ) const;

    //! Wlasciwosc niestandardowa warstwy — tedy idzie m.in. konwencja nazw zdjec.
    Q_INVOKABLE bool wlasciwoscWarstwy( QgsMapLayer *warstwa, const QString &klucz, const QVariant &wartosc ) const;

    /**
     * Przyciaganie. \a ustawienia: wlaczone(bool), tryb(int: 1 aktywna,
     * 2 wszystkie, 3 zaawansowane), typ(int: flagi 1 wierzcholek, 2 odcinek,
     * 4 obszar), tolerancja(double), jednostka(int: 0 warstwa, 1 piksele,
     * 2 projekt), przeciecia(bool).
     */
    Q_INVOKABLE bool przyciaganie( QgsProject *projekt, const QVariantMap &ustawienia ) const;

    /**
     * Biezace ustawienia przyciagania — para do `przyciaganie()`.
     *
     * Te same klucze co przy zapisie: `wlaczone`, `tryb`, `typ`,
     * `tolerancja`, `jednostka`, `przeciecia`. Jednostka jako LICZBA
     * (0 warstwa, 1 piksele, 2 mapa), nie slownie — bo wraca do
     * `przyciaganie()`, ktora chce liczby.
     *
     * Osobny czasownik, bo `snappingConfig` nie wystawia tolerancji do
     * QML, a `stanProjektu` przy okazji przemiata wszystkie warstwy.
     */
    Q_INVOKABLE QVariantMap ustawieniaPrzyciagania( QgsProject *projekt ) const;

    /**
     * Unikanie nakladania poligonow. \a tryb: 0 wolno, 1 warstwa aktywna,
     * 2 lista warstw. \a nazwyWarstw pusta przy trybie 2 = wszystkie
     * edytowalne warstwy poligonowe projektu.
     */
    Q_INVOKABLE bool unikajNakladania( QgsProject *projekt, int tryb, const QStringList &nazwyWarstw = QStringList() ) const;

    // ---------------------------------------------------------------- warstwy

    /**
     * Zaklada pusty projekt: katalog \a korzen/\a nazwa, w nim projekt.qgs
     * z ustawionym ukladem wspolrzednych i tytulem. Zwraca sciezke pliku
     * projektu albo pusty string.
     *
     * To jest rusztowanie pod przepis: aplikacja wczytuje ten pusty projekt
     * (iface.loadFile), a po sygnale loadProjectEnded interpreter przepisu
     * dokłada do niego warstwy, relacje i ustawienia. Nie uzywamy
     * ProjectUtils::createProject, bo ono narzuca wlasny katalog
     * ("Created Projects") i EPSG:3857 — obok konwencji magazynu.
     */
    Q_INVOKABLE QString nowyProjekt( const QString &korzen, const QString &nazwa, const QString &crsAuthId = QStringLiteral( "EPSG:2178" ) ) const;

    /**
     * Katalog, w ktorym rodza sie nowe zadania: <korzen>/wydania, a gdy go
     * nie ma — <korzen>/wymiana (stare drzewa), a gdy i tego nie ma — sam
     * korzen. Ta sama regula co ProcesyStudio::nowyZSzablonu (docs/MAGAZYN.md).
     *
     * Osobny czasownik, bo FileUtils::fileExists() wymaga isFile() i na
     * katalogu zwraca false — zadanie ladowalo przez to w korzeniu magazynu.
     */
    Q_INVOKABLE QString katalogZadan( const QString &korzen ) const;

    /**
     * Katalog z szablonami: pierwszy istniejacy z "Szablony", "szablony",
     * "templates" pod \a korzen; gdy zadnego nie ma — pusty string.
     * Na telefonie korzen narzuca system, a nazwa katalogu bywa rozna
     * w zaleznosci od tego, czym magazyn byl zakladany.
     */
    Q_INVOKABLE QString katalogSzablonow( const QString &korzen ) const;

    /**
     * Przenosi warstwe do grupy w drzewie warstw, zakladajac grupe w razie
     * potrzeby. Grupy sluza do chowania tabel pomocniczych (Zalaczniki,
     * Slowniki), zeby nie zasmiecaly panelu w terenie.
     */
    Q_INVOKABLE bool doGrupy( QgsProject *projekt, QgsMapLayer *warstwa, const QString &grupa, bool zwinieta = true, bool widoczna = false ) const;

    /**
     * Przesuwa warstwe o jedna pozycje w drzewie: \a wGore = wyzej.
     *
     * Kolejnosc w drzewie to kolejnosc rysowania — warstwa wyzej zaslania
     * te pod soba. Do 18.09.2026 nie bylo jak jej zmienic z aplikacji:
     * warstwy ustawialy sie w kolejnosci dodawania i tyle. Przy rysunku
     * CAD pod ortofotomapa to znaczylo, ze podkladu nie widac.
     *
     * Przesuwa W OBREBIE RODZICA: warstwa w grupie nie wyskoczy z niej
     * przypadkiem. Na krancu nie robi nic i zwraca false.
     */
    Q_INVOKABLE bool przesunWarstwe( QgsProject *projekt, QgsMapLayer *warstwa, bool wGore ) const;

    /**
     * Warstwa na SAM DOL swojej grupy (albo korzenia). Podklad ma byc POD
     * danymi - inaczej ortofoto zasłania to, co zebrano w terenie.
     */
    Q_INVOKABLE bool naDol( QgsProject *projekt, QgsMapLayer *warstwa ) const;

    //! Cala grupa (np. "NMT") na sam dol drzewa warstw.
    Q_INVOKABLE bool grupaNaDol( QgsProject *projekt, const QString &nazwaGrupy ) const;

    /**
     * Eksport projektu do DXF - odpowiednik "Projekt > Import/Eksport >
     * Eksportuj projekt do DXF" z QGIS desktop (QgisApp::dxfExport).
     * Czyta TE SAME ustawienia co okno QGIS: wpisy projektu dxf/last*
     * i wlasciwosci warstw lastDxfOutputAttribute itd. Warstwy z grupy
     * "Rysunek CAD" pomijane, chyba ze \a zRysunkiem.
     * Pusta \a sciezka = <projekt>/export/<nazwa>_<RRRRMMDD_GGMM>.dxf.
     * Zwraca {plik, warstwy, obiekty, uwagi} albo {blad}.
     */
    Q_INVOKABLE QVariantMap eksportujDxf( QgsProject *projekt, const QString &sciezka = QString(), bool zRysunkiem = false ) const;

    /**
     * WorkFieldGIS 22.10.2026 [WF-EKSPORT-CAD] — eksport do CAD z danymi GIS.
     *
     * Rysunek DXF, w ktorym kazdy obiekt niesie swoje dane (rdzen WorkFieldCAD,
     * src/core/wfcad): w CAD-zie mozna je ogladac, kolorowac i opisywac
     * (wf.lsp), a zmiany z rysunku wracaja do bazy bez straty. Rozni sie od
     * eksportujDxf: tamto daje wyglad (symbole QGIS), to — dane.
     *
     * Baza projektu (plikDanych) jest otwarta, z dziennikiem WAL, wiec rysunek
     * powstaje z ZAPIECZETOWANEJ kopii (ta sama droga co „Tylko dane”), ktora
     * zostaje obok: do niej wraca rysunek z CAD-a. W katalogu:
     *   <baza>.dxf, <baza>.gpkg (kopia), wf.lsp, CZYTAJ.txt.
     * Warstwy w EPSG:4326 dostaja w rysunku PL-2000 (strefa z polozenia danych).
     *
     * Pusty \a katalog = <projekt>/export/<nazwa>_CAD_<RRRRMMDD_GGMMSS>.
     * Zwraca {katalog, plik, baza, md5, uklad, warstw, obiektow, encji, straty,
     * uwagi} albo {blad}.
     */
    Q_INVOKABLE QVariantMap eksportujDoCad( QgsProject *projekt, const QString &katalog = QString() ) const;


    /**
     * Warstwy ROBOCZE projektu — te, na ktorych sie zbiera dane.
     * Pomija tabele zalacznikow (ZAL_), warstwy odniesienia (REF_),
     * tylko-do-odczytu i bezgeometryczne. Zwraca liste map:
     *   nazwa      QString
     *   geometria  QString  "Punkt" | "Linia" | "Poligon"
     *   punktowa   bool
     *
     * Osobny czasownik, bo QML nie ma jak bezpiecznie odroznic warstwy
     * wektorowej od rastrowej — rzutowanie robimy po stronie C++.
     */
    Q_INVOKABLE QVariantList warstwyRobocze( QgsProject *projekt ) const;

    //! Warstwa projektu po nazwie; nullptr, gdy nie ma.
    Q_INVOKABLE QgsVectorLayer *warstwaPoNazwie( QgsProject *projekt, const QString &nazwa ) const;

    /**
     * Dosypuje tabele z innego GeoPackage (slowniki gatunkow, taksony,
     * wskazniki). Nie rusza tabel, ktore juz sa. Zwraca liczbe skopiowanych.
     */
    Q_INVOKABLE int dosypTabele( const QString &zrodloGpkg, const QString &celGpkg, const QStringList &tabele ) const;

    // -------------------------------------------------------------- geometria

    /**
     * Scala czesci obiektu wieloczesciowego w jedna (unia). Zwraca mape:
     *   ok           bool
     *   partsBefore  int
     *   partsAfter   int
     *   message      QString
     *
     * Gdy czesci sie nie stykaja, unia nadal ma wiecej niz jedna czesc —
     * wtedy nic nie zapisujemy i mowimy to wprost.
     */
    Q_INVOKABLE QVariantMap mergeParts( QgsVectorLayer *layer, QgsFeatureId fid, bool write = true ) const;

    /**
     * Rozdziela obiekt wieloczesciowy na osobne obiekty. Pierwsza czesc
     * zostaje na istniejacym fid, pozostale staja sie nowymi obiektami
     * z kopia atrybutow (klucze glowne wyzerowane). Zwraca mape:
     *   ok       bool
     *   parts    int           na ile czesci rozdzielono
     *   created  QVariantList  fid nowych obiektow
     *   message  QString
     *
     * Zalaczniki zostaja przy pierwotnym obiekcie.
     */
    Q_INVOKABLE QVariantMap splitParts( QgsVectorLayer *layer, QgsFeatureId fid, bool write = true ) const;


    /**
     * Diagnoza geometrii obiektu. Zwraca mape:
     *   ok              bool   udalo sie sprawdzic (obiekt istnieje, ma geometrie)
     *   wazna           bool   geometria poprawna wg GEOS
     *   wieloczesciowa  bool
     *   czesci          int
     *   bledy           lista map { opis, maMiejsce, x, y }
     *   opis            QString  zdanie do pokazania czlowiekowi
     *
     * Miejsce bledu (x, y w ukladzie warstwy) jest tu najwazniejsze:
     * pozwala pokazac, GDZIE geometria sie przecina, zamiast informowac,
     * ze cos jest nie tak. Osemki na malym ekranie nie widac.
     */
    Q_INVOKABLE QVariantMap sprawdzGeometrie( QgsVectorLayer *warstwa, QgsFeatureId fid ) const;

    /**
     * Naprawa geometrii obiektu (makeValid). Zwraca mape:
     *   ok             bool   naprawiono i zapisano
     *   bylaWazna      bool   nie bylo czego naprawiac
     *   czesciPrzed    int
     *   czesciPo       int
     *   wymagaPodzialu bool   naprawa daje wiecej czesci, niz warstwa przyjmie
     *   opis           QString
     *
     * \a zapisz = false liczy skutek bez dotykania danych — do pokazania
     * w pytaniu "naprawic?" zanim czlowiek sie zgodzi.
     */
    Q_INVOKABLE QVariantMap naprawGeometrie( QgsVectorLayer *warstwa, QgsFeatureId fid, bool zapisz = true ) const;

    /**
     * Zlaczenie obiektow w jeden. Geometrie sumuje (combine), atrybuty
     * zostaja z PIERWSZEGO fid na liscie, pozostale obiekty sa kasowane.
     * Zwraca mape:
     *   ok        bool
     *   fid       QgsFeatureId  obiekt, ktory zostal
     *   zlaczono  int           ile obiektow weszlo
     *   czesci    int           ile czesci ma wynik
     *   opis      QString
     *
     * Gdy obiekty sie nie stykaja, a warstwa jest jednoczesciowa —
     * nie zapisujemy nic i mowimy dlaczego.
     */
    Q_INVOKABLE QVariantMap polaczObiekty( QgsVectorLayer *warstwa, const QVariantList &fidy, bool zapisz = true ) const;

    // ---------------------------------------------------------------- stempel

    /**
     * Stempel wyposazenia z GeoPackage: mapa modul -> { wersja, data, zrodlo }.
     * Tabela WF_WYPOSAZENIE nie jest rejestrowana w gpkg_contents, wiec nie
     * pokazuje sie jako warstwa. Jedzie w teren z danymi i wraca ze zwrotem.
     */
    Q_INVOKABLE QVariantMap stempel( const QString &gpkg ) const;

    //! Wpisuje albo aktualizuje wpis stempla.
    Q_INVOKABLE bool stempluj( const QString &gpkg, const QString &modul, int wersja, const QString &zrodlo, const QString &przez = QString() ) const;

    //! Usuwa wpis stempla (zdjecie modulu).
    Q_INVOKABLE bool odstempluj( const QString &gpkg, const QString &modul ) const;

    // ------------------------------------------------------------------ pliki

    /**
     * Kopia zapasowa pliku obok oryginalu, z sufiksem .bak_RRRRMMDD_GGMMSS.
     * Zwraca sciezke kopii albo pusty string. Kopiujemy, nie przenosimy.
     *
     * UWAGA: to jest zwykle kopiowanie pliku i NIE nadaje sie na migawke
     * bazy. Otwarty GPKG ma dziennik `-wal`; kopia samego `.gpkg` gubi
     * najswiezsze transakcje albo wychodzi rozdarta. Do wysylki sluzy
     * migawkaBazy() ponizej. Ta funkcja zostaje dla plikow tekstowych
     * i dla kopii przed doposazeniem.
     */
    Q_INVOKABLE QString kopiaZapasowa( const QString &sciezka ) const;

    /**
     * ZAPIECZETOWANA migawka bazy GeoPackage — do wysylki i do zwrotu.
     *
     * Trzy rzeczy, ktorych kopiaZapasowa() nie robi, a bez ktorych migawka
     * jest tylko plikiem o zbiegu okolicznosci podobnym do bazy:
     *
     *  1. `PRAGMA wal_checkpoint(TRUNCATE)` PRZED kopiowaniem — dziennik
     *     wchodzi do pliku glownego, wiec kopia niesie wszystko, co zapisane.
     *  2. Kopia POZA katalog projektu. Cztery pliki `.bak_*` w katalogu, ktory
     *     jedzie w teren, to nie kopia zapasowa tylko balast (pulapka nr 6
     *     z 21.08).
     *  3. `PRAGMA quick_check` NA KOPII plus suma md5 obok. Migawka, ktora
     *     sama siebie nie sprawdza, mowi "udalo sie" rowniez wtedy, gdy nie.
     *     Kopia, ktora nie przejdzie sprawdzenia, jest kasowana — lepiej
     *     brak migawki niz migawka, ktorej nie da sie odtworzyc.
     *
     * Zwraca mape: ok, sciezka, nazwa, md5, bajty, blad.
     */
    Q_INVOKABLE QVariantMap migawkaBazy( const QString &gpkg, const QString &katalogDocelowy ) const;

    // ------------------------------------------------ [WF-VALUE-UNIFY] 12.12.2026
    //
    // Piotr (12.12, T8): review the values of a field and fix typos. Values
    // are grouped by similarity; a replacement is one edit session with a
    // database snapshot before it.

    /**
     * Text fields of \a layer that can be edited: list of maps {name, label}.
     */
    Q_INVOKABLE QVariantList unifyTextFields( QgsVectorLayer *layer ) const;

    /**
     * All non-empty values of \a fieldName with their feature counts, grouped
     * by similarity. List of maps {values: [{value, count}], total, similar},
     * groups with more than one value first.
     */
    Q_INVOKABLE QVariantList fieldValueGroups( QgsVectorLayer *layer, const QString &fieldName ) const;

    /**
     * Sets \a fieldName to \a toValue in every feature whose value is one of
     * \a fromValues. Snapshot of the GeoPackage before, one edit session.
     * Returns a map: ok, opis, zmienione, kopia.
     */
    Q_INVOKABLE QVariantMap replaceFieldValues( QgsVectorLayer *layer, const QString &fieldName, const QStringList &fromValues, const QString &toValue );

    /**
     * [WF-LAYER-TABLE] 12.12.2026 — the text of the compact attribute table in
     * one read, without geometry: { columns: [{name, label}], rows: [{fid,
     * values: [text, …]}], total, truncated }. Values formatted as in the form
     * (value maps, dates); hidden fields left out; at most \a limit rows.
     */
    Q_INVOKABLE QVariantMap layerTableData( QgsVectorLayer *layer, int limit = 20000 ) const;

    /**
     * IMPORT warstwy wektorowej DO bazy projektu — decyzja z 21.08.2026.
     *
     * "Dodaj z pliku" na Androidzie PODPINA plik tam, gdzie lezy, zamiast go
     * zaimportowac. Stad siedem plikow GPKG w katalogu jednego zlecenia
     * (notatka z 20.08) i stad warstwa, ktora znika po wyjeciu karty albo po
     * skopiowaniu samego katalogu projektu. Regula:
     *
     *   dane robocze  -> data.gpkg  (nieodtwarzalne, wracaja ze zwrotem)
     *   podklady      -> zostaja podpiete albo ida do support.gpkg
     *
     * \a zrodloUri moze byc sciezka albo sciezka z sufiksem "|layername=x".
     *
     * NIE NADPISUJE: gdy w celu jest juz warstwa o tej nazwie, zwraca blad
     * zamiast podmienic dane. Po skopiowaniu SPRAWDZA, czy warstwa naprawde
     * powstala i ile ma obiektow — liczba wraca w wyniku, zeby dalo sie ja
     * porownac z oryginalem, a nie tylko uwierzyc.
     *
     * \a bezObiektow = true kopiuje SAMA budowe tabeli (ogr2ogr -limit 0)
     * — tak duplikuje sie warstwe. [WF-DUPLIKAT-OPIS]
     *
     * Zwraca mape: ok, nazwa, obiektow, blad.
     */
    Q_INVOKABLE QVariantMap importujWarstwe( const QString &zrodloUri,
                                             const QString &celGpkg,
                                             const QString &nazwaDocelowa,
                                             bool bezObiektow = false ) const;

    /**
     * DUPLIKAT warstwy w bazie projektu — WorkField 6.10.2026.
     *
     * Projekt z uniwersalnego szablonu ma warstwe „punkty”; z niej robi sie
     * „drzewa”, „gniazda”. Nowa tabela ma wlasciwa nazwe od urodzenia, wiec
     * nic istniejacego nie jest przemianowywane.
     *
     * Tabela idzie przez importujWarstwe (nie nadpisuje, liczy po fakcie).
     * Gdy liczba obiektow nie zgadza sie z oryginalem, warstwa NIE wchodzi
     * do projektu — tabela zostaje w bazie do obejrzenia, niczego nie
     * kasujemy. Styl i formularz przechodza w calosci; relacje nie (to
     * rzecz projektu). Nowa warstwa staje zaraz pod oryginalem.
     *
     * \a nowaNazwa to nazwa TABELI: litery bez polskich znakow, cyfry, _.
     * Zwraca mape: ok, nazwa, obiektow, oczekiwano, styl, blad.
     */
    Q_INVOKABLE QVariantMap duplikujWarstwe( QgsProject *projekt, QgsVectorLayer *zrodlo,
                                             const QString &nowaNazwa, bool zObiektami = false ) const;

    /**
     * SKAD warstwa naprawde bierze dane — do pokazania czlowiekowi.
     *
     * Odkad "Dodaj z pliku" importuje do bazy projektu, pytanie "czy ta
     * warstwa siedzi juz w data.gpkg, czy nadal wisi na pliku z karty"
     * pada przy kazdym zleceniu. Dotad odpowiedz byla wylacznie w QGIS-ie
     * na komputerze, wiec w terenie nie bylo jej wcale.
     *
     * Adres wektorowy OGR ma postac "/a/b.gpkg|layername=x"; rozdzielamy go,
     * zeby dalo sie osobno pokazac plik i osobno tabele. Zrodla nieplikowe
     * (WMS, XYZ, PostGIS) nie maja sciezki — wtedy `plik` jest pusty
     * i pokazuje sie caly adres z `pelny`.
     *
     * Zwraca mape: ok, plik, warstwa, pelny, istnieje, wBazieProjektu.
     */
    Q_INVOKABLE QVariantMap zrodloWarstwy( QgsMapLayer *warstwa ) const;

    // ------------------------------------------------ [WF-NEW-LAYER] 23.10.2026
    //
    // Field tester's report (Pasymska, 23.10): new layers ended up in separate
    // files (Kran.gpkg, Przepusty.gpkg...), without photos and without
    // snapping, and table names had trailing spaces and Polish letters.
    // A new layer goes into the project database; an existing one can be
    // moved there afterwards.

    /**
     * TABLE name derived from a name typed by a person: no diacritics,
     * spaces and special characters become `_`, never starts with a digit.
     * The legend name stays as typed. Empty input gives "warstwa".
     */
    Q_INVOKABLE QString tableNameFor( const QString &text ) const;

    //! Whether the GeoPackage already contains a table of this name (case-insensitive).
    Q_INVOKABLE bool tableExists( const QString &gpkg, const QString &table ) const;

    /**
     * Sets up a freshly added layer: enables it for snapping and creates its
     * photo table (ZAL_) — for this layer only. Does not save the project.
     * Returns a map: ok, snapping, attachments (bool), attachmentsInfo.
     */
    Q_INVOKABLE QVariantMap setUpNewLayer( QgsProject *project, QgsVectorLayer *layer ) const;

    /**
     * Moves a layer from a separate file into the project database (plikDanych).
     *
     * Copies the table with importujWarstwe (never overwrites), compares the
     * feature counts, and only then re-points the layer's data source — style,
     * form, layer id and relations stay. THE ORIGINAL FILE IS LEFT UNTOUCHED.
     * Afterwards creates the photo table (ZAL_) for this layer. Does not save
     * the project. \a tableName: ASCII letters, digits, _.
     * Returns a map: ok, table, features, expected, previous, attachments, error.
     */
    Q_INVOKABLE QVariantMap moveLayerToProjectDatabase( QgsProject *project, QgsVectorLayer *layer, const QString &tableName );

    /**
     * WorkField 23.10.2026 [WF-BAD-LAYERS] — layers of the project that did not load.
     * One map per layer: name, id, source, table, kind:
     *   "attachments_orphan"   — photo layer (ZAL_) without table and without its parent layer → remove;
     *   "attachments_missing"  — photo layer without table, parent layer is there → recreate;
     *   "other"                — anything else → the user decides (remove or fix the source).
     */
    Q_INVOKABLE QVariantList invalidLayers( QgsProject *project ) const;

    /**
     * WorkField 23.10.2026 [WF-FITO-ONLY] — does the project do phytosociology?
     * True when it has one of the module's layers: gatunki, zdjecia_fito, platy,
     * platy_zalazki (layer name or table, any case). Only then the species
     * dictionary (wf_wskazniki.gpkg) is needed and asked for.
     */
    Q_INVOKABLE bool usesPhytosociology( QgsProject *project ) const;

    /**
     * WorkField 24.10.2026 [WF-IDENTITY] — identity of objects and attachments.
     * Reads only. List of { kind, layer, count }, kind one of:
     * missing_uuid_field, missing_parent_uuid_field, empty_uuid, repeated_uuid,
     * empty_parent_uuid, disagreeing_parent_uuid (PARENT_UUID says one parent,
     * the relation key another — never repaired automatically).
     * Working layers: editable GeoPackage tables, without WF_*, NIEBO_*, REF_*.
     */
    Q_INVOKABLE QVariantList identityIssues( QgsProject *project ) const;

    /**
     * WorkField 24.10.2026 [WF-IDENTITY] — fills EMPTY uuid and PARENT_UUID
     * where the fields already exist. No schema change. Run on project load.
     * Returns the number of values written.
     */
    Q_INVOKABLE int fillMissingIdentity( QgsProject *project );

    /**
     * WorkField 24.10.2026 [WF-IDENTITY] — the "Uzupełnij identyfikatory"
     * button: adds missing uuid / PARENT_UUID fields (TEXT), configures them
     * (default given once, hidden, new value on split and duplicate, alias),
     * fills empty values, gives a new uuid to repeats (the oldest row keeps
     * its own). Returns { ok, opis, fieldsAdded, valuesWritten }.
     */
    Q_INVOKABLE QVariantMap repairIdentity( QgsProject *project );

    /**
     * WorkFieldGIS 24.11.2026 [WF-AUTO-EQUIP] — what repairIdentity() would add
     * to the SCHEMA, without changing anything: layers missing the uuid field,
     * or the PARENT_UUID field of a photo table with a parent relation.
     * Returns { layers: [names], withData: [names of those that have objects],
     * files: [their GeoPackages], projectHasData: any data layer has objects }. Empty values in existing fields are not
     * here: fillMissingIdentity() fills them on every open anyway.
     */
    Q_INVOKABLE QVariantMap identityFieldsPlan( QgsProject *project ) const;

    /**
     * WorkFieldGIS 24.11.2026 [WF-AUTO-EQUIP] — repairIdentity() preceded by
     * copies: a sealed snapshot (migawkaBazy) of every GeoPackage from
     * identityFieldsPlan() and a copy of the project file, all into "kopie"
     * next to the project. A failed copy stops before any change.
     * Returns the map of repairIdentity() plus "kopie" (paths of the copies).
     */
    Q_INVOKABLE QVariantMap repairIdentityWithBackup( QgsProject *project );

    /**
     * WorkField 24.10.2026 [WF-IDENTITY] — the "Powiąż tabele zdjęć" button.
     * A photo table (ZAL_*) with no relation to a layer of objects: its photos
     * never show in a form. Linked to the layer whose photo table it is by
     * the attachments rule (same file); an empty table matching no layer is
     * removed from the project (the table stays in the file); the rest is
     * named for a human. Does not save the project.
     */
    Q_INVOKABLE QVariantMap linkAttachmentTables( QgsProject *project );

    /**
     * WorkField 23.10.2026 [WF-BAD-LAYERS] — repairs invalid photo layers: orphans are
     * removed from the project (with their relations), missing tables are created
     * again for the parent layer. With \a removeOthers also every other invalid layer
     * is removed. Does not save the project. Returns: ok, removed, recreated, left, opis.
     */
    Q_INVOKABLE QVariantMap repairInvalidLayers( QgsProject *project, bool removeOthers );

    //! [WF-BAD-LAYERS] Removes one invalid layer (by name) and its relations. Returns: ok, opis.
    Q_INVOKABLE QVariantMap removeInvalidLayer( QgsProject *project, const QString &layerName );

    /**
     * Plik z danymi projektu — ten GPKG, do ktorego wolno pisac dane
     * nieodtwarzalne. Regula z claude/DANE_workflow.md: nazwa "data.gpkg"
     * (albo "dane.gpkg" w starszych projektach), a gdy takiej nie ma —
     * ten plik, w ktorym siedzi najwiecej warstw. `support.gpkg`
     * i `wf_wskazniki.gpkg` sa wykluczone, bo to podklady i slownik.
     *
     * JEDNO miejsce, w ktorym ta regula jest zapisana. Woła ja takze
     * NieboDziennik.
     */
    /**
     * Zrzut stanu ŻYWEGO projektu — co aplikacja naprawdę widzi.
     *
     * Zwraca mapę z sekcjami: `warstwy`, `pomiar`, `dane`, `ostrzezenia`.
     * Wartości opisowe są **słownie**, nie liczbowo: `type=3` nic nie mówi
     * człowiekowi w rękawicach, a to właśnie ta liczba kosztowała dzień
     * terenu 25.08.2026.
     *
     * W C++, bo dwie potrzebne tu rzeczy są z QML niewidoczne:
     * `QgsVectorLayer::isEditable()` nie jest Q_INVOKABLE, a
     * `QgsSnappingConfig` nie ma odpowiednika w QML.
     */
    Q_INVOKABLE QVariantMap stanProjektu( QgsProject *projekt ) const;

    /**
     * WorkFieldGIS 24.11.2026 — [WF-CRS-REPROJECT] przelicza warstwę, do której
     * przy pustym układzie projektu trafiły stopnie WGS84 zamiast metrów
     * (SOŁTYKA CZWARTEK). Wszystko albo nic: każda geometria musi być w zakresie
     * stopni i po przeliczeniu leżeć w obszarze układu warstwy, inaczej nic się
     * nie zmienia. Przedtem migawka bazy w katalogu „kopie”, potem jedna sesja
     * edycji (dziennik WF_JOURNAL zapisuje stare geometrie). Wymaga prawidłowego
     * układu projektu. Zwraca { ok, opis, przeliczone, kopia }.
     */
    Q_INVOKABLE QVariantMap reprojectDegreesLayer( QgsProject *project, const QString &layerName );

    /**
     * WorkFieldGIS 24.11.2026 — [WF-OSM-VECTOR] obowiązkowy podkład: kafle wektorowe
     * OpenStreetMap (OpenFreeMap, schemat OpenMapTiles) w stylu „WFG Jasny” z wtyczki
     * WFG Urban Environment. Dodaje warstwę, jeśli jej nie ma (rozpoznaje ją po
     * własności „wfg/basemap” = „osm_vector”), i zawsze stawia ją na samym dole
     * legendy. Wołane przy „Nowy projekt”, „Zapisz” i „Zapisz jako”. Adres kafli
     * z TileJSON OpenFreeMap (jedno zapytanie na sesję, limit 4 s); bez sieci
     * warstwa nie powstaje i zostanie dodana przy następnym zapisie.
     * Zwraca { ok, opis, dodano, przeniesiono }.
     */
    Q_INVOKABLE QVariantMap ensureOsmVectorBasemap( QgsProject *project );

    /**
     * [WF-ESRI-HIDDEN] WorkFieldGIS 24.11.2026 — ustawia widoczność w legendzie
     * warstw o podanej nazwie (warstwa zostaje w projekcie, tylko zgaszona).
     * Zwraca liczbę zmienionych węzłów legendy.
     */
    Q_INVOKABLE int setLayerVisibleByName( QgsProject *project, const QString &layerName, bool visible );

    /**
     * [WF-CRS-DETECT] WorkFieldGIS 24.11.2026 — układ warstwy rozpoznany z wartości
     * współrzędnych (Polska: EPSG 4326, 3857, 2180, 2176–2179; też zamienione osie
     * i współrzędne lokalne rysunku przy 0,0). Tylko warstwy z plików lokalnych.
     * Zwykle wystarcza extent(); obiekty liczone są tylko przy rozjeździe w zasięgu
     * (np. rysunek z częścią obiektów przy 0,0), do 200 000 obiektów. Zwraca
     * { layerId, name, declared, detected, swapped, kind: ok|collision|outliers|
     * swapped|local|unknown|skip, total, inside, outside, local, zakres, extent
     * (główna część w układzie projektu, do przybliżenia), canConvert, opis }.
     */
    Q_INVOKABLE QVariantMap detectLayerCrs( QgsProject *project, const QString &layerId ) const;

    /**
     * [WF-CRS-DETECT] wszystkie warstwy z plików lokalnych. Zwraca { checked, ms,
     * entries: [ wynik detectLayerCrs dla rodzajów innych niż ok i skip ] }.
     */
    Q_INVOKABLE QVariantMap checkProjectCrs( QgsProject *project ) const;

    /**
     * [WF-CRS-DETECT] „transformacja w locie”: warstwa dostaje układ authid, dane
     * na dysku bez zmian (zostaje po zapisie projektu). Zwraca { ok, opis }.
     */
    Q_INVOKABLE QVariantMap assignLayerCrs( QgsProject *project, const QString &layerId, const QString &authid );

    /**
     * [WF-CRS-CONVERT] „konwersja”: kopia warstwy w nowej tabeli bazy projektu
     * (dane.gpkg), przeliczona z sourceAuthid do układu projektu, opcjonalnie
     * z zamianą osi. Obiekty poza obszarem układu źródłowego (np. przy 0,0) są
     * pomijane. Przed zapisem migawka bazy; liczniki rozstrzygają — niezgodność
     * zostawia warstwę w projekcie bez zmian. Nowa warstwa wchodzi w miejsce
     * starej (styl i widoczność przeniesione), oryginał zostaje na dysku.
     * Zwraca { ok, opis, tabela, zapisane, pominiete, layerId }.
     */
    Q_INVOKABLE QVariantMap convertLayerToProjectDb( QgsProject *project, const QString &layerId, const QString &sourceAuthid, bool swapAxes );

    Q_INVOKABLE QString plikDanych( QgsProject *projekt ) const;

    /**
     * [WF-PROJECT-DATABASE] 25.10.2026 — adds the project database.
     *
     * A project brought over from QGIS often has no data file: only
     * basemaps, or layers whose files stayed on the other computer. Then
     * tiles, working layers, the CAD drawing, photos and the equipment
     * stamp have nowhere to go (all of them write to `dane.gpkg`).
     *
     * Creates `dane.gpkg` next to the project file when it is missing.
     * When the project has no layer in which features can be created, it
     * also creates Punkty / Linie / Poligony there (fields opis, data;
     * photos and uuid as for any new layer) — an existing table of that
     * name is loaded, never replaced. Existing layers stay as they are.
     * A backup of the project file is made first; the project is saved.
     *
     * Returns `ok`, `opis` (one sentence for the user), `kopia`, `warstwy`.
     */
    Q_INVOKABLE QVariantMap addProjectDatabase( QgsProject *project );

    //! Zapisuje plik projektu na dysk (opakowanie na QgsProject::write).
    Q_INVOKABLE bool zapiszProjekt( QgsProject *projekt ) const;

    /**
     * Czyta plik tekstowy jako UTF-8. Osobny czasownik, bo
     * FileUtils::readFileContent zwraca QByteArray, ktore w QML jest
     * ArrayBufferem — a przepisy maja w sobie polskie znaki i ida przez
     * JSON.parse.
     */
    Q_INVOKABLE QString czytajTekst( const QString &sciezka ) const;

    /**
     * ODWROCENIE INTERPRETERA: czyta wczytany projekt i zwraca przepis.
     *
     * Dzieki temu szablon przestaje byc katalogiem do skopiowania, a staje
     * sie odczytanym opisem dobrego projektu — i dryf znika u zrodla, bo
     * nie ma czego kopiowac. Zwraca mape o ksztalcie, ktory konsumuje
     * QfPrzepis.zastosuj(); do JSON-a zamienia ja QML.
     *
     * Pomija podklady i rastry (to dane, nie struktura) oraz warstwy REF_,
     * ktore zaklada wtyczka. Pola `fid` nie wypisuje — zaklada je GeoPackage.
     */
    Q_INVOKABLE QVariantMap zrzucPrzepis( QgsProject *projekt ) const;

    //! Zapisuje tekst jako UTF-8 (np. workfield_klawisze.json obok projektu).
    Q_INVOKABLE bool zapiszTekst( const QString &sciezka, const QString &tresc ) const;

    /**
     * WorkField 8.10.2026 [WF-EKSPORT-DANYCH] — eksport „Tylko dane”.
     *
     * Kopiuje z katalogu projektu do katalogDocelowy to, czego nie da się
     * odtworzyć: bazy z obiektami (przez API kopii SQLite — z ostatnimi
     * zapisami z dziennika WAL — i z quick_check), zdjęcia, plik projektu,
     * ODGIK, DOMIARY, style, workfield_klawisze.json. Pomija: rastry (.tif,
     * .vrt, .jp2, .ecw… i GeoPackage z samymi kafelkami), kopie .przed_*
     * i katalog kopie/, katalog IN/, miniatury .qgz.png i .aux.xml,
     * wf_wskazniki.gpkg. Zakres ustalony z Piotrem 8.10.2026.
     *
     * proba=true niczego nie kopiuje, tylko liczy (do pytania przed eksportem).
     * Katalog docelowy musi nie istnieć albo być pusty. Obok danych zapisuje
     * _EKSPORT_DANYCH.txt z listą pominiętych plików.
     *
     * Zwraca {ok, katalog, plikow, bajty, bazy, pominietych, bajtyPominiete,
     * calosc, bledy, blad}.
     */
    Q_INVOKABLE QVariantMap eksportDanychProjektu( const QString &katalogProjektu, const QString &katalogDocelowy, bool proba ) const;

    /**
     * WorkField 8.10.2026 [WF-EKSPORT-PACZKA-KOMPUTER] — paczka ZIP na komputerze.
     *
     * Pakuje katalog projektu (albo, gdy tylkoDane, wynik eksportDanychProjektu
     * złożony w katalogu tymczasowym) do pliku plikZip. W archiwum jeden
     * katalog główny o nazwie projektu / paczki, podkatalogi zachowane.
     * Nie nadpisuje istniejącego pliku; paczka nie może powstać w projekcie.
     *
     * Zwraca {ok, sciezka, plikow, bajty, rozmiarZip, blad}.
     */
    Q_INVOKABLE QVariantMap spakujProjekt( const QString &katalogProjektu, const QString &plikZip, bool tylkoDane ) const;

  signals:
    //! [WF-NEW-LAYER] A layer's data source was moved.
    void dataSourcesRevisionChanged();

  private:
    //! [WF-NEW-LAYER] See dataSourcesRevision.
    int mDataSourcesRevision = 0;

    //! Indeks pola albo -1.
    static int indeksPola( const QgsVectorLayer *warstwa, const QString &pole );

    //! Warstwa po nazwie albo po identyfikatorze.
    static QgsVectorLayer *znajdzWarstwe( QgsProject *projekt, const QString &nazwaLubId );

    //! Zaklada tabele stempla, jesli jej nie ma. Zwraca powodzenie.
    static bool zapewnijTabeleStempla( const QString &gpkg );
};

#endif // NARZEDZIAPROJEKTU_H
