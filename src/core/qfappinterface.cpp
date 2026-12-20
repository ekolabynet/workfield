/***************************************************************************
                            qfappinterface.cpp
                              -------------------
              begin                : 10.12.2014
              copyright            : (C) 2014 by Matthias Kuhn
              email                : matthias (at) opengis.ch
 ***************************************************************************/

/***************************************************************************
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 ***************************************************************************/

#include "qfappcontroller.h"
#include "qfappinterface.h"

#include "utils/narzedziaprojektu.h"
#include "qffileutils.h"
#include "qfield.h"
#include "qfplatformutilities.h"
#include "qftranslatormanager.h"
#include "qfxmlhttprequest.h"
#if WITH_SENTRY
#include "sentry_wrapper.h"
#endif

#include <QCoreApplication>
#include <QDirIterator>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImageReader>
#include <QLocale>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSettings>
#include <QTemporaryFile>
#include <QTranslator>
#include <qgsapplication.h>
#include <qgsmessagelog.h>
#include <qgsnetworkaccessmanager.h>
#include <qgsproject.h>
#include <qgsruntimeprofiler.h>
#include <qgsziputils.h>

QfAppInterface *QfAppInterface::sAppInterface = nullptr;

QfAppInterface::QfAppInterface( QQmlEngine *engine, QfAppController *controller )
  : mEngine( engine )
  , mController( controller )
{
  migrateLegacyDataLayout();
}

QObject *QfAppInterface::rootObject() const
{
  QQmlApplicationEngine *appEngine = qobject_cast<QQmlApplicationEngine *>( mEngine );
  if ( appEngine )
  {
    return appEngine->rootObjects().isEmpty() ? nullptr : appEngine->rootObjects().at( 0 );
  }

  // Engine only path (eg. QtQuickTest harness) the test window is not
  // necessarily parented under the engine, so locate it via the application's
  // top-level windows and match it back to mEngine through its content item
  if ( mEngine )
  {
    const QList<QWindow *> windows = QGuiApplication::topLevelWindows();
    for ( QWindow *window : windows )
    {
      QQuickWindow *quickWindow = qobject_cast<QQuickWindow *>( window );
      if ( quickWindow && quickWindow->contentItem() && qmlEngine( quickWindow->contentItem() ) == mEngine )
      {
        return quickWindow->contentItem();
      }
    }
  }

  return mEngine;
}

QObject *QfAppInterface::createHttpRequest() const
{
  QfXmlHttpRequest *request = new QfXmlHttpRequest();

  QObject *root = rootObject();
  if ( root && qmlEngine( root ) )
  {
    QQmlEngine::setObjectOwnership( request, QQmlEngine::CppOwnership );
  }

  return request;
}

QObject *QfAppInterface::findItemByObjectName( const QString &name ) const
{
  QObject *root = rootObject();
  return root ? root->findChild<QObject *>( name ) : nullptr;
}

void QfAppInterface::addItemToPluginsToolbar( QQuickItem *item ) const
{
  QObject *root = rootObject();
  if ( !root )
  {
    return;
  }

  QQuickItem *toolbar = root->findChild<QQuickItem *>( QStringLiteral( "pluginsToolbar" ) );
  if ( toolbar )
  {
    item->setParentItem( toolbar );
  }
}

void QfAppInterface::addItemToMapCanvas3D( QQuickItem *item ) const
{
  QObject *root = rootObject();
  if ( !root )
    return;

  QQuickItem *container = root->findChild<QQuickItem *>( QStringLiteral( "mapCanvas3DPluginContainer" ) );
  if ( container )
  {
    item->setParentItem( container );
  }
}

void QfAppInterface::addItemToCanvasActionsToolbar( QQuickItem *item ) const
{
  QObject *root = rootObject();
  if ( !root )
  {
    return;
  }

  QQuickItem *toolbar = root->findChild<QQuickItem *>( QStringLiteral( "canvasMenuActionsToolbar" ) );
  if ( toolbar )
  {
    item->setParentItem( toolbar );
  }
}

void QfAppInterface::addItemToDashboardActionsToolbar( QQuickItem *item ) const
{
  QObject *root = rootObject();
  if ( !root )
  {
    return;
  }

  QQuickItem *toolbar = root->findChild<QQuickItem *>( QStringLiteral( "dashboardActionsToolbar" ) );
  if ( toolbar )
  {
    item->setParentItem( toolbar );
  }
}

void QfAppInterface::addItemToMainMenuActionsToolbar( QQuickItem *item ) const
{
  addItemToDashboardActionsToolbar( item );
}

QObject *QfAppInterface::mainWindow() const
{
  return rootObject();
}

QObject *QfAppInterface::mapCanvas() const
{
  QObject *root = rootObject();
  if ( !root )
  {
    return nullptr;
  }

  return root->findChild<QObject *>( QStringLiteral( "mapCanvas" ) );
}

QObject *QfAppInterface::positioning() const
{
  QObject *root = rootObject();
  if ( !root )
  {
    return nullptr;
  }

  return root->findChild<QObject *>( QStringLiteral( "positionSource" ) );
}

bool QfAppInterface::hasProjectOnLaunch() const
{
  if ( QfPlatformUtilities::instance()->hasQgsProject() )
  {
    return true;
  }
  else
  {
    if ( QSettings().value( "/QField/loadProjectOnLaunch", true ).toBool() )
    {
      const QString lastProjectFilePath = QSettings().value( QStringLiteral( "QField/lastProjectFilePath" ), QString() ).toString();
      if ( !lastProjectFilePath.isEmpty() && QFileInfo::exists( lastProjectFilePath ) )
      {
        return true;
      }
    }
  }
  return false;
}

bool QfAppInterface::loadFile( const QString &path, const QString &name )
{
  qInfo() << QStringLiteral( "AppInterface loading file: %1" ).arg( path );
  if ( !mController )
  {
    return false;
  }
  if ( QFileInfo::exists( path ) )
  {
    return mController->loadProjectFile( path, name );
  }

  const QUrl url( path );
  return mController->loadProjectFile( url.isLocalFile() ? url.toLocalFile() : url.path(), name );
}

void QfAppInterface::reloadProject()
{
  if ( mController )
  {
    mController->reloadProjectFile();
  }
}

void QfAppInterface::readProject()
{
  if ( mController )
  {
    mController->readProjectFile();
  }
}

QString QfAppInterface::readProjectEntry( const QString &scope, const QString &key, const QString &def ) const
{
  return mController ? mController->readProjectEntry( scope, key, def ) : def;
}

int QfAppInterface::readProjectNumEntry( const QString &scope, const QString &key, int def ) const
{
  return mController ? mController->readProjectNumEntry( scope, key, def ) : def;
}

double QfAppInterface::readProjectDoubleEntry( const QString &scope, const QString &key, double def ) const
{
  return mController ? mController->readProjectDoubleEntry( scope, key, def ) : def;
}

bool QfAppInterface::readProjectBoolEntry( const QString &scope, const QString &key, bool def ) const
{
  return mController ? mController->readProjectBoolEntry( scope, key, def ) : def;
}

bool QfAppInterface::print( const QString &layoutName )
{
  return mController ? mController->print( layoutName ) : false;
}

bool QfAppInterface::printAtlasFeatures( const QString &layoutName, const QList<long long> &featureIds )
{
  return mController ? mController->printAtlasFeatures( layoutName, featureIds ) : false;
}

void QfAppInterface::setScreenDimmerTimeout( int timeoutSeconds )
{
  if ( mController )
  {
    mController->setScreenDimmerTimeout( timeoutSeconds );
  }
}

void QfAppInterface::setupNetworkProxy() const
{
  QgsNetworkAccessManager::instance()->setupDefaultProxyAndCache();
}

QVariantMap QfAppInterface::availableLanguages() const
{
  QVariantMap languages;
  QDirIterator it( QStringLiteral( ":/i18n/" ), { QStringLiteral( "*.qm" ) }, QDir::Files );
  while ( it.hasNext() )
  {
    it.next();
    if ( it.fileName().startsWith( "qfield_" ) )
    {
      const qsizetype delimiter = it.fileName().indexOf( '.' );
      const QString languageCode = it.fileName().mid( 7, delimiter - 7 );
      const bool hasCoutryCode = languageCode.indexOf( '_' ) > -1;

      const QLocale locale( languageCode );
      QString displayName;
      if ( languageCode == QStringLiteral( "en" ) )
      {
        displayName = QStringLiteral( "english" );
      }
      else if ( locale.nativeLanguageName().isEmpty() )
      {
        displayName = QStringLiteral( "code (%1)" ).arg( languageCode );
      }
      else
      {
        displayName = locale.nativeLanguageName().toLower() + ( hasCoutryCode ? QStringLiteral( " / %1" ).arg( locale.nativeTerritoryName() ) : QString() );
      }

      languages.insert( languageCode, displayName );
    }
  }
  return languages;
}

void QfAppInterface::changeLanguage( const QString &languageCode )
{
  if ( !languageCode.isEmpty() && !availableLanguages().contains( languageCode ) )
  {
    qWarning() << "Language code" << languageCode << "is not available, ignoring language change request";
    return;
  }

  QTranslator *qfieldTranslator = QfTranslatorManager::instance()->qfieldTranslator();
  QTranslator *qtTranslator = QfTranslatorManager::instance()->qtTranslator();

  QCoreApplication::removeTranslator( qtTranslator );
  QCoreApplication::removeTranslator( qfieldTranslator );

  if ( !qfieldTranslator->load( QStringLiteral( "qfield_%1" ).arg( languageCode ), QStringLiteral( ":/i18n/" ), "_" ) )
  {
    qWarning() << "Failed to load QField translation for" << languageCode;
  }
  if ( !qtTranslator->load( QStringLiteral( "qt_%1" ).arg( languageCode ), QStringLiteral( ":/i18n/" ), "_" ) )
  {
    qWarning() << "Failed to load Qt translation for" << languageCode;
  }

  QCoreApplication::installTranslator( qtTranslator );
  QCoreApplication::installTranslator( qfieldTranslator );

  QSettings settings;
  settings.setValue( QStringLiteral( "/customLanguage" ), languageCode );

  if ( !languageCode.isEmpty() )
  {
    QLocale customLocale( languageCode );
    QLocale::setDefault( customLocale );
    QgsApplication::setTranslation( languageCode );
    QgsApplication::setLocale( QLocale() );
  }
  else
  {
    QLocale systemLocale = QLocale::system();
    QLocale::setDefault( systemLocale );
    QgsApplication::setTranslation( systemLocale.name() );
    QgsApplication::setLocale( systemLocale );
  }

  if ( mEngine )
  {
    mEngine->retranslate();
  }
}

bool QfAppInterface::isFileExtensionSupported( const QString &filename ) const
{
  const QFileInfo fi( filename );
  const QString suffix = fi.suffix().toLower();
  return SUPPORTED_PROJECT_EXTENSIONS.contains( suffix ) || SUPPORTED_VECTOR_EXTENSIONS.contains( suffix ) || SUPPORTED_RASTER_EXTENSIONS.contains( suffix );
}

void QfAppInterface::logMessage( const QString &message )
{
  QgsMessageLog::logMessage( message, QStringLiteral( "QField" ) );
}

void QfAppInterface::logRuntimeProfiler()
{
  QgsMessageLog::logMessage( QgsApplication::profiler()->asText(), QStringLiteral( "QField" ) );
}

void QfAppInterface::sendLog( const QString &message, const QString &cloudUser )
{
#if WITH_SENTRY
  sentry_wrapper::capture_event( message.toUtf8().constData(), cloudUser.toUtf8().constData() );
#endif
}

void QfAppInterface::initiateSentry() const
{
#if WITH_SENTRY
  sentry_wrapper::init();
#endif
}

void QfAppInterface::closeSentry() const
{
#if WITH_SENTRY
  sentry_wrapper::close();
#endif
}

void QfAppInterface::clearProject() const
{
  if ( mController )
  {
    mController->clearProject();
  }
}

void QfAppInterface::importUrl( const QString &url, const QString &title, bool loadOnImport )
{
  QString sanitizedUrl = url.trimmed();
  if ( sanitizedUrl.isEmpty() )
  {
    return;
  }

  if ( !sanitizedUrl.contains( QRegularExpression( "^([a-z][a-z0-9+\\-.]*):" ) ) )
  {
    // Prepend HTTPS when the URL scheme is missing instead of assured failure
    sanitizedUrl = QStringLiteral( "https://%1" ).arg( sanitizedUrl );
  }

  const QString applicationDirectory = QfPlatformUtilities::instance()->applicationDirectory();
  if ( applicationDirectory.isEmpty() )
  {
    return;
  }

  QgsNetworkAccessManager *manager = QgsNetworkAccessManager::instance();
  QNetworkRequest request( ( QUrl( sanitizedUrl ) ) );
  request.setAttribute( QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy );

  emit importTriggered( !title.isEmpty() ? title : request.url().fileName() );

  QNetworkReply *reply = manager->get( request );

  QTemporaryFile *temporaryFile = new QTemporaryFile( reply );
  temporaryFile->setFileTemplate( QStringLiteral( "%1/XXXXXXXXXXXX" ).arg( applicationDirectory ) );
  if ( !temporaryFile->open() )
  {
    reply->abort();
    return;
  }

  connect( reply, &QNetworkReply::downloadProgress, this, [this, reply, temporaryFile]( qint64 bytesReceived, qint64 bytesTotal ) {
    temporaryFile->write( reply->readAll() );
    if ( bytesTotal != 0 )
    {
      emit importProgress( static_cast<double>( bytesReceived ) / bytesTotal );
    }
  } );

  connect( reply, &QNetworkReply::finished, this, [this, url, reply, temporaryFile, applicationDirectory, loadOnImport]() {
    if ( reply->error() == QNetworkReply::NoError )
    {
      QString fileName = reply->url().fileName();
      QString contentDisposition = reply->header( QNetworkRequest::ContentDispositionHeader ).toString();
      if ( !contentDisposition.isEmpty() )
      {
        QRegularExpression rx( QStringLiteral( "filename=\"?([^\";]*)\"?" ) );
        QRegularExpressionMatch match = rx.match( contentDisposition );
        if ( match.hasMatch() )
        {
          fileName = match.captured( 1 );
        }
      }

      QFileInfo fileInfo = QFileInfo( fileName );
      const QString fileSuffix = fileInfo.suffix().toLower();
      const bool isProjectFile = fileSuffix == QLatin1String( "qgs" ) || fileSuffix == QLatin1String( "qgz" );

      QString filePath = QStringLiteral( "%1/%2/%3" ).arg( applicationDirectory, isProjectFile ? QLatin1String( "Imported Projects" ) : QLatin1String( "Imported Datasets" ), fileName );
      {
        int i = 0;
        while ( QFileInfo::exists( filePath ) )
        {
          filePath = QStringLiteral( "%1/%2/%3_%4.%5" ).arg( applicationDirectory, isProjectFile ? QLatin1String( "Imported Projects" ) : QLatin1String( "Imported Datasets" ), fileInfo.completeBaseName(), QString::number( ++i ), fileSuffix );
        }
      }
      QDir( QFileInfo( filePath ).absolutePath() ).mkpath( "." );

      temporaryFile->write( reply->readAll() );
      temporaryFile->setAutoRemove( false );
      temporaryFile->close();
      if ( temporaryFile->rename( filePath ) )
      {
        if ( fileSuffix == QLatin1String( "zip" ) )
        {
          // Check if this is a compressed project and handle accordingly
          QStringList zipFiles = QgsZipUtils::files( filePath );
          const bool isCompressedProject = std::find_if( zipFiles.begin(),
                                                         zipFiles.end(),
                                                         []( const QString &zipFile ) {
                                                           return zipFile.toLower().endsWith( QLatin1String( ".qgs" ) ) || zipFile.toLower().endsWith( QLatin1String( ".qgz" ) );
                                                         } )
                                           != zipFiles.end();
          if ( isCompressedProject )
          {
            QString zipDirectory = QStringLiteral( "%1/Imported Projects/%2" ).arg( applicationDirectory, fileInfo.baseName() );
            {
              int i = 0;
              while ( QFileInfo::exists( zipDirectory ) )
              {
                zipDirectory = QStringLiteral( "%1/Imported Projects/%2_%3" ).arg( applicationDirectory, fileInfo.baseName(), QString::number( ++i ) );
              }
            }
            QDir( zipDirectory ).mkpath( "." );

            if ( QfFileUtils::unzip( filePath, zipDirectory, zipFiles, false ) )
            {
              // we need to close the project to safely flush the gpkg files and avoid file lock on Windows
              QDirIterator it( zipDirectory, { QStringLiteral( "*.qgs" ), QStringLiteral( "*.qgz" ) }, QDir::Filter::Files, QDirIterator::Subdirectories );
              QStringList projectFilePaths;
              while ( it.hasNext() )
              {
                projectFilePaths << it.nextFileInfo().absoluteFilePath();
              }

              // Project archive successfully imported
              QFile::remove( filePath );
              emit importEnded( loadOnImport && projectFilePaths.size() == 1 ? projectFilePaths.at( 0 ) : zipDirectory, url );
              return;
            }
            else
            {
              // Broken project archive, bail out
              QFile::remove( filePath );
              QDir dir( zipDirectory );
              dir.removeRecursively();
              emit importEnded();
              return;
            }
          }
        }

        // Dataset successfully imported
        QFileInfo fi( filePath );
        emit importEnded( loadOnImport ? fi.absoluteFilePath() : fi.isFile() ? fi.absolutePath()
                                                                             : fi.absoluteFilePath(),
                          url );
        return;
      }
    }

    emit importEnded();
  } );
}

bool QfAppInterface::saveProject()
{
  return QgsProject::instance()->write();
}

bool QfAppInterface::saveProjectAs( const QString &path )
{
  return QgsProject::instance()->write( path );
}

bool QfAppInterface::createBlankProject( const QString &path )
{
  QgsProject::instance()->clear();
  // WorkFieldGIS 24.11.2026 — [WF-CRS-BLANK] clear() zostawia projekt BEZ układu współrzędnych
  // (QgsProject::clear: mCrs = pusty). Tak powstał projekt SOŁTYKA CZWARTEK: pozycje GNSS nie
  // były przeliczane i do warstwy EPSG:2178 trafiły stopnie WGS84
  // (claude/DIAGNOZA_SOLTYKA_CZWARTEK_pusty_CRS_2026-11-24.md). Pusty projekt dostaje układ
  // domyślny (Ustawienia, inaczej EPSG:2178). Okno „Nowy projekt” z szuflady i tak ustawia
  // potem układ wybrany przez człowieka.
  const QgsCoordinateReferenceSystem crs( domyslnyUklad() );
  QgsProject::instance()->setCrs( crs );
  qInfo() << "WorkField [WF-CRS-BLANK]: nowy pusty projekt" << path << "układ" << crs.authid();
  return QgsProject::instance()->write( path );
}

bool QfAppInterface::removeProjectFolder( const QString &path )
{
  if ( path.contains( QStringLiteral( "/templates/" ) ) )
    return false;

  QDir dir( path );
  if ( !dir.exists() )
    return false;

  return dir.removeRecursively();
}

