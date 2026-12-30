#!/usr/bin/env python3
"""
WorkFieldGIS 29.12.2026 [WF-BASEMAP-CATALOG] — dane katalogu podkładów aplikacji.

Jedno źródło adresów i praw: usługi UM Warszawa bierze z catalog.py wtyczki
WFG Urban (WMS_SERVICES, prawa z um_rights), resztę (świat, GUGiK) z listy
poniżej. Wynik to blok danych QML między znacznikami w QfBasemapScreen.qml:

  // [WF-BASEMAP-CATALOG-DATA] begin
  …
  // [WF-BASEMAP-CATALOG-DATA] end

Użycie:
  python3 skrypty/katalog_podkladow.py --urban <katalog z catalog.py> --qml src/app/qml/QfBasemapScreen.qml
      próba: wypisuje liczby, niczego nie zapisuje
  … --zapisz
      zapis z kopią <plik>.przed_<data>

Prawa (terms.py, any_service.py wtyczki Urban):
  free -> "kafle" (wolno zapisać), third_party -> "wycinek" (mały obszar),
  pzgik_paid, unclear, ask_owner, kafle fundacji OSM, Google, Esri, Bing -> "podglad".
"""
import argparse
import datetime
import hashlib
import json
import os
import shutil
import sys
import types

BEGIN = "  // [WF-BASEMAP-CATALOG-DATA] begin\n"
END = "  // [WF-BASEMAP-CATALOG-DATA] end\n"

# Znaki spoza ASCII, które telefon rysuje (sprawdzone): polskie litery i —„”×°²…─
ALLOWED = set("ąćęłńóśźżĄĆĘŁŃÓŚŹŻ—„”×°²…─")
REPLACE = {"–": "-", "≥": ">="}

SCOPES = [
    {"id": "global", "n": "Globalne"},
    {"id": "kraj", "n": "Krajowe"},
    {"id": "region", "n": "Regionalne i powiatowe"},
]
THEMES = [
    {"id": "topo", "n": "Topografia"},
    {"id": "orto", "n": "Ortofotomapy i zdjęcia"},
    {"id": "nmt", "n": "Model terenu"},
    {"id": "nmpt", "n": "Model pokrycia"},
    {"id": "bdot", "n": "Zagospodarowanie (BDOT)"},
    {"id": "egib", "n": "Ewidencja (EGiB)"},
    {"id": "gesut", "n": "Uzbrojenie (GESUT)"},
    {"id": "gran", "n": "Granice i adresy"},
    {"id": "plan", "n": "Planowanie"},
    {"id": "ziel", "n": "Zieleń"},
    {"id": "klim", "n": "Klimat"},
    {"id": "halas", "n": "Hałas"},
    {"id": "hist", "n": "Historia"},
    {"id": "gleby", "n": "Gleby"},
    {"id": "osnowa", "n": "Osnowa i skorowidze"},
]
FORMATS = [
    {"id": "wektor", "n": "Kafle wektorowe", "b": "WEKTOR"},
    {"id": "xyz", "n": "Kafle XYZ", "b": "XYZ"},
    {"id": "wms", "n": "WMS", "b": "WMS"},
    {"id": "wfs", "n": "WFS (obiekty)", "b": "WFS"},
    {"id": "arkusze", "n": "Arkusze GUGiK", "b": "ARKUSZE"},
    {"id": "portal", "n": "Obiekty z portalu UM", "b": "PORTAL"},
]
OFFLINE = [
    {"id": "kafle", "n": "kafle", "b": "kafle"},
    {"id": "arkusze", "n": "arkusze (scal, przytnij)", "b": "arkusze"},
    {"id": "obiekty", "n": "obiekty", "b": "obiekty"},
    {"id": "wycinek", "n": "wycinek (mały obszar)", "b": "wycinek"},
    {"id": "podglad", "n": "podgląd (tylko z sieci)", "b": "podgląd"},
]
RIGHTS_OFFLINE = {"free": "kafle", "third_party": "wycinek", "pzgik_paid": "podglad",
                  "unclear": "podglad", "ask_owner": "podglad", "noncommercial": "podglad"}

