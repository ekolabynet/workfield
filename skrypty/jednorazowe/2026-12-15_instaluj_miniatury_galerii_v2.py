#!/usr/bin/env python3
"""[WF-THUMB-SIZE] 15.12.2026 — miniatury galerii zdjęć dekodowane w małym rozmiarze.

Teren Frontowa 15.12: „po dodaniu zdjęć hamuje”, „wyjście z projektu załatwia sprawę”. Miniatury galerii
(widok kart i widok listy) nie miały `sourceSize`, więc każde zdjęcie było dekodowane w pełnej rozdzielczości
aparatu (12 MP ≈ 48 MB w pamięci na zdjęcie) i trzymane w pamięci podręcznej obrazów do zamknięcia projektu.
Teraz: karta 640×640, lista 192×192 (kwadrat — przy autoTransform obrót EXIF nie zamienia boków).

Wersja v2: na pliku w stanie 0.14.22 (po powrocie 15.12).

Użycie (z katalogu repozytorium):  python3 instaluj_miniatury_galerii_v2.py [--zapisz] [--plik ŚCIEŻKA]
"""
import hashlib, os, shutil, sys, time

PLIK = "src/gui/qml/editorwidgets/relationeditors/gallery_relation_editor.qml"
MD5_PRZED = "e9ebce3f75ea5efe5334cbb3148c7e0b"
MD5_PO = "36217c3a08968529a8d2820cfbbd8fa6"

KOM = "// WorkField 15.12.2026 — [WF-THUMB-SIZE] miniatura w małym rozmiarze, nie w pełnej rozdzielczości aparatu (teren: hamowanie po dodaniu zdjęć)"
EDYCJE = [
    ("\n              autoTransform: true\n              visible: attachmentIsImage\n",
     "\n              autoTransform: true\n              " + KOM + "\n              sourceSize.width: 192\n              sourceSize.height: 192\n              visible: attachmentIsImage\n"),
    ("\n          cache: true\n          visible: !attachmentIsVideo && !attachmentIsAudio\n",
     "\n          cache: true\n          " + KOM + "\n          sourceSize.width: 640\n          sourceSize.height: 640\n          visible: !attachmentIsVideo && !attachmentIsAudio\n"),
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
