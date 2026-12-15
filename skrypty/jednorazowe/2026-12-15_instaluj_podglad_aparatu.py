#!/usr/bin/env python3
"""[WF-CAMERA-PREVIEW] 15.12.2026 — podgląd zdjęcia w aparacie w rozmiarze ekranu i zwalniany po zamknięciu.

Teren Frontowa 15.12, pomiar dumpsys meminfo: jedno zdjęcie (bez zapisu) = +124 MB grafiki i +85 MB pamięci
aplikacji. Podgląd zrobionego zdjęcia w oknie aparatu był dekodowany w pełnej rozdzielczości i zostawał w pamięci
aż do następnego otwarcia aparatu. Teraz: dekodowany najwyżej do dłuższego boku ekranu, zwalniany przy zamknięciu
aparatu. Zdjęcie na dysku bez zmian.

Użycie (z katalogu repozytorium):  python3 instaluj_podglad_aparatu.py [--zapisz] [--plik ŚCIEŻKA]
"""
import hashlib, os, shutil, sys, time

PLIK = "src/gui/qml/QfCamera.qml"
MD5_PRZED = "e1d1fa6d712429a2ce1d9ac1fd12d020"
MD5_PO = "f05d231955cb914b2d0a41ab99947a48"

KOM = "// WorkField 15.12.2026 — [WF-CAMERA-PREVIEW] podgląd w rozmiarze ekranu, nie w pełnej rozdzielczości aparatu; zwalniany po zamknięciu (teren: +124 MB grafiki na zdjęcie)"
EDYCJE = [
    ("\n      cache: false\n      fillMode: Image.PreserveAspectFit\n      smooth: true\n",
     "\n      cache: false\n      fillMode: Image.PreserveAspectFit\n      smooth: true\n      " + KOM +
     "\n      sourceSize.width: Math.ceil(Math.max(Screen.width, Screen.height) * Screen.devicePixelRatio)"
     "\n      sourceSize.height: Math.ceil(Math.max(Screen.width, Screen.height) * Screen.devicePixelRatio)\n"),
    ("\n  onAboutToHide: {\n    captureLoaderActivated = false;\n  }\n",
     "\n  onAboutToHide: {\n    captureLoaderActivated = false;\n    " + KOM + "\n    photoPreview.source = \"\";\n  }\n"),
]


def md5(b):
    return hashlib.md5(b).hexdigest()


def main():
    args = sys.argv[1:]
    zapisz = "--zapisz" in args
    plik = args[args.index("--plik") + 1] if "--plik" in args else PLIK
    if not os.path.isfile(plik):
        print("STOP: nie ma pliku %s — uruchom z katalogu repozytorium WorkFieldGIS." % plik)
        return 1
    raw = open(plik, "rb").read()
    m = md5(raw)
    if m == MD5_PO:
        print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (plik, m))
        return 0
    if m != MD5_PRZED:
        print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy — przyślij ten plik." % (plik, m, MD5_PRZED))
        return 1
    s = raw.decode("utf-8")
    for stare, _nowe in EDYCJE:
        n = s.count(stare)
        if n != 1:
            print("STOP: kotwica występuje %d razy (ma być 1): %r" % (n, stare[:60]))
            return 1
    for stare, nowe in EDYCJE:
        s = s.replace(stare, nowe, 1)
    out = s.encode("utf-8")
    print("plik: %s\nmd5 przed: %s\nmd5 po:    %s\nlinie: %d → %d" % (plik, m, md5(out), raw.count(b"\n"), out.count(b"\n")))
    if not zapisz:
        print("PRÓBA — nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    kopia = "%s.przed_%s" % (plik, time.strftime("%Y%m%d_%H%M%S"))
    shutil.copy2(plik, kopia)
    open(plik, "wb").write(out)
    print("ZAPISANO. Kopia: %s" % kopia)
    return 0


if __name__ == "__main__":
    sys.exit(main())