QString QfAppInterface::projectTitle() const
{
  return QgsProject::instance()->title();
}

void QfAppInterface::setProjectTitle( const QString &title )
{
  QgsProject::instance()->setTitle( title );
}

QString QfAppInterface::projectCrsAuthid() const
{
  return QgsProject::instance()->crs().authid();
}

QString QfAppInterface::projectCrsDescription() const
{
  return QgsProject::instance()->crs().description();
}

bool QfAppInterface::setProjectCrs( const QString &authid )
{
  const QgsCoordinateReferenceSystem crs( authid );
  if ( !crs.isValid() )
    return false;

  QgsProject::instance()->setCrs( crs );
  return true;
}

#include <algorithm>
#include <cmath>
#include <limits>
#include <qgsexpressioncontextutils.h>
#include <qgsvectorlayer.h>
#include <qgsmaplayer.h>
#include <qgslayertree.h>
#include <qgslayertreegroup.h>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <qgsrasterlayer.h>
#include <qgscolorrampshader.h>
#include <qgsrastershader.h>
#include <qgssinglebandpseudocolorrenderer.h>
#include <qgsrasterbandstats.h>
#include "qgsquickmapsettings.h"

void QfAppInterface::uploadFileAuth( const QString &url, const QString &filePath, const QString &user, const QString &password )
{
  static QNetworkAccessManager sManagerUpload;
  sManagerUpload.setRedirectPolicy( QNetworkRequest::NoLessSafeRedirectPolicy );

  QFile *file = new QFile( filePath );
  if ( !file->open( QIODevice::ReadOnly ) )
  {
    delete file;
    emit uploadFailed( QStringLiteral( "Cannot read file" ), filePath );
    return;
  }

  QNetworkRequest request( ( QUrl( url ) ) );
  if ( !user.isEmpty() )
  {
    const QByteArray dane = QStringLiteral( "%1:%2" ).arg( user, password ).toUtf8().toBase64();
    request.setRawHeader( "Authorization", QByteArrayLiteral( "Basic " ) + dane );
  }
  request.setHeader( QNetworkRequest::ContentTypeHeader, QStringLiteral( "application/octet-stream" ) );

  QNetworkReply *reply = sManagerUpload.put( request, file );
  file->setParent( reply );
  connect( reply, &QNetworkReply::finished, this, [this, reply, filePath]() {
    if ( reply->error() != QNetworkReply::NoError )
    {
      emit uploadFailed( reply->errorString(), filePath );
    }
    else
    {
      emit uploadFinished( filePath );
    }
    reply->deleteLater();
  } );
}

static void wfZbierz( const QString &baza, const QString &podkatalog, QStringList &katalogi, QStringList &pliki )
{
  const QDir dir( baza + ( podkatalog.isEmpty() ? QString() : QLatin1Char( '/' ) + podkatalog ) );
  const QFileInfoList wpisy = dir.entryInfoList( QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot | QDir::Hidden );
  for ( const QFileInfo &wpis : wpisy )
  {
    const QString wzgledna = podkatalog.isEmpty() ? wpis.fileName() : podkatalog + QLatin1Char( '/' ) + wpis.fileName();
    if ( wpis.isDir() )
    {
      katalogi << wzgledna;
      wfZbierz( baza, wzgledna, katalogi, pliki );
    }
    else
    {
      pliki << wzgledna;
    }
  }
}

QStringList QfAppInterface::listDirsRecursively( const QString &dir )
{
  QStringList katalogi, pliki;
  wfZbierz( dir, QString(), katalogi, pliki );
  return katalogi;
}

QStringList QfAppInterface::listFilesRecursively( const QString &dir )
{
  QStringList katalogi, pliki;
  wfZbierz( dir, QString(), katalogi, pliki );
  return pliki;
}

void QfAppInterface::webdavMkcolAuth( const QString &url, const QString &user, const QString &password )
{
  static QNetworkAccessManager sManagerMkcol;
  sManagerMkcol.setRedirectPolicy( QNetworkRequest::NoLessSafeRedirectPolicy );
  QNetworkRequest request( ( QUrl( url ) ) );
  if ( !user.isEmpty() )
  {
    const QByteArray dane = QStringLiteral( "%1:%2" ).arg( user, password ).toUtf8().toBase64();
    request.setRawHeader( "Authorization", QByteArrayLiteral( "Basic " ) + dane );
  }
  QNetworkReply *reply = sManagerMkcol.sendCustomRequest( request, QByteArrayLiteral( "MKCOL" ) );
  connect( reply, &QNetworkReply::finished, this, [this, reply, url]() {
    const int status = reply->attribute( QNetworkRequest::HttpStatusCodeAttribute ).toInt();
    if ( reply->error() == QNetworkReply::NoError || status == 405 )
    {
      emit mkcolFinished( url );
    }
    else
    {
      emit mkcolFailed( reply->errorString(), url );
    }
    reply->deleteLater();
  } );
}

bool QfAppInterface::movePath( const QString &sourcePath, const QString &destinationPath )
{
  if ( QFileInfo::exists( destinationPath ) )
  {
    return false;
  }
  QDir().mkpath( QFileInfo( destinationPath ).absolutePath() );
  return QDir().rename( sourcePath, destinationPath );
}

void QfAppInterface::downloadFileAuth( const QString &url, const QString &destinationPath, const QString &user, const QString &password )
{
  static QNetworkAccessManager sManagerAuth;
  sManagerAuth.setRedirectPolicy( QNetworkRequest::NoLessSafeRedirectPolicy );
  QNetworkRequest request( ( QUrl( url ) ) );
  if ( !user.isEmpty() )
  {
    const QByteArray dane = QStringLiteral( "%1:%2" ).arg( user, password ).toUtf8().toBase64();
    request.setRawHeader( "Authorization", QByteArrayLiteral( "Basic " ) + dane );
  }
  QNetworkReply *reply = sManagerAuth.get( request );
  connect( reply, &QNetworkReply::finished, this, [this, reply, destinationPath]() {
    if ( reply->error() != QNetworkReply::NoError )
    {
      emit downloadFailed( reply->errorString(), destinationPath );
    }
    else
    {
      QDir().mkpath( QFileInfo( destinationPath ).absolutePath() );
      QFile file( destinationPath );
      if ( file.open( QIODevice::WriteOnly ) )
      {
        file.write( reply->readAll() );
        file.close();
        emit downloadFinished( destinationPath );
      }
      else
      {
        emit downloadFailed( QStringLiteral( "Cannot write file" ), destinationPath );
      }
    }
    reply->deleteLater();
  } );
}

void QfAppInterface::downloadFile( const QString &url, const QString &destinationPath )
{
  static QNetworkAccessManager sManager;
  sManager.setRedirectPolicy( QNetworkRequest::NoLessSafeRedirectPolicy );
  QNetworkReply *reply = sManager.get( QNetworkRequest( QUrl( url ) ) );
  connect( reply, &QNetworkReply::finished, this, [this, reply, destinationPath]() {
    if ( reply->error() != QNetworkReply::NoError )
    {
      emit downloadFailed( reply->errorString(), destinationPath );
    }
    else
    {
      QDir().mkpath( QFileInfo( destinationPath ).absolutePath() );
      QFile file( destinationPath );
      if ( file.open( QIODevice::WriteOnly ) )
      {
        file.write( reply->readAll() );
        file.close();
        emit downloadFinished( destinationPath );
      }
      else
      {
        emit downloadFailed( QStringLiteral( "Cannot write file" ), destinationPath );
      }
    }
    reply->deleteLater();
  } );
}

bool QfAppInterface::addRasterLayerToProject( const QString &path, const QString &name, const QString &crsAuthid, const QString &style, const QString &groupName )
{
  QgsRasterLayer *layer = new QgsRasterLayer( path, name );
  if ( !layer->isValid() )
  {
    delete layer;
    return false;
  }
  if ( !crsAuthid.isEmpty() )
    layer->setCrs( QgsCoordinateReferenceSystem( crsAuthid ) );

  QgsColorRampShader colorRampShader;
  QList<QgsColorRampShader::ColorRampItem> items;
  if ( style == QStringLiteral( "chm" ) )
  {
    colorRampShader = QgsColorRampShader( 0.0, 40.0 );
    colorRampShader.setColorRampType( Qgis::ShaderInterpolationMethod::Discrete );
    const QList<QPair<double, QString>> classes = {
      { 1.0, QStringLiteral( "#1030123B" ) }, { 5.0, QStringLiteral( "#903E63CD" ) },
      { 10.0, QStringLiteral( "#3E9BFE" ) }, { 15.0, QStringLiteral( "#46F884" ) },
      { 20.0, QStringLiteral( "#E1DD37" ) }, { 25.0, QStringLiteral( "#FA7D20" ) },
      { 30.0, QStringLiteral( "#D23105" ) }, { 10000.0, QStringLiteral( "#7A0403" ) } };
    for ( const auto &cls : classes )
      items << QgsColorRampShader::ColorRampItem( cls.first, QColor( cls.second ), cls.first > 100 ? QStringLiteral( "> 30 m" ) : QStringLiteral( "<= %1 m" ).arg( cls.first ) );
  }
  else
  {
    const QgsRasterBandStats stats = layer->dataProvider()->bandStatistics( 1 );
    colorRampShader = QgsColorRampShader( stats.minimumValue, stats.maximumValue );
    colorRampShader.setColorRampType( Qgis::ShaderInterpolationMethod::Linear );
    const QList<QPair<double, QString>> turbo = {
      { 0.00, QStringLiteral( "#30123B" ) }, { 0.17, QStringLiteral( "#3E9BFE" ) },
      { 0.33, QStringLiteral( "#46F884" ) }, { 0.50, QStringLiteral( "#E1DD37" ) },
      { 0.67, QStringLiteral( "#FA7D20" ) }, { 0.83, QStringLiteral( "#D23105" ) },
      { 1.00, QStringLiteral( "#7A0403" ) } };
    for ( const auto &stop : turbo )
    {
      const double value = stats.minimumValue + stop.first * ( stats.maximumValue - stats.minimumValue );
      items << QgsColorRampShader::ColorRampItem( value, QColor( stop.second ), QString::number( value, 'f', 1 ) );
    }
  }
  colorRampShader.setColorRampItemList( items );
  QgsRasterShader *shader = new QgsRasterShader();
  shader->setRasterShaderFunction( new QgsColorRampShader( colorRampShader ) );
  layer->setRenderer( new QgsSingleBandPseudoColorRenderer( layer->dataProvider(), 1, shader ) );
  layer->setOpacity( 0.7 );
  // WorkField 21.09.2026: raster (NMT, NMPT, CHM) to podklad - ma isc POD
  // warstwy z danymi, a nie zaslaniac ich po pobraniu.
  NarzedziaProjektu narzedzia;
  if ( groupName.isEmpty() )
  {
    QgsProject::instance()->addMapLayer( layer );
    narzedzia.naDol( QgsProject::instance(), layer );
  }
  else
  {
    QgsLayerTreeGroup *group = QgsProject::instance()->layerTreeRoot()->findGroup( groupName );
    if ( !group )
      group = QgsProject::instance()->layerTreeRoot()->insertGroup( 0, groupName );
    QgsProject::instance()->addMapLayer( layer, false );
    group->addLayer( layer );
    // Cala grupa (NMT / NMPT / CHM) tez na dol - grupy wstawiaja sie na gorze.
    narzedzia.grupaNaDol( QgsProject::instance(), groupName );
  }
  return true;
}

QVariantList QfAppInterface::visibleExtentPointsIn2180( QgsQuickMapSettings *mapSettings, int grid )
{
  QVariantList points;
  if ( !mapSettings || grid < 1 )
    return points;

  const QgsCoordinateReferenceSystem crs2180( QStringLiteral( "EPSG:2180" ) );
  const QgsCoordinateTransform transform( mapSettings->destinationCrs(), crs2180, QgsProject::instance() );
  const QgsRectangle extent = mapSettings->visibleExtent();
  for ( int i = 0; i <= grid; i++ )
  {
    for ( int j = 0; j <= grid; j++ )
    {
      const double x = extent.xMinimum() + ( extent.width() * i ) / grid;
      const double y = extent.yMinimum() + ( extent.height() * j ) / grid;
      try
      {
        const QgsPointXY pt = transform.transform( QgsPointXY( x, y ) );
        QVariantMap map;
        map.insert( QStringLiteral( "x" ), pt.x() );
        map.insert( QStringLiteral( "y" ), pt.y() );
        points << map;
      }
      catch ( const QgsCsException & )
      {
      }
    }
  }
  return points;
}

bool QfAppInterface::writeTextFile( const QString &path, const QString &content )
{
  QDir().mkpath( QFileInfo( path ).absolutePath() );
  QFile file( path );
  if ( !file.open( QIODevice::WriteOnly | QIODevice::Text ) )
    return false;
  file.write( content.toUtf8() );
  file.close();
  return true;
}

QString QfAppInterface::preferredDataDir() const
{
  QSettings settings;
  const QString path = settings.value( QStringLiteral( "workfield/preferredDataDir" ) ).toString();
  if ( path.isEmpty() || !QDir( path ).exists() )
    return QString();
  return path;
}

void QfAppInterface::setPreferredDataDir( const QString &path )
{
  const QString markerPath = QfPlatformUtilities::instance()->appDataDirs().value( 0 ) + QStringLiteral( "/.preferred_data_dir" );
  if ( path.isEmpty() )
  {
    QFile::remove( markerPath );
  }
  else
  {
    QFile marker( markerPath );
    if ( marker.open( QIODevice::WriteOnly | QIODevice::Text ) )
    {
      marker.write( path.toUtf8() );
      marker.close();
    }
  }
  QSettings settings;
  if ( path.isEmpty() )
    settings.remove( QStringLiteral( "workfield/preferredDataDir" ) );
  else
    settings.setValue( QStringLiteral( "workfield/preferredDataDir" ), path );
}

#include <QStorageInfo>
#include "platforms/qfplatformutilities.h"

double QfAppInterface::storageFreeGb( const QString &path ) const
{
  const QStorageInfo info( path );
  return info.isValid() ? info.bytesAvailable() / 1073741824.0 : 0.0;
}

QString QfAppInterface::dataRoot() const
{
  // Audyt storage 2026-08-04 (docs/AUDYT_STORAGE.md, wada W1): baza projektow
  // musi byc ta sama, z ktorej czyta lista (LocalFilesModel przez
  // applicationDirectory()) i do ktorej pisze import po stronie Javy.
  // Poprzednio uzywalismy appDataDirs[0] — katalogu zasobow .../QField/ —
  // przez co wnoszenie z wymiany i szablony ladowaly poziom za gleboko.
  QString root = QfPlatformUtilities::instance()->applicationDirectory();
  if ( !root.isEmpty() && !root.endsWith( QLatin1Char( '/' ) ) )
    root += QLatin1Char( '/' );
  return root;
}

// ── WorkFieldGIS 22.10.2026 — miejsca na projekty: pamięć telefonu i karta SD ──
// Zastępuje stare „przenieś cały katalog danych” (wyłączone 22.10). Tu NIC nie
// jest przenoszone: decydujemy tylko, gdzie powstaje NOWY projekt.
namespace
{
  //! Wybór na tę sesję, gdy użytkownik nie chciał go zapamiętać.
  QString wfMiejsceSesji;

  //! Karta to /storage/XXXX-XXXX/…; telefon to /storage/emulated/… i każdy dysk komputera.
  QString wfRodzajNosnika( const QString &sciezka )
  {
    const QString s = QDir::cleanPath( sciezka );
    if ( s.startsWith( QStringLiteral( "/storage/" ) ) && !s.startsWith( QStringLiteral( "/storage/emulated/" ) ) && !s.startsWith( QStringLiteral( "/storage/self/" ) ) )
      return QStringLiteral( "karta" );
    return QStringLiteral( "telefon" );
  }
} // namespace

QVariantList QfAppInterface::miejscaProjektow() const
{
  QStringList korzenie;
  korzenie << dataRoot();
  korzenie << QfPlatformUtilities::instance()->additionalApplicationDirectories();

  QVariantList telefon;
  QVariantList karta;
  QStringList widziane;
  for ( const QString &k0 : std::as_const( korzenie ) )
  {
    if ( k0.trimmed().isEmpty() )
      continue;
    const QString k = QDir::cleanPath( k0 );
    if ( widziane.contains( k ) || !QDir( k ).exists() )
      continue;
    widziane << k;

    // „Katalogi aplikacji tu i tu” (decyzja Piotra 22.10): zakładamy w każdym miejscu.
    const QString katalog = k + QStringLiteral( "/Imported Projects" );
    QDir().mkpath( katalog );
    const QFileInfo fi( katalog );
    if ( !fi.isDir() || !fi.isWritable() )
      continue;

    const QString rodzaj = wfRodzajNosnika( k );
    QVariantMap m;
    m.insert( QStringLiteral( "rodzaj" ), rodzaj );
    m.insert( QStringLiteral( "nazwa" ), rodzaj == QLatin1String( "karta" ) ? QStringLiteral( "Karta SD" ) : QStringLiteral( "Pamięć telefonu" ) );
    m.insert( QStringLiteral( "korzen" ), k );
    m.insert( QStringLiteral( "katalog" ), katalog );
    m.insert( QStringLiteral( "wolneGb" ), storageFreeGb( katalog ) );
    m.insert( QStringLiteral( "projektow" ), QDir( katalog ).entryList( QDir::Dirs | QDir::NoDotAndDotDot ).size() );
    if ( rodzaj == QLatin1String( "karta" ) )
      karta << m;
    else
      telefon << m;
  }
  return telefon + karta;
}

QString QfAppInterface::miejsceDomyslne() const
{
  return QSettings().value( QStringLiteral( "workfield/miejsceNowychProjektow" ) ).toString();
}

void QfAppInterface::ustawMiejsceDomyslne( const QString &rodzaj )
{
  QSettings().setValue( QStringLiteral( "workfield/miejsceNowychProjektow" ), rodzaj );
  wfMiejsceSesji.clear();
  qInfo() << "WFG miejsce: nowe projekty domyslnie" << rodzaj;
}

void QfAppInterface::ustawMiejsceSesji( const QString &rodzaj )
{
  wfMiejsceSesji = rodzaj;
  qInfo() << "WFG miejsce: nowe projekty w tej sesji" << rodzaj;
}

bool QfAppInterface::trzebaZapytacOMiejsce() const
{
  if ( !miejsceDomyslne().isEmpty() || !wfMiejsceSesji.isEmpty() )
    return false;
  const QVariantList m = miejscaProjektow();
  for ( const QVariant &v : m )
  {
    if ( v.toMap().value( QStringLiteral( "rodzaj" ) ).toString() == QLatin1String( "karta" ) )
      return true;
  }
  return false;
}

