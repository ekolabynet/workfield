/***************************************************************************
                            qfappinterface.h
                              -------------------
              begin                : 10.12.2014
              copyright            : (C) 2014 by Matthias Kuhn
              email                : matthias.kuhn (at) opengis.ch
 ***************************************************************************/

/***************************************************************************
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 ***************************************************************************/

#ifndef QFAPPINTERFACE_H
#define QFAPPINTERFACE_H

#include <QObject>
#include <QPointF>
#include <QPointer>
#include <QQmlComponent>
#include <QStandardItemModel>

class QfAppController;
class QgsRectangle;
class QgsFeature;
class QQuickItem;
class QQmlEngine;
class QfXmlHttpRequest;

/**
 * \brief App interface made available in QML as `iface`.
 * \ingroup core
 */
class QgsQuickMapSettings;
class QgsVectorLayer;
class QgsMapLayer;
class QgsProject;

class QfAppInterface : public QObject
{
    Q_OBJECT

  public:
    explicit QfAppInterface( QQmlEngine *engine, QfAppController *controller = nullptr );
    QfAppInterface()
    {
      // You shouldn't get here, this constructor only exists that we can register it as a QML type
      Q_ASSERT( false );
    }

    /**
     * Imports a compressed project from a given URL and place the content into the Imported Projects
     * folder.
     * \param url the http/https URL where the project's compressed ZIP file is
     * \param url the title of the project being imported
     * \param loadOnImport set to TRUE to load the project on successful import
     */
    Q_INVOKABLE void importUrl( const QString &url, const QString &title = QString(), bool loadOnImport = false );

    //! Returns TRUE is a project was passed on when launching QField.
    Q_INVOKABLE bool hasProjectOnLaunch() const;

    /**
     * Loads a project file or standalone dataset.
     *
     * \param path the project file (.qgs or .qgz) or standalone dataset path
     * \param name a project name (if left empty, the project file will be used instead)
     */
    Q_INVOKABLE bool loadFile( const QString &path, const QString &name = QString() );

    //! Saves the currently opened project.
    Q_INVOKABLE bool saveProject();

    //! Saves the currently opened project under \a path.
    Q_INVOKABLE bool saveProjectAs( const QString &path );

    //! Clears the current project and writes a blank one at \a path.
    Q_INVOKABLE bool createBlankProject( const QString &path );

    //! Recursively removes a project folder at \a path. Refuses template masters.
    Q_INVOKABLE bool removeProjectFolder( const QString &path );

    //! Returns the current project title.
    Q_INVOKABLE QString projectTitle() const;

    //! Sets the current project \a title.
    Q_INVOKABLE void setProjectTitle( const QString &title );

    //! Returns the current project CRS authid (e.g. EPSG:2180).
    Q_INVOKABLE QString projectCrsAuthid() const;

    //! Returns the current project CRS description.
    Q_INVOKABLE QString projectCrsDescription() const;

    //! Sets the project CRS from \a authid, returns false when invalid.
    Q_INVOKABLE bool setProjectCrs( const QString &authid );

    //! Writes \a content into a text file at \a path.
    Q_INVOKABLE bool writeTextFile( const QString &path, const QString &content );

    //! Returns the user-preferred data directory, or empty when unset/invalid.
    Q_INVOKABLE QString preferredDataDir() const;

    //! Persists the user-preferred data directory (empty clears the preference).
    Q_INVOKABLE void setPreferredDataDir( const QString &path );

    //! Returns free space at \a path in gigabytes.
    Q_INVOKABLE double storageFreeGb( const QString &path ) const;

    //! Effective data root: canonical projects base — the same directory the
    //! project lists read from and the Java-side import writes to.
    Q_INVOKABLE QString dataRoot() const;

    /**
     * WorkFieldGIS 22.10.2026 — miejsca na projekty: pamięć telefonu i karta SD.
     * Karta to WŁASNY katalog aplikacji na karcie (getExternalFilesDirs) —
     * zapis bez żadnych uprawnień, także na Androidzie 11+. W każdym miejscu
     * zakładany jest katalog „Imported Projects”.
     * Zwraca listę {rodzaj: "telefon"|"karta", nazwa, korzen, katalog, wolneGb, projektow},
     * najpierw telefon.
     */
    Q_INVOKABLE QVariantList miejscaProjektow() const;

    //! Zapamiętane miejsce nowych projektów: "", "telefon" albo "karta".
    Q_INVOKABLE QString miejsceDomyslne() const;