# --- serwery: (id, zasięg, nazwa, opis) w kolejności wyświetlania ------------------
SERVERS = [
    ("osmvec", "global", "OpenStreetMap — wektorowa (OpenFreeMap)", "Podkład wektorowy, który projekt ma domyślnie."),
    ("google", "global", "Google", "Tylko podgląd: warunki Google nie pozwalają zapisywać kafli."),
    ("esri", "global", "Esri", "Tylko podgląd: warunki Esri nie pozwalają zapisywać kafli."),
    ("osmras", "global", "OpenStreetMap i OpenTopoMap — kafle rastrowe", "Tylko podgląd: serwery fundacji OSM zabraniają pobierania hurtowego."),
    ("g_orto", "kraj", "GUGiK — ortofotomapa", ""),
    ("g_nmt", "kraj", "GUGiK — model terenu i pokrycia", ""),
    ("g_egib", "kraj", "GUGiK — ewidencja (KIEG, EGiB)", "Geometria działek i budynków jest bezpłatna (Prawo geodezyjne, art. 40a ust. 2)."),
    ("g_bdot", "kraj", "GUGiK — BDOT500, BDOT10k i mapy topograficzne", "BDOT500 to płatny zasób powiatowy: tylko podgląd."),
    ("g_inne", "kraj", "GUGiK — uzbrojenie, plany, gleby", "GESUT to płatny zasób powiatowy: tylko podgląd."),
    ("g_prg", "kraj", "GUGiK — granice, adresy, budynki (WFS)", ""),
    ("g_osn", "kraj", "GUGiK — osnowa i skorowidze arkuszy (WFS)", ""),
    ("um_zdj", "region", "UM Warszawa — zdjęcia lotnicze 1935-2025", "Fotoszkice to płatny zasób: tylko podgląd."),
    ("um_ewid", "region", "UM Warszawa — ewidencja, adresy, decyzje", ""),
    # 30.12.2026 [WF-UM-OBJECTS]: obiekty mapy zasadniczej portalu (Urban zasadnicza_um): BDOT500, GESUT,
    # gestorzy sieci; reguła wydania publicznego wtyczki: najwyżej 1 km² na raz, metryczka
    ("um_bdot", "region", "UM Warszawa — mapa zasadnicza: BDOT500, GESUT, gestorzy (obiekty)",
     "Publiczny podgląd z portalu, nie pełne bazy BDOT500 i GESUT: najwyżej 1 km² na jedno pobranie, z metryczką."),
    ("um_ziel", "region", "UM Warszawa — Mapa Koron Drzew i NDVI", ""),
    ("um_klim", "region", "UM Warszawa — klimat (ADAPTCITY)", ""),
    ("um_halas", "region", "UM Warszawa — hałas", ""),
    ("um_plan", "region", "UM Warszawa — planowanie (MPZP, studium)", ""),
    ("um_hist", "region", "UM Warszawa — plany i mapy historyczne", "Zbiory innych właścicieli: tylko mały wycinek."),
    ("um_rzezba", "region", "UM Warszawa — rzeźba terenu i koryto Wisły", ""),
    ("um_wfs", "region", "UM Warszawa — dane wektorowe (WFS)", ""),
]

G = "https://mapy.geoportal.gov.pl/wss/service/"
KIEG = "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaEwidencjiGruntow"
KIBDOT = "https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaBazDanychObiektowTopograficznych"
UMW = "https://wms.um.warszawa.pl/serwis"
UMWFS = "https://wms2.um.warszawa.pl/geoserver/wfs/wfs"


def L(s, n, t, k, off, **kw):
    d = {"s": s, "n": n, "t": t, "k": k, "off": off}
    d.update(kw)
    return d


