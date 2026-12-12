#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — pinezka „zapamiętaj wartość” przy każdym polu [WF-REMEMBER-ALL].

Piotr po terenie (Frontowa, 12.12): „nie mogłem znaleźć opcji wypełniania
formularza ostatnimi wartościami”; 16:07: „nie było żadnej ikony pinezki”.

Przyczyna (z kodu):
  * pinezka przy polu (QfFeatureForm.qml, rememberButton) pokazuje się, gdy
    CanRememberValue = polityka pola ≠ NotAllowed ALBO projekt zapisany
    w QGIS < 4 (qfattributeformmodelbase.cpp);
  * w QGIS 4 pole BEZ jawnie ustawionej polityki ma domyślnie NotAllowed
    (qgseditformconfig.cpp, QGIS master: mReuseLastValuePolicy.value(…,
    NotAllowed));
  * projekty zapisane przez WorkFieldGIS (biblioteki QGIS 4) mają więc
    pinezki wyłączone we wszystkich polach — opcja istniała, ale nie dało się
    jej zobaczyć.

Zmiana: WorkFieldGIS pozwala zapamiętać wartość w każdym edytowalnym polu,
niezależnie od wersji QGIS, w której zapisano projekt (jak dla projektów
QGIS 3). Domyślnie pinezki są wyłączone — włącza je użytkownik.

Pliki:
  src/gui/qfattributeformmodelbase.cpp — CanRememberValue: każde pole
                                         nie tylko do odczytu;
  src/core/qffeaturemodel.cpp          — przełączenie pinezki nie jest
                                         odrzucane dla NotAllowed;
  src/core/qfprojectinfo.cpp           — zapamiętane pola wracają po
                                         ponownym otwarciu projektu.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_ostatnie_wartosci.py            # próba
  python3 2026-12-12_instaluj_ostatnie_wartosci.py --zapisz   # zapis (kopie .przed_<data>)
  python3 2026-12-12_instaluj_ostatnie_wartosci.py --repo <katalog>
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

A_OLD = """
        const bool canRemember = mLayer->editFormConfig().reuseLastValuePolicy( fieldIndex ) != Qgis::AttributeFormReuseLastValuePolicy::NotAllowed || QgsProject::instance()->lastSaveVersion().majorVersion() < 4;
"""
A_NEW = """
        // WorkFieldGIS 12.12.2026 [WF-REMEMBER-ALL] — w QGIS 4 pole bez jawnej
        // polityki ma domyślnie NotAllowed, więc w projektach zapisanych przez
        // WFG (biblioteki QGIS 4) pinezki nie było przy żadnym polu (Piotr,
        // teren Frontowa 12.12). Pozwalamy zapamiętać każde edytowalne pole,
        // jak w projektach QGIS 3. Było: polityka != NotAllowed || wersja < 4.
        const bool canRemember = !mLayer->editFormConfig().readOnly( fieldIndex );
"""
F_OLD = """
        QgsEditFormConfig config = mLayer->editFormConfig();
        if ( config.reuseLastValuePolicy( index.row() ) == Qgis::AttributeFormReuseLastValuePolicy::NotAllowed && mProject->lastSaveVersion().majorVersion() >= 4 )
        {
          return false;
        }
        config.setReuseLastValuePolicy"""
F_NEW = """
        QgsEditFormConfig config = mLayer->editFormConfig();
        // WorkFieldGIS 12.12.2026 [WF-REMEMBER-ALL] — bez odrzucania pól
        // z domyślnym NotAllowed (QGIS 4); patrz qfattributeformmodelbase.cpp.
        config.setReuseLastValuePolicy"""
P_OLD = """
          if ( config.reuseLastValuePolicy( vlayer->fields().indexFromName( fieldName ) ) != Qgis::AttributeFormReuseLastValuePolicy::NotAllowed || project->lastSaveVersion().majorVersion() < 4 )
"""
P_NEW = """
          // WorkFieldGIS 12.12.2026 [WF-REMEMBER-ALL] — zapamiętane pola wracają
          // także z domyślnym NotAllowed (QGIS 4); pomijamy tylko pola, których
          // już nie ma w warstwie.
          if ( vlayer->fields().indexFromName( fieldName ) >= 0 )
"""

FILES = [
    ("src/gui/qfattributeformmodelbase.cpp", "5b77607a4d95d7ddae0553cb69f48f92", "A", [(A_OLD, A_NEW)]),
    ("src/core/qffeaturemodel.cpp", "1933aff7b1976fe18d6bddd5d496673c", "F", [(F_OLD, F_NEW)]),
    ("src/core/qfprojectinfo.cpp", "04e35abad3c0ba33cf816559ec82e3b3", "P", [(P_OLD, P_NEW)]),
]
MD5_PO = {"A": "37ac19b6e3117909c172713cf9b1abe9", "F": "47c2334f8565291d24a2417788e8c673", "P": "ce2a91b97bb354879e1d7347b9567a62"}


def md5(data):
    return hashlib.md5(data).hexdigest()


def main():
    args = sys.argv[1:]
    write = "--zapisz" in args
    repo = REPO
    if "--repo" in args:
        repo = args[args.index("--repo") + 1]

    plan = []
    stop = False
    for rel, md5_before, key, edits in FILES:
        path = os.path.join(repo, rel)
        if not os.path.isfile(path):
            print("STOP: nie ma pliku %s" % path)
            stop = True
            continue
        data = open(path, "rb").read()
        now = md5(data)
        if now == MD5_PO[key]:
            print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (rel, now))
            continue
        if now != md5_before:
            print("STOP: %s ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, md5_before))
            stop = True
            continue
        text = data.decode("utf-8")
        ok = True
        for i, (old, new) in enumerate(edits, 1):
            n = text.count(old)
            if n != 1:
                print("STOP: %s — kotwica %d występuje %d razy (ma być 1)." % (rel, i, n))
                stop = True
                ok = False
                break
            text = text.replace(old, new)
        if ok:
            out = text.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: %d zmian, md5 po zmianie %s, linii %d" % (rel, len(edits), md5(out), text.count("\n")))

    if stop:
        print("Nic nie zapisano.")
        return 1
    if not plan:
        print("Wszystkie pliki już zainstalowane, nic do zrobienia.")
        return 0
    if not write:
        print("PRÓBA: nic nie zapisano. Zapis: dodaj --zapisz")
        return 0
    stamp = time.strftime("%Y%m%d_%H%M%S")
    for path, rel, out in plan:
        backup = "%s.przed_%s" % (path, stamp)
        shutil.copy2(path, backup)
        with open(path, "wb") as f:
            f.write(out)
        print("ZAPISANO: %s (kopia %s)" % (rel, os.path.basename(backup)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