    //! Zapamiętuje miejsce nowych projektów na stałe (QSettings).
    Q_INVOKABLE void ustawMiejsceDomyslne( const QString &rodzaj );

    //! Wybór tylko do końca tej sesji — gdy użytkownik nie chciał zapamiętać.
    Q_INVOKABLE void ustawMiejsceSesji( const QString &rodzaj );

    //! Czy zapytać, gdzie zakładać projekty: jest karta, nic nie zapamiętano i nie wybrano w tej sesji.
    Q_INVOKABLE bool trzebaZapytacOMiejsce() const;

    //! Katalog „Imported Projects” dla nowych projektów i importów (bez końcowego /).
    //! Gdy wybranej karty nie ma (wyjęta) — pamięć telefonu.
    Q_INVOKABLE QString katalogNowychProjektow() const;

    //! Czy ścieżka leży na karcie SD.
    Q_INVOKABLE bool naKarcie( const QString &sciezka ) const;

    //! WorkFieldGIS 22.10.2026 — „mój domyślny układ” nowych projektów (QSettings); bez ustawienia EPSG:2178.
    Q_INVOKABLE QString domyslnyUklad() const;

    //! Zapamiętuje „mój domyślny układ”. Odmawia (false) dla układu nieznanego.
    Q_INVOKABLE bool ustawDomyslnyUklad( const QString &authid );

    //! Opis układu („ETRF2000-PL / CS2000/21”) albo pusty tekst, gdy układ jest nieznany.
    Q_INVOKABLE QString opisUkladu( const QString &authid ) const;

    //! One-time cleanup after the 2026-08 storage audit: moves directories
    //! mistakenly created inside the legacy .../QField/ resource dir into the
    //! canonical base. Safe to call repeatedly (no-op when nothing to move).
    Q_INVOKABLE void migrateLegacyDataLayout();

    //! Copies data content from \a source to \a destination; removes source content when \a removeSource.
    Q_INVOKABLE bool migrateDataDir( const QString &source, const QString &destination, bool removeSource );

    //! Runs a GDAL DEM tool (slope, aspect, hillshade, TRI, TPI, roughness) on \a inputPath.
    Q_INVOKABLE bool demProcessing( const QString &tool, const QString &inputPath, const QString &outputPath );

    /**
     * Warstwice z rastra wysokosciowego (NMT) do pliku GPKG obok niego.
     *
     * Rachunek jest wspolny z modulem CAD (utils/warstwice.h) - tam liczy
     * sie je z rzednych z rysunku, tu z modelu terenu. Zrodlo decyduje
     * o tym, gdzie stoi przycisk; sam rachunek jest jeden.
     *
     * Gdy `nazwaWarstwy` nie jest pusta, wynik od razu wchodzi do projektu -
     * tak samo jak przy rastrach (addRasterLayerToProject); inaczej trzeba by
     * dokladac w QML druga droge do tego samego.
     *
     * Zwraca {plik, linie, odstep} albo {blad}.
     */
    Q_INVOKABLE QVariantMap warstwiceZRastra( const QString &raster, const QString &wyjscie, double odstep, const QString &nazwaWarstwy = QString() );

    /**
     * Georeferencjonowanie obrazu z punktow dopasowania.
     *
     * `punkty` to lista map {px, py, x, y}: piksel obrazu i odpowiadajacy
     * mu punkt na mapie. Ile ich potrzeba i dlaczego cztery rogi nie
     * wystarcza - patrz utils/georeferencja.h (zmierzone).
     *
     * Zwraca {plik, srednie, najwieksze, najgorszy, odchylki, stopien}
     * albo {blad}.
     */
    Q_INVOKABLE QVariantMap georeferuj( const QString &obraz, const QVariantList &punkty, const QString &uklad, const QString &metoda, const QString &wyjscie );

    /**
     * Spis metod przekształcenia: {klucz, nazwa, minimum, opis}.
     *
     * Okno nie ma wlasnej listy - bralaby sie rozjechac z silnikiem
     * przy pierwszej zmianie. Minimum punktow tez przychodzi stad.
     */
    Q_INVOKABLE QVariantList metodyGeoreferencji();

