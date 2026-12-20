#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""WorkFieldGIS 18.12.2026 [WF-DEV-APP] — ikona aplikacji DEV: ten sam pięciokąt, barwa błękitna.

Z ikon wydanej wersji w brand/ robi KOPIE z dopiskiem _dev (oryginały zostają):
  brand/workfieldgis.svg                          → brand/workfieldgis_dev.svg
  brand/android/drawable/workfieldgis_vector.xml  → brand/android/drawable/workfieldgis_dev_vector.xml
  brand/android/drawable-*/workfieldgis.png       → brand/android/drawable-*/workfieldgis_dev.png
Barwa: najczęstszy wyraźny kolor ikony (np. zieleń morska) przechodzi w błękit #29B6F6,
pozostałe kolory przesuwają się o tyle samo (odcień i jasność); biel, czerń i szarości bez zmian.
Do PNG potrzebny moduł PIL (python3-pil).
Użycie:  python3 skrypty/ikona_dev.py [--repo KATALOG] [--nadpisz]
"""
import colorsys
import glob
import os
import re
import sys
from collections import Counter

TARGET = (0x29, 0xB6, 0xF6)
HEX = re.compile(r"#([0-9a-fA-F]{8}|[0-9a-fA-F]{6})\b")


def hls(rgb):
    return colorsys.rgb_to_hls(*(c / 255.0 for c in rgb))


def main():
    args = sys.argv[1:]
    repo = args[args.index("--repo") + 1] if "--repo" in args else "/DATA/SOFT/GIS/QFIELD_Pro/QField"
    force = "--nadpisz" in args
    brand = os.path.join(repo, "brand")
    svg = os.path.join(brand, "workfieldgis.svg")
    xml = os.path.join(brand, "android", "drawable", "workfieldgis_vector.xml")
    pngs = sorted(glob.glob(os.path.join(brand, "android", "drawable-*", "workfieldgis.png")))
    for p in (svg, xml):
        if not os.path.exists(p):
            print("STOP: nie ma %s" % p)
            return 1
    print("PNG wydanej wersji: %d (%s)" % (len(pngs), ", ".join(os.path.basename(os.path.dirname(p)) for p in pngs)))
    outs = [svg.replace("workfieldgis.svg", "workfieldgis_dev.svg"), xml.replace("workfieldgis_vector.xml", "workfieldgis_dev_vector.xml")] + [p.replace("workfieldgis.png", "workfieldgis_dev.png") for p in pngs]
    existing = [o for o in outs if os.path.exists(o)]
    if existing and not force:
        print("STOP: ikona DEV już jest (%s). Nadpisanie: --nadpisz" % ", ".join(os.path.relpath(o, repo) for o in existing))
        return 1

    texts = {p: open(p, encoding="utf-8").read() for p in (svg, xml)}
    counts = Counter()
    for t in texts.values():
        for m in HEX.finditer(t):
            h = m.group(1)
            rgb = tuple(int(h[-6:][i:i + 2], 16) for i in (0, 2, 4))
            _, l, s = hls(rgb)
            if s > 0.25 and 0.08 < l < 0.92:
                counts[rgb] += 1
    if not counts:
        print("STOP: w ikonie nie ma wyraźnego koloru zapisanego jako #RRGGBB — nie wiem, co przebarwić")
        return 1
    dom = counts.most_common(1)[0][0]
    dh, dl, ds = hls(dom)
    th, tl, ts = hls(TARGET)
    print("kolor główny ikony: #%02X%02X%02X → błękit #%02X%02X%02X" % (dom + TARGET))

    def recolor(rgb):
        h, l, s = hls(rgb)
        if s <= 0.1 or l <= 0.03 or l >= 0.97:
            return rgb
        nh = (h + th - dh) % 1.0
        # jasność przeskalowana monotonicznie: ciemniejsze od głównego zostają ciemniejsze
        nl = l / dl * tl if l <= dl else tl + (l - dl) / (1 - dl) * (1 - tl)
        nl = min(0.97, max(0.03, nl))
        ns = min(1.0, s * (ts / ds if ds > 0 else 1))
        return tuple(int(round(c * 255)) for c in colorsys.hls_to_rgb(nh, nl, ns))

    def rehex(m):
        h = m.group(1)
        alpha = h[:-6]
        rgb = tuple(int(h[-6:][i:i + 2], 16) for i in (0, 2, 4))
        n = recolor(rgb)
        return "#" + alpha + "%02X%02X%02X" % n

    changed = 0
    for src, dst in ((svg, outs[0]), (xml, outs[1])):
        t = texts[src]
        nt = HEX.sub(rehex, t)
        changed += sum(1 for a, b in zip(HEX.findall(t), HEX.findall(nt)) if a.upper() != b.upper())
        open(dst, "w", encoding="utf-8").write(nt)
        print("zapisano %s" % os.path.relpath(dst, repo))
    print("zmienionych kolorów w SVG/XML: %d" % changed)

    if pngs:
        try:
            from PIL import Image
        except ImportError:
            print("STOP: brak PIL do PNG — zainstaluj: sudo apt install python3-pil  i uruchom ponownie z --nadpisz")
            return 1
        cache = {}
        for src, dst in zip(pngs, outs[2:]):
            im = Image.open(src).convert("RGBA")
            px = im.load()
            for y in range(im.height):
                for x in range(im.width):
                    r, g, b, a = px[x, y]
                    if a == 0:
                        continue
                    k = (r, g, b)
                    if k not in cache:
                        cache[k] = recolor(k)
                    px[x, y] = cache[k] + (a,)
            im.save(dst)
            print("zapisano %s (%dx%d)" % (os.path.relpath(dst, repo), im.width, im.height))
    print("GOTOWE. Podgląd: otwórz brand/workfieldgis_dev.svg w przeglądarce obrazów.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
