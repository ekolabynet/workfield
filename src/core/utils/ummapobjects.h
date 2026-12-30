/***************************************************************************
  ummapobjects.h - UmMapObjects

 ---------------------
 WorkFieldGIS 30.12.2026 [WF-UM-OBJECTS] — obiekty mapy zasadniczej portalu
 mapa.um.warszawa.pl (BDOT500, GESUT, dane gestorów sieci), zapisane w projekcie
 (praca bez sieci). 12:37: GESUT i gestorzy oraz styl jak w Urbanie (qgis_glue).

 Ten sam mechanizm co w wtyczce Urban (core/um_dataserver.py,
 core/zasadnicza_um.py 1.1.0): pytamy usługę „dataserver” Oracle MapViewera,
 o którą pyta przeglądarka portalu. Nie jest to publiczny interfejs — format
 zapytania odczytany z ruchu przeglądarki (08.11.2026).

 Prawa (Urban core/terms.py, Piotr 09.11 i 11.11.2026; 30.12.2026: „To nie
 jest pełna baza BDOT, tylko jej publiczna część”): portal pokazuje bezpłatny
 podgląd BDOT500 i GESUT (geometria i opis z mapy, bez identyfikatorów, wersji
 i operatów). Zapis małego obszaru to nieistotna część bazy, granicą jest
 skala — jak w publicznym wydaniu wtyczki (zasadnicza_um.PREVIEW_SETS: gesut,
 bdot500, gestorzy): najwyżej 1 km² na jedno pobranie, metryczka ze źródłem
 i obowiązkami z warunków Urzędu; przy danych gestorów — właściciel zbioru.
 ***************************************************************************/

#ifndef UMMAPOBJECTS_H
#define UMMAPOBJECTS_H

#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QList>
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

#include <qgscoordinatetransformcontext.h>
#include <qgsgeometry.h>
#include <qgsrectangle.h>

class QNetworkReply;
class QgsProject;

/**
 * \ingroup core
 * Downloads objects of the Warsaw city portal's base map (BDOT500, GESUT,
 * utility owners' networks) for a small area into a GeoPackage in the project
 * folder and adds them to the project, styled like the Urban plugin.
 */
class UmMapObjects : public QObject
{
    Q_OBJECT

    Q_PROPERTY( bool busy READ busy NOTIFY busyChanged )

  public:
    //! One object, ready to be written.
    struct Record
    {
        QgsGeometry geometry;
        QVariantMap attributes;
    };

    explicit UmMapObjects( QObject *parent = nullptr );
    ~UmMapObjects() override;

    bool busy() const { return mBusy; }

    //! Sets of the portal: [{set, label, note}] — "bdot500", "gesut", "gestorzy".
    Q_INVOKABLE QVariantList sets() const;

    //! Entries of a set: [{set, key, id ("set:key"), label, themes, seen}].
    Q_INVOKABLE QVariantList themes( const QString &set ) const;

    //! BDOT500 entries (themes("bdot500")), kept for the first QML version.
    Q_INVOKABLE QVariantList bdot500Themes() const;

    //! The largest area of one download, in km².
    Q_INVOKABLE double maxKm2() const;

    //! Version of the reading of the office's terms; a new one asks the user again.
    Q_INVOKABLE QString termsVersion() const;

    //! What the user accepts before the first download (Polish).
    Q_INVOKABLE QString termsText() const;

    /**
     * Checks an area given as [xmin, ymin, xmax, ymax] in EPSG:2180.
     * Returns {ok, km2, tiles, message}.
     */
    Q_INVOKABLE QVariantMap checkArea( const QVariantList &bbox2180 ) const;

    /**
     * Starts the download of the entries \a keys ("set:key", see themes; a key
     * without a set means BDOT500) over the area \a bbox2180. Returns {ok,
     * message, tiles} at once; the result comes with finished(). The file goes
     * to the folder „podklady” of the project.
     */
    Q_INVOKABLE QVariantMap start( QgsProject *project, const QVariantList &bbox2180, const QStringList &keys );

    //! Stops the download; finished() comes with ok = false.
    Q_INVOKABLE void cancel();