    /**
     * Ocena dopasowania BEZ przeliczania obrazu.
     *
     * Wola sie po kazdej zmianie punktu i po zmianie metody, bo wybor
     * metody ma byc WIDOCZNY, a nie zgadywany. Zwraca odchylki na
     * punktach i sprawdzian krzyzowy - patrz utils/georeferencja.h.
     */
    Q_INVOKABLE QVariantMap ocenDopasowanie( const QVariantList &punkty, const QString &metoda );

    /**
     * Gotowy podklad rastrowy do projektu - BEZ przemalowywania.
     *
     * `addRasterLayerToProject` jest pisane dla rastrow WYSOKOSCIOWYCH:
     * liczy statystyki calego pliku i zaklada na pierwsze pasmo rampe
     * "turbo" z przezroczystoscia 0,7. Dla zdjecia mapy to jest bez sensu
     * (kanal czerwony pomalowany na teczowo) i kosztowne (statystyki
     * 15 Mpx na watku interfejsu). Zdjecie zostaje przy rendererze,
     * ktory dal mu sterownik.
     *
     * Warstwa wchodzi OD RAZU NA DOL drzewa: addMapLayer(..., false)
     * plus layerTreeRoot()->addLayer(). Dotad szla na gore i byla potem
     * przenoszona na dol przez NarzedziaProjektu::naDol, ktore robi to
     * SKLONOWANIEM I USUNIECIEM wezla - a usuniety wezel zostawal
     * w modelu drzewa warstw i pierwszy odczyt po nim konczyl sie
     * SIGSEGV w QfFlatLayerTreeModelBase::data pod adresem
     * 0x800000000 (telefon, 21.09.2026 - slad stosu w dzienniku).
     * Wstawienie od razu we wlasciwe miejsce nie usuwa niczego.
     */
    Q_INVOKABLE bool dodajPodkladRastrowy( const QString &plik, const QString &nazwa );

    /**
     * Wymiary obrazu w pikselach pliku: {szerokosc, wysokosc} albo {blad}.
     *
     * Okno georeferencji dekoduje podglad mniejszy, niz jest plik (patrz
     * utils/georeferencja.h), wiec rozmiaru pliku nie ma skad wziac w QML.
     */
    Q_INVOKABLE QVariantMap wymiaryObrazu( const QString &obraz );

    //! Computes rasterA - rasterB (e.g. CHM = NMPT - NMT) into \a outputPath.
    Q_INVOKABLE bool rasterDifference( const QString &pathA, const QString &pathB, const QString &outputPath );

    //! Lists file names in \a dirPath matching \a nameFilter (e.g. "*.asc").
    Q_INVOKABLE QStringList listFiles( const QString &dirPath, const QString &nameFilter ) const;

    //! Clips and merges \a inputPaths rasters into one mosaic at \a outputPath, cut to the given EPSG:2180 extent.
    Q_INVOKABLE bool clipMergeRasters( const QStringList &inputPaths, double xmin, double ymin, double xmax, double ymax, const QString &outputPath );

    /**
     * WorkField: usuwa arkusze zrodlowe DEM po zlozeniu mozaiki.
     *
     * \a typ to wylacznie "NMT", "NMPT" albo "CHM"; \a nazwy to GOLE NAZWY
     * PLIKOW w katalogu <projekt>/<typ>, bez sciezki. Nazwa ze sciezka albo
     * z ".." jest pomijana, wiec z QML nie da sie tym skasowac niczego poza
     * tym katalogiem. FileUtils.deleteFiles() sie tu nie nadaje — dopuszcza
     * tylko pdf/png/jpg/mp4, a arkusze to .asc, .tif i .zip.
     *
     * Zwraca liczbe faktycznie usunietych plikow.
     */
    Q_INVOKABLE int usunArkuszeDem( const QString &typ, const QStringList &nazwy );

    /**
     * WorkFieldGIS 16.10.2026 — arkusze ortofotomapy -> JEDEN GeoPackage z kaflami
     * i podgladami (jak skrypty/orto_do_gpkg.py). Sklada W TLE: wynik przychodzi
     * sygnalem ortofotoGotowe {plik, tabela, szerokosc, wysokosc, uklad, piksel,
     * podgladow, kafli, arkuszy, rozmiar} albo {blad}. Zwraca false, gdy poprzednie
     * skladanie jeszcze trwa. Gotowego pliku nie nadpisuje, arkuszy nie rusza.
     */
    Q_INVOKABLE bool ortofotoDoGpkg( const QStringList &arkusze, const QString &wynik, const QString &opis, int jakosc = 85 );

