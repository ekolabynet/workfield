/***************************************************************************
  layerutils.cpp - LayerUtils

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

#include "featureidentity.h" // [WF-DUPLICATE-IDENTITY]
#include "journalutils.h"    // [WF-JOURNAL]
#include "qflayerutils.h"

#include <cpl_conv.h>
#include <gdal.h> // [WF-NEW-LAYER]
#include <qgstextformat.h>
#include <qgsvectorlayereditbuffer.h>
#include <QDomDocument>
#include <QUrlQuery>
#include <qgsblockingnetworkrequest.h>
#include <qgsdatasourceuri.h>
#include <qgscoordinatetransform.h>
#include <qgsdefaultvalue.h>
#include <qgseditorwidgetsetup.h>
#include <qgspropertycollection.h>
#include <qgsproviderregistry.h>
#include <qgsprovidersublayerdetails.h>
#include <qgsfillsymbollayer.h>
#include <qgslinesymbollayer.h>
#include <qgsmarkersymbollayer.h>
#include <qgssymbollayer.h>
#include <qgsfillsymbol.h>
#include <qgslinesymbol.h>
#include <qgsmarkersymbol.h>
#include <qgscategorizedsymbolrenderer.h>
#include <qgsclassificationquantile.h>
#include <QRandomGenerator>
#include <cmath>
#include <qgsproperty.h>
#include <qgsrendercontext.h>
#include <qgscolorramp.h>
#include <qgscolorrampimpl.h> // [WF-RAMPS] QgsColorBrewerColorRamp, QgsGradientColorRamp, QgsPresetSchemeColorRamp
#include <qgsstyle.h>
#include <qgsgraduatedsymbolrenderer.h>
#include <qgssinglesymbolrenderer.h>
#include <qgssymbol.h>

#include <QQmlEngine>
#include <QScopeGuard>
#include <qgsfillsymbol.h>
#include <qgsfillsymbollayer.h>
#include <qgshuesaturationfilter.h>
#include <qgsjsonutils.h>
#include <qgslabelobstaclesettings.h>
#include <qgslayoutatlas.h>
#include <qgslayoutmanager.h>
#include <qgslinesymbol.h>
#include <qgslinesymbollayer.h>
#include <qgsmaplayerelevationproperties.h>
#include <qgsmarkersymbol.h>
#include <qgsmarkersymbollayer.h>
#include <qgsmemoryproviderutils.h>
#include <qgsmessagelog.h>
#include <qgspallabeling.h>
#include <qgsprintlayout.h>
#include <qgsproject.h>
#include <qgsrelationmanager.h> // [WF-CASCADE-COMMIT]
#include <qgsprojectstylesettings.h>
#include <qgsrasterlayer.h>
#include <qgsrasterlayerelevationproperties.h>
#include <qgssinglesymbolrenderer.h>
#include <qgsstringutils.h>
#include <qgsvariantutils.h> // [WF-KNOWN-VALUES]
#include <qgssymbol.h>
#include <qgssymbollayer.h>
#include <qgstextbuffersettings.h>
#include <qgsvectorfilewriter.h>
#include <qgsvectorlayer.h>
#include <qgsvectorlayerlabeling.h>
#include <qgsvectorlayerutils.h>
#include <qgswkbtypes.h>

QfLayerUtils::QfLayerUtils( QObject *parent )
  : QObject( parent )
{
}

void QfLayerUtils::setDefaultRenderer( QgsVectorLayer *layer, QgsProject *project, const QString &attachmentField, const QString &colorField )
{
  if ( !layer )
    return;

  bool hasSymbol = true;
  Qgis::SymbolType symbolType = Qgis::SymbolType::Marker;
  switch ( layer->geometryType() )
  {
    case Qgis::GeometryType::Point:
      symbolType = Qgis::SymbolType::Marker;
      break;
    case Qgis::GeometryType::Line:
      symbolType = Qgis::SymbolType::Line;
      break;
    case Qgis::GeometryType::Polygon:
      symbolType = Qgis::SymbolType::Fill;
      break;
    case Qgis::GeometryType::Unknown:
    case Qgis::GeometryType::Null:
    default:
      hasSymbol = false;
      break;
  }

  if ( !hasSymbol )
  {
    return;
  }

  std::unique_ptr<QgsSymbol> symbol;
  if ( project )
  {
#if _QGIS_VERSION_INT >= 40300
    symbol = project->styleSettings()->defaultSymbol( symbolType );
#else
    symbol.reset( project->styleSettings()->defaultSymbol( symbolType ) );
#endif
  }

  if ( !symbol )
  {
    symbol.reset( QfLayerUtils::defaultSymbol( layer, attachmentField, colorField ) );
  }

  QgsSingleSymbolRenderer *renderer = new QgsSingleSymbolRenderer( symbol.release() );
  layer->setRenderer( renderer );
}

QgsSymbol *QfLayerUtils::defaultSymbol( QgsVectorLayer *layer, const QString &attachmentField, const QString &colorField )
{
  QgsSymbol *symbol = nullptr;

  if ( !layer )
  {
    return symbol;
  }

  QgsSymbolLayerList symbolLayers;
  switch ( layer->geometryType() )
  {
    case Qgis::GeometryType::Point:
    {
      if ( !attachmentField.isEmpty() )
      {
        QgsSymbolLayerList subSymbolLayers;
        QgsRasterMarkerSymbolLayer *rasterMarkerSymbolLayer = new QgsRasterMarkerSymbolLayer( QString(), 2.6, 0.0 );
        rasterMarkerSymbolLayer->setSize( 6.0 );
        rasterMarkerSymbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::Size, QgsProperty::fromExpression( QStringLiteral( "scale_linear( @map_scale, 1000, 5000, @value * 5.5, @value )" ), true ) );
        rasterMarkerSymbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::Name, QgsProperty::fromExpression( QStringLiteral( "with_variable('attachment', %1, if(@map_scale < 5000, @project_folder || '/' || @attachment, ''))" ).arg( attachmentField ), true ) );
        subSymbolLayers << rasterMarkerSymbolLayer;

        QgsCentroidFillSymbolLayer *centroidFillSymbolLayer = new QgsCentroidFillSymbolLayer();
        centroidFillSymbolLayer->setClipPoints( true );
        centroidFillSymbolLayer->setSubSymbol( new QgsMarkerSymbol( subSymbolLayers ) );
        subSymbolLayers.clear();
        subSymbolLayers << centroidFillSymbolLayer;

        QgsFilledMarkerSymbolLayer *fillSymbolLayer = new QgsFilledMarkerSymbolLayer( Qgis::MarkerShape::Circle, 2.6, 0.0 );
        fillSymbolLayer->setSize( 2.4 );
        if ( !colorField.isEmpty() )
        {
          fillSymbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::StrokeColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', \"%1\", @value)" ).arg( colorField ), true ) );
        }
        fillSymbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::Size, QgsProperty::fromExpression( QStringLiteral( "with_variable('attachment', %1, if(@map_scale < 5000 and @attachment is not null and @attachment != '', scale_linear( @map_scale, 1000, 5000, @value * 5.5, @value ), @value))" ).arg( attachmentField ), true ) );
        fillSymbolLayer->setSubSymbol( new QgsFillSymbol( subSymbolLayers ) );
        symbolLayers << fillSymbolLayer;

        QgsSimpleMarkerSymbolLayer *symbolLayer = new QgsSimpleMarkerSymbolLayer( Qgis::MarkerShape::Circle, 2.6, 0.0, DEFAULT_SCALE_METHOD, QColor( 55, 126, 184, 100 ), QColor( 55, 126, 184 ) );
        symbolLayer->setSize( 2.4 );
        symbolLayer->setStrokeWidth( 0.6 );
        if ( !colorField.isEmpty() )
        {
          symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::FillColor, QgsProperty::fromExpression( QStringLiteral( "with_variable('attachment', %1, if(@map_scale < 5000 and @attachment is not null and @attachment != '', '255,0,0,0', if(\"%2\" is not null and \"%2\" != '', set_color_part(\"%2\", 'alpha', 100), @value)))" ).arg( attachmentField, colorField ), true ) );
          symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::StrokeColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', \"%1\", @value)" ).arg( colorField ), true ) );
        }
        else
        {
          symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::FillColor, QgsProperty::fromExpression( QStringLiteral( "with_variable('attachment', %1, if(@map_scale < 5000 and @attachment is not null and @attachment != '', '255,0,0,0', @value)))" ).arg( attachmentField ), true ) );
        }
        symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::Size, QgsProperty::fromExpression( QStringLiteral( "with_variable('attachment', %1, if(@map_scale < 5000 and @attachment is not null and @attachment != '', scale_linear( @map_scale, 1000, 5000, @value * 5.5, @value ), @value))" ).arg( attachmentField ), true ) );
        symbolLayers << symbolLayer;
      }
      else
      {
        QgsSimpleMarkerSymbolLayer *symbolLayer = new QgsSimpleMarkerSymbolLayer( Qgis::MarkerShape::Circle, 2.6, 0.0, DEFAULT_SCALE_METHOD, QColor( 55, 126, 184, 100 ), QColor( 55, 126, 184 ) );
        symbolLayer->setStrokeWidth( 0.6 );
        if ( !colorField.isEmpty() )
        {
          symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::FillColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', set_color_part(\"%1\", 'alpha', 100), @value)" ).arg( colorField ), true ) );
        }
        symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::StrokeColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', \"%1\", @value)" ).arg( colorField ), true ) );
        symbolLayers << symbolLayer;
      }
      symbol = new QgsMarkerSymbol( symbolLayers );
      break;
    }

    case Qgis::GeometryType::Line:
    {
      QgsSimpleLineSymbolLayer *symbolLayer = new QgsSimpleLineSymbolLayer( QColor( 55, 126, 184 ), 0.6 ); // cppcheck-suppress constVariablePointer
      if ( !colorField.isEmpty() )
      {
        symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::StrokeColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', \"%1\", @value)" ).arg( colorField ), true ) );
      }
      symbolLayers << symbolLayer;
      symbol = new QgsLineSymbol( symbolLayers );
      break;
    }

    case Qgis::GeometryType::Polygon:
    {
      QgsSimpleFillSymbolLayer *symbolLayer = new QgsSimpleFillSymbolLayer( QColor( 55, 126, 184, 100 ), DEFAULT_SIMPLEFILL_STYLE, QColor( 55, 126, 184 ), DEFAULT_SIMPLEFILL_BORDERSTYLE, 0.6 ); // cppcheck-suppress constVariablePointer
      if ( !colorField.isEmpty() )
      {
        symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::FillColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', set_color_part(\"%1\", 'alpha', 100), @value)" ).arg( colorField ), true ) );
        symbolLayer->setDataDefinedProperty( QgsSymbolLayer::Property::StrokeColor, QgsProperty::fromExpression( QStringLiteral( "if(\"%1\" is not null and \"%1\" != '', \"%1\", @value)" ).arg( colorField ), true ) );
      }
      symbolLayers << symbolLayer;
      symbol = new QgsFillSymbol( symbolLayers );
      break;
    }

    case Qgis::GeometryType::Unknown:
    case Qgis::GeometryType::Null:
      break;
  }
  return symbol;
}

void QfLayerUtils::setDefaultLabeling( QgsVectorLayer *layer, QgsProject *project )
{
  QgsTextFormat textFormat = project ? project->styleSettings()->defaultTextFormat() : QgsTextFormat();
  textFormat.setSize( 8 );
  textFormat.setSizeUnit( Qgis::RenderUnit::Points );
  textFormat.buffer().setEnabled( true );
  textFormat.buffer().setSize( 0.5 );
  textFormat.buffer().setSizeUnit( Qgis::RenderUnit::Millimeters );
  textFormat.buffer().setColor( QColor( 255, 255, 255, 150 ) );
  QgsAbstractVectorLayerLabeling *labeling = QfLayerUtils::defaultLabeling( layer, textFormat );
  if ( labeling )
  {
    layer->setLabeling( labeling );
    layer->setLabelsEnabled( layer->geometryType() == Qgis::GeometryType::Point );
  }
}

QgsAbstractVectorLayerLabeling *QfLayerUtils::defaultLabeling( QgsVectorLayer *layer, QgsTextFormat textFormat )
{
  QgsAbstractVectorLayerLabeling *labeling = nullptr;

  if ( !layer )
  {
    return labeling;
  }

  bool foundFriendlyIdentifier = true;
  QString fieldName = QgsVectorLayerUtils::guessFriendlyIdentifierField( layer->fields(), &foundFriendlyIdentifier );
  if ( !foundFriendlyIdentifier )
  {
    return labeling;
  }

  QgsPalLayerSettings settings;
  settings.fieldName = fieldName;
  settings.obstacleSettings().setIsObstacle( true );
  switch ( layer->geometryType() )
  {
    case Qgis::GeometryType::Point:
    {
      settings.placement = Qgis::LabelPlacement::OrderedPositionsAroundPoint;
      settings.offsetType = Qgis::LabelOffsetType::FromSymbolBounds;
      break;
    }

    case Qgis::GeometryType::Line:
    {
      settings.placement = Qgis::LabelPlacement::Curved;
      break;
    }

    case Qgis::GeometryType::Polygon:
    {
      settings.placement = Qgis::LabelPlacement::AroundPoint;
      settings.obstacleSettings().setType( QgsLabelObstacleSettings::ObstacleType::PolygonBoundary );
      break;
    }

    case Qgis::GeometryType::Unknown:
    case Qgis::GeometryType::Null:
      break;
  }

  if ( !textFormat.isValid() )
  {
    textFormat.setSize( 9 );
    textFormat.setSizeUnit( Qgis::RenderUnit::Points );
    textFormat.setColor( QColor( 0, 0, 0 ) );

    QgsTextBufferSettings bufferSettings;
    bufferSettings.setEnabled( true );
    bufferSettings.setColor( QColor( 255, 255, 255 ) );
    bufferSettings.setSize( 1 );
    bufferSettings.setSizeUnit( Qgis::RenderUnit::Millimeters );
    textFormat.setBuffer( bufferSettings );
  }
  settings.setFormat( textFormat );

  labeling = new QgsVectorLayerSimpleLabeling( settings );

  return labeling;
}

QgsRasterLayer *QfLayerUtils::createOnlineElevationLayer()
{
  QgsRasterLayer *layer = new QgsRasterLayer( QStringLiteral( "interpretation=terrariumterrain&type=xyz&url=https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%7Bz%7D/%7Bx%7D/%7By%7D.png&zmax=15&zmin=0" ),
                                              QStringLiteral( "elevation" ), QStringLiteral( "wms" ) );
  QgsRasterLayerElevationProperties *elevationProperties = static_cast<QgsRasterLayerElevationProperties *>( layer->elevationProperties() );
  elevationProperties->setEnabled( true );
  elevationProperties->setProfileSymbology( Qgis::ProfileSurfaceSymbology::FillBelow );
  elevationProperties->profileFillSymbol()->setColor( QColor( 130, 130, 130 ) );
  return layer;
}

QgsMapLayer *QfLayerUtils::createBasemap( const QString &style )
{
  QgsRasterLayer *layer = nullptr;
  if ( style.compare( QStringLiteral( "lightgray" ) ) == 0 )
  {
    layer = new QgsRasterLayer( OPENSTREETMAP_URL, QStringLiteral( "OpenStreetMap" ), QLatin1String( "wms" ) );
    layer->hueSaturationFilter()->setGrayscaleMode( QgsHueSaturationFilter::GrayscaleLightness );
  }
  else if ( style.compare( QStringLiteral( "darkgray" ) ) == 0 )
  {
    layer = new QgsRasterLayer( OPENSTREETMAP_URL, QStringLiteral( "OpenStreetMap" ), QLatin1String( "wms" ) );
    layer->hueSaturationFilter()->setGrayscaleMode( QgsHueSaturationFilter::GrayscaleLightness );
    layer->hueSaturationFilter()->setInvertColors( true );
  }
  else
  {
    layer = new QgsRasterLayer( OPENSTREETMAP_URL, QStringLiteral( "OpenStreetMap" ), QLatin1String( "wms" ) );
  }
  return layer;
}

bool QfLayerUtils::isAtlasCoverageLayer( QgsVectorLayer *layer )
{
  if ( !layer || !QgsProject::instance()->layoutManager() )
    return false;

  const QList<QgsPrintLayout *> printLayouts = QgsProject::instance()->layoutManager()->printLayouts();
  for ( QgsPrintLayout *printLayout : printLayouts )
  {
    if ( printLayout->atlas() )
    {
      if ( printLayout->atlas()->coverageLayer() == layer )
        return true;
    }
  }

  return false;
}

bool QfLayerUtils::isFeatureAdditionLocked( QgsMapLayer *layer )
{
  return layer ? ( ( layer->customProperty( QStringLiteral( "QFieldSync/is_geometry_locked" ), false ).toBool() && !layer->customProperty( QStringLiteral( "QFieldSync/is_geometry_locked" ), false ).toBool() ) || ( layer->customProperty( QStringLiteral( "QFieldSync/is_feature_addition_locked" ), false ).toBool() && !layer->customProperty( QStringLiteral( "QFieldSync/is_feature_addition_locked" ), false ).toBool() ) ) : false;
}

void QfLayerUtils::selectFeaturesInLayer( QgsVectorLayer *layer, const QList<int> &fids, Qgis::SelectBehavior behavior )
{
  if ( !layer )
    return;

  QgsFeatureIds qgsFids;
  for ( const int &fid : fids )
    qgsFids << fid;
  layer->selectByIds( qgsFids, behavior );
}

QString QfLayerUtils::fieldType( const QgsField &field )
{
  return QVariant( QMetaType( field.type() ) ).typeName();
}

bool QfLayerUtils::addFeature( QgsVectorLayer *layer, QgsFeature feature )
{
  if ( layer )
  {
    return layer->addFeature( feature );
  }
  return false;
}

namespace
{
  // [WF-CASCADE-COMMIT] 24.10.2026
  // QgsVectorLayer::DeleteContext::handledLayers() lists only the layers that
  // are themselves parents in some relation. A photo table (ZAL_) is a leaf:
  // QGIS deletes its rows into the layer's edit buffer but never reports the
  // layer, so that deletion was never committed and the photos stayed in the
  // table (orphans) until the project was closed and the buffer thrown away.
  // These helpers find every layer reached through composition relations.
  void collectCompositionChildren( QgsProject *project, QgsVectorLayer *layer, QList<QgsVectorLayer *> &result )
  {
    const QList<QgsRelation> relations = project->relationManager()->referencedRelations( layer );
    for ( const QgsRelation &relation : relations )
    {
      if ( relation.strength() != Qgis::RelationshipStrength::Composition )
        continue;
      QgsVectorLayer *child = relation.referencingLayer();
      if ( !child || child == layer || result.contains( child ) )
        continue;
      result << child;
      collectCompositionChildren( project, child, result );
    }
  }

  //! Layers touched by a cascading delete of a feature of \a layer, without
  //! \a layer itself: what QGIS reports plus composition children that now
  //! have pending changes in their edit buffer.
  QList<QgsVectorLayer *> cascadeLayers( QgsProject *project, QgsVectorLayer *layer, QgsVectorLayer::DeleteContext &context )
  {
    QList<QgsVectorLayer *> result;
    const QList<QgsVectorLayer *> handled = context.handledLayers();
    for ( QgsVectorLayer *vl : handled )
      if ( vl && vl != layer && !result.contains( vl ) )
        result << vl;

    QList<QgsVectorLayer *> children;
    collectCompositionChildren( project, layer, children );
    for ( QgsVectorLayer *child : std::as_const( children ) )
      if ( child->isEditable() && child->isModified() && !result.contains( child ) )
        result << child;
    return result;
  }
} // namespace

bool QfLayerUtils::deleteFeature( QgsProject *project, QgsVectorLayer *layer, const QgsFeatureId fid, bool flushBuffer )
{
  if ( !project )
  {
    return false;
  }

  if ( !layer )
  {
    QgsMessageLog::logMessage( tr( "Cannot start editing, no layer" ), "QField", Qgis::Warning );
    return false;
  }

  const bool wasEditing = layer->editBuffer();
  if ( !wasEditing && !layer->startEditing() )
  {
    QgsMessageLog::logMessage( tr( "Cannot start editing" ), "QField", Qgis::Warning );
    return false;
  }
  flushBuffer = flushBuffer || !wasEditing;

  bool isSuccess = true;

  // delete parent and related features
  QgsVectorLayer::DeleteContext deleteContext( true, project );
  if ( layer->deleteFeature( fid, &deleteContext ) )
  {
    if ( flushBuffer )
    {
      // commit changes
      if ( !layer->commitChanges( !wasEditing ) )
      {
        const QString msgs = layer->commitErrors().join( QStringLiteral( "\n" ) );
        QgsMessageLog::logMessage( tr( "Cannot commit deletion of feature %2 in layer \"%1\". Reason:\n%3" ).arg( layer->name() ).arg( fid ).arg( msgs ), QStringLiteral( "QField" ), Qgis::Warning );
        isSuccess = false;
      }
    }

    if ( isSuccess )
    {
      // loop and commit referenced layers in reverse
      // [WF-CASCADE-COMMIT] also the photo tables QGIS does not report
      QList<QgsVectorLayer *> constHandledLayers = cascadeLayers( project, layer, deleteContext );
      if ( !constHandledLayers.isEmpty() )
        QgsMessageLog::logMessage( QStringLiteral( "[WF-CASCADE-COMMIT] %1: committing %2 child layer(s)" ).arg( layer->name() ).arg( constHandledLayers.size() ), QStringLiteral( "WorkField" ), Qgis::Info );

      for ( QList<QgsVectorLayer *>::reverse_iterator it = constHandledLayers.rbegin(); it != constHandledLayers.rend(); ++it )
      {
        QgsVectorLayer *vl = *it;

        if ( vl == layer )
        {
          continue;
        }

        if ( !vl->commitChanges() )
        {
          const QString msgs = vl->commitErrors().join( QStringLiteral( "\n" ) );
          QgsMessageLog::logMessage( tr( "Cannot commit deletion in layer \"%1\". Reason:\n%3" ).arg( vl->name() ).arg( msgs ), QStringLiteral( "QField" ), Qgis::Warning );
          isSuccess = false;
          break;
        }
      }
    }
  }
  else
  {
    QgsMessageLog::logMessage( tr( "Cannot delete feature %1" ).arg( fid ), "QField", Qgis::Warning );
    isSuccess = false;
  }

  if ( !flushBuffer && !isSuccess )
  {
    const QList<QgsVectorLayer *> constHandledLayers = cascadeLayers( project, layer, deleteContext ); // [WF-CASCADE-COMMIT]
    for ( QgsVectorLayer *vl : constHandledLayers )
      if ( vl != layer )
      {
        if ( !vl->rollBack() )
        {
          QgsMessageLog::logMessage( tr( "Cannot rollback layer changes in layer %1" ).arg( vl->name() ), "QField", Qgis::Critical );
        }
      }

    if ( !layer->rollBack() )
    {
      QgsMessageLog::logMessage( tr( "Cannot rollback layer changes in layer %1" ).arg( layer->name() ), "QField", Qgis::Critical );
    }
  }

  return isSuccess;
}

QgsFeature QfLayerUtils::duplicateFeature( QgsVectorLayer *layer, QgsFeature feature )
{
  if ( !layer )
  {
    QgsMessageLog::logMessage( tr( "Cannot start editing, no layer" ), "QField", Qgis::Warning );
    return QgsFeature();
  }

  if ( !feature.isValid() )
  {
    QgsMessageLog::logMessage( tr( "Cannot copy invalid feature" ), "QField", Qgis::Warning );
    return QgsFeature();
  }

  const bool wasEditing = layer->editBuffer();
  if ( !wasEditing && !layer->startEditing() )
  {
    QgsMessageLog::logMessage( tr( "Cannot start editing" ), "QField", Qgis::Warning );
    return QgsFeature();
  }

  // When duplicating a feature, insure the source primary ID is correctly set to null (i.e. new feature within the source dataset)
  QString sourcePrimaryKeys = layer->customProperty( QStringLiteral( "QFieldSync/sourceDataPrimaryKeys" ) ).toString();
  if ( layer->fields().lookupField( sourcePrimaryKeys ) >= 0 )
  {
    const int sourcePrimaryKeysIndex = layer->fields().lookupField( sourcePrimaryKeys );
    if ( !layer->fields().at( sourcePrimaryKeysIndex ).defaultValueDefinition().isValid() )
    {
      feature.setAttribute( sourcePrimaryKeysIndex, QVariant() );
    }
  }

  QgsFeature duplicatedFeature;
  QMetaObject::Connection connection = connect( layer, &QgsVectorLayer::featureAdded, [layer, &duplicatedFeature]( QgsFeatureId fid ) {
    duplicatedFeature = layer->getFeature( fid );
  } );
  auto sweaper = qScopeGuard( [layer, connection] { layer->disconnect( connection ); } );

  QgsVectorLayerUtils::QgsDuplicateFeatureContext duplicateFeatureContext;
  // [WF-DUPLICATE-IDENTITY] 24.10.2026 (Piotr): a duplicate is a new object —
  // it gets a new uuid, and its attachments are NOT copied (a photo documents
  // the original). QgsVectorLayerUtils::duplicateFeature copies composition
  // children at every depth and cannot be told not to, so the copy is made
  // here; duplicateFeatureContext stays empty and the code below skips it.
  // [WF-JOURNAL] the journal entry of the copy says where it came from
  const int sourceUuidIndex = FeatureIdentity::uuidFieldIndex( feature.fields() );
  JournalUtils::OperationScope journalScope( layer, QStringLiteral( "duplicate" ), sourceUuidIndex >= 0 ? feature.attribute( sourceUuidIndex ).toString() : QString() );
  {
    FeatureIdentity::assignNewUuid( feature );
    const QgsAttributeList primaryKeys = layer->primaryKeyAttributes();
    const QgsAttributes values = feature.attributes();
    QgsAttributeMap attributes;
    for ( int i = 0; i < values.size() && i < layer->fields().count(); ++i )
    {
      if ( !primaryKeys.contains( i ) )
        attributes.insert( i, values.at( i ) );
    }
    QgsFeature newFeature = QgsVectorLayerUtils::createFeature( layer, feature.geometry(), attributes );
    layer->addFeature( newFeature );
  }
  const auto duplicateFeatureContextLayers = duplicateFeatureContext.layers();

  // commit changes
  if ( !layer->commitChanges( !wasEditing ) )
  {
    const QString msgs = layer->commitErrors().join( QStringLiteral( "\n" ) );
    QgsMessageLog::logMessage( tr( "Cannot add new feature in layer \"%1\". Reason:\n%2" ).arg( layer->name(), msgs ), "QField", Qgis::Warning );

    for ( QgsVectorLayer *chl : duplicateFeatureContextLayers )
    {
      chl->rollBack();
    }

    return QgsFeature();
  }

  // we have to re-apply referenced feature attribute value to take into account value changes form the
  // data provider (e.g. autogenerated fid)
  const QList<QgsRelation> relations = QgsProject::instance()->relationManager()->referencedRelations( layer );
  for ( QgsVectorLayer *chl : duplicateFeatureContextLayers )
  {
    const QgsFeatureIds fids = duplicateFeatureContext.duplicatedFeatures( chl );
    for ( const auto &relation : relations )
    {
      if ( relation.referencingLayer() == chl )
      {
        const QList<QgsRelation::FieldPair> fieldPairs = relation.fieldPairs();
        for ( const auto &fieldPair : fieldPairs )
        {
          for ( auto fid : fids )
          {
            chl->changeAttributeValue( fid, chl->fields().indexOf( fieldPair.referencingField() ), duplicatedFeature.attribute( fieldPair.referencedField() ) );
          }
        }
      }
    }

    // Insure the source primary ID of a duplicated child feature is correctly set to null (i.e. new feature within the source dataset)
    sourcePrimaryKeys = chl->customProperty( QStringLiteral( "QFieldSync/sourceDataPrimaryKeys" ) ).toString();
    if ( !sourcePrimaryKeys.isEmpty() && chl->fields().lookupField( sourcePrimaryKeys ) >= 0 )
    {
      const int sourcePrimaryKeysIndex = chl->fields().lookupField( sourcePrimaryKeys );
      if ( !chl->fields().at( sourcePrimaryKeysIndex ).defaultValueDefinition().isValid() )
      {
        for ( auto fid : fids )
        {
          chl->changeAttributeValue( fid, sourcePrimaryKeysIndex, QVariant() );
        }
      }
    }

    chl->commitChanges();
  }

  return duplicatedFeature;
}

bool QfLayerUtils::hasMValue( QgsVectorLayer *layer )
{
  if ( !layer )
    return false;

  return QgsWkbTypes::hasM( layer->wkbType() );
}

QString QfLayerUtils::guessFriendlyHeightField( QgsVectorLayer *layer )
{
  if ( !layer )
  {
    return QString();
  }

  const QgsFields fields = layer->fields();
  if ( fields.isEmpty() )
  {
    return QString();
  }

  static const QStringList sCandidates {
    QStringLiteral( "extrusion" ),
    QStringLiteral( "height" ),
    QStringLiteral( "hauteur" ), // French (height)
    QStringLiteral( "hohe" ),    // German (height)
  };

  for ( const QString &candidate : sCandidates )
  {
    for ( const QgsField &field : fields )
    {
      if ( !field.isNumeric() )
      {
        continue;
      }

      const QString fieldName = field.name();
      if ( QgsStringUtils::unaccent( fieldName ).contains( candidate, Qt::CaseInsensitive ) )
      {
        return fieldName;
      }
    }
  }

  return QString();
}

QSet<QVariant> QfLayerUtils::uniqueValuesForVectorLayerFieldIndex( QgsVectorLayer *layer, int fieldIndex )
{
  if ( !layer )
  {
    return QSet<QVariant>();
  }

  return layer->uniqueValues( fieldIndex );
}

// WorkField 12.12.2026 — [WF-KNOWN-VALUES] values already present in a column,
// for suggestions while typing (Frontowa, T3).
QStringList QfLayerUtils::knownTextValues( QgsVectorLayer *layer, const QString &fieldName, int limit )
{
  QStringList result;
  if ( !layer )
    return result;

  const int fieldIndex = layer->fields().lookupField( fieldName );
  if ( fieldIndex < 0 )
    return result;

  const QSet<QVariant> values = layer->uniqueValues( fieldIndex, limit );
  QSet<QString> seen;
  for ( const QVariant &value : values )
  {
    if ( QgsVariantUtils::isNull( value ) )
      continue;
    const QString text = value.toString().trimmed();
    if ( text.isEmpty() || seen.contains( text ) )
      continue;
    seen.insert( text );
    result << text;
  }

  std::sort( result.begin(), result.end(), []( const QString &a, const QString &b ) {
    return QString::localeAwareCompare( a, b ) < 0;
  } );
  return result;
}

bool QfLayerUtils::doprawCAD( QgsVectorLayer *warstwa, double rozmiar, double odSkali, const QString &poleEtykiety, double rozmiarEtykiety )
{
  if ( !warstwa || !warstwa->isValid() )
    return false;

  // ROZMIAR W JEDNOSTKACH MAPY. Symbol w milimetrach ma staly rozmiar na
  // ekranie — przy trzydziestu tysiacach punktow zalewa widok ogolny.
  // W metrach znika przy oddaleniu sam z siebie.
  if ( rozmiar > 0 )
  {
    if ( QgsSingleSymbolRenderer *renderer = dynamic_cast<QgsSingleSymbolRenderer *>( warstwa->renderer() ) )
    {
      if ( QgsSymbol *symbol = renderer->symbol() )
      {
        symbol->setOutputUnit( Qgis::RenderUnit::MapUnits );
        // `setSize` ma tylko symbol PUNKTOWY — linia ma szerokosc, a nie
        // rozmiar, i zostaje przy tym, co przyszlo ze zrodla (kolory
        // i grubosci z DXF sa dobre, nie ma czego poprawiac).
        if ( QgsMarkerSymbol *punkt = dynamic_cast<QgsMarkerSymbol *>( symbol ) )
          punkt->setSize( rozmiar );
      }
    }
  }

  // PROG WIDOCZNOSCI. Bez niego QField rysuje wszystkie obiekty takze
  // wtedy, gdy sa mniejsze od piksela — i mapa staje.
  if ( odSkali > 0 )
  {
    warstwa->setScaleBasedVisibility( true );
    warstwa->setMinimumScale( odSkali );
    warstwa->setMaximumScale( 0 );
  }

  // ETYKIETY. Teksty w DXF to osobne encje z polem `Text` — same z siebie
  // nie sa pokazywane.
  if ( !poleEtykiety.isEmpty() && warstwa->fields().lookupField( poleEtykiety ) >= 0 )
  {
    QgsPalLayerSettings ust;
    ust.fieldName = poleEtykiety;
    QgsTextFormat format;
    format.setSizeUnit( Qgis::RenderUnit::MapUnits );
    format.setSize( rozmiarEtykiety > 0 ? rozmiarEtykiety : 0.5 );
    ust.setFormat( format );
    warstwa->setLabeling( new QgsVectorLayerSimpleLabeling( ust ) );
    warstwa->setLabelsEnabled( true );
  }

  warstwa->triggerRepaint();
  return true;
}

QVariantList QfLayerUtils::warstwyZPliku( const QString &sciezka )
{
  QVariantList wynik;
  if ( sciezka.isEmpty() )
    return wynik;

  // BLOKI ROZWIJANE W MIEJSCU. Bez tego OGR oddaje sam punkt wstawienia
  // (`INSERT`), a rysunek pokazuje wielkie kropki zamiast studzienek,
  // drzew i znakow. Rozwiniecie wymaga siegniecia do sekcji `BLOCKS`
  // i przeliczenia geometrii przez macierz — sterownik to umie, tylko
  // trzeba go poprosic.
  //
  // To jest ta sama opcja, ktorej uzywa wtyczka dwg_layers_plus
  // (`core/producer_ogr.py`, wiersz 266).
  CPLSetConfigOption( "DXF_INLINE_BLOCKS", "TRUE" );

  QgsProviderSublayerDetails::LayerOptions opcje( QgsProject::instance()->transformContext() );
  // Styl ZE ZRODLA: dla DXF to kolory i grubosci zapisane przy encjach.
  opcje.loadDefaultStyle = true;

  const QList<QgsProviderSublayerDetails> podwarstwy =
    QgsProviderRegistry::instance()->querySublayers(
      sciezka, Qgis::SublayerQueryFlags() | Qgis::SublayerQueryFlag::ResolveGeometryType );

  for ( const QgsProviderSublayerDetails &pod : podwarstwy )
  {
    QgsMapLayer *warstwa = pod.toLayer( opcje );
    if ( !warstwa || !warstwa->isValid() )
    {
      delete warstwa;
      continue;
    }
    QVariantMap wpis;
    wpis.insert( QStringLiteral( "warstwa" ), QVariant::fromValue( warstwa ) );
    wpis.insert( QStringLiteral( "nazwa" ), pod.name() );
    if ( QgsVectorLayer *wektor = qobject_cast<QgsVectorLayer *>( warstwa ) )
    {
      switch ( wektor->geometryType() )
      {
        case Qgis::GeometryType::Point:
          wpis.insert( QStringLiteral( "typ" ), QStringLiteral( "punkty" ) );
          break;
        case Qgis::GeometryType::Line:
          wpis.insert( QStringLiteral( "typ" ), QStringLiteral( "linie" ) );
          break;
        case Qgis::GeometryType::Polygon:
          wpis.insert( QStringLiteral( "typ" ), QStringLiteral( "poligony" ) );
          break;
        default:
          wpis.insert( QStringLiteral( "typ" ), QStringLiteral( "inne" ) );
          break;
      }
    }
    else
    {
      wpis.insert( QStringLiteral( "typ" ), QStringLiteral( "raster" ) );
    }
    wynik.append( wpis );
  }
  return wynik;
}

QgsVectorLayer *QfLayerUtils::loadVectorLayer( const QString &uri, const QString &name, const QString &provider )
{
  QgsVectorLayer *layer = new QgsVectorLayer( uri, name, provider );
  QQmlEngine::setObjectOwnership( layer, QQmlEngine::CppOwnership );
  return layer;
}

QgsRasterLayer *QfLayerUtils::loadRasterLayer( const QString &uri, const QString &name, const QString &provider )
{
  QgsRasterLayer *layer = new QgsRasterLayer( uri, name, provider );
  QQmlEngine::setObjectOwnership( layer, QQmlEngine::CppOwnership );
  return layer;
}

QgsVectorLayer *QfLayerUtils::memoryLayerFromJsonString( const QString &name, const QString &string, const QgsCoordinateReferenceSystem &crs )
{
  const QgsFields fields = QgsJsonUtils::stringToFields( string );
  QgsFeatureList features = QgsJsonUtils::stringToFeatureList( string, fields );
  if ( features.isEmpty() )
  {
    return nullptr;
  }

  QgsVectorLayer *layer = QfLayerUtils::createMemoryLayer( name, fields, features[0].geometry().wkbType(), crs );
  if ( QgsVectorDataProvider *dataProvider = layer->dataProvider() )
  {
    dataProvider->addFeatures( features );
  }
  return layer;
}

QgsVectorLayer *QfLayerUtils::createMemoryLayer( const QString &name, const QgsFields &fields, Qgis::WkbType geometryType, const QgsCoordinateReferenceSystem &crs )
{
  QgsVectorLayer *layer = QgsMemoryProviderUtils::createMemoryLayer( name, fields, geometryType, crs );
  QQmlEngine::setObjectOwnership( layer, QQmlEngine::CppOwnership );
  QfLayerUtils::setDefaultRenderer( layer );
  return layer;
}

QfFeatureIterator QfLayerUtils::createFeatureIterator( QgsVectorLayer *layer )
{
  return QfFeatureIterator( layer );
}

QfFeatureIterator QfLayerUtils::createFeatureIteratorFromExpression( QgsVectorLayer *layer, const QString &expression )
{
  QgsFeatureRequest request = QgsFeatureRequest( QgsExpression( expression ) );
  if ( layer )
  {
    request.setExpressionContext( layer->createExpressionContext() );
  }
  return QfFeatureIterator( layer, request );
}

QfFeatureIterator QfLayerUtils::createFeatureIteratorFromRectangle( QgsVectorLayer *layer, const QgsRectangle &rectangle )
{
  const QgsFeatureRequest request = QgsFeatureRequest( rectangle );
  return QfFeatureIterator( layer, request );
}

QString QfLayerUtils::saveVectorLayerAs( QgsVectorLayer *layer, const QString &filePath, const QString &driverName, const QString &filterExpression )
{
  if ( !layer || filePath.isEmpty() )
  {
    return QString();
  }

  QFileInfo fileInfo( filePath );
  const QString finalDriverName = driverName.isEmpty() ? QgsVectorFileWriter::driverForExtension( fileInfo.suffix() ) : driverName;
  if ( finalDriverName.isEmpty() )
  {
    return QString();
  }
  QDir dir;
  if ( !dir.mkpath( fileInfo.absolutePath() ) )
  {
    return QString();
  }

  QStringList datasetOptions = QgsVectorFileWriter::defaultDatasetOptions( finalDriverName );
  if ( finalDriverName == QStringLiteral( "GPX" ) )
  {
    datasetOptions.removeAll( QStringLiteral( "GPX_USE_EXTENSIONS=NO" ) );
    datasetOptions << QStringLiteral( "GPX_USE_EXTENSIONS=YES" );
  }

  QString finalFileName;
  QString finalLayerName;
  QgsVectorFileWriter::SaveVectorOptions saveOptions;
  saveOptions.fileEncoding = QStringLiteral( "UTF8" );
  saveOptions.layerName = fileInfo.completeBaseName();
  saveOptions.driverName = finalDriverName;
  saveOptions.datasourceOptions = datasetOptions;
  saveOptions.layerOptions = QgsVectorFileWriter::defaultLayerOptions( finalDriverName );
  saveOptions.symbologyExport = Qgis::FeatureSymbologyExport::NoSymbology;
  saveOptions.actionOnExistingFile = QgsVectorFileWriter::CreateOrOverwriteFile;

  std::unique_ptr<QgsVectorFileWriter> writer( QgsVectorFileWriter::create( filePath, layer->fields(), layer->wkbType(), layer->crs(), QgsProject::instance()->transformContext(), saveOptions, QgsFeatureSink::RegeneratePrimaryKey, &finalFileName, &finalLayerName ) );
  if ( writer->hasError() )
  {
    qInfo() << QStringLiteral( "Vector layer file writer error: %1" ).arg( writer->errorMessage() );
    return QString();
  }

  QgsFeatureRequest request;
  if ( !filterExpression.isEmpty() )
  {
    request.setFilterExpression( filterExpression );
    request.setExpressionContext( layer->createExpressionContext() );
  }

  QgsFeatureIterator it = layer->getFeatures( request );
  QgsFeature feature;
  while ( it.nextFeature( feature ) )
  {
    writer->addFeature( feature, QgsFeatureSink::FastInsert );
  }

  return finalFileName;
}

static QgsSymbol *singleSymbolOf( QgsVectorLayer *layer )
{
  if ( !layer )
    return nullptr;
  QgsSingleSymbolRenderer *renderer = dynamic_cast<QgsSingleSymbolRenderer *>( layer->renderer() );
  return renderer ? renderer->symbol() : nullptr;
}

bool QfLayerUtils::hasSimpleSymbology( QgsVectorLayer *layer )
{
  return singleSymbolOf( layer ) != nullptr;
}

QVariantMap QfLayerUtils::stanEdycji( QgsVectorLayer *layer )
{
  QVariantMap wynik;
  wynik.insert( QStringLiteral( "wEdycji" ), false );
  wynik.insert( QStringLiteral( "zmian" ), 0 );
  wynik.insert( QStringLiteral( "edytowalna" ), false );

  if ( !layer )
    return wynik;

  wynik.insert( QStringLiteral( "edytowalna" ), layer->supportsEditing() );

  const bool wEdycji = layer->isEditable();
  wynik.insert( QStringLiteral( "wEdycji" ), wEdycji );
  if ( !wEdycji )
    return wynik;

  // Liczba zmian w buforze. Rozróżnienie „sesja otwarta, ale pusta" od
  // „sesja otwarta ze zmianami" jest tu istotą: 20.08.2026 sesja wisiała
  // otwarta BEZ zmian i właśnie dlatego nic nie wyglądało podejrzanie,
  // a każdy kolejny zapis się odbijał.
  int zmian = 0;
  if ( QgsVectorLayerEditBuffer *bufor = layer->editBuffer() )
  {
    zmian = bufor->addedFeatures().count()
            + bufor->changedGeometries().count()
            + bufor->changedAttributeValues().count()
            + bufor->deletedFeatureIds().count();
  }
  wynik.insert( QStringLiteral( "zmian" ), zmian );
  return wynik;
}

QColor QfLayerUtils::symbolColor( QgsVectorLayer *layer )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  return symbol ? symbol->color() : QColor();
}

void QfLayerUtils::setSymbolColor( QgsVectorLayer *layer, const QColor &color )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  if ( !symbol || !color.isValid() )
    return;

  symbol->setColor( color );
  layer->triggerRepaint();
  emit layer->styleChanged();
  emit layer->rendererChanged(); // [WF-STYLE-FIX] legend icon
}

double QfLayerUtils::symbolSize( QgsVectorLayer *layer )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  if ( !symbol )
    return -1;

  switch ( symbol->type() )
  {
    case Qgis::SymbolType::Marker:
      return static_cast<QgsMarkerSymbol *>( symbol )->size();
    case Qgis::SymbolType::Line:
      return static_cast<QgsLineSymbol *>( symbol )->width();
    default:
      return -1;
  }
}

void QfLayerUtils::setSymbolSize( QgsVectorLayer *layer, double size )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  if ( !symbol || size <= 0 )
    return;

  switch ( symbol->type() )
  {
    case Qgis::SymbolType::Marker:
      static_cast<QgsMarkerSymbol *>( symbol )->setSize( size );
      break;
    case Qgis::SymbolType::Line:
      static_cast<QgsLineSymbol *>( symbol )->setWidth( size );
      break;
    default:
      return;
  }

  layer->triggerRepaint();
  emit layer->styleChanged();
  emit layer->rendererChanged(); // [WF-STYLE-FIX] legend icon
}

static QgsSymbolLayer *firstSymbolLayerOf( QgsVectorLayer *layer )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  return ( symbol && symbol->symbolLayerCount() > 0 ) ? symbol->symbolLayer( 0 ) : nullptr;
}

// [WF-STYLE-FIX] rendererChanged() makes the layer's legend rebuild its icon;
// without it the styling list kept showing the old symbol (orange star while
// the map showed red ones).
static void refreshLayer( QgsVectorLayer *layer )
{
  layer->triggerRepaint();
  emit layer->styleChanged();
  emit layer->rendererChanged();
}

int QfLayerUtils::symbolType( QgsVectorLayer *layer )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  if ( !symbol )
    return -1;

  switch ( symbol->type() )
  {
    case Qgis::SymbolType::Marker:
      return 0;
    case Qgis::SymbolType::Line:
      return 1;
    case Qgis::SymbolType::Fill:
      return 2;
    default:
      return -1;
  }
}

// [WF-STYLE-FIX] Line symbol layers have no fill colour: QgsSymbolLayer::fillColor()
// returns an invalid colour and setFillColor() does nothing. The styling panel's
// "Kolor linii" swatch (and the quick style tiles) go through fillColor/setFillColor,
// so line colour changes were silently dropped (field test 23.10, Przepusty).
// For lines the colour of the first symbol layer is the line colour.
static bool isLineSymbol( QgsVectorLayer *layer )
{
  QgsSymbol *symbol = singleSymbolOf( layer );
  return symbol && symbol->type() == Qgis::SymbolType::Line;
}

QColor QfLayerUtils::fillColor( QgsVectorLayer *layer )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl )
    return QColor();
  return isLineSymbol( layer ) ? sl->color() : sl->fillColor();
}

void QfLayerUtils::setFillColor( QgsVectorLayer *layer, const QColor &color )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl || !color.isValid() )
  {
    // [WF-STYLE-FIX] Say why nothing happened (e.g. not a single-symbol style).
    qInfo() << QStringLiteral( "WFG style: fill colour ignored on %1 (single symbol: %2, colour valid: %3)" )
                 .arg( layer ? layer->name() : QStringLiteral( "<no layer>" ) )
                 .arg( singleSymbolOf( layer ) ? QStringLiteral( "yes" ) : QStringLiteral( "no" ), color.isValid() ? QStringLiteral( "yes" ) : QStringLiteral( "no" ) );
    return;
  }

  const bool line = isLineSymbol( layer );
  const QColor before = line ? sl->color() : sl->fillColor();
  if ( line )
    sl->setColor( color );
  else
    sl->setFillColor( color );
  const QColor after = line ? sl->color() : sl->fillColor();
  qInfo() << QStringLiteral( "WFG style: %1 [%2] %3 colour %4 -> %5" )
               .arg( layer->name(), sl->layerType(), line ? QStringLiteral( "line" ) : QStringLiteral( "fill" ), before.name( QColor::HexArgb ), after.name( QColor::HexArgb ) );
  refreshLayer( layer );
}

QColor QfLayerUtils::strokeColor( QgsVectorLayer *layer )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  return sl ? sl->strokeColor() : QColor();
}

void QfLayerUtils::setStrokeColor( QgsVectorLayer *layer, const QColor &color )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl || !color.isValid() )
  {
    qInfo() << QStringLiteral( "WFG style: stroke colour ignored on %1 (single symbol: %2, colour valid: %3)" )
                 .arg( layer ? layer->name() : QStringLiteral( "<no layer>" ) )
                 .arg( singleSymbolOf( layer ) ? QStringLiteral( "yes" ) : QStringLiteral( "no" ), color.isValid() ? QStringLiteral( "yes" ) : QStringLiteral( "no" ) );
    return;
  }

  const QColor before = sl->strokeColor();
  sl->setStrokeColor( color );
  qInfo() << QStringLiteral( "WFG style: %1 [%2] stroke colour %3 -> %4" )
               .arg( layer->name(), sl->layerType(), before.name( QColor::HexArgb ), sl->strokeColor().name( QColor::HexArgb ) );
  refreshLayer( layer );
}

double QfLayerUtils::strokeWidth( QgsVectorLayer *layer )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl )
    return -1;

  if ( QgsSimpleFillSymbolLayer *fill = dynamic_cast<QgsSimpleFillSymbolLayer *>( sl ) )
    return fill->strokeWidth();
  if ( QgsSimpleLineSymbolLayer *line = dynamic_cast<QgsSimpleLineSymbolLayer *>( sl ) )
    return line->width();
  if ( QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( sl ) )
    return marker->strokeWidth();

  return -1;
}

void QfLayerUtils::setStrokeWidth( QgsVectorLayer *layer, double width )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl || width < 0 )
    return;

  if ( QgsSimpleFillSymbolLayer *fill = dynamic_cast<QgsSimpleFillSymbolLayer *>( sl ) )
    fill->setStrokeWidth( width );
  else if ( QgsSimpleLineSymbolLayer *line = dynamic_cast<QgsSimpleLineSymbolLayer *>( sl ) )
    line->setWidth( width );
  else if ( QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( sl ) )
    marker->setStrokeWidth( width );
  else
    return;

  refreshLayer( layer );
}

int QfLayerUtils::strokeStyle( QgsVectorLayer *layer )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl )
    return -1;

  if ( QgsSimpleFillSymbolLayer *fill = dynamic_cast<QgsSimpleFillSymbolLayer *>( sl ) )
    return static_cast<int>( fill->strokeStyle() );
  if ( QgsSimpleLineSymbolLayer *line = dynamic_cast<QgsSimpleLineSymbolLayer *>( sl ) )
    return static_cast<int>( line->penStyle() );
  if ( QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( sl ) )
    return static_cast<int>( marker->strokeStyle() );

  return -1;
}

void QfLayerUtils::setStrokeStyle( QgsVectorLayer *layer, int style )
{
  QgsSymbolLayer *sl = firstSymbolLayerOf( layer );
  if ( !sl )
    return;

  const Qt::PenStyle penStyle = static_cast<Qt::PenStyle>( style );

  if ( QgsSimpleFillSymbolLayer *fill = dynamic_cast<QgsSimpleFillSymbolLayer *>( sl ) )
    fill->setStrokeStyle( penStyle );
  else if ( QgsSimpleLineSymbolLayer *line = dynamic_cast<QgsSimpleLineSymbolLayer *>( sl ) )
    line->setPenStyle( penStyle );
  else if ( QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( sl ) )
    marker->setStrokeStyle( penStyle );
  else
    return;

  refreshLayer( layer );
}

int QfLayerUtils::markerShape( QgsVectorLayer *layer )
{
  QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( firstSymbolLayerOf( layer ) );
  return marker ? static_cast<int>( marker->shape() ) : -1;
}

void QfLayerUtils::setMarkerShape( QgsVectorLayer *layer, int shape )
{
  QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( firstSymbolLayerOf( layer ) );
  if ( !marker )
    return;

  marker->setShape( static_cast<Qgis::MarkerShape>( shape ) );
  refreshLayer( layer );
}

QString QfLayerUtils::exportVectorLayer( QgsVectorLayer *layer, const QString &filePath, const QString &destinationCrsAuthId, const QString &fileEncoding )
{
  if ( !layer || !layer->isValid() )
    return QString();

  const QFileInfo fileInfo( filePath );
  const QString driverName = QgsVectorFileWriter::driverForExtension( fileInfo.suffix() );
  if ( driverName.isEmpty() )
    return QString();

  QgsCoordinateReferenceSystem destinationCrs = layer->crs();
  if ( !destinationCrsAuthId.isEmpty() )
  {
    const QgsCoordinateReferenceSystem requested( destinationCrsAuthId );
    if ( requested.isValid() )
      destinationCrs = requested;
  }

  QgsVectorFileWriter::SaveVectorOptions saveOptions;
  saveOptions.fileEncoding = fileEncoding.isEmpty() ? QStringLiteral( "UTF-8" ) : fileEncoding;
  saveOptions.layerName = fileInfo.completeBaseName();
  saveOptions.driverName = driverName;
  saveOptions.datasourceOptions = QgsVectorFileWriter::defaultDatasetOptions( driverName );
  saveOptions.layerOptions = QgsVectorFileWriter::defaultLayerOptions( driverName );
  saveOptions.symbologyExport = Qgis::FeatureSymbologyExport::NoSymbology;
  saveOptions.actionOnExistingFile = QgsVectorFileWriter::CreateOrOverwriteFile;

  QString finalFileName;
  QString finalLayerName;
  std::unique_ptr<QgsVectorFileWriter> writer( QgsVectorFileWriter::create( filePath, layer->fields(), layer->wkbType(), destinationCrs, QgsProject::instance()->transformContext(), saveOptions, QgsFeatureSink::RegeneratePrimaryKey, &finalFileName, &finalLayerName ) );

  if ( !writer || writer->hasError() )
  {
    qInfo() << QStringLiteral( "Vector layer export error: %1" ).arg( writer ? writer->errorMessage() : QStringLiteral( "writer creation failed" ) );
    return QString();
  }

  const bool needsTransform = destinationCrs != layer->crs();
  QgsCoordinateTransform transform;
  if ( needsTransform )
  {
    transform = QgsCoordinateTransform( layer->crs(), destinationCrs, QgsProject::instance()->transformContext() );
    qInfo() << QStringLiteral( "Export: %1 -> %2, transform valid: %3" ).arg( layer->crs().authid(), destinationCrs.authid() ).arg( transform.isValid() );
  }

  QgsFeatureIterator it = layer->getFeatures();
  QgsFeature feature;
  while ( it.nextFeature( feature ) )
  {
    if ( needsTransform && feature.hasGeometry() )
    {
      QgsGeometry geometry = feature.geometry();
      if ( geometry.transform( transform ) == Qgis::GeometryOperationResult::Success )
        feature.setGeometry( geometry );
      else
        qInfo() << QStringLiteral( "Export: geometry transform failed for feature %1" ).arg( feature.id() );
    }
    writer->addFeature( feature, QgsFeatureSink::FastInsert );
  }

  return finalFileName;
}

QVariantList QfLayerUtils::vectorSubLayers( const QString &filePath )
{
  QVariantList result;

  QgsVectorLayer probe( filePath, QString(), QStringLiteral( "ogr" ) );
  if ( !probe.isValid() && probe.dataProvider() == nullptr )
    return result;

  // WorkField 23.08.2026 — CountFeatures DOLOZONE.
  //
  // Samo ResolveGeometryType nie liczy obiektow, a `detail.featureCount()`
  // zwraca wtedy WARTOSC UMOWNA: Qgis::FeatureCountState::Uncounted, czyli
  // -2. Okno "Wybierz warstwy" wypisywalo ja jak zwykla liczbe i kazda
  // warstwa — pusta, z dwoma obiektami czy z dwustoma — meldowala
  // "-2 obiektow". Liczba, ktora nie jest liczba, jest gorsza od jej braku:
  // wyglada na odczyt z pliku, wiec nikt jej nie kwestionuje.
  const QList<QgsProviderSublayerDetails> details = QgsProviderRegistry::instance()->querySublayers(
    filePath,
    Qgis::SublayerQueryFlag::ResolveGeometryType | Qgis::SublayerQueryFlag::CountFeatures );

  for ( const QgsProviderSublayerDetails &detail : details )
  {
    if ( detail.type() != Qgis::LayerType::Vector )
      continue;

    // Nawet z CountFeatures czesc dostawcow nie umie policzyc (strumienie,
    // widoki, uszkodzone pliki). Wartosci umowne sprowadzamy do JEDNEJ,
    // zeby warstwa wyzej miala co sprawdzic zamiast zgadywac, ktory
    // ujemny numer co znaczy.
    const long long liczba = static_cast<long long>( detail.featureCount() );

    QVariantMap entry;
    entry.insert( QStringLiteral( "name" ), detail.name() );
    entry.insert( QStringLiteral( "geometry" ), QgsWkbTypes::displayString( detail.wkbType() ) );
    entry.insert( QStringLiteral( "featureCount" ), static_cast<qlonglong>( liczba < 0 ? -1 : liczba ) );
    entry.insert( QStringLiteral( "uri" ), detail.uri() );
    entry.insert( QStringLiteral( "provider" ), detail.providerKey() );
    result.append( entry );
  }

  return result;
}

bool QfLayerUtils::hasCategorizedSymbology( QgsVectorLayer *layer )
{
  if ( !layer )
    return false;

  return dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) != nullptr
         || dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) != nullptr;
}

QVariantList QfLayerUtils::rendererCategories( QgsVectorLayer *layer )
{
  QVariantList result;
  if ( !layer )
    return result;

  if ( QgsCategorizedSymbolRenderer *renderer = dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) )
  {
    const QgsCategoryList categories = renderer->categories();
    int i = 0;
    for ( const QgsRendererCategory &category : categories )
    {
      QVariantMap entry;
      entry.insert( QStringLiteral( "index" ), i );
      entry.insert( QStringLiteral( "label" ), category.label().isEmpty() ? category.value().toString() : category.label() );
      entry.insert( QStringLiteral( "color" ), category.symbol() ? category.symbol()->color() : QColor() );
      entry.insert( QStringLiteral( "visible" ), category.renderState() );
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
      result.append( entry );
      ++i;
    }
    return result;
  }

  if ( QgsGraduatedSymbolRenderer *renderer = dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) )
  {
    const QgsRangeList ranges = renderer->ranges();
    int i = 0;
    for ( const QgsRendererRange &range : ranges )
    {
      QVariantMap entry;
      entry.insert( QStringLiteral( "index" ), i );
      entry.insert( QStringLiteral( "label" ), range.label() );
      entry.insert( QStringLiteral( "color" ), range.symbol() ? range.symbol()->color() : QColor() );
      entry.insert( QStringLiteral( "visible" ), range.renderState() );
      result.append( entry );
      ++i;
    }
  }

  return result;
}

void QfLayerUtils::setCategoryColor( QgsVectorLayer *layer, int categoryIndex, const QColor &color )
{
  if ( !layer || !color.isValid() || categoryIndex < 0 )
    return;

  if ( QgsCategorizedSymbolRenderer *renderer = dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) )
  {
    if ( categoryIndex >= renderer->categories().size() )
      return;

    std::unique_ptr<QgsSymbol> symbol( renderer->categories().at( categoryIndex ).symbol()->clone() );
    symbol->setColor( color );
    renderer->updateCategorySymbol( categoryIndex, symbol.release() );
  }
  else if ( QgsGraduatedSymbolRenderer *renderer = dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) )
  {
    if ( categoryIndex >= renderer->ranges().size() )
      return;

    std::unique_ptr<QgsSymbol> symbol( renderer->ranges().at( categoryIndex ).symbol()->clone() );
    symbol->setColor( color );
    renderer->updateRangeSymbol( categoryIndex, symbol.release() );
  }
  else
  {
    return;
  }

  layer->triggerRepaint();
  emit layer->styleChanged();
}

void QfLayerUtils::setCategoryVisible( QgsVectorLayer *layer, int categoryIndex, bool visible )
{
  if ( !layer || categoryIndex < 0 )
    return;

  if ( QgsCategorizedSymbolRenderer *renderer = dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) )
  {
    if ( categoryIndex >= renderer->categories().size() )
      return;
    renderer->updateCategoryRenderState( categoryIndex, visible );
  }
  else if ( QgsGraduatedSymbolRenderer *renderer = dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) )
  {
    if ( categoryIndex >= renderer->ranges().size() )
      return;
    renderer->updateRangeRenderState( categoryIndex, visible );
  }
  else
  {
    return;
  }

  layer->triggerRepaint();
  emit layer->styleChanged();
}

// [WF-CATEGORY-SHAPE] 12.12.2026 — the shape of one category or of all of them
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

  // [WF-RAMPS] 12.12.2026 — palettes chosen from the R package paletteer 1.7.1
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
    // [WF-RAMPS] the paletteer families
    for ( const PaletteerRamp &ramp : PALETTEER_RAMPS )
    {
      const QString name = QString::fromUtf8( ramp.name );
      if ( !names.contains( name ) )
        names << name;
    }
    return names;
  }

  QgsColorRamp *builtinRamp( const QString &name )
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

QVariantList QfLayerUtils::layerFields( QgsVectorLayer *layer )
{
  QVariantList result;
  if ( !layer )
    return result;

  const QgsFields fields = layer->fields();
  for ( const QgsField &field : fields )
  {
    QVariantMap entry;
    entry.insert( QStringLiteral( "name" ), field.name() );
    entry.insert( QStringLiteral( "type" ), field.typeName() );
    entry.insert( QStringLiteral( "numeric" ), field.isNumeric() );
    result.append( entry );
  }

  return result;
}

// [WF-SYMBOL-INHERIT] 12.12.2026 (Piotr 20:42: „rozmiar symbolu w widoku kategorii
// się gubi”) — the symbol the layer has now, as the template for the next style:
// the single symbol, or the source symbol (or the first class) of categories and
// ranges; the QGIS default only when there is nothing to take over.
static QgsSymbol *templateSymbolOf( QgsVectorLayer *layer )
{
  if ( !layer )
    return nullptr;
  const QgsFeatureRenderer *current = layer->renderer();
  if ( const QgsSingleSymbolRenderer *single = dynamic_cast<const QgsSingleSymbolRenderer *>( current ) )
  {
    if ( single->symbol() )
      return single->symbol()->clone();
  }
  else if ( const QgsCategorizedSymbolRenderer *categorized = dynamic_cast<const QgsCategorizedSymbolRenderer *>( current ) )
  {
    if ( categorized->sourceSymbol() )
      return categorized->sourceSymbol()->clone();
    if ( !categorized->categories().isEmpty() && categorized->categories().first().symbol() )
      return categorized->categories().first().symbol()->clone();
  }
  else if ( const QgsGraduatedSymbolRenderer *graduated = dynamic_cast<const QgsGraduatedSymbolRenderer *>( current ) )
  {
    if ( graduated->sourceSymbol() )
      return graduated->sourceSymbol()->clone();
    if ( !graduated->ranges().isEmpty() && graduated->ranges().first().symbol() )
      return graduated->ranges().first().symbol()->clone();
  }
  return QgsSymbol::defaultSymbol( layer->geometryType() );
}

void QfLayerUtils::setSingleSymbolRenderer( QgsVectorLayer *layer )
{
  if ( !layer )
    return;

  std::unique_ptr<QgsSymbol> symbol( templateSymbolOf( layer ) ); // [WF-SYMBOL-INHERIT]
  if ( !symbol )
    return;

  layer->setRenderer( new QgsSingleSymbolRenderer( symbol.release() ) );
  layer->triggerRepaint();
  emit layer->styleChanged();
}

namespace
{
  const QString RAMPA_ZLOTY_KAT = QStringLiteral( "Kontrast (złoty kąt)" );
  const QString RAMPA_LOSOWA_KONTRAST = QStringLiteral( "Losowe (kontrast)" );
  const QString RAMPA_LOSOWA = QStringLiteral( "Losowe" );

  bool isSyntheticRamp( const QString &name )
  {
    return name == RAMPA_ZLOTY_KAT || name == RAMPA_LOSOWA_KONTRAST || name == RAMPA_LOSOWA;
  }

  //! Odleglosc barw — na tyle dobra, zeby odsiac "podobne", bez pretensji do CIE.
  double colorDistance( const QColor &a, const QColor &b )
  {
    const double dr = a.redF() - b.redF();
    const double dg = a.greenF() - b.greenF();
    const double db = a.blueF() - b.blueF();
    // oko jest najczulsze na zielen, najmniej na blekit
    return 2.0 * dr * dr + 4.0 * dg * dg + 3.0 * db * db;
  }

  /**
   * Kolory dla ramp syntetycznych.
   *
   * Zloty kat: barwa i-tej pozycji to i * 137,507 stopnia. Ta liczba ma
   * wlasnosc, ktorej nie ma zaden podzial rowny — kolejne pozycje nigdy
   * nie trafiaja blisko siebie, niezaleznie od tego, ile ich ostatecznie
   * bedzie. Nasycenie i jasnosc krazy po czterech poziomach, zeby powtorka
   * barwy po pelnym obrocie nie dala powtorki koloru.
   *
   * Losowe (kontrast): kazdy kolejny kolor to najlepszy z 24 kandydatow —
   * najdalszy od trzech poprzednich. Stad "lokalny kontrast": sasiedzi
   * w legendzie sa rozroznialni, a calosc nie uklada sie w gradient.
   */
  QList<QColor> syntheticRampColors( const QString &name, int count )
  {
    QList<QColor> colors;
    if ( count < 1 )
      return colors;

    if ( name == RAMPA_ZLOTY_KAT )
    {
      static const double kat = 137.507764;
      static const double nasycenie[4] = { 0.75, 0.55, 0.85, 0.65 };
      static const double jasnosc[4] = { 0.90, 0.75, 0.65, 0.95 };
      for ( int i = 0; i < count; ++i )
      {
        const double h = std::fmod( i * kat, 360.0 ) / 360.0;
        colors << QColor::fromHsvF( h, nasycenie[i % 4], jasnosc[i % 4] );
      }
      return colors;
    }

    QRandomGenerator *rng = QRandomGenerator::global();
    const bool kontrast = ( name == RAMPA_LOSOWA_KONTRAST );

    for ( int i = 0; i < count; ++i )
    {
      if ( !kontrast )
      {
        colors << QColor::fromHsvF( rng->generateDouble(),
                                    0.55 + rng->generateDouble() * 0.35,
                                    0.65 + rng->generateDouble() * 0.30 );
        continue;
      }

      QColor best;
      double bestScore = -1.0;
      for ( int proba = 0; proba < 24; ++proba )
      {
        const QColor kandydat = QColor::fromHsvF( rng->generateDouble(),
                                                  0.55 + rng->generateDouble() * 0.35,
                                                  0.65 + rng->generateDouble() * 0.30 );
        double score = 10.0;
        const int wstecz = colors.size() < 3 ? static_cast<int>( colors.size() ) : 3;
        for ( int k = 1; k <= wstecz; ++k )
          score = std::min( score, colorDistance( kandydat, colors.at( colors.size() - k ) ) );

        if ( score > bestScore )
        {
          bestScore = score;
          best = kandydat;
        }
      }
      colors << best;
    }
    return colors;
  }

  //! Maluje istniejaca klasyfikacje lista kolorow, bez ruszania podzialu.
  bool paintClassification( QgsVectorLayer *layer, const QString &name )
  {
    if ( QgsCategorizedSymbolRenderer *renderer = dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) )
    {
      const int count = renderer->categories().size();
      const QList<QColor> colors = syntheticRampColors( name, count );
      for ( int i = 0; i < count && i < colors.size(); ++i )
      {
        if ( !renderer->categories().at( i ).symbol() )
          continue;
        std::unique_ptr<QgsSymbol> symbol( renderer->categories().at( i ).symbol()->clone() );
        symbol->setColor( colors.at( i ) );
        renderer->updateCategorySymbol( i, symbol.release() );
      }
      return true;
    }

    if ( QgsGraduatedSymbolRenderer *renderer = dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) )
    {
      const int count = renderer->ranges().size();
      const QList<QColor> colors = syntheticRampColors( name, count );
      for ( int i = 0; i < count && i < colors.size(); ++i )
      {
        if ( !renderer->ranges().at( i ).symbol() )
          continue;
        std::unique_ptr<QgsSymbol> symbol( renderer->ranges().at( i ).symbol()->clone() );
        symbol->setColor( colors.at( i ) );
        renderer->updateRangeSymbol( i, symbol.release() );
      }
      return true;
    }

    return false;
  }
}

