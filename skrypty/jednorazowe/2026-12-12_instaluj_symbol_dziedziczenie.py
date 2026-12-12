#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — kategorie dziedziczą symbol (rozmiar, kształt) [WF-SYMBOL-INHERIT].

Piotr, 20:42: „rozmiar symbolu w widoku kategorii się gubi — czy nie powinien
po prostu dziedziczyć rozmiaru kształtu po odpowiednim symbolu pojedynczym?”

Przyczyna: przejście na Kategorie / Przedziały / Pojedynczy budowało symbole
od zera (QgsSymbol::defaultSymbol), więc rozmiar, kształt, kontur i
przezroczystość wracały do domyślnych.

Zmiana (src/core/utils/qflayerutils.cpp): wzorcem jest obecny symbol warstwy
— przy stylu pojedynczym jego symbol, przy kategoriach i przedziałach symbol
źródłowy (albo pierwszej klasy). Z niego powstaje każda kategoria (dostaje
tylko swój kolor z palety), symbol źródłowy przedziałów i symbol pojedynczy
po powrocie. Rozmiar i kształt przechodzą więc w obie strony.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_symbol_dziedziczenie.py            # próba
  python3 2026-12-12_instaluj_symbol_dziedziczenie.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

C_EDITS = [
('''void QfLayerUtils::setSingleSymbolRenderer( QgsVectorLayer *layer )
{
  if ( !layer )
    return;

  std::unique_ptr<QgsSymbol> symbol( QgsSymbol::defaultSymbol( layer->geometryType() ) );
''', '''// [WF-SYMBOL-INHERIT] 12.12.2026 (Piotr 20:42: „rozmiar symbolu w widoku kategorii
// się gubi”) — the symbol the layer has now, as the template for the next style:
// the single symbol, or the source symbol (or the first class) of categories and
// ranges; the QGIS default only when there is nothing to take over.
static QgsSymbol *templateSymbolOf( QgsVectorLayer *layer )
{
  if ( !layer )
    return nullptr;
  const QgsFeatureRenderer *current = layer->renderer();
  if ( const QgsSingleSymbolRenderer *single = dynamic_cast<const QgsSingleSymbolRenderer *>( current ) )
  {
    if ( single->symbol() )
      return single->symbol()->clone();
  }
  else if ( const QgsCategorizedSymbolRenderer *categorized = dynamic_cast<const QgsCategorizedSymbolRenderer *>( current ) )
  {
    if ( categorized->sourceSymbol() )
      return categorized->sourceSymbol()->clone();
    if ( !categorized->categories().isEmpty() && categorized->categories().first().symbol() )
      return categorized->categories().first().symbol()->clone();
  }
  else if ( const QgsGraduatedSymbolRenderer *graduated = dynamic_cast<const QgsGraduatedSymbolRenderer *>( current ) )
  {
    if ( graduated->sourceSymbol() )
      return graduated->sourceSymbol()->clone();
    if ( !graduated->ranges().isEmpty() && graduated->ranges().first().symbol() )
      return graduated->ranges().first().symbol()->clone();
  }
  return QgsSymbol::defaultSymbol( layer->geometryType() );
}

void QfLayerUtils::setSingleSymbolRenderer( QgsVectorLayer *layer )
{
  if ( !layer )
    return;

  std::unique_ptr<QgsSymbol> symbol( templateSymbolOf( layer ) ); // [WF-SYMBOL-INHERIT]
'''),
('''  std::unique_ptr<QgsColorRamp> ramp( rampByName( rampName ) );

  QgsCategoryList categories;
  const int count = sortedValues.size();
  int i = 0;
  for ( const QVariant &value : std::as_const( sortedValues ) )
  {
    std::unique_ptr<QgsSymbol> symbol( QgsSymbol::defaultSymbol( layer->geometryType() ) );
    if ( !symbol )
      continue;
''', '''  std::unique_ptr<QgsColorRamp> ramp( rampByName( rampName ) );
  // [WF-SYMBOL-INHERIT] every category starts from the current symbol (size, shape)
  std::unique_ptr<QgsSymbol> pattern( templateSymbolOf( layer ) );

  QgsCategoryList categories;
  const int count = sortedValues.size();
  int i = 0;
  for ( const QVariant &value : std::as_const( sortedValues ) )
  {
    std::unique_ptr<QgsSymbol> symbol( pattern ? pattern->clone() : QgsSymbol::defaultSymbol( layer->geometryType() ) );
    if ( !symbol )
      continue;
'''),
('''  layer->setRenderer( new QgsCategorizedSymbolRenderer( fieldName, categories ) );
''', '''  QgsCategorizedSymbolRenderer *categorized = new QgsCategorizedSymbolRenderer( fieldName, categories );
  if ( pattern )
    categorized->setSourceSymbol( pattern.release() ); // [WF-SYMBOL-INHERIT] for new categories
  layer->setRenderer( categorized );
'''),
('''  std::unique_ptr<QgsGraduatedSymbolRenderer> renderer( new QgsGraduatedSymbolRenderer( fieldName ) );

  std::unique_ptr<QgsSymbol> symbol( QgsSymbol::defaultSymbol( layer->geometryType() ) );
''', '''  // [WF-SYMBOL-INHERIT] the template is read before the renderer is replaced
  std::unique_ptr<QgsSymbol> symbol( templateSymbolOf( layer ) );
  std::unique_ptr<QgsGraduatedSymbolRenderer> renderer( new QgsGraduatedSymbolRenderer( fieldName ) );
'''),
]

FILES = [
    ("src/core/utils/qflayerutils.cpp", "080cf4ffbd929b785672a8861a78734a", "C", C_EDITS),
]
MD5_PO = {"C": "229eb147876ae9ebc7292f3702ab2e2a"}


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