    //! Czy skladanie ortofotomapy trwa.
    Q_INVOKABLE bool ortofotoTrwa() const;

    /**
     * WorkFieldGIS 16.10.2026 — REJESTR MODULOW Z WTYCZEK.
     *
     * Modul dziedzinowy moze przyjsc jako wtyczka instalowana na gotowym APK
     * ("nie wszystko jest wszystkim potrzebne"). Wtyczka przy starcie woła
     * iface.zarejestrujModul(silnik), gdzie silnik to obiekt QML z funkcja
     * opis() i czasownikami z tego opisu. Panel "Moduly" dolacza takie
     * silniki do wbudowanych (InwentaryzacjaDrzew, CAD).
     *
     * Rejestr trzyma SLABE wskazniki: wylaczona albo odinstalowana wtyczka
     * niszczy swoj obiekt i modul znika z listy sam, bez wyrejestrowania.
     */
    Q_INVOKABLE void zarejestrujModul( QObject *silnik );

    //! Zarejestrowane silniki modulow z wtyczek (tylko zyjace).
    Q_INVOKABLE QVariantList modulyZWtyczek() const;

    /**
     * WorkFieldGIS 19.10.2026 [WF-KOPIA-PROJEKTU] — warstwy GeoPackage projektu
     * do okna „Zapisz jako”: {id, nazwa, tabela, plik, obiektow, wewnatrz,
     * zalacznik, wyczysc (domyslny wybor), powod}.
     */
    Q_INVOKABLE QVariantList warstwyKopiiProjektu( QgsProject *projekt ) const;

    /**
     * Kopia katalogu projektu do \a cel (nie moze istniec) W TLE, potem w kopii
     * oproznia warstwy \a doWyczyszczenia (i ich dzieci z relacji). Bez
     * \a zalaczniki: ZAL_* puste, bez DCIM, pola ze sciezka = NULL. Wynik
     * sygnalem kopiaProjektuGotowa. Oryginalu nie dotyka. False, gdy nie wolno
     * albo poprzednia kopia trwa.
     */
    Q_INVOKABLE bool kopiujProjekt( QgsProject *projekt, const QString &cel, const QStringList &doWyczyszczenia, bool zalaczniki, bool arkuszeOrto = false, bool podkladyRastrowe = false );

    //! [WF-KOPIA-PODKLADY] Podkłady rastrowe z plików w katalogu projektu: {plikow, rozmiar}.
    //! Bez kopiowania nowy projekt wskazuje na pliki oryginału (wspólny podkład).
    Q_INVOKABLE QVariantMap podkladyRastroweProjektu( QgsProject *projekt ) const;

    // WorkFieldGIS 19.10.2026 [WF-PRZENOSINY] [WF-PAKIET-PREFIKS] — moving to com.workfieldgis.app
    //! Android package id of this build (empty elsewhere).
    Q_INVOKABLE QString nazwaPakietu() const;
    //! True in the old package (ch.opengis.qfield_home) — offers "move to the new app".
    Q_INVOKABLE bool jestStaryPakiet() const;
    //! {dane, rozmiar, projektow, wolne, cel} before copying out.
    Q_INVOKABLE QVariantMap przeniesieniePodsumowanie() const;
    //! Old app: COPIES data, internal files and settings to Documents/WorkField/WorkFieldGIS_przeniesienie_<time>
    //! in the background (przeniesieniePostep, przeniesienieGotowe). The original stays.
    //! [WF-PRZENOSINY-RASTRY] pominRastry: raster basemaps (orthophoto, DEM — can be downloaded again) stay behind.
    Q_INVOKABLE bool przeniesDoNowejAplikacji( bool pominRastry = false );
    //! New app: an imported move folder waiting in "Imported Projects" ({jest, czas, projektow, katalog, pakiet}).
    Q_INVOKABLE QVariantMap przeniesienieDoDokonczenia() const;
    //! New app: puts projects, plugins, resources and settings in place; never overwrites.
    Q_INVOKABLE QVariantMap dokonczPrzeniesienie();

    //! [WF-KOPIA-ORTO] Arkusze w katalogu ORTO/ projektu: {plikow, rozmiar, uzywane}.
    //! uzywane = jakas warstwa projektu wskazuje do ORTO/ (wtedy kopia bierze je zawsze).
    Q_INVOKABLE QVariantMap arkuszeOrtoProjektu( QgsProject *projekt ) const;

    //! Czy kopia projektu trwa.
    Q_INVOKABLE bool kopiaProjektuTrwa() const;