QString QfAppInterface::katalogNowychProjektow() const
{
  QString rodzaj = !wfMiejsceSesji.isEmpty() ? wfMiejsceSesji : miejsceDomyslne();
  if ( rodzaj.isEmpty() )
    rodzaj = QStringLiteral( "telefon" );
  const QVariantList m = miejscaProjektow();
  for ( const QVariant &v : m )
  {
    const QVariantMap mm = v.toMap();
    if ( mm.value( QStringLiteral( "rodzaj" ) ).toString() == rodzaj )
      return mm.value( QStringLiteral( "katalog" ) ).toString();
  }
  if ( !m.isEmpty() )
  {
    // Wybranego miejsca nie ma (np. karta wyjęta) — pierwsze dostępne, czyli telefon.
    qInfo() << "WFG miejsce: brak miejsca" << rodzaj << "- uzywam" << m.first().toMap().value( QStringLiteral( "nazwa" ) ).toString();
    return m.first().toMap().value( QStringLiteral( "katalog" ) ).toString();
  }
  return dataRoot() + QStringLiteral( "Imported Projects" );
}

bool QfAppInterface::naKarcie( const QString &sciezka ) const
{
  return !sciezka.isEmpty() && wfRodzajNosnika( sciezka ) == QLatin1String( "karta" );
}

// WorkFieldGIS 22.10.2026 — „mój domyślny układ” nowych projektów.
QString QfAppInterface::domyslnyUklad() const
{
  const QString u = QSettings().value( QStringLiteral( "workfield/domyslnyUklad" ) ).toString();
  if ( !u.isEmpty() && QgsCoordinateReferenceSystem( u ).isValid() )
    return u;
  return QStringLiteral( "EPSG:2178" );
}

bool QfAppInterface::ustawDomyslnyUklad( const QString &authid )
{
  const QgsCoordinateReferenceSystem crs( authid );
  if ( !crs.isValid() )
    return false;
  QSettings().setValue( QStringLiteral( "workfield/domyslnyUklad" ), crs.authid() );
  qInfo() << "WFG uklad: domyslny" << crs.authid();
  return true;
}

QString QfAppInterface::opisUkladu( const QString &authid ) const
{
  const QgsCoordinateReferenceSystem crs( authid );
  return crs.isValid() ? crs.description() : QString();
}

void QfAppInterface::migrateLegacyDataLayout()
{
  // Jednorazowe sprzatanie po wadzie W1: to, co starsze wersje zapisaly
  // w bazie zasobow (.../QField/), przenosimy do bazy kanonicznej.
  const QString legacyBase = QfPlatformUtilities::instance()->appDataDirs().value( 0 );
  const QString canonicalBase = dataRoot();
  if ( legacyBase.isEmpty() || canonicalBase.isEmpty() )
    return;
  if ( QDir::cleanPath( legacyBase ) == QDir::cleanPath( canonicalBase ) )
    return;

  const QStringList names = { QStringLiteral( "Imported Projects" ), QStringLiteral( "Szablony" ) };
  for ( const QString &name : names )
  {
    QDir legacyDir( QDir::cleanPath( legacyBase + QLatin1Char( '/' ) + name ) );
    if ( !legacyDir.exists() )
      continue;

    const QString target = QDir::cleanPath( canonicalBase + name );
    if ( !QDir( target ).exists() )
    {
      QDir().mkpath( canonicalBase );
      if ( QDir().rename( legacyDir.absolutePath(), target ) )
        continue;
    }

    // cel istnieje albo rename niemozliwy — scalamy wpis po wpisie;
    // kolizje nazw zostawiamy w starym miejscu (bez nadpisywania)
    QDir().mkpath( target );
    const QStringList entries = legacyDir.entryList( QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot );
    bool allMoved = true;
    for ( const QString &entry : entries )
    {
      if ( !QDir().rename( legacyDir.filePath( entry ), target + QLatin1Char( '/' ) + entry ) )
        allMoved = false;
    }
    if ( allMoved )
      legacyDir.removeRecursively();
  }
}

static bool wfCopyRecursively( const QString &source, const QString &destination )
{
  QDir sourceDir( source );
  if ( !sourceDir.exists() )
    return false;
  QDir().mkpath( destination );
  const QFileInfoList entries = sourceDir.entryInfoList( QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot );
  for ( const QFileInfo &entry : entries )
  {
    const QString target = destination + QLatin1Char( '/' ) + entry.fileName();
    if ( entry.isDir() )
    {
      if ( !wfCopyRecursively( entry.absoluteFilePath(), target ) )
        return false;
    }
    else
    {
      QFile::remove( target );
      if ( !QFile::copy( entry.absoluteFilePath(), target ) )
        return false;
    }
  }
  return true;
}

bool QfAppInterface::migrateDataDir( const QString &source, const QString &destination, bool removeSource )
{
  if ( source.isEmpty() || destination.isEmpty() || source == destination )
    return false;
  if ( !wfCopyRecursively( source, destination ) )
    return false;
  if ( removeSource )
  {
    QDir sourceDir( source );
    const QFileInfoList entries = sourceDir.entryInfoList( QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot );
    for ( const QFileInfo &entry : entries )
    {
      if ( entry.isDir() )
        QDir( entry.absoluteFilePath() ).removeRecursively();
      else
        QFile::remove( entry.absoluteFilePath() );
    }
  }
  return true;
}

#include <gdal_utils.h>
#include <qgsrastercalculator.h>
#include "utils/warstwice.h"
#include "utils/georeferencja.h"

QVariantMap QfAppInterface::georeferuj( const QString &obraz, const QVariantList &punkty, const QString &uklad, const QString &metoda, const QString &wyjscie )
{
  const QVariantMap w = Georeferencja::dopasuj( obraz, punkty, uklad, metoda, wyjscie );
  qInfo() << "WFG georeferencja:" << obraz << metoda << "punktow" << punkty.size() << "->" << w;
  return w;
}

QVariantList QfAppInterface::metodyGeoreferencji()
{
  return Georeferencja::metody();
}

bool QfAppInterface::dodajPodkladRastrowy( const QString &plik, const QString &nazwa )
{
  QgsRasterLayer *warstwa = new QgsRasterLayer( plik, nazwa, QStringLiteral( "gdal" ) );
  if ( !warstwa->isValid() )
  {
    qWarning() << "WFG podklad: warstwa nieprawidlowa" << plik;
    delete warstwa;
    return false;
  }
  QgsProject *p = QgsProject::instance();
  // Bez wstawiania do drzewa przez most (false), a potem OD RAZU na dol.
  // Zadnego klonowania i usuwania wezlow - patrz komentarz w naglowku.
  p->addMapLayer( warstwa, false );
  p->layerTreeRoot()->addLayer( warstwa );
  qInfo() << "WFG podklad:" << plik << warstwa->width() << "x" << warstwa->height()
          << "pasm" << warstwa->bandCount();
  return true;
}

QVariantMap QfAppInterface::ocenDopasowanie( const QVariantList &punkty, const QString &metoda )
{
  QList<GDAL_GCP> gcp = Georeferencja::zListy( punkty );
  const QVariantMap w = Georeferencja::ocena( metoda, gcp );
  GDALDeinitGCPs( gcp.size(), gcp.data() );
  return w;
}

QVariantMap QfAppInterface::wymiaryObrazu( const QString &obraz )
{
  return Georeferencja::wymiary( obraz );
}

QVariantMap QfAppInterface::warstwiceZRastra( const QString &raster, const QString &wyjscie, double odstep, const QString &nazwaWarstwy )
{
  QVariantMap w = Warstwice::zRastra( raster, wyjscie, odstep );
  qInfo() << "WFG warstwice z rastra:" << raster << "->" << w;
  if ( w.contains( QStringLiteral( "blad" ) ) || nazwaWarstwy.isEmpty() )
    return w;

  QgsVectorLayer *warstwa = new QgsVectorLayer( wyjscie + QStringLiteral( "|layername=warstwice" ), nazwaWarstwy, QStringLiteral( "ogr" ) );
  if ( !warstwa->isValid() )
  {
    delete warstwa;
    w.insert( QStringLiteral( "blad" ), QStringLiteral( "Warstwice policzone, ale warstwa się nie wczytała" ) );
    return w;
  }
  if ( !QgsProject::instance()->addMapLayer( warstwa ) )
  {
    w.insert( QStringLiteral( "blad" ), QStringLiteral( "Nie udało się dodać warstwic do projektu" ) );
    return w;
  }
  w.insert( QStringLiteral( "warstwa" ), nazwaWarstwy );
  return w;
}

bool QfAppInterface::demProcessing( const QString &tool, const QString &inputPath, const QString &outputPath )
{
  GDALAllRegister();
  GDALDatasetH input = GDALOpen( inputPath.toUtf8().constData(), GA_ReadOnly );
  if ( !input )
    return false;

  GDALDEMProcessingOptions *options = GDALDEMProcessingOptionsNew( nullptr, nullptr );
  int usageError = FALSE;
  GDALDatasetH output = GDALDEMProcessing( outputPath.toUtf8().constData(), input, tool.toUtf8().constData(), nullptr, options, &usageError );
  GDALDEMProcessingOptionsFree( options );
  GDALClose( input );
  if ( !output )
    return false;
  GDALClose( output );
  return true;
}

bool QfAppInterface::rasterDifference( const QString &pathA, const QString &pathB, const QString &outputPath )
{
  QDir().mkpath( QFileInfo( outputPath ).absolutePath() );
  std::unique_ptr<QgsRasterLayer> layerA = std::make_unique<QgsRasterLayer>( pathA, QStringLiteral( "A" ) );
  std::unique_ptr<QgsRasterLayer> layerB = std::make_unique<QgsRasterLayer>( pathB, QStringLiteral( "B" ) );
  if ( !layerA->isValid() || !layerB->isValid() )
    return false;

  QgsRasterCalculatorEntry entryA;
  entryA.ref = QStringLiteral( "A@1" );
  entryA.raster = layerA.get();
  entryA.bandNumber = 1;
  QgsRasterCalculatorEntry entryB;
  entryB.ref = QStringLiteral( "B@1" );
  entryB.raster = layerB.get();
  entryB.bandNumber = 1;

  QgsRasterCalculator calculator( QStringLiteral( "\"A@1\" - \"B@1\"" ), outputPath, QStringLiteral( "GTiff" ), layerA->extent(), layerA->crs(), layerA->width(), layerA->height(), { entryA, entryB }, QgsProject::instance()->transformContext() );
  return calculator.processCalculation() == QgsRasterCalculator::Result::Success;
}

QStringList QfAppInterface::listFiles( const QString &dirPath, const QString &nameFilter ) const
{
  QDir dir( dirPath );
  return dir.entryList( QStringList() << nameFilter, QDir::Files, QDir::Name );
}

bool QfAppInterface::clipMergeRasters( const QStringList &inputPaths, double xmin, double ymin, double xmax, double ymax, const QString &outputPath )
{
  if ( inputPaths.isEmpty() )
    return false;

  GDALAllRegister();
  QDir().mkpath( QFileInfo( outputPath ).absolutePath() );
  QFile::remove( outputPath );

  QVector<GDALDatasetH> inputs;
  for ( const QString &path : inputPaths )
  {
    GDALDatasetH dataset = GDALOpen( path.toUtf8().constData(), GA_ReadOnly );
    if ( dataset )
      inputs << dataset;
  }
  if ( inputs.isEmpty() )
    return false;

  char **argv = nullptr;
  argv = CSLAddString( argv, "-s_srs" );
  argv = CSLAddString( argv, "EPSG:2180" );
  argv = CSLAddString( argv, "-t_srs" );
  argv = CSLAddString( argv, "EPSG:2180" );
  argv = CSLAddString( argv, "-te" );
  argv = CSLAddString( argv, QByteArray::number( xmin, 'f', 2 ).constData() );
  argv = CSLAddString( argv, QByteArray::number( ymin, 'f', 2 ).constData() );
  argv = CSLAddString( argv, QByteArray::number( xmax, 'f', 2 ).constData() );
  argv = CSLAddString( argv, QByteArray::number( ymax, 'f', 2 ).constData() );
  argv = CSLAddString( argv, "-co" );
  argv = CSLAddString( argv, "COMPRESS=DEFLATE" );

  GDALWarpAppOptions *options = GDALWarpAppOptionsNew( argv, nullptr );
  CSLDestroy( argv );
  int usageError = FALSE;
  GDALDatasetH output = GDALWarp( outputPath.toUtf8().constData(), nullptr, inputs.size(), inputs.data(), options, &usageError );
  GDALWarpAppOptionsFree( options );
  for ( GDALDatasetH dataset : inputs )
    GDALClose( dataset );
  if ( !output )
    return false;
  GDALClose( output );
  return true;
}

int QfAppInterface::usunArkuszeDem( const QString &typ, const QStringList &nazwy )
{
  // WorkFieldGIS 16.10.2026: ORTO — arkusze ortofotomapy po zlozeniu GPKG.
  static const QStringList dozwoloneTypy = { QStringLiteral( "NMT" ), QStringLiteral( "NMPT" ), QStringLiteral( "CHM" ), QStringLiteral( "ORTO" ) };
  if ( !dozwoloneTypy.contains( typ ) )
    return 0;

  const QString dom = QgsProject::instance()->homePath();
  if ( dom.isEmpty() )
    return 0;

  const QDir katalog( dom + QLatin1Char( '/' ) + typ );
  if ( !katalog.exists() )
    return 0;

  // Mozaika i produkty pochodne zostaja — kasujemy wylacznie surowe arkusze.
  static const QStringList dozwoloneRozszerzenia = {
    QStringLiteral( "asc" ), QStringLiteral( "tif" ), QStringLiteral( "tiff" ),
    QStringLiteral( "zip" ), QStringLiteral( "xml" ), QStringLiteral( "prj" ) };

  int usuniete = 0;
  for ( const QString &nazwa : nazwy )
  {
    if ( nazwa.isEmpty() || nazwa.contains( QLatin1Char( '/' ) ) || nazwa.contains( QLatin1Char( '\\' ) )
         || nazwa.contains( QLatin1String( ".." ) ) )
      continue;

    // Nazwa zaczynajaca sie od "NMT_"/"NMPT_"/"CHM_" to nasz wlasny wynik.
    if ( nazwa.startsWith( typ + QLatin1Char( '_' ), Qt::CaseInsensitive ) )
      continue;

    const QFileInfo plik( katalog.filePath( nazwa ) );
    if ( !plik.isFile() || !dozwoloneRozszerzenia.contains( plik.suffix().toLower() ) )
      continue;

    if ( QFile::remove( plik.absoluteFilePath() ) )
      usuniete++;
  }

  return usuniete;
}

#include <atomic>
#include <functional>
#include <thread>
#include <QPointer>
#include <QRegularExpression>
#include <cpl_conv.h>
#include <cpl_string.h>
#include <ogr_api.h>
#include <ogr_srs_api.h>

/**
 * WorkFieldGIS 16.10.2026 — arkusze ortofotomapy -> JEDEN GeoPackage z kaflami
 * i pomniejszonymi kopiami (podgladami). Ten sam przebieg co biurowy
 * skrypty/orto_do_gpkg.py, ktory dal orto_rgb_2025.gpkg dla Nakla:
 *
 *   1. mozaika wirtualna (VRT) z kanalem przezroczystosci — poza arkuszami
 *      jest przezroczysto, a nie czarno;
 *   2. GPKG z kaflami: JPEG tam, gdzie kafel jest pelny, PNG na brzegach
 *      (TILE_FORMAT=AUTO);
 *   3. podglady co 2x, az najdluzszy bok spadnie ponizej 256 px — bez nich
 *      oddalenie mapy czyta caly raster i telefon staje;
 *   4. kontrola: wymiary, uklad, liczba podgladow, PRAGMA quick_check,
 *      liczba kafli.
 *
 * Wynik powstaje pod nazwa robocza i dopiero PO kontroli dostaje nazwe
 * docelowa. Plik o nazwie docelowej jest zatem zawsze kompletny — przerwane
 * skladanie zostawia tylko plik roboczy, ktory nastepna proba usuwa.
 *
 * Gotowego pliku NIE nadpisujemy. Arkuszy nie ruszamy.
 *
 * Funkcja nie dotyka QgsProject ani QML — moze biec w osobnym watku.
 */