namespace
{
  /**
   * Wszystkie symbole renderera — jeden dla symbolu pojedynczego, po jednym
   * na kategorię przy kategoriach. Dzięki temu znacznik stanu dokłada się
   * RAZEM z kolorowaniem kategorii, a nie zamiast niego.
   */
  QgsSymbolList symbolsOf( QgsVectorLayer *layer )
  {
    if ( !layer || !layer->renderer() )
      return QgsSymbolList();

    QgsRenderContext context;
    return layer->renderer()->symbols( context );
  }

  void repaintStyle( QgsVectorLayer *layer )
  {
    layer->triggerRepaint();
    emit layer->styleChanged();
  }
}

bool QfLayerUtils::addStatusMarker( QgsVectorLayer *layer, const QString &fieldName )
{
  if ( !layer || fieldName.isEmpty() )
    return false;

  if ( layer->geometryType() != Qgis::GeometryType::Polygon )
    return false;

  if ( layer->fields().lookupField( fieldName ) < 0 )
    return false;

  const QgsSymbolList symbols = symbolsOf( layer );
  if ( symbols.isEmpty() )
    return false;

  // Kolor z wartości pola. Wszystko, co nie jest znanym stanem — także pusta
  // wartość — czyta się jako "nie zrobione": brak informacji to nie to samo
  // co informacja o gotowości.
  const QString expression = QStringLiteral(
                               "CASE WHEN \"%1\" = 'KOMPLET' THEN '#66bb6a' "
                               "WHEN \"%1\" = 'CZĘŚCIOWO' THEN '#ffa726' "
                               "ELSE '#ef5350' END" )
                               .arg( fieldName );

  for ( QgsSymbol *symbol : symbols )
  {
    if ( !symbol || symbol->type() != Qgis::SymbolType::Fill )
      continue;

    std::unique_ptr<QgsSimpleMarkerSymbolLayer> marker(
      new QgsSimpleMarkerSymbolLayer( Qgis::MarkerShape::Circle, 3.6 ) );
    marker->setColor( QColor( 239, 83, 80 ) );
    marker->setStrokeColor( QColor( 255, 255, 255 ) );
    marker->setStrokeWidth( 0.4 );
    marker->setDataDefinedProperty( QgsSymbolLayer::Property::FillColor,
                                    QgsProperty::fromExpression( expression ) );

    QgsSymbolLayerList lista;
    lista << marker.release();
    std::unique_ptr<QgsMarkerSymbol> markerSymbol( new QgsMarkerSymbol( lista ) );

    std::unique_ptr<QgsCentroidFillSymbolLayer> centroid( new QgsCentroidFillSymbolLayer() );
    // Centroid geometryczny płatu w kształcie litery C wypada POZA płatem.
    // Punkt na powierzchni zawsze jest w środku — znacznik obok obiektu,
    // do którego należy, byłby gorszy niż brak znacznika.
    centroid->setPointOnSurface( true );
    centroid->setPointOnAllParts( false );
    centroid->setSubSymbol( markerSymbol.release() );

    symbol->appendSymbolLayer( centroid.release() );
  }

  repaintStyle( layer );
  return true;
}

