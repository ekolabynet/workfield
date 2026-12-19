<!DOCTYPE qgis PUBLIC 'http://mrcc.com/qgis.dtd' 'SYSTEM'>
<qgis styleCategories="Symbology|Labeling" labelsEnabled="1" version="3.34.4-Prizren">
  <renderer-v2 enableorderby="1" forceraster="0" symbollevels="0" type="singleSymbol" referencescale="-1">
    <symbols>
      <symbol name="0" is_animated="0" frame_rate="10" alpha="1" clip_to_extent="1" type="marker" force_rhr="0">
        <data_defined_properties>
          <Option type="Map">
            <Option name="name" value="" type="QString"/>
            <Option name="properties"/>
            <Option name="type" value="collection" type="QString"/>
          </Option>
        </data_defined_properties>
        <layer enabled="1" locked="0" class="GeometryGenerator" pass="0" id="{ce8c92c6-8abb-429b-98a4-23af24a2795b}">
          <Option type="Map">
            <Option name="SymbolType" value="Fill" type="QString"/>
            <Option name="geometryModifier" value="with_variable('kor_t', array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), with_variable('kor_m', regexp_matches(@kor_t, '(?i)(?:korona[^0-9a-ząćęłńóśźż]{0,12}asymetryczn[a-ząćęłńóśźż]*|asymetryczn[a-ząćęłńóśźż]*[^0-9a-ząćęłńóśźż]{0,12}koron[a-ząćęłńóśźż]*)[^0-9]{0,15}?(\\d+(?:[.,]\\d+)?)\\s*m\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_l', regexp_matches(@kor_t, '(?!)'), with_variable('kor_d', CASE WHEN @kor_m[0] IS NOT NULL THEN to_real(replace(@kor_m[0],',','.')) WHEN @kor_l[0] IS NOT NULL THEN coalesce(to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.')),0) * tan(radians(min(to_real(replace(@kor_l[0],',','.')),75))) ELSE 0 END, with_variable('kor_k', upper(coalesce(@kor_m[1], @kor_l[1], '')), with_variable('kor_dx', CASE WHEN @kor_k='E' THEN @kor_d WHEN @kor_k='W' THEN -@kor_d WHEN @kor_k IN ('NE','SE') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('NW','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_dy', CASE WHEN @kor_k='N' THEN @kor_d WHEN @kor_k='S' THEN -@kor_d WHEN @kor_k IN ('NE','NW') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('SE','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_r', to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_srednicy,''))>0, @korona_pole_srednicy, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'kor') and not regexp_match(lower(@element),'wys') and regexp_match(lower(@element),'sred|redn|diam|sr|(^|_)d($|_)')))))),',','.'))/2, if(@kor_r > 0, translate(buffer($geometry, @kor_r, 24), @kor_dx, @kor_dy), NULL)))))))))" type="QString"/>
            <Option name="units" value="MapUnit" type="QString"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option name="name" value="" type="QString"/>
              <Option name="properties"/>
              <Option name="type" value="collection" type="QString"/>
            </Option>
          </data_defined_properties>
          <symbol name="@0@0" is_animated="0" frame_rate="10" alpha="0.35" clip_to_extent="1" type="fill" force_rhr="0">
            <data_defined_properties>
              <Option type="Map">
                <Option name="name" value="" type="QString"/>
                <Option name="properties"/>
                <Option name="type" value="collection" type="QString"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" locked="0" class="SimpleFill" pass="0" id="{8c540c2e-c570-45d0-9452-97584519a564}">
              <Option type="Map">
                <Option name="border_width_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="color" value="76,175,80,255" type="QString"/>
                <Option name="joinstyle" value="round" type="QString"/>
                <Option name="offset" value="0,0" type="QString"/>
                <Option name="offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="offset_unit" value="MM" type="QString"/>
                <Option name="outline_color" value="35,35,35,255" type="QString"/>
                <Option name="outline_style" value="no" type="QString"/>
                <Option name="outline_width" value="0" type="QString"/>
                <Option name="outline_width_unit" value="MM" type="QString"/>
                <Option name="style" value="solid" type="QString"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option name="name" value="" type="QString"/>
                  <Option name="properties" type="Map">
                    <Option name="fillColor" type="Map">
                      <Option name="active" value="true" type="bool"/>
                      <Option name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '161,110,70,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '76,175,80,255' WHEN regexp_match(@gat,'acer|klon') THEN '27,94,32,255' ELSE '120,144,156,255' END)" type="QString"/>
                      <Option name="type" value="3" type="int"/>
                    </Option>
                  </Option>
                  <Option name="type" value="collection" type="QString"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" locked="0" class="GeometryGenerator" pass="0" id="{0b3b4f14-3f96-4a43-866c-cb78dbf65a11}">
          <Option type="Map">
            <Option name="SymbolType" value="Line" type="QString"/>
            <Option name="geometryModifier" value="with_variable('kor_t', array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), with_variable('kor_m', regexp_matches(@kor_t, '(?i)(?:korona[^0-9a-ząćęłńóśźż]{0,12}asymetryczn[a-ząćęłńóśźż]*|asymetryczn[a-ząćęłńóśźż]*[^0-9a-ząćęłńóśźż]{0,12}koron[a-ząćęłńóśźż]*)[^0-9]{0,15}?(\\d+(?:[.,]\\d+)?)\\s*m\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_l', regexp_matches(@kor_t, '(?!)'), with_variable('kor_d', CASE WHEN @kor_m[0] IS NOT NULL THEN to_real(replace(@kor_m[0],',','.')) WHEN @kor_l[0] IS NOT NULL THEN coalesce(to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.')),0) * tan(radians(min(to_real(replace(@kor_l[0],',','.')),75))) ELSE 0 END, with_variable('kor_k', upper(coalesce(@kor_m[1], @kor_l[1], '')), with_variable('kor_dx', CASE WHEN @kor_k='E' THEN @kor_d WHEN @kor_k='W' THEN -@kor_d WHEN @kor_k IN ('NE','SE') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('NW','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_dy', CASE WHEN @kor_k='N' THEN @kor_d WHEN @kor_k='S' THEN -@kor_d WHEN @kor_k IN ('NE','NW') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('SE','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_r', to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_srednicy,''))>0, @korona_pole_srednicy, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'kor') and not regexp_match(lower(@element),'wys') and regexp_match(lower(@element),'sred|redn|diam|sr|(^|_)d($|_)')))))),',','.'))/2, if(@kor_r > 0, boundary(translate(buffer($geometry, @kor_r, 24), @kor_dx, @kor_dy)), NULL)))))))))" type="QString"/>
            <Option name="units" value="MapUnit" type="QString"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option name="name" value="" type="QString"/>
              <Option name="properties"/>
              <Option name="type" value="collection" type="QString"/>
            </Option>
          </data_defined_properties>
          <symbol name="@0@1" is_animated="0" frame_rate="10" alpha="1" clip_to_extent="1" type="line" force_rhr="0">
            <data_defined_properties>
              <Option type="Map">
                <Option name="name" value="" type="QString"/>
                <Option name="properties"/>
                <Option name="type" value="collection" type="QString"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" locked="0" class="SimpleLine" pass="0" id="{bf3edd44-0b75-49d3-91ab-c72f7f410490}">
              <Option type="Map">
                <Option name="align_dash_pattern" value="0" type="QString"/>
                <Option name="capstyle" value="round" type="QString"/>
                <Option name="customdash" value="5;2" type="QString"/>
                <Option name="customdash_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="customdash_unit" value="MM" type="QString"/>
                <Option name="dash_pattern_offset" value="0" type="QString"/>
                <Option name="dash_pattern_offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="dash_pattern_offset_unit" value="MM" type="QString"/>
                <Option name="draw_inside_polygon" value="0" type="QString"/>
                <Option name="joinstyle" value="round" type="QString"/>
                <Option name="line_color" value="56,142,60,255" type="QString"/>
                <Option name="line_style" value="solid" type="QString"/>
                <Option name="line_width" value="0.5" type="QString"/>
                <Option name="line_width_unit" value="MM" type="QString"/>
                <Option name="offset" value="0" type="QString"/>
                <Option name="offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="offset_unit" value="MM" type="QString"/>
                <Option name="ring_filter" value="0" type="QString"/>
                <Option name="trim_distance_end" value="0" type="QString"/>
                <Option name="trim_distance_end_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="trim_distance_end_unit" value="MM" type="QString"/>
                <Option name="trim_distance_start" value="0" type="QString"/>
                <Option name="trim_distance_start_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="trim_distance_start_unit" value="MM" type="QString"/>
                <Option name="tweak_dash_pattern_on_corners" value="0" type="QString"/>
                <Option name="use_custom_dash" value="0" type="QString"/>
                <Option name="width_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option name="name" value="" type="QString"/>
                  <Option name="properties" type="Map">
                    <Option name="outlineColor" type="Map">
                      <Option name="active" value="true" type="bool"/>
                      <Option name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '109,76,45,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '46,125,50,255' WHEN regexp_match(@gat,'acer|klon') THEN '10,60,15,255' ELSE '84,110,122,255' END)" type="QString"/>
                      <Option name="type" value="3" type="int"/>
                    </Option>
                    <Option name="outlineStyle" type="Map">
                      <Option name="active" value="true" type="bool"/>
                      <Option name="expression" value="if(regexp_match(array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), '(?i)(^|[^a-z])tmp([^a-z]|$)'), 'dash', 'solid')" type="QString"/>
                      <Option name="type" value="3" type="int"/>
                    </Option>
                  </Option>
                  <Option name="type" value="collection" type="QString"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" locked="0" class="GeometryGenerator" pass="0" id="{b34c756d-cf45-40da-b77f-6226dd8eca8d}">
          <Option type="Map">
            <Option name="SymbolType" value="Line" type="QString"/>
            <Option name="geometryModifier" value="with_variable('kor_t', array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), with_variable('kor_m', regexp_matches(@kor_t, '(?i)(?:korona[^0-9a-ząćęłńóśźż]{0,12}asymetryczn[a-ząćęłńóśźż]*|asymetryczn[a-ząćęłńóśźż]*[^0-9a-ząćęłńóśźż]{0,12}koron[a-ząćęłńóśźż]*)[^0-9]{0,15}?(\\d+(?:[.,]\\d+)?)\\s*m\\s*(NE|NW|SE|SW|N|E|S|W)\\b'), with_variable('kor_l', regexp_matches(@kor_t, '(?!)'), with_variable('kor_d', CASE WHEN @kor_m[0] IS NOT NULL THEN to_real(replace(@kor_m[0],',','.')) WHEN @kor_l[0] IS NOT NULL THEN coalesce(to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.')),0) * tan(radians(min(to_real(replace(@kor_l[0],',','.')),75))) ELSE 0 END, with_variable('kor_k', upper(coalesce(@kor_m[1], @kor_l[1], '')), with_variable('kor_dx', CASE WHEN @kor_k='E' THEN @kor_d WHEN @kor_k='W' THEN -@kor_d WHEN @kor_k IN ('NE','SE') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('NW','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, with_variable('kor_dy', CASE WHEN @kor_k='N' THEN @kor_d WHEN @kor_k='S' THEN -@kor_d WHEN @kor_k IN ('NE','NW') THEN @kor_d/sqrt(2) WHEN @kor_k IN ('SE','SW') THEN -@kor_d/sqrt(2) ELSE 0 END, if(@kor_dx &lt;> 0 or @kor_dy &lt;> 0, make_line($geometry, translate($geometry, @kor_dx, @kor_dy)), NULL))))))))" type="QString"/>
            <Option name="units" value="MapUnit" type="QString"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option name="name" value="" type="QString"/>
              <Option name="properties"/>
              <Option name="type" value="collection" type="QString"/>
            </Option>
          </data_defined_properties>
          <symbol name="@0@2" is_animated="0" frame_rate="10" alpha="1" clip_to_extent="1" type="line" force_rhr="0">
            <data_defined_properties>
              <Option type="Map">
                <Option name="name" value="" type="QString"/>
                <Option name="properties"/>
                <Option name="type" value="collection" type="QString"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" locked="0" class="SimpleLine" pass="0" id="{df8bb9b9-5341-4c87-8101-aeee4d4c45aa}">
              <Option type="Map">
                <Option name="align_dash_pattern" value="0" type="QString"/>
                <Option name="capstyle" value="round" type="QString"/>
                <Option name="customdash" value="5;2" type="QString"/>
                <Option name="customdash_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="customdash_unit" value="MM" type="QString"/>
                <Option name="dash_pattern_offset" value="0" type="QString"/>
                <Option name="dash_pattern_offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="dash_pattern_offset_unit" value="MM" type="QString"/>
                <Option name="draw_inside_polygon" value="0" type="QString"/>
                <Option name="joinstyle" value="round" type="QString"/>
                <Option name="line_color" value="56,142,60,255" type="QString"/>
                <Option name="line_style" value="dash" type="QString"/>
                <Option name="line_width" value="0.35" type="QString"/>
                <Option name="line_width_unit" value="MM" type="QString"/>
                <Option name="offset" value="0" type="QString"/>
                <Option name="offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="offset_unit" value="MM" type="QString"/>
                <Option name="ring_filter" value="0" type="QString"/>
                <Option name="trim_distance_end" value="0" type="QString"/>
                <Option name="trim_distance_end_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="trim_distance_end_unit" value="MM" type="QString"/>
                <Option name="trim_distance_start" value="0" type="QString"/>
                <Option name="trim_distance_start_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="trim_distance_start_unit" value="MM" type="QString"/>
                <Option name="tweak_dash_pattern_on_corners" value="0" type="QString"/>
                <Option name="use_custom_dash" value="0" type="QString"/>
                <Option name="width_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option name="name" value="" type="QString"/>
                  <Option name="properties" type="Map">
                    <Option name="outlineColor" type="Map">
                      <Option name="active" value="true" type="bool"/>
                      <Option name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '109,76,45,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '46,125,50,255' WHEN regexp_match(@gat,'acer|klon') THEN '10,60,15,255' ELSE '84,110,122,255' END)" type="QString"/>
                      <Option name="type" value="3" type="int"/>
                    </Option>
                  </Option>
                  <Option name="type" value="collection" type="QString"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" locked="0" class="GeometryGenerator" pass="0" id="{a8a6a3bd-f127-45c8-994d-47f91ab8e354}">
          <Option type="Map">
            <Option name="SymbolType" value="Fill" type="QString"/>
            <Option name="geometryModifier" value="with_variable('pn_c', replace(coalesce(to_string(attribute(if(length(coalesce(@pien_pole_obwodu,''))>0, @pien_pole_obwodu, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'obw|circ|perim')))))),''),',','.'), with_variable('pn_v', array_filter(array_foreach(array_filter(string_to_array(trim(regexp_replace(@pn_c,'[^0-9.]+',' ')),' '), regexp_match(@element,'^[0-9]+([.][0-9]+)?$')), to_real(@element)), @element > 0), with_variable('pn_d', if(coalesce(array_length(@pn_v),0) > 0, sqrt(array_sum(array_foreach(@pn_v, @element * @element))) / pi() / 100, 0), if(@pn_d > 0, buffer($geometry, max(@pn_d / 2 * coalesce(to_real(@pien_przewymiarowanie), 3), 0.08), 16), NULL))))" type="QString"/>
            <Option name="units" value="MapUnit" type="QString"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option name="name" value="" type="QString"/>
              <Option name="properties"/>
              <Option name="type" value="collection" type="QString"/>
            </Option>
          </data_defined_properties>
          <symbol name="@0@3" is_animated="0" frame_rate="10" alpha="1" clip_to_extent="1" type="fill" force_rhr="0">
            <data_defined_properties>
              <Option type="Map">
                <Option name="name" value="" type="QString"/>
                <Option name="properties"/>
                <Option name="type" value="collection" type="QString"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" locked="0" class="SimpleFill" pass="0" id="{e243e3da-8d6b-48af-a61f-375a97246a78}">
              <Option type="Map">
                <Option name="border_width_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="color" value="121,85,72,255" type="QString"/>
                <Option name="joinstyle" value="round" type="QString"/>
                <Option name="offset" value="0,0" type="QString"/>
                <Option name="offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="offset_unit" value="MM" type="QString"/>
                <Option name="outline_color" value="62,39,35,255" type="QString"/>
                <Option name="outline_style" value="solid" type="QString"/>
                <Option name="outline_width" value="0.3" type="QString"/>
                <Option name="outline_width_unit" value="MM" type="QString"/>
                <Option name="style" value="solid" type="QString"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option name="name" value="" type="QString"/>
                  <Option name="properties" type="Map">
                    <Option name="outlineStyle" type="Map">
                      <Option name="active" value="true" type="bool"/>
                      <Option name="expression" value="if(regexp_match(array_to_string(array_foreach(map_avals(attributes()), coalesce(to_string(@element),'')),' '), '(?i)(^|[^a-z])tmp([^a-z]|$)'), 'dash', 'solid')" type="QString"/>
                      <Option name="type" value="3" type="int"/>
                    </Option>
                  </Option>
                  <Option name="type" value="collection" type="QString"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </layer>
        <layer enabled="1" locked="0" class="SimpleMarker" pass="0" id="{e05e2517-d6d7-4fd7-9ab9-68400872738a}">
          <Option type="Map">
            <Option name="angle" value="0" type="QString"/>
            <Option name="cap_style" value="square" type="QString"/>
            <Option name="color" value="56,142,60,255" type="QString"/>
            <Option name="horizontal_anchor_point" value="1" type="QString"/>
            <Option name="joinstyle" value="round" type="QString"/>
            <Option name="name" value="circle" type="QString"/>
            <Option name="offset" value="0,0" type="QString"/>
            <Option name="offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
            <Option name="offset_unit" value="MM" type="QString"/>
            <Option name="outline_color" value="255,255,255,255" type="QString"/>
            <Option name="outline_style" value="solid" type="QString"/>
            <Option name="outline_width" value="0.3" type="QString"/>
            <Option name="outline_width_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
            <Option name="outline_width_unit" value="MM" type="QString"/>
            <Option name="scale_method" value="diameter" type="QString"/>
            <Option name="size" value="1.4" type="QString"/>
            <Option name="size_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
            <Option name="size_unit" value="MM" type="QString"/>
            <Option name="vertical_anchor_point" value="1" type="QString"/>
          </Option>
          <data_defined_properties>
            <Option type="Map">
              <Option name="name" value="" type="QString"/>
              <Option name="properties" type="Map">
                <Option name="fillColor" type="Map">
                  <Option name="active" value="true" type="bool"/>
                  <Option name="expression" value="with_variable('gat', lower(coalesce(to_string(attribute(if(length(coalesce(@gatunek_pole,''))>0, @gatunek_pole, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'gatun|species')))))),'')), CASE WHEN regexp_match(@gat,'pinus|sosn') THEN '109,76,45,255' WHEN regexp_match(@gat,'quercus|d[ąa]b') THEN '46,125,50,255' WHEN regexp_match(@gat,'acer|klon') THEN '10,60,15,255' ELSE '84,110,122,255' END)" type="QString"/>
                  <Option name="type" value="3" type="int"/>
                </Option>
              </Option>
              <Option name="type" value="collection" type="QString"/>
            </Option>
          </data_defined_properties>
        </layer>
      </symbol>
    </symbols>
    <rotation/>
    <sizescale/>
    <orderby>
      <orderByClause asc="1" nullsFirst="1">to_real(replace(to_string(attribute(if(length(coalesce(@korona_pole_wysokosci,''))>0, @korona_pole_wysokosci, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'wys|height|(^|_)h($|_)')))))),',','.'))</orderByClause>
    </orderby>
  </renderer-v2>
  <selection mode="Default">
    <selectionColor invalid="1"/>
  </selection>
  <labeling type="simple">
    <settings calloutType="simple">
      <text-style fontUnderline="0" useSubstitutions="0" fieldName="with_variable('o', trim(coalesce(to_string(attribute(if(length(coalesce(@pien_pole_obwodu,''))>0, @pien_pole_obwodu, array_first(array_filter(map_akeys(attributes()), regexp_match(lower(@element),'obw|circ|perim')))))),'')), if(length(@o)>0, @o, NULL))" fontSizeUnit="Point" forcedBold="0" fontLetterSpacing="0" multilineHeight="1" fontWeight="50" fontSizeMapUnitScale="3x:0,0,0,0,0,0" fontStrikeout="0" namedStyle="" legendString="Aa" textColor="62,39,35,255" blendMode="0" fontSize="9" previewBkgrdColor="255,255,255,255" fontItalic="0" textOpacity="1" multilineHeightUnit="Percentage" isExpression="1" fontFamily="Sans" forcedItalic="0" fontKerning="1" fontWordSpacing="0" capitalization="0" allowHtml="0" textOrientation="horizontal">
        <families/>
        <text-buffer bufferSize="1" bufferOpacity="1" bufferDraw="1" bufferColor="255,255,255,255" bufferSizeUnits="MM" bufferNoFill="1" bufferJoinStyle="128" bufferSizeMapUnitScale="3x:0,0,0,0,0,0" bufferBlendMode="0"/>
        <text-mask maskSizeMapUnitScale="3x:0,0,0,0,0,0" maskJoinStyle="128" maskSize="1.5" maskedSymbolLayers="" maskType="0" maskOpacity="1" maskSizeUnits="MM" maskEnabled="0"/>
        <background shapeSizeType="0" shapeSizeY="0" shapeRadiiMapUnitScale="3x:0,0,0,0,0,0" shapeSizeX="0" shapeOpacity="1" shapeOffsetMapUnitScale="3x:0,0,0,0,0,0" shapeBlendMode="0" shapeRotationType="0" shapeRadiiX="0" shapeOffsetUnit="MM" shapeOffsetX="0" shapeSizeUnit="MM" shapeBorderWidthMapUnitScale="3x:0,0,0,0,0,0" shapeRadiiY="0" shapeType="0" shapeJoinStyle="64" shapeBorderColor="128,128,128,255" shapeRadiiUnit="MM" shapeFillColor="255,255,255,255" shapeRotation="0" shapeOffsetY="0" shapeDraw="0" shapeSizeMapUnitScale="3x:0,0,0,0,0,0" shapeBorderWidth="0" shapeBorderWidthUnit="MM" shapeSVGFile="">
          <symbol name="fillSymbol" is_animated="0" frame_rate="10" alpha="1" clip_to_extent="1" type="fill" force_rhr="0">
            <data_defined_properties>
              <Option type="Map">
                <Option name="name" value="" type="QString"/>
                <Option name="properties"/>
                <Option name="type" value="collection" type="QString"/>
              </Option>
            </data_defined_properties>
            <layer enabled="1" locked="0" class="SimpleFill" pass="0" id="">
              <Option type="Map">
                <Option name="border_width_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="color" value="255,255,255,255" type="QString"/>
                <Option name="joinstyle" value="bevel" type="QString"/>
                <Option name="offset" value="0,0" type="QString"/>
                <Option name="offset_map_unit_scale" value="3x:0,0,0,0,0,0" type="QString"/>
                <Option name="offset_unit" value="MM" type="QString"/>
                <Option name="outline_color" value="128,128,128,255" type="QString"/>
                <Option name="outline_style" value="no" type="QString"/>
                <Option name="outline_width" value="0" type="QString"/>
                <Option name="outline_width_unit" value="MM" type="QString"/>
                <Option name="style" value="solid" type="QString"/>
              </Option>
              <data_defined_properties>
                <Option type="Map">
                  <Option name="name" value="" type="QString"/>
                  <Option name="properties"/>
                  <Option name="type" value="collection" type="QString"/>
                </Option>
              </data_defined_properties>
            </layer>
          </symbol>
        </background>
        <shadow shadowOffsetAngle="135" shadowOffsetDist="1" shadowBlendMode="6" shadowOpacity="0.69999999999999996" shadowColor="0,0,0,255" shadowOffsetMapUnitScale="3x:0,0,0,0,0,0" shadowRadius="1.5" shadowScale="100" shadowDraw="0" shadowOffsetGlobal="1" shadowRadiusUnit="MM" shadowRadiusMapUnitScale="3x:0,0,0,0,0,0" shadowRadiusAlphaOnly="0" shadowOffsetUnit="MM" shadowUnder="0"/>
        <dd_properties>
          <Option type="Map">
            <Option name="name" value="" type="QString"/>
            <Option name="properties"/>
            <Option name="type" value="collection" type="QString"/>
          </Option>
        </dd_properties>
        <substitutions/>
      </text-style>
      <text-format leftDirectionSymbol="&lt;" wrapChar="" autoWrapLength="0" useMaxLineLengthForAutoWrap="1" plussign="0" addDirectionSymbol="0" placeDirectionSymbol="0" decimals="3" reverseDirectionSymbol="0" multilineAlign="3" formatNumbers="0" rightDirectionSymbol=">"/>
      <placement repeatDistanceUnits="MM" fitInPolygonOnly="0" distUnits="MM" geometryGenerator="" labelOffsetMapUnitScale="3x:0,0,0,0,0,0" rotationAngle="0" placement="6" offsetUnits="MM" placementFlags="10" lineAnchorType="0" distMapUnitScale="3x:0,0,0,0,0,0" maxCurvedCharAngleOut="-25" preserveRotation="1" overrunDistanceMapUnitScale="3x:0,0,0,0,0,0" dist="0.80000000000000004" geometryGeneratorEnabled="0" centroidInside="0" lineAnchorTextPoint="FollowPlacement" overrunDistance="0" repeatDistanceMapUnitScale="3x:0,0,0,0,0,0" polygonPlacementFlags="2" predefinedPositionOrder="TR,TL,BR,BL,R,L,TSR,BSR" xOffset="0" offsetType="0" geometryGeneratorType="PointGeometry" yOffset="0" lineAnchorClipping="0" overlapHandling="PreventOverlap" priority="5" centroidWhole="0" maxCurvedCharAngleIn="25" repeatDistance="0" lineAnchorPercent="0.5" rotationUnit="AngleDegrees" quadOffset="4" allowDegraded="0" layerType="UnknownGeometry" overrunDistanceUnit="MM"/>
      <rendering obstacleFactor="1" limitNumLabels="0" obstacleType="1" labelPerPart="0" unplacedVisibility="0" zIndex="0" obstacle="1" maxNumLabels="2000" fontMinPixelSize="0" scaleVisibility="0" fontLimitPixelSize="0" scaleMax="0" minFeatureSize="0" mergeLines="0" fontMaxPixelSize="10000" drawLabels="1" upsidedownLabels="0" scaleMin="0"/>
      <dd_properties>
        <Option type="Map">
          <Option name="name" value="" type="QString"/>
          <Option name="properties"/>
          <Option name="type" value="collection" type="QString"/>
        </Option>
      </dd_properties>
      <callout type="simple">
        <Option type="Map">
          <Option name="anchorPoint" value="pole_of_inaccessibility" type="QString"/>
          <Option name="blendMode" value="0" type="int"/>
          <Option name="ddProperties" type="Map">
            <Option name="name" value="" type="QString"/>
            <Option name="properties"/>
            <Option name="type" value="collection" type="QString"/>
          </Option>
          <Option name="drawToAllParts" value="false" type="bool"/>
          <Option name="enabled" value="0" type="QString"/>
          <Option name="labelAnchorPoint" value="point_on_exterior" type="QString"/>
          <Option name="lineSymbol" value="&lt;symbol name=&quot;symbol&quot; is_animated=&quot;0&quot; frame_rate=&quot;10&quot; alpha=&quot;1&quot; clip_to_extent=&quot;1&quot; type=&quot;line&quot; force_rhr=&quot;0&quot;>&lt;data_defined_properties>&lt;Option type=&quot;Map&quot;>&lt;Option name=&quot;name&quot; value=&quot;&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;properties&quot;/>&lt;Option name=&quot;type&quot; value=&quot;collection&quot; type=&quot;QString&quot;/>&lt;/Option>&lt;/data_defined_properties>&lt;layer enabled=&quot;1&quot; locked=&quot;0&quot; class=&quot;SimpleLine&quot; pass=&quot;0&quot; id=&quot;{207f561b-ad3d-43ca-8afa-943d2b0dc721}&quot;>&lt;Option type=&quot;Map&quot;>&lt;Option name=&quot;align_dash_pattern&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;capstyle&quot; value=&quot;square&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;customdash&quot; value=&quot;5;2&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;customdash_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;customdash_unit&quot; value=&quot;MM&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;dash_pattern_offset&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;dash_pattern_offset_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;dash_pattern_offset_unit&quot; value=&quot;MM&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;draw_inside_polygon&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;joinstyle&quot; value=&quot;bevel&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;line_color&quot; value=&quot;60,60,60,255&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;line_style&quot; value=&quot;solid&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;line_width&quot; value=&quot;0.3&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;line_width_unit&quot; value=&quot;MM&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;offset&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;offset_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;offset_unit&quot; value=&quot;MM&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;ring_filter&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;trim_distance_end&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;trim_distance_end_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;trim_distance_end_unit&quot; value=&quot;MM&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;trim_distance_start&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;trim_distance_start_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;trim_distance_start_unit&quot; value=&quot;MM&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;tweak_dash_pattern_on_corners&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;use_custom_dash&quot; value=&quot;0&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;width_map_unit_scale&quot; value=&quot;3x:0,0,0,0,0,0&quot; type=&quot;QString&quot;/>&lt;/Option>&lt;data_defined_properties>&lt;Option type=&quot;Map&quot;>&lt;Option name=&quot;name&quot; value=&quot;&quot; type=&quot;QString&quot;/>&lt;Option name=&quot;properties&quot;/>&lt;Option name=&quot;type&quot; value=&quot;collection&quot; type=&quot;QString&quot;/>&lt;/Option>&lt;/data_defined_properties>&lt;/layer>&lt;/symbol>" type="QString"/>
          <Option name="minLength" value="0" type="double"/>
          <Option name="minLengthMapUnitScale" value="3x:0,0,0,0,0,0" type="QString"/>
          <Option name="minLengthUnit" value="MM" type="QString"/>
          <Option name="offsetFromAnchor" value="0" type="double"/>
          <Option name="offsetFromAnchorMapUnitScale" value="3x:0,0,0,0,0,0" type="QString"/>
          <Option name="offsetFromAnchorUnit" value="MM" type="QString"/>
          <Option name="offsetFromLabel" value="0" type="double"/>
          <Option name="offsetFromLabelMapUnitScale" value="3x:0,0,0,0,0,0" type="QString"/>
          <Option name="offsetFromLabelUnit" value="MM" type="QString"/>
        </Option>
      </callout>
    </settings>
  </labeling>
  <blendMode>0</blendMode>
  <featureBlendMode>0</featureBlendMode>
  <layerGeometryType>0</layerGeometryType>
</qgis>