    /**
     * WorkFieldGIS 22.10.2026 [WF-PRZENIES-PROJEKT] — jeden projekt między pamięcią telefonu
     * a kartą SD. Plan bez zmian na dysku: {ok, blad, zrodlo, cel, nazwa, skad, dokad,
     * rodzajCelu, plikow, rozmiarMb, wolneMb, otwartaBaza}.
     */
    Q_INVOKABLE QVariantMap przeniesienieProjektuPlan( const QString &katalogProjektu ) const;

    //! Kopia w tle + md5 każdego pliku; oryginał zostaje. Wynik sygnałem przeniesienieProjektuGotowe.
    //! False, gdy plan odmawia albo przenoszenie już trwa.
    Q_INVOKABLE bool przeniesProjekt( const QString &katalogProjektu );

    //! Czy przenoszenie projektu trwa.
    Q_INVOKABLE bool przeniesienieProjektuTrwa() const;

    //! Usuwa oryginał po udanej kopii — tylko bezpośredni podkatalog „Imported Projects”
    //! i tylko gdy kopia ma te same pliki o tych samych rozmiarach.
    Q_INVOKABLE bool usunOryginalPoPrzeniesieniu( const QString &zrodlo, const QString &cel );

    //! Adds an XYZ basemap layer at the bottom of the layer tree.
    Q_INVOKABLE bool addXyzBasemap( const QString &name, const QString &url, int zmax );

    //! Transforms a point from \a fromAuthid into the current project CRS.
    Q_INVOKABLE QVariantMap transformPointToProjectCrs( double x, double y, const QString &fromAuthid ) const;

    //! Zooms the map to the combined extent of non-basemap project layers.
    Q_INVOKABLE bool zoomToProjectData( QgsQuickMapSettings *mapSettings );

    /**
     * WorkFieldGIS 09.12.2026 [WF-EXTENT-GNSS] — position of the phone itself
     * (system location, independent of the receiver set in the app). Emits
     * phonePositionReceived() with the last known position when it is at most
     * 10 min old, otherwise asks the system once (up to \a timeoutMs).
     * On failure emits phonePositionFailed().
     */
    Q_INVOKABLE bool requestPhonePosition( int timeoutMs = 30000 );

    /**
     * WorkField 20.09.2026 - powieksza mape do zasiegu jednej warstwy.
     * Pusta warstwa: false (mapa bez zmian). Jeden punkt (zasieg zerowy):
     * okno 50 x 50 jednostek mapy wokol niego.
     */
    Q_INVOKABLE bool zoomToLayer( QgsMapLayer *layer, QgsQuickMapSettings *mapSettings );

    /**
     * WorkFieldGIS 23.09.2026 - przybliza mape do JEDNEGO obiektu
     * i zaznacza go. Dla okna bledow: ostrzezenie mowilo „fid 2253"
     * i na tym konczylo, a znalezienie tego obiektu przy dwunastu
     * warstwach to bylo zadanie na kwadrans.
     */
    Q_INVOKABLE bool zoomToFeature( QgsVectorLayer *layer, qlonglong fid,
                                    QgsQuickMapSettings *mapSettings );

    //! Short info label for a vector layer: geometry type and feature count.
    Q_INVOKABLE QString layerInfoLabel( QgsVectorLayer *layer ) const;

    //! Returns whether the layer reacts to map taps (identify).
    Q_INVOKABLE bool layerSelectable( QgsMapLayer *layer ) const;

    //! Sets whether the layer reacts to map taps (identify).
    Q_INVOKABLE void setLayerSelectable( QgsMapLayer *layer, bool selectable );

    //! Returns a project-level expression variable.
    Q_INVOKABLE QString projectVariable( const QString &name ) const;

    //! Sets a project-level expression variable (available as @name in expressions).
    Q_INVOKABLE void setProjectVariable( const QString &name, const QString &value );

    //! Samples the first band of a raster layer at the given map coordinates; NaN when no data.
    Q_INVOKABLE double sampleRasterAt( QgsMapLayer *layer, double x, double y ) const;

    //! Samples the first raster layer whose name contains \a nameFragment (case-insensitive).
    Q_INVOKABLE double sampleRasterByName( const QString &nameFragment, double x, double y ) const;

    //! Samples a raster in a buffer around the point; \a statistic is "median" or "mean".
    Q_INVOKABLE double sampleRasterBuffered( const QString &nameFragment, double x, double y, double radiusMeters, const QString &statistic ) const;

