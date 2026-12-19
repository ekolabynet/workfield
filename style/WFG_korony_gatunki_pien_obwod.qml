<!DOCTYPE qgis PUBLIC 'http://mrcc.com/qgis.dtd' 'SYSTEM'>
<qgis styleCategories="Symbology|Labeling" labelsEnabled="1" version="3.34.4-Prizren">
  <renderer-v2 type="singleSymbol" referencescale="-1" forceraster="0" symbollevels="0" enableorderby="1">
    <symbols>
      <symbol type="marker" frame_rate="10" clip_to_extent="1" alpha="1" force_rhr="0" name="0" is_animated="0">
        <data_defined_properties>
          <Option type="Map">
            <Option type="QString" name="name" value=""/>
            <Option name="properties"/>
            <Option type="QString" name="type" value="collection"/>
          </Option>
        </data_defined_properties>
        <layer enabled="1" class="GeometryGenerator" id="{ce8c92c6-8abb-429b-98a4-23af24a2795b}" pass="0" locked="0">
          <Option type="Map">
            <Option type="QString" name="SymbolType" value="Fill"/>
            <Option type="QString" name="geometryModifier" value="with_variable('kor_t', array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), with_variable('kor_m', regexp_matches(@kor_t, '(?i)(\\d+(?:[.,]\\d+)?)\\s*m\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_l', regexp_matches(@kor_t, '(?i)(\\d+(?:[.,]\\d+)?)\\s*(?:°|º|˚|st\\.?)\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_d', CASE WHEN @kor_m[0] IS NOT NULL THEN to_real(replace(@kor_m[0],',','.')) WHEN @kor_l[0] IS NOT NULL THEN coalesce(to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.')),0) * tan(radians(min(to_real(replace(@kor_l[0],',','.')),75))) ELSE 0 END, with_variable('kor_k', upper(coalesce(@kor_m[1], @kor_l[1], '')), with_variable('kor_dx', CASE WHEN @kor_k='E' THEN @kor_d WHEN @kor_k='W' THEN -@kor_d WHEN @kor_k IN ('NE','SE') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('NW','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_dy', CASE WHEN @kor_k='N' THEN @kor_d WHEN @kor_k='S' THEN -@kor_d WHEN @kor_k IN ('NE','NW') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('SE','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_r', to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_srednicy,''))>0, @korona_pole_srednicy, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'kor') and not regexp_match(lower(@element),'wys') and regexp_match(lower(@element),'sred|redn|diam|sr|(^|_)d($|_)')))))),',','.'))/2, if(@kor_r > 0, translate(buffer($geometry, @kor_r, 24), @kor_dx, @kor_dy), NULL)))))))))"/>
            <Option type="QString" name="units" value="MapUnit"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option type="QString" name="name" value=""/>
              <Option name="properties"/>
              <Option type="QString" name="type" value="collection"/>
            </Option>
          </data_defined_properties>
          <symbol type="fill" frame_rate="10" clip_to_extent="1" alpha="0.35" force_rhr="0" name="@0@0" is_animated="0">
            <data_defined_properties>
              <Option type="Map">
                <Option type="QString" name="name" value=""/>
                <Option name="properties"/>
                <Option type="QString" name="type" value="collection"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" class="SimpleFill" id="{8c540c2e-c570-45d0-9452-97584519a564}" pass="0" locked="0">
              <Option type="Map">
                <Option type="QString" name="border_width_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="color" value="76,175,80,255"/>
                <Option type="QString" name="joinstyle" value="round"/>
                <Option type="QString" name="offset" value="0,0"/>
                <Option type="QString" name="offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="offset_unit" value="MM"/>
                <Option type="QString" name="outline_color" value="35,35,35,255"/>
                <Option type="QString" name="outline_style" value="no"/>
                <Option type="QString" name="outline_width" value="0"/>
                <Option type="QString" name="outline_width_unit" value="MM"/>
                <Option type="QString" name="style" value="solid"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option type="QString" name="name" value=""/>
                  <Option type="Map" name="properties">
                    <Option type="Map" name="fillColor">
                      <Option type="bool" name="active" value="true"/>
                      <Option type="QString" name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '161,110,70,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '76,175,80,255' WHEN regexp_match(@gat,'acer|klon') THEN '27,94,32,255' ELSE '120,144,156,255' END)"/>
                      <Option type="int" name="type" value="3"/>
                    </Option>
                  </Option>
                  <Option type="QString" name="type" value="collection"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" class="GeometryGenerator" id="{0b3b4f14-3f96-4a43-866c-cb78dbf65a11}" pass="0" locked="0">
          <Option type="Map">
            <Option type="QString" name="SymbolType" value="Line"/>
            <Option type="QString" name="geometryModifier" value="with_variable('kor_t', array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), with_variable('kor_m', regexp_matches(@kor_t, '(?i)(\\d+(?:[.,]\\d+)?)\\s*m\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_l', regexp_matches(@kor_t, '(?i)(\\d+(?:[.,]\\d+)?)\\s*(?:°|º|˚|st\\.?)\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_d', CASE WHEN @kor_m[0] IS NOT NULL THEN to_real(replace(@kor_m[0],',','.')) WHEN @kor_l[0] IS NOT NULL THEN coalesce(to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.')),0) * tan(radians(min(to_real(replace(@kor_l[0],',','.')),75))) ELSE 0 END, with_variable('kor_k', upper(coalesce(@kor_m[1], @kor_l[1], '')), with_variable('kor_dx', CASE WHEN @kor_k='E' THEN @kor_d WHEN @kor_k='W' THEN -@kor_d WHEN @kor_k IN ('NE','SE') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('NW','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_dy', CASE WHEN @kor_k='N' THEN @kor_d WHEN @kor_k='S' THEN -@kor_d WHEN @kor_k IN ('NE','NW') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('SE','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_r', to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_srednicy,''))>0, @korona_pole_srednicy, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'kor') and not regexp_match(lower(@element),'wys') and regexp_match(lower(@element),'sred|redn|diam|sr|(^|_)d($|_)')))))),',','.'))/2, if(@kor_r > 0, boundary(translate(buffer($geometry, @kor_r, 24), @kor_dx, @kor_dy)), NULL)))))))))"/>
            <Option type="QString" name="units" value="MapUnit"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option type="QString" name="name" value=""/>
              <Option name="properties"/>
              <Option type="QString" name="type" value="collection"/>
            </Option>
          </data_defined_properties>
          <symbol type="line" frame_rate="10" clip_to_extent="1" alpha="1" force_rhr="0" name="@0@1" is_animated="0">
            <data_defined_properties>
              <Option type="Map">
                <Option type="QString" name="name" value=""/>
                <Option name="properties"/>
                <Option type="QString" name="type" value="collection"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" class="SimpleLine" id="{bf3edd44-0b75-49d3-91ab-c72f7f410490}" pass="0" locked="0">
              <Option type="Map">
                <Option type="QString" name="align_dash_pattern" value="0"/>
                <Option type="QString" name="capstyle" value="round"/>
                <Option type="QString" name="customdash" value="5;2"/>
                <Option type="QString" name="customdash_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="customdash_unit" value="MM"/>
                <Option type="QString" name="dash_pattern_offset" value="0"/>
                <Option type="QString" name="dash_pattern_offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="dash_pattern_offset_unit" value="MM"/>
                <Option type="QString" name="draw_inside_polygon" value="0"/>
                <Option type="QString" name="joinstyle" value="round"/>
                <Option type="QString" name="line_color" value="56,142,60,255"/>
                <Option type="QString" name="line_style" value="solid"/>
                <Option type="QString" name="line_width" value="0.5"/>
                <Option type="QString" name="line_width_unit" value="MM"/>
                <Option type="QString" name="offset" value="0"/>
                <Option type="QString" name="offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="offset_unit" value="MM"/>
                <Option type="QString" name="ring_filter" value="0"/>
                <Option type="QString" name="trim_distance_end" value="0"/>
                <Option type="QString" name="trim_distance_end_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="trim_distance_end_unit" value="MM"/>
                <Option type="QString" name="trim_distance_start" value="0"/>
                <Option type="QString" name="trim_distance_start_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="trim_distance_start_unit" value="MM"/>
                <Option type="QString" name="tweak_dash_pattern_on_corners" value="0"/>
                <Option type="QString" name="use_custom_dash" value="0"/>
                <Option type="QString" name="width_map_unit_scale" value="3x:0,0,0,0,0,0"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option type="QString" name="name" value=""/>
                  <Option type="Map" name="properties">
                    <Option type="Map" name="outlineColor">
                      <Option type="bool" name="active" value="true"/>
                      <Option type="QString" name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '109,76,45,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '46,125,50,255' WHEN regexp_match(@gat,'acer|klon') THEN '10,60,15,255' ELSE '84,110,122,255' END)"/>
                      <Option type="int" name="type" value="3"/>
                    </Option>
                    <Option type="Map" name="outlineStyle">
                      <Option type="bool" name="active" value="true"/>
                      <Option type="QString" name="expression" value="if(regexp_match(array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), '(?i)(^|[^a-z])tmp([^a-z]|$)'), 'dash', 'solid')"/>
                      <Option type="int" name="type" value="3"/>
                    </Option>
                  </Option>
                  <Option type="QString" name="type" value="collection"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" class="GeometryGenerator" id="{b34c756d-cf45-40da-b77f-6226dd8eca8d}" pass="0" locked="0">
          <Option type="Map">
            <Option type="QString" name="SymbolType" value="Line"/>
            <Option type="QString" name="geometryModifier" value="with_variable('kor_t', array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), with_variable('kor_m', regexp_matches(@kor_t, '(?i)(\\d+(?:[.,]\\d+)?)\\s*m\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_l', regexp_matches(@kor_t, '(?i)(\\d+(?:[.,]\\d+)?)\\s*(?:°|º|˚|st\\.?)\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_d', CASE WHEN @kor_m[0] IS NOT NULL THEN to_real(replace(@kor_m[0],',','.')) WHEN @kor_l[0] IS NOT NULL THEN coalesce(to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.')),0) * tan(radians(min(to_real(replace(@kor_l[0],',','.')),75))) ELSE 0 END, with_variable('kor_k', upper(coalesce(@kor_m[1], @kor_l[1], '')), with_variable('kor_dx', CASE WHEN @kor_k='E' THEN @kor_d WHEN @kor_k='W' THEN -@kor_d WHEN @kor_k IN ('NE','SE') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('NW','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_dy', CASE WHEN @kor_k='N' THEN @kor_d WHEN @kor_k='S' THEN -@kor_d WHEN @kor_k IN ('NE','NW') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('SE','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, if(@kor_dx &lt;> 0 or @kor_dy &lt;> 0, make_line($geometry, translate($geometry, @kor_dx, @kor_dy)), NULL))))))))"/>
            <Option type="QString" name="units" value="MapUnit"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option type="QString" name="name" value=""/>
              <Option name="properties"/>
              <Option type="QString" name="type" value="collection"/>
            </Option>
          </data_defined_properties>
          <symbol type="line" frame_rate="10" clip_to_extent="1" alpha="1" force_rhr="0" name="@0@2" is_animated="0">
            <data_defined_properties>
              <Option type="Map">
                <Option type="QString" name="name" value=""/>
                <Option name="properties"/>
                <Option type="QString" name="type" value="collection"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" class="SimpleLine" id="{df8bb9b9-5341-4c87-8101-aeee4d4c45aa}" pass="0" locked="0">
              <Option type="Map">
                <Option type="QString" name="align_dash_pattern" value="0"/>
                <Option type="QString" name="capstyle" value="round"/>
                <Option type="QString" name="customdash" value="5;2"/>
                <Option type="QString" name="customdash_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="customdash_unit" value="MM"/>
                <Option type="QString" name="dash_pattern_offset" value="0"/>
                <Option type="QString" name="dash_pattern_offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="dash_pattern_offset_unit" value="MM"/>
                <Option type="QString" name="draw_inside_polygon" value="0"/>
                <Option type="QString" name="joinstyle" value="round"/>
                <Option type="QString" name="line_color" value="56,142,60,255"/>
                <Option type="QString" name="line_style" value="dash"/>
                <Option type="QString" name="line_width" value="0.35"/>
                <Option type="QString" name="line_width_unit" value="MM"/>
                <Option type="QString" name="offset" value="0"/>
                <Option type="QString" name="offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="offset_unit" value="MM"/>
                <Option type="QString" name="ring_filter" value="0"/>
                <Option type="QString" name="trim_distance_end" value="0"/>
                <Option type="QString" name="trim_distance_end_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="trim_distance_end_unit" value="MM"/>
                <Option type="QString" name="trim_distance_start" value="0"/>
                <Option type="QString" name="trim_distance_start_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="trim_distance_start_unit" value="MM"/>
                <Option type="QString" name="tweak_dash_pattern_on_corners" value="0"/>
                <Option type="QString" name="use_custom_dash" value="0"/>
                <Option type="QString" name="width_map_unit_scale" value="3x:0,0,0,0,0,0"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option type="QString" name="name" value=""/>
                  <Option type="Map" name="properties">
                    <Option type="Map" name="outlineColor">
                      <Option type="bool" name="active" value="true"/>
                      <Option type="QString" name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '109,76,45,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '46,125,50,255' WHEN regexp_match(@gat,'acer|klon') THEN '10,60,15,255' ELSE '84,110,122,255' END)"/>
                      <Option type="int" name="type" value="3"/>
                    </Option>
                  </Option>
                  <Option type="QString" name="type" value="collection"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" class="GeometryGenerator" id="{a8a6a3bd-f127-45c8-994d-47f91ab8e354}" pass="0" locked="0">
          <Option type="Map">
            <Option type="QString" name="SymbolType" value="Fill"/>
            <Option type="QString" name="geometryModifier" value="with_variable('pn_c', replace(coalesce(to_string(attribute(if(length(coalesce(@pien_pole_obwodu,''))>0, @pien_pole_obwodu, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'obw|circ|perim')))))),''),',','.'), with_variable('pn_v', array_filter(array_foreach(array_filter(string_to_array(trim(regexp_replace(@pn_c,'[^0-9.]+',' ')),' '), regexp_match(@element,'^[0-9]+([.][0-9]+)?$')), to_real(@element)), @element > 0), with_variable('pn_d', if(coalesce(array_length(@pn_v),0) > 0, sqrt(array_sum(array_foreach(@pn_v, @element * @element))) / pi() / 100, 0), if(@pn_d > 0, buffer($geometry, max(@pn_d / 2 * coalesce(to_real(@pien_przewymiarowanie), 3), 0.08), 16), NULL))))"/>
            <Option type="QString" name="units" value="MapUnit"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option type="QString" name="name" value=""/>
              <Option name="properties"/>
              <Option type="QString" name="type" value="collection"/>
            </Option>
          </data_defined_properties>
          <symbol type="fill" frame_rate="10" clip_to_extent="1" alpha="1" force_rhr="0" name="@0@3" is_animated="0">
            <data_defined_properties>
              <Option type="Map">
                <Option type="QString" name="name" value=""/>
                <Option name="properties"/>
                <Option type="QString" name="type" value="collection"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" class="SimpleFill" id="{e243e3da-8d6b-48af-a61f-375a97246a78}" pass="0" locked="0">
              <Option type="Map">
                <Option type="QString" name="border_width_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="color" value="121,85,72,255"/>
                <Option type="QString" name="joinstyle" value="round"/>
                <Option type="QString" name="offset" value="0,0"/>
                <Option type="QString" name="offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="offset_unit" value="MM"/>
                <Option type="QString" name="outline_color" value="62,39,35,255"/>
                <Option type="QString" name="outline_style" value="solid"/>
                <Option type="QString" name="outline_width" value="0.3"/>
                <Option type="QString" name="outline_width_unit" value="MM"/>
                <Option type="QString" name="style" value="solid"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option type="QString" name="name" value=""/>
                  <Option type="Map" name="properties">
                    <Option type="Map" name="outlineStyle">
                      <Option type="bool" name="active" value="true"/>
                      <Option type="QString" name="expression" value="if(regexp_match(array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), '(?i)(^|[^a-z])tmp([^a-z]|$)'), 'dash', 'solid')"/>
                      <Option type="int" name="type" value="3"/>
                    </Option>
                  </Option>
                  <Option type="QString" name="type" value="collection"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" class="SimpleMarker" id="{e05e2517-d6d7-4fd7-9ab9-68400872738a}" pass="0" locked="0">
          <Option type="Map">
            <Option type="QString" name="angle" value="0"/>
            <Option type="QString" name="cap_style" value="square"/>
            <Option type="QString" name="color" value="56,142,60,255"/>
            <Option type="QString" name="horizontal_anchor_point" value="1"/>
            <Option type="QString" name="joinstyle" value="round"/>
            <Option type="QString" name="name" value="circle"/>
            <Option type="QString" name="offset" value="0,0"/>
            <Option type="QString" name="offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
            <Option type="QString" name="offset_unit" value="MM"/>
            <Option type="QString" name="outline_color" value="255,255,255,255"/>
            <Option type="QString" name="outline_style" value="solid"/>
            <Option type="QString" name="outline_width" value="0.3"/>
            <Option type="QString" name="outline_width_map_unit_scale" value="3x:0,0,0,0,0,0"/>
            <Option type="QString" name="outline_width_unit" value="MM"/>
            <Option type="QString" name="scale_method" value="diameter"/>
            <Option type="QString" name="size" value="1.4"/>
            <Option type="QString" name="size_map_unit_scale" value="3x:0,0,0,0,0,0"/>
            <Option type="QString" name="size_unit" value="MM"/>
            <Option type="QString" name="vertical_anchor_point" value="1"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option type="QString" name="name" value=""/>
              <Option type="Map" name="properties">
                <Option type="Map" name="fillColor">
                  <Option type="bool" name="active" value="true"/>
                  <Option type="QString" name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '109,76,45,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '46,125,50,255' WHEN regexp_match(@gat,'acer|klon') THEN '10,60,15,255' ELSE '84,110,122,255' END)"/>
                  <Option type="int" name="type" value="3"/>
                </Option>
              </Option>
              <Option type="QString" name="type" value="collection"/>
            </Option>
          </data_defined_properties>
        </layer>
      </symbol>
    </symbols>
    <rotation/>
    <sizescale/>
    <orderby>
      <orderByClause nullsFirst="1" asc="1">to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.'))</orderByClause>
    </orderby>
  </renderer-v2>
  <selection mode="Default">
    <selectionColor invalid="1"/>
  </selection>
  <labeling type="simple">
    <settings calloutType="simple">
      <text-style fontSizeUnit="Point" textOrientation="horizontal" previewBkgrdColor="255,255,255,255" fontLetterSpacing="0" fontFamily="Sans" fontUnderline="0" fontSize="9" capitalization="0" fontWordSpacing="0" namedStyle="" blendMode="0" fontStrikeout="0" multilineHeight="1" fieldName="with_variable('o', trim(coalesce(to_string(attribute(if(length(coalesce(@pien_pole_obwodu,''))>0, @pien_pole_obwodu, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'obw|circ|perim')))))),'')), if(length(@o)>0, @o, NULL))" forcedBold="0" isExpression="1" forcedItalic="0" multilineHeightUnit="Percentage" textColor="62,39,35,255" fontWeight="50" useSubstitutions="0" legendString="Aa" textOpacity="1" fontSizeMapUnitScale="3x:0,0,0,0,0,0" fontItalic="0" fontKerning="1" allowHtml="0">
        <families/>
        <text-buffer bufferColor="255,255,255,255" bufferSizeUnits="MM" bufferDraw="1" bufferBlendMode="0" bufferNoFill="1" bufferSizeMapUnitScale="3x:0,0,0,0,0,0" bufferOpacity="1" bufferJoinStyle="128" bufferSize="1"/>
        <text-mask maskEnabled="0" maskSize="1.5" maskType="0" maskSizeUnits="MM" maskedSymbolLayers="" maskSizeMapUnitScale="3x:0,0,0,0,0,0" maskOpacity="1" maskJoinStyle="128"/>
        <background shapeDraw="0" shapeSizeUnit="MM" shapeRadiiY="0" shapeRotationType="0" shapeOffsetUnit="MM" shapeOffsetY="0" shapeOffsetMapUnitScale="3x:0,0,0,0,0,0" shapeFillColor="255,255,255,255" shapeBorderColor="128,128,128,255" shapeSizeY="0" shapeOffsetX="0" shapeBlendMode="0" shapeSVGFile="" shapeRadiiUnit="MM" shapeSizeX="0" shapeSizeType="0" shapeSizeMapUnitScale="3x:0,0,0,0,0,0" shapeBorderWidth="0" shapeBorderWidthUnit="MM" shapeType="0" shapeOpacity="1" shapeRadiiX="0" shapeRotation="0" shapeRadiiMapUnitScale="3x:0,0,0,0,0,0" shapeJoinStyle="64" shapeBorderWidthMapUnitScale="3x:0,0,0,0,0,0">
          <symbol type="fill" frame_rate="10" clip_to_extent="1" alpha="1" force_rhr="0" name="fillSymbol" is_animated="0">
            <data_defined_properties>
              <Option type="Map">
                <Option type="QString" name="name" value=""/>
                <Option name="properties"/>
                <Option type="QString" name="type" value="collection"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" class="SimpleFill" id="" pass="0" locked="0">
              <Option type="Map">
                <Option type="QString" name="border_width_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="color" value="255,255,255,255"/>
                <Option type="QString" name="joinstyle" value="bevel"/>
                <Option type="QString" name="offset" value="0,0"/>
                <Option type="QString" name="offset_map_unit_scale" value="3x:0,0,0,0,0,0"/>
                <Option type="QString" name="offset_unit" value="MM"/>
                <Option type="QString" name="outline_color" value="128,128,128,255"/>
                <Option type="QString" name="outline_style" value="no"/>
                <Option type="QString" name="outline_width" value="0"/>
                <Option type="QString" name="outline_width_unit" value="MM"/>
                <Option type="QString" name="style" value="solid"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option type="QString" name="name" value=""/>
                  <Option name="properties"/>
                  <Option type="QString" name="type" value="collection"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </background>
        <shadow shadowScale="100" shadowRadius="1.5" shadowColor="0,0,0,255" shadowOffsetUnit="MM" shadowOffsetAngle="135" shadowRadiusAlphaOnly="0" shadowOffsetMapUnitScale="3x:0,0,0,0,0,0" shadowDraw="0" shadowUnder="0" shadowOpacity="0.69999999999999996" shadowBlendMode="6" shadowRadiusMapUnitScale="3x:0,0,0,0,0,0" shadowOffsetDist="1" shadowOffsetGlobal="1" shadowRadiusUnit="MM"/>
        <dd_properties>
          <Option type="Map">
            <Option type="QString" name="name" value=""/>
            <Option name="properties"/>
            <Option type="QString" name="type" value="collection"/>
          </Option>
        </dd_properties>
        <substitutions/>
      </text-style>
      <text-format placeDirectionSymbol="0" rightDirectionSymbol=">" formatNumbers="0" multilineAlign="3" reverseDirectionSymbol="0" plussign="0" wrapChar="" addDirectionSymbol="0" useMaxLineLengthForAutoWrap="1" autoWrapLength="0" leftDirectionSymbol="&lt;" decimals="3"/>
      <placement lineAnchorPercent="0.5" overlapHandling="PreventOverlap" dist="0.80000000000000004" repeatDistanceUnits="MM" preserveRotation="1" maxCurvedCharAngleOut="-25" geometryGeneratorEnabled="0" placementFlags="10" repeatDistance="0" xOffset="0" layerType="UnknownGeometry" rotationUnit="AngleDegrees" predefinedPositionOrder="TR,TL,BR,BL,R,L,TSR,BSR" overrunDistanceUnit="MM" geometryGeneratorType="PointGeometry" distUnits="MM" priority="5" yOffset="0" centroidInside="0" maxCurvedCharAngleIn="25" polygonPlacementFlags="2" quadOffset="4" offsetType="0" placement="6" lineAnchorType="0" overrunDistanceMapUnitScale="3x:0,0,0,0,0,0" lineAnchorClipping="0" offsetUnits="MM" lineAnchorTextPoint="FollowPlacement" centroidWhole="0" fitInPolygonOnly="0" rotationAngle="0" labelOffsetMapUnitScale="3x:0,0,0,0,0,0" overrunDistance="0" repeatDistanceMapUnitScale="3x:0,0,0,0,0,0" geometryGenerator="" allowDegraded="0" distMapUnitScale="3x:0,0,0,0,0,0"/>
      <rendering minFeatureSize="0" zIndex="0" unplacedVisibility="0" obstacle="1" mergeLines="0" maxNumLabels="2000" upsidedownLabels="0" obstacleType="1" limitNumLabels="0" labelPerPart="0" obstacleFactor="1" scaleMin="0" fontLimitPixelSize="0" drawLabels="1" scaleVisibility="0" fontMinPixelSize="0" scaleMax="0" fontMaxPixelSize="10000"/>
      <dd_properties>
        <Option type="Map">
          <Option type="QString" name="name" value=""/>
          <Option name="properties"/>
          <Option type="QString" name="type" value="collection"/>
        </Option>
      </dd_properties>
      <callout type="simple">
        <Option type="Map">
          <Option type="QString" name="anchorPoint" value="pole_of_inaccessibility"/>
          <Option type="int" name="blendMode" value="0"/>
          <Option type="Map" name="ddProperties">
            <Option type="QString" name="name" value=""/>
            <Option name="properties"/>
            <Option type="QString" name="type" value="collection"/>
          </Option>
          <Option type="bool" name="drawToAllParts" value="false"/>
          <Option type="QString" name="enabled" value="0"/>
          <Option type="QString" name="labelAnchorPoint" value="point_on_exterior"/>
          <Option type="QString" name="lineSymbol" value="&lt;symbol type=&quot;line&quot; frame_rate=&quot;10&quot; clip_to_extent=&quot;1&quot; alpha=&quot;1&quot; force_rhr=&quot;0&quot; name=&quot;symbol&quot; is_animated=&quot;0&quot;>&lt;data_defined_properties>&lt;Option type=&quot;Map&quot;>&lt;Option type=&quot;QString&quot; name=&quot;name&quot; value=&quot;&quot;/>&lt;Option name=&quot;properties&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;type&quot; value=&quot;collection&quot;/>&lt;/Option>&lt;/data_defined_properties>&lt;layer enabled=&quot;1&quot; class=&quot;SimpleLine&quot; id=&quot;{207f561b-ad3d-43ca-8afa-943d2b0dc721}&quot; pass=&quot;0&quot; locked=&quot;0&quot;>&lt;Option type=&quot;Map&quot;>&lt;Option type=&quot;QString&quot; name=&quot;align_dash_pattern&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;capstyle&quot; value=&quot;square&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;customdash&quot; value=&quot;5;2&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;customdash_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;customdash_unit&quot; value=&quot;MM&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;dash_pattern_offset&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;dash_pattern_offset_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;dash_pattern_offset_unit&quot; value=&quot;MM&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;draw_inside_polygon&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;joinstyle&quot; value=&quot;bevel&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;line_color&quot; value=&quot;60,60,60,255&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;line_style&quot; value=&quot;solid&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;line_width&quot; value=&quot;0.3&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;line_width_unit&quot; value=&quot;MM&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;offset&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;offset_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;offset_unit&quot; value=&quot;MM&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;ring_filter&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;trim_distance_end&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;trim_distance_end_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;trim_distance_end_unit&quot; value=&quot;MM&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;trim_distance_start&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;trim_distance_start_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;trim_distance_start_unit&quot; value=&quot;MM&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;tweak_dash_pattern_on_corners&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;use_custom_dash&quot; value=&quot;0&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;width_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot;/>&lt;/Option>&lt;data_defined_properties>&lt;Option type=&quot;Map&quot;>&lt;Option type=&quot;QString&quot; name=&quot;name&quot; value=&quot;&quot;/>&lt;Option name=&quot;properties&quot;/>&lt;Option type=&quot;QString&quot; name=&quot;type&quot; value=&quot;collection&quot;/>&lt;/Option>&lt;/data_defined_properties>&lt;/layer>&lt;/symbol>"/>
          <Option type="double" name="minLength" value="0"/>
          <Option type="QString" name="minLengthMapUnitScale" value="3x:0,0,0,0,0,0"/>
          <Option type="QString" name="minLengthUnit" value="MM"/>
          <Option type="double" name="offsetFromAnchor" value="0"/>
          <Option type="QString" name="offsetFromAnchorMapUnitScale" value="3x:0,0,0,0,0,0"/>
          <Option type="QString" name="offsetFromAnchorUnit" value="MM"/>
          <Option type="double" name="offsetFromLabel" value="0"/>
          <Option type="QString" name="offsetFromLabelMapUnitScale" value="3x:0,0,0,0,0,0"/>
          <Option type="QString" name="offsetFromLabelUnit" value="MM"/>
        </Option>
      </callout>
    </settings>
  </labeling>
  <blendMode>0</blendMode>
  <featureBlendMode>0</featureBlendMode>
  <layerGeometryType>0</layerGeometryType>
</qgis>