static QVariantMap wfOrtofotoZloz( const QStringList &arkusze, const QString &wynik, const QString &opis, int jakosc,
                                   const std::function<void( const QString &, double )> &postep )
{
  QVariantMap w;
  auto blad = [&w]( const QString &tekst ) {
    w.insert( QStringLiteral( "blad" ), tekst );
    return w;
  };

  if ( arkusze.isEmpty() )
    return blad( QStringLiteral( "Brak arkuszy do złożenia" ) );
  if ( QFileInfo::exists( wynik ) )
    return blad( QStringLiteral( "Plik %1 już jest — nie nadpisuję gotowego podkładu" ).arg( QFileInfo( wynik ).fileName() ) );

  const QFileInfo fiWynik( wynik );
  QDir().mkpath( fiWynik.absolutePath() );
  // Nazwa tabeli rastra: tylko litery, cyfry i _, jak w orto_do_gpkg.py.
  QString tabela = fiWynik.completeBaseName();
  tabela.replace( QRegularExpression( QStringLiteral( "[^A-Za-z0-9_]" ) ), QStringLiteral( "_" ) );
  const QString vrt = fiWynik.absolutePath() + QStringLiteral( "/_" ) + tabela + QStringLiteral( "_robocze.vrt" );
  const QString roboczy = fiWynik.absolutePath() + QStringLiteral( "/_" ) + tabela + QStringLiteral( "_robocze.gpkg" );
  QFile::remove( vrt );
  QFile::remove( roboczy );

  GDALAllRegister();
  CPLSetThreadLocalConfigOption( "GDAL_NUM_THREADS", "ALL_CPUS" );
  CPLSetThreadLocalConfigOption( "GTIFF_SRS_SOURCE", "EPSG" );

  // ── kontrola wsadu: jeden uklad, jeden piksel, 3 albo 4 kanaly Byte ──
  // GDALBuildVRT po cichu przeskalowalby arkusze o innym pikselu albo
  // odrzucil te w innym ukladzie. Wolimy powiedziec to wprost.
  QString ukladWzorzec;
  double pikselWzorzec = 0.0;
  for ( const QString &a : arkusze )
  {
    GDALDatasetH ds = GDALOpen( a.toUtf8().constData(), GA_ReadOnly );
    if ( !ds )
      return blad( QStringLiteral( "Nie da się otworzyć arkusza %1" ).arg( QFileInfo( a ).fileName() ) );
    double gt[6] = { 0, 0, 0, 0, 0, 0 };
    GDALGetGeoTransform( ds, gt );
    const char *wkt = GDALGetProjectionRef( ds );
    QString uklad;
    OGRSpatialReferenceH srs = OSRNewSpatialReference( nullptr );
    if ( wkt && *wkt && OSRImportFromWkt( srs, const_cast<char **>( &wkt ) ) == OGRERR_NONE )
    {
      OSRAutoIdentifyEPSG( srs );
      const char *kod = OSRGetAuthorityCode( srs, nullptr );
      uklad = kod ? QString::fromUtf8( kod ) : QString();
    }
    OSRDestroySpatialReference( srs );
    const int kanaly = GDALGetRasterCount( ds );
    const bool bajty = kanaly > 0 && GDALGetRasterDataType( GDALGetRasterBand( ds, 1 ) ) == GDT_Byte;
    GDALClose( ds );

    if ( !bajty || ( kanaly != 3 && kanaly != 4 ) )
      return blad( QStringLiteral( "Arkusz %1 ma %2 kanałów — to nie jest ortofotomapa RGB/CIR" ).arg( QFileInfo( a ).fileName() ).arg( kanaly ) );
    const double piksel = std::fabs( gt[1] );
    if ( ukladWzorzec.isNull() )
    {
      ukladWzorzec = uklad;
      pikselWzorzec = piksel;
    }
    else if ( uklad != ukladWzorzec )
      return blad( QStringLiteral( "Arkusze w różnych układach (EPSG:%1 i EPSG:%2) — wybierz jeden nalot" ).arg( ukladWzorzec, uklad ) );
    else if ( std::fabs( piksel - pikselWzorzec ) > 1e-6 )
      return blad( QStringLiteral( "Arkusze o różnym pikselu (%1 m i %2 m) — wybierz jeden nalot" ).arg( pikselWzorzec ).arg( piksel ) );
  }

  struct Postep
  {
      const std::function<void( const QString &, double )> *f;
      QString etap;
  };
  auto zwrotny = []( double ile, const char *, void *dane ) -> int {
    const Postep *p = static_cast<const Postep *>( dane );
    if ( p->f && *p->f )
      ( *p->f )( p->etap, ile );
    return TRUE;
  };

  // ── 1/4 mozaika wirtualna ──
  Postep p1 { &postep, QStringLiteral( "mozaika" ) };
  QVector<QByteArray> sciezki;
  QVector<const char *> wsk;
  for ( const QString &a : arkusze )
    sciezki << a.toUtf8();
  for ( const QByteArray &s : sciezki )
    wsk << s.constData();
  char **argVrt = nullptr;
  argVrt = CSLAddString( argVrt, "-addalpha" );
  GDALBuildVRTOptions *oVrt = GDALBuildVRTOptionsNew( argVrt, nullptr );
  CSLDestroy( argVrt );
  GDALBuildVRTOptionsSetProgress( oVrt, zwrotny, &p1 );
  int zle = FALSE;
  GDALDatasetH dVrt = GDALBuildVRT( vrt.toUtf8().constData(), wsk.size(), nullptr, wsk.data(), oVrt, &zle );
  GDALBuildVRTOptionsFree( oVrt );
  if ( !dVrt )
    return blad( QStringLiteral( "Nie udało się złożyć mozaiki: %1" ).arg( QString::fromUtf8( CPLGetLastErrorMsg() ) ) );
  const int szer = GDALGetRasterXSize( dVrt );
  const int wys = GDALGetRasterYSize( dVrt );

  // ── 2/4 GeoPackage z kaflami (najdluzszy krok) ──
  Postep p2 { &postep, QStringLiteral( "kafle" ) };
  const QByteArray coJakosc = QStringLiteral( "QUALITY=%1" ).arg( std::clamp( jakosc, 1, 100 ) ).toUtf8();
  const QByteArray coTabela = QStringLiteral( "RASTER_TABLE=%1" ).arg( tabela ).toUtf8();
  const QByteArray coOpis = QStringLiteral( "RASTER_IDENTIFIER=%1" ).arg( opis.isEmpty() ? tabela : opis ).toUtf8();
  char **argGpkg = nullptr;
  for ( const char *a : { "-of", "GPKG", "-co", "TILE_FORMAT=AUTO", "-co" } )
    argGpkg = CSLAddString( argGpkg, a );
  argGpkg = CSLAddString( argGpkg, coJakosc.constData() );
  argGpkg = CSLAddString( argGpkg, "-co" );
  argGpkg = CSLAddString( argGpkg, coTabela.constData() );
  argGpkg = CSLAddString( argGpkg, "-co" );
  argGpkg = CSLAddString( argGpkg, coOpis.constData() );
  GDALTranslateOptions *oGpkg = GDALTranslateOptionsNew( argGpkg, nullptr );
  CSLDestroy( argGpkg );
  GDALTranslateOptionsSetProgress( oGpkg, zwrotny, &p2 );
  GDALDatasetH dGpkg = GDALTranslate( roboczy.toUtf8().constData(), dVrt, oGpkg, &zle );
  GDALTranslateOptionsFree( oGpkg );
  GDALClose( dVrt );
  if ( !dGpkg )
  {
    QFile::remove( vrt );
    QFile::remove( roboczy );
    return blad( QStringLiteral( "Nie udało się zapisać kafli: %1" ).arg( QString::fromUtf8( CPLGetLastErrorMsg() ) ) );
  }

  // ── 3/4 podglady do oddalania ──
  QVector<int> poziomy;
  for ( int f = 2; std::max( szer, wys ) / f >= 256; f *= 2 )
    poziomy << f;
  bool podgladyOk = true;
  if ( !poziomy.isEmpty() )
  {
    Postep p3 { &postep, QStringLiteral( "podglady" ) };
    podgladyOk = GDALBuildOverviews( dGpkg, "AVERAGE", poziomy.size(), poziomy.data(), 0, nullptr, zwrotny, &p3 ) == CE_None;
  }
  GDALClose( dGpkg );
  QFile::remove( vrt );
  if ( !podgladyOk )
    return blad( QStringLiteral( "Nie udało się zbudować podglądów: %1 — plik roboczy zostaje: %2" ).arg( QString::fromUtf8( CPLGetLastErrorMsg() ), roboczy ) );

  // ── 4/4 kontrola wyniku ──
  if ( postep )
    postep( QStringLiteral( "kontrola" ), 0.0 );
  QStringList usterki;
  qlonglong kafli = 0;
  int podglady = 0;
  {
    GDALDatasetH d = GDALOpenEx( roboczy.toUtf8().constData(), GDAL_OF_RASTER | GDAL_OF_VECTOR | GDAL_OF_READONLY, nullptr, nullptr, nullptr );
    if ( !d )
      usterki << QStringLiteral( "wynik się nie otwiera" );
    else
    {
      if ( GDALGetRasterXSize( d ) != szer || GDALGetRasterYSize( d ) != wys )
        usterki << QStringLiteral( "wymiary %1x%2, mozaika %3x%4" ).arg( GDALGetRasterXSize( d ) ).arg( GDALGetRasterYSize( d ) ).arg( szer ).arg( wys );
      podglady = GDALGetRasterCount( d ) > 0 ? GDALGetOverviewCount( GDALGetRasterBand( d, 1 ) ) : 0;
      if ( podglady != poziomy.size() )
        usterki << QStringLiteral( "podglądów %1, oczekiwane %2" ).arg( podglady ).arg( poziomy.size() );
      OGRLayerH qc = GDALDatasetExecuteSQL( d, "PRAGMA quick_check", nullptr, nullptr );
      if ( qc )
      {
        OGRFeatureH f = OGR_L_GetNextFeature( qc );
        const QString stan = f ? QString::fromUtf8( OGR_F_GetFieldAsString( f, 0 ) ) : QString();
        if ( f )
          OGR_F_Destroy( f );
        GDALDatasetReleaseResultSet( d, qc );
        if ( stan != QLatin1String( "ok" ) )
          usterki << QStringLiteral( "quick_check: %1" ).arg( stan );
      }
      const QByteArray zapytanie = QStringLiteral( "SELECT count(*) FROM \"%1\"" ).arg( tabela ).toUtf8();
      OGRLayerH lk = GDALDatasetExecuteSQL( d, zapytanie.constData(), nullptr, nullptr );
      if ( lk )
      {
        OGRFeatureH f = OGR_L_GetNextFeature( lk );
        kafli = f ? OGR_F_GetFieldAsInteger64( f, 0 ) : 0;
        if ( f )
          OGR_F_Destroy( f );
        GDALDatasetReleaseResultSet( d, lk );
      }
      if ( kafli == 0 )
        usterki << QStringLiteral( "brak kafli" );
      GDALClose( d );
    }
  }
  if ( !usterki.isEmpty() )
    return blad( QStringLiteral( "Wynik nie przeszedł kontroli (%1) — plik roboczy zostaje: %2" ).arg( usterki.join( QStringLiteral( "; " ) ), roboczy ) );

  if ( !QFile::rename( roboczy, wynik ) )
    return blad( QStringLiteral( "Nie udało się nadać nazwy %1 — plik roboczy zostaje: %2" ).arg( wynik, roboczy ) );

  w.insert( QStringLiteral( "plik" ), wynik );
  w.insert( QStringLiteral( "tabela" ), tabela );
  w.insert( QStringLiteral( "szerokosc" ), szer );
  w.insert( QStringLiteral( "wysokosc" ), wys );
  w.insert( QStringLiteral( "uklad" ), ukladWzorzec.isEmpty() ? QString() : QStringLiteral( "EPSG:" ) + ukladWzorzec );
  w.insert( QStringLiteral( "piksel" ), pikselWzorzec );
  w.insert( QStringLiteral( "podgladow" ), podglady );
  w.insert( QStringLiteral( "kafli" ), kafli );
  w.insert( QStringLiteral( "arkuszy" ), arkusze.size() );
  w.insert( QStringLiteral( "rozmiar" ), QFileInfo( wynik ).size() );
  return w;
}

static std::atomic<bool> sOrtofotoTrwa { false };

bool QfAppInterface::ortofotoTrwa() const
{
  return sOrtofotoTrwa.load();
}

void QfAppInterface::zarejestrujModul( QObject *silnik )
{
  if ( !silnik )
    return;
  // Najpierw sprzatamy martwe wpisy (wtyczka przeladowana albo wylaczona).
  mModulyWtyczek.removeIf( []( const QPointer<QObject> &p ) { return p.isNull(); } );
  for ( const QPointer<QObject> &p : std::as_const( mModulyWtyczek ) )
  {
    if ( p == silnik )
      return;
  }
  mModulyWtyczek << QPointer<QObject>( silnik );
  // Zniszczenie silnika (wylaczenie wtyczki) odswieza panel. Kolejka, bo
  // w chwili sygnalu destroyed obiekt jest juz w polowie rozbiorki.
  connect( silnik, &QObject::destroyed, this, [this]() { emit modulyZmienione(); }, Qt::QueuedConnection );
  qInfo() << "WFG moduly: zarejestrowano silnik z wtyczki" << silnik;
  emit modulyZmienione();
}

QVariantList QfAppInterface::modulyZWtyczek() const
{
  QVariantList lista;
  for ( const QPointer<QObject> &p : mModulyWtyczek )
  {
    if ( !p.isNull() )
      lista << QVariant::fromValue( p.data() );
  }
  return lista;
}

bool QfAppInterface::ortofotoDoGpkg( const QStringList &arkusze, const QString &wynik, const QString &opis, int jakosc )
{
  bool oczekiwane = false;
  if ( !sOrtofotoTrwa.compare_exchange_strong( oczekiwane, true ) )
    return false;

  // Watek odlaczony: skladanie gminy to minuty, a interfejs ma zostac zywy.
  // Wynik i postep wracaja do watku interfejsu kolejka (QueuedConnection),
  // a QPointer pilnuje, zeby nie strzelac w obiekt, ktorego juz nie ma.
  QPointer<QfAppInterface> ja( this );
  std::thread( [ja, arkusze, wynik, opis, jakosc]() {
    QString ostatniEtap;
    int ostatniProcent = -1;
    auto postep = [&]( const QString &etap, double ile ) {
      const int procent = static_cast<int>( ile * 100 );
      if ( etap == ostatniEtap && procent == ostatniProcent )
        return;
      ostatniEtap = etap;
      ostatniProcent = procent;
      if ( ja )
        QMetaObject::invokeMethod( ja, [ja, etap, ile]() { if ( ja ) emit ja->ortofotoPostep( etap, ile ); }, Qt::QueuedConnection );
    };
    const QVariantMap w = wfOrtofotoZloz( arkusze, wynik, opis, jakosc, postep );
    qInfo() << "WFG ortofoto:" << arkusze.size() << "arkuszy ->" << w;
    sOrtofotoTrwa.store( false );
    if ( ja )
      QMetaObject::invokeMethod( ja, [ja, w]() { if ( ja ) emit ja->ortofotoGotowe( w ); }, Qt::QueuedConnection );
  } ).detach();
  return true;
}

bool QfAppInterface::addXyzBasemap( const QString &name, const QString &url, int zmax )
{
  const QString uri = QStringLiteral( "type=xyz&url=%1&zmin=0&zmax=%2" ).arg( QString( QUrl::toPercentEncoding( url ) ), QString::number( zmax ) );
  QgsRasterLayer *layer = new QgsRasterLayer( uri, name, QStringLiteral( "wms" ) );
  if ( !layer->isValid() )
  {
    delete layer;
    return false;
  }
  QgsProject::instance()->addMapLayer( layer, false );
  QgsLayerTree *root = QgsProject::instance()->layerTreeRoot();
  root->insertLayer( root->children().count(), layer );
  return true;
}

// WorkFieldGIS 09.12.2026 [WF-EXTENT-GNSS] — lokalizacja samego telefonu, niezależnie
// od odbiornika ustawionego w aplikacji (Piotr 23:53: „także pozycji GPS z telefonu”).
#include <QDateTime>
#include <QGeoPositionInfoSource>
#include <QTimer>

bool QfAppInterface::requestPhonePosition( int timeoutMs )
{
  QGeoPositionInfoSource *source = qobject_cast<QGeoPositionInfoSource *>( mPhonePositionSource );
  if ( !source )
  {
    source = QGeoPositionInfoSource::createDefaultSource( { { "desktopId", "ch.opengis.qfield" } }, this );
    if ( !source )
    {
      QTimer::singleShot( 0, this, [this]() { emit phonePositionFailed( QStringLiteral( "system nie udostępnia lokalizacji" ) ); } );
      return false;
    }
    mPhonePositionSource = source;
    source->setPreferredPositioningMethods( QGeoPositionInfoSource::AllPositioningMethods );
    connect( source, &QGeoPositionInfoSource::positionUpdated, this, [this]( const QGeoPositionInfo &info ) {
      if ( !info.isValid() )
        return;
      const double accuracy = info.hasAttribute( QGeoPositionInfo::HorizontalAccuracy ) ? info.attribute( QGeoPositionInfo::HorizontalAccuracy ) : -1.0;
      emit phonePositionReceived( info.coordinate().longitude(), info.coordinate().latitude(), accuracy );
    } );
    connect( source, qOverload<QGeoPositionInfoSource::Error>( &QGeoPositionInfoSource::errorOccurred ), this, [this]( QGeoPositionInfoSource::Error error ) {
      emit phonePositionFailed( QStringLiteral( "błąd lokalizacji telefonu (kod %1)" ).arg( static_cast<int>( error ) ) );
    } );
  }
  const QGeoPositionInfo last = source->lastKnownPosition( false );
  if ( last.isValid() && last.timestamp().isValid() && last.timestamp().secsTo( QDateTime::currentDateTimeUtc() ) < 600 )
  {
    const double longitude = last.coordinate().longitude();
    const double latitude = last.coordinate().latitude();
    const double accuracy = last.hasAttribute( QGeoPositionInfo::HorizontalAccuracy ) ? last.attribute( QGeoPositionInfo::HorizontalAccuracy ) : -1.0;
    QTimer::singleShot( 0, this, [this, longitude, latitude, accuracy]() { emit phonePositionReceived( longitude, latitude, accuracy ); } );
    return true;
  }
  source->requestUpdate( timeoutMs );
  return true;
}

QVariantMap QfAppInterface::transformPointToProjectCrs( double x, double y, const QString &fromAuthid ) const
{
  QVariantMap result;
  const QgsCoordinateReferenceSystem fromCrs( fromAuthid );
  const QgsCoordinateTransform transform( fromCrs, QgsProject::instance()->crs(), QgsProject::instance() );
  try
  {
    const QgsPointXY pt = transform.transform( QgsPointXY( x, y ) );
    result.insert( QStringLiteral( "x" ), pt.x() );
    result.insert( QStringLiteral( "y" ), pt.y() );
  }
  catch ( const QgsCsException & )
  {
  }
  return result;
}

bool QfAppInterface::zoomToProjectData( QgsQuickMapSettings *mapSettings )
{
  if ( !mapSettings )
    return false;
  QgsRectangle combined;
  const QMap<QString, QgsMapLayer *> layers = QgsProject::instance()->mapLayers();
  for ( QgsMapLayer *layer : layers )
  {
    if ( layer->providerType() == QStringLiteral( "wms" ) )
      continue;
    // [WF-EXTENT-BASEMAP] 24.11.2026 — kafle wektorowe (podkład OSM) też są podkładem
    if ( layer->type() == Qgis::LayerType::VectorTile )
      continue;
    QgsRectangle extent = layer->extent();
    if ( extent.isEmpty() )
      continue;
    try
    {
      const QgsCoordinateTransform transform( layer->crs(), QgsProject::instance()->crs(), QgsProject::instance() );
      extent = transform.transformBoundingBox( extent );
    }
    catch ( const QgsCsException & )
    {
      continue;
    }
    combined.combineExtentWith( extent );
  }
  if ( combined.isEmpty() )
    return false;
  combined.scale( 1.1 );
  mapSettings->setExtent( combined );
  return true;
}

#include <qgsfeature.h>
#include <qgsfeatureiterator.h>
#include <qgsfeaturerequest.h>
#include <qgsgeometry.h>

/**
 * WorkFieldGIS 23.09.2026 — przybliza mape do JEDNEGO obiektu i zaznacza go.
 *
 * Powstalo dla okna bledow: ostrzezenie „obiekt o obwiedni 0.09 m (fid 2253)"
 * mowilo, ktory obiekt jest zepsuty, i na tym konczylo. Znalezienie go na
 * mapie zostawalo czlowiekowi — przy dwunastu warstwach i platku wielkosci
 * paznokcia to zadanie na kwadrans.
 *
 * ZAZNACZA, nie tylko przybliza. Samo przybliżenie do obwiedni 9 cm daje
 * ekran jednolitej barwy; zaznaczenie mowi, KTORY to obiekt takze wtedy,
 * gdy leza na sobie trzy.
 */
