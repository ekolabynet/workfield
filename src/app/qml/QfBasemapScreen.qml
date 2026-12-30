import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import org.qfield
import org.qfield.core
import org.qfield.gui
import Theme

// [WF-WINDOW-FRAME] 24.10.2026 — common frame: ✕/✓ in the title bar, scrolling body
QfWindowFrame {
  id: basemapScreen

  title: qsTr("Podkłady")
  confirmText: qsTr("Dodaj")
  confirmEnabled: basemapScreen.customUrl.trim() !== ""
  onConfirmed: confirm()

  property var t

  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-ENTRY] — jedyne okno podkładów: lewa szuflada, karta
  // modułu i „Jak zacząć” otwierają katalog wprost (dawne okno pośrednie QfPodklady zbędne).
  // Szuflada na telefonie jest modalna i jej przyciemnienie gaśnie z opóźnieniem, dlatego
  // najpierw zamknięcie szuflady, potem okno (jak QfDaneWysokosciowe.otworz).
  function otworz(szuflada) {
    if (szuflada && szuflada.modal && szuflada.opened) {
      const potem = function () {
        szuflada.closed.disconnect(potem);
        basemapScreen.open();
      };
      szuflada.closed.connect(potem);
      szuflada.close();
    } else {
      open();
    }
  }

  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-CATALOG] — katalog podkładów zamiast stałej listy:
  // wyszukiwarka, najczęściej używane, filtry (zasięg, temat, format i zapis) jako rozwijane
  // listy, drzewo zasięg → serwer → warstwy, plakietki (format, zapis do pracy bez sieci,
  // aktualność). Adresy i prawa z jednego źródła (wtyczka Urban), blok danych niżej.
  // [WF-BASEMAP-CATALOG-DATA] begin
  // Wygenerowane: skrypty/katalog_podkladow.py; catalog.py wtyczki Urban md5 89294a661f0ec682aaf45c16c4d12d75.
  // Zmiany adresów i praw — w skrypcie albo w catalog.py, nie tutaj.
  readonly property var catalogScopes: [{"id": "global", "n": "Globalne"}, {"id": "kraj", "n": "Krajowe"}, {"id": "region", "n": "Regionalne i powiatowe"}]
  readonly property var catalogThemes: [{"id": "topo", "n": "Topografia"}, {"id": "orto", "n": "Ortofotomapy i zdjęcia"}, {"id": "nmt", "n": "Model terenu"}, {"id": "nmpt", "n": "Model pokrycia"}, {"id": "bdot", "n": "Zagospodarowanie (BDOT)"}, {"id": "egib", "n": "Ewidencja (EGiB)"}, {"id": "gesut", "n": "Uzbrojenie (GESUT)"}, {"id": "gran", "n": "Granice i adresy"}, {"id": "plan", "n": "Planowanie"}, {"id": "ziel", "n": "Zieleń"}, {"id": "klim", "n": "Klimat"}, {"id": "halas", "n": "Hałas"}, {"id": "hist", "n": "Historia"}, {"id": "gleby", "n": "Gleby"}, {"id": "osnowa", "n": "Osnowa i skorowidze"}]
  readonly property var catalogFormats: [{"id": "wektor", "n": "Kafle wektorowe", "b": "WEKTOR"}, {"id": "xyz", "n": "Kafle XYZ", "b": "XYZ"}, {"id": "wms", "n": "WMS", "b": "WMS"}, {"id": "wfs", "n": "WFS (obiekty)", "b": "WFS"}, {"id": "arkusze", "n": "Arkusze GUGiK", "b": "ARKUSZE"}, {"id": "portal", "n": "Obiekty z portalu UM", "b": "PORTAL"}]
  readonly property var catalogOffline: [{"id": "kafle", "n": "kafle", "b": "kafle"}, {"id": "arkusze", "n": "arkusze (scal, przytnij)", "b": "arkusze"}, {"id": "obiekty", "n": "obiekty", "b": "obiekty"}, {"id": "wycinek", "n": "wycinek (mały obszar)", "b": "wycinek"}, {"id": "podglad", "n": "podgląd (tylko z sieci)", "b": "podgląd"}]
  readonly property var catalogServers: [
    {"id": "osmvec", "z": "global", "n": "OpenStreetMap — wektorowa (OpenFreeMap)", "o": "Podkład wektorowy, który projekt ma domyślnie."},
    {"id": "google", "z": "global", "n": "Google", "o": "Tylko podgląd: warunki Google nie pozwalają zapisywać kafli."},
    {"id": "esri", "z": "global", "n": "Esri", "o": "Tylko podgląd: warunki Esri nie pozwalają zapisywać kafli."},
    {"id": "osmras", "z": "global", "n": "OpenStreetMap i OpenTopoMap — kafle rastrowe", "o": "Tylko podgląd: serwery fundacji OSM zabraniają pobierania hurtowego."},
    {"id": "g_orto", "z": "kraj", "n": "GUGiK — ortofotomapa", "o": ""},
    {"id": "g_nmt", "z": "kraj", "n": "GUGiK — model terenu i pokrycia", "o": ""},
    {"id": "g_egib", "z": "kraj", "n": "GUGiK — ewidencja (KIEG, EGiB)", "o": "Geometria działek i budynków jest bezpłatna (Prawo geodezyjne, art. 40a ust. 2)."},
    {"id": "g_bdot", "z": "kraj", "n": "GUGiK — BDOT500, BDOT10k i mapy topograficzne", "o": "BDOT500 to płatny zasób powiatowy: tylko podgląd."},
    {"id": "g_inne", "z": "kraj", "n": "GUGiK — uzbrojenie, plany, gleby", "o": "GESUT to płatny zasób powiatowy: tylko podgląd."},
    {"id": "g_prg", "z": "kraj", "n": "GUGiK — granice, adresy, budynki (WFS)", "o": ""},
    {"id": "g_osn", "z": "kraj", "n": "GUGiK — osnowa i skorowidze arkuszy (WFS)", "o": ""},
    {"id": "um_zdj", "z": "region", "n": "UM Warszawa — zdjęcia lotnicze 1935-2025", "o": "Fotoszkice to płatny zasób: tylko podgląd."},
    {"id": "um_ewid", "z": "region", "n": "UM Warszawa — ewidencja, adresy, decyzje", "o": ""},
    {"id": "um_bdot", "z": "region", "n": "UM Warszawa — mapa zasadnicza: BDOT500, GESUT, gestorzy (obiekty)", "o": "Publiczny podgląd z portalu, nie pełne bazy BDOT500 i GESUT: najwyżej 1 km² na jedno pobranie, z metryczką."},
    {"id": "um_ziel", "z": "region", "n": "UM Warszawa — Mapa Koron Drzew i NDVI", "o": ""},
    {"id": "um_klim", "z": "region", "n": "UM Warszawa — klimat (ADAPTCITY)", "o": ""},
    {"id": "um_halas", "z": "region", "n": "UM Warszawa — hałas", "o": ""},
    {"id": "um_plan", "z": "region", "n": "UM Warszawa — planowanie (MPZP, studium)", "o": ""},
    {"id": "um_hist", "z": "region", "n": "UM Warszawa — plany i mapy historyczne", "o": "Zbiory innych właścicieli: tylko mały wycinek."},
    {"id": "um_rzezba", "z": "region", "n": "UM Warszawa — rzeźba terenu i koryto Wisły", "o": ""},
    {"id": "um_wfs", "z": "region", "n": "UM Warszawa — dane wektorowe (WFS)", "o": ""}
  ]
  readonly property var catalogLayers: [
    {"s": "osmvec", "n": "OpenStreetMap — wektorowa", "t": ["topo"], "k": "osmvector", "off": "kafle", "f": "wektor", "pop": "OSM wektorowa", "z": "global"},
    {"s": "google", "n": "Google — zdjęcia satelitarne", "t": ["orto"], "k": "xyz", "off": "podglad", "url": "https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}", "zmax": 20, "pop": "Google satelita", "z": "global", "f": "xyz"},
    {"s": "google", "n": "Google — zdjęcia z opisami", "t": ["orto", "topo"], "k": "xyz", "off": "podglad", "url": "https://mt1.google.com/vt/lyrs=y&x={x}&y={y}&z={z}", "zmax": 20, "z": "global", "f": "xyz"},
    {"s": "google", "n": "Google — mapa drogowa", "t": ["topo"], "k": "xyz", "off": "podglad", "url": "https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}", "zmax": 20, "z": "global", "f": "xyz"},
    {"s": "esri", "n": "Esri — World Imagery", "t": ["orto"], "k": "xyz", "off": "podglad", "url": "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", "zmax": 19, "pop": "Esri zdjęcia", "z": "global", "f": "xyz"},
    {"s": "osmras", "n": "OpenStreetMap — rastrowa", "t": ["topo"], "k": "xyz", "off": "podglad", "url": "https://tile.openstreetmap.org/{z}/{x}/{y}.png", "zmax": 19, "z": "global", "f": "xyz"},
    {"s": "osmras", "n": "OpenTopoMap", "t": ["topo", "nmt"], "k": "xyz", "off": "podglad", "url": "https://a.tile.opentopomap.org/{z}/{x}/{y}.png", "zmax": 17, "z": "global", "f": "xyz"},
    {"s": "g_orto", "n": "Ortofotomapa standardowa", "t": ["orto"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/ORTO/WMS/StandardResolution", "ly": "Raster", "crs": "EPSG:2180", "a": "bieżąca", "pop": "Ortofoto GUGiK", "z": "kraj", "f": "wms"},
    {"s": "g_orto", "n": "Ortofotomapa — arkusze do pracy bez sieci…", "t": ["orto"], "k": "sheets", "off": "arkusze", "prod": "ORTO", "f": "arkusze", "z": "kraj"},
    {"s": "g_orto", "n": "Ortofotomapa wysokorozdzielcza", "t": ["orto"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/ORTO/WMS/HighResolution", "ly": "Raster", "crs": "EPSG:2180", "a": "bieżąca", "z": "kraj", "f": "wms"},
    {"s": "g_orto", "n": "Prawdziwa ortofotomapa", "t": ["orto"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/ORTO/WMS/TrueOrtho", "ly": "PrawdziwaOrtofotomapa", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_orto", "n": "Wskaźnik wegetacji NDVI", "t": ["orto", "ziel"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/ORTO/WMS/NDVI", "ly": "0", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_nmt", "n": "Cieniowanie NMT", "t": ["nmt"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/NMT/GRID1/WMS/ShadedRelief", "ly": "Raster", "crs": "EPSG:2180", "pop": "Cieniowanie NMT", "z": "kraj", "f": "wms"},
    {"s": "g_nmt", "n": "Hipsometria", "t": ["nmt"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/NMT/GRID1/WMS/Hypsometry", "ly": "Raster", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_nmt", "n": "NMT — arkusze do pracy bez sieci…", "t": ["nmt"], "k": "sheets", "off": "arkusze", "prod": "NMT", "f": "arkusze", "z": "kraj"},
    {"s": "g_nmt", "n": "NMPT — arkusze do pracy bez sieci…", "t": ["nmpt"], "k": "sheets", "off": "arkusze", "prod": "NMPT", "f": "arkusze", "z": "kraj"},
    {"s": "g_nmt", "n": "CHM — wysokość pokrycia (NMPT minus NMT)…", "t": ["nmpt", "ziel"], "k": "sheets", "off": "arkusze", "prod": "CHM", "f": "arkusze", "z": "kraj"},
    {"s": "g_nmt", "n": "Warstwice z NMT…", "t": ["nmt", "topo"], "k": "sheets", "off": "arkusze", "prod": "WARSTWICE", "f": "arkusze", "z": "kraj"},
    {"s": "g_egib", "n": "EGiB — działki i budynki", "t": ["egib"], "k": "wms", "off": "kafle", "url": "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaEwidencjiGruntow", "ly": "dzialki,budynki", "crs": "EPSG:2180", "pop": "EGiB działki i budynki", "z": "kraj", "f": "wms"},
    {"s": "g_egib", "n": "EGiB — działki", "t": ["egib"], "k": "wms", "off": "kafle", "url": "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaEwidencjiGruntow", "ly": "dzialki", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_egib", "n": "EGiB — budynki", "t": ["egib"], "k": "wms", "off": "kafle", "url": "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaEwidencjiGruntow", "ly": "budynki", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_egib", "n": "EGiB — obręby ewidencyjne", "t": ["egib", "gran"], "k": "wms", "off": "kafle", "url": "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaEwidencjiGruntow", "ly": "obreby", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_egib", "n": "EGiB — działki jako obiekty (WFS)", "t": ["egib"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/EGIB/WFS/UslugaZbiorcza", "tn": "ms:dzialki", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_egib", "n": "EGiB — budynki jako obiekty (WFS)", "t": ["egib"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/EGIB/WFS/UslugaZbiorcza", "tn": "ms:budynki", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_bdot", "n": "BDOT500 — wybierz warstwę…", "t": ["bdot", "topo"], "k": "browse", "off": "podglad", "url": "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaBazDanychObiektowTopograficznych", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_bdot", "n": "BDOT10k — wybierz warstwę…", "t": ["bdot", "topo"], "k": "browse", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/pub/guest/kompozycja_BDOT10k_WMS/MapServer/WMSServer", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_bdot", "n": "Mapa topograficzna rastrowa", "t": ["topo"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/img/guest/TOPO/MapServer/WMSServer", "ly": "Raster", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_inne", "n": "Uzbrojenie terenu (KIUT)", "t": ["gesut"], "k": "wms", "off": "podglad", "url": "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaUzbrojeniaTerenu", "ly": "gesut", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_inne", "n": "Plany miejscowe (KIMP)", "t": ["plan"], "k": "wms", "off": "podglad", "url": "https://mapy.geoportal.gov.pl/wss/ext/KrajowaIntegracjaMiejscowychPlanowZagospodarowaniaPrzestrzennego", "ly": "plany", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_inne", "n": "Mapa glebowo-rolnicza", "t": ["gleby"], "k": "wms", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/pub/guest/MapaGlebowoRolnicza/MapServer/WMSServer", "ly": "0", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_inne", "n": "Granice administracyjne — wybierz…", "t": ["gran"], "k": "browse", "off": "kafle", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/PRG/WMS/AdministrativeBoundaries", "crs": "EPSG:2180", "z": "kraj", "f": "wms"},
    {"s": "g_prg", "n": "Granice gmin", "t": ["gran"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/PRG/WFS/AdministrativeBoundaries", "tn": "A03_Granice_gmin", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_prg", "n": "Granice powiatów", "t": ["gran"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/PRG/WFS/AdministrativeBoundaries", "tn": "A02_Granice_powiatow", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_prg", "n": "Granice województw", "t": ["gran"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/PRG/WFS/AdministrativeBoundaries", "tn": "A01_Granice_wojewodztw", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_prg", "n": "Punkty adresowe (PRG)", "t": ["gran"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/ext/KrajowaIntegracjaNumeracjiAdresowej", "tn": "ms:prg-adresy", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_prg", "n": "Budynki (INSPIRE)", "t": ["egib"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/wfsBU/guest", "tn": "bu-core2d:Building", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_prg", "n": "Nazwy geograficzne", "t": ["topo"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/wfsGN/guest", "tn": "gn:NamedPlace", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Osnowa pozioma", "t": ["osnowa"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/PodstawowaOsnowaGeodezyjnaPozioma", "tn": "ms:Bazowa_pozioma", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Osnowa wysokościowa", "t": ["osnowa"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/PodstawowaOsnowaGeodezyjnaWysokosciowa", "tn": "ms:Bazowa_wysokosciowa", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Fotopunkty", "t": ["osnowa"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/ZDJ/WFS/Fotopunkty", "tn": "ms:Fotopunkty", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Skorowidz ortofotomapy", "t": ["osnowa", "orto"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/ORTO/WFS/Skorowidze", "tn": "gugik:SkorowidzOrtofomapy2020", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Skorowidz NMT", "t": ["osnowa", "nmt"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/NumerycznyModelTerenuEVRF2007/WFS/Skorowidze", "tn": "gugik:SkorowidzNMT2020", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Skorowidz NMPT", "t": ["osnowa", "nmpt"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/NumerycznyModelPokryciaTerenuEVRF2007/WFS/Skorowidze", "tn": "gugik:SkorowidzNMPT2020", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "g_osn", "n": "Skorowidz BDOT10k", "t": ["osnowa", "bdot"], "k": "wfs", "off": "obiekty", "url": "https://mapy.geoportal.gov.pl/wss/service/PZGIK/BDOT/WFS/PobieranieBDOT10k", "tn": "ms:BDOT10k_powiaty", "crs": "EPSG:2180", "z": "kraj", "f": "wfs"},
    {"s": "um_zdj", "n": "Ortofotomapa Warszawy (bieżąca)", "t": ["orto"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "ORTO", "crs": "EPSG:2178", "a": "bieżąca", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Działki ewidencyjne", "t": ["egib"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "GEODEZJA_DZIALKI", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Budynki", "t": ["egib"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "GEODEZJA_BUDYNKI", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Obręby ewidencyjne", "t": ["egib", "gran"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "GEODEZJA_OBREBY", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Punkty adresowe", "t": ["gran"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "ENOM_PUNKTY_ADRESOWE", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Decyzje o warunkach zabudowy", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "DECYZJE_O_WARUNKACH_ZABUDOWY", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Pozwolenia na budowę", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "DECYZJE_O_POZWOLENIU_NA_BUDOWE", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_ewid", "n": "Więcej warstw serwisu WMS Warszawy…", "t": ["plan", "egib"], "k": "browse", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "crs": "EPSG:2178", "z": "region", "f": "wms"},
    {"s": "um_bdot", "n": "BDOT500, GESUT, gestorzy sieci — obiekty z widoku mapy (wybierz…)", "t": ["bdot", "gesut", "topo"], "k": "umobjects", "off": "wycinek", "f": "portal", "crs": "EPSG:2178", "z": "region"},
    {"s": "um_wfs", "n": "Działki ewidencyjne", "t": ["egib"], "k": "wfs", "off": "obiekty", "url": "https://wms2.um.warszawa.pl/geoserver/wfs/wfs", "tn": "wfs:dzialki", "crs": "EPSG:2178", "z": "region", "f": "wfs"},
    {"s": "um_wfs", "n": "Budynki", "t": ["egib"], "k": "wfs", "off": "obiekty", "url": "https://wms2.um.warszawa.pl/geoserver/wfs/wfs", "tn": "wfs:budynki", "crs": "EPSG:2178", "z": "region", "f": "wfs"},
    {"s": "um_wfs", "n": "Punkty adresowe", "t": ["gran"], "k": "wfs", "off": "obiekty", "url": "https://wms2.um.warszawa.pl/geoserver/wfs/wfs", "tn": "wfs:punkty_adresowe", "crs": "EPSG:2178", "z": "region", "f": "wfs"},
    {"s": "um_wfs", "n": "Ulice", "t": ["gran"], "k": "wfs", "off": "obiekty", "url": "https://wms2.um.warszawa.pl/geoserver/wfs/wfs", "tn": "wfs:ulice", "crs": "EPSG:2178", "z": "region", "f": "wfs"},
    {"s": "um_wfs", "n": "Osnowa pozioma", "t": ["osnowa"], "k": "wfs", "off": "obiekty", "url": "https://wms2.um.warszawa.pl/geoserver/wfs/wfs", "tn": "wfs:Osnowa_pozioma", "crs": "EPSG:2178", "z": "region", "f": "wfs"},
    {"s": "um_wfs", "n": "Osnowa wysokościowa", "t": ["osnowa"], "k": "wfs", "off": "obiekty", "url": "https://wms2.um.warszawa.pl/geoserver/wfs/wfs", "tn": "wfs:Osnowa_wysokosciowa", "crs": "EPSG:2178", "z": "region", "f": "wfs"},
    {"s": "um_zdj", "n": "1935 fotoplan", "t": ["orto", "hist"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_1935", "crs": "EPSG:2180", "a": "1935", "src": "UM_FOTOPLAN_1935", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1944 ortofotomapa (Muzeum Powstania Warszawskiego)", "t": ["orto", "hist"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "MUZEUM_PW_ORTO_1944", "crs": "EPSG:2180", "a": "1944", "src": "UM_MUZEUM_PW_ORTO_1944", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1945 ortofotomapa", "t": ["orto", "hist"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_1945", "crs": "EPSG:2180", "a": "1945", "src": "UM_ORTOFOTO_1945", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1951 zdjęcia lotnicze", "t": ["orto", "hist"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ZDJECIA_1951", "crs": "EPSG:2180", "a": "1951", "src": "UM_ZDJECIA_1951", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1964 zdjęcie satelitarne", "t": ["orto", "hist"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "SATELITA_1964", "crs": "EPSG:2180", "a": "1964", "src": "UM_SATELITA_1964", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1969 zdjęcie satelitarne", "t": ["orto", "hist"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "SATELITA_1969", "crs": "EPSG:2180", "a": "1969", "src": "UM_SATELITA_1969", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1976-1977 fotoszkic", "t": ["orto", "hist"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOSZKIC_1976", "crs": "EPSG:2180", "a": "1976-1977", "src": "UM_FOTOSZKIC_1976", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1982 fotoszkic", "t": ["orto", "hist"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOSZKIC_1982", "crs": "EPSG:2180", "a": "1982", "src": "UM_FOTOSZKIC_1982", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1987 fotoszkic", "t": ["orto", "hist"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOSZKIC_1987", "crs": "EPSG:2180", "a": "1987", "src": "UM_FOTOSZKIC_1987", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1990-1994 fotoszkic", "t": ["orto", "hist"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOSZKIC_1990_1994", "crs": "EPSG:2180", "a": "1990-1994", "src": "UM_FOTOSZKIC_1990_1994", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "1997 mozaika zdjęć lotniczych", "t": ["orto", "hist"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "MOZAIKA_1997", "crs": "EPSG:2180", "a": "1997", "src": "UM_MOZAIKA_1997", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2001 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2001", "crs": "EPSG:2180", "a": "2001", "src": "UM_ORTOFOTO_2001", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2005 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2005", "crs": "EPSG:2180", "a": "2005", "src": "UM_ORTOFOTO_2005", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2008 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2008", "crs": "EPSG:2180", "a": "2008", "src": "UM_ORTOFOTO_2008", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2010 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2010", "crs": "EPSG:2180", "a": "2010", "src": "UM_ORTOFOTO_2010", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2011 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2011", "crs": "EPSG:2180", "a": "2011", "src": "UM_FOTOPLAN_2011", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2012 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2012", "crs": "EPSG:2180", "a": "2012", "src": "UM_FOTOPLAN_2012", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2013 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2013", "crs": "EPSG:2180", "a": "2013", "src": "UM_ORTOFOTO_2013", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2014 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2014", "crs": "EPSG:2180", "a": "2014", "src": "UM_FOTOPLAN_2014", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2015 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2015", "crs": "EPSG:2180", "a": "2015", "src": "UM_FOTOPLAN_2015", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2016 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2016", "crs": "EPSG:2180", "a": "2016", "src": "UM_FOTOPLAN_2016", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2017 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2017", "crs": "EPSG:2180", "a": "2017", "src": "UM_FOTOPLAN_2017", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2018 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2018", "crs": "EPSG:2180", "a": "2018", "src": "UM_FOTOPLAN_2018", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2019 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2019", "crs": "EPSG:2180", "a": "2019", "src": "UM_FOTOPLAN_2019", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2020 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2020", "crs": "EPSG:2180", "a": "2020", "src": "UM_FOTOPLAN_2020", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2021 fotoplan", "t": ["orto"], "k": "gdalwms", "off": "podglad", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FOTOPLAN_2021", "crs": "EPSG:2180", "a": "2021", "src": "UM_FOTOPLAN_2021", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2022 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2022", "crs": "EPSG:2180", "a": "2022", "src": "UM_ORTOFOTO_2022", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2023 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2023", "crs": "EPSG:2180", "a": "2023", "src": "UM_ORTOFOTO_2023", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2024 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2024", "crs": "EPSG:2180", "a": "2024", "src": "UM_ORTOFOTO_2024", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2025 ortofotomapa", "t": ["orto"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ORTOFOTO_2025", "crs": "EPSG:2180", "a": "2025", "src": "UM_ORTOFOTO_2025", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2011 fotoplan (wariant N)", "t": ["orto"], "k": "wms", "off": "podglad", "url": "https://wms.um.warszawa.pl/serwis", "ly": "RASTER_FOTOPLAN_2011N", "crs": "EPSG:2180", "a": "2011", "src": "UMW_RASTER_FOTOPLAN_2011N", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2018 fotoplan skośny, nalot z północy (widać strony południowe)", "t": ["orto"], "k": "wms", "off": "podglad", "url": "https://wms.um.warszawa.pl/serwis", "ly": "RASTER_FOTOPLAN_2018_N", "crs": "EPSG:2180", "a": "2018", "src": "UMW_RASTER_FOTOPLAN_2018_N", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2018 fotoplan skośny, nalot z południa (widać strony północne)", "t": ["orto"], "k": "wms", "off": "podglad", "url": "https://wms.um.warszawa.pl/serwis", "ly": "RASTER_FOTOPLAN_2018_S", "crs": "EPSG:2180", "a": "2018", "src": "UMW_RASTER_FOTOPLAN_2018_S", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2018 fotoplan skośny, nalot ze wschodu (widać strony zachodnie)", "t": ["orto"], "k": "wms", "off": "podglad", "url": "https://wms.um.warszawa.pl/serwis", "ly": "RASTER_FOTOPLAN_2018_E", "crs": "EPSG:2180", "a": "2018", "src": "UMW_RASTER_FOTOPLAN_2018_E", "z": "region", "f": "wms"},
    {"s": "um_zdj", "n": "2018 fotoplan skośny, nalot z zachodu (widać strony wschodnie)", "t": ["orto"], "k": "wms", "off": "podglad", "url": "https://wms.um.warszawa.pl/serwis", "ly": "RASTER_FOTOPLAN_2018_W", "crs": "EPSG:2180", "a": "2018", "src": "UMW_RASTER_FOTOPLAN_2018_W", "z": "region", "f": "wms"},
    {"s": "um_rzezba", "n": "cieniowanie NMT 2022", "t": ["nmt"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "HILLSHADE NMT 2022", "crs": "EPSG:2180", "a": "2022", "src": "UM_HILLSHADE_NMT_2022", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: zasięgi koron wg gatunków, część 1", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_ZASIEG_KORON", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_ZASIEG_KORON", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: zasięgi koron wg gatunków, część 2", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_ZASIEG_KORON2", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_ZASIEG_KORON2", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: NDVI koron, część 1", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_NDVI", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_NDVI", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: NDVI koron, część 2", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_NDVI2", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_NDVI2", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: defoliacja koron, część 1", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_KL_DEF", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_KL_DEF", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: defoliacja koron, część 2", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_KL_DEF2", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_KL_DEF2", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: przebarwienia koron, część 1", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_KL_PRZ", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_KL_PRZ", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "Mapa Koron Drzew: przebarwienia koron, część 2", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "BOS_ZIELEN_KL_PRZ2", "crs": "EPSG:2180", "src": "UM_BOS_ZIELEN_KL_PRZ2", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2007-05-03", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2007_05_03", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2007_05_03", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2007-05-19", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2007_05_19", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2007_05_19", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2009-08-28", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2009_08_28", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2009_08_28", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2013-05-19", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2013_05_19", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2013_05_19", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2013-06-20", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2013_06_20", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2013_06_20", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2013-09-08", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2013_09_08", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2013_09_08", "z": "region", "f": "wms"},
    {"s": "um_ziel", "n": "NDVI satelitarne 2014-05-22", "t": ["ziel"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NDVI_2014_05_22", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NDVI_2014_05_22", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "plan Lerouge'a 1768", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "LEROUGE_1768", "crs": "EPSG:2180", "src": "UM_LEROUGE_1768", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "plan Bacha 1808", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "PLAN_BACHA_1808", "crs": "EPSG:2180", "src": "UM_PLAN_BACHA_1808", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "fortyfikacje 1831", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "FORTYFIKACJE_1831", "crs": "EPSG:2180", "src": "UM_FORTYFIKACJE_1831", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "plan Lindleya", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "LINDLEY", "crs": "EPSG:2180", "src": "UM_LINDLEY", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "plan miasta 1936", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "PLAN_1936", "crs": "EPSG:2180", "src": "UM_PLAN_1936", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "mapa glinianek 1936", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "MAPA_WARSZAWY_GLINIANKI_1936", "crs": "EPSG:2180", "src": "UM_MAPA_WARSZAWY_GLINIANKI_1936", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "plan miasta 1939", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "PLAN_1939", "crs": "EPSG:2180", "src": "UM_PLAN_1939", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "mapa 1941 (Polona)", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "HIST_POLONA_MAPA_1941", "crs": "EPSG:2180", "src": "UM_HIST_POLONA_MAPA_1941", "z": "region", "f": "wms"},
    {"s": "um_hist", "n": "mapa 1960", "t": ["hist"], "k": "gdalwms", "off": "wycinek", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "MAPA_1960", "crs": "EPSG:2180", "src": "UM_MAPA_1960", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 03.05.2007", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2007_05_03", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2007_05_03", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 19.05.2007", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2007_05_19", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2007_05_19", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 28.08.2009", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2009_08_28", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2009_08_28", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 19.05.2013", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2013_05_19", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2013_05_19", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 20.06.2013", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2013_06_20", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2013_06_20", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 08.09.2013", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2013_09_08", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2013_09_08", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "temperatura powierzchni 22.05.2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TEMPERATURA_2014_05_22", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TEMPERATURA_2014_05_22", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 03.05.2007", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2007_05_03", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2007_05_03", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 19.05.2007", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2007_05_19", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2007_05_19", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 28.08.2009", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2009_08_28", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2009_08_28", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 19.05.2013", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2013_05_19", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2013_05_19", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 20.06.2013", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2013_06_20", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2013_06_20", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 08.09.2013", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2013_09_08", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2013_09_08", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "albedo 22.05.2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_ALBEDO_2014_05_22", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_ALBEDO_2014_05_22", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "średnia roczna temperatura powietrza", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_SR_TEMPERATURA_ROCZNA", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_SR_TEMPERATURA_ROCZNA", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "średnia temperatura powietrza latem", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_SR_TEMP_LATO", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_SR_TEMP_LATO", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "średnia temperatura powietrza zimą 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_SR_TEMP_ZIMA", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_SR_TEMP_ZIMA", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "noce tropikalne", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NOCE_TROPIKALNE", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NOCE_TROPIKALNE", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "noce bardzo ciepłe", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NOCE_BARDZO_CIEPLE", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NOCE_BARDZO_CIEPLE", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "dni bardzo mroźne", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_DNI_BARDZO_MROZNE", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_DNI_BARDZO_MROZNE", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "nieprzepuszczalność powierzchni (klasy co 10%)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NIEPRZEPUSZCZALNOSC_10", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NIEPRZEPUSZCZALNOSC_10", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "nieprzepuszczalność powierzchni (klasy co 20%)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_NIEPRZEPUSZCZALNOSC_20", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_NIEPRZEPUSZCZALNOSC_20", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "powierzchnia biologicznie czynna 2006", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PBC_2006", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PBC_2006", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "powierzchnia biologicznie czynna 2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PBC_2014", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PBC_2014", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "powierzchnia biologicznie czynna w jednostkach funkcjonalno-przestrzennych 2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PBC_SPW_2014", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PBC_SPW_2014", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "średnia roczna suma opadów 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_OPAD_SUMA_ROK", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_OPAD_SUMA_ROK", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "średnia suma opadu latem 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_OPAD_SUMA_LATO", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_OPAD_SUMA_LATO", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "średnia suma opadu zimą 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_OPAD_SUMA_ZIMA", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_OPAD_SUMA_ZIMA", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "dni z opadem powyżej 10 mm 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_OPAD_SUMA_10", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_OPAD_SUMA_10", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "dni z opadem powyżej 20 mm 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_OPAD_SUMA_20", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_OPAD_SUMA_20", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "okresy bezopadowe dłuższe niż 10 dni 2008-2014", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_BEZOPAD_10", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_BEZOPAD_10", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "suma dobowa opadu 3.06.2010", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_OPAD_03062010", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_OPAD_03062010", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: średnia roczna temperatura 2041-2050 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TAS1_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TAS1_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: średnia roczna temperatura 2041-2050 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TAS1_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TAS1_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: średnia roczna temperatura 2081-2090 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TAS2_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TAS2_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: średnia roczna temperatura 2081-2090 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TAS2_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TAS2_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: noce tropikalne 2041-2050 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TR1_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TR1_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: noce tropikalne 2041-2050 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TR1_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TR1_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: noce tropikalne 2081-2090 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TR2_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TR2_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: noce tropikalne 2081-2090 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_TR2_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_TR2_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: długość okresu wegetacyjnego 2041-2050 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_GSL1_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_GSL1_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: długość okresu wegetacyjnego 2041-2050 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_GSL1_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_GSL1_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: długość okresu wegetacyjnego 2081-2090 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_GSL2_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_GSL2_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: długość okresu wegetacyjnego 2081-2090 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_GSL2_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_GSL2_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: początek okresu wegetacyjnego 2041-2050 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_DGSL1_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_DGSL1_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: początek okresu wegetacyjnego 2041-2050 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_DGSL1_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_DGSL1_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: początek okresu wegetacyjnego 2081-2090 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_DGSL2_45", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_DGSL2_45", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: początek okresu wegetacyjnego 2081-2090 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_DGSL2_85", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_DGSL2_85", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: roczna suma opadów 2041-2050 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PR_RCP45_2041-2050", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PR_RCP45_2041-2050", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: roczna suma opadów 2041-2050 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PR_RCP85_2041-2050", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PR_RCP85_2041-2050", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: roczna suma opadów 2081-2090 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PR_RCP45_2081-2090", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PR_RCP45_2081-2090", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: roczna suma opadów 2081-2090 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_PR_RCP85_2081-2090", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_PR_RCP85_2081-2090", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: dni z opadem >= 20 mm 2041-2050 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_R20_RCP45_2041_2050", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_R20_RCP45_2041_2050", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: dni z opadem >= 20 mm 2041-2050 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_R20_RCP85_2041_2050", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_R20_RCP85_2041_2050", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: dni z opadem >= 20 mm 2081-2090 (RCP 4.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_R20_RCP45_2081_2090", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_R20_RCP45_2081_2090", "z": "region", "f": "wms"},
    {"s": "um_klim", "n": "scenariusz: dni z opadem >= 20 mm 2081-2090 (RCP 8.5)", "t": ["klim"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "ADAPTCITY_R20_RCP85_2081_2090", "crs": "EPSG:2180", "src": "UM_ADAPTCITY_R20_RCP85_2081_2090", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas drogowy 2022, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_DROGOWY_LDWN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_DROGOWY_LDWN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas drogowy 2022, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_DROGOWY_LN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_DROGOWY_LN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas tramwajowy 2022, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_TRAMWAJOWY_LDWN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_TRAMWAJOWY_LDWN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas tramwajowy 2022, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_TRAMWAJOWY_LN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_TRAMWAJOWY_LN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas kolejowy 2022, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_KOLEJOWY_LDWN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_KOLEJOWY_LDWN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas kolejowy 2022, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_KOLEJOWY_LN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_KOLEJOWY_LN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas lotniczy 2022, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_LOTNICZY_LDWN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_LOTNICZY_LDWN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas lotniczy 2022, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_LOTNICZY_LN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_LOTNICZY_LN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas przemysłowy 2022, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_PRZEMYSLOWY_LDWN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_PRZEMYSLOWY_LDWN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas przemysłowy 2022, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_PRZEMYSLOWY_LN_2022", "crs": "EPSG:2180", "src": "UMW_HALAS_PRZEMYSLOWY_LN_2022", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas drogowy 2017, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_DROGOWY_LDWN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_DROGOWY_LDWN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas drogowy 2017, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_DROGOWY_LN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_DROGOWY_LN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas tramwajowy 2017, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_TRAMWAJOWY_LDWN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_TRAMWAJOWY_LDWN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas tramwajowy 2017, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_TRAMWAJOWY_LN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_TRAMWAJOWY_LN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas kolejowy 2017, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_KOLEJOWY_LDWN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_KOLEJOWY_LDWN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas kolejowy 2017, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_KOLEJOWY_LN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_KOLEJOWY_LN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas lotniczy 2017, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_LOTNICZY_LDWN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_LOTNICZY_LDWN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas lotniczy 2017, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_LOTNICZY_LN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_LOTNICZY_LN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas przemysłowy 2017, LDWN (doba, z wagą wieczoru i nocy)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_PRZEMYSLOWY_LDWN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_PRZEMYSLOWY_LDWN_2017", "z": "region", "f": "wms"},
    {"s": "um_halas", "n": "hałas przemysłowy 2017, LN (noc)", "t": ["halas"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "HALAS_PRZEMYSLOWY_LN_2017", "crs": "EPSG:2180", "src": "UMW_HALAS_PRZEMYSLOWY_LN_2017", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: plany obowiązujące (zasięgi)", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_ZAKRESY_OBOWIAZUJACE", "crs": "EPSG:2180", "src": "UMW_MPZP_ZAKRESY_OBOWIAZUJACE", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: plany sporządzane (zasięgi)", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_ZAKRESY_SPORZADZANE", "crs": "EPSG:2180", "src": "UMW_MPZP_ZAKRESY_SPORZADZANE", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: przeznaczenie terenu", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_PRZEZNACZENIE_TERENU", "crs": "EPSG:2180", "src": "UMW_MPZP_PRZEZNACZENIE_TERENU", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: nieprzekraczalne linie zabudowy", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_NIEPRZEKRACZALNE_LINIE_ZABUDOWY", "crs": "EPSG:2180", "src": "UMW_MPZP_NIEPRZEKRACZALNE_LINIE_ZABUDOWY", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: obowiązujące linie zabudowy", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_OBOWIAZUJACE_LINIE_ZABUDOWY", "crs": "EPSG:2180", "src": "UMW_MPZP_OBOWIAZUJACE_LINIE_ZABUDOWY", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: obszary ochrony środowiska", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_GRANICE_OBSZAROW_OBJETYCH_OCHRONA_SRODOWISKA", "crs": "EPSG:2180", "src": "UMW_MPZP_GRANICE_OBSZAROW_OBJETYCH_OCHRONA_SRODOWISKA", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: obszary ochrony konserwatorskiej", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_GRANICE_OBSZAROW_OBJETYCH_OCHRONA_KONSERWATORSKA", "crs": "EPSG:2180", "src": "UMW_MPZP_GRANICE_OBSZAROW_OBJETYCH_OCHRONA_KONSERWATORSKA", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: strefy archeologiczne", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_STREFY_ARCHEOLOGICZNE", "crs": "EPSG:2180", "src": "UMW_MPZP_STREFY_ARCHEOLOGICZNE", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "MPZP: pomniki przyrody", "t": ["plan"], "k": "wms", "off": "kafle", "url": "https://wms.um.warszawa.pl/serwis", "ly": "MPZP_POMNIKI_PRZYRODY", "crs": "EPSG:2180", "src": "UMW_MPZP_POMNIKI_PRZYRODY", "z": "region", "f": "wms"},
    {"s": "um_rzezba", "n": "koryto Wisły 2015", "t": ["orto", "nmt"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "KORYTO_WISLY_2015", "crs": "EPSG:2180", "a": "2015", "src": "UM_KORYTO_WISLY_2015", "z": "region", "f": "wms"},
    {"s": "um_plan", "n": "studium uwarunkowań", "t": ["plan"], "k": "gdalwms", "off": "kafle", "url": "https://mapa.um.warszawa.pl/mapviewer/wms?DATASOURCE=DANE_WAWA", "ly": "STUDIUM_UWARUNKOWAN", "crs": "EPSG:2180", "src": "UM_STUDIUM_UWARUNKOWAN", "z": "region", "f": "wms"}
  ]
  // [WF-BASEMAP-CATALOG-DATA] end

  property string searchText: ""
  property var filterScope: []
  property var filterTheme: []
  property var filterFormat: []
  property var filterOffline: []
  property var openNodes: ({})
  property var rows: []
  property var counts: ({})
  property var searchIndex: []
  property bool customOpen: false
  // warstwa „wybierz warstwę…”, dla której otwarto wykaz warstw usługi
  property var browseItem: null

  readonly property bool filtersActive: filterScope.length + filterTheme.length + filterFormat.length + filterOffline.length > 0
  readonly property var popularLayers: catalogLayers.filter(function (l) {
    return l.pop !== undefined;
  })

  function fold(s) {
    const from = "ąćęłńóśźż";
    const to = "acelnoszz";
    const low = (s || "").toLowerCase();
    let out = "";
    for (let i = 0; i < low.length; ++i) {
      const j = from.indexOf(low[i]);
      out += j >= 0 ? to[j] : low[i];
    }
    return out;
  }

  function serverOf(l) {
    for (let i = 0; i < catalogServers.length; ++i)
      if (catalogServers[i].id === l.s)
        return catalogServers[i];
    return null;
  }

  function nameOf(list, id) {
    for (let i = 0; i < list.length; ++i)
      if (list[i].id === id)
        return list[i];
    return null;
  }

  function buildSearchIndex() {
    const idx = [];
    for (let i = 0; i < catalogLayers.length; ++i) {
      const l = catalogLayers[i];
      const sv = serverOf(l);
      let words = l.n + " " + (sv ? sv.n : "") + " " + (l.a !== undefined ? l.a : "") + " " + (l.ly !== undefined ? l.ly : "");
      for (let j = 0; j < l.t.length; ++j) {
        const th = nameOf(catalogThemes, l.t[j]);
        if (th)
          words += " " + th.n;
      }
      idx.push(fold(words));
    }
    searchIndex = idx;
  }

  // filtr: wewnątrz grupy „lub”, między grupami „i”; skip = grupa liczona w licznikach
  function passes(l, skip) {
    if (skip !== "z" && filterScope.length > 0 && filterScope.indexOf(l.z) < 0)
      return false;
    if (skip !== "t" && filterTheme.length > 0 && !l.t.some(function (x) {
        return filterTheme.indexOf(x) >= 0;
      }))
      return false;
    if (skip !== "f" && filterFormat.length > 0 && filterFormat.indexOf(l.f) < 0)
      return false;
    if (skip !== "o" && filterOffline.length > 0 && filterOffline.indexOf(l.off) < 0)
      return false;
    return true;
  }

  function bump(c, key) {
    c[key] = (c[key] || 0) + 1;
  }

  function rebuild() {
    const q = fold(searchText.trim());
    const active = q !== "" || filtersActive;
    const c = {};
    const shown = [];
    for (let i = 0; i < catalogLayers.length; ++i) {
      const l = catalogLayers[i];
      if (q !== "" && searchIndex[i].indexOf(q) < 0)
        continue;
      if (passes(l, "z"))
        bump(c, "z:" + l.z);
      if (passes(l, "t"))
        for (let j = 0; j < l.t.length; ++j)
          bump(c, "t:" + l.t[j]);
      if (passes(l, "f"))
        bump(c, "f:" + l.f);
      if (passes(l, "o"))
        bump(c, "o:" + l.off);
      if (passes(l, ""))
        shown.push(i);
    }
    const r = [];
    for (let a = 0; a < catalogScopes.length; ++a) {
      const sc = catalogScopes[a];
      const inside = [];
      let n = 0;
      for (let b = 0; b < catalogServers.length; ++b) {
        const sv = catalogServers[b];
        if (sv.z !== sc.id)
          continue;
        const items = shown.filter(function (i) {
          return catalogLayers[i].s === sv.id;
        });
        if (items.length === 0)
          continue;
        n += items.length;
        const open = openNodes[sv.id] !== undefined ? openNodes[sv.id] : active;
        inside.push({ "type": "server", "key": sv.id, "name": sv.n, "note": sv.o, "count": items.length, "open": open });
        if (open)
          for (let k = 0; k < items.length; ++k)
            inside.push({ "type": "layer", "idx": items[k] });
      }
      if (n === 0)
        continue;
      const scopeOpen = openNodes[sc.id] !== undefined ? openNodes[sc.id] : true;
      r.push({ "type": "scope", "key": sc.id, "name": sc.n, "count": n, "open": scopeOpen });
      if (scopeOpen)
        for (let k = 0; k < inside.length; ++k)
          r.push(inside[k]);
    }
    counts = c;
    rows = r;
  }

  function toggleNode(key, isOpen, rowIndex) {
    const y = catalogView.contentY;
    const o = Object.assign({}, openNodes);
    o[key] = !isOpen;
    openNodes = o;
    rebuild();
    catalogView.contentY = y;
    Qt.callLater(function () {
      catalogView.positionViewAtIndex(rowIndex, ListView.Contain);
    });
  }

  function filterList(g) {
    return g === "z" ? filterScope : g === "t" ? filterTheme : g === "f" ? filterFormat : filterOffline;
  }

  function toggleFilter(g, id) {
    const list = filterList(g).slice();
    const i = list.indexOf(id);
    if (i >= 0)
      list.splice(i, 1);
    else
      list.push(id);
    if (g === "z")
      filterScope = list;
    else if (g === "t")
      filterTheme = list;
    else if (g === "f")
      filterFormat = list;
    else
      filterOffline = list;
    openNodes = ({});
    rebuild();
  }

  function clearFilters() {
    filterScope = [];
    filterTheme = [];
    filterFormat = [];
    filterOffline = [];
    openNodes = ({});
    rebuild();
  }

  function selectedCount(g) {
    return g === "o" ? filterFormat.length + filterOffline.length : filterList(g).length;
  }

  function filterSections(g) {
    if (g === "z")
      return [{ "g": "z", "title": "", "values": catalogScopes }];
    if (g === "t")
      return [{ "g": "t", "title": "", "values": catalogThemes }];
    return [{ "g": "f", "title": qsTr("Format"), "values": catalogFormats }, { "g": "o", "title": qsTr("Zapis do pracy bez sieci"), "values": catalogOffline }];
  }

  function offlineColor(off) {
    if (off === "podglad")
      return t.secondaryTextColor;
    if (off === "wycinek")
      return t.warningColor;
    return t.goodColor;
  }

  Component.onCompleted: {
    buildSearchIndex();
    rebuild();
  }

  Timer {
    id: searchTimer
    interval: 200
    onTriggered: {
      basemapScreen.openNodes = ({});
      basemapScreen.rebuild();
    }
  }

  onSearchTextChanged: searchTimer.restart()

  // WorkFieldGIS 29.12.2026 [WF-BASEMAP-BUSY] — dodanie warstwy WMS/WFS i wykaz warstw pobierają
  // opis usługi w głównym wątku: ekran stał bez znaku życia i prowokował do ponownego klikania
  // (Piotr, telefon, 23:31). Teraz najpierw okienko „Dodaję podkład…”, dopiero po chwili (żeby
  // zdążyło się narysować) samo dodanie; kolejne kliknięcia w tym czasie są pomijane.
  property bool busy: false
  property string busyText: ""
  property var busyAction: null

  function runBusy(text, action) {
    if (basemapScreen.busy) {
      console.log("WorkField [WF-BASEMAP-BUSY]: pominięte kliknięcie — trwa: " + basemapScreen.busyText);
      return;
    }
    basemapScreen.busy = true;
    basemapScreen.busyText = text;
    basemapScreen.busyAction = action;
    busyPopup.open();
    busyTimer.start();
  }

  function runPending() {
    const action = basemapScreen.busyAction;
    basemapScreen.busyAction = null;
    const started = Date.now();
    try {
      if (action)
        action();
    } catch (e) {
      console.log("WorkField [WF-BASEMAP-BUSY]: błąd: " + e);
    }
    busyPopup.close();
    basemapScreen.busy = false;
    console.log("WorkField [WF-BASEMAP-BUSY]: " + basemapScreen.busyText + " " + (Date.now() - started) + " ms");
  }

  Timer {
    id: busyTimer

    interval: 80
    onTriggered: basemapScreen.runPending()
  }

  Popup {
    id: busyPopup

    modal: true
    closePolicy: Popup.NoAutoClose
    anchors.centerIn: Overlay.overlay
    width: 280
    padding: 16

    contentItem: Column {
      spacing: 10

      BusyIndicator {
        anchors.horizontalCenter: parent.horizontalCenter
        running: busyPopup.visible
      }
      Text {
        width: parent.width
        text: basemapScreen.busyText
        font: t.defaultFont
        color: t.mainTextColor
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
      }
      Text {
        width: parent.width
        text: qsTr("Czekam na odpowiedź serwera. Ekran może na chwilę zastygnąć.")
        font: t.tinyFont
        color: t.secondaryTextColor
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
      }
    }
  }

  // WorkFieldGIS 30.12.2026 [WF-UM-OBJECTS] — obiekty BDOT500 z mapy zasadniczej portalu
  // mapa.um.warszawa.pl, jak w wtyczce Urban (zasadnicza_um). Piotr 30.12, 11:35: „To nie jest
  // pełna baza BDOT, tylko jej publiczna część” — reguła wydania publicznego wtyczki: najwyżej
  // 1 km² z widoku mapy na raz, zapis w folderze „podklady” projektu z metryczką, przy pierwszym
  // użyciu raz pytanie o warunki Urzędu. Pobieranie i zapis w C++ (UmMapObjects) bez blokowania ekranu.
  // 12:37: także GESUT i dane gestorów sieci (Urban zasadnicza_um.PREVIEW_SETS, ta sama reguła 1 km²)
  // oraz styl jak w Urbanie; przycisk nadaje go też warstwom pobranym wcześniej.
  readonly property bool umAvailable: typeof UmMapObjects !== "undefined"
  property var umSets: [] // [{set, label, note, entries: [{id, label, themes}]}]
  property int umEarlierLayers: 0
  property var umChecked: ({})
  property var umBbox: []
  property var umArea: ({})
  property string umState: "choose" // choose | terms | run
  property string umStatus: ""
  property int umDone: 0
  property int umTotal: 0

  function umReadExtent() {
    if (typeof iface === "undefined" || typeof dashBoard === "undefined")
      return [];
    const points = iface.visibleExtentPointsIn2180(dashBoard.mapSettings, 2);
    if (!points || points.length === 0)
      return [];
    let x0 = points[0].x, y0 = points[0].y, x1 = points[0].x, y1 = points[0].y;
    for (const p of points) {
      x0 = Math.min(x0, p.x);
      y0 = Math.min(y0, p.y);
      x1 = Math.max(x1, p.x);
      y1 = Math.max(y1, p.y);
    }
    return [x0, y0, x1, y1];
  }

  function openUmObjects() {
    if (!basemapScreen.umAvailable) {
      displayToast(qsTr("Ta wersja aplikacji nie ma pobierania obiektów z mapy UM"), "warning");
      return;
    }
    if (!UmMapObjects.busy) {
      const sets = UmMapObjects.sets();
      for (const set of sets)
        set.entries = UmMapObjects.themes(set.set);
      basemapScreen.umSets = sets;
      if (Object.keys(basemapScreen.umChecked).length === 0) {
        // domyślnie BDOT500 i GESUT; gestorzy mają po kilka warstw na sieć — wybór świadomy
        const checked = {};
        for (const set of sets)
          for (const entry of set.entries)
            checked[entry.id] = set.set !== "gestorzy";
        basemapScreen.umChecked = checked;
      }
      basemapScreen.umEarlierLayers = UmMapObjects.downloadedLayers(qgisProject).length;
      basemapScreen.umBbox = basemapScreen.umReadExtent();
      basemapScreen.umArea = UmMapObjects.checkArea(basemapScreen.umBbox);
      basemapScreen.umStatus = "";
      basemapScreen.umState = settings.value("WorkField/umTermsAccepted", "") === UmMapObjects.termsVersion() ? "choose" : "terms";
    }
    umObjectsPopup.open();
  }

  function umSelectedKeys() {
    const keys = [];
    for (const set of basemapScreen.umSets)
      for (const entry of set.entries)
        if (basemapScreen.umChecked[entry.id] === true)
          keys.push(entry.id);
    return keys;
  }

  // zapytań razem: kafle widoku × tematy serwera zaznaczonych pozycji
  function umRequests() {
    let themes = 0;
    for (const set of basemapScreen.umSets)
      for (const entry of set.entries)
        if (basemapScreen.umChecked[entry.id] === true)
          themes += entry.themes;
    return themes * (basemapScreen.umArea.tiles !== undefined ? basemapScreen.umArea.tiles : 0);
  }

  // 13:03: styl i drzewo (zbiór → zwinięta pozycja → warstwy) także dla warstw pobranych wcześniej;
  // przebudowa grup przenosi węzły drzewa — lista legendy zamrożona ([WF-BASEMAP-FREEZE])
  function umRestyle() {
    const count = UmMapObjects.restyleLayers(qgisProject);
    const tree = typeof flatLayerTree !== "undefined" ? flatLayerTree : null;
    const ownFreeze = tree !== null && !tree.isFrozen;
    if (ownFreeze)
      tree.freeze();
    let groups = 0;
    try {
      groups = UmMapObjects.organizeLayers(qgisProject);
    } catch (e) {
      console.log("WorkField [WF-UM-OBJECTS]: porządkowanie grup nie powiodło się: " + e);
    }
    if (ownFreeze)
      tree.unfreeze(true);
    if (typeof layerTreeBridge !== "undefined" && layerTreeBridge)
      layerTreeBridge.setCanvasLayers();
    displayToast(qsTr("Nowy styl: %1 warstw z mapy UM, grupy uporządkowane: %2").arg(count).arg(groups));
  }

  function umSetChecked(key, on) {
    const checked = Object.assign({}, basemapScreen.umChecked);
    checked[key] = on;
    basemapScreen.umChecked = checked;
  }

  function umStart() {
    const started = UmMapObjects.start(qgisProject, basemapScreen.umBbox, basemapScreen.umSelectedKeys());
    if (!started.ok) {
      basemapScreen.umStatus = started.message;
      return;
    }
    basemapScreen.umDone = 0;
    basemapScreen.umTotal = started.tiles;
    basemapScreen.umStatus = qsTr("Łączę z portalem UM…");
    basemapScreen.umState = "run";
  }

  function umFinished(result) {
    if (!result.ok) {
      basemapScreen.umState = "choose";
      basemapScreen.umStatus = result.message;
      displayToast(result.message, "warning");
      return;
    }
    // [WF-BASEMAP-FREEZE] lista legendy zamrożona na czas dodania grupy i warstw
    const tree = typeof flatLayerTree !== "undefined" ? flatLayerTree : null;
    const ownFreeze = tree !== null && !tree.isFrozen;
    if (ownFreeze)
      tree.freeze();
    let added = 0;
    try {
      added = UmMapObjects.addToProject(qgisProject, result);
    } catch (e) {
      console.log("WorkField [WF-UM-OBJECTS]: dodanie warstw nie powiodło się: " + e);
    }
    if (ownFreeze)
      tree.unfreeze(true);
    if (added > 0 && typeof layerTreeBridge !== "undefined" && layerTreeBridge)
      layerTreeBridge.setCanvasLayers();
    console.log("WorkField [WF-UM-OBJECTS]: dodano warstw: " + added + " z " + result.path);
    umObjectsPopup.close();
    if (added > 0) {
      displayToast(result.message);
      basemapScreen.close();
    } else {
      displayToast(qsTr("Plik zapisany, ale nie udało się dodać warstw: %1").arg(result.path), "warning");
    }
  }

  Connections {
    target: basemapScreen.umAvailable ? UmMapObjects : null

    function onProgress(done, total, text) {
      basemapScreen.umDone = done;
      basemapScreen.umTotal = total;
      basemapScreen.umStatus = text;
    }

    function onFinished(result) {
      basemapScreen.umFinished(result);
    }
  }

  Popup {
    id: umObjectsPopup

    modal: true
    closePolicy: basemapScreen.umState === "run" ? Popup.NoAutoClose : Popup.CloseOnEscape | Popup.CloseOnPressOutside
    anchors.centerIn: Overlay.overlay
    width: Math.min(380, (Overlay.overlay ? Overlay.overlay.width : 380) - 24)
    padding: 16

    contentItem: ColumnLayout {
      spacing: 8

      Text {
        Layout.fillWidth: true
        text: qsTr("Mapa zasadnicza UM (Warszawa)")
        font: t.strongFont
        color: t.mainTextColor
        wrapMode: Text.WordWrap
      }

      // --- raz: warunki Urzędu
      Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(termsText.implicitHeight, 340)
        visible: basemapScreen.umState === "terms"
        clip: true
        contentHeight: termsText.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        Text {
          id: termsText
          width: parent.width
          text: basemapScreen.umAvailable ? UmMapObjects.termsText() : ""
          font: t.tipFont
          color: t.mainTextColor
          wrapMode: Text.WordWrap
        }
      }

      // --- wybór tematów
      Text {
        Layout.fillWidth: true
        visible: basemapScreen.umState === "choose"
        text: qsTr("Publiczny podgląd mapy zasadniczej, nie pełne bazy BDOT500 i GESUT. Obiekty z bieżącego widoku mapy, najwyżej %1 km² na raz; plik trafia do folderu „podklady” projektu, z metryczką.").arg(basemapScreen.umAvailable ? UmMapObjects.maxKm2() : 1)
        font: t.tipFont
        color: t.secondaryTextColor
        wrapMode: Text.WordWrap
      }

      Text {
        Layout.fillWidth: true
        visible: basemapScreen.umState === "choose"
        text: basemapScreen.umArea.ok === true ? qsTr("Widok mapy: %1 km²; zapytań razem: %2").arg(Number(basemapScreen.umArea.km2).toFixed(2).replace(".", ",")).arg(basemapScreen.umRequests()) : (basemapScreen.umArea.message !== undefined ? basemapScreen.umArea.message + " " + qsTr("Zamknij okno, ustaw widok mapy i wybierz tę pozycję jeszcze raz.") : "")
        font: t.tipFont
        color: basemapScreen.umArea.ok === true ? t.goodColor : t.warningColor
        wrapMode: Text.WordWrap
      }

      Flickable {
        id: umList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(umListColumn.implicitHeight, (Overlay.overlay ? Overlay.overlay.height : 800) * 0.45)
        visible: basemapScreen.umState === "choose"
        clip: true
        contentHeight: umListColumn.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: umListColumn

          width: umList.width

          Repeater {
            model: basemapScreen.umState === "choose" ? basemapScreen.umSets : []

            delegate: Column {
              id: umSetBlock

              required property var modelData

              width: umListColumn.width

              Text {
                width: parent.width
                topPadding: 6
                text: umSetBlock.modelData.label
                font: t.strongTipFont
                color: t.mainTextColor
                wrapMode: Text.WordWrap
              }
              Text {
                width: parent.width
                visible: umSetBlock.modelData.note !== ""
                text: umSetBlock.modelData.note
                font: t.tinyFont
                color: t.secondaryTextColor
                wrapMode: Text.WordWrap
              }
              Repeater {
                model: umSetBlock.modelData.entries

                delegate: CheckBox {
                  required property var modelData

                  width: umSetBlock.width
                  text: modelData.label
                  font: t.defaultFont
                  checked: basemapScreen.umChecked[modelData.id] === true
                  onToggled: basemapScreen.umSetChecked(modelData.id, checked)
                }
              }
            }
          }
        }
      }

      Button {
        Layout.fillWidth: true
        visible: basemapScreen.umState === "choose" && basemapScreen.umEarlierLayers > 0
        flat: true
        text: qsTr("Nadaj styl i uporządkuj warstwy pobrane wcześniej (%1)").arg(basemapScreen.umEarlierLayers)
        onClicked: basemapScreen.umRestyle()
      }

      // --- pobieranie
      ProgressBar {
        Layout.fillWidth: true
        visible: basemapScreen.umState === "run"
        from: 0
        to: Math.max(1, basemapScreen.umTotal)
        value: basemapScreen.umDone
      }

      Text {
        Layout.fillWidth: true
        visible: basemapScreen.umStatus !== "" && basemapScreen.umState !== "terms"
        text: basemapScreen.umState === "run" ? qsTr("%1 — zapytanie %2 z %3").arg(basemapScreen.umStatus).arg(basemapScreen.umDone).arg(basemapScreen.umTotal) : basemapScreen.umStatus
        font: t.tipFont
        color: basemapScreen.umState === "run" ? t.mainTextColor : t.warningColor
        wrapMode: Text.WordWrap
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Item {
          Layout.fillWidth: true
        }
        Button {
          visible: basemapScreen.umState !== "run"
          text: basemapScreen.umState === "terms" ? qsTr("Nie teraz") : qsTr("Anuluj")
          flat: true
          onClicked: umObjectsPopup.close()
        }
        Button {
          visible: basemapScreen.umState === "terms"
          text: qsTr("Przyjmuję")
          onClicked: {
            settings.setValue("WorkField/umTermsAccepted", UmMapObjects.termsVersion());
            basemapScreen.umState = "choose";
          }
        }
        Button {
          visible: basemapScreen.umState === "choose"
          enabled: basemapScreen.umArea.ok === true && basemapScreen.umSelectedKeys().length > 0
          text: qsTr("Pobierz")
          onClicked: basemapScreen.umStart()
        }
        Button {
          visible: basemapScreen.umState === "run"
          text: qsTr("Przerwij")
          flat: true
          onClicked: UmMapObjects.cancel()
        }
      }
    }
  }

  property string customKind: "xyz"
  property string customUrl: ""
  property string customName: ""
  property string customLayers: ""
  property string customCrs: "EPSG:2180"

  function addPreset(item) {
    // [WF-BASEMAP-ORDER] podkład wektorowy OSM — ten sam, który projekt ma domyślnie
    if (item.kind === "osmvector") {
      const wynik = mainWindow.ensureOsmBasemap("katalog", false);
      if (wynik.disabled === true)
        displayToast(qsTr("Podkład wektorowy OSM jest wyłączony w Ustawieniach, zakładka Teren"), "warning");
      else
        displayToast(wynik.opis !== undefined && wynik.opis !== "" ? wynik.opis : qsTr("Nie udało się dodać podkładu"), wynik.ok ? "info" : "warning");
      if (wynik.ok)
        basemapScreen.close();
      return;
    }
    // [WF-UM-OBJECTS] obiekty BDOT500 z mapy UM: wybór tematów i pobranie z widoku mapy
    if (item.kind === "umobjects") {
      basemapScreen.openUmObjects();
      return;
    }
    // [WF-BASEMAP-CATALOG] arkusze GUGiK: okno „Pobieranie do projektu” (pobierz, scal, przytnij)
    if (item.kind === "sheets") {
      basemapScreen.close();
      oknoDaneWysokosciowe.rodzaj = item.prod;
      oknoDaneWysokosciowe.open();
      return;
    }
    if (item.kind === "browse") {
      basemapScreen.browseItem = item;
      basemapScreen.runBusy(qsTr("Pobieram listę warstw usługi…"), function () {
        serviceLayersMenu.entries = LayerUtils.wmsLayerNames(item.url);
        if (serviceLayersMenu.entries.length === 0)
          displayToast(qsTr("Nie udało się pobrać listy warstw"));
        else
          serviceLayersMenu.popup();
      });
      return;
    }

    basemapScreen.runBusy(qsTr("Dodaję podkład „%1”…").arg(item.name), function () {
      basemapScreen.createAndAddLayer(item);
    });
  }

  // [WF-BASEMAP-BUSY] tworzenie warstwy pobiera opis usługi w głównym wątku — wołane przez runBusy
  function createAndAddLayer(item) {
    let layer = null;

    if (item.kind === "xyz")
      layer = LayerUtils.createXyzLayer(item.url, item.name, item.zmax !== undefined ? item.zmax : 19);
    else if (item.kind === "wms")
      layer = LayerUtils.createWmsLayer(item.url, item.name, item.layers, item.crs !== undefined ? item.crs : "EPSG:3857");
    else if (item.kind === "wmts")
      layer = LayerUtils.createWmtsLayer(item.url, item.name, item.layer, item.tileMatrixSet, item.crs !== undefined ? item.crs : "EPSG:3857");
    else if (item.kind === "wfs")
      layer = LayerUtils.createWfsLayer(item.url, item.name, item.typeName, item.crs !== undefined ? item.crs : "EPSG:2180", true);
    else if (item.kind === "gdalwms")
      layer = basemapScreen.createGdalWmsLayer(item);

    // [WF-BASEMAP-FREEZE] WorkFieldGIS 29.12.2026 — wywrotka SEGV w
    // QfFlatLayerTreeModelBase::data (QMetaObject::cast) na telefonie, DEV 0.17.21,
    // po dodaniu Google satelity (dwa logi Piotra). naDol usuwa węzeł warstwy
    // i wstawia klon, a płaska lista legendy trzyma zwykłe indeksy do starego
    // węzła — ta sama przyczyna co 19.09 (strzałki w legendzie) i 24.11
    // ([WF-OSM-MOVE]). Lekarstwo jak tam: lista zamrożona na czas dodania
    // i przenosin, potem budowana od nowa; most mapy przelicza kolejność
    // rysowania (słucha listy, która była zamrożona). Cudzego zamrożenia
    // (wczytywanie projektu) nie ruszamy.
    const tree = typeof flatLayerTree !== "undefined" ? flatLayerTree : null;
    const ownFreeze = tree !== null && !tree.isFrozen;
    if (ownFreeze)
      tree.freeze();
    let added = false;
    try {
      added = layer !== null && ProjectUtils.addMapLayer(qgisProject, layer);
      // Podkład POD dane: inaczej ortofoto zasłania to, co zebrano w terenie.
      if (added && typeof NarzedziaProjektu !== "undefined")
        NarzedziaProjektu.naDol(qgisProject, layer);
    } catch (e) {
      console.log("WorkField [WF-BASEMAP-FREEZE]: dodanie nie powiodło się: " + e);
    }
    if (ownFreeze)
      tree.unfreeze(true);
    // 30.12.2026: na telefonie layerTreeBridge istnieje, ale bywa pusty (log 23:42:57, TypeError)
    if (added && typeof layerTreeBridge !== "undefined" && layerTreeBridge)
      layerTreeBridge.setCanvasLayers();
    console.log("WorkField [WF-BASEMAP-FREEZE]: " + item.kind + " „" + item.name + "” dodano=" + added + (ownFreeze ? ", lista warstw zbudowana od nowa" : ", lista była już zamrożona"));

    if (added) {
      displayToast(qsTr("Dodano podkład %1").arg(item.name));
      basemapScreen.close();
    } else {
      displayToast(qsTr("Nie udało się dodać podkładu"));
    }
  }

  // WorkFieldGIS 30.12.2026 [WF-BASEMAP-GDALWMS] — warstwa WMS przez sterownik GDAL, bez opisu
  // usługi (GetCapabilities). Portal mapa.um.warszawa.pl/mapviewer ma opis 3,3 MB / 4606 warstw,
  // pobierany 16 s, a dostawca WMS QGIS i tak go nie przyjmuje („Provider is not valid” na pulpicie
  // i telefonie, 29.12). GetMap przez GDAL działa (test Piotra 30.12: 600×600 px w 3,7 s).
  // GDAL wkleja nazwę warstwy do adresu bez kodowania — spacja psuje adres, stąd %20.
  // Okno danych: Warszawa i okolice w EPSG:2180, 0,05 m/px (GDAL sam liczy 13 poziomów podglądu).
  function createGdalWmsLayer(item) {
    const esc = function (s) {
      return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    };
    const crs = item.crs !== undefined ? item.crs : "EPSG:2180";
    const xml = "<GDAL_WMS><Service name=\"WMS\"><Version>1.1.1</Version>"
      + "<ServerUrl>" + esc(item.url) + "</ServerUrl>"
      + "<SRS>" + esc(crs) + "</SRS><ImageFormat>image/png</ImageFormat>"
      + "<Layers>" + esc(String(item.layers).replace(/ /g, "%20")) + "</Layers>"
      + "<Transparent>TRUE</Transparent></Service>"
      + "<DataWindow><UpperLeftX>600000</UpperLeftX><UpperLeftY>530000</UpperLeftY>"
      + "<LowerRightX>680000</LowerRightX><LowerRightY>450000</LowerRightY>"
      + "<SizeX>1600000</SizeX><SizeY>1600000</SizeY></DataWindow>"
      + "<Projection>" + esc(crs) + "</Projection>"
      + "<BlockSizeX>256</BlockSizeX><BlockSizeY>256</BlockSizeY><BandsCount>4</BandsCount>"
      + "<ZeroBlockHttpCodes>204,404</ZeroBlockHttpCodes></GDAL_WMS>";
    const layer = LayerUtils.loadRasterLayer(xml, item.name, "gdal");
    if (!layer || !layer.isValid) {
      console.log("WorkField [WF-BASEMAP-GDALWMS]: warstwa „" + item.name + "” niepoprawna (GDAL, " + item.layers + ")");
      return null;
    }
    return layer;
  }

  // [WF-BASEMAP-CATALOG] pozycja katalogu → opis warstwy dla addPreset
  function addCatalogLayer(l) {
    basemapScreen.addPreset({
      "name": l.n,
      "kind": l.k,
      "url": l.url,
      "layers": l.ly,
      "typeName": l.tn,
      "crs": l.crs,
      "zmax": l.zmax,
      "prod": l.prod
    });
  }

  // [WF-WINDOW-FRAME] ✓ in the title bar (was the „Dodaj” button below)
  function confirm() {
    const name = basemapScreen.customName.trim() !== "" ? basemapScreen.customName.trim() : qsTr("Podkład");
    basemapScreen.addPreset({
      "name": name,
      "kind": basemapScreen.customKind,
      "url": basemapScreen.customUrl.trim(),
      "layers": basemapScreen.customLayers.trim(),
      "layer": basemapScreen.customLayers.trim(),
      "tileMatrixSet": basemapScreen.customCrs.replace(":", ""),
      "typeName": basemapScreen.customLayers.trim(),
      "crs": basemapScreen.customCrs.trim(),
      "zmax": 19
    });
  }

  // ---- wyszukiwarka ----
  TextField {
    Layout.fillWidth: true
    font: t.defaultFont
    placeholderText: qsTr("Szukaj: ortofoto, działki, 1945, hałas…")
    text: basemapScreen.searchText
    onTextChanged: basemapScreen.searchText = text
  }

  // ---- najczęściej używane ----
  Text {
    Layout.fillWidth: true
    visible: basemapScreen.searchText === "" && !basemapScreen.filtersActive
    text: qsTr("Najczęściej używane")
    font: t.tipFont
    color: t.secondaryTextColor
  }

  Flow {
    Layout.fillWidth: true
    spacing: 6
    visible: basemapScreen.searchText === "" && !basemapScreen.filtersActive

    Repeater {
      model: basemapScreen.popularLayers

      delegate: Button {
        required property var modelData

        text: modelData.pop
        font.pointSize: t.tinyFont.pointSize
        topInset: 0
        bottomInset: 0
        implicitHeight: 32
        onClicked: basemapScreen.addCatalogLayer(modelData)
      }
    }
  }

  // ---- filtry: jeden rząd rozwijanych list ----
  RowLayout {
    Layout.fillWidth: true
    spacing: 4

    Repeater {
      model: [
        { "g": "z", "n": qsTr("Zasięg") },
        { "g": "t", "n": qsTr("Temat") },
        { "g": "o", "n": qsTr("Format, zapis") }
      ]

      delegate: Button {
        id: filterButton

        required property var modelData
        readonly property int selected: basemapScreen.selectedCount(modelData.g)

        Layout.fillWidth: true
        text: modelData.n + (selected > 0 ? " (" + selected + ")" : "")
        font.pointSize: t.tinyFont.pointSize
        topInset: 0
        bottomInset: 0
        implicitHeight: 36
        highlighted: selected > 0
        onClicked: filterPopup.open()

        Popup {
          id: filterPopup

          y: filterButton.height
          margins: 8
          width: Math.max(filterButton.width, 300)
          height: Math.min(filterColumn.implicitHeight + topPadding + bottomPadding, 380)
          padding: 6

          Flickable {
            anchors.fill: parent
            contentWidth: width
            contentHeight: filterColumn.implicitHeight
            clip: true

            Column {
              id: filterColumn

              width: filterPopup.availableWidth

              Repeater {
                model: basemapScreen.filterSections(filterButton.modelData.g)

                delegate: Column {
                  id: filterSection

                  required property var modelData

                  width: filterColumn.width

                  Text {
                    visible: filterSection.modelData.title !== ""
                    width: parent.width
                    topPadding: 6
                    text: filterSection.modelData.title
                    font: t.strongTipFont
                    color: t.mainTextColor
                  }

                  Repeater {
                    model: filterSection.modelData.values

                    delegate: CheckDelegate {
                      required property var modelData
                      readonly property int count: basemapScreen.counts[filterSection.modelData.g + ":" + modelData.id] || 0

                      width: filterSection.width
                      height: 40
                      checkable: false
                      checked: basemapScreen.filterList(filterSection.modelData.g).indexOf(modelData.id) >= 0
                      text: modelData.n + "  (" + count + ")"
                      font: t.defaultFont
                      opacity: count > 0 || checked ? 1 : 0.5
                      onClicked: basemapScreen.toggleFilter(filterSection.modelData.g, modelData.id)
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  Button {
    visible: basemapScreen.filtersActive
    text: qsTr("Wyczyść filtry")
    font.pointSize: t.tinyFont.pointSize
    flat: true
    onClicked: basemapScreen.clearFilters()
  }

  // ---- drzewo: zasięg → serwer → warstwy ----
  ListView {
    id: catalogView

    Layout.fillWidth: true
    Layout.preferredHeight: Math.min(contentHeight, 400)
    clip: true
    model: basemapScreen.rows

    delegate: Item {
      id: row

      required property var modelData
      required property int index
      readonly property var entry: modelData.type === "layer" ? basemapScreen.catalogLayers[modelData.idx] : null

      width: ListView.view.width
      height: modelData.type === "layer" ? Math.max(48, layerColumn.implicitHeight + 10) : modelData.type === "server" ? Math.max(40, serverColumn.implicitHeight + 8) : 38

      // zasięg i serwer: kwadrat z plusem albo minusem (bez znaków, których telefon nie rysuje)
      Item {
        id: toggleBox

        visible: row.modelData.type !== "layer"
        x: row.modelData.type === "scope" ? 2 : 14
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          border.width: 1
          border.color: t.secondaryTextColor
          radius: 2
        }
        Rectangle {
          anchors.centerIn: parent
          width: 8
          height: 2
          color: t.mainTextColor
        }
        Rectangle {
          anchors.centerIn: parent
          width: 2
          height: 8
          color: t.mainTextColor
          visible: row.modelData.type !== "layer" && !row.modelData.open
        }
      }

      Text {
        visible: row.modelData.type === "scope"
        anchors.left: toggleBox.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: row.modelData.type === "scope" ? row.modelData.name + "  (" + row.modelData.count + ")" : ""
        font: t.strongFont
        color: t.mainTextColor
        elide: Text.ElideRight
      }

      Column {
        id: serverColumn

        visible: row.modelData.type === "server"
        anchors.left: toggleBox.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter

        Text {
          width: parent.width
          text: row.modelData.type === "server" ? row.modelData.name + "  (" + row.modelData.count + ")" : ""
          font: t.strongTipFont
          color: t.mainTextColor
          wrapMode: Text.WordWrap
        }
        Text {
          width: parent.width
          visible: row.modelData.type === "server" && row.modelData.open && row.modelData.note !== ""
          text: row.modelData.type === "server" ? row.modelData.note : ""
          font: t.tinyFont
          color: t.secondaryTextColor
          wrapMode: Text.WordWrap
        }
      }

      Column {
        id: layerColumn

        visible: row.entry !== null
        x: 38
        width: parent.width - x - 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
          width: parent.width
          text: row.entry ? row.entry.n : ""
          font: t.defaultFont
          color: t.mainTextColor
          wrapMode: Text.WordWrap
          maximumLineCount: 2
          elide: Text.ElideRight
        }

        Row {
          spacing: 10

          Text {
            text: row.entry ? basemapScreen.nameOf(basemapScreen.catalogFormats, row.entry.f).b : ""
            font: t.tinyFont
            color: t.secondaryTextColor
          }
          // [WF-BASEMAP-READ] plakietka zapisu: napis w kolorze tekstu (czytelny w obu motywach),
          // kolor zapisu jako delikatne tło i ramka; podgląd bez tła.
          Rectangle {
            readonly property color tone: row.entry ? basemapScreen.offlineColor(row.entry.off) : t.secondaryTextColor
            readonly property bool plain: row.entry !== null && row.entry.off === "podglad"

            width: offlineText.implicitWidth + 10
            height: offlineText.implicitHeight + 2
            radius: 3
            color: plain ? "transparent" : Qt.rgba(tone.r, tone.g, tone.b, 0.3)
            border.width: 1
            border.color: tone

            Text {
              id: offlineText

              anchors.centerIn: parent
              text: row.entry ? basemapScreen.nameOf(basemapScreen.catalogOffline, row.entry.off).b : ""
              font: t.tinyFont
              color: parent.plain ? t.secondaryTextColor : t.mainTextColor
            }
          }
          Text {
            visible: row.entry !== null && row.entry.a !== undefined
            text: row.entry && row.entry.a !== undefined ? row.entry.a : ""
            font: t.tinyFont
            color: t.secondaryTextColor
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: {
          if (row.modelData.type === "layer")
            basemapScreen.addCatalogLayer(row.entry);
          else
            basemapScreen.toggleNode(row.modelData.key, row.modelData.open, row.index);
        }
      }
    }
  }

  Text {
    Layout.fillWidth: true
    visible: basemapScreen.rows.length === 0
    text: qsTr("Nic nie pasuje do wyszukiwania i filtrów.")
    font: t.tipFont
    color: t.secondaryTextColor
    wrapMode: Text.WordWrap
  }

  Text {
    Layout.fillWidth: true
    text: qsTr("Zapis do pracy bez sieci: kafle, arkusze, obiekty — wolno zapisać; wycinek — tylko mały obszar; podgląd — tylko z sieci.")
    font: t.tinyFont
    color: t.secondaryTextColor
    wrapMode: Text.WordWrap
  }

  Rectangle {
    Layout.fillWidth: true
    Layout.topMargin: 6
    Layout.preferredHeight: 1
    color: t.controlBorderColor
  }

  // ---- [WF-BASEMAP-ENTRY] zdjęcie mapy bez georeferencji (było w oknie pośrednim) ----
  Item {
    Layout.fillWidth: true
    Layout.preferredHeight: georefColumn.implicitHeight + 12

    Column {
      id: georefColumn

      anchors.left: parent.left
      anchors.leftMargin: 26
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      Text {
        width: parent.width
        text: qsTr("Zdjęcie mapy lub plan bez georeferencji…")
        font: t.strongTipFont
        color: t.mainTextColor
        wrapMode: Text.WordWrap
      }
      Text {
        width: parent.width
        text: qsTr("Dopasowanie po punktach. Podkład do orientacji w terenie, nie materiał pomiarowy.")
        font: t.tinyFont
        color: t.secondaryTextColor
        wrapMode: Text.WordWrap
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        basemapScreen.close();
        oknoGeoreferencji.otworz(null);
      }
    }
  }

  // ---- [WF-BASEMAP-EZIUDP] 29.12.2026 wyszukiwarka usług danych przestrzennych GUGiK (przeglądarka) ----
  Item {
    Layout.fillWidth: true
    Layout.preferredHeight: serviceSearchColumn.implicitHeight + 12

    Column {
      id: serviceSearchColumn

      anchors.left: parent.left
      anchors.leftMargin: 26
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      Text {
        width: parent.width
        text: qsTr("Wyszukaj inne usługi (EZiUDP, GUGiK)…")
        font: t.strongTipFont
        color: t.mainTextColor
        wrapMode: Text.WordWrap
      }
      Text {
        width: parent.width
        text: qsTr("Ewidencja zbiorów i usług danych przestrzennych: usługi urzędów z całej Polski. Otwiera przeglądarkę; adres usługi wklej niżej, we własnym adresie.")
        font: t.tinyFont
        color: t.secondaryTextColor
        wrapMode: Text.WordWrap
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        basemapScreen.customOpen = true;
        Qt.openUrlExternally("https://integracja.gugik.gov.pl/eziudp/");
      }
    }
  }

  // ---- własny adres: zwinięty, rozwija się kwadratem ----
  Item {
    Layout.fillWidth: true
    Layout.preferredHeight: 32

    Item {
      id: customToggle

      anchors.verticalCenter: parent.verticalCenter
      x: 2
      width: 16
      height: 16

      Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: t.secondaryTextColor
        radius: 2
      }
      Rectangle {
        anchors.centerIn: parent
        width: 8
        height: 2
        color: t.mainTextColor
      }
      Rectangle {
        anchors.centerIn: parent
        width: 2
        height: 8
        color: t.mainTextColor
        visible: !basemapScreen.customOpen
      }
    }

    Text {
      anchors.left: customToggle.right
      anchors.leftMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      text: qsTr("Własny adres (XYZ, WMS, WMTS, WFS)")
      font: t.strongTipFont
      color: t.mainTextColor
    }

    MouseArea {
      anchors.fill: parent
      onClicked: basemapScreen.customOpen = !basemapScreen.customOpen
    }
  }

  Flow {
    Layout.fillWidth: true
    spacing: 6
    visible: basemapScreen.customOpen

    Repeater {
      model: [
        { k: "xyz", n: "XYZ" },
        { k: "wms", n: "WMS" },
        { k: "wmts", n: "WMTS" },
        { k: "wfs", n: "WFS" }
      ]

      delegate: Button {
        required property var modelData

        text: modelData.n
        font.pointSize: t.tinyFont.pointSize
        // WorkFieldGIS 29.12.2026 [WF-BASEMAP-READ] — zaznaczenie wynika z customKind (ponowne
        // kliknięcie nie gasi go), aktywny na jasnej plakietce z ciemnym napisem: morski napis
        // stylu na ciemnym przycisku był nieczytelny.
        checkable: false
        checked: basemapScreen.customKind === modelData.k
        onClicked: basemapScreen.customKind = modelData.k

        background: Rectangle {
          implicitHeight: 36
          radius: 4
          color: parent.checked ? Qt.rgba(1, 1, 1, 0.9) : Qt.rgba(0.5, 0.5, 0.5, 0.2)
          border.width: 1
          border.color: t.controlBorderColor
        }
        contentItem: Text {
          text: parent.text
          font: parent.font
          color: parent.checked ? "#1b1b1b" : t.mainTextColor
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
      }
    }
  }

  TextField {
    Layout.fillWidth: true
    visible: basemapScreen.customOpen
    font: t.defaultFont
    placeholderText: basemapScreen.customKind === "xyz" ? "https://…/{z}/{x}/{y}.png" : "https://…/wms"
    text: basemapScreen.customUrl
    onTextChanged: basemapScreen.customUrl = text
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: 6
    visible: basemapScreen.customOpen && basemapScreen.customKind !== "xyz"

    TextField {
      Layout.fillWidth: true
      font: t.defaultFont
      placeholderText: basemapScreen.customKind === "wfs" ? qsTr("nazwa typu, np. wfs:dzialki") : qsTr("nazwa warstwy w usłudze")
      text: basemapScreen.customLayers
      onTextChanged: basemapScreen.customLayers = text
    }

    Button {
      text: qsTr("Wykaz")
      font.pointSize: t.tinyFont.pointSize
      enabled: basemapScreen.customUrl.trim() !== ""

      onClicked: {
        basemapScreen.browseItem = null;
        const url = basemapScreen.customUrl.trim();
        basemapScreen.runBusy(qsTr("Pobieram listę warstw usługi…"), function () {
          serviceLayersMenu.entries = LayerUtils.wmsLayerNames(url);
          if (serviceLayersMenu.entries.length === 0) {
            displayToast(qsTr("Nie udało się pobrać listy warstw"));
            return;
          }
          serviceLayersMenu.popup();
        });
      }
    }
  }

  Menu {
    id: serviceLayersMenu

    property var entries: []

    width: 320
    font: t.defaultFont

    Repeater {
      model: serviceLayersMenu.entries

      delegate: MenuItem {
        required property var modelData

        text: modelData.title
        font: t.defaultFont
        onTriggered: {
          // [WF-BASEMAP-CATALOG] z katalogu: warstwa od razu; z własnego adresu: do pola
          const b = basemapScreen.browseItem;
          if (b !== null) {
            basemapScreen.browseItem = null;
            basemapScreen.addPreset({
              "name": modelData.title,
              "kind": "wms",
              "url": b.url,
              "layers": modelData.name,
              "crs": b.crs !== undefined ? b.crs : "EPSG:2180"
            });
          } else {
            basemapScreen.customLayers = modelData.name;
          }
        }
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: 6
    visible: basemapScreen.customOpen

    TextField {
      Layout.fillWidth: true
      font: t.defaultFont
      placeholderText: qsTr("nazwa podkładu")
      text: basemapScreen.customName
      onTextChanged: basemapScreen.customName = text
    }

    TextField {
      Layout.preferredWidth: 120
      font: t.defaultFont
      placeholderText: "EPSG:2180"
      visible: basemapScreen.customKind !== "xyz"
      text: basemapScreen.customCrs
      onTextChanged: basemapScreen.customCrs = text
    }
  }
}
