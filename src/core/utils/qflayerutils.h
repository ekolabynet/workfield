/***************************************************************************
  layerutils.h - LayerUtils

 ---------------------
 begin                : 01.03.2021
 copyright            : (C) 2020 by Mathieu Pellerin
 email                : mathieu@opengis.ch
 ***************************************************************************
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 ***************************************************************************/

#ifndef LAYERUTILS_H
#define LAYERUTILS_H

#include <QColor>
#include <QObject>
#include <qgis.h>
#include <qgstextformat.h>
#include <qgsvectorlayer.h>

class QfFeatureModel;
class QgsVectorLayer;
class QgsRasterLayer;
class QgsSymbol;

#define OPENSTREETMAP_URL QStringLiteral( "type=xyz&tilePixelRatio=1&url=https://tile.openstreetmap.org/%7Bz%7D/%7Bx%7D/%7By%7D.png&zmax=19&zmin=0&crs=EPSG3857" )

/**
 * A class providing a feature iterator interface to be used within QML/javascript environment.
 *
 * Users of this class must manually call its close() once feature iteration is finished.
 *
 * \ingroup core
 */
class QfFeatureIterator
{
    Q_GADGET

  public:
    QfFeatureIterator( QgsVectorLayer *layer = nullptr, const QgsFeatureRequest &request = QgsFeatureRequest() )
    {
      if ( layer )
      {
        mFeatureIterator = layer->getFeatures( request );
      }
    }

    Q_INVOKABLE bool hasNext()
    {
      if ( !mHasNextChecked )
      {
        mHasNext = mFeatureIterator.nextFeature( mCurrentFeature );
        mHasNextChecked = true;
      }
      return mHasNext;
    }

    Q_INVOKABLE QgsFeature next()
    {
      if ( !mHasNextChecked )
      {
        mFeatureIterator.nextFeature( mCurrentFeature );
      }
      else
      {
        mHasNextChecked = false;
      }
      return mCurrentFeature;
    }

    Q_INVOKABLE void close()
    {
      mFeatureIterator.close();
    }

  private:
    QgsFeatureIterator mFeatureIterator;
    QgsFeature mCurrentFeature;

    bool mHasNext = false;
    bool mHasNextChecked = false;
};

/**
 * \ingroup core
 */
class QfLayerUtils : public QObject
{
    Q_OBJECT

  public:
    explicit QfLayerUtils( QObject *parent = nullptr );

    /**
    * Returns the default symbol for a given layer.
    * \param layer the vector layer used to create the default symbol
    */
    static QgsSymbol *defaultSymbol( QgsVectorLayer *layer, const QString &attachmentField = QString(), const QString &colorField = QString() );

    /**
     * Sets the default symbology render for a given \a layer.
     */
    static void setDefaultRenderer( QgsVectorLayer *layer, QgsProject *project = nullptr, const QString &attachmentField = QString(), const QString &colorField = QString() );

    /**
     * Returns the default vector layer labeling for a given \a layer and \a textFormat.
     */
    static QgsAbstractVectorLayerLabeling *defaultLabeling( QgsVectorLayer *layer, QgsTextFormat textFormat = QgsTextFormat() );

    /**
     * Sets the default labeling for a given \a layer.
     */
    static void setDefaultLabeling( QgsVectorLayer *layer, QgsProject *project = nullptr );

    /**
     * Creats an online raster elevation layer.
     */
    static QgsRasterLayer *createOnlineElevationLayer();

    /**
     * Creates an online basemap layer.
     */
    static QgsMapLayer *createBasemap( const QString &style = QString() );

    /**
     * Creates an XYZ tile layer from \a url (with {x}, {y}, {z} placeholders).
     */
    static Q_INVOKABLE QgsRasterLayer *createXyzLayer( const QString &url, const QString &name, int maxZoom = 19 );

    /**
     * Creates a WMS layer. \a layers is a comma separated list of layer names,
     * \a crs an authid such as "EPSG:2180".
     */
    static Q_INVOKABLE QgsRasterLayer *createWmsLayer( const QString &url, const QString &name, const QString &layers, const QString &crs = QStringLiteral( "EPSG:3857" ), const QString &format = QStringLiteral( "image/png" ) );

    /**
     * Creates a WMTS layer from a GetCapabilities \a url.
     */
    static Q_INVOKABLE QgsRasterLayer *createWmtsLayer( const QString &url, const QString &name, const QString &layer, const QString &tileMatrixSet, const QString &crs = QStringLiteral( "EPSG:3857" ), const QString &format = QStringLiteral( "image/png" ) );