bool QfLayerUtils::addVertexMarkers( QgsVectorLayer *layer, const QColor &color, double size )
{
  if ( !layer )
    return false;

  const Qgis::GeometryType type = layer->geometryType();
  if ( type != Qgis::GeometryType::Polygon && type != Qgis::GeometryType::Line )
    return false;

  const QgsSymbolList symbols = symbolsOf( layer );
  if ( symbols.isEmpty() )
    return false;

  for ( QgsSymbol *symbol : symbols )
  {
    if ( !symbol )
      continue;

    std::unique_ptr<QgsSimpleMarkerSymbolLayer> marker(
      new QgsSimpleMarkerSymbolLayer( Qgis::MarkerShape::Square, size ) );
    marker->setColor( color );
    marker->setStrokeColor( QColor( 0, 0, 0 ) );
    marker->setStrokeWidth( 0.2 );

    QgsSymbolLayerList lista;
    lista << marker.release();
    std::unique_ptr<QgsMarkerSymbol> markerSymbol( new QgsMarkerSymbol( lista ) );

    std::unique_ptr<QgsMarkerLineSymbolLayer> linia( new QgsMarkerLineSymbolLayer() );
    linia->setPlacements( Qgis::MarkerLinePlacement::Vertex );
    linia->setSubSymbol( markerSymbol.release() );

    symbol->appendSymbolLayer( linia.release() );
  }

  repaintStyle( layer );
  return true;
}

