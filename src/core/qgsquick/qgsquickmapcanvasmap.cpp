/***************************************************************************
  qgsquickmapcanvasmap.cpp
  --------------------------------------
  Date                 : 10.12.2014
  Copyright            : (C) 2014 by Matthias Kuhn
  Email                : matthias (at) opengis.ch
 ***************************************************************************
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 ***************************************************************************/

#include "qgsquickmapcanvasmap.h"
#include "qgsquickmapsettings.h"

#include <QQuickWindow>
#include <QSGSimpleTextureNode>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QLoggingCategory>
#include <QScreen>
#include <QSettings>
#include <QRegularExpression>
#include <qgis.h>
#include <qgsannotationlayer.h>
#include <qgsexpressioncontextutils.h>
#include <qgsgrouplayer.h>
#include <qgslabelingresults.h>
#include <qgsmaplayerelevationproperties.h>
#include <qgsmaplayertemporalproperties.h>
#include <qgsmaprenderercache.h>
#include <qgsmaprendererparalleljob.h>
#include <qgsmaprenderersequentialjob.h>
#include <qgsmessagelog.h>
#include <qgspallabeling.h>
#include <qgsproject.h>
#include <qgssymbollayerutils.h>
#include <qgsvectorlayer.h>

#include <algorithm>
#include <cmath>

// WorkFieldGIS 29.12.2026 [WF-PREVIEW-LOG] — czasy rysowania mapy i podglądu
// otoczenia. Wyciszenie: QT_LOGGING_RULES="workfield.preview=false".
Q_LOGGING_CATEGORY( wfPreviewLog, "workfield.preview" )

// WorkFieldGIS 29.12.2026 [WF-RENDER-TEST] — pomiar: ile czasu i pamięci kosztuje narysowanie
// obszaru N razy szerszego i wyższego od ekranu (N×N ekranów), z tymi samymi warstwami,
// skalą i rozdzielczością co widok. Wyzwalacz: plik wf_render_test.txt w katalogu projektu
// (np. „2,3,4,6,8”); po uruchomieniu zmienia nazwę na wf_render_test_done_<czas>.txt.
// Kolejne rysowania idą po sobie, w tle; wynik tylko w logu „workfield.preview”.
namespace
{
  long wfProcStatusKb( const char *key )
  {
    QFile f( QStringLiteral( "/proc/self/status" ) );
    if ( !f.open( QIODevice::ReadOnly ) )
      return -1;
    const QList<QByteArray> lines = f.readAll().split( '\n' );
    for ( const QByteArray &line : lines )
    {
      if ( line.startsWith( key ) )
        return line.mid( static_cast<int>( qstrlen( key ) ) ).trimmed().split( ' ' ).value( 0 ).toLong();
    }
    return -1;
  }

  void wfRunRenderTest( const QgsMapSettings &base, QList<double> factors )
  {
    if ( factors.isEmpty() )
    {
      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] koniec; RSS %1 MB, szczyt procesu %2 MB" )
                                            .arg( wfProcStatusKb( "VmRSS:" ) / 1024 )
                                            .arg( wfProcStatusKb( "VmHWM:" ) / 1024 );
      return;
    }
    const double factor = factors.takeFirst();
    QgsMapSettings settings = base;
    const QSize baseSize = base.outputSize();
    settings.setOutputSize( QSize( qRound( baseSize.width() * factor ), qRound( baseSize.height() * factor ) ) );
    QgsRectangle extent = base.extent();
    extent.scale( factor );
    settings.setExtent( extent );
    const QSize devSize = settings.deviceOutputSize();
    const qint64 imageBytes = static_cast<qint64>( devSize.width() ) * devSize.height() * 4;
    if ( devSize.width() > 20000 || devSize.height() > 20000 || imageBytes > 600LL * 1024 * 1024 )
    {
      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] x%1 pominiete: obraz %2 x %3 px = %4 MB (limit testu 600 MB)" )
                                            .arg( factor )
                                            .arg( devSize.width() )
                                            .arg( devSize.height() )
                                            .arg( imageBytes / ( 1024 * 1024 ) );
      wfRunRenderTest( base, factors );
      return;
    }
    const long rssBefore = wfProcStatusKb( "VmRSS:" );
    const long hwmBefore = wfProcStatusKb( "VmHWM:" );
    QgsMapRendererParallelJob *job = new QgsMapRendererParallelJob( settings );
    const qint64 startMs = QDateTime::currentMSecsSinceEpoch();
    QObject::connect( job, &QgsMapRendererJob::finished, job, [job, base, factors, factor, devSize, imageBytes, rssBefore, hwmBefore, startMs]() {
      QImage image = job->renderedImage();
      const long rssAfter = wfProcStatusKb( "VmRSS:" );
      const long hwmAfter = wfProcStatusKb( "VmHWM:" );
      QgsProject *project = QgsProject::instance();
      const QList<QgsMapLayer *> projectLayers = project->mapLayers().values();
      const QHash<QgsMapLayer *, int> times = job->perLayerRenderingTime();
      QStringList parts;
      for ( auto it = times.constBegin(); it != times.constEnd(); ++it )
      {
        if ( it.key() && projectLayers.contains( it.key() ) )
          parts << QStringLiteral( "%1=%2ms" ).arg( it.key()->name() ).arg( it.value() );
      }
      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] x%1 (%2 ekranow): %3 x %4 px, obraz %5 MB, czas %6 ms, RSS %7 -> %8 MB, szczyt %9 -> %10 MB, obraz pusty: %11; warstwy: %12" )
                                            .arg( factor )
                                            .arg( factor * factor )
                                            .arg( devSize.width() )
                                            .arg( devSize.height() )
                                            .arg( imageBytes / ( 1024 * 1024 ) )
                                            .arg( QDateTime::currentMSecsSinceEpoch() - startMs )
                                            .arg( rssBefore / 1024 )
                                            .arg( rssAfter / 1024 )
                                            .arg( hwmBefore / 1024 )
                                            .arg( hwmAfter / 1024 )
                                            .arg( image.isNull() ? QStringLiteral( "TAK" ) : QStringLiteral( "nie" ) )
                                            .arg( parts.join( QStringLiteral( ", " ) ) );
      image = QImage();
      job->deleteLater();
      QTimer::singleShot( 500, [base, factors]() { wfRunRenderTest( base, factors ); } );
    } );
    job->start();
  }
} // namespace