# --- warstwy spoza Urbana (świat, GUGiK, serwis WMS i WFS UM) ----------------------
FIXED = [
    L("osmvec", "OpenStreetMap — wektorowa", ["topo"], "osmvector", "kafle", f="wektor", pop="OSM wektorowa"),
    L("google", "Google — zdjęcia satelitarne", ["orto"], "xyz", "podglad", url="https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}", zmax=20, pop="Google satelita"),
    L("google", "Google — zdjęcia z opisami", ["orto", "topo"], "xyz", "podglad", url="https://mt1.google.com/vt/lyrs=y&x={x}&y={y}&z={z}", zmax=20),
    L("google", "Google — mapa drogowa", ["topo"], "xyz", "podglad", url="https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}", zmax=20),
    L("esri", "Esri — World Imagery", ["orto"], "xyz", "podglad", url="https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", zmax=19, pop="Esri zdjęcia"),
    L("osmras", "OpenStreetMap — rastrowa", ["topo"], "xyz", "podglad", url="https://tile.openstreetmap.org/{z}/{x}/{y}.png", zmax=19),
    L("osmras", "OpenTopoMap", ["topo", "nmt"], "xyz", "podglad", url="https://a.tile.opentopomap.org/{z}/{x}/{y}.png", zmax=17),

    L("g_orto", "Ortofotomapa standardowa", ["orto"], "wms", "kafle", url=G + "PZGIK/ORTO/WMS/StandardResolution", ly="Raster", crs="EPSG:2180", a="bieżąca", pop="Ortofoto GUGiK"),
    L("g_orto", "Ortofotomapa — arkusze do pracy bez sieci…", ["orto"], "sheets", "arkusze", prod="ORTO", f="arkusze"),
    L("g_orto", "Ortofotomapa wysokorozdzielcza", ["orto"], "wms", "kafle", url=G + "PZGIK/ORTO/WMS/HighResolution", ly="Raster", crs="EPSG:2180", a="bieżąca"),
    L("g_orto", "Prawdziwa ortofotomapa", ["orto"], "wms", "kafle", url=G + "PZGIK/ORTO/WMS/TrueOrtho", ly="PrawdziwaOrtofotomapa", crs="EPSG:2180"),
    L("g_orto", "Wskaźnik wegetacji NDVI", ["orto", "ziel"], "wms", "kafle", url=G + "PZGIK/ORTO/WMS/NDVI", ly="0", crs="EPSG:2180"),

    L("g_nmt", "Cieniowanie NMT", ["nmt"], "wms", "kafle", url=G + "PZGIK/NMT/GRID1/WMS/ShadedRelief", ly="Raster", crs="EPSG:2180", pop="Cieniowanie NMT"),
    L("g_nmt", "Hipsometria", ["nmt"], "wms", "kafle", url=G + "PZGIK/NMT/GRID1/WMS/Hypsometry", ly="Raster", crs="EPSG:2180"),
    L("g_nmt", "NMT — arkusze do pracy bez sieci…", ["nmt"], "sheets", "arkusze", prod="NMT", f="arkusze"),
    L("g_nmt", "NMPT — arkusze do pracy bez sieci…", ["nmpt"], "sheets", "arkusze", prod="NMPT", f="arkusze"),
    L("g_nmt", "CHM — wysokość pokrycia (NMPT minus NMT)…", ["nmpt", "ziel"], "sheets", "arkusze", prod="CHM", f="arkusze"),
    L("g_nmt", "Warstwice z NMT…", ["nmt", "topo"], "sheets", "arkusze", prod="WARSTWICE", f="arkusze"),

    L("g_egib", "EGiB — działki i budynki", ["egib"], "wms", "kafle", url=KIEG, ly="dzialki,budynki", crs="EPSG:2180", pop="EGiB działki i budynki"),
    L("g_egib", "EGiB — działki", ["egib"], "wms", "kafle", url=KIEG, ly="dzialki", crs="EPSG:2180"),
    L("g_egib", "EGiB — budynki", ["egib"], "wms", "kafle", url=KIEG, ly="budynki", crs="EPSG:2180"),
    L("g_egib", "EGiB — obręby ewidencyjne", ["egib", "gran"], "wms", "kafle", url=KIEG, ly="obreby", crs="EPSG:2180"),
    L("g_egib", "EGiB — działki jako obiekty (WFS)", ["egib"], "wfs", "obiekty", url=G + "PZGIK/EGIB/WFS/UslugaZbiorcza", tn="ms:dzialki", crs="EPSG:2180"),
    L("g_egib", "EGiB — budynki jako obiekty (WFS)", ["egib"], "wfs", "obiekty", url=G + "PZGIK/EGIB/WFS/UslugaZbiorcza", tn="ms:budynki", crs="EPSG:2180"),

    L("g_bdot", "BDOT500 — wybierz warstwę…", ["bdot", "topo"], "browse", "podglad", url=KIBDOT, crs="EPSG:2180"),
    L("g_bdot", "BDOT10k — wybierz warstwę…", ["bdot", "topo"], "browse", "kafle", url=G + "pub/guest/kompozycja_BDOT10k_WMS/MapServer/WMSServer", crs="EPSG:2180"),
    L("g_bdot", "Mapa topograficzna rastrowa", ["topo"], "wms", "kafle", url=G + "img/guest/TOPO/MapServer/WMSServer", ly="Raster", crs="EPSG:2180"),

    L("g_inne", "Uzbrojenie terenu (KIUT)", ["gesut"], "wms", "podglad", url="https://integracja.gugik.gov.pl/cgi-bin/KrajowaIntegracjaUzbrojeniaTerenu", ly="gesut", crs="EPSG:2180"),
    L("g_inne", "Plany miejscowe (KIMP)", ["plan"], "wms", "podglad", url="https://mapy.geoportal.gov.pl/wss/ext/KrajowaIntegracjaMiejscowychPlanowZagospodarowaniaPrzestrzennego", ly="plany", crs="EPSG:2180"),
    L("g_inne", "Mapa glebowo-rolnicza", ["gleby"], "wms", "kafle", url=G + "pub/guest/MapaGlebowoRolnicza/MapServer/WMSServer", ly="0", crs="EPSG:2180"),
    L("g_inne", "Granice administracyjne — wybierz…", ["gran"], "browse", "kafle", url=G + "PZGIK/PRG/WMS/AdministrativeBoundaries", crs="EPSG:2180"),

    L("g_prg", "Granice gmin", ["gran"], "wfs", "obiekty", url=G + "PZGIK/PRG/WFS/AdministrativeBoundaries", tn="A03_Granice_gmin", crs="EPSG:2180"),
    L("g_prg", "Granice powiatów", ["gran"], "wfs", "obiekty", url=G + "PZGIK/PRG/WFS/AdministrativeBoundaries", tn="A02_Granice_powiatow", crs="EPSG:2180"),
    L("g_prg", "Granice województw", ["gran"], "wfs", "obiekty", url=G + "PZGIK/PRG/WFS/AdministrativeBoundaries", tn="A01_Granice_wojewodztw", crs="EPSG:2180"),
    L("g_prg", "Punkty adresowe (PRG)", ["gran"], "wfs", "obiekty", url="https://mapy.geoportal.gov.pl/wss/ext/KrajowaIntegracjaNumeracjiAdresowej", tn="ms:prg-adresy", crs="EPSG:2180"),
    L("g_prg", "Budynki (INSPIRE)", ["egib"], "wfs", "obiekty", url=G + "wfsBU/guest", tn="bu-core2d:Building", crs="EPSG:2180"),
    L("g_prg", "Nazwy geograficzne", ["topo"], "wfs", "obiekty", url=G + "wfsGN/guest", tn="gn:NamedPlace", crs="EPSG:2180"),

    L("g_osn", "Osnowa pozioma", ["osnowa"], "wfs", "obiekty", url=G + "PZGIK/PodstawowaOsnowaGeodezyjnaPozioma", tn="ms:Bazowa_pozioma", crs="EPSG:2180"),
    L("g_osn", "Osnowa wysokościowa", ["osnowa"], "wfs", "obiekty", url=G + "PZGIK/PodstawowaOsnowaGeodezyjnaWysokosciowa", tn="ms:Bazowa_wysokosciowa", crs="EPSG:2180"),
    L("g_osn", "Fotopunkty", ["osnowa"], "wfs", "obiekty", url=G + "PZGIK/ZDJ/WFS/Fotopunkty", tn="ms:Fotopunkty", crs="EPSG:2180"),
    L("g_osn", "Skorowidz ortofotomapy", ["osnowa", "orto"], "wfs", "obiekty", url=G + "PZGIK/ORTO/WFS/Skorowidze", tn="gugik:SkorowidzOrtofomapy2020", crs="EPSG:2180"),
    L("g_osn", "Skorowidz NMT", ["osnowa", "nmt"], "wfs", "obiekty", url=G + "PZGIK/NumerycznyModelTerenuEVRF2007/WFS/Skorowidze", tn="gugik:SkorowidzNMT2020", crs="EPSG:2180"),
    L("g_osn", "Skorowidz NMPT", ["osnowa", "nmpt"], "wfs", "obiekty", url=G + "PZGIK/NumerycznyModelPokryciaTerenuEVRF2007/WFS/Skorowidze", tn="gugik:SkorowidzNMPT2020", crs="EPSG:2180"),
    L("g_osn", "Skorowidz BDOT10k", ["osnowa", "bdot"], "wfs", "obiekty", url=G + "PZGIK/BDOT/WFS/PobieranieBDOT10k", tn="ms:BDOT10k_powiaty", crs="EPSG:2180"),

    L("um_zdj", "Ortofotomapa Warszawy (bieżąca)", ["orto"], "wms", "kafle", url=UMW, ly="ORTO", crs="EPSG:2178", a="bieżąca"),
    L("um_ewid", "Działki ewidencyjne", ["egib"], "wms", "kafle", url=UMW, ly="GEODEZJA_DZIALKI", crs="EPSG:2178"),
    L("um_ewid", "Budynki", ["egib"], "wms", "kafle", url=UMW, ly="GEODEZJA_BUDYNKI", crs="EPSG:2178"),
    L("um_ewid", "Obręby ewidencyjne", ["egib", "gran"], "wms", "kafle", url=UMW, ly="GEODEZJA_OBREBY", crs="EPSG:2178"),
    L("um_ewid", "Punkty adresowe", ["gran"], "wms", "kafle", url=UMW, ly="ENOM_PUNKTY_ADRESOWE", crs="EPSG:2178"),
    L("um_ewid", "Decyzje o warunkach zabudowy", ["plan"], "wms", "kafle", url=UMW, ly="DECYZJE_O_WARUNKACH_ZABUDOWY", crs="EPSG:2178"),
    L("um_ewid", "Pozwolenia na budowę", ["plan"], "wms", "kafle", url=UMW, ly="DECYZJE_O_POZWOLENIU_NA_BUDOWE", crs="EPSG:2178"),
    L("um_ewid", "Więcej warstw serwisu WMS Warszawy…", ["plan", "egib"], "browse", "kafle", url=UMW, crs="EPSG:2178"),
    L("um_bdot", "BDOT500, GESUT, gestorzy sieci — obiekty z widoku mapy (wybierz…)", ["bdot", "gesut", "topo"], "umobjects", "wycinek",
      f="portal", crs="EPSG:2178"),
    L("um_wfs", "Działki ewidencyjne", ["egib"], "wfs", "obiekty", url=UMWFS, tn="wfs:dzialki", crs="EPSG:2178"),
    L("um_wfs", "Budynki", ["egib"], "wfs", "obiekty", url=UMWFS, tn="wfs:budynki", crs="EPSG:2178"),
    L("um_wfs", "Punkty adresowe", ["gran"], "wfs", "obiekty", url=UMWFS, tn="wfs:punkty_adresowe", crs="EPSG:2178"),
    L("um_wfs", "Ulice", ["gran"], "wfs", "obiekty", url=UMWFS, tn="wfs:ulice", crs="EPSG:2178"),
    L("um_wfs", "Osnowa pozioma", ["osnowa"], "wfs", "obiekty", url=UMWFS, tn="wfs:Osnowa_pozioma", crs="EPSG:2178"),
    L("um_wfs", "Osnowa wysokościowa", ["osnowa"], "wfs", "obiekty", url=UMWFS, tn="wfs:Osnowa_wysokosciowa", crs="EPSG:2178"),
]