namespace
{
  Qgis::MarkerShape shapeFromName( const QString &name )
  {
    if ( name == QLatin1String( "square" ) )
      return Qgis::MarkerShape::Square;
    if ( name == QLatin1String( "diamond" ) )
      return Qgis::MarkerShape::Diamond;
    if ( name == QLatin1String( "triangle" ) )
      return Qgis::MarkerShape::Triangle;
    if ( name == QLatin1String( "cross" ) )
      return Qgis::MarkerShape::Cross2;
    return Qgis::MarkerShape::Circle;
  }

  QString nameFromShape( Qgis::MarkerShape shape )
  {
    switch ( shape )
    {
      case Qgis::MarkerShape::Square:
        return QStringLiteral( "square" );
      case Qgis::MarkerShape::Diamond:
        return QStringLiteral( "diamond" );
      case Qgis::MarkerShape::Triangle:
        return QStringLiteral( "triangle" );
      case Qgis::MarkerShape::Cross2:
        return QStringLiteral( "cross" );
      default:
        return QStringLiteral( "circle" );
    }
  }

  //! Znacznik siedzący w warstwie MarkerLine — jedna droga dla odczytu i zapisu.
  QgsSimpleMarkerSymbolLayer *vertexMarkerOf( QgsSymbol *symbol )
  {
    if ( !symbol )
      return nullptr;

    for ( int i = 0; i < symbol->symbolLayerCount(); ++i )
    {
      QgsMarkerLineSymbolLayer *linia = dynamic_cast<QgsMarkerLineSymbolLayer *>( symbol->symbolLayer( i ) );
      if ( !linia || !linia->subSymbol() )
        continue;

      QgsSymbol *pod = linia->subSymbol();
      if ( pod->symbolLayerCount() < 1 )
        continue;

      if ( QgsSimpleMarkerSymbolLayer *marker = dynamic_cast<QgsSimpleMarkerSymbolLayer *>( pod->symbolLayer( 0 ) ) )
        return marker;
    }
    return nullptr;
  }
}