QgsQuickMapCanvasMap::QgsQuickMapCanvasMap( QQuickItem *parent )
  : QQuickItem( parent )
  , mMapSettings( std::make_unique<QgsQuickMapSettings>() )
  , mCache( std::make_unique<QgsMapRendererCache>() )
{
  connect( this, &QQuickItem::windowChanged, this, &QgsQuickMapCanvasMap::onWindowChanged );
  connect( &mRefreshTimer, &QTimer::timeout, this, [this] { refreshMap(); } );
  connect( &mMapUpdateTimer, &QTimer::timeout, this, &QgsQuickMapCanvasMap::renderJobUpdated );

  connect( mMapSettings.get(), &QgsQuickMapSettings::extentChanged, this, &QgsQuickMapCanvasMap::onExtentChanged );
  connect( mMapSettings.get(), &QgsQuickMapSettings::rotationChanged, this, &QgsQuickMapCanvasMap::onRotationChanged );
  connect( mMapSettings.get(), &QgsQuickMapSettings::layersChanged, this, &QgsQuickMapCanvasMap::onLayersChanged );
  connect( mMapSettings.get(), &QgsQuickMapSettings::temporalStateChanged, this, &QgsQuickMapCanvasMap::onTemporalStateChanged );
  connect( mMapSettings.get(), &QgsQuickMapSettings::zRangeChanged, this, &QgsQuickMapCanvasMap::onZRangeChanged );

  connect( this, &QgsQuickMapCanvasMap::renderStarting, this, &QgsQuickMapCanvasMap::isRenderingChanged );
  connect( this, &QgsQuickMapCanvasMap::mapCanvasRefreshed, this, &QgsQuickMapCanvasMap::isRenderingChanged );

  mMapUpdateTimer.setSingleShot( false );
  mMapUpdateTimer.setInterval( 250 );
  mRefreshTimer.setSingleShot( true );
  setTransformOrigin( QQuickItem::Center );
  setFlags( QQuickItem::ItemHasContents );

  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LABELS]
  const QSettings wfSettings;
  mWfKeepPreviewMs = wfSettings.value( QStringLiteral( "WorkField/previewKeepMs" ), 4000 ).toInt();
  mWfPreviewLabels = wfSettings.value( QStringLiteral( "WorkField/previewLabels" ), true ).toBool();
}

QgsQuickMapCanvasMap::~QgsQuickMapCanvasMap()
{
  // Cancel render jobs blocking and delete them synchronously (mirrors
  // QgsMapCanvas::cancelJobs()). The non-blocking stopRendering() path would
  // let a still-active job outlive this canvas and dereference the freed
  // mCache from its QFutureWatcher slots once the workers wind down.
  if ( mJob )
  {
    whileBlocking( mJob )->cancel();
    delete mJob;
    mJob = nullptr;
  }

  for ( QgsMapRendererQImageJob *job : std::as_const( mPreviewJobs ) )
  {
    if ( job )
    {
      whileBlocking( job )->cancel();
      delete job;
    }
  }
  mPreviewJobs.clear();
}

QgsQuickMapSettings *QgsQuickMapCanvasMap::mapSettings() const
{
  return mMapSettings.get();
}

void QgsQuickMapCanvasMap::rotate( double degrees )
{
  mMapSettings->setRotation( mMapSettings->rotation() + degrees );
}

void QgsQuickMapCanvasMap::zoomByFactor( const QPointF center, qreal factor, bool handleMargins )
{
  QgsRectangle extent = mMapSettings->extent();
  QgsPoint oldCenter( extent.center() );
  QgsPoint mousePos( mMapSettings->screenToCoordinate( center ) );

  QgsPointXY newCenter( mousePos.x() + ( ( oldCenter.x() - mousePos.x() ) * factor ),
                        mousePos.y() + ( ( oldCenter.y() - mousePos.y() ) * factor ) );

  // same as zoomWithCenter (no coordinate transformations are needed)
  extent.scale( factor, &newCenter );
  mMapSettings->setExtent( extent, handleMargins );
}

void QgsQuickMapCanvasMap::zoomScale( const QPointF center, qreal scale, bool handleMargins )
{
  QgsRectangle extent = mMapSettings->extent();
  const double oldScale = mMapSettings->computeScaleForExtent( extent, handleMargins );
  const QgsPoint oldCenter( extent.center() );

  extent += QgsVector( center.x() - oldCenter.x(), center.y() - oldCenter.y() );
  extent.scale( scale / oldScale );

  mMapSettings->setExtent( extent, handleMargins );
}

void QgsQuickMapCanvasMap::pan( const QPointF oldPos, const QPointF newPos )
{
  QgsPoint start = mMapSettings->screenToCoordinate( oldPos.toPoint() );
  QgsPoint end = mMapSettings->screenToCoordinate( newPos.toPoint() );

  double dx = end.x() - start.x();
  double dy = end.y() - start.y();

  // modify the extent
  QgsRectangle extent = mMapSettings->extent();

  extent.setXMinimum( extent.xMinimum() + dx );
  extent.setXMaximum( extent.xMaximum() + dx );
  extent.setYMaximum( extent.yMaximum() + dy );
  extent.setYMinimum( extent.yMinimum() + dy );

  mMapSettings->setExtent( extent );
}

void QgsQuickMapCanvasMap::refreshMap()
{
  stopRendering(); // if any...

  QgsMapSettings mapSettings = mMapSettings->mapSettings();
  if ( !mapSettings.hasValidSettings() )
    return;

  if ( !qgsDoubleNear( mQuality, 1.0 ) )
  {
    mapSettings.setOutputSize( mapSettings.outputSize() * mQuality );
    mapSettings.setOutputDpi( mapSettings.outputDpi() * mQuality );
  }

  //build the expression context
  QgsExpressionContext expressionContext;
  expressionContext << QgsExpressionContextUtils::globalScope()
                    << QgsExpressionContextUtils::mapSettingsScope( mapSettings );

  QgsProject *project = mMapSettings->project();
  if ( project )
  {
    expressionContext << QgsExpressionContextUtils::projectScope( project );

    mapSettings.setLabelingEngineSettings( project->labelingEngineSettings() );

    // render main annotation layer above all other layers
    QList<QgsMapLayer *> allLayers = mapSettings.layers();
    allLayers.insert( 0, project->mainAnnotationLayer() );
    mapSettings.setLayers( allLayers );
  }

  mapSettings.setExpressionContext( expressionContext );

  // enables on-the-fly simplification of geometries to spend less time rendering
  mapSettings.setFlag( Qgis::MapSettingsFlag::UseRenderingOptimization );
  // with incremental rendering - enables updates of partially rendered layers (good for WMTS, XYZ layers)
  mapSettings.setFlag( Qgis::MapSettingsFlag::RenderPartialOutput, mIncrementalRendering );
  // pick a better image format across all platforms
  mapSettings.setOutputImageFormat( QImage::Format_RGBA8888_Premultiplied );

  // create the renderer job
  Q_ASSERT( !mJob );
  mJob = new QgsMapRendererParallelJob( mapSettings );

  if ( mIncrementalRendering )
    mMapUpdateTimer.start();

  connect( mJob, &QgsMapRendererJob::renderingLayersFinished, this, &QgsQuickMapCanvasMap::renderJobUpdated );
  connect( mJob, &QgsMapRendererJob::finished, this, &QgsQuickMapCanvasMap::renderJobFinished );
  mJob->setCache( mCache.get() );
  mJob->setLayerRenderingTimeHints( mLastLayerRenderTime );

  mJob->start();
  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LOG]
  mJobTimer.start();
  mWfKeepLogged = false;
  // [WF-PREVIEW-ORDER] skąd przesuwamy: środek obrazu widocznego przed tym rysowaniem
  mWfPrevValid = !mImage.isNull() && mImageMapSettings.hasValidSettings();
  if ( mWfPrevValid )
    mWfPrevCenter = mImageMapSettings.visibleExtent().center();

  if ( !mSilentRefresh )
  {
    emit renderStarting();
  }
}