    /**
     * Returns the layer names advertised by a WMS service, as a list of maps
     * with "name" and "title" keys. Blocking call.
     */
    static Q_INVOKABLE QVariantList wmsLayerNames( const QString &url );

    /**
     * Creates a WFS layer. When \a onlyVisibleExtent is TRUE the provider only
     * fetches features within the current canvas extent.
     */
    static Q_INVOKABLE QgsVectorLayer *createWfsLayer( const QString &url, const QString &name, const QString &typeName, const QString &crs = QStringLiteral( "EPSG:2180" ), bool onlyVisibleExtent = true );

    /**
     * Returns the feature types advertised by a WFS service as a list of maps
     * with "name" and "title" keys.
     */
    static Q_INVOKABLE QVariantList wfsTypeNames( const QString &url );


    /**
    * Returns TRUE if the vector layer is used as an atlas coverage layer in
    * any of the print layouts of the currently opened project.
    * \param layer the vector layer to check against print layouts
    */
    /**
     * Returns the fill/marker color of a single-symbol renderer, or an invalid
     * color if the layer uses a different renderer type.
     */
    /**
     * Stan sesji edycji warstwy — dla wskaźnika na górnej belce.
     *
     * Zwraca mapę: `wEdycji` (bool), `zmian` (int), `edytowalna` (bool).
     *
     * W C++, bo `QgsVectorLayer::isEditable()` i `isModified()` są zwykłymi
     * metodami publicznymi — z QML ich nie widać. Sygnały `editingStarted`,
     * `editingStopped` i `layerModified` są za to dostępne, więc QML słucha
     * ich i pyta o stan przez ten czasownik.
     */
    static Q_INVOKABLE QVariantMap stanEdycji( QgsVectorLayer *layer );

    static Q_INVOKABLE QColor symbolColor( QgsVectorLayer *layer );

    /**
     * Returns the first vector layer matching \a name in \a project, or nullptr.
     */
    static Q_INVOKABLE QgsVectorLayer *vectorLayerByName( QgsProject *project, const QString &name );

    /**
     * Sets the color of a single-symbol renderer and repaints the layer.
     */
    static Q_INVOKABLE void setSymbolColor( QgsVectorLayer *layer, const QColor &color );

    /**
     * Returns the size (markers) or width (lines/outlines) of a single-symbol
     * renderer in millimeters, or -1 if unavailable.
     */
    static Q_INVOKABLE double symbolSize( QgsVectorLayer *layer );

    /**
     * Sets the size (markers) or width (lines/outlines) of a single-symbol renderer.
     */
    static Q_INVOKABLE void setSymbolSize( QgsVectorLayer *layer, double size );

    /**
     * Returns TRUE if the layer uses a single-symbol renderer and can be styled
     * through the methods above.
     */
    static Q_INVOKABLE bool hasSimpleSymbology( QgsVectorLayer *layer );

    /**
     * Returns 0 for marker, 1 for line, 2 for fill, -1 if unavailable.
     */
    /**
     * Returns TRUE when the layer uses a categorized or graduated renderer.
     */
    static Q_INVOKABLE bool hasCategorizedSymbology( QgsVectorLayer *layer );

    /**
     * Returns the current label configuration as a map with "enabled", "field",
     * "size", "color", "bufferEnabled" and "bufferColor" keys.
     */
    /**
     * Loads a QGIS layer style (.qml) from \a filePath. Returns an empty string
     * on success, or an error message.
     */
    static Q_INVOKABLE QString loadStyleFromFile( QgsMapLayer *layer, const QString &filePath );

    /**
     * Saves the current layer style to \a filePath as a QGIS .qml file.
     */
    static Q_INVOKABLE QString saveStyleToFile( QgsMapLayer *layer, const QString &filePath );

    /**
     * Returns .qml style files found next to the layer source and in the project
     * folder, as a list of maps with "name" and "path" keys.
     */
    static Q_INVOKABLE QVariantList availableStyleFiles( QgsMapLayer *layer );

    static Q_INVOKABLE QVariantMap labelSettings( QgsVectorLayer *layer );

    /**
     * Enables or disables labels on \a layer, creating a default configuration
     * on \a fieldName when none exists yet.
     */
    static Q_INVOKABLE bool setLabelsEnabled( QgsVectorLayer *layer, bool enabled, const QString &fieldName = QString() );

