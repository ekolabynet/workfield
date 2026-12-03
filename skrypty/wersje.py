"""wersje.py — kontrola wersji czasowników, dla skryptów w Pythonie (Linux, macOS, Windows).

Przeniesienie `wersje.sh` 1.2.0 (md5 ca207361df43032023352db72f4340fa) bez zmiany zachowania: te same komunikaty,
te same kody (0 / 1 / 2). `wersje.sh` ZOSTAJE dla launcherów w bashu (`zloz_wydanie_12.sh`); obie wersje sprawdza
ten sam test (`tests/test_cycle_python.py`, porównanie z bashem), żeby się nie rozjechały.

    import wersje
    wersje.require_version(SKRYPT, "1.0.0") or sys.exit(2)    # czasownik, który ZAPISUJE: odmowa
    wersje.report_version(SKRYPT, "1.0.0")                     # czasownik, który CZYTA: ostrzeżenie

Wersję czyta się z TREŚCI pliku (linia `WERSJA = "x.y.z"`), nigdy przez uruchomienie skryptu — 16.10
`wydanie_ptr_12.py` zignorował `--wersja` i się WYKONAŁ (patrz wersje.sh)."""
import os
import re
import sys

WERSJA = "1.3.0"            # 1.3.0: przeniesienie wersje.sh 1.2.0 na Pythona (03.12.2026)

_LINE = re.compile(r'^WERSJA[ \t]*=[ \t]*"([^"]*)"')
_SHAPE = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")


def _say(text):
    print(text, flush=True)


def _err(text):
    print(text, file=sys.stderr, flush=True)


def version_from_file(path):
    """wersja_z_pliku: pierwsza linia `WERSJA = "…"` z treści, bez białych znaków; "" gdy jej nie ma."""
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                m = _LINE.match(line)
                if m:
                    return re.sub(r"\s", "", m.group(1))
    except OSError:
        pass
    return ""


def _not_older(minimum, version):
    """`printf min wer | sort -V -C` dla wersji już sprawdzonych co do kształtu: wer >= min."""
    return tuple(int(x) for x in version.split(".")) >= tuple(int(x) for x in minimum.split("."))


def require_version(script, minimum):
    """wymagaj_wersje: 0 gdy WERSJA >= minimum, 2 inaczej (z powodem na stderr)."""
    if not os.path.isfile(script):
        _err("ZATRZYMANE: nie ma pliku %s" % script)
        return 2
    ver = version_from_file(script)
    name = os.path.basename(script)
    # NAJPIERW KSZTAŁT, POTEM WIELKOŚĆ (16.10: sort -V uznał 2026-10-01 za nowsze od 1.0.0)
    if not _SHAPE.match(ver):
        _err("")
        if ver:
            _err('ZATRZYMANE: %s ma w tresci WERSJA="%s".' % (name, ver))
            _err("To zapis SPRZED wersjonowania — czasowniki ida jak MAJOR.MINOR.FIX.")
        else:
            _err("ZATRZYMANE: %s nie ma w tresci linii WERSJA." % name)
            _err("To stara kopia, sprzed wprowadzenia numerow wersji.")
        _err("Podmien na wersje co najmniej %s z $REPO/skrypty/ i powtorz." % minimum)
        return 2
    if not _not_older(minimum, ver):
        _err("")
        _err("ZATRZYMANE: %s ma wersje %s," % (name, ver))
        _err("a potrzebna jest co najmniej %s." % minimum)
        return 2
    _say("%s: wersja %s (minimum %s)" % (name, ver, minimum))
    return 0


def report_version(script, minimum):
    """zglos_wersje: melduje wersję; 1 gdy jej nie ma albo za stara — NIE zatrzymuje wywołującego, ale ten ma
    obowiązek obniżyć swój werdykt („kontrole niepewne”)."""
    name = os.path.basename(script)
    if not os.path.isfile(script):
        _err("   ! %s — nie ma pliku" % name)
        return 1
    ver = version_from_file(script)
    if not _SHAPE.match(ver):
        if ver:
            _err('   ! %s — WERSJA="%s", zapis sprzed konwencji' % (name, ver))
        else:
            _err("   ! %s — bez numeru wersji (nie wiadomo, co sie uruchomilo)" % name)
        return 1
    if not _not_older(minimum, ver):
        _err("   ! %s %s — starsza niz wymagane %s" % (name, ver, minimum))
        return 1
    _say("   %s %s" % (name, ver))
    return 0


def warn_copies(script):
    """ostrzez_o_kopiach: kopie tego skryptu poza repozytorium (16.10: przebieg poszedł na kopii z ~/Pobrane)."""
    pattern = os.path.basename(script)
    count = 0
    for k in (os.path.join(os.path.expanduser("~"), "Pobrane", pattern),
              os.path.join(os.path.expanduser("~"), "WorkField", pattern), os.path.join(".", pattern)):
        if not os.path.isfile(k) or os.path.realpath(k) == os.path.realpath(script):
            continue
        _say("   kopia poza repozytorium: %-44s wersja %s" % (k, version_from_file(k) or "nieznana"))
        count += 1
    if count:
        _say("   Uruchamiaj z $REPO/skrypty/, nie z tych kopii.")
    return 0