void QgsQuickMapCanvasMap::renderJobUpdated()
{
  if ( !mJob )
    return;

  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] — częściowy obraz nowego widoku
  // ma tylko warstwy już narysowane (bez wolnych warstw i bez etykiet). Gdy stary
  // obraz razem z gotowym podglądem otoczenia pokrywa nowy widok, zostawiamy go
  // na ekranie do końca rysowania (najwyżej mWfKeepPreviewMs), zamiast zrzucać
  // podgląd po 250 ms. Zgłoszenie Piotra 29.12: korony, etykiety, BDOT500 i OSM
  // pojawiały się ok. 1,5 s po każdym przesunięciu, także w miejscach już widzianych.
  if ( mPreviewJobsEnabled && mWfKeepPreviewMs > 0 && mJobTimer.isValid() && mJobTimer.elapsed() < mWfKeepPreviewMs )
  {
    // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP3] — pola liczone w układzie ekranu, tak jak
    // układa je startPreviewJob, więc także dla obróconej mapy (v2 wyłączała się przy
    // każdym obrocie). Pasek węższy niż 3 % ekranu przy krawędzi nie wymaga pola —
    // przesunięcie palcem zawsze trochę zbacza w bok. Decyzja trafia do logu raz na rysowanie.
    const QgsMapSettings &newSettings = mJob->mapSettings();
    const double scaleRatio = mImageMapSettings.scale() > 0 ? newSettings.scale() / mImageMapSettings.scale() : 0;
    bool covered = true;
    QString reason;
    double wfCover = -1;
    QStringList missingList;
    if ( std::abs( newSettings.rotation() - mImageMapSettings.rotation() ) > 0.01 )
    {
      covered = false;
      reason = QStringLiteral( "zmieniony obrot" );
    }
    else if ( scaleRatio <= 0.5 || scaleRatio >= 2.0 )
    {
      covered = false;
      reason = QStringLiteral( "skala x%1" ).arg( scaleRatio, 0, 'f', 2 );
    }
    else
    {
      // WorkFieldGIS 29.12.2026 [WF-PREVIEW-COVER] — v3 zrzucała podgląd, gdy brakowało
      // choć jednego pola, którego dotyka nowy widok, a pola przepadały przy każdym kolejnym
      // przesunięciu (test 14:38: 6 razy na 7). Teraz liczy się, jaką część nowego widoku
      // pokrywa stary obraz z gotowymi polami. Od 30 % (WorkField/previewKeepMinCover; v4: 60 %) obraz
      // zostaje, a brakujący pasek dochodzi przy końcu rysowania — częściowy obraz jednej
      // wolnej warstwy i tak byłby w tym miejscu pusty.
      // v5 (test 14:59): zrzucenie pokazuje częściowy obraz rysowany od zera także tam,
      // gdzie stary obraz był dobry — to wygląda gorzej niż pusty pasek przy krawędzi.
      static const double wfMinCover = QSettings().value( QStringLiteral( "WorkField/previewKeepMinCover" ), 0.3 ).toDouble();
      QgsMapSettings oldUnrotated = mImageMapSettings;
      oldUnrotated.setRotation( 0 );
      const QgsRectangle oldRect = oldUnrotated.visibleExtent();
      const double W = oldRect.width();
      const double H = oldRect.height();
      const QgsPointXY oldCenter = oldRect.center();
      const QgsPointXY newCenter = newSettings.visibleExtent().center();
      const double rad = mImageMapSettings.rotation() * M_PI / 180.0;
      const double ddx = newCenter.x() - oldCenter.x();
      const double ddy = newCenter.y() - oldCenter.y();
      const double u = ddx * std::cos( rad ) + ddy * std::sin( rad );
      const double v = -ddx * std::sin( rad ) + ddy * std::cos( rad );
      if ( W <= 0 || H <= 0 )
      {
        covered = false;
        reason = QStringLiteral( "pusty zasieg" );
      }
      else
      {
        // nowy widok w jednostkach starego ekranu, od jego środka; pola jak w startPreviewJob
        const double x0 = u / W - 0.5 * scaleRatio;
        const double x1 = u / W + 0.5 * scaleRatio;
        const double y0 = v / H - 0.5 * scaleRatio;
        const double y1 = v / H + 0.5 * scaleRatio;
        const double total = ( x1 - x0 ) * ( y1 - y0 );
        double have = 0;
        for ( int r = 0; r <= 2; ++r )
        {
          for ( int c = 0; c <= 2; ++c )
          {
            const double ix = std::max( 0.0, std::min( x1, c - 0.5 ) - std::max( x0, c - 1.5 ) );
            const double iy = std::max( 0.0, std::min( y1, 1.5 - r ) - std::max( y0, 0.5 - r ) );
            if ( ix * iy <= 0 )
              continue;
            const int q = r * 3 + c;
            if ( q == 4 || mWfReadyQuadrants.contains( q ) )
              have += ix * iy;
            else
              missingList << QString::number( q );
          }
        }
        wfCover = total > 0 ? have / total : 0;
        if ( wfCover < wfMinCover )
        {
          covered = false;
          reason = QStringLiteral( "pokrycie %1% (brak pol %2; przesuniecie %3 x %4 ekranu)" )
                     .arg( qRound( wfCover * 100 ) )
                     .arg( missingList.isEmpty() ? QStringLiteral( "-" ) : missingList.join( ',' ) )
                     .arg( u / W, 0, 'f', 2 )
                     .arg( v / H, 0, 'f', 2 );
        }
      }
    }
    if ( !mWfKeepLogged )
    {
      mWfKeepLogged = true;
      QList<int> ready = mWfReadyQuadrants.values();
      std::sort( ready.begin(), ready.end() );
      QStringList readyList;
      for ( int q : std::as_const( ready ) )
        readyList << QString::number( q );
      if ( covered )
        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-KEEP] podglad zostaje (pokrycie %1%; brak: %2; gotowe: %3)" )
                                              .arg( qRound( wfCover * 100 ) )
                                              .arg( missingList.isEmpty() ? QStringLiteral( "-" ) : missingList.join( ',' ), readyList.join( ',' ) );
      else
        qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-DROP] %1 (gotowe: %2; obrot %3)" )
                                              .arg( reason, readyList.join( ',' ) )
                                              .arg( mImageMapSettings.rotation(), 0, 'f', 2 );
    }
    if ( covered )
      return;
  }

  mImage = mJob->renderedImage();
  mImageMapSettings = mJob->mapSettings();
  clearPreviews();

  mDirty = true;
  // Temporarily freeze the canvas, we only need to reset the geometry but not trigger a repaint
  bool freeze = mFreeze;
  mFreeze = true;
  updateTransform( true );
  mFreeze = freeze;

  update();
}