QVariantMap QfLayerUtils::vertexMarkerConfig( QgsVectorLayer *layer )
{
  QVariantMap result;
  result.insert( QStringLiteral( "present" ), false );
  result.insert( QStringLiteral( "color" ), QColor( 255, 255, 255 ) );
  result.insert( QStringLiteral( "size" ), 1.6 );
  result.insert( QStringLiteral( "shape" ), QStringLiteral( "square" ) );

  const QgsSymbolList symbols = symbolsOf( layer );
  for ( QgsSymbol *symbol : symbols )
  {
    QgsSimpleMarkerSymbolLayer *marker = vertexMarkerOf( symbol );
    if ( !marker )
      continue;

    result.insert( QStringLiteral( "present" ), true );
    result.insert( QStringLiteral( "color" ), marker->fillColor() );
    result.insert( QStringLiteral( "size" ), marker->size() );
    result.insert( QStringLiteral( "shape" ), nameFromShape( marker->shape() ) );
    break;
  }
  return result;
}

bool QfLayerUtils::setVertexMarker( QgsVectorLayer *layer, const QColor &color, double size, const QString &shape )
{
  const QgsSymbolList symbols = symbolsOf( layer );
  if ( symbols.isEmpty() )
    return false;

  bool zmienione = false;
  for ( QgsSymbol *symbol : symbols )
  {
    QgsSimpleMarkerSymbolLayer *marker = vertexMarkerOf( symbol );
    if ( !marker )
      continue;

    if ( color.isValid() )
    {
      marker->setColor( color );
      marker->setFillColor( color );
    }
    if ( size > 0 )
      marker->setSize( size );
    if ( !shape.isEmpty() )
      marker->setShape( shapeFromName( shape ) );

    zmienione = true;
  }

  if ( zmienione )
  {
    layer->triggerRepaint();
    emit layer->styleChanged();
  }
  return zmienione;
}