bool QfAppInterface::zoomToFeature( QgsVectorLayer *layer, qlonglong fid,
                                    QgsQuickMapSettings *mapSettings )
{
  if ( !layer || !mapSettings || !layer->isValid() )
    return false;

  QgsFeature obiekt;
  QgsFeatureIterator iterator =
    layer->getFeatures( QgsFeatureRequest( static_cast<QgsFeatureId>( fid ) ) );
  if ( !iterator.nextFeature( obiekt ) )
    return false;

  const QgsGeometry geom = obiekt.geometry();
  if ( geom.isNull() || geom.isEmpty() )
  {
    // Obiekt Z PUSTA GEOMETRIA to jeden z bledow, o ktorych mowi okno —
    // nie da sie do niego przybliżyc i trzeba to powiedziec, a nie
    // zostawiac mapy bez ruchu i czlowieka w niepewnosci, czy tapnal.
    return false;
  }

  QgsRectangle zasieg = geom.boundingBox();
  try
  {
    const QgsCoordinateTransform przeksztalcenie( layer->crs(), mapSettings->destinationCrs(),
                                                  QgsProject::instance() );
    zasieg = przeksztalcenie.transformBoundingBox( zasieg );
  }
  catch ( const QgsCsException & )
  {
    return false;
  }

  // Obiekt, do ktorego tu przybliżamy, jest Z DEFINICJI MALY — to o nim
  // mowi ostrzezenie. `scale(1.1)` na obwiedni 9 cm dalby okno dziesieciu
  // centymetrow: zoom w jeden piksel, po ktorym nie wiadomo, gdzie sie jest.
  const double bok = std::max( zasieg.width(), zasieg.height() );
  if ( bok < 10.0 )
  {
    const QgsPointXY srodek = zasieg.center();
    zasieg = QgsRectangle( srodek.x() - 5, srodek.y() - 5,
                           srodek.x() + 5, srodek.y() + 5 );
  }
  else
  {
    zasieg.scale( 1.4 );
  }

  layer->removeSelection();
  layer->selectByIds( QgsFeatureIds() << obiekt.id() );
  mapSettings->setExtent( zasieg );
  return true;
}


bool QfAppInterface::zoomToLayer( QgsMapLayer *layer, QgsQuickMapSettings *mapSettings )
{
  if ( !layer || !mapSettings || !layer->isValid() )
    return false;
  if ( QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer ) )
  {
    // Zasieg w pamieci nie nadaza za dopiero co dodanymi obiektami.
    vl->updateExtents();
    if ( vl->featureCount() == 0 )
      return false;
  }
  QgsRectangle extent = layer->extent();
  if ( extent.isNull() )
    return false;
  try
  {
    const QgsCoordinateTransform transform( layer->crs(), mapSettings->destinationCrs(), QgsProject::instance() );
    extent = transform.transformBoundingBox( extent );
  }
  catch ( const QgsCsException & )
  {
    return false;
  }
  if ( extent.width() <= 0 && extent.height() <= 0 )
  {
    const QgsPointXY srodek = extent.center();
    extent = QgsRectangle( srodek.x() - 25, srodek.y() - 25, srodek.x() + 25, srodek.y() + 25 );
  }
  else
  {
    extent.scale( 1.1 );
  }
  mapSettings->setExtent( extent );
  return true;
}

QString QfAppInterface::layerInfoLabel( QgsVectorLayer *layer ) const
{
  if ( !layer )
    return QString();
  QString geometry;
  switch ( layer->geometryType() )
  {
    case Qgis::GeometryType::Point:
      geometry = tr( "punkty" );
      break;
    case Qgis::GeometryType::Line:
      geometry = tr( "linie" );
      break;
    case Qgis::GeometryType::Polygon:
      geometry = tr( "poligony" );
      break;
    default:
      geometry = tr( "tabela" );
      break;
  }
  return QStringLiteral( "%1 \u00b7 %2" ).arg( geometry ).arg( layer->featureCount() );
}

bool QfAppInterface::layerSelectable( QgsMapLayer *layer ) const
{
  if ( !layer )
    return false;
  // [WF-BASEMAP-NOTOUCH] 14.12.2026 (przywrócone 20.12.2026) — basemaps (raster, vector tiles) default to
  // not selectable; must match the default in QfIdentifyTool::identify()
  const bool defaultSelectable = layer->type() == Qgis::LayerType::Vector;
  return layer->customProperty( QStringLiteral( "workfield/selectable" ), defaultSelectable ).toBool();
}

void QfAppInterface::setLayerSelectable( QgsMapLayer *layer, bool selectable )
{
  if ( !layer )
    return;
  layer->setCustomProperty( QStringLiteral( "workfield/selectable" ), selectable );
  QgsProject::instance()->setDirty( true );
}

QString QfAppInterface::projectVariable( const QString &name ) const
{
  std::unique_ptr<QgsExpressionContextScope> scope( QgsExpressionContextUtils::projectScope( QgsProject::instance() ) );
  return scope ? scope->variable( name ).toString() : QString();
}

void QfAppInterface::setProjectVariable( const QString &name, const QString &value )
{
  QgsExpressionContextUtils::setProjectVariable( QgsProject::instance(), name, value );
  QgsProject::instance()->setDirty( true );
}

double QfAppInterface::sampleRasterAt( QgsMapLayer *layer, double x, double y ) const
{
  QgsRasterLayer *rl = qobject_cast<QgsRasterLayer *>( layer );
  if ( !rl || !rl->dataProvider() )
    return std::numeric_limits<double>::quiet_NaN();

  QgsPointXY point( x, y );
  if ( rl->crs() != QgsProject::instance()->crs() )
  {
    try
    {
      const QgsCoordinateTransform transform( QgsProject::instance()->crs(), rl->crs(), QgsProject::instance() );
      point = transform.transform( point );
    }
    catch ( const QgsCsException & )
    {
      return std::numeric_limits<double>::quiet_NaN();
    }
  }

  bool ok = false;
  const double value = rl->dataProvider()->sample( point, 1, &ok );
  return ok ? value : std::numeric_limits<double>::quiet_NaN();
}

double QfAppInterface::sampleRasterByName( const QString &nameFragment, double x, double y ) const
{
  const QMap<QString, QgsMapLayer *> layers = QgsProject::instance()->mapLayers();
  for ( QgsMapLayer *layer : layers )
  {
    if ( qobject_cast<QgsRasterLayer *>( layer ) && layer->name().contains( nameFragment, Qt::CaseInsensitive ) )
      return sampleRasterAt( layer, x, y );
  }
  return std::numeric_limits<double>::quiet_NaN();
}

double QfAppInterface::sampleRasterBuffered( const QString &nameFragment, double x, double y, double radiusMeters, const QString &statistic ) const
{
  QgsRasterLayer *target = nullptr;
  const QMap<QString, QgsMapLayer *> layers = QgsProject::instance()->mapLayers();
  for ( QgsMapLayer *layer : layers )
  {
    if ( QgsRasterLayer *rl = qobject_cast<QgsRasterLayer *>( layer ) )
    {
      if ( rl->name().contains( nameFragment, Qt::CaseInsensitive ) )
      {
        target = rl;
        break;
      }
    }
  }
  if ( !target || !target->dataProvider() )
    return std::numeric_limits<double>::quiet_NaN();

  // krok probkowania: rozmiar piksela rastra, min 0.5 m
  const double pixelSize = std::max( 0.5, target->rasterUnitsPerPixelX() );
  const int steps = std::max( 1, static_cast<int>( radiusMeters / pixelSize ) );

  QVector<double> values;
  for ( int i = -steps; i <= steps; i++ )
  {
    for ( int j = -steps; j <= steps; j++ )
    {
      const double dx = i * pixelSize;
      const double dy = j * pixelSize;
      if ( std::sqrt( dx * dx + dy * dy ) > radiusMeters )
        continue;
      const double value = sampleRasterAt( target, x + dx, y + dy );
      if ( !std::isnan( value ) )
        values << value;
    }
  }
  if ( values.isEmpty() )
    return std::numeric_limits<double>::quiet_NaN();

  if ( statistic.compare( QLatin1String( "median" ), Qt::CaseInsensitive ) == 0 )
  {
    std::sort( values.begin(), values.end() );
    const int mid = values.size() / 2;
    return values.size() % 2 == 0 ? ( values[mid - 1] + values[mid] ) / 2.0 : values[mid];
  }

  // najmniejsza i najwieksza - z tych samych probek, bez drugiej petli
  // po rastrze. Przy CHM to jest wysokosc najwyzszego i najnizszego
  // piksela w kole, czyli liczba, po ktora projektant siega czesciej
  // niz po srednia (prosba z 21.09.2026).
  if ( statistic.compare( QLatin1String( "min" ), Qt::CaseInsensitive ) == 0 )
    return *std::min_element( values.constBegin(), values.constEnd() );
  if ( statistic.compare( QLatin1String( "max" ), Qt::CaseInsensitive ) == 0 )
    return *std::max_element( values.constBegin(), values.constEnd() );

  double sum = 0.0;
  for ( double v : values )
    sum += v;
  return sum / values.size();
}

QVariantMap QfAppInterface::rasterContextFor( QgsVectorLayer *layer, double x, double y ) const
{
  QVariantMap result;
  if ( !layer )
    return result;

  const QList<QPair<QString, QPair<QString, QString>>> rules = {
    { QStringLiteral( "chm" ), { QStringLiteral( "CHM" ), QStringLiteral( "median" ) } },
    { QStringLiteral( "nmt" ), { QStringLiteral( "NMT" ), QStringLiteral( "mean" ) } },
    { QStringLiteral( "npm" ), { QStringLiteral( "NMT" ), QStringLiteral( "mean" ) } },
    { QStringLiteral( "twi" ), { QStringLiteral( "TWI" ), QStringLiteral( "mean" ) } },
    { QStringLiteral( "swiat" ), { QStringLiteral( "SWIATLO" ), QStringLiteral( "mean" ) } },
    { QStringLiteral( "nachyl" ), { QStringLiteral( "NACHYLENIE" ), QStringLiteral( "mean" ) } },
    { QStringLiteral( "ekspoz" ), { QStringLiteral( "EKSPOZYCJA" ), QStringLiteral( "mean" ) } }
  };

  const QgsFields fields = layer->fields();
  for ( const QgsField &field : fields )
  {
    const QString lower = field.name().toLower();
    for ( const auto &rule : rules )
    {
      if ( !lower.startsWith( rule.first ) )
        continue;
      const double value = sampleRasterBuffered( rule.second.first, x, y, 1.5, rule.second.second );
      if ( !std::isnan( value ) )
        result.insert( field.name(), QString::number( value, 'f', 2 ).toDouble() );
      break;
    }
  }
  return result;
}

QString QfAppInterface::layerKind( QgsMapLayer *layer ) const
{
  if ( !layer )
    return QString();

  if ( layer->providerType() == QStringLiteral( "wms" ) || layer->providerType() == QStringLiteral( "vectortile" ) || layer->providerType() == QStringLiteral( "xyzvectortiles" ) )
    return QStringLiteral( "podklad" );

  if ( QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( layer ) )
    return vl->readOnly() ? QStringLiteral( "wektor" ) : QStringLiteral( "robocza" );

  if ( qobject_cast<QgsRasterLayer *>( layer ) )
    return QStringLiteral( "raster" );

  return QStringLiteral( "wektor" );
}

#include <qgsrelationmanager.h> // [WF-REMOVE-LAYER-ATTACHMENTS]

namespace
{
  //! [WF-REMOVE-LAYER-ATTACHMENTS] Children of composition relations of
  //! \a layer that no other layer is a parent of.
  QList<QgsMapLayer *> attachmentTablesOnlyOf( QgsMapLayer *layer )
  {
    QList<QgsMapLayer *> result;
    QgsVectorLayer *vectorLayer = qobject_cast<QgsVectorLayer *>( layer );
    if ( !vectorLayer )
      return result;
    QgsRelationManager *manager = QgsProject::instance()->relationManager();
    const QList<QgsRelation> relations = manager->referencedRelations( vectorLayer );
    for ( const QgsRelation &relation : relations )
    {
      QgsVectorLayer *child = relation.referencingLayer();
      if ( !child || child == vectorLayer || relation.strength() != Qgis::RelationshipStrength::Composition || result.contains( child ) )
        continue;
      bool onlyThis = true;
      const QList<QgsRelation> childRelations = manager->referencingRelations( child );
      for ( const QgsRelation &other : childRelations )
      {
        if ( other.referencedLayer() && other.referencedLayer() != vectorLayer )
          onlyThis = false;
      }
      if ( onlyThis )
        result << child;
    }
    return result;
  }
} // namespace

QStringList QfAppInterface::attachmentTablesOf( QgsMapLayer *layer ) const
{
  QStringList names;
  for ( QgsMapLayer *table : attachmentTablesOnlyOf( layer ) )
    names << table->name();
  return names;
}

bool QfAppInterface::removeLayer( QgsMapLayer *layer )
{
  if ( !layer )
    return false;
  // collect before removing: the relations go away with the layer
  const QList<QgsMapLayer *> tables = attachmentTablesOnlyOf( layer );
  QStringList ids;
  for ( QgsMapLayer *table : tables )
    ids << table->id();
  QgsProject::instance()->removeMapLayer( layer->id() );
  if ( !ids.isEmpty() )
  {
    QgsProject::instance()->removeMapLayers( ids );
    QgsMessageLog::logMessage( QStringLiteral( "WorkField [WF-REMOVE-LAYER-ATTACHMENTS]: removed %1 attachment table(s) with the layer" ).arg( ids.size() ), QStringLiteral( "WorkField" ), Qgis::Info );
  }
  QgsProject::instance()->setDirty( true );
  return true;
}

// ===========================================================================
// WorkFieldGIS 19.10.2026 [WF-KOPIA-PROJEKTU] — „Zapisz jako…” jako
// „nowy projekt o tym samym układzie”. Piotr: domyślnie BEZ zdjęć, bez
// załączników i bez obiektów; dwie opcje: „skopiuj załączniki” i „zachowaj
// obiekty z warstw”. Zamiast mnożyć duplikaty z danymi.
//
// Zasady:
//  * oryginału nie dotykamy — czyścimy wyłącznie pliki W KOPII;
//  * warstwa z pliku spoza katalogu projektu jest WSPÓLNA z oryginałem,
//    więc nigdy nie jest czyszczona;
//  * słowniki (źródła ValueRelation) i warstwy tylko do odczytu domyślnie
//    zostają z obiektami — to układ projektu, nie praca w terenie;
//  * wyczyszczony rodzic czyści dzieci z relacji — żadnych sierot;
//  * bez załączników: tabele ZAL_* puste, katalog DCIM nie jedzie, a pola
//    ze ścieżką do pliku w zachowanych obiektach dostają NULL.
// ===========================================================================
#include <QDir>
#include <QSet>
#include <qgsproviderregistry.h>
#include <qgsrelationmanager.h>
#include <qgseditorwidgetsetup.h>
#include <qgsvectordataprovider.h>

namespace
{
  struct WfWarstwaKopii
  {
    QString id;
    QString nazwa;
    QString plik;   // absolutny, w ORYGINALE
    QString tabela;
    bool wewnatrz = false;
  };

  QString wfKatalogProjektu( QgsProject *projekt )
  {
    return QDir::cleanPath( QFileInfo( projekt->fileName() ).absolutePath() );
  }

  //! [WF-KOPIA-PODKLADY] Ścieżka źródła warstwy jako bezwzględna; względna liczy się od katalogu projektu.
  QString wfSciezkaWProjekcie( const QString &sciezka, const QString &dom )
  {
    if ( sciezka.isEmpty() )
      return QString();
    const QFileInfo fi( sciezka );
    return QDir::cleanPath( fi.isRelative() ? QDir( dom ).filePath( sciezka ) : fi.absoluteFilePath() );
  }

  //! [WF-KOPIA-PODKLADY] Pliki rastrów (gdal) z katalogu projektu, z których korzystają warstwy.
  //! Plik, który niesie też warstwy wektorowe, nie jest podkładem — pomijamy go.
  QStringList wfPlikiPodkladow( QgsProject *projekt, const QString &dom )
  {
    QSet<QString> rastry, wektory;
    for ( QgsMapLayer *ml : projekt->mapLayers() )
    {
      const QString p = wfSciezkaWProjekcie( QgsProviderRegistry::instance()->decodeUri( ml->providerType(), ml->source() ).value( QStringLiteral( "path" ) ).toString(), dom );
      if ( p.isEmpty() || !p.startsWith( dom + QLatin1Char( '/' ) ) )
        continue;
      if ( ml->providerType() == QLatin1String( "gdal" ) )
        rastry.insert( p );
      else
        wektory.insert( p );
    }
    QStringList lista;
    for ( const QString &p : std::as_const( rastry ) )
      if ( !wektory.contains( p ) && QFileInfo::exists( p ) )
        lista << p;
    lista.sort();
    return lista;
  }

  //! Warstwy wektorowe z GeoPackage: id -> opis.
  QMap<QString, WfWarstwaKopii> wfWarstwyGpkg( QgsProject *projekt )
  {
    QMap<QString, WfWarstwaKopii> wynik;
    const QString dom = wfKatalogProjektu( projekt );
    const auto warstwy = projekt->mapLayers();
    for ( QgsMapLayer *ml : warstwy )
    {
      QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( ml );
      if ( !vl || vl->providerType() != QLatin1String( "ogr" ) )
        continue;
      const QVariantMap u = QgsProviderRegistry::instance()->decodeUri( QStringLiteral( "ogr" ), vl->source() );
      // [WF-KOPIA-PODKLADY] „./dane.gpkg” liczymy od katalogu projektu, nie od bieżącego katalogu programu
      const QString plik = wfSciezkaWProjekcie( u.value( QStringLiteral( "path" ) ).toString(), dom );
      const QString tabela = u.value( QStringLiteral( "layerName" ) ).toString();
      if ( tabela.isEmpty() || !plik.endsWith( QLatin1String( ".gpkg" ), Qt::CaseInsensitive ) )
        continue;
      WfWarstwaKopii w;
      w.id = vl->id();
      w.nazwa = vl->name();
      w.plik = plik;
      w.tabela = tabela;
      w.wewnatrz = plik.startsWith( dom + QLatin1Char( '/' ) );
      wynik.insert( w.id, w );
    }
    return wynik;
  }

  QString wfCytuj( const QString &nazwa )
  {
    return QLatin1Char( '"' ) + QString( nazwa ).replace( QLatin1Char( '"' ), QLatin1String( "\"\"" ) ) + QLatin1Char( '"' );
  }

  //! Co pominąć przy kopiowaniu: kopie zapasowe, pliki robocze SQLite.
  bool wfPomijanyPlik( const QString &nazwa )
  {
    return nazwa.contains( QLatin1String( ".przed_" ) ) || nazwa.contains( QLatin1String( ".bak" ) )
           || nazwa.endsWith( QLatin1Char( '~' ) ) || nazwa.endsWith( QLatin1String( "-shm" ) );
  }

  //! [WF-KOPIA-PODKLADY] Plik pomijany wprost albo jego towarzysz („x.tif.aux.xml”,
  //! „orto.gpkg - zoom_level=1.aux.xml”, „inny projekt.qgz.png”).
  bool wfPlikNaLiscie( const QString &sciezka, const QSet<QString> &pomijanePliki )
  {
    for ( const QString &p : pomijanePliki )
      if ( sciezka == p || sciezka.startsWith( p + QLatin1Char( '.' ) ) || sciezka.startsWith( p + QLatin1Char( ' ' ) ) )
        return true;
    return false;
  }