    //! Returns a map of field name -> sampled raster value for context fields of \a layer.
    Q_INVOKABLE QVariantMap rasterContextFor( QgsVectorLayer *layer, double x, double y ) const;

    //! Returns "robocza", "wektor", "raster" or "podklad" for the given layer.
    Q_INVOKABLE QString layerKind( QgsMapLayer *layer ) const;

    /**
     * Removes any layer from the project.
     * [WF-REMOVE-LAYER-ATTACHMENTS] 24.10.2026: together with its attachment
     * tables (attachmentTablesOf) — before, the ZAL_ table stayed in the
     * project as an orphan layer. The data stay in the file.
     */
    Q_INVOKABLE bool removeLayer( QgsMapLayer *layer );

    /**
     * [WF-REMOVE-LAYER-ATTACHMENTS] Names of the attachment tables that go
     * with \a layer when it is removed: children of its composition relations
     * that belong to no other layer.
     */
    Q_INVOKABLE QStringList attachmentTablesOf( QgsMapLayer *layer ) const;

    //! Async download of \a url into \a destinationPath; emits downloadFinished/downloadFailed.
    Q_INVOKABLE void downloadFile( const QString &url, const QString &destinationPath );

    /**
     * Pobiera plik z uwierzytelnieniem podstawowym. Prywatne zasoby chmury
     * nie oddadza pliku bez naglowka, a haslo w adresie zostaloby w logach.
     */
    Q_INVOKABLE void downloadFileAuth( const QString &url, const QString &destinationPath, const QString &user, const QString &password );

    /**
     * Wysyla plik pod \a url metoda PUT z uwierzytelnieniem podstawowym
     * (WebDAV/Nextcloud). Emituje uploadFinished/uploadFailed.
     */
    Q_INVOKABLE void uploadFileAuth( const QString &url, const QString &filePath, const QString &user, const QString &password );

    /**
     * Przenosi plik lub katalog (QDir::rename; w obrebie jednego systemu
     * plikow natychmiastowe takze dla duzych projektow). Tworzy katalog
     * nadrzedny celu. Zwraca false, gdy cel istnieje albo rename niemozliwy
     * (swiadomie bez awaryjnego kopiowania - wolimy glosna odmowe niz
     * dlugie, ciche kopiowanie gigabajtow).
     */
    Q_INVOKABLE bool movePath( const QString &sourcePath, const QString &destinationPath );

    //! Wzgledne sciezki PODKATALOGOW \a dir (rekurencyjnie), rodzice przed dziecmi.
    Q_INVOKABLE QStringList listDirsRecursively( const QString &dir );

    //! Wzgledne sciezki PLIKOW \a dir (rekurencyjnie).
    Q_INVOKABLE QStringList listFilesRecursively( const QString &dir );

    /**
     * Tworzy kolekcje WebDAV (MKCOL) z uwierzytelnieniem podstawowym.
     * Odpowiedz 405 (kolekcja juz istnieje) traktowana jako sukces.
     * Emituje mkcolFinished/mkcolFailed.
     */
    Q_INVOKABLE void webdavMkcolAuth( const QString &url, const QString &user, const QString &password );

    //! Adds raster at \a path to the project with a turbo pseudocolor renderer.
    Q_INVOKABLE bool addRasterLayerToProject( const QString &path, const QString &name, const QString &crsAuthid, const QString &style = QString(), const QString &groupName = QString() );

    //! Sample points (grid x grid) covering the visible extent, reprojected to EPSG:2180.
    Q_INVOKABLE QVariantList visibleExtentPointsIn2180( QgsQuickMapSettings *mapSettings, int grid );

    //! Reloads the currently opened project.
    Q_INVOKABLE void reloadProject();

    /**
     * Reads a string from the specified scope and key.
     * \param scope	entry scope (group) name
     * \param key	entry key name. Keys are '/'-delimited entries, implying a hierarchy of keys and corresponding values
     * \param def	default value to return if the specified key does not exist within the scope
     */
    Q_INVOKABLE QString readProjectEntry( const QString &scope, const QString &key, const QString &def = QString() ) const;

    /**
     * Reads an integer from the specified scope and key.
     * \param scope	entry scope (group) name
     * \param key	entry key name. Keys are '/'-delimited entries, implying a hierarchy of keys and corresponding values
     * \param def	default value to return if the specified key does not exist within the scope
     */
    Q_INVOKABLE int readProjectNumEntry( const QString &scope, const QString &key, int def = 0 ) const;