void QgsQuickMapCanvasMap::renderJobFinished()
{
  if ( !mJob )
    return;

  const QgsMapRendererJob::Errors errors = mJob->errors();
  for ( const QgsMapRendererJob::Error &error : errors )
  {
    QgsMessageLog::logMessage( QStringLiteral( "%1 :: %2" ).arg( error.layerID, error.message ), tr( "Rendering" ) );
  }

  // take labeling results before emitting renderComplete, so labeling map tools
  // connected to signal work with correct results
  delete mLabelingResults;
  mLabelingResults = mJob->takeLabelingResults();

  mImage = mJob->renderedImage();
  mImageMapSettings = mJob->mapSettings();
  clearPreviews();

  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-LOG] — czas widoku i najwolniejsze warstwy.
  // Wskaźniki warstw sprawdzamy na liście projektu, zanim po nie sięgniemy.
  if ( wfPreviewLog().isInfoEnabled() )
  {
    QgsProject *wfProject = mMapSettings->project() ? mMapSettings->project() : QgsProject::instance();
    const QList<QgsMapLayer *> projectLayers = wfProject->mapLayers().values();
    const QHash<QgsMapLayer *, int> times = mJob->perLayerRenderingTime();
    QList<QPair<int, QString>> sorted;
    for ( auto it = times.constBegin(); it != times.constEnd(); ++it )
    {
      if ( it.key() && projectLayers.contains( it.key() ) )
        sorted << qMakePair( it.value(), it.key()->name() );
    }
    std::sort( sorted.begin(), sorted.end(), []( const QPair<int, QString> &a, const QPair<int, QString> &b ) { return a.first > b.first; } );
    QStringList parts;
    for ( int i = 0; i < sorted.size() && i < 8; ++i )
      parts << QStringLiteral( "%1=%2ms" ).arg( sorted.at( i ).second ).arg( sorted.at( i ).first );
    qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-LOG] widok %1 ms; warstwy: %2" )
                                          .arg( mJobTimer.isValid() ? mJobTimer.elapsed() : -1 )
                                          .arg( parts.join( QStringLiteral( ", " ) ) );
  }

  // WorkFieldGIS 29.12.2026 [WF-RENDER-TEST] — wyzwalacz pomiaru (plik w katalogu projektu)
  {
    QgsProject *wfTestProject = mMapSettings->project() ? mMapSettings->project() : QgsProject::instance();
    const QString wfHome = wfTestProject->homePath();
    const QString wfTrigger = wfHome + QStringLiteral( "/wf_render_test.txt" );
    static QDateTime wfLastTrigger;
    if ( !wfHome.isEmpty() && QFileInfo::exists( wfTrigger ) && QFileInfo( wfTrigger ).lastModified() != wfLastTrigger )
    {
      wfLastTrigger = QFileInfo( wfTrigger ).lastModified();
      QString spec;
      QFile triggerFile( wfTrigger );
      if ( triggerFile.open( QIODevice::ReadOnly ) )
        spec = QString::fromUtf8( triggerFile.readAll() ).trimmed();
      triggerFile.close();
      QFile::rename( wfTrigger, wfHome + QStringLiteral( "/wf_render_test_done_%1.txt" ).arg( QDateTime::currentDateTime().toString( QStringLiteral( "yyyyMMdd_HHmmss" ) ) ) );
      QList<double> factors;
      const QStringList tokens = spec.split( QRegularExpression( QStringLiteral( "[,;\\s]+" ) ), Qt::SkipEmptyParts );
      for ( const QString &token : tokens )
      {
        bool ok = false;
        const double value = token.toDouble( &ok );
        if ( ok && value >= 1.0 && value <= 12.0 )
          factors << value;
      }
      if ( factors.isEmpty() )
        factors = { 2, 3, 4, 6, 8 };
      qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-RENDER-TEST] start: ekran %1 x %2 px, skala 1:%3, RSS %4 MB, szczyt %5 MB, mnozniki %6" )
                                            .arg( mImageMapSettings.deviceOutputSize().width() )
                                            .arg( mImageMapSettings.deviceOutputSize().height() )
                                            .arg( qRound( mImageMapSettings.scale() ) )
                                            .arg( wfProcStatusKb( "VmRSS:" ) / 1024 )
                                            .arg( wfProcStatusKb( "VmHWM:" ) / 1024 )
                                            .arg( spec.isEmpty() ? QStringLiteral( "2,3,4,6,8" ) : spec );
      wfRunRenderTest( mImageMapSettings, factors );
    }
  }

  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-ORDER] — pola podglądu najpierw w kierunku
  // ostatniego przesunięcia (te same kolejności co przy podążaniu za GPS w QML).
  if ( mWfPrevValid )
  {
    // [WF-PREVIEW-ORDER] v3: kierunek w układzie ekranu, także dla obróconej mapy
    QgsMapSettings wfUnrotated = mImageMapSettings;
    wfUnrotated.setRotation( 0 );
    const QgsRectangle wfNewExtent = wfUnrotated.visibleExtent();
    const double ddx = wfNewExtent.center().x() - mWfPrevCenter.x();
    const double ddy = wfNewExtent.center().y() - mWfPrevCenter.y();
    const double rad = mImageMapSettings.rotation() * M_PI / 180.0;
    const double u = ddx * std::cos( rad ) + ddy * std::sin( rad );
    const double v = -ddx * std::sin( rad ) + ddy * std::cos( rad );
    if ( std::hypot( u, v ) > 0.1 * wfNewExtent.width() )
    {
      double direction = std::atan2( u, v ) * 180.0 / M_PI;
      if ( direction < 0 )
        direction += 360.0;
      static const QList<QList<int>> wfOrders = {
        { 1, 2, 0, 5, 3, 8, 6, 7 }, // N
        { 2, 5, 1, 8, 0, 7, 3, 6 }, // NE
        { 5, 8, 2, 7, 1, 6, 0, 3 }, // E
        { 8, 7, 5, 6, 2, 3, 1, 0 }, // SE
        { 7, 8, 6, 5, 3, 2, 0, 1 }, // S
        { 6, 7, 3, 8, 0, 5, 1, 2 }, // SW
        { 3, 6, 0, 7, 1, 8, 2, 5 }, // W
        { 0, 1, 3, 2, 6, 5, 7, 8 }, // NW
      };
      const int sector = static_cast<int>( std::floor( std::fmod( direction + 22.5, 360.0 ) / 45.0 ) ) % 8;
      setPreviewJobsQuadrants( wfOrders.at( sector ) );
    }
  }

  // now we are in a slot called from mJob - do not delete it immediately
  // so the class is still valid when the execution returns to the class
  mJob->deleteLater();
  mJob = nullptr;
  mDirty = true;
  mMapUpdateTimer.stop();

  // Temporarily freeze the canvas, we only need to reset the geometry but not trigger a repaint
  bool freeze = mFreeze;
  mFreeze = true;
  updateTransform( true );
  mFreeze = freeze;

  update();
  if ( !mSilentRefresh )
  {
    emit mapCanvasRefreshed();
  }
  else
  {
    mSilentRefresh = false;
  }

  if ( mDeferredRefreshPending )
  {
    mDeferredRefreshPending = false;
    mSilentRefresh = true;
    refresh( true );
  }
  else if ( mPreviewJobsEnabled )
  {
    startPreviewJobs();
  }
}