    //! Sets the field used for labels.
    static Q_INVOKABLE bool setLabelField( QgsVectorLayer *layer, const QString &fieldName );

    //! Sets the label text size in points.
    static Q_INVOKABLE bool setLabelSize( QgsVectorLayer *layer, double size );

    /**
     * [WF-LABEL-DISTANCE] 12.12.2026 — distance of the label from its feature:
     * \a mode "px" = \a value screen pixels; "pct" = \a value percent of the
     * label font size (kept in the layer property workfield/labelDistancePercent
     * and recomputed whenever the label size changes).
     */
    static Q_INVOKABLE bool setLabelDistance( QgsVectorLayer *layer, double value, const QString &mode );

    //! Sets the label text color.
    static Q_INVOKABLE bool setLabelColor( QgsVectorLayer *layer, const QColor &color );

    //! Enables the label halo and sets its color.
    static Q_INVOKABLE bool setLabelBuffer( QgsVectorLayer *layer, bool enabled, const QColor &color = QColor( 255, 255, 255 ) );

    /**
     * Returns the layer fields as a list of maps with "name", "type" and
     * "numeric" keys.
     */
    static Q_INVOKABLE QVariantList layerFields( QgsVectorLayer *layer );

    /**
     * Adds a field to \a layer. \a type is one of "text", "multiline",
     * "integer", "real", "date", "datetime" or "bool". Returns an empty string
     * on success, or an error message.
     */
    static Q_INVOKABLE QString addLayerField( QgsVectorLayer *layer, const QString &name, const QString &type );

    /**
     * Removes \a fieldName from \a layer. Returns an empty string on success.
     */
    static Q_INVOKABLE QString removeLayerField( QgsVectorLayer *layer, const QString &fieldName );

    /**
     * Returns TRUE when the layer provider supports adding and deleting fields.
     */
    static Q_INVOKABLE bool canEditFields( QgsVectorLayer *layer );

    /**
     * Creates an empty vector layer at \a filePath.
     *
     * \a geometryType accepts "Point", "LineString", "Polygon", "MultiPoint",
     * "MultiLineString", "MultiPolygon" or "NoGeometry".
     * \a fields is a list of maps with "name" and "type" keys, where type is one
     * of "text", "multiline", "integer", "real", "date", "datetime" or "bool".
     * When the target is an existing GeoPackage the layer is appended to it.
     *
     * Returns the created layer, or NULLPTR on failure.
     */
    /**
     * Configures \a fieldName of \a layer as a photo attachment field storing
     * files under <project>/DCIM/<layer>/<uuid>/ and marks \a uuidFieldName as a
     * hidden field with a UUID default value.
     */
    static Q_INVOKABLE bool setAttachmentField( QgsVectorLayer *layer, const QString &fieldName, const QString &uuidFieldName = QStringLiteral( "uuid" ) );

    static Q_INVOKABLE QgsVectorLayer *createEmptyLayer( const QString &filePath, const QString &layerName, const QString &geometryType, const QString &crsAuthId, const QVariantList &fields );

    //! Switches the layer to a single symbol renderer.
    static Q_INVOKABLE void setSingleSymbolRenderer( QgsVectorLayer *layer );

    //! Switches the layer to a categorized renderer on \a fieldName.
    static Q_INVOKABLE bool setCategorizedRenderer( QgsVectorLayer *layer, const QString &fieldName, const QString &rampName = QStringLiteral( "Turbo" ) );

    //! Switches the layer to a graduated renderer on \a fieldName with \a classCount classes.
    static Q_INVOKABLE bool setGraduatedRenderer( QgsVectorLayer *layer, const QString &fieldName, int classCount = 5, const QString &rampName = QStringLiteral( "Turbo" ) );

    /**
     * Returns the categories of a categorized/graduated renderer as a list of maps
     * with "index", "label", "color" and "visible" keys.
     */
    //! Nazwy ramp kolorow z biblioteki QGIS-a (Turbo, Viridis, Spectral...).
    /**
     * Dokłada znacznik w środku każdego poligonu, kolorowany wartością pola
     * \a fieldName (NIE / CZĘŚCIOWO / KOMPLET). Wypełnienie warstwy zostaje
     * nietknięte, więc stan jest widoczny RAZEM z kategorią, nie zamiast niej.
     */
    static Q_INVOKABLE bool addStatusMarker( QgsVectorLayer *layer, const QString &fieldName );