    /**
     * Reads a double from the specified scope and key.
     * \param scope	entry scope (group) name
     * \param key	entry key name. Keys are '/'-delimited entries, implying a hierarchy of keys and corresponding values
     * \param def	default value to return if the specified key does not exist within the scope
     */
    Q_INVOKABLE double readProjectDoubleEntry( const QString &scope, const QString &key, double def = 0.0 ) const;

    /**
     * Reads a double from the specified scope and key.
     * \param scope	entry scope (group) name
     * \param key	entry key name. Keys are '/'-delimited entries, implying a hierarchy of keys and corresponding values
     * \param def	default value to return if the specified key does not exist within the scope
     */
    Q_INVOKABLE bool readProjectBoolEntry( const QString &scope, const QString &key, bool def = false ) const;

    /**
     * Prints a project layout to PDF.
     * \param layoutName the layout name
     */
    Q_INVOKABLE bool print( const QString &layoutName );

    /**
     * Prints an atlas-driven project layout to PDF.
     * \param layoutName the layout name
     * \param featureIds the list of atlas feature IDs
     */
    Q_INVOKABLE bool printAtlasFeatures( const QString &layoutName, const QList<long long> &featureIds );

    /**
     * Sets the screen drimmer timeout. Dimming can be disabled by setting the timeout to zero.
     * \param timeoutSeconds timeout in seconds
     */
    Q_INVOKABLE void setScreenDimmerTimeout( int timeoutSeconds );

    //! Returns a list of available UI translation languages
    Q_INVOKABLE QVariantMap availableLanguages() const;

    /**
     * Changes the application language to the specified \a languageCode.
     * This will reload translators and refresh all QML translations without restarting the app.
     * \param languageCode The language code (e.g., "en", "de")
     * \see availableLanguages
     */
    Q_INVOKABLE void changeLanguage( const QString &languageCode );

    //! Returns TRUE if a given \a filename can be opened as a project or standalone dataset.
    Q_INVOKABLE bool isFileExtensionSupported( const QString &filename ) const;

    /**
     * Adds a log \a message that will be visible to the user through the
     * message log panel, as well as added into the device's system logs
     * which will be captured by the sentry's reporting framework when enabled.
     */
    Q_INVOKABLE void logMessage( const QString &message );

    /**
     * Outputs the current runtime profiler model content into the message log
     * panel, as well as added into the device's system logs
     * which will be captured by the sentry's reporting framework when enabled.
     */
    Q_INVOKABLE void logRuntimeProfiler();

    /**
     * Sends a logs reporting through to sentry when enabled.
     */
    Q_INVOKABLE void sendLog( const QString &message, const QString &cloudUser );

    /**
     * Initalizes sentry connection.
     */
    Q_INVOKABLE void initiateSentry() const;

    /**
     * Closes active sentry connection.
     */
    Q_INVOKABLE void closeSentry() const;

    /**
     * Clears the currently opened project
     */
    Q_INVOKABLE void clearProject() const;

    /**
     * Returns the item matching the provided object \a name
     */
    Q_INVOKABLE QObject *findItemByObjectName( const QString &name ) const;

    /**
     * Adds an \a item in the plugins toolbar container
     */
    Q_INVOKABLE void addItemToPluginsToolbar( QQuickItem *item ) const;

    /**
     * Adds a geometry \a configuration to the persistent plugin 3D container.
     */
    Q_INVOKABLE void addItemToMapCanvas3D( QQuickItem *item ) const;

    /**
     * Adds an \a item in the map canvas menu's action toolbar container
     */
    Q_INVOKABLE void addItemToCanvasActionsToolbar( QQuickItem *item ) const;

    /**
     * Adds an \a item in the dashboard's action toolbar container
     */
    Q_INVOKABLE void addItemToDashboardActionsToolbar( QQuickItem *item ) const;

    /**
     * Adds an \a item in the dashboard's action toolbar container
     * \note This function is deprecated and will be removed in the future, use
     * the addItemToDashboardActionsToolbar function instead
     */
    Q_INVOKABLE void addItemToMainMenuActionsToolbar( QQuickItem *item ) const;

    /**
     * Returns the main window.
     */
    Q_INVOKABLE QObject *mainWindow() const;