void QgsQuickMapCanvasMap::layerRepaintRequested( bool deferred )
{
  if ( mMapSettings->outputSize().isNull() )
    return; // the map image size has not been set yet

  if ( deferred || mForceDeferredLayersRepaint || mFreeze )
  {
    if ( !mJob && !mRefreshTimer.isActive() )
    {
      mSilentRefresh = true;
      refresh( true );
    }
    else
    {
      mDeferredRefreshPending = true;
    }
  }
  else
  {
    refresh();
  }
}

void QgsQuickMapCanvasMap::onWindowChanged( QQuickWindow *window )
{
  if ( mWindow == window )
    return;

  if ( mWindow )
    disconnect( mWindow, &QQuickWindow::screenChanged, this, &QgsQuickMapCanvasMap::onScreenChanged );

  if ( window )
  {
    connect( window, &QQuickWindow::screenChanged, this, &QgsQuickMapCanvasMap::onScreenChanged );
    onScreenChanged( window->screen() );
  }

  mWindow = window;
}

void QgsQuickMapCanvasMap::onScreenChanged( QScreen *screen )
{
  if ( screen )
  {
    if ( screen->devicePixelRatio() > 0 )
    {
      mMapSettings->setDevicePixelRatio( screen->devicePixelRatio() );
      mMapSettings->setOutputSize( size().toSize() );
    }

    mMapSettings->setOutputDpi( !qgetenv( "QT_SCALE_FACTOR" ).isEmpty() ? screen->logicalDotsPerInch() : screen->physicalDotsPerInch() );
  }
}

void QgsQuickMapCanvasMap::onExtentChanged()
{
  updateTransform();

  // And trigger a new rendering job
  refresh();
}

void QgsQuickMapCanvasMap::onRotationChanged()
{
  updateTransform();

  // And trigger a new rendering job
  refresh();
}

void QgsQuickMapCanvasMap::onTemporalStateChanged()
{
  clearTemporalCache();

  // And trigger a new rendering job
  refresh();
}

void QgsQuickMapCanvasMap::onZRangeChanged()
{
  clearElevationCache();

  // And trigger a new rendering job
  refresh();
}

void QgsQuickMapCanvasMap::updateTransform( bool skipSmooth )
{
  const QgsPointXY center = mImageMapSettings.extent().center();
  const QgsPointXY pixelPt = mMapSettings->coordinateToScreen( QgsPoint( center.x(), center.y() ) );

  if ( mSmooth && !skipSmooth )
  {
    setProperty( "scale", ( mImageMapSettings.mapUnitsPerPixel() * mQuality ) / mMapSettings->mapSettings().mapUnitsPerPixel() );
    setProperty( "rotation", mMapSettings->mapSettings().rotation() - mImageMapSettings.rotation() );
    setProperty( "x", pixelPt.x() - static_cast<qreal>( mMapSettings->outputSize().width() ) / mMapSettings->devicePixelRatio() / 2 );
    setProperty( "y", pixelPt.y() - static_cast<qreal>( mMapSettings->outputSize().height() ) / mMapSettings->devicePixelRatio() / 2 );
  }
  else
  {
    setScale( ( mImageMapSettings.mapUnitsPerPixel() * mQuality ) / mMapSettings->mapSettings().mapUnitsPerPixel() );
    setRotation( mMapSettings->mapSettings().rotation() - mImageMapSettings.rotation() );
    setX( pixelPt.x() - static_cast<qreal>( mMapSettings->outputSize().width() ) / mMapSettings->devicePixelRatio() / 2 );
    setY( pixelPt.y() - static_cast<qreal>( mMapSettings->outputSize().height() ) / mMapSettings->devicePixelRatio() / 2 );
  }
}

int QgsQuickMapCanvasMap::mapUpdateInterval() const
{
  return mMapUpdateTimer.interval();
}

void QgsQuickMapCanvasMap::setMapUpdateInterval( int mapUpdateInterval )
{
  if ( mMapUpdateTimer.interval() == mapUpdateInterval )
    return;

  mMapUpdateTimer.setInterval( mapUpdateInterval );

  emit mapUpdateIntervalChanged();
}

bool QgsQuickMapCanvasMap::incrementalRendering() const
{
  return mIncrementalRendering;
}

void QgsQuickMapCanvasMap::setIncrementalRendering( bool incrementalRendering )
{
  if ( incrementalRendering == mIncrementalRendering )
    return;

  mIncrementalRendering = incrementalRendering;
  emit incrementalRenderingChanged();
}

double QgsQuickMapCanvasMap::quality() const
{
  return mQuality;
}

void QgsQuickMapCanvasMap::setQuality( double quality )
{
  quality = std::clamp( quality, 0.5, 1.0 );
  if ( mQuality == quality )
    return;

  mQuality = quality;
  emit qualityChanged();

  // And trigger a new rendering job
  refresh();
}

bool QgsQuickMapCanvasMap::smooth() const
{
  return mSmooth;
}

void QgsQuickMapCanvasMap::setSmooth( bool smooth )
{
  if ( mSmooth == smooth )
    return;

  mSmooth = smooth;
  emit smoothChanged();
}

double QgsQuickMapCanvasMap::bottomMargin() const
{
  return mMapSettings->bottomMargin();
}

void QgsQuickMapCanvasMap::setBottomMargin( double bottomMargin )
{
  if ( mMapSettings->bottomMargin() == bottomMargin )
    return;

  mMapSettings->setBottomMargin( bottomMargin );
  emit bottomMarginChanged();
}

double QgsQuickMapCanvasMap::rightMargin() const
{
  return mMapSettings->rightMargin();
}

void QgsQuickMapCanvasMap::setRightMargin( double rightMargin )
{
  if ( mMapSettings->rightMargin() == rightMargin )
    return;

  mMapSettings->setRightMargin( rightMargin );
  emit rightMarginChanged();
}

bool QgsQuickMapCanvasMap::forceDeferredLayersRepaint() const
{
  return mForceDeferredLayersRepaint;
}

void QgsQuickMapCanvasMap::setForceDeferredLayersRepaint( bool deferred )
{
  if ( mForceDeferredLayersRepaint == deferred )
    return;

  mForceDeferredLayersRepaint = deferred;
  emit forceDeferredLayersRepaintChanged();
}

bool QgsQuickMapCanvasMap::freeze() const
{
  return mFreeze;
}

void QgsQuickMapCanvasMap::setFreeze( bool freeze )
{
  if ( freeze == mFreeze )
    return;

  mFreeze = freeze;

  if ( !mFreeze )
  {
    refresh();
  }

  emit freezeChanged();
}

bool QgsQuickMapCanvasMap::isRendering() const
{
  return mJob;
}