  bool wfKopiujKatalog( const QString &zrodlo, const QString &cel, const QSet<QString> &pomijaneKatalogi,
                        qint64 &bajty, int &plikow, QString &blad, const QSet<QString> &pomijanePliki = QSet<QString>() )
  {
    if ( !QDir().mkpath( cel ) )
    {
      blad = QStringLiteral( "Nie mogę założyć katalogu %1" ).arg( cel );
      return false;
    }
    QDirIterator it( zrodlo, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden );
    while ( it.hasNext() )
    {
      it.next();
      const QFileInfo fi = it.fileInfo();
      const QString docel = cel + QLatin1Char( '/' ) + fi.fileName();
      if ( fi.isDir() )
      {
        if ( pomijaneKatalogi.contains( fi.fileName().toUpper() ) )
          continue;
        if ( !wfKopiujKatalog( fi.absoluteFilePath(), docel, pomijaneKatalogi, bajty, plikow, blad, pomijanePliki ) )
          return false;
      }
      else
      {
        if ( wfPomijanyPlik( fi.fileName() ) || wfPlikNaLiscie( QDir::cleanPath( fi.absoluteFilePath() ), pomijanePliki ) )
          continue;
        if ( !QFile::copy( fi.absoluteFilePath(), docel ) )
        {
          blad = QStringLiteral( "Nie skopiowałem %1" ).arg( fi.fileName() );
          return false;
        }
        bajty += fi.size();
        plikow++;
      }
    }
    return true;
  }

  qint64 wfLiczWiersze( GDALDatasetH ds, const QString &tabela )
  {
    qint64 n = -1;
    OGRLayerH r = GDALDatasetExecuteSQL( ds, ( QStringLiteral( "SELECT COUNT(*) FROM " ) + wfCytuj( tabela ) ).toUtf8().constData(), nullptr, nullptr );
    if ( r )
    {
      OGRFeatureH f = OGR_L_GetNextFeature( r );
      if ( f )
      {
        n = OGR_F_GetFieldAsInteger64( f, 0 );
        OGR_F_Destroy( f );
      }
      GDALDatasetReleaseResultSet( ds, r );
    }
    return n;
  }

  //! Wykonuje polecenie SQL bez wyniku; zwraca pusty napis albo opis błędu.
  QString wfSql( GDALDatasetH ds, const QString &sql )
  {
    CPLErrorReset();
    OGRLayerH r = GDALDatasetExecuteSQL( ds, sql.toUtf8().constData(), nullptr, nullptr );
    if ( r )
      GDALDatasetReleaseResultSet( ds, r );
    if ( CPLGetLastErrorType() >= CE_Failure )
      return QString::fromUtf8( CPLGetLastErrorMsg() );
    return QString();
  }
} // namespace

#include <QTemporaryDir>
// [WF-KOPIA-PODKLADY] W pliku projektu kopii zamienia „./<plik>” na bezwzględną ścieżkę
// pliku w oryginale — wspólny podkład bez kopiowania gigabajtów. .qgz rozpakowujemy,
// poprawiamy .qgs i pakujemy z powrotem. Zwraca opis błędu albo pusty napis.
static QString wfPrzepnijPodklady( const QString &plikProjektu, const QString &dom, const QStringList &wspolne )
{
  auto przepnij = [&]( QString &tresc ) {
    int ile = 0;
    for ( const QString &rel : wspolne )
    {
      const QString abs = QDir::cleanPath( dom + QLatin1Char( '/' ) + rel ).toHtmlEscaped();
      const QRegularExpression re( QStringLiteral( "(?<=[>\":|])\\./" ) + QRegularExpression::escape( rel.toHtmlEscaped() ) + QStringLiteral( "(?=[<\":|])" ) );
      ile += static_cast<int>( tresc.count( re ) );
      tresc.replace( re, abs );
    }
    return ile;
  };
  if ( plikProjektu.endsWith( QLatin1String( ".qgs" ), Qt::CaseInsensitive ) )
  {
    QFile f( plikProjektu );
    if ( !f.open( QIODevice::ReadOnly ) )
      return QStringLiteral( "Nie odczytałem %1" ).arg( plikProjektu );
    QString tresc = QString::fromUtf8( f.readAll() );
    f.close();
    przepnij( tresc );
    if ( !f.open( QIODevice::WriteOnly | QIODevice::Truncate ) )
      return QStringLiteral( "Nie zapisałem %1" ).arg( plikProjektu );
    f.write( tresc.toUtf8() );
    return QString();
  }
  QTemporaryDir tmp;
  if ( !tmp.isValid() )
    return QStringLiteral( "Brak katalogu tymczasowego" );
  QStringList pliki;
  if ( !QgsZipUtils::unzip( plikProjektu, tmp.path(), pliki ) )
    return QStringLiteral( "Nie rozpakowałem %1" ).arg( plikProjektu );
  for ( const QString &p : std::as_const( pliki ) )
  {
    if ( !p.endsWith( QLatin1String( ".qgs" ), Qt::CaseInsensitive ) )
      continue;
    QFile f( p );
    if ( !f.open( QIODevice::ReadOnly ) )
      return QStringLiteral( "Nie odczytałem projektu z %1" ).arg( plikProjektu );
    QString tresc = QString::fromUtf8( f.readAll() );
    f.close();
    przepnij( tresc );
    if ( !f.open( QIODevice::WriteOnly | QIODevice::Truncate ) )
      return QStringLiteral( "Nie zapisałem projektu" );
    f.write( tresc.toUtf8() );
  }
  const QString nowy = plikProjektu + QStringLiteral( ".nowy" );
  QFile::remove( nowy );
  if ( !QgsZipUtils::zip( nowy, pliki ) )
    return QStringLiteral( "Nie spakowałem projektu" );
  QFile::remove( plikProjektu );
  if ( !QFile::rename( nowy, plikProjektu ) )
    return QStringLiteral( "Nie podmieniłem pliku projektu" );
  return QString();
}

static std::atomic<bool> sKopiaTrwa { false };

QVariantList QfAppInterface::warstwyKopiiProjektu( QgsProject *projekt ) const
{
  QVariantList lista;
  if ( !projekt || projekt->fileName().isEmpty() )
    return lista;
  const QString dom = wfKatalogProjektu( projekt );
  const QMap<QString, WfWarstwaKopii> warstwy = wfWarstwyGpkg( projekt );

  QSet<QString> slowniki;
  for ( QgsMapLayer *ml : projekt->mapLayers() )
  {
    QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( ml );
    if ( !vl )
      continue;
    const QgsFields pola = vl->fields();
    for ( int i = 0; i < pola.count(); ++i )
    {
      const QgsEditorWidgetSetup s = pola.at( i ).editorWidgetSetup();
      if ( s.type() == QLatin1String( "ValueRelation" ) )
        slowniki.insert( s.config().value( QStringLiteral( "Layer" ) ).toString() );
    }
  }

  for ( const WfWarstwaKopii &w : warstwy )
  {
    QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( projekt->mapLayer( w.id ) );
    QVariantMap m;
    m[QStringLiteral( "id" )] = w.id;
    m[QStringLiteral( "nazwa" )] = w.nazwa;
    m[QStringLiteral( "tabela" )] = w.tabela;
    m[QStringLiteral( "plik" )] = w.wewnatrz ? QDir( dom ).relativeFilePath( w.plik ) : w.plik;
    m[QStringLiteral( "obiektow" )] = vl ? static_cast<qlonglong>( vl->featureCount() ) : -1;
    m[QStringLiteral( "wewnatrz" )] = w.wewnatrz;
    m[QStringLiteral( "zalacznik" )] = w.tabela.startsWith( QLatin1String( "ZAL_" ), Qt::CaseInsensitive );
    bool wyczysc = true;
    QString powod;
    if ( !w.wewnatrz )
    {
      wyczysc = false;
      powod = tr( "plik spoza projektu — wspólny z oryginałem" );
    }
    else if ( slowniki.contains( w.id ) )
    {
      wyczysc = false;
      powod = tr( "słownik" );
    }
    else if ( vl && vl->readOnly() )
    {
      wyczysc = false;
      powod = tr( "tylko do odczytu" );
    }
    m[QStringLiteral( "wyczysc" )] = wyczysc;
    m[QStringLiteral( "powod" )] = powod;
    lista << m;
  }
  std::sort( lista.begin(), lista.end(), []( const QVariant &a, const QVariant &b ) {
    return a.toMap().value( QStringLiteral( "nazwa" ) ).toString().localeAwareCompare( b.toMap().value( QStringLiteral( "nazwa" ) ).toString() ) < 0;
  } );
  return lista;
}

// [WF-KOPIA-ORTO] Czy ktoras warstwa wskazuje do ORTO/ (np. arkusz dodany jako warstwa).
static bool wfOrtoUzywane( QgsProject *projekt, const QString &dom )
{
  const QString orto = dom + QStringLiteral( "/ORTO/" );
  for ( QgsMapLayer *ml : projekt->mapLayers() )
  {
    QString sciezka = QgsProviderRegistry::instance()->decodeUri( ml->providerType(), ml->source() ).value( QStringLiteral( "path" ) ).toString();
    if ( sciezka.isEmpty() )
      sciezka = ml->source();
    if ( wfSciezkaWProjekcie( sciezka, dom ).startsWith( orto, Qt::CaseInsensitive ) )
      return true;
  }
  return false;
}

QVariantMap QfAppInterface::arkuszeOrtoProjektu( QgsProject *projekt ) const
{
  QVariantMap w;
  w[QStringLiteral( "plikow" )] = 0;
  w[QStringLiteral( "rozmiar" )] = 0;
  w[QStringLiteral( "uzywane" )] = false;
  if ( !projekt || projekt->fileName().isEmpty() )
    return w;
  const QString dom = wfKatalogProjektu( projekt );
  int plikow = 0;
  qint64 rozmiar = 0;
  QDirIterator kat( dom, QDir::Dirs | QDir::NoDotAndDotDot );
  while ( kat.hasNext() )
  {
    kat.next();
    if ( kat.fileName().toUpper() != QLatin1String( "ORTO" ) )
      continue;
    QDirIterator it( kat.filePath(), QDir::Files, QDirIterator::Subdirectories );
    while ( it.hasNext() )
    {
      it.next();
      plikow++;
      rozmiar += it.fileInfo().size();
    }
  }
  w[QStringLiteral( "plikow" )] = plikow;
  w[QStringLiteral( "rozmiar" )] = rozmiar;
  w[QStringLiteral( "uzywane" )] = plikow > 0 && wfOrtoUzywane( projekt, dom );
  return w;
}

QVariantMap QfAppInterface::podkladyRastroweProjektu( QgsProject *projekt ) const
{
  QVariantMap w;
  w[QStringLiteral( "plikow" )] = 0;
  w[QStringLiteral( "rozmiar" )] = 0;
  if ( !projekt || projekt->fileName().isEmpty() )
    return w;
  qint64 rozmiar = 0;
  const QStringList pliki = wfPlikiPodkladow( projekt, wfKatalogProjektu( projekt ) );
  for ( const QString &p : pliki )
    rozmiar += QFileInfo( p ).size();
  w[QStringLiteral( "plikow" )] = pliki.size();
  w[QStringLiteral( "rozmiar" )] = rozmiar;
  return w;
}

bool QfAppInterface::kopiaProjektuTrwa() const
{
  return sKopiaTrwa.load();
}

bool QfAppInterface::kopiujProjekt( QgsProject *projekt, const QString &cel, const QStringList &doWyczyszczenia, bool zalaczniki, bool arkuszeOrto, bool podkladyRastrowe )
{
  if ( !projekt || projekt->fileName().isEmpty() )
    return false;
  const QString dom = wfKatalogProjektu( projekt );
  const QString celCzysty = QDir::cleanPath( cel );
  if ( celCzysty == dom || celCzysty.startsWith( dom + QLatin1Char( '/' ) ) || QFileInfo::exists( celCzysty ) )
    return false;

  bool oczekiwane = false;
  if ( !sKopiaTrwa.compare_exchange_strong( oczekiwane, true ) )
    return false;

  // ---- w wątku interfejsu: co wyczyścić (projekt QGIS tylko stąd) ----
  const QMap<QString, WfWarstwaKopii> warstwy = wfWarstwyGpkg( projekt );
  QSet<QString> czyszczone;
  for ( const QString &id : doWyczyszczenia )
    if ( warstwy.contains( id ) && warstwy.value( id ).wewnatrz )
      czyszczone.insert( id );
  if ( !zalaczniki )
  {
    for ( const WfWarstwaKopii &w : warstwy )
      if ( w.wewnatrz && w.tabela.startsWith( QLatin1String( "ZAL_" ), Qt::CaseInsensitive ) )
        czyszczone.insert( w.id );
  }
  // wyczyszczony rodzic -> wyczyszczone dzieci (do skutku: wnuki też)
  const auto relacje = projekt->relationManager()->relations();
  bool zmiana = true;
  while ( zmiana )
  {
    zmiana = false;
    for ( const QgsRelation &r : relacje )
    {
      const QString dziecko = r.referencingLayerId();
      if ( czyszczone.contains( r.referencedLayerId() ) && !czyszczone.contains( dziecko )
           && warstwy.contains( dziecko ) && warstwy.value( dziecko ).wewnatrz )
      {
        czyszczone.insert( dziecko );
        zmiana = true;
      }
    }
  }

  // zadania dla wątku: (plik w kopii, tabela, nazwa) i pola ze ścieżką do NULL
  QList<QStringList> doUsuniecia;
  for ( const QString &id : std::as_const( czyszczone ) )
  {
    const WfWarstwaKopii w = warstwy.value( id );
    doUsuniecia << QStringList { celCzysty + QLatin1Char( '/' ) + QDir( dom ).relativeFilePath( w.plik ), w.tabela, w.nazwa };
  }
  QList<QStringList> doWyzerowania;
  if ( !zalaczniki )
  {
    for ( const WfWarstwaKopii &w : warstwy )
    {
      if ( !w.wewnatrz || czyszczone.contains( w.id ) )
        continue;
      QgsVectorLayer *vl = qobject_cast<QgsVectorLayer *>( projekt->mapLayer( w.id ) );
      if ( !vl )
        continue;
      const QgsFields pola = vl->fields();
      for ( int i = 0; i < pola.count(); ++i )
      {
        // tylko pola z tabeli (nie wirtualne ani z połączeń)
        if ( pola.at( i ).editorWidgetSetup().type() == QLatin1String( "ExternalResource" )
             && vl->dataProvider() && vl->dataProvider()->fields().lookupField( pola.at( i ).name() ) >= 0 )
          doWyzerowania << QStringList { celCzysty + QLatin1Char( '/' ) + QDir( dom ).relativeFilePath( w.plik ), w.tabela, pola.at( i ).name() };
      }
    }
  }
  QSet<QString> pomijane;
  // [WF-KOPIA-ORTO] arkusze na życzenie; gdy korzysta z nich warstwa, a podkłady
  // się kopiuje — razem z podkładami (inaczej warstwa wskaże na oryginał)
  if ( !arkuszeOrto && !( podkladyRastrowe && wfOrtoUzywane( projekt, dom ) ) )
    pomijane << QStringLiteral( "ORTO" );
  // [WF-KOPIA-PODKLADY] kopie zapasowe nie jadą do nowego projektu
  pomijane << QStringLiteral( "KOPIE" );
  QSet<QString> pomijanePliki;
  // inne projekty z tego samego katalogu (i ich podglądy .png) zostają
  const QString nazwaProjektu = QFileInfo( projekt->fileName() ).fileName();
  QStringList inneProjekty;
  for ( const QFileInfo &fi : QDir( dom ).entryInfoList( QStringList() << QStringLiteral( "*.qgz" ) << QStringLiteral( "*.qgs" ), QDir::Files ) )
  {
    if ( fi.fileName() == nazwaProjektu )
      continue;
    pomijanePliki.insert( QDir::cleanPath( fi.absoluteFilePath() ) );
    inneProjekty << fi.fileName();
  }
  // podkłady rastrowe: bez kopiowania — wspólne z oryginałem (ścieżka w projekcie
  // przepięta na plik oryginału po skopiowaniu)
  QStringList wspolne;
  if ( !podkladyRastrowe )
  {
    for ( const QString &p : wfPlikiPodkladow( projekt, dom ) )
    {
      // arkusz z ORTO/ kopiowanego na życzenie zostaje w kopii
      if ( arkuszeOrto && p.startsWith( dom + QStringLiteral( "/ORTO/" ), Qt::CaseInsensitive ) )
        continue;
      pomijanePliki.insert( p );
      wspolne << QDir( dom ).relativeFilePath( p );
    }
  }
  if ( !zalaczniki )
    pomijane << QStringLiteral( "DCIM" );
  if ( !czyszczone.isEmpty() )
    pomijane << QStringLiteral( "RAPORTY" );
  const QString plikProjektu = celCzysty + QLatin1Char( '/' ) + QFileInfo( projekt->fileName() ).fileName();

  QPointer<QfAppInterface> ja( this );
  std::thread( [ja, dom, celCzysty, plikProjektu, doUsuniecia, doWyzerowania, pomijane, pomijanePliki, wspolne, inneProjekty]() {
    QVariantMap w;
    auto postep = [&]( const QString &etap, double ile ) {
      if ( ja )
        QMetaObject::invokeMethod( ja, [ja, etap, ile]() { if ( ja ) emit ja->kopiaProjektuPostep( etap, ile ); }, Qt::QueuedConnection );
    };
    postep( QStringLiteral( "kopiowanie" ), 0 );
    qint64 bajty = 0;
    int plikow = 0;
    QString blad;
    if ( !wfKopiujKatalog( dom, celCzysty, pomijane, bajty, plikow, blad, pomijanePliki ) )
    {
      w[QStringLiteral( "blad" )] = blad;
    }
    else
    {
      QVariantList wyczyszczone;
      QSet<QString> zmienionePliki;
      int krok = 0;
      for ( const QStringList &z : doUsuniecia )
      {
        postep( QStringLiteral( "czyszczenie" ), doUsuniecia.isEmpty() ? 1.0 : double( krok++ ) / doUsuniecia.size() );
        GDALDatasetH ds = GDALOpenEx( z[0].toUtf8().constData(), GDAL_OF_VECTOR | GDAL_OF_UPDATE, nullptr, nullptr, nullptr );
        if ( !ds )
        {
          blad = QStringLiteral( "Nie otworzyłem %1" ).arg( z[0] );
          break;
        }
        const qint64 bylo = wfLiczWiersze( ds, z[1] );
        if ( bylo < 0 )
        {
          // [WF-KOPIA-PODKLADY] warstwa bez tabeli w bazie (zepsuta już w oryginale) — nie ma czego czyścić
          GDALClose( ds );
          continue;
        }
        QString e = wfSql( ds, QStringLiteral( "DELETE FROM " ) + wfCytuj( z[1] ) );
        if ( e.isEmpty() )
          wfSql( ds, QStringLiteral( "DELETE FROM sqlite_sequence WHERE name = '%1'" ).arg( QString( z[1] ).replace( QLatin1Char( '\'' ), QLatin1String( "''" ) ) ) );
        const qint64 zostalo = wfLiczWiersze( ds, z[1] );
        GDALClose( ds );
        if ( !e.isEmpty() || zostalo != 0 )
        {
          blad = QStringLiteral( "Nie wyczyściłem %1: %2" ).arg( z[2], e.isEmpty() ? QStringLiteral( "zostało %1" ).arg( zostalo ) : e );
          break;
        }
        wyczyszczone << QVariantMap { { QStringLiteral( "nazwa" ), z[2] }, { QStringLiteral( "usunieto" ), bylo } };
        zmienionePliki.insert( z[0] );
      }
      int wyzerowane = 0;
      for ( const QStringList &z : doWyzerowania )
      {
        if ( !blad.isEmpty() )
          break;
        GDALDatasetH ds = GDALOpenEx( z[0].toUtf8().constData(), GDAL_OF_VECTOR | GDAL_OF_UPDATE, nullptr, nullptr, nullptr );
        if ( !ds )
          continue;
        if ( wfSql( ds, QStringLiteral( "UPDATE %1 SET %2 = NULL" ).arg( wfCytuj( z[1] ), wfCytuj( z[2] ) ) ).isEmpty() )
          wyzerowane++;
        GDALClose( ds );
        zmienionePliki.insert( z[0] );
      }
      if ( blad.isEmpty() )
      {
        // VACUUM: pusta baza ma być mała, a nie mieć rozmiaru oryginału
        postep( QStringLiteral( "porzadkowanie" ), 0.9 );
        for ( const QString &p : std::as_const( zmienionePliki ) )
        {
          GDALDatasetH ds = GDALOpenEx( p.toUtf8().constData(), GDAL_OF_VECTOR | GDAL_OF_UPDATE, nullptr, nullptr, nullptr );
          if ( ds )
          {
            wfSql( ds, QStringLiteral( "VACUUM" ) );
            GDALClose( ds );
          }
        }
        if ( !QFileInfo::exists( plikProjektu ) )
          blad = QStringLiteral( "W kopii brak pliku projektu" );
        // [WF-KOPIA-PODKLADY] wspólne podkłady: „./orto.gpkg” -> ścieżka pliku w oryginale
        if ( blad.isEmpty() && !wspolne.isEmpty() )
        {
          postep( QStringLiteral( "porzadkowanie" ), 0.95 );
          const QString e = wfPrzepnijPodklady( plikProjektu, dom, wspolne );
          if ( !e.isEmpty() )
            blad = e;
        }
      }
      if ( blad.isEmpty() )
      {
        w[QStringLiteral( "ok" )] = true;
        w[QStringLiteral( "katalog" )] = celCzysty;
        w[QStringLiteral( "plik" )] = plikProjektu;
        w[QStringLiteral( "plikow" )] = plikow;
        w[QStringLiteral( "rozmiar" )] = bajty;
        w[QStringLiteral( "wyczyszczone" )] = wyczyszczone;
        w[QStringLiteral( "wyzerowanePola" )] = wyzerowane;
        w[QStringLiteral( "pominieteKatalogi" )] = QStringList( pomijane.begin(), pomijane.end() );
        w[QStringLiteral( "wspolnePodklady" )] = wspolne;
        w[QStringLiteral( "pominieteProjekty" )] = inneProjekty;
      }
      else
      {
        w[QStringLiteral( "blad" )] = blad;
        w[QStringLiteral( "katalog" )] = celCzysty; // niepełna kopia zostaje do obejrzenia
      }
    }
    qInfo() << "WFG kopia projektu:" << dom << "->" << w;
    sKopiaTrwa.store( false );
    if ( ja )
      QMetaObject::invokeMethod( ja, [ja, w]() { if ( ja ) emit ja->kopiaProjektuGotowa( w ); }, Qt::QueuedConnection );
  } ).detach();
  return true;
}

