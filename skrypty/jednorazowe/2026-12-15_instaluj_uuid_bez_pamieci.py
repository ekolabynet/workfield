#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""[WF-REMEMBER-NO-IDENTITY] 15.12.2026 — przywrócenie poprawki: uuid, PARENT_UUID i klucz pliku nigdy nie są zapamiętywane.

Poprawka z 14.12 (commit 023cf6b) zniknęła przy powrocie kodu do 0.14.22 [WF-BACK-TO-0.14.22].
Projekt Frontowa ma od 12–14.12 zapisane „zapamiętaj” dla pola uuid, więc kod 0.14.22 przenosi
uuid poprzedniego drzewa na nowe (15.12: punkty testowe 126–157, 7 wspólnych uuid).
Zmiany — te same co w 023cf6b, bez reszty tamtego commita:
  - qffeaturemodel.cpp: przy nowym obiekcie zapamiętana wartość uuid / PARENT_UUID / fid nie przechodzi,
    pole dostaje wartość domyślną (nowy uuid);
  - qfattributeformmodelbase.cpp: przy tych polach nie ma pinezki „zapamiętaj”.
Użycie (z dowolnego katalogu):  python3 2026-12-15_instaluj_uuid_bez_pamieci.py [--zapisz] [--repo KATALOG]
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

FILES = [
    ('src/core/qffeaturemodel.cpp', '1933aff7b1976fe18d6bddd5d496673c', 'f0', [
        ('#include "utils/qffileutils.h"\n#include "qflayerutils.h"\n',
         '#include "utils/qffileutils.h"\n#include "featureidentity.h" // [WF-REMEMBER-NO-IDENTITY]\n#include "qflayerutils.h"\n'),
        ("  QgsFields fields = mLayer->fields();\n  beginResetModel();\n  for ( int i = 0; i < fields.count(); ++i )\n  {\n    //if the value does not need to be remembered and it's not prefilled by the linked parent feature\n    if ( !sRememberings->value( mLayer ).rememberedAttributes.at( i ) && !mLinkedAttributeIndexes.contains( i ) )\n",
         '  QgsFields fields = mLayer->fields();\n  // [WF-REMEMBER-NO-IDENTITY] 14.12.2026, przywrócone 15.12.2026 — a remembered uuid / PARENT_UUID /\n  // file key is never carried to the next object, even when the project saved "remember" for it\n  // (Frontowa 14.12: 18 trees with one uuid; 15.12 after [WF-BACK-TO-0.14.22]: 33 test points,\n  // 7 shared uuids). They get their defaults instead.\n  const QString identityProvider = mLayer->providerType();\n  const bool identityFileKey = identityProvider == QLatin1String( "ogr" ) || identityProvider == QLatin1String( "spatialite" );\n  const QgsAttributeList identityPkAttributes = mLayer->primaryKeyAttributes();\n  beginResetModel();\n  for ( int i = 0; i < fields.count(); ++i )\n  {\n    const bool remembered = sRememberings->value( mLayer ).rememberedAttributes.at( i )\n                            && !FeatureIdentity::isIdentityField( fields.at( i ).name() )\n                            && !( identityFileKey && identityPkAttributes.contains( i ) );\n    //if the value does not need to be remembered and it\'s not prefilled by the linked parent feature\n    if ( !remembered && !mLinkedAttributeIndexes.contains( i ) )\n'),
        ('    else if ( sRememberings->value( mLayer ).rememberedAttributes.at( i ) )\n    {\n      mFeature.setAttribute( i, sRememberings->value( mLayer ).rememberedFeature.attribute( i ) );',
         '    else if ( remembered )\n    {\n      mFeature.setAttribute( i, sRememberings->value( mLayer ).rememberedFeature.attribute( i ) );'),
    ]),
    ('src/gui/qfattributeformmodelbase.cpp', '5b77607a4d95d7ddae0553cb69f48f92', 'f1', [
        ('        const bool canRemember = mLayer->editFormConfig().reuseLastValuePolicy( fieldIndex ) != Qgis::AttributeFormReuseLastValuePolicy::NotAllowed || QgsProject::instance()->lastSaveVersion().majorVersion() < 4;\n',
         '        // [WF-REMEMBER-NO-IDENTITY] 14.12.2026, przywrócone 15.12.2026 — never the identity fields\n        // (uuid, PARENT_UUID) nor the file key (fid): the project saved "remember" for uuid on 12–14.12,\n        // so every new tree got the uuid of the previous one.\n        const QString rememberProvider = mLayer->providerType();\n        const bool rememberFileKey = ( rememberProvider == QLatin1String( "ogr" ) || rememberProvider == QLatin1String( "spatialite" ) ) && mLayer->primaryKeyAttributes().contains( fieldIndex );\n        const bool canRemember = ( mLayer->editFormConfig().reuseLastValuePolicy( fieldIndex ) != Qgis::AttributeFormReuseLastValuePolicy::NotAllowed || QgsProject::instance()->lastSaveVersion().majorVersion() < 4 ) && !rememberFileKey && !FeatureIdentity::isIdentityField( mLayer->fields().at( fieldIndex ).name() );\n'),
    ]),
]

MD5_PO = {
    'f0': '249ad7fd743221a9893aa9c92f646e70',
    'f1': '1e79fc42fd3db4b8e8381c52a3320b12',
}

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
        if md5_before is None:
            # nowy plik: tworzony, gdy go nie ma; gdy jest — musi mieć md5 po instalacji
            if os.path.exists(path):
                now = md5(open(path, "rb").read())
                if now == MD5_PO[key]:
                    print("JUŻ ZAINSTALOWANE: %s (md5 %s)" % (rel, now))
                else:
                    print("STOP: %s już istnieje i ma md5 %s, oczekiwane %s. Nie nadpisuję cudzej pracy." % (rel, now, MD5_PO[key]))
                    stop = True
                continue
            out = edits.encode("utf-8")
            plan.append((path, rel, out))
            print("%s: nowy plik, md5 %s, linii %d" % (rel, md5(out), edits.count("\n")))
            continue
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
        if os.path.exists(path):
            backup = "%s.przed_%s" % (path, stamp)
            shutil.copy2(path, backup)
            note = "kopia %s" % os.path.basename(backup)
        else:
            note = "nowy plik"
        with open(path, "wb") as f:
            f.write(out)
        print("ZAPISANO: %s (%s)" % (rel, note))
    return 0


if __name__ == "__main__":
    sys.exit(main())