QSGNode *QgsQuickMapCanvasMap::updatePaintNode( QSGNode *oldNode, QQuickItem::UpdatePaintNodeData * )
{
  if ( mImage.isNull() )
  {
    delete oldNode;
    return nullptr;
  }

  QRectF rect( boundingRect() );
  QSizeF size = mImage.size();
  if ( !size.isEmpty() )
  {
    size /= mMapSettings->devicePixelRatio();
  }

  // Check for resizes that change the w/h ratio
  if ( !rect.isEmpty() && !size.isEmpty() && !qgsDoubleNear( rect.width() / rect.height(), ( size.width() ) / static_cast<double>( size.height() ), 3 ) )
  {
    if ( qgsDoubleNear( rect.height(), mImage.height() ) )
    {
      rect.setHeight( rect.width() / size.width() * size.height() );
    }
    else
    {
      rect.setWidth( rect.height() / size.height() * size.width() );
    }
  }

  QSGSimpleTextureNode *node = static_cast<QSGSimpleTextureNode *>( oldNode );
  bool setChildRects = false;
  if ( !node )
  {
    node = new QSGSimpleTextureNode();
    node->setFiltering( QSGTexture::Linear );
    node->setRect( rect );
    setChildRects = true;
  }
  else if ( node->rect() != rect )
  {
    node->setRect( rect );
    setChildRects = true;
  }

  if ( mDirty )
  {
    QSGTexture *texture = window()->createTextureFromImage( mImage, QQuickWindow::TextureIsOpaque );
    node->setTexture( texture );
    node->setOwnsTexture( true );
    mDirty = false;
  }

  if ( mDirtyPreviewNodes )
  {
    node->removeAllChildNodes();
    qDeleteAll( mPreviewNodes );
    mPreviewNodes.fill( nullptr, 8 );
    mDirtyPreviewNodes = false;
  }

  if ( !mPreviewImages.isEmpty() )
  {
    for ( auto previewImagesIterator = mPreviewImages.constBegin(); previewImagesIterator != mPreviewImages.constEnd(); ++previewImagesIterator )
    {
      const int quadrant = previewImagesIterator.key();
      const int childIndex = quadrant > 3 ? quadrant - 1 : quadrant;
      mPreviewNodes[childIndex] = new QSGSimpleTextureNode();
      QSGTexture *texture = window()->createTextureFromImage( previewImagesIterator.value(), QQuickWindow::TextureIsOpaque );
      mPreviewNodes[childIndex]->setTexture( texture );
      mPreviewNodes[childIndex]->setOwnsTexture( true );
      node->appendChildNode( mPreviewNodes[childIndex] );
    }
    mPreviewImages.clear();
    setChildRects = true;
  }

  if ( setChildRects )
  {
    for ( int i = 0; i < mPreviewNodes.size(); i++ )
    {
      if ( !mPreviewNodes[i] )
      {
        continue;
      }

      const int quadrant = i > 3 ? i + 1 : i;
      QRectF childRect( rect );
      // Adjust left/right
      if ( quadrant == 0 || quadrant == 3 || quadrant == 6 )
      {
        childRect.setLeft( rect.left() - rect.width() );
        childRect.setRight( rect.right() - rect.width() );
      }
      else if ( quadrant == 2 || quadrant == 5 || quadrant == 8 )
      {
        childRect.setLeft( rect.left() + rect.width() );
        childRect.setRight( rect.right() + rect.width() );
      }
      //Adjust top/bottom
      if ( quadrant < 3 )
      {
        childRect.setTop( rect.top() - rect.height() );
        childRect.setBottom( rect.bottom() - rect.height() );
      }
      else if ( quadrant > 5 )
      {
        childRect.setTop( rect.top() + rect.height() );
        childRect.setBottom( rect.bottom() + rect.height() );
      }

      mPreviewNodes[i]->setRect( childRect );
    }
  }

  return node;
}

void QgsQuickMapCanvasMap::geometryChange( const QRectF &newGeometry, const QRectF &oldGeometry )
{
  QQuickItem::geometryChange( newGeometry, oldGeometry );
  if ( newGeometry.size() != oldGeometry.size() )
  {
    mMapSettings->setOutputSize( newGeometry.size().toSize() );
    refresh();
  }
}

void QgsQuickMapCanvasMap::onLayersChanged()
{
  if ( mMapSettings->extent().isEmpty() )
    zoomToFullExtent();

  for ( const QMetaObject::Connection &conn : std::as_const( mLayerConnections ) )
  {
    disconnect( conn );
  }
  mLayerConnections.clear();

  const QList<QgsMapLayer *> layers = mMapSettings->layers();
  for ( const QgsMapLayer *layer : layers )
  {
    mLayerConnections << connect( layer, &QgsMapLayer::repaintRequested, this, &QgsQuickMapCanvasMap::layerRepaintRequested );
  }

  refresh();
}

void QgsQuickMapCanvasMap::destroyJob( QgsMapRendererJob *job )
{
  job->cancel();
  job->deleteLater();
}

void QgsQuickMapCanvasMap::stopRendering()
{
  if ( mJob )
  {
    mMapUpdateTimer.stop();

    disconnect( mJob, &QgsMapRendererJob::renderingLayersFinished, this, &QgsQuickMapCanvasMap::renderJobUpdated );
    disconnect( mJob, &QgsMapRendererJob::finished, this, &QgsQuickMapCanvasMap::renderJobFinished );

    if ( !mJob->isActive() )
      mJob->deleteLater();
    else
      connect( mJob, &QgsMapRendererJob::finished, mJob, &QObject::deleteLater );
    mJob->cancelWithoutBlocking();
    mJob = nullptr;
  }
  stopPreviewJobs();
}

void QgsQuickMapCanvasMap::zoomToFullExtent()
{
  QgsRectangle extent;
  const QList<QgsMapLayer *> layers = mMapSettings->layers();
  for ( QgsMapLayer *layer : layers )
  {
    // WorkFieldGIS 24.11.2026 [WF-EXTENT-BASEMAP] — podkłady (kafle wektorowe,
    // XYZ/WMS) mają zasięg całego świata. W projekcie z DXF podkład OSM wstawał
    // pierwszy, mapa skakała do „świata” w EPSG:2178 (skala 5000 km) i rysunek
    // dołożony chwilę później już jej nie przesuwał. Zasięg liczymy z danych.
    if ( layer->type() == Qgis::LayerType::VectorTile || layer->providerType() == QLatin1String( "wms" ) )
      continue;
    if ( mMapSettings->destinationCrs() != layer->crs() )
    {
      QgsCoordinateTransform transform( layer->crs(), mMapSettings->destinationCrs(), mMapSettings->transformContext() );
      try
      {
        extent.combineExtentWith( transform.transformBoundingBox( layer->extent() ) );
      }
      catch ( const QgsCsException & )
      {
        // Ignore extent if it can't be transformed
      }
    }
    else
    {
      extent.combineExtentWith( layer->extent() );
    }
  }
  // [WF-EXTENT-BASEMAP] same podkłady: zasięg zostaje pusty, więc pierwsza
  // warstwa z danymi (np. rysunek CAD) ustawi widok przy następnej zmianie warstw.
  if ( extent.isEmpty() )
  {
    refresh();
    return;
  }
  mMapSettings->setExtent( extent );

  refresh();
}