// ===========================================================================
// WorkFieldGIS 22.10.2026 [WF-PRZENIES-PROJEKT] — jeden projekt między pamięcią
// telefonu a kartą SD. Zasada z terenu: najpierw KOPIA, sprawdzenie md5 każdego
// pliku, a oryginał znika dopiero na wyraźne „tak” — osobnym wywołaniem.
// Nic nie jest nadpisywane: katalog docelowy nie może istnieć.
// ===========================================================================
#include <QCryptographicHash>

namespace
{
  std::atomic<bool> sPrzeniesienieProjektuTrwa { false };

  QByteArray wfMd5Pliku( const QString &sciezka )
  {
    QFile f( sciezka );
    if ( !f.open( QIODevice::ReadOnly ) )
      return QByteArray();
    QCryptographicHash h( QCryptographicHash::Md5 );
    if ( !h.addData( &f ) )
      return QByteArray();
    return h.result().toHex();
  }

  //! Pliki katalogu (ścieżki względne), z ukrytymi; katalogi osobno (także puste).
  void wfSpisKatalogu( const QString &katalog, QStringList &pliki, QStringList &katalogi, qint64 &bajty )
  {
    QDirIterator it( katalog, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden, QDirIterator::Subdirectories );
    const QDir baza( katalog );
    while ( it.hasNext() )
    {
      it.next();
      const QFileInfo fi = it.fileInfo();
      if ( fi.isSymLink() )
        continue;
      if ( fi.isDir() )
        katalogi << baza.relativeFilePath( fi.absoluteFilePath() );
      else
      {
        pliki << baza.relativeFilePath( fi.absoluteFilePath() );
        bajty += fi.size();
      }
    }
    pliki.sort();
    katalogi.sort();
  }
} // namespace

QVariantMap QfAppInterface::przeniesienieProjektuPlan( const QString &katalogProjektu ) const
{
  QVariantMap w;
  w[QStringLiteral( "ok" )] = false;
  const QString sciezka = QDir::cleanPath( katalogProjektu );
  if ( sciezka.isEmpty() || !QFileInfo( sciezka ).isDir() )
  {
    w[QStringLiteral( "blad" )] = QStringLiteral( "Nie ma katalogu projektu." );
    return w;
  }

  // w którym miejscu leży projekt: bezpośredni podkatalog „Imported Projects”
  const QVariantList miejsca = miejscaProjektow();
  QVariantMap skad;
  QString zrodlo;
  for ( const QVariant &v : miejsca )
  {
    const QVariantMap m = v.toMap();
    const QString baza = QDir::cleanPath( m.value( QStringLiteral( "katalog" ) ).toString() );
    if ( sciezka.startsWith( baza + QLatin1Char( '/' ) ) )
    {
      const QString reszta = sciezka.mid( baza.length() + 1 );
      zrodlo = baza + QLatin1Char( '/' ) + reszta.section( QLatin1Char( '/' ), 0, 0 );
      skad = m;
      break;
    }
  }
  if ( zrodlo.isEmpty() )
  {
    w[QStringLiteral( "blad" )] = QStringLiteral( "Ten projekt nie leży w katalogu projektów aplikacji — przenoszenie działa dla projektów z „Imported Projects”." );
    return w;
  }

  QVariantMap dokad;
  for ( const QVariant &v : miejsca )
  {
    const QVariantMap m = v.toMap();
    if ( m.value( QStringLiteral( "rodzaj" ) ) != skad.value( QStringLiteral( "rodzaj" ) ) )
    {
      dokad = m;
      break;
    }
  }
  if ( dokad.isEmpty() )
  {
    w[QStringLiteral( "blad" )] = QStringLiteral( "Nie ma drugiego miejsca — telefon nie widzi karty SD." );
    return w;
  }

  const QString cel = dokad.value( QStringLiteral( "katalog" ) ).toString() + QLatin1Char( '/' ) + QFileInfo( zrodlo ).fileName();
  QStringList pliki, katalogi;
  qint64 bajty = 0;
  wfSpisKatalogu( zrodlo, pliki, katalogi, bajty );
  bool otwartaBaza = false;
  for ( const QString &p : std::as_const( pliki ) )
    if ( p.endsWith( QLatin1String( "-wal" ) ) && QFileInfo( zrodlo + QLatin1Char( '/' ) + p ).size() > 0 )
      otwartaBaza = true;
  const qint64 wolne = QStorageInfo( dokad.value( QStringLiteral( "katalog" ) ).toString() ).bytesAvailable();

  w[QStringLiteral( "zrodlo" )] = zrodlo;
  w[QStringLiteral( "cel" )] = cel;
  w[QStringLiteral( "nazwa" )] = QFileInfo( zrodlo ).fileName();
  w[QStringLiteral( "skad" )] = skad.value( QStringLiteral( "nazwa" ) );
  w[QStringLiteral( "dokad" )] = dokad.value( QStringLiteral( "nazwa" ) );
  w[QStringLiteral( "rodzajCelu" )] = dokad.value( QStringLiteral( "rodzaj" ) );
  w[QStringLiteral( "plikow" )] = pliki.size();
  w[QStringLiteral( "rozmiarMb" )] = double( bajty ) / 1048576.0;
  w[QStringLiteral( "wolneMb" )] = double( wolne ) / 1048576.0;
  w[QStringLiteral( "otwartaBaza" )] = otwartaBaza;

  if ( QFileInfo::exists( cel ) )
    w[QStringLiteral( "blad" )] = QStringLiteral( "W miejscu docelowym jest już katalog „%1”. Nic nie nadpisuję — zmień jego nazwę albo usuń go." ).arg( QFileInfo( zrodlo ).fileName() );
  else if ( wolne < bajty + 200LL * 1048576 )
    w[QStringLiteral( "blad" )] = QStringLiteral( "Za mało miejsca: projekt ma %1 MB, wolne %2 MB (potrzebny zapas 200 MB)." ).arg( bajty / 1048576 ).arg( wolne / 1048576 );
  else
    w[QStringLiteral( "ok" )] = true;
  return w;
}

bool QfAppInterface::przeniesienieProjektuTrwa() const
{
  return sPrzeniesienieProjektuTrwa.load();
}

bool QfAppInterface::przeniesProjekt( const QString &katalogProjektu )
{
  const QVariantMap plan = przeniesienieProjektuPlan( katalogProjektu );
  if ( !plan.value( QStringLiteral( "ok" ) ).toBool() )
    return false;
  bool oczekiwane = false;
  if ( !sPrzeniesienieProjektuTrwa.compare_exchange_strong( oczekiwane, true ) )
    return false;

  const QString zrodlo = plan.value( QStringLiteral( "zrodlo" ) ).toString();
  const QString cel = plan.value( QStringLiteral( "cel" ) ).toString();
  QPointer<QfAppInterface> ja( this );
  std::thread( [ja, zrodlo, cel]() {
    QVariantMap w;
    w[QStringLiteral( "zrodlo" )] = zrodlo;
    w[QStringLiteral( "cel" )] = cel;
    auto postep = [&]( const QString &etap, double ile ) {
      if ( ja )
        QMetaObject::invokeMethod( ja, [ja, etap, ile]() { if ( ja ) emit ja->przeniesienieProjektuPostep( etap, ile ); }, Qt::QueuedConnection );
    };

    QStringList pliki, katalogi;
    qint64 bajty = 0;
    wfSpisKatalogu( zrodlo, pliki, katalogi, bajty );
    QString blad;
    // baza otwarta = zapisy siedzą w dzienniku -wal; kopia byłaby niepełna
    for ( const QString &p : std::as_const( pliki ) )
      if ( p.endsWith( QLatin1String( "-wal" ) ) && QFileInfo( zrodlo + QLatin1Char( '/' ) + p ).size() > 0 )
        blad = QStringLiteral( "Baza %1 jest jeszcze otwarta (niepusty dziennik -wal). Zamknij projekt i spróbuj ponownie." ).arg( p.chopped( 4 ) );

    bool zalozylem = false;
    if ( blad.isEmpty() )
    {
      if ( QFileInfo::exists( cel ) )
        blad = QStringLiteral( "Katalog docelowy już istnieje — nic nie nadpisuję." );
      else if ( !QDir().mkpath( cel ) )
        blad = QStringLiteral( "Nie mogę założyć katalogu %1" ).arg( cel );
      else
        zalozylem = true;
    }
    for ( const QString &k : std::as_const( katalogi ) )
      if ( blad.isEmpty() && !QDir().mkpath( cel + QLatin1Char( '/' ) + k ) )
        blad = QStringLiteral( "Nie mogę założyć katalogu %1" ).arg( k );

    // 1. kopia — QFile::copy odmawia, gdy plik istnieje: niczego nie nadpisze
    qint64 skopiowano = 0;
    for ( const QString &p : std::as_const( pliki ) )
    {
      if ( !blad.isEmpty() )
        break;
      postep( QStringLiteral( "kopiowanie" ), bajty > 0 ? double( skopiowano ) / bajty : 0.0 );
      if ( !QFile::copy( zrodlo + QLatin1Char( '/' ) + p, cel + QLatin1Char( '/' ) + p ) )
        blad = QStringLiteral( "Nie skopiowałem %1" ).arg( p );
      skopiowano += QFileInfo( zrodlo + QLatin1Char( '/' ) + p ).size();
    }

    // 2. sprawdzenie: md5 każdego pliku w oryginale i w kopii
    qint64 sprawdzono = 0;
    for ( const QString &p : std::as_const( pliki ) )
    {
      if ( !blad.isEmpty() )
        break;
      postep( QStringLiteral( "sprawdzanie" ), bajty > 0 ? double( sprawdzono ) / bajty : 0.0 );
      const QByteArray a = wfMd5Pliku( zrodlo + QLatin1Char( '/' ) + p );
      const QByteArray b = wfMd5Pliku( cel + QLatin1Char( '/' ) + p );
      if ( a.isEmpty() || a != b )
        blad = QStringLiteral( "Kopia pliku %1 różni się od oryginału" ).arg( p );
      sprawdzono += QFileInfo( zrodlo + QLatin1Char( '/' ) + p ).size();
    }

    if ( blad.isEmpty() )
    {
      w[QStringLiteral( "ok" )] = true;
      w[QStringLiteral( "plikow" )] = pliki.size();
      w[QStringLiteral( "rozmiarMb" )] = double( bajty ) / 1048576.0;
    }
    else
    {
      w[QStringLiteral( "ok" )] = false;
      w[QStringLiteral( "blad" )] = blad;
      // niepełna kopia jest NASZA (katalog nie istniał przed startem) — sprzątamy ją;
      // oryginał jest nietknięty
      if ( zalozylem )
        QDir( cel ).removeRecursively();
    }
    qInfo() << "WFG przeniesienie projektu:" << zrodlo << "->" << cel << w;
    sPrzeniesienieProjektuTrwa.store( false );
    if ( ja )
      QMetaObject::invokeMethod( ja, [ja, w]() { if ( ja ) emit ja->przeniesienieProjektuGotowe( w ); }, Qt::QueuedConnection );
  } ).detach();
  return true;
}

bool QfAppInterface::usunOryginalPoPrzeniesieniu( const QString &zrodlo, const QString &cel )
{
  const QString z = QDir::cleanPath( zrodlo );
  const QString c = QDir::cleanPath( cel );
  if ( z.isEmpty() || c.isEmpty() || z == c || !QFileInfo( z ).isDir() || !QFileInfo( c ).isDir() )
    return false;
  // tylko bezpośredni podkatalog „Imported Projects” jednego z miejsc — nic więcej nie wolno skasować
  bool wMiejscu = false;
  for ( const QVariant &v : miejscaProjektow() )
  {
    const QString baza = QDir::cleanPath( v.toMap().value( QStringLiteral( "katalog" ) ).toString() );
    if ( QFileInfo( z ).absolutePath() == baza )
      wMiejscu = true;
  }
  if ( !wMiejscu )
    return false;
  // ostatnia kontrola: te same pliki, te same rozmiary (md5 sprawdzone przy kopii)
  QStringList pz, kz, pc, kc;
  qint64 bz = 0, bc = 0;
  wfSpisKatalogu( z, pz, kz, bz );
  wfSpisKatalogu( c, pc, kc, bc );
  if ( pz != pc || bz != bc )
  {
    qWarning() << "WFG przeniesienie projektu: kopia rozni sie od oryginalu - oryginal ZOSTAJE" << z;
    return false;
  }
  for ( const QString &p : std::as_const( pz ) )
    if ( QFileInfo( z + QLatin1Char( '/' ) + p ).size() != QFileInfo( c + QLatin1Char( '/' ) + p ).size() )
      return false;
  const bool ok = QDir( z ).removeRecursively();
  qInfo() << "WFG przeniesienie projektu: oryginal usuniety" << z << ok;
  return ok;
}

// ===========================================================================
// WorkFieldGIS 19.10.2026 [WF-PRZENOSINY] — moving to the new package
// (com.workfieldgis.app). Android does not let a new package read the private
// folder of the old one, so the move has two sides:
//  * old app: przeniesDoNowejAplikacji() COPIES (never moves) its data
//    folder, internal files (plugins) and resource folders, plus a settings
//    dump, into Documents/WorkField/WorkFieldGIS_przeniesienie_<time>/;
//  * new app: the user imports that folder with the standard "Import project
//    (folder)" (Java/SAF copy into "Imported Projects"); dokonczPrzeniesienie()
//    then puts the pieces in place and applies the settings.
// Rule from the field: the original stays. Nothing is overwritten.
// ===========================================================================
#include <QDateTime>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QStandardPaths>
#ifdef Q_OS_ANDROID
#include "qfield_android.h"
#endif

namespace
{
  const char *const WF_PAKIET_STARY = "ch.opengis.qfield_home";
  const char *const WF_PRZENIESIENIE_ZNACZNIK = "PRZENIESIENIE.json";

  qint64 wfRozmiarKatalogu( const QString &katalog, const QSet<QString> &pomijane )
  {
    qint64 suma = 0;
    QDirIterator it( katalog, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden );
    while ( it.hasNext() )
    {
      it.next();
      const QFileInfo fi = it.fileInfo();
      if ( fi.isDir() )
      {
        if ( !pomijane.contains( fi.fileName() ) && !fi.isSymLink() )
          suma += wfRozmiarKatalogu( fi.absoluteFilePath(), pomijane );
      }
      else
        suma += fi.size();
    }
    return suma;
  }

  // [WF-PRZENOSINY-RASTRY] Raster basemaps can be downloaded again; field data cannot.
  // A file counts as a raster: by extension, or a GeoPackage over 20 MB that GDAL
  // opens as raster and that has NO vector layers (a mixed file stays — data first).
  bool wfJestRastrem( const QFileInfo &fi )
  {
    const QString ext = fi.suffix().toLower();
    static const QSet<QString> rastry { QStringLiteral( "tif" ), QStringLiteral( "tiff" ), QStringLiteral( "jp2" ), QStringLiteral( "ecw" ), QStringLiteral( "mbtiles" ), QStringLiteral( "sid" ) };
    if ( rastry.contains( ext ) )
      return true;
    if ( ext != QLatin1String( "gpkg" ) || fi.size() < 20LL * 1024 * 1024 )
      return false;
    const QByteArray sciezka = fi.absoluteFilePath().toUtf8();
    GDALDatasetH r = GDALOpenEx( sciezka.constData(), GDAL_OF_RASTER | GDAL_OF_READONLY, nullptr, nullptr, nullptr );
    if ( !r )
      return false;
    GDALClose( r );
    GDALDatasetH v = GDALOpenEx( sciezka.constData(), GDAL_OF_VECTOR | GDAL_OF_READONLY, nullptr, nullptr, nullptr );
    const bool wektory = v && GDALDatasetGetLayerCount( v ) > 0;
    if ( v )
      GDALClose( v );
    return !wektory;
  }