    /**
     * Adds the layers of a finished download (the map given by finished) to
     * the project, in a group at the top of the layer tree. Returns the number
     * of layers added. Call with the layer list frozen (flatLayerTree.freeze).
     */
    Q_INVOKABLE int addToProject( QgsProject *project, const QVariantMap &result );

    //! Layers of earlier downloads in the project: [{id, name}].
    Q_INVOKABLE QVariantList downloadedLayers( QgsProject *project ) const;

    /**
     * Gives the layers of earlier downloads the current style (Urban's look),
     * also those from the first version, recognised by the layer name in the
     * file. Returns the number of layers restyled.
     */
    Q_INVOKABLE int restyleLayers( QgsProject *project ) const;

    /**
     * Rebuilds the groups of earlier downloads (top-level groups holding only
     * such layers) as set → entry (collapsed) → layers, with short names.
     * Returns the number of groups rebuilt. Call with the layer list frozen.
     */
    Q_INVOKABLE int organizeLayers( QgsProject *project ) const;

    // ----- parsing and writing, public for the tests

    //! The server's geometry (flat coordinates) as a geometry, or a null geometry.
    static QgsGeometry geometryFromServer( const QJsonObject &geometry );

    //! Attributes of one server feature: renamed columns undone, label; \a bdotCodes: object name from KOD.
    static QVariantMap attributesFromServer( const QJsonObject &feature, const QJsonObject &columnMap, const QString &theme, bool bdotCodes = true );

    //! Name of a BDOT500 object code (Dz.U. 2021 poz. 1385, zał. 1).
    static QString objectName( const QString &code );

    //! Layer kind of a geometry: "punkty", "linie", "powierzchnie" or empty.
    static QString kindOf( const QgsGeometry &geometry );

    /**
     * Writes \a layers (layer name -> records) and the table „metryczka”
     * (\a meta) into a new GeoPackage \a path (EPSG:2178). Returns an empty
     * string or the error. Safe to call outside the main thread.
     */
    static QString writeGeoPackage( const QString &path, const QHash<QString, QVector<Record>> &layers, const QVariantMap &meta, const QgsCoordinateTransformContext &context );

    /**
     * Parses one answer of the server into \a features (JSON objects of the
     * features, geometry untouched) and \a columnMap. Returns an empty string,
     * "bbox" when the server refused the form of the bbox, or the error.
     */
    static QString parseAnswer( const QByteArray &data, QJsonArray &features, QJsonObject &columnMap );

    //! Tests only: another address of the service (empty: the portal's); forgets the bbox form.
    static void setServiceUrlForTests( const QString &url );

  signals:
    void busyChanged();

    //! \a done tiles of \a total asked; \a text: theme being fetched.
    void progress( int done, int total, const QString &text );

    /**
     * {ok, message, path, date, group, layers: [{name, label, set, key, kind, count}],
     *  total, requests, lost, km2}
     */
    void finished( const QVariantMap &result );

  private:
    struct Job
    {
        QString set;
        QString key;
        QString label;
        QString element;
        QString theme;
    };

    struct Tile
    {
        int job = 0;
        QgsRectangle box;
        int depth = 0;
    };

    void setBusy( bool busy );
    void sendNext();
    void onReply();
    void fail( const QString &message );
    void finishDownload();
    void finishWrite( const QString &error );
    QVariantMap metadata() const;

    bool mBusy = false;
    bool mCancelled = false;
    QVector<Job> mJobs;
    QList<Tile> mQueue;
    Tile mCurrent;
    QgsRectangle mArea; // EPSG:2178
    double mKm2 = 0;
    int mRequests = 0;
    int mDone = 0;
    int mTotal = 0;
    int mLost = 0;
    int mFormTry = 0; //!< bbox form being tried while the server's choice is unknown
    int mRetry = 0;   //!< repeats of the current tile after a network error
    QSet<QString> mSeen;
    QHash<QString, QVector<Record>> mLayers;
    QHash<QString, QVariantMap> mLayerInfo;
    QString mPath;
    QString mStartedAt;
    QStringList mSetTitles; //!< "BDOT500", "GESUT", "Gestorzy" of the current download
    QPointer<QNetworkReply> mReply;
    QgsCoordinateTransformContext mContext;

    //! Index of the bbox form the server accepted (for the whole session), -1 unknown.
    static int sVariant;
    static QString sServiceUrl;
};

#endif // UMMAPOBJECTS_H