    /**
     * Returns the main map canvas item.
     * \see MapCanvas
     */
    Q_INVOKABLE QObject *mapCanvas() const;

    /**
     * Returns the positioning item.
     * \see QfPositioning
     */
    Q_INVOKABLE QObject *positioning() const;


    /**
     * Applies network proxy settings stored in QSettings to the network access manager.
     * Call this after updating the proxy/ settings keys.
     */
    Q_INVOKABLE void setupNetworkProxy() const;

    //! One-shot xmlhttp request. Defaults to autoDelete = true.
    Q_INVOKABLE QObject *createHttpRequest() const;

    /// @cond PRIVATE
    //! Reads the content of the loaded project, called on loadProjectTriggered()
    Q_INVOKABLE void readProject();

    static void setInstance( QfAppInterface *instance ) { sAppInterface = instance; }
    static QfAppInterface *instance() { return sAppInterface; }
    ///@endcond

  signals:
    /**
     * Emitted when a dataset or project import has been triggered.
     * \param name a indentifier-friendly string (e.g. a file being imported)
     */
    void importTriggered( const QString &name );

    /**
     * Emitted when an ongoing import reports its \a progress.
     * \note when an import is started, its progress will be indefinite by default
     */
    void importProgress( double progress );

    /**
     * Emitted when an import has ended.
     * \param path the path within which the imported dataset or project has been copied into
     * \note if the import was not successful, the path value will be an empty string
     */
    void importEnded( const QString &path = QString(), const QString &originalUrl = QString() );

    /**
     * Emitted when a project has begin loading.
     */
    void loadProjectTriggered( const QString &path, const QString &name );

    /**
     * Emitted when a project loading has ended.
     */
    void loadProjectEnded( const QString &path, const QString &name );
    void downloadFinished( const QString &path );
    void downloadFailed( const QString &error, const QString &path );
    void uploadFinished( const QString &path );
    void uploadFailed( const QString &error, const QString &path );
    void mkcolFinished( const QString &url );
    void mkcolFailed( const QString &error, const QString &url );
    //! WorkFieldGIS: etap "mozaika" / "kafle" / "podglady" / "kontrola", ile 0..1
    void ortofotoPostep( const QString &etap, double ile );
    void ortofotoGotowe( const QVariantMap &wynik );
    //! WorkFieldGIS: lista modulow z wtyczek sie zmienila.
    void modulyZmienione();
    //! WorkFieldGIS [WF-KOPIA-PROJEKTU]: etap "kopiowanie" / "czyszczenie" / "porzadkowanie", ile 0..1
    void kopiaProjektuPostep( const QString &etap, double ile );
    void kopiaProjektuGotowa( const QVariantMap &wynik );
    //! WorkFieldGIS [WF-PRZENIES-PROJEKT]: etap "kopiowanie" / "sprawdzanie", ile 0..1
    void przeniesienieProjektuPostep( const QString &etap, double ile );
    void przeniesienieProjektuGotowe( const QVariantMap &wynik );
    //! [WF-PRZENOSINY] files copied so far
    void przeniesieniePostep( const QString &etap, int plikow );
    void przeniesienieGotowe( const QVariantMap &wynik );

    //! Requests QField to set its map to the provided \a extent.
    void setMapExtent( const QgsRectangle &extent );

    //! Requests QField to open its local data picker screen to show the \a path content.
    void openPath( const QString &path );

    //! Requests QField to execute a given \a action.
    void executeAction( const QString &action );

    //! Emitted when a volume key is pressed while QField is set to handle those keys.
    void volumeKeyDown( int volumeKeyCode );

    //! Emitted when a volume key is pressed while QField is set to handle those keys.
    void volumeKeyUp( int volumeKeyCode );

    //! [WF-EXTENT-GNSS] Phone position in WGS84; \a accuracy in metres, -1 when unknown.
    void phonePositionReceived( double longitude, double latitude, double accuracy );

    //! [WF-EXTENT-GNSS] The phone position could not be obtained.
    void phonePositionFailed( const QString &reason );

  private:
    QObject *rootObject() const;

    static QfAppInterface *sAppInterface;

    QQmlEngine *mEngine = nullptr;
    QfAppController *mController = nullptr;
    QList<QPointer<QObject>> mModulyWtyczek;
    QObject *mPhonePositionSource = nullptr; // [WF-EXTENT-GNSS] QGeoPositionInfoSource, created on first use
};

#endif // QFAPPINTERFACE_H