  qint64 wfRozmiarRastrow( const QString &katalog )
  {
    qint64 suma = 0;
    QDirIterator it( katalog, QDir::Files | QDir::Hidden, QDirIterator::Subdirectories );
    while ( it.hasNext() )
    {
      it.next();
      if ( wfJestRastrem( it.fileInfo() ) )
        suma += it.fileInfo().size();
    }
    return suma;
  }

  //! Copies everything (also .przed_* backups — this is a move of all data,
  //! not a clean copy). Only -shm is skipped (SQLite rebuilds it).
  bool wfKopiujWszystko( const QString &zrodlo, const QString &cel, const QSet<QString> &pomijane,
                         qint64 &bajty, int &plikow, QString &blad, const std::function<void()> &tik,
                         const std::function<bool( const QFileInfo & )> &pomin = {} )
  {
    if ( !QDir().mkpath( cel ) )
    {
      blad = QStringLiteral( "Nie mogę założyć katalogu %1" ).arg( cel );
      return false;
    }
    QDirIterator it( zrodlo, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden );
    while ( it.hasNext() )
    {
      it.next();
      const QFileInfo fi = it.fileInfo();
      const QString docel = cel + QLatin1Char( '/' ) + fi.fileName();
      if ( fi.isDir() )
      {
        if ( pomijane.contains( fi.fileName() ) || fi.isSymLink() )
          continue;
        if ( !wfKopiujWszystko( fi.absoluteFilePath(), docel, pomijane, bajty, plikow, blad, tik, pomin ) )
          return false;
      }
      else
      {
        if ( fi.fileName().endsWith( QLatin1String( "-shm" ) ) )
          continue;
        if ( pomin && pomin( fi ) )
          continue;
        if ( !QFile::copy( fi.absoluteFilePath(), docel ) )
        {
          blad = QStringLiteral( "Nie skopiowałem %1" ).arg( fi.absoluteFilePath() );
          return false;
        }
        bajty += fi.size();
        plikow++;
        tik();
      }
    }
    return true;
  }

  //! Merge without overwriting: what is missing is moved (rename, same disk)
  //! or copied; what already exists stays and is counted as skipped.
  void wfScalBezNadpisywania( const QString &zrodlo, const QString &cel, int &przeniesione, int &pominiete )
  {
    QDir().mkpath( cel );
    QDirIterator it( zrodlo, QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden );
    while ( it.hasNext() )
    {
      it.next();
      const QFileInfo fi = it.fileInfo();
      const QString docel = cel + QLatin1Char( '/' ) + fi.fileName();
      if ( !QFileInfo::exists( docel ) )
      {
        if ( QDir().rename( fi.absoluteFilePath(), docel ) )
        {
          przeniesione++;
          continue;
        }
        if ( fi.isFile() && QFile::copy( fi.absoluteFilePath(), docel ) )
        {
          przeniesione++;
          continue;
        }
      }
      if ( fi.isDir() && QFileInfo( docel ).isDir() )
        wfScalBezNadpisywania( fi.absoluteFilePath(), docel, przeniesione, pominiete );
      else
        pominiete++;
    }
  }

  int wfPlikowWKatalogu( const QString &katalog )
  {
    int n = 0;
    QDirIterator it( katalog, QDir::Files | QDir::Hidden, QDirIterator::Subdirectories );
    while ( it.hasNext() )
    {
      it.next();
      n++;
    }
    return n;
  }

  QString wfKatalogDokumentow()
  {
#ifdef Q_OS_ANDROID
    return QStringLiteral( "/storage/emulated/0/Documents/WorkField" );
#else
    return QDir::homePath() + QStringLiteral( "/WorkField" );
#endif
  }

  QString wfKatalogDanych()
  {
    QString root = QfPlatformUtilities::instance()->applicationDirectory();
    while ( root.endsWith( QLatin1Char( '/' ) ) )
      root.chop( 1 );
    return root;
  }
} // namespace

static std::atomic<bool> sPrzenosinyTrwaja { false };

QString QfAppInterface::nazwaPakietu() const
{
#ifdef Q_OS_ANDROID
  return QStringLiteral( APP_PACKAGE_ID );
#else
  return QString();
#endif
}

bool QfAppInterface::jestStaryPakiet() const
{
  return nazwaPakietu() == QLatin1String( WF_PAKIET_STARY );
}

QVariantMap QfAppInterface::przeniesieniePodsumowanie() const
{
  QVariantMap w;
  const QString dane = wfKatalogDanych();
  const QString wewn = QStandardPaths::writableLocation( QStandardPaths::AppDataLocation );
  const QSet<QString> pomijane { QStringLiteral( "share" ), QStringLiteral( "cache" ), QStringLiteral( ".cache" ), QStringLiteral( "qmlcache" ) };
  // [WF-PRZENOSINY-RASTRY] logs never travel (on Piotr's phone 388 MB)
  qint64 rozmiar = wfRozmiarKatalogu( dane, { QStringLiteral( "logs" ) } );
  qint64 rastry = wfRozmiarRastrow( dane );
  for ( const QString &z : QfPlatformUtilities::instance()->appDataDirs() )
  {
    const QString c = QDir::cleanPath( z );
    if ( !c.startsWith( dane + QLatin1Char( '/' ) ) && c != dane && QDir( c ).exists() )
    {
      rozmiar += wfRozmiarKatalogu( c, {} );
      rastry += wfRozmiarRastrow( c );
    }
  }
  w[QStringLiteral( "rozmiarRastrow" )] = rastry;
  if ( !wewn.isEmpty() && !QDir::cleanPath( wewn ).startsWith( dane ) )
    rozmiar += wfRozmiarKatalogu( wewn, pomijane );
  w[QStringLiteral( "dane" )] = dane;
  w[QStringLiteral( "rozmiar" )] = rozmiar;
  w[QStringLiteral( "projektow" )] = QDir( dane + QStringLiteral( "/Imported Projects" ) ).entryList( QDir::Dirs | QDir::NoDotAndDotDot ).size();
  const QString docs = wfKatalogDokumentow();
  QDir().mkpath( docs );
  const QStorageInfo info( docs );
  w[QStringLiteral( "wolne" )] = info.isValid() ? info.bytesAvailable() : qint64( -1 );
  w[QStringLiteral( "cel" )] = docs;
  return w;
}

bool QfAppInterface::przeniesDoNowejAplikacji( bool pominRastry )
{
  bool oczekiwane = false;
  if ( !sPrzenosinyTrwaja.compare_exchange_strong( oczekiwane, true ) )
    return false;

  // ---- in the UI thread: sources and the settings dump (QSettings lives here)
  const QString dane = wfKatalogDanych();
  const QString wewn = QDir::cleanPath( QStandardPaths::writableLocation( QStandardPaths::AppDataLocation ) );
  QStringList zasoby;
  for ( const QString &z : QfPlatformUtilities::instance()->appDataDirs() )
  {
    const QString c = QDir::cleanPath( z );
    if ( !c.startsWith( dane + QLatin1Char( '/' ) ) && c != dane && QDir( c ).exists() )
      zasoby << c;
  }
  QJsonObject ustawienia;
  {
    QSettings s;
    const QStringList klucze = s.allKeys();
    for ( const QString &k : klucze )
    {
      const QVariant v = s.value( k );
      const QJsonValue j = QJsonValue::fromVariant( v );
      ustawienia.insert( k, j.isNull() && v.isValid() ? QJsonValue( v.toString() ) : j );
    }
  }
  const QString nazwa = QStringLiteral( "WorkFieldGIS_przeniesienie_" ) + QDateTime::currentDateTime().toString( QStringLiteral( "yyyy-MM-dd_HHmm" ) );
  const QString cel = wfKatalogDokumentow() + QLatin1Char( '/' ) + nazwa;
  const QString pakiet = nazwaPakietu();
  const QString wersja = QCoreApplication::applicationVersion();

  QPointer<QfAppInterface> ja( this );
  std::thread( [ja, dane, wewn, zasoby, ustawienia, cel, nazwa, pakiet, wersja, pominRastry]() {
    // [WF-PRZENOSINY-RASTRY] skipped rasters are listed in PRZENIESIENIE.json
    QStringList pominieteRastry;
    qint64 bajtyPominiete = 0;
    const std::function<bool( const QFileInfo & )> pomin = [&]( const QFileInfo &fi ) {
      if ( !pominRastry || !wfJestRastrem( fi ) )
        return false;
      pominieteRastry << fi.absoluteFilePath();
      bajtyPominiete += fi.size();
      return true;
    };
    QVariantMap w;
    qint64 bajty = 0;
    int plikow = 0;
    QString blad;
    auto tik = [&]() {
      if ( plikow % 25 == 0 && ja )
      {
        const int p = plikow;
        QMetaObject::invokeMethod( ja, [ja, p]() { if ( ja ) emit ja->przeniesieniePostep( QStringLiteral( "kopiowanie" ), p ); }, Qt::QueuedConnection );
      }
    };
    if ( QFileInfo::exists( cel ) )
      blad = QStringLiteral( "Folder %1 już istnieje" ).arg( cel );
    if ( blad.isEmpty() )
      wfKopiujWszystko( dane, cel + QStringLiteral( "/dane" ), { QStringLiteral( "logs" ) }, bajty, plikow, blad, tik, pomin );
    if ( blad.isEmpty() && !wewn.isEmpty() && !wewn.startsWith( dane ) )
      wfKopiujWszystko( wewn, cel + QStringLiteral( "/wewnetrzne" ),
                        { QStringLiteral( "share" ), QStringLiteral( "cache" ), QStringLiteral( ".cache" ), QStringLiteral( "qmlcache" ) },
                        bajty, plikow, blad, tik );
    for ( int i = 0; blad.isEmpty() && i < zasoby.size(); ++i )
      wfKopiujWszystko( zasoby[i], cel + QStringLiteral( "/zasoby_%1" ).arg( i ), {}, bajty, plikow, blad, tik, pomin );
    if ( blad.isEmpty() )
    {
      QFile f( cel + QStringLiteral( "/ustawienia.json" ) );
      if ( f.open( QIODevice::WriteOnly ) )
        f.write( QJsonDocument( ustawienia ).toJson() );
      else
        blad = QStringLiteral( "Nie zapisałem ustawień" );
    }
    if ( blad.isEmpty() )
    {
      // marker last: only a complete copy can be finished on the other side
      QJsonObject m;
      m.insert( QStringLiteral( "pakiet" ), pakiet );
      m.insert( QStringLiteral( "wersja" ), wersja );
      m.insert( QStringLiteral( "czas" ), QDateTime::currentDateTime().toString( Qt::ISODate ) );
      m.insert( QStringLiteral( "plikow" ), plikow );
      m.insert( QStringLiteral( "rozmiar" ), static_cast<double>( bajty ) );
      m.insert( QStringLiteral( "dane" ), dane );
      m.insert( QStringLiteral( "pominieteRastry" ), QJsonArray::fromStringList( pominieteRastry ) );
      m.insert( QStringLiteral( "rozmiarPominietych" ), static_cast<double>( bajtyPominiete ) );
      QFile f( cel + QLatin1Char( '/' ) + QLatin1String( WF_PRZENIESIENIE_ZNACZNIK ) );
      if ( !f.open( QIODevice::WriteOnly ) || f.write( QJsonDocument( m ).toJson() ) <= 0 )
        blad = QStringLiteral( "Nie zapisałem znacznika przenosin" );
    }
    if ( blad.isEmpty() )
    {
      w[QStringLiteral( "ok" )] = true;
      w[QStringLiteral( "katalog" )] = cel;
      w[QStringLiteral( "nazwa" )] = nazwa;
      w[QStringLiteral( "pominietoRastrow" )] = pominieteRastry.size();
      w[QStringLiteral( "rozmiarPominietych" )] = bajtyPominiete;
      w[QStringLiteral( "plikow" )] = plikow;
      w[QStringLiteral( "rozmiar" )] = bajty;
    }
    else
    {
      w[QStringLiteral( "blad" )] = blad;
      w[QStringLiteral( "katalog" )] = cel; // incomplete copy stays to look at; no marker
    }
    qInfo() << "WFG przenosiny:" << w;
    sPrzenosinyTrwaja.store( false );
    if ( ja )
      QMetaObject::invokeMethod( ja, [ja, w]() { if ( ja ) emit ja->przeniesienieGotowe( w ); }, Qt::QueuedConnection );
  } ).detach();
  return true;
}

QVariantMap QfAppInterface::przeniesienieDoDokonczenia() const
{
  QVariantMap w;
  const QString baza = wfKatalogDanych() + QStringLiteral( "/Imported Projects" );
  const QStringList kandydaci = QDir( baza ).entryList( QStringList() << QStringLiteral( "WorkFieldGIS_przeniesienie*" ), QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name );
  for ( const QString &k : kandydaci )
  {
    const QString znacznik = baza + QLatin1Char( '/' ) + k + QLatin1Char( '/' ) + QLatin1String( WF_PRZENIESIENIE_ZNACZNIK );
    QFile f( znacznik );
    if ( !f.open( QIODevice::ReadOnly ) )
      continue;
    const QJsonObject m = QJsonDocument::fromJson( f.readAll() ).object();
    w = m.toVariantMap();
    w[QStringLiteral( "jest" )] = true;
    w[QStringLiteral( "katalog" )] = baza + QLatin1Char( '/' ) + k;
    w[QStringLiteral( "projektow" )] = QDir( baza + QLatin1Char( '/' ) + k + QStringLiteral( "/dane/Imported Projects" ) ).entryList( QDir::Dirs | QDir::NoDotAndDotDot ).size();
    return w;
  }
  w[QStringLiteral( "jest" )] = false;
  return w;
}

QVariantMap QfAppInterface::dokonczPrzeniesienie()
{
  QVariantMap w;
  const QVariantMap p = przeniesienieDoDokonczenia();
  if ( !p.value( QStringLiteral( "jest" ) ).toBool() )
  {
    w[QStringLiteral( "blad" )] = QStringLiteral( "Brak folderu przenosin" );
    return w;
  }
  const QString zrodlo = p.value( QStringLiteral( "katalog" ) ).toString();
  const QString dane = wfKatalogDanych();
  const QString staryPakiet = p.value( QStringLiteral( "pakiet" ) ).toString();
  const QString nowyPakiet = nazwaPakietu();

  // 1. projects: next to the existing ones; a name clash gets "(przeniesiony)"
  int projektow = 0;
  QStringList zmienioneNazwy;
  const QString projZrodlo = zrodlo + QStringLiteral( "/dane/Imported Projects" );
  const QString projCel = dane + QStringLiteral( "/Imported Projects" );
  QDir().mkpath( projCel );
  for ( const QString &n : QDir( projZrodlo ).entryList( QDir::Dirs | QDir::NoDotAndDotDot ) )
  {
    if ( n.startsWith( QLatin1String( "WorkFieldGIS_przeniesienie" ) ) )
      continue;
    QString docel = projCel + QLatin1Char( '/' ) + n;
    for ( int i = 1; QFileInfo::exists( docel ); ++i )
      docel = projCel + QLatin1Char( '/' ) + n + ( i == 1 ? QStringLiteral( " (przeniesiony)" ) : QStringLiteral( " (przeniesiony %1)" ).arg( i ) );
    if ( QDir().rename( projZrodlo + QLatin1Char( '/' ) + n, docel ) )
    {
      projektow++;
      if ( !docel.endsWith( QLatin1Char( '/' ) + n ) )
        zmienioneNazwy << QFileInfo( docel ).fileName();
    }
  }
  // 2. the rest of the data folder, internal files (plugins), resources — merged without overwriting
  int przeniesione = 0, pominiete = 0;
  for ( const QString &n : QDir( zrodlo + QStringLiteral( "/dane" ) ).entryList( QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot | QDir::Hidden ) )
  {
    if ( n == QLatin1String( "Imported Projects" ) )
      continue;
    const QString z = zrodlo + QStringLiteral( "/dane/" ) + n;
    const QString c = dane + QLatin1Char( '/' ) + n;
    if ( QFileInfo( z ).isDir() )
      wfScalBezNadpisywania( z, c, przeniesione, pominiete );
    else if ( !QFileInfo::exists( c ) && QDir().rename( z, c ) )
      przeniesione++;
    else
      pominiete++;
  }
  const QString wewn = QStandardPaths::writableLocation( QStandardPaths::AppDataLocation );
  if ( QDir( zrodlo + QStringLiteral( "/wewnetrzne" ) ).exists() && !wewn.isEmpty() )
    wfScalBezNadpisywania( zrodlo + QStringLiteral( "/wewnetrzne" ), wewn, przeniesione, pominiete );
  const QStringList zasoby = QfPlatformUtilities::instance()->appDataDirs();
  for ( const QString &n : QDir( zrodlo ).entryList( QStringList() << QStringLiteral( "zasoby_*" ), QDir::Dirs ) )
    if ( !zasoby.isEmpty() )
      wfScalBezNadpisywania( zrodlo + QLatin1Char( '/' ) + n, zasoby.first(), przeniesione, pominiete );

  // 3. settings: the old package name in paths becomes the new one
  int ustawien = 0;
  QFile fu( zrodlo + QStringLiteral( "/ustawienia.json" ) );
  if ( fu.open( QIODevice::ReadOnly ) )
  {
    const QJsonObject u = QJsonDocument::fromJson( fu.readAll() ).object();
    QSettings s;
    for ( auto it = u.constBegin(); it != u.constEnd(); ++it )
    {
      QVariant v = it.value().toVariant();
      if ( v.typeId() == QMetaType::QString && !staryPakiet.isEmpty() && !nowyPakiet.isEmpty() )
        v = v.toString().replace( staryPakiet, nowyPakiet );
      s.setValue( it.key(), v );
      ustawien++;
    }
    s.sync();
  }

  // 4. the import folder: removed only when nothing is left in it; otherwise
  //    the marker is renamed so the move is not offered again
  const int zostalo = wfPlikowWKatalogu( zrodlo ) - ( QFileInfo::exists( zrodlo + QLatin1Char( '/' ) + QLatin1String( WF_PRZENIESIENIE_ZNACZNIK ) ) ? 1 : 0 )
                      - ( QFileInfo::exists( zrodlo + QStringLiteral( "/ustawienia.json" ) ) ? 1 : 0 );
  if ( zostalo <= 0 )
    QDir( zrodlo ).removeRecursively();
  else
    QFile::rename( zrodlo + QLatin1Char( '/' ) + QLatin1String( WF_PRZENIESIENIE_ZNACZNIK ), zrodlo + QStringLiteral( "/PRZENIESIENIE_zrobione.json" ) );

  w[QStringLiteral( "ok" )] = true;
  w[QStringLiteral( "projektow" )] = projektow;
  w[QStringLiteral( "zmienioneNazwy" )] = zmienioneNazwy;
  w[QStringLiteral( "przeniesione" )] = przeniesione;
  w[QStringLiteral( "pominiete" )] = pominiete;
  w[QStringLiteral( "ustawien" )] = ustawien;
  w[QStringLiteral( "zostalo" )] = zostalo;
  w[QStringLiteral( "katalog" )] = zrodlo;
  qInfo() << "WFG przenosiny dokonczone:" << w;
  return w;
}