def load_urban_catalog(urban_dir):
    """catalog.py bez reszty wtyczki: atrapa pakietu z i18n._N, bez importu QGIS."""
    path = os.path.join(urban_dir, "catalog.py")
    pkg = types.ModuleType("wfgcat")
    pkg.__path__ = []
    i18n = types.ModuleType("wfgcat.i18n")
    i18n._N = lambda s: s
    sys.modules["wfgcat"] = pkg
    sys.modules["wfgcat.i18n"] = i18n
    mod = types.ModuleType("wfgcat.catalog")
    mod.__package__ = "wfgcat"
    with open(path, encoding="utf-8") as f:
        src = f.read()
    exec(compile(src, path, "exec"), mod.__dict__)
    return mod, hashlib.md5(src.encode("utf-8")).hexdigest()


def urban_layers(c):
    theme = {c.T_PHOTO: ["orto"], c.T_RELIEF: ["nmt"], c.T_GREEN: ["ziel"], c.T_HISTORY: ["hist"],
             c.T_CLIMATE: ["klim"], c.T_NOISE: ["halas"], c.T_PLANNING: ["plan"]}
    out = []
    for key, v in c.WMS_SERVICES.items():
        if v.get("provider") != "UM":
            continue                      # GUGiK ORTO_WMS jest już na liście stałej
        layer = v["layers"][0]
        label = v["label"].replace("UM Warszawa: ", "", 1)
        th = list(theme[v["theme"]])
        a = ""
        if v["theme"] == c.T_PHOTO:
            server = "um_zdj"
            a = label.split(" ")[0]
            if a[:4].isdigit() and int(a[:4]) < 2000:
                th.append("hist")
        elif layer.startswith("BOS_ZIELEN") or layer.startswith("ADAPTCITY_NDVI"):
            server = "um_ziel"
        elif v["theme"] == c.T_CLIMATE:
            server = "um_klim"
            label = label.replace("ADAPTCITY: ", "", 1)
        elif v["theme"] == c.T_NOISE:
            server = "um_halas"
        elif v["theme"] == c.T_HISTORY:
            server = "um_hist"
        elif layer in ("HILLSHADE NMT 2022", "KORYTO_WISLY_2015"):
            server = "um_rzezba"
            if layer == "KORYTO_WISLY_2015":
                th = ["orto", "nmt"]
                a = "2015"
            else:
                a = "2022"
        else:
            server = "um_plan"
        url = v["url"]
        if v.get("params"):
            url += "?" + "&".join("%s=%s" % kv for kv in v["params"].items())
        # 30.12.2026 [WF-BASEMAP-GDALWMS]: portal mapviewer ma opis usługi 3,3 MB / 4606 warstw (16 s);
        # dostawca WMS QGIS go nie przyjmuje („Provider is not valid”, pulpit i telefon) — warstwy
        # portalu idą przez sterownik WMS GDAL, bez opisu usługi (GetMap działa: test 30.12, 3,7 s).
        kind = "gdalwms" if "/mapviewer/wms" in url else "wms"
        out.append(L(server, label, th, kind, RIGHTS_OFFLINE[v["rights"]], url=url, ly=layer,
                     crs="EPSG:2180", a=a, src=key))
    return out