void QgsQuickMapCanvasMap::refresh( bool ignoreFreeze )
{
  if ( mMapSettings->outputSize().isNull() )
    return; // the map image size has not been set yet

  if ( ignoreFreeze || !mFreeze )
    mRefreshTimer.start( 1 );
}

void QgsQuickMapCanvasMap::clearElevationCache()
{
  if ( mCache )
  {
    bool invalidateLabels = false;
    const QList<QgsMapLayer *> layerList = mMapSettings->mapSettings().layers();
    for ( QgsMapLayer *layer : layerList )
    {
      if ( layer->elevationProperties() && layer->elevationProperties()->hasElevation() )
      {
        if ( QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer ) )
        {
          if ( vl->labelsEnabled() || vl->diagramsEnabled() || ( vl->renderer() && vl->renderer()->flags().testFlag( Qgis::FeatureRendererFlag::AffectsLabeling ) ) )
            invalidateLabels = true;
        }

        if ( layer->elevationProperties()->flags() & QgsMapLayerElevationProperties::FlagDontInvalidateCachedRendersWhenRangeChanges )
          continue;

        mCache->invalidateCacheForLayer( layer );
      }
      else if ( QgsGroupLayer *gl = qobject_cast<QgsGroupLayer *>( layer ) )
      {
        const QList<QgsMapLayer *> childLayers = gl->childLayers();
        auto match = std::find_if( childLayers.begin(), childLayers.end(), []( QgsMapLayer *layer ) {
          return layer->elevationProperties() && layer->elevationProperties()->hasElevation() && !( layer->elevationProperties()->flags() & QgsMapLayerElevationProperties::FlagDontInvalidateCachedRendersWhenRangeChanges );
        } );
        if ( match != childLayers.end() )
        {
          mCache->invalidateCacheForLayer( layer );
          break;
        }
      }
    }

    if ( invalidateLabels )
    {
      mCache->clearCacheImage( QStringLiteral( "_labels_" ) );
      mCache->clearCacheImage( QStringLiteral( "_preview_labels_" ) );
    }
  }
}

void QgsQuickMapCanvasMap::clearTemporalCache()
{
  if ( mCache )
  {
    bool invalidateLabels = false;
    const QList<QgsMapLayer *> layerList = mMapSettings->mapSettings().layers();
    for ( QgsMapLayer *layer : layerList )
    {
      bool alreadyInvalidatedThisLayer = false;
      if ( QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer ) )
      {
        if ( vl->renderer() && QgsSymbolLayerUtils::rendererFrameRate( vl->renderer() ) > -1 )
        {
          // layer has an animated symbol assigned, so we have to redraw it regardless of whether
          // or not it has temporal settings
          mCache->invalidateCacheForLayer( layer );
          alreadyInvalidatedThisLayer = true;
          // we can't shortcut and "continue" here, as we still need to check whether the layer
          // will cause label invalidation using the logic below
        }
      }

      if ( layer->temporalProperties() && layer->temporalProperties()->isActive() )
      {
        if ( QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer ) )
        {
          if ( vl->labelsEnabled() || vl->diagramsEnabled() || ( vl->renderer() && vl->renderer()->flags().testFlag( Qgis::FeatureRendererFlag::AffectsLabeling ) ) )
            invalidateLabels = true;
        }

        if ( layer->temporalProperties()->flags() & QgsTemporalProperty::FlagDontInvalidateCachedRendersWhenRangeChanges )
          continue;

        if ( !alreadyInvalidatedThisLayer )
        {
          mCache->invalidateCacheForLayer( layer );
        }
      }
      else if ( QgsGroupLayer *gl = qobject_cast<QgsGroupLayer *>( layer ) )
      {
        const QList<QgsMapLayer *> childLayers = gl->childLayers();
        auto match = std::find_if( childLayers.begin(), childLayers.end(), []( QgsMapLayer *layer ) {
          return layer->temporalProperties() && layer->temporalProperties()->isActive() && !( layer->temporalProperties()->flags() & QgsTemporalProperty::FlagDontInvalidateCachedRendersWhenRangeChanges );
        } );
        if ( match != childLayers.end() )
        {
          mCache->invalidateCacheForLayer( layer );
          break;
        }
      }
    }

    if ( invalidateLabels )
    {
      mCache->clearCacheImage( QStringLiteral( "_labels_" ) );
      mCache->clearCacheImage( QStringLiteral( "_preview_labels_" ) );
    }
  }
}

QList<QgsMapLayer *> filterLayersForRender( const QList<QgsMapLayer *> &layers )
{
  QList<QgsMapLayer *> filteredLayers;
  for ( QgsMapLayer *layer : layers )
  {
    if ( QgsAnnotationLayer *annotationLayer = qobject_cast<QgsAnnotationLayer *>( layer ) )
    {
      if ( const QgsMapLayer *linkedLayer = annotationLayer->linkedVisibilityLayer() )
      {
        if ( !layers.contains( linkedLayer ) )
          continue;
      }
    }
    filteredLayers.append( layer );
  }
  return filteredLayers;
}

bool QgsQuickMapCanvasMap::previewJobsEnabled() const
{
  return mPreviewJobsEnabled;
}

void QgsQuickMapCanvasMap::setPreviewJobsEnabled( bool enabled )
{
  if ( mPreviewJobsEnabled == enabled )
    return;

  mPreviewJobsEnabled = enabled;
  emit previewJobsEnabledChanged();

  if ( !mPreviewJobsEnabled )
  {
    clearPreviews();
  }
}

void QgsQuickMapCanvasMap::clearPreviews()
{
  mPreviewImages.clear();
  mWfPreviewCount = 0; // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP]
  mWfReadyQuadrants.clear(); // [WF-PREVIEW-KEEP2]
  mDirtyPreviewNodes = true;
}

QList<int> QgsQuickMapCanvasMap::previewJobsQuadrants() const
{
  return mPreviewJobsQuadrants;
}

void QgsQuickMapCanvasMap::setPreviewJobsQuadrants( const QList<int> &quadrants )
{
  if ( mPreviewJobsQuadrants == quadrants )
    return;

  mPreviewJobsQuadrants = quadrants;
  emit previewJobsQuadrantsChanged();
}

void QgsQuickMapCanvasMap::startPreviewJobs()
{
  stopPreviewJobs();
  clearPreviews();

  if ( mImage.isNull() || mPreviewJobsQuadrants.isEmpty() )
  {
    return;
  }

  schedulePreviewJob( 0 );
}

