#!/usr/bin/env python3
"""[WF-STALL] 15.12.2026 — strażnik wątku głównego: przestoje ekranu trafiają do dziennika.

Prośba Piotra 15.12 16:15: build z kodem monitoringu. Zegar co 100 ms sprawdza, o ile się spóźnił; spóźnienie
ponad 300 ms zapisuje w logcat jako „WorkField [WF-STALL]: N ms”. skrypty/perf_watch.sh (od 1.1.0) zbiera te
linie i podaje liczbę i długość przestojów. Aplikacja w tle nie jest liczona. Wyłączenie: ustawienie
WorkField/diagnostics/stallLog = false (na razie bez przełącznika w Ustawieniach).

Użycie (z katalogu repozytorium):  python3 instaluj_straznik_przestojow.py [--zapisz] [--plik ŚCIEŻKA]
"""
import hashlib, os, shutil, sys, time

PLIK = "src/app/qml/QgisMobileapp.qml"
MD5_PRZED = "64cfb8494783b048e19ad717777e3970"
MD5_PO = "7547f874a651f828b1253a1edecc3ff4"

GUARD = """
  // WorkField 15.12.2026 — [WF-STALL] strażnik wątku głównego. Zegar co 100 ms mierzy
  // własne spóźnienie; ponad 300 ms = ekran stał. Linia w logcat, zbiera ją
  // skrypty/perf_watch.sh. W tle zegary stoją, więc po powrocie liczymy od nowa.
  Timer {
    id: stallGuard
    property double last: 0
    interval: 100
    repeat: true
    running: settings.valueBool("WorkField/diagnostics/stallLog", true)
    onTriggered: {
      const now = Date.now();
      if (Qt.application.state !== Qt.ApplicationActive) {
        last = 0;
        return;
      }
      if (last > 0 && now - last - interval > 300)
        console.log("WorkField [WF-STALL]: " + Math.round(now - last - interval) + " ms");
      last = now;
    }
  }
  Connections {
    target: Qt.application
    function onStateChanged() {
      stallGuard.last = 0;
    }
  }
"""
EDYCJE = [
    ("\n  Timer {\n    id: positionTimer\n", GUARD + "\n  Timer {\n    id: positionTimer\n"),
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