    /**
     * Dokłada znaczniki na wierzchołkach geometrii (poligony i linie).
     * Pokazuje, gdzie naprawdę siedzą wierzchołki — przypadkowe samoprzecięcie
     * przestaje być niewidzialne.
     */
    static Q_INVOKABLE bool addVertexMarkers( QgsVectorLayer *layer, const QColor &color = QColor( 255, 255, 255 ), double size = 1.6 );

    //! Stan znaczników wierzchołka: { present, color, size, shape }.
    static Q_INVOKABLE QVariantMap vertexMarkerConfig( QgsVectorLayer *layer );

    /**
     * Zmienia wygląd ISTNIEJĄCYCH znaczników wierzchołka. Nie zakłada ich,
     * gdy ich nie ma — od tego jest addVertexMarkers().
     */
    static Q_INVOKABLE bool setVertexMarker( QgsVectorLayer *layer, const QColor &color, double size, const QString &shape );

    //! Zdejmuje dołożone warstwy symbolu, zostawiając pierwszą (podstawową).
    static Q_INVOKABLE bool removeExtraSymbolLayers( QgsVectorLayer *layer );

    static Q_INVOKABLE QVariantList colorRampNames();

    /**
     * [WF-RAMPS] 12.12.2026 — families of colour ramps, like cpt-city in QGIS:
     * "Wszystkie" first, then ours, ColorBrewer, the paletteer families and the
     * QGIS style library (when it has ramps).
     */
    static Q_INVOKABLE QVariantList colorRampFamilies();

    //! [WF-RAMPS] the ramp names of one family ("Wszystkie" = colorRampNames())
    static Q_INVOKABLE QVariantList colorRampNamesInFamily( const QString &family );

    //! \a count kolorow rozlozonych rowno na rampie — do paska podgladu w QML.
    static Q_INVOKABLE QVariantList colorRampPreview( const QString &rampName, int count = 12 );

    /**
     * Przemalowuje ISTNIEJACA klasyfikacje rampa, bez odtwarzania jej od zera.
     * Podzial na kategorie, etykiety i widocznosc zostaja nietkniete — inaczej
     * zmiana rampy kasowalaby kolory poprawione recznie.
     */
    static Q_INVOKABLE bool applyColorRamp( QgsVectorLayer *layer, const QString &rampName );

    static Q_INVOKABLE QVariantList rendererCategories( QgsVectorLayer *layer );

    //! Sets the color of the category at \a categoryIndex.
    static Q_INVOKABLE void setCategoryColor( QgsVectorLayer *layer, int categoryIndex, const QColor &color );

    //! Toggles rendering of the category at \a categoryIndex.
    static Q_INVOKABLE void setCategoryVisible( QgsVectorLayer *layer, int categoryIndex, bool visible );

    /**
     * [WF-CATEGORY-SHAPE] 12.12.2026 — sets the marker shape (Qgis::MarkerShape)
     * of category \a categoryIndex of a categorized or graduated renderer;
     * -1 = every category and the source symbol (used for new categories).
     */
    static Q_INVOKABLE void setCategoryMarkerShape( QgsVectorLayer *layer, int categoryIndex, int shape );

    static Q_INVOKABLE int symbolType( QgsVectorLayer *layer );

    //! Fill color of the first symbol layer.
    static Q_INVOKABLE QColor fillColor( QgsVectorLayer *layer );
    static Q_INVOKABLE void setFillColor( QgsVectorLayer *layer, const QColor &color );

    //! Stroke color of the first symbol layer.
    static Q_INVOKABLE QColor strokeColor( QgsVectorLayer *layer );
    static Q_INVOKABLE void setStrokeColor( QgsVectorLayer *layer, const QColor &color );

    //! Stroke width in millimeters, -1 if unavailable.
    static Q_INVOKABLE double strokeWidth( QgsVectorLayer *layer );
    static Q_INVOKABLE void setStrokeWidth( QgsVectorLayer *layer, double width );

    //! Stroke style as Qt::PenStyle (1 solid, 2 dash, 3 dot, 4 dash-dot, 5 dash-dot-dot).
    static Q_INVOKABLE int strokeStyle( QgsVectorLayer *layer );
    static Q_INVOKABLE void setStrokeStyle( QgsVectorLayer *layer, int style );

    //! Marker shape as Qgis::MarkerShape, -1 if not a marker symbol.
    static Q_INVOKABLE int markerShape( QgsVectorLayer *layer );
    static Q_INVOKABLE void setMarkerShape( QgsVectorLayer *layer, int shape );