def clean(s):
    for a, b in REPLACE.items():
        s = s.replace(a, b)
    bad = sorted({ch for ch in s if ord(ch) > 127 and ch not in ALLOWED})
    if bad:
        raise SystemExit("STOP: znak spoza dozwolonych %r w %r" % ("".join(bad), s))
    return s


def build(urban_dir):
    c, md5 = load_urban_catalog(urban_dir)
    layers = FIXED + urban_layers(c)
    scope = {s[0]: s[1] for s in SERVERS}
    theme_ids = {t["id"] for t in THEMES}
    fmt_ids = {f["id"] for f in FORMATS}
    off_ids = {o["id"] for o in OFFLINE}
    servers = [{"id": i, "z": z, "n": clean(n), "o": clean(o)} for i, z, n, o in SERVERS]
    for l in layers:
        l["n"] = clean(l["n"])
        l["z"] = scope[l["s"]]
        if "f" not in l:
            l["f"] = {"xyz": "xyz", "wms": "wms", "gdalwms": "wms", "browse": "wms", "wfs": "wfs"}[l["k"]]
        if "a" in l and not l["a"]:
            del l["a"]
        if "a" in l:
            l["a"] = clean(l["a"])
        if "pop" in l:
            l["pop"] = clean(l["pop"])
        assert set(l["t"]) <= theme_ids, l
        assert l["f"] in fmt_ids and l["off"] in off_ids, l
        assert l["k"] in ("osmvector", "xyz", "wms", "gdalwms", "wfs", "browse", "sheets", "umobjects"), l
        if l["k"] in ("wms", "gdalwms"):
            assert l.get("url") and l.get("ly"), l
        if l["k"] == "wfs":
            assert l.get("url") and l.get("tn"), l
    used = {l["s"] for l in layers}
    assert used == {s["id"] for s in servers}, used ^ {s["id"] for s in servers}
    return servers, layers, md5


