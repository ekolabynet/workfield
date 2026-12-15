#!/usr/bin/env python3
"""WorkFieldGIS 14.12.2026 — pinezka nie zapamiętuje uuid ani fid [WF-REMEMBER-NO-IDENTITY].

Pomiar (zwrot Frontowa 14.12, 21:13): w warstwie drzew 18 RÓŻNYCH drzew
(fid 86–103) ma ten sam uuid {cf0d3f83…}, a dwa kolejne (fid 84–85) wspólny
{fa83b6fe…}. Każde drzewo dodane po włączeniu pinezki w nagłówku formularza
dostało uuid poprzedniego.

Przyczyna: [WF-REMEMBER-ALL] (12.12, qfattributeformmodelbase.cpp) pozwala
zapamiętać KAŻDE edytowalne pole — także ukryte pola tożsamości (uuid,
PARENT_UUID) i klucz pliku (fid). Pinezka w nagłówku ([WF-REMEMBER-HEADER])
włącza zapamiętywanie we wszystkich takich polach i zapisuje to w projekcie,
a QfFeatureModel::resetAttributes() kopiuje do nowego obiektu zapamiętany uuid.
uuid ma być nowy dla każdego obiektu ([WF-IDENTITY], featureidentity.h).

Zmiana:
  * qfattributeformmodelbase.cpp — pól tożsamości i klucza pliku nie da się
    zapamiętać (bez pinezki, „zapamiętaj wszystko” ich nie obejmuje);
  * qffeaturemodel.cpp — resetAttributes() nigdy nie przenosi do nowego
    obiektu uuid, PARENT_UUID ani klucza pliku, nawet gdy w projekcie zostało
    zapisane „zapamiętaj” dla tych pól (tak jest w projekcie Frontowa).

Poprawka błędu, nie nowa funkcja — bez przełącznika (skill §3a).

Użycie (z katalogu repozytorium):
  python3 2026-12-14_instaluj_pinezka_bez_uuid.py            # próba
  python3 2026-12-14_instaluj_pinezka_bez_uuid.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

FORM_EDITS = [
('''        const bool canRemember = !mLayer->editFormConfig().readOnly( fieldIndex );
''', '''        // [WF-REMEMBER-NO-IDENTITY] 14.12.2026 — never the identity fields (uuid,
        // PARENT_UUID) nor the file key (fid): with "remember all" every new tree
        // got the uuid of the previous one (Frontowa 14.12: 18 trees, one uuid).
        const QString rememberProvider = mLayer->providerType();
        const bool rememberFileKey = ( rememberProvider == QLatin1String( "ogr" ) || rememberProvider == QLatin1String( "spatialite" ) ) && mLayer->primaryKeyAttributes().contains( fieldIndex );
        const bool canRemember = !mLayer->editFormConfig().readOnly( fieldIndex ) && !rememberFileKey && !FeatureIdentity::isIdentityField( mLayer->fields().at( fieldIndex ).name() );
'''),
]

MODEL_EDITS = [
('''#include "utils/qffileutils.h"
''', '''#include "utils/qffileutils.h"
#include "featureidentity.h" // [WF-REMEMBER-NO-IDENTITY]
'''),
('''  QgsFields fields = mLayer->fields();
  beginResetModel();
  for ( int i = 0; i < fields.count(); ++i )
  {
    //if the value does not need to be remembered and it's not prefilled by the linked parent feature
    if ( !sRememberings->value( mLayer ).rememberedAttributes.at( i ) && !mLinkedAttributeIndexes.contains( i ) )
''', '''  QgsFields fields = mLayer->fields();
  // [WF-REMEMBER-NO-IDENTITY] 14.12.2026 — a remembered uuid / PARENT_UUID / file key is
  // never carried to the next object, even when the project saved "remember" for it
  // (Frontowa 14.12: 18 different trees with one uuid). They get their defaults instead.
  const QString identityProvider = mLayer->providerType();
  const bool identityFileKey = identityProvider == QLatin1String( "ogr" ) || identityProvider == QLatin1String( "spatialite" );
  const QgsAttributeList identityPkAttributes = mLayer->primaryKeyAttributes();
  beginResetModel();
  for ( int i = 0; i < fields.count(); ++i )
  {
    const bool remembered = sRememberings->value( mLayer ).rememberedAttributes.at( i )
                            && !FeatureIdentity::isIdentityField( fields.at( i ).name() )
                            && !( identityFileKey && identityPkAttributes.contains( i ) );
    //if the value does not need to be remembered and it's not prefilled by the linked parent feature
    if ( !remembered && !mLinkedAttributeIndexes.contains( i ) )
'''),
('''    else if ( sRememberings->value( mLayer ).rememberedAttributes.at( i ) )
''', '''    else if ( remembered )
'''),
]

FILES = [
    ("src/gui/qfattributeformmodelbase.cpp", "37ac19b6e3117909c172713cf9b1abe9", "form", FORM_EDITS),
    ("src/core/qffeaturemodel.cpp", "47c2334f8565291d24a2417788e8c673", "model", MODEL_EDITS),
]

MD5_PO = {
    "form": "d56f7cce18c7e36b2a08f121ecbf5bb8",
    "model": "668c9429807945e77ada3eda796c26b6",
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