    static Q_INVOKABLE bool isAtlasCoverageLayer( QgsVectorLayer *layer );

    /**
     * Returns TRUE if the \a layer permission state prevents feature addition.
     */
    static Q_INVOKABLE bool isFeatureAdditionLocked( QgsMapLayer *layer );

    /**
     * Selects features in a layer
     * This method is required since QML cannot perform the conversion of a feature ID to a QgsFeatureId
     * \param layer the vector layer
     * \param fids the list of feature IDs
     * \param behavior the selection behavior
     */
    static Q_INVOKABLE void selectFeaturesInLayer( QgsVectorLayer *layer, const QList<int> &fids, Qgis::SelectBehavior behavior = Qgis::SelectBehavior::SetSelection );

    /**
     * Deletes a vector layer feature, including related features tied to relationships.
     * \param project the project holding information on relationships
     * \param layer the layer from which the feature will be deleted
     * \param fid the feature ID to be deleted
     * \param flushBuffer set to TRUE to immediately save the edit buffer
     */
    static Q_INVOKABLE bool deleteFeature( QgsProject *project, QgsVectorLayer *layer, const QgsFeatureId fid, bool flushBuffer = true );

    /**
     * Duplicates a given \a feature within the provided vector \a layer. If successful, the function will
     * return the duplicated feature with attribute values saved updated to match what was saved
     * into the layer dataset.
     */
    static Q_INVOKABLE QgsFeature duplicateFeature( QgsVectorLayer *layer, QgsFeature feature );

    /**
     * Adds a \a feature into the \a layer.
     * \note The function will not call startEditing() and commitChanges()
     */
    Q_INVOKABLE static bool addFeature( QgsVectorLayer *layer, QgsFeature feature );

    /**
     * Returns the QVariant typeName of a \a field.
     * This is a stable identifier (compared to the provider field name).
     */
    Q_INVOKABLE static QString fieldType( const QgsField &field );

    /**
     * Returns TRUE if the vector \a layer geometry has an M value.
     */
    Q_INVOKABLE static bool hasMValue( QgsVectorLayer *layer );

    /**
     * Guesses the name of the field in \a layer most likely to carry a per-feature
     * height/extrusion value, or an empty string when no suitable field is found.
     */
    Q_INVOKABLE static QString guessFriendlyHeightField( QgsVectorLayer *layer );

    /**
     * Returns a list of unique values for a given \a fieldIndex from the \a layer.
     */
    Q_INVOKABLE QSet<QVariant> uniqueValuesForVectorLayerFieldIndex( QgsVectorLayer *layer, int fieldIndex );

    /**
     * WorkField 12.12.2026 — [WF-KNOWN-VALUES] Returns the non-empty, unique text
     * values of the field \a fieldName in \a layer (provider and edit buffer),
     * trimmed and sorted, at most \a limit distinct source values are read.
     * Used for suggestions while typing in text fields.
     */
    Q_INVOKABLE static QStringList knownTextValues( QgsVectorLayer *layer, const QString &fieldName, int limit = 5000 );

    /**
     * Loads a vector layer.
     * \param uri the data source uri
     * \param name the layer name
     * \param provider the data provider name
     */
    Q_INVOKABLE static QgsVectorLayer *loadVectorLayer( const QString &uri, const QString &name = QString(), const QString &provider = QStringLiteral( "ogr" ) );

    /**
     * Wczytuje WSZYSTKIE warstwy z pliku danych — tak, jak robi to QField
     * przy otwieraniu pliku z menedzera (`QgisMobileapp::readProjectFile`).
     *
     * `new QgsVectorLayer(uri)` NIE WYSTARCZA dla formatow takich jak DXF:
     * warstwa nie ma ukladu (format go nie niesie), nie ma stylu (kolory
     * encji siedza w `OGR_STYLE`, wyliczanym przez OGR w locie) i nie jest
     * rozdzielona na typy geometrii. Probowalismy pieciu sposobow
     * (18.09.2026) — wszystkie leczyly objaw.
     *
     * `querySublayers` z `ResolveGeometryType` rozdziela rysunek na punkty,
     * linie i poligony, a `loadDefaultStyle` kaze dostawcy zbudowac styl
     * ze zrodla.
     *
     * Zwraca liste map: `warstwa`, `nazwa`, `typ`.
     */
    Q_INVOKABLE static QVariantList warstwyZPliku( const QString &sciezka );