def block(servers, layers, md5):
    dump = lambda x: json.dumps(x, ensure_ascii=False, separators=(", ", ": "))
    out = [BEGIN,
           "  // Wygenerowane: skrypty/katalog_podkladow.py; catalog.py wtyczki Urban md5 %s.\n" % md5,
           "  // Zmiany adresów i praw — w skrypcie albo w catalog.py, nie tutaj.\n",
           "  readonly property var catalogScopes: " + dump(SCOPES) + "\n",
           "  readonly property var catalogThemes: " + dump(THEMES) + "\n",
           "  readonly property var catalogFormats: " + dump(FORMATS) + "\n",
           "  readonly property var catalogOffline: " + dump(OFFLINE) + "\n",
           "  readonly property var catalogServers: [\n"]
    out += ["    " + dump(s) + ("," if i < len(servers) - 1 else "") + "\n" for i, s in enumerate(servers)]
    out += ["  ]\n", "  readonly property var catalogLayers: [\n"]
    out += ["    " + dump(l) + ("," if i < len(layers) - 1 else "") + "\n" for i, l in enumerate(layers)]
    out += ["  ]\n", END]
    return "".join(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--urban", required=True, help="katalog z catalog.py (wfg_urban_env/core)")
    ap.add_argument("--qml", required=True)
    ap.add_argument("--zapisz", action="store_true")
    a = ap.parse_args()
    servers, layers, md5 = build(a.urban)
    with open(a.qml, encoding="utf-8") as f:
        text = f.read()
    if text.count(BEGIN) != 1 or text.count(END) != 1:
        raise SystemExit("STOP: w %s nie ma dokładnie jednej pary znaczników bloku danych." % a.qml)
    i, j = text.index(BEGIN), text.index(END) + len(END)
    new = text[:i] + block(servers, layers, md5) + text[j:]
    by_scope = {}
    for l in layers:
        by_scope[l["z"]] = by_scope.get(l["z"], 0) + 1
    print("serwery: %d, warstwy: %d %s" % (len(servers), len(layers), by_scope))
    print("md5 przed: %s" % hashlib.md5(text.encode("utf-8")).hexdigest())
    print("md5 po:    %s" % hashlib.md5(new.encode("utf-8")).hexdigest())
    if new == text:
        print("BEZ ZMIAN — blok danych już aktualny.")
        return
    if not a.zapisz:
        print("PRÓBA — nic nie zapisano. Zapis: dopisz --zapisz.")
        return
    copy = a.qml + ".przed_" + datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    shutil.copy2(a.qml, copy)
    with open(a.qml, "w", encoding="utf-8") as f:
        f.write(new)
    print("ZAPISANO. Kopia: %s" % copy)


if __name__ == "__main__":
    main()