bool QfLayerUtils::removeExtraSymbolLayers( QgsVectorLayer *layer )
{
  const QgsSymbolList symbols = symbolsOf( layer );
  if ( symbols.isEmpty() )
    return false;

  bool zdjete = false;
  for ( QgsSymbol *symbol : symbols )
  {
    if ( !symbol )
      continue;
    while ( symbol->symbolLayerCount() > 1 )
    {
      symbol->deleteSymbolLayer( symbol->symbolLayerCount() - 1 );
      zdjete = true;
    }
  }

  if ( zdjete )
    repaintStyle( layer );
  return zdjete;
}

QVariantList QfLayerUtils::colorRampNames()
{
  QVariantList result;

  // Rampy syntetyczne na poczatku listy: dane jakosciowe (kategorie) potrzebuja
  // kolorow ROZNYCH, a nie ulozonych w skale. Rampy ciagle robia z 84 kategorii
  // gradient, w ktorym sasiadow nie da sie odroznic.
  result.append( RAMPA_ZLOTY_KAT );
  result.append( RAMPA_LOSOWA_KONTRAST );
  result.append( RAMPA_LOSOWA );

  // [WF-RAMPS] 12.12.2026 — the built-in palettes, then the QGIS style library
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

QVariantList QfLayerUtils::colorRampPreview( const QString &rampName, int count )
{
  QVariantList result;

  if ( isSyntheticRamp( rampName ) )
  {
    const QList<QColor> colors = syntheticRampColors( rampName, count );
    for ( int i = 0; i < colors.size(); ++i )
      result.append( colors.at( i ) );
    return result;
  }

  std::unique_ptr<QgsColorRamp> ramp( rampByName( rampName ) );
  if ( !ramp || count < 2 )
    return result;

  for ( int i = 0; i < count; ++i )
    result.append( ramp->color( static_cast<double>( i ) / ( count - 1 ) ) );
  return result;
}

bool QfLayerUtils::applyColorRamp( QgsVectorLayer *layer, const QString &rampName )
{
  if ( !layer )
    return false;

  if ( isSyntheticRamp( rampName ) )
  {
    if ( !paintClassification( layer, rampName ) )
      return false;
    layer->triggerRepaint();
    emit layer->styleChanged();
    return true;
  }

  std::unique_ptr<QgsColorRamp> ramp( rampByName( rampName ) );
  if ( !ramp )
    return false;

  if ( QgsCategorizedSymbolRenderer *renderer = dynamic_cast<QgsCategorizedSymbolRenderer *>( layer->renderer() ) )
  {
    renderer->updateColorRamp( ramp.release() );
  }
  else if ( QgsGraduatedSymbolRenderer *renderer = dynamic_cast<QgsGraduatedSymbolRenderer *>( layer->renderer() ) )
  {
    renderer->updateColorRamp( ramp.release() );
  }
  else
  {
    return false;
  }

  layer->triggerRepaint();
  emit layer->styleChanged();
  return true;
}

bool QfLayerUtils::setCategorizedRenderer( QgsVectorLayer *layer, const QString &fieldName, const QString &rampName )
{
  if ( !layer || fieldName.isEmpty() )
    return false;

  const int fieldIndex = layer->fields().lookupField( fieldName );
  if ( fieldIndex < 0 )
    return false;

  const QSet<QVariant> uniqueValues = layer->uniqueValues( fieldIndex, 200 );
  if ( uniqueValues.isEmpty() )
    return false;

  QList<QVariant> sortedValues = uniqueValues.values();
  std::sort( sortedValues.begin(), sortedValues.end(), []( const QVariant &a, const QVariant &b ) {
    return a.toString().localeAwareCompare( b.toString() ) < 0;
  } );

  std::unique_ptr<QgsColorRamp> ramp( rampByName( rampName ) );
  // [WF-SYMBOL-INHERIT] every category starts from the current symbol (size, shape)
  std::unique_ptr<QgsSymbol> pattern( templateSymbolOf( layer ) );

  QgsCategoryList categories;
  const int count = sortedValues.size();
  int i = 0;
  for ( const QVariant &value : std::as_const( sortedValues ) )
  {
    std::unique_ptr<QgsSymbol> symbol( pattern ? pattern->clone() : QgsSymbol::defaultSymbol( layer->geometryType() ) );
    if ( !symbol )
      continue;

    if ( ramp )
      symbol->setColor( ramp->color( count > 1 ? static_cast<double>( i ) / ( count - 1 ) : 0.0 ) );

    categories.append( QgsRendererCategory( value, symbol.release(), value.toString() ) );
    ++i;
  }

  if ( categories.isEmpty() )
    return false;

  QgsCategorizedSymbolRenderer *categorized = new QgsCategorizedSymbolRenderer( fieldName, categories );
  if ( pattern )
    categorized->setSourceSymbol( pattern.release() ); // [WF-SYMBOL-INHERIT] for new categories
  layer->setRenderer( categorized );
  layer->triggerRepaint();
  emit layer->styleChanged();
  return true;
}

bool QfLayerUtils::setGraduatedRenderer( QgsVectorLayer *layer, const QString &fieldName, int classCount, const QString &rampName )
{
  if ( !layer || fieldName.isEmpty() || classCount < 2 )
    return false;

  const int fieldIndex = layer->fields().lookupField( fieldName );
  if ( fieldIndex < 0 || !layer->fields().at( fieldIndex ).isNumeric() )
    return false;

  // [WF-SYMBOL-INHERIT] the template is read before the renderer is replaced
  std::unique_ptr<QgsSymbol> symbol( templateSymbolOf( layer ) );
  std::unique_ptr<QgsGraduatedSymbolRenderer> renderer( new QgsGraduatedSymbolRenderer( fieldName ) );
  if ( !symbol )
    return false;
  renderer->setSourceSymbol( symbol.release() );

  std::unique_ptr<QgsColorRamp> ramp( rampByName( rampName ) );
  if ( ramp )
    renderer->setSourceColorRamp( ramp.release() );

  renderer->setClassificationMethod( new QgsClassificationQuantile() );
  QString classificationError;
  renderer->updateClasses( layer, classCount, classificationError );
  if ( !classificationError.isEmpty() )
    qInfo() << QStringLiteral( "Graduated renderer: %1" ).arg( classificationError );

  if ( renderer->ranges().isEmpty() )
    return false;

  layer->setRenderer( renderer.release() );
  layer->triggerRepaint();
  emit layer->styleChanged();
  return true;
}

static QMetaType::Type metaTypeForFieldType( const QString &type )
{
  if ( type == QLatin1String( "integer" ) )
    return QMetaType::Int;
  if ( type == QLatin1String( "real" ) )
    return QMetaType::Double;
  if ( type == QLatin1String( "date" ) )
    return QMetaType::QDate;
  if ( type == QLatin1String( "datetime" ) )
    return QMetaType::QDateTime;
  if ( type == QLatin1String( "bool" ) )
    return QMetaType::Bool;

  return QMetaType::QString;
}

QgsVectorLayer *QfLayerUtils::createEmptyLayer( const QString &filePath, const QString &layerName, const QString &geometryType, const QString &crsAuthId, const QVariantList &fields )
{
  if ( filePath.isEmpty() || layerName.isEmpty() )
    return nullptr;

  const QFileInfo fileInfo( filePath );
  const QString driverName = QgsVectorFileWriter::driverForExtension( fileInfo.suffix() );
  if ( driverName.isEmpty() )
    return nullptr;

  QgsCoordinateReferenceSystem crs( crsAuthId );
  if ( !crs.isValid() )
    crs = QgsProject::instance()->crs();

  const Qgis::WkbType wkbType = QgsWkbTypes::parseType( geometryType );

  QgsFields layerFields;
  QStringList multilineFields;
  for ( const QVariant &entry : fields )
  {
    const QVariantMap fieldMap = entry.toMap();
    const QString name = fieldMap.value( QStringLiteral( "name" ) ).toString().trimmed();
    if ( name.isEmpty() )
      continue;

    const QString type = fieldMap.value( QStringLiteral( "type" ) ).toString();
    QgsField field( name, metaTypeForFieldType( type ) );
    if ( type == QLatin1String( "multiline" ) )
      multilineFields.append( name );

    layerFields.append( field );
  }

  QgsVectorFileWriter::SaveVectorOptions saveOptions;
  saveOptions.fileEncoding = QStringLiteral( "UTF-8" );
  saveOptions.layerName = layerName;
  saveOptions.driverName = driverName;
  saveOptions.datasourceOptions = QgsVectorFileWriter::defaultDatasetOptions( driverName );
  saveOptions.layerOptions = QgsVectorFileWriter::defaultLayerOptions( driverName );

  const bool appendToGeoPackage = driverName == QLatin1String( "GPKG" ) && QFile::exists( filePath );

  // WorkField 23.10.2026 [WF-NEW-LAYER] — NEVER OVERWRITE.
  // With an existing GPKG the writer used CreateOrOverwriteLayer: a new layer
  // named like an existing table silently replaced it, data included. Since
  // new layers now go into the project database (dane.gpkg), that would be
  // a whole layer lost with one tap.
  if ( appendToGeoPackage )
  {
    GDALAllRegister();
    GDALDatasetH dataset = GDALOpenEx( filePath.toUtf8().constData(), GDAL_OF_VECTOR, nullptr, nullptr, nullptr );
    if ( dataset )
    {
      const bool taken = GDALDatasetGetLayerByName( dataset, layerName.toUtf8().constData() ) != nullptr;
      GDALClose( dataset );
      if ( taken )
      {
        qInfo() << QStringLiteral( "Create layer refused: table %1 already exists in %2" ).arg( layerName, filePath );
        return nullptr;
      }
    }
  }
  saveOptions.actionOnExistingFile = appendToGeoPackage
                                       ? QgsVectorFileWriter::CreateOrOverwriteLayer
                                       : QgsVectorFileWriter::CreateOrOverwriteFile;

  QString finalFileName;
  QString finalLayerName;
  std::unique_ptr<QgsVectorFileWriter> writer( QgsVectorFileWriter::create( filePath, layerFields, wkbType, crs, QgsProject::instance()->transformContext(), saveOptions, QgsFeatureSink::RegeneratePrimaryKey, &finalFileName, &finalLayerName ) );

  if ( !writer || writer->hasError() )
  {
    qInfo() << QStringLiteral( "Create layer error: %1" ).arg( writer ? writer->errorMessage() : QStringLiteral( "writer creation failed" ) );
    return nullptr;
  }

  writer.reset();

  QString uri = finalFileName;
  if ( driverName == QLatin1String( "GPKG" ) )
    uri = QStringLiteral( "%1|layername=%2" ).arg( finalFileName, layerName );

  QgsVectorLayer *layer = new QgsVectorLayer( uri, layerName, QStringLiteral( "ogr" ) );
  if ( !layer->isValid() )
  {
    delete layer;
    return nullptr;
  }

  layer->reload();
  layer->updateExtents();

  layer->reload();
  layer->updateExtents();

  for ( const QString &fieldName : std::as_const( multilineFields ) )
  {
    const int index = layer->fields().lookupField( fieldName );
    if ( index < 0 )
      continue;

    QVariantMap config;
    config.insert( QStringLiteral( "IsMultiline" ), true );
    config.insert( QStringLiteral( "UseHtml" ), false );
    layer->setEditorWidgetSetup( index, QgsEditorWidgetSetup( QStringLiteral( "TextEdit" ), config ) );
  }

  return layer;
}

bool QfLayerUtils::setAttachmentField( QgsVectorLayer *layer, const QString &fieldName, const QString &uuidFieldName )
{
  if ( !layer )
    return false;

  const int attachmentIndex = layer->fields().lookupField( fieldName );
  if ( attachmentIndex < 0 )
    return false;

  const int uuidIndex = layer->fields().lookupField( uuidFieldName );
  if ( uuidIndex >= 0 )
  {
    layer->setDefaultValueDefinition( uuidIndex, QgsDefaultValue( QStringLiteral( "uuid('WithoutBraces')" ), false ) );
    layer->setEditorWidgetSetup( uuidIndex, QgsEditorWidgetSetup( QStringLiteral( "Hidden" ), QVariantMap() ) );
  }

  const QString rootExpression = QStringLiteral( "@project_folder || '/' || @layer_name || '/' || if($id > 0, $id, 'new') || '_' || left(\"%1\", 6) || '/'" ).arg( uuidFieldName );

  QVariantMap config;
  config.insert( QStringLiteral( "DocumentViewer" ), 1 );
  config.insert( QStringLiteral( "DocumentViewerHeight" ), 0 );
  config.insert( QStringLiteral( "DocumentViewerWidth" ), 0 );
  config.insert( QStringLiteral( "FileWidget" ), true );
  config.insert( QStringLiteral( "FileWidgetButton" ), true );
  config.insert( QStringLiteral( "FileWidgetFilter" ), QString() );
  config.insert( QStringLiteral( "RelativeStorage" ), 2 );
  config.insert( QStringLiteral( "StorageMode" ), 0 );
  config.insert( QStringLiteral( "StorageType" ), QString() );

  QVariantMap rootPathProperty;
  rootPathProperty.insert( QStringLiteral( "active" ), true );
  rootPathProperty.insert( QStringLiteral( "type" ), 3 );
  rootPathProperty.insert( QStringLiteral( "expression" ), rootExpression );

  QVariantMap properties;
  properties.insert( QStringLiteral( "propertyRootPath" ), rootPathProperty );

  QVariantMap propertyCollection;
  propertyCollection.insert( QStringLiteral( "properties" ), properties );

  config.insert( QStringLiteral( "PropertyCollection" ), propertyCollection );

  layer->setEditorWidgetSetup( attachmentIndex, QgsEditorWidgetSetup( QStringLiteral( "ExternalResource" ), config ) );
  return true;
}

static QgsPalLayerSettings currentLabelSettings( QgsVectorLayer *layer, bool *hasLabeling = nullptr )
{
  if ( hasLabeling )
    *hasLabeling = false;

  if ( !layer )
    return QgsPalLayerSettings();

  if ( const QgsVectorLayerSimpleLabeling *simple = dynamic_cast<const QgsVectorLayerSimpleLabeling *>( layer->labeling() ) )
  {
    if ( hasLabeling )
      *hasLabeling = true;
    return simple->settings();
  }

  return QgsPalLayerSettings();
}

static bool applyLabelSettings( QgsVectorLayer *layer, const QgsPalLayerSettings &settings )
{
  if ( !layer )
    return false;

  layer->setLabeling( new QgsVectorLayerSimpleLabeling( settings ) );
  layer->triggerRepaint();
  emit layer->styleChanged();
  return true;
}

QVariantMap QfLayerUtils::labelSettings( QgsVectorLayer *layer )
{
  QVariantMap result;
  if ( !layer )
    return result;

  bool hasLabeling = false;
  const QgsPalLayerSettings settings = currentLabelSettings( layer, &hasLabeling );
  const QgsTextFormat format = settings.format();

  result.insert( QStringLiteral( "enabled" ), layer->labelsEnabled() );
  result.insert( QStringLiteral( "configured" ), hasLabeling );
  result.insert( QStringLiteral( "field" ), settings.fieldName );
  result.insert( QStringLiteral( "size" ), format.size() );
  result.insert( QStringLiteral( "color" ), format.color() );
  result.insert( QStringLiteral( "bufferEnabled" ), format.buffer().enabled() );
  result.insert( QStringLiteral( "bufferColor" ), format.buffer().color() );
  // [WF-LABEL-DISTANCE] the distance and how it was set
  const QVariant percent = layer->customProperty( QStringLiteral( "workfield/labelDistancePercent" ) );
  result.insert( QStringLiteral( "distance" ), settings.dist );
  result.insert( QStringLiteral( "distanceMode" ), percent.isValid() ? QStringLiteral( "pct" ) : ( settings.distUnits == Qgis::RenderUnit::Pixels ? QStringLiteral( "px" ) : QStringLiteral( "other" ) ) );
  result.insert( QStringLiteral( "distancePercent" ), percent.isValid() ? percent.toDouble() : 0.0 );

  return result;
}

bool QfLayerUtils::setLabelsEnabled( QgsVectorLayer *layer, bool enabled, const QString &fieldName )
{
  if ( !layer )
    return false;

  if ( enabled && !layer->labeling() )
  {
    QgsPalLayerSettings settings;
    settings.fieldName = fieldName.isEmpty() && layer->fields().count() > 0
                           ? layer->fields().at( 0 ).name()
                           : fieldName;
    settings.obstacleSettings().setIsObstacle( true );

    QgsTextFormat format;
    format.setSize( 10 );
    format.setSizeUnit( Qgis::RenderUnit::Points );
    format.setColor( QColor( 0, 0, 0 ) );

    QgsTextBufferSettings buffer;
    buffer.setEnabled( true );
    buffer.setSize( 1 );
    buffer.setColor( QColor( 255, 255, 255 ) );
    format.setBuffer( buffer );

    settings.setFormat( format );
    layer->setLabeling( new QgsVectorLayerSimpleLabeling( settings ) );
  }

  layer->setLabelsEnabled( enabled );
  layer->triggerRepaint();
  emit layer->styleChanged();
  return true;
}

bool QfLayerUtils::setLabelField( QgsVectorLayer *layer, const QString &fieldName )
{
  if ( !layer || fieldName.isEmpty() )
    return false;

  QgsPalLayerSettings settings = currentLabelSettings( layer );
  settings.fieldName = fieldName;
  return applyLabelSettings( layer, settings );
}

bool QfLayerUtils::setLabelSize( QgsVectorLayer *layer, double size )
{
  if ( !layer || size <= 0 )
    return false;

  QgsPalLayerSettings settings = currentLabelSettings( layer );
  QgsTextFormat format = settings.format();
  format.setSize( size );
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

bool QfLayerUtils::setLabelColor( QgsVectorLayer *layer, const QColor &color )
{
  if ( !layer || !color.isValid() )
    return false;

  QgsPalLayerSettings settings = currentLabelSettings( layer );
  QgsTextFormat format = settings.format();
  format.setColor( color );
  settings.setFormat( format );
  return applyLabelSettings( layer, settings );
}

bool QfLayerUtils::setLabelBuffer( QgsVectorLayer *layer, bool enabled, const QColor &color )
{
  if ( !layer )
    return false;

  QgsPalLayerSettings settings = currentLabelSettings( layer );
  QgsTextFormat format = settings.format();

  QgsTextBufferSettings buffer = format.buffer();
  buffer.setEnabled( enabled );
  if ( color.isValid() )
    buffer.setColor( color );
  if ( buffer.size() <= 0 )
    buffer.setSize( 1 );

  format.setBuffer( buffer );
  settings.setFormat( format );
  return applyLabelSettings( layer, settings );
}

QString QfLayerUtils::loadStyleFromFile( QgsMapLayer *layer, const QString &filePath )
{
  if ( !layer )
    return QObject::tr( "No layer" );

  if ( !QFile::exists( filePath ) )
    return QObject::tr( "File not found" );

  bool ok = false;
  const QString message = layer->loadNamedStyle( filePath, ok );

  if ( !ok )
    return message.isEmpty() ? QObject::tr( "Could not load style" ) : message;

  layer->triggerRepaint();
  emit layer->styleChanged();
  return QString();
}

QString QfLayerUtils::saveStyleToFile( QgsMapLayer *layer, const QString &filePath )
{
  if ( !layer )
    return QObject::tr( "No layer" );

  bool ok = false;
  const QString message = layer->saveNamedStyle( filePath, ok );

  if ( !ok )
    return message.isEmpty() ? QObject::tr( "Could not save style" ) : message;

  return QString();
}

QVariantList QfLayerUtils::availableStyleFiles( QgsMapLayer *layer )
{
  QVariantList result;
  if ( !layer )
    return result;

  QStringList directories;

  const QString source = layer->publicSource();
  const QString cleanSource = source.split( QStringLiteral( "|" ) ).first();
  const QFileInfo sourceInfo( cleanSource );
  if ( sourceInfo.exists() )
    directories.append( sourceInfo.absolutePath() );

  const QString projectPath = QgsProject::instance()->homePath();
  if ( !projectPath.isEmpty() && !directories.contains( projectPath ) )
    directories.append( projectPath );

  const QString stylesPath = projectPath + QStringLiteral( "/styles" );
  if ( QDir( stylesPath ).exists() )
    directories.append( stylesPath );

  QSet<QString> seen;
  for ( const QString &directory : std::as_const( directories ) )
  {
    QDir dir( directory );
    const QStringList files = dir.entryList( QStringList() << QStringLiteral( "*.qml" ), QDir::Files, QDir::Name );
    for ( const QString &file : files )
    {
      const QString absolute = dir.absoluteFilePath( file );
      if ( seen.contains( absolute ) )
        continue;
      seen.insert( absolute );

      QVariantMap entry;
      entry.insert( QStringLiteral( "name" ), file );
      entry.insert( QStringLiteral( "path" ), absolute );
      result.append( entry );
    }
  }

  return result;
}

bool QfLayerUtils::canEditFields( QgsVectorLayer *layer )
{
  if ( !layer || !layer->dataProvider() )
    return false;

  const Qgis::VectorProviderCapabilities caps = layer->dataProvider()->capabilities();
  return caps.testFlag( Qgis::VectorProviderCapability::AddAttributes )
         && caps.testFlag( Qgis::VectorProviderCapability::DeleteAttributes );
}

QString QfLayerUtils::addLayerField( QgsVectorLayer *layer, const QString &name, const QString &type )
{
  if ( !layer )
    return QObject::tr( "No layer" );

  const QString trimmed = name.trimmed();
  if ( trimmed.isEmpty() )
    return QObject::tr( "Field name is empty" );

  if ( layer->fields().lookupField( trimmed ) >= 0 )
    return QObject::tr( "Field already exists" );

  if ( !canEditFields( layer ) )
    return QObject::tr( "This layer does not support adding fields" );

  QgsField field( trimmed, metaTypeForFieldType( type ) );

  if ( !layer->dataProvider()->addAttributes( QList<QgsField>() << field ) )
    return QObject::tr( "Could not add the field" );

  layer->updateFields();

  if ( type == QLatin1String( "multiline" ) )
  {
    const int index = layer->fields().lookupField( trimmed );
    if ( index >= 0 )
    {
      QVariantMap config;
      config.insert( QStringLiteral( "IsMultiline" ), true );
      config.insert( QStringLiteral( "UseHtml" ), false );
      layer->setEditorWidgetSetup( index, QgsEditorWidgetSetup( QStringLiteral( "TextEdit" ), config ) );
    }
  }

  emit layer->styleChanged();
  return QString();
}

QString QfLayerUtils::removeLayerField( QgsVectorLayer *layer, const QString &fieldName )
{
  if ( !layer )
    return QObject::tr( "No layer" );

  const int index = layer->fields().lookupField( fieldName );
  if ( index < 0 )
    return QObject::tr( "Field not found" );

  if ( !canEditFields( layer ) )
    return QObject::tr( "This layer does not support removing fields" );

  // [WF-JOURNAL] 24.10.2026: the journal triggers name the columns and SQLite
  // refuses to drop one they use — they step aside for the removal and come
  // back right after, with the new list of columns
  const QString journalGpkg = JournalUtils::gpkgPath( layer );
  const QVariantMap sourceParts = QgsProviderRegistry::instance()->decodeUri( layer->providerType(), layer->source() );
  const QString table = sourceParts.value( QStringLiteral( "layerName" ) ).toString();
  if ( !journalGpkg.isEmpty() && !table.isEmpty() )
    JournalUtils::dropTriggers( journalGpkg, table );
  const bool removed = layer->dataProvider()->deleteAttributes( QgsAttributeIds() << index );
  if ( !journalGpkg.isEmpty() && !table.isEmpty() )
    JournalUtils::install( journalGpkg, table );
  if ( !removed )
    return QObject::tr( "Could not remove the field" );

  layer->updateFields();
  emit layer->styleChanged();
  return QString();
}

QgsRasterLayer *QfLayerUtils::createXyzLayer( const QString &url, const QString &name, int maxZoom )
{
  if ( url.isEmpty() )
    return nullptr;

  const QString encoded = QString::fromLatin1( QUrl::toPercentEncoding( url, ":/" ) );

  const QString uri = QStringLiteral( "type=xyz&tilePixelRatio=1&url=" ) + encoded
                      + QStringLiteral( "&zmax=" ) + QString::number( maxZoom )
                      + QStringLiteral( "&zmin=0&crs=EPSG3857" );

  QgsRasterLayer *layer = new QgsRasterLayer( uri, name, QStringLiteral( "wms" ) );
  if ( !layer->isValid() )
  {
    delete layer;
    return nullptr;
  }

  return layer;
}

QgsRasterLayer *QfLayerUtils::createWmsLayer( const QString &url, const QString &name, const QString &layers, const QString &crs, const QString &format )
{
  if ( url.isEmpty() || layers.isEmpty() )
    return nullptr;

  QgsDataSourceUri dataSource;
  dataSource.setParam( QStringLiteral( "url" ), url );
  dataSource.setParam( QStringLiteral( "format" ), format );
  dataSource.setParam( QStringLiteral( "crs" ), crs );
  const QStringList layerList = layers.split( ',', Qt::SkipEmptyParts );
  for ( const QString &l : layerList )
  {
    dataSource.setParam( QStringLiteral( "layers" ), l.trimmed() );
    dataSource.setParam( QStringLiteral( "styles" ), QString() );
  }

  QgsRasterLayer *layer = new QgsRasterLayer( dataSource.encodedUri(), name, QStringLiteral( "wms" ) );
  if ( !layer->isValid() )
  {
    qInfo() << QStringLiteral( "WMS layer error [%1 / %2]: %3" ).arg( name, layers, layer->error().summary() );
    delete layer;
    return nullptr;
  }

  return layer;
}

QgsRasterLayer *QfLayerUtils::createWmtsLayer( const QString &url, const QString &name, const QString &layer, const QString &tileMatrixSet, const QString &crs, const QString &format )
{
  if ( url.isEmpty() || layer.isEmpty() )
    return nullptr;

  QgsDataSourceUri dataSource;
  dataSource.setParam( QStringLiteral( "url" ), url );
  dataSource.setParam( QStringLiteral( "format" ), format );
  dataSource.setParam( QStringLiteral( "crs" ), crs );
  dataSource.setParam( QStringLiteral( "layers" ), layer );
  dataSource.setParam( QStringLiteral( "styles" ), QStringLiteral( "default" ) );
  dataSource.setParam( QStringLiteral( "tileMatrixSet" ), tileMatrixSet );

  QgsRasterLayer *result = new QgsRasterLayer( dataSource.encodedUri(), name, QStringLiteral( "wms" ) );
  if ( !result->isValid() )
  {
    qInfo() << QStringLiteral( "WMTS layer error: %1" ).arg( result->error().summary() );
    delete result;
    return nullptr;
  }

  return result;
}

QVariantList QfLayerUtils::wmsLayerNames( const QString &url )
{
  QVariantList result;
  if ( url.isEmpty() )
    return result;

  QUrl capabilitiesUrl( url );
  QUrlQuery query( capabilitiesUrl );
  query.removeQueryItem( QStringLiteral( "service" ) );
  query.removeQueryItem( QStringLiteral( "request" ) );
  query.addQueryItem( QStringLiteral( "service" ), QStringLiteral( "WMS" ) );
  query.addQueryItem( QStringLiteral( "request" ), QStringLiteral( "GetCapabilities" ) );
  capabilitiesUrl.setQuery( query );

  QgsBlockingNetworkRequest request;
  QNetworkRequest networkRequest( capabilitiesUrl );
  networkRequest.setHeader( QNetworkRequest::UserAgentHeader, QStringLiteral( "Mozilla/5.0 QGIS" ) );

  if ( request.get( networkRequest ) != QgsBlockingNetworkRequest::NoError )
  {
    qInfo() << QStringLiteral( "GetCapabilities failed: %1" ).arg( request.errorMessage() );
    return result;
  }

  QDomDocument document;
  if ( !document.setContent( request.reply().content() ) )
    return result;

  const QDomNodeList layers = document.elementsByTagName( QStringLiteral( "Layer" ) );
  for ( int i = 0; i < layers.count(); ++i )
  {
    const QDomElement layer = layers.at( i ).toElement();

    const QDomNodeList names = layer.elementsByTagName( QStringLiteral( "Name" ) );
    if ( names.isEmpty() )
      continue;

    // only direct children count, otherwise parent layers pick up child names
    QString name;
    for ( int j = 0; j < names.count(); ++j )
    {
      if ( names.at( j ).parentNode() == layer )
      {
        name = names.at( j ).toElement().text();
        break;
      }
    }

    if ( name.isEmpty() )
      continue;

    QString title = name;
    const QDomNodeList titles = layer.elementsByTagName( QStringLiteral( "Title" ) );
    for ( int j = 0; j < titles.count(); ++j )
    {
      if ( titles.at( j ).parentNode() == layer )
      {
        title = titles.at( j ).toElement().text();
        break;
      }
    }

    QVariantMap entry;
    entry.insert( QStringLiteral( "name" ), name );
    entry.insert( QStringLiteral( "title" ), title == name ? name : QStringLiteral( "%1 (%2)" ).arg( title, name ) );
    result.append( entry );
  }

  return result;
}

QgsVectorLayer *QfLayerUtils::createWfsLayer( const QString &url, const QString &name, const QString &typeName, const QString &crs, bool onlyVisibleExtent )
{
  if ( url.isEmpty() || typeName.isEmpty() )
    return nullptr;

  QgsDataSourceUri dataSource;
  dataSource.setParam( QStringLiteral( "url" ), url );
  dataSource.setParam( QStringLiteral( "typename" ), typeName );
  dataSource.setParam( QStringLiteral( "srsname" ), crs );
  dataSource.setParam( QStringLiteral( "version" ), QStringLiteral( "auto" ) );
  dataSource.setParam( QStringLiteral( "pagingEnabled" ), QStringLiteral( "true" ) );

  if ( onlyVisibleExtent )
    dataSource.setParam( QStringLiteral( "restrictToRequestBBOX" ), QStringLiteral( "1" ) );

  QgsVectorLayer *layer = new QgsVectorLayer( dataSource.uri(), name, QStringLiteral( "WFS" ) );
  if ( !layer->isValid() )
  {
    qInfo() << QStringLiteral( "WFS layer error: %1" ).arg( layer->error().summary() );
    delete layer;
    return nullptr;
  }

  return layer;
}

QVariantList QfLayerUtils::wfsTypeNames( const QString &url )
{
  QVariantList result;
  if ( url.isEmpty() )
    return result;

  QgsDataSourceUri dataSource;
  dataSource.setParam( QStringLiteral( "url" ), url );

  const QList<QgsProviderSublayerDetails> sublayers = QgsProviderRegistry::instance()->querySublayers( dataSource.uri() );
  for ( const QgsProviderSublayerDetails &detail : sublayers )
  {
    QVariantMap entry;
    entry.insert( QStringLiteral( "name" ), detail.name() );
    entry.insert( QStringLiteral( "title" ), detail.description().isEmpty() ? detail.name() : detail.description() );
    result.append( entry );
  }

  return result;
}


QgsVectorLayer *QfLayerUtils::vectorLayerByName( QgsProject *project, const QString &name )
{
  if ( !project )
    return nullptr;

  const QList<QgsMapLayer *> layers = project->mapLayers().values();

  // 1. exact name match
  for ( QgsMapLayer *layer : layers )
  {
    if ( QgsVectorLayer *vectorLayer = qobject_cast<QgsVectorLayer *>( layer ) )
    {
      if ( vectorLayer->name() == name )
        return vectorLayer;
    }
  }

  // 2. tolerant match: QGIS "file — layer" naming or provider layername= token
  for ( QgsMapLayer *layer : layers )
  {
    QgsVectorLayer *vectorLayer = qobject_cast<QgsVectorLayer *>( layer );
    if ( !vectorLayer )
      continue;

    if ( vectorLayer->name().endsWith( QStringLiteral( " \u2014 " ) + name ) || vectorLayer->name().endsWith( QStringLiteral( " - " ) + name ) )
      return vectorLayer;

    const QString source = vectorLayer->source();
    const QString token = QStringLiteral( "layername=" ) + name;
    const int idx = source.indexOf( token );
    if ( idx >= 0 )
    {
      const int after = idx + token.length();
      if ( after >= source.length() || source.at( after ) == QLatin1Char( '|' ) )
        return vectorLayer;
    }
  }
  return nullptr;
}