    /**
     * Doprawia warstwe z rysunku CAD: rozmiar symbolu w JEDNOSTKACH MAPY,
     * prog widocznosci i etykiety z pola tekstowego.
     *
     * Metry, nie milimetry: rysunek ma trzydziesci tysiecy obiektow, wiec
     * punkty maja znikac przy oddaleniu i pojawiac sie przy zblizeniu —
     * tak, jak w CADzie. `setSymbolSize` tego nie da, bo pracuje w mm.
     *
     * \a rozmiar w metrach (0 = nie ruszaj). \a odSkali to mianownik, od
     * ktorego warstwa jest widoczna (0 = zawsze). \a poleEtykiety puste =
     * bez etykiet.
     */
    Q_INVOKABLE static bool doprawCAD( QgsVectorLayer *warstwa, double rozmiar, double odSkali, const QString &poleEtykiety = QString(), double rozmiarEtykiety = 0.5 );

    /**
     * Loads a raster layer.
     * \param uri the data source uri
     * \param name the layer name
     * \param provider the data provider name
     */
    Q_INVOKABLE static QgsRasterLayer *loadRasterLayer( const QString &uri, const QString &name = QString(), const QString &provider = QStringLiteral( "gdal" ) );

    /**
     * Attempts to parse a GeoJSON string to a memory vector layer containing the collection of
     * features. The geometry type will be taken from the first parsed feature.
     * \param name layer name
     * \param string the GeoJSON string
     * \param crs optional layer CRS for layers with geometry
     */
    Q_INVOKABLE static QgsVectorLayer *memoryLayerFromJsonString( const QString &name, const QString &string, const QgsCoordinateReferenceSystem &crs = QgsCoordinateReferenceSystem() );

    /**
     * Creates a new memory layer using the specified parameters.
     * \param name layer name
     * \param fields fields for layer
     * \param geometryType optional layer geometry type
     * \param crs optional layer CRS for layers with geometry
     */
    Q_INVOKABLE static QgsVectorLayer *createMemoryLayer( const QString &name,
                                                          const QgsFields &fields = QgsFields(),
                                                          Qgis::WkbType geometryType = Qgis::WkbType::NoGeometry,
                                                          const QgsCoordinateReferenceSystem &crs = QgsCoordinateReferenceSystem() );

    /**
     * Returns a feature iterator to get all features within the provided \a layer.
     */
    Q_INVOKABLE static QfFeatureIterator createFeatureIterator( QgsVectorLayer *layer );

    /**
     * Returns a feature iterator to get features matching a given \a expression within the provided \a layer.
     */
    Q_INVOKABLE static QfFeatureIterator createFeatureIteratorFromExpression( QgsVectorLayer *layer, const QString &expression );

    /**
     * Returns a feature iterator to get features overlapping a given \a rectangle within the provided \a layer.
     */
    Q_INVOKABLE static QfFeatureIterator createFeatureIteratorFromRectangle( QgsVectorLayer *layer, const QgsRectangle &rectangle );

    /**
     * Saves a vector layer into an on-disk dataset a given path using the OGR provider.
     * \param layer the vector layer to save features from
     * \param filePath the file path where the dataset will be writen
     * \param driverName an optional OGR driver name (if left empty, the file path extension will drive the OGR driver)
     * \param filterExpression an optional filter expression used to save a subset of features from the layer (note that only the global, project, and layer expression context scopes are used)
     * \returns If successful, finalized file path will be returned, otherwise an empty string will be returned
     */
    /**
     * Exports a vector layer to \a filePath, reprojecting to \a destinationCrsAuthId
     * (e.g. "EPSG:4326") when provided. Returns the written file name, or an empty
     * string on failure.
     */
    /**
     * Returns the vector sub-layers available in \a filePath as a list of maps
     * with "name", "geometry", "featureCount" and "uri" keys.
     */
    Q_INVOKABLE static QVariantList vectorSubLayers( const QString &filePath );

    Q_INVOKABLE static QString exportVectorLayer( QgsVectorLayer *layer, const QString &filePath, const QString &destinationCrsAuthId = QString(), const QString &fileEncoding = QStringLiteral( "UTF-8" ) );

    Q_INVOKABLE static QString saveVectorLayerAs( QgsVectorLayer *layer, const QString &filePath, const QString &driverName = QString(), const QString &filterExpression = QString() );
};

#endif // LAYERUTILS_H