void QgsQuickMapCanvasMap::startPreviewJob( int number )
{
  int quadrant = mPreviewJobsQuadrants.at( number );

  if ( quadrant == 4 )
    quadrant += 1;

  int j = quadrant / 3;
  int i = quadrant % 3;

  QgsMapSettings mapSettings = mImageMapSettings;
  mapSettings.setRotation( 0 );
  const QgsRectangle mapRect = mapSettings.visibleExtent();
  QgsPointXY jobCenter = mapRect.center();
  const double dx = ( i - 1 ) * mapRect.width();
  const double dy = ( 1 - j ) * mapRect.height();
  if ( !qgsDoubleNear( mImageMapSettings.rotation(), 0.0 ) )
  {
    const double radians = mImageMapSettings.rotation() * M_PI / 180;
    const double rdx = dx * cos( radians ) - dy * sin( radians );
    const double rdy = dy * cos( radians ) + dx * sin( radians );
    jobCenter.setX( jobCenter.x() + rdx );
    jobCenter.setY( jobCenter.y() + rdy );
  }
  else
  {
    jobCenter.setX( jobCenter.x() + dx );
    jobCenter.setY( jobCenter.y() + dy );
  }
  const QgsRectangle jobExtent = QgsRectangle::fromCenterAndSize( jobCenter, mapRect.width(), mapRect.height() );

  //copy settings, only update extent
  QgsMapSettings jobSettings = mImageMapSettings;
  jobSettings.setExtent( jobExtent );

#if defined( Q_OS_ANDROID ) || defined( Q_OS_IOS )
  //reduce quality of preview tiles to cut memory usage (by half)
  jobSettings.setOutputSize( mapSettings.outputSize() * ( 0.5 / mQuality ) );
  jobSettings.setOutputDpi( mapSettings.outputDpi() * ( 0.5 / mQuality ) );
#endif

  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-LABELS] — było zawsze false: etykiety
  // dochodziły dopiero po pełnym przerysowaniu. Na łączeniach pól etykieta może
  // chwilowo się powtórzyć albo urwać — do końca rysowania nowego widoku.
  if ( !mWfPreviewLabels )
    jobSettings.setFlag( Qgis::MapSettingsFlag::DrawLabeling, false );
  jobSettings.setFlag( Qgis::MapSettingsFlag::RenderPreviewJob, true );
  jobSettings.setFlag( Qgis::MapSettingsFlag::RecordProfile, false );

  // truncate preview layers to fast layers
  const QList<QgsMapLayer *> layers = jobSettings.layers();
  QList<QgsMapLayer *> previewLayers;
  QgsDataProvider::PreviewContext context;
  context.maxRenderingTimeMs = Qgis::MAXIMUM_LAYER_PREVIEW_TIME_MS;
  for ( QgsMapLayer *layer : layers )
  {
    if ( layer->customProperty( QStringLiteral( "rendering/noPreviewJobs" ), false ).toBool() )
    {
      QgsDebugMsgLevel( QStringLiteral( "Layer %1 not rendered because it is explicitly blocked from preview jobs" ).arg( layer->id() ), 3 );
      continue;
    }
    context.lastRenderingTimeMs = mLastLayerRenderTime.value( layer->id(), 0 );
    QgsDataProvider *provider = layer->dataProvider();
    if ( provider && !provider->renderInPreview( context ) )
    {
      QgsDebugMsgLevel( QStringLiteral( "Layer %1 not rendered because it does not match the renderInPreview criterion %2" ).arg( layer->id() ).arg( mLastLayerRenderTime.value( layer->id() ) ), 3 );
      continue;
    }

    previewLayers << layer;
  }
  if ( QgsProject::instance()->mainAnnotationLayer()->dataProvider()->renderInPreview( context ) )
  {
    previewLayers.insert( 0, QgsProject::instance()->mainAnnotationLayer() );
  }
  jobSettings.setLayers( filterLayersForRender( previewLayers ) );
  jobSettings.setOutputImageFormat( QImage::Format_RGBA8888_Premultiplied );

  QgsMapRendererQImageJob *job = new QgsMapRendererSequentialJob( jobSettings );
  job->setProperty( "number", number );
  job->setProperty( "quadrant", quadrant );
  mPreviewJobs.append( job );
  connect( job, &QgsMapRendererJob::finished, this, &QgsQuickMapCanvasMap::previewJobFinished );
  job->setProperty( "wfStartMs", QDateTime::currentMSecsSinceEpoch() ); // [WF-PREVIEW-LOG]
  job->start();
}

void QgsQuickMapCanvasMap::stopPreviewJobs()
{
  mPreviewTimer.stop();
  for ( auto previewJob = mPreviewJobs.constBegin(); previewJob != mPreviewJobs.constEnd(); ++previewJob )
  {
    if ( *previewJob )
    {
      disconnect( *previewJob, &QgsMapRendererJob::finished, this, &QgsQuickMapCanvasMap::previewJobFinished );
      connect( *previewJob, &QgsMapRendererQImageJob::finished, *previewJob, &QgsMapRendererQImageJob::deleteLater );
      ( *previewJob )->cancelWithoutBlocking();
    }
  }
  mPreviewJobs.clear();
}

void QgsQuickMapCanvasMap::schedulePreviewJob( int number )
{
  mPreviewTimer.setSingleShot( true );
  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-START] — było 250 ms (Qgis::PREVIEW_JOB_DELAY_MS) przed
  // pierwszym polem. Test 14:59: przesunięcia co ok. 1,5 s, pierwsze pole często nie zdążało.
  // Dotknięcie i tak przerywa pola, więc czekanie nic nie chroni.
  static const int wfStartDelayMs = QSettings().value( QStringLiteral( "WorkField/previewStartDelayMs" ), 30 ).toInt();
  mPreviewTimer.setInterval( number == 0 ? wfStartDelayMs : Qgis::PREVIEW_JOB_DELAY_MS );
  disconnect( mPreviewTimerConnection );
  mPreviewTimerConnection = connect( &mPreviewTimer, &QTimer::timeout, this, [this, number]() {
    startPreviewJob( number );
  } );
  mPreviewTimer.start();
}

void QgsQuickMapCanvasMap::previewJobFinished()
{
  QgsMapRendererQImageJob *job = qobject_cast<QgsMapRendererQImageJob *>( sender() );
  Q_ASSERT( job );

  const int quadrant = job->property( "quadrant" ).toInt();
  mPreviewImages.insert( quadrant, job->renderedImage() );
  // WorkFieldGIS 29.12.2026 [WF-PREVIEW-KEEP] [WF-PREVIEW-LOG]
  ++mWfPreviewCount;
  mWfReadyQuadrants.insert( quadrant ); // [WF-PREVIEW-KEEP2]
  qCInfo( wfPreviewLog ).noquote() << QStringLiteral( "[WF-PREVIEW-LOG] pole %1 gotowe: %2 ms (%3/%4)" )
                                        .arg( quadrant )
                                        .arg( QDateTime::currentMSecsSinceEpoch() - job->property( "wfStartMs" ).toLongLong() )
                                        .arg( mWfPreviewCount )
                                        .arg( mPreviewJobsQuadrants.size() );
  mPreviewJobs.removeAll( job );

  const int number = job->property( "number" ).toInt() + 1;
  if ( number < mPreviewJobsQuadrants.size() )
  {
    startPreviewJob( number );
  }
  delete job;

  update();
}
