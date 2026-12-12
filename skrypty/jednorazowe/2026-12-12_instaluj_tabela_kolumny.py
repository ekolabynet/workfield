#!/usr/bin/env python3
"""WorkFieldGIS 12.12.2026 — tabela warstwy: mapki od razu, wąskie kolumny [WF-LAYER-TABLE].

Piotr, 19:09: „Mapy renderują się dopiero jak zaczynam przewijać w dół. Może
jeszcze zrobić zwężanie kolumn? Automatyczne nazwy w pionie (multiline),
a po kliknięciu rozszerzają się do poziomu, a potem po kliknięciu wracają.”

Zmiana (src/app/qml/QfLayerTable.qml):
  * mapki od razu: wiersze tworzą się, zanim okno skończy się otwierać, a
    kolejka czekała na pierwsze przewinięcie — teraz rusza po otwarciu okna
    (to też pusta mapka w wierszu 1);
  * kolumny domyślnie wąskie — tak szerokie, jak potrzebują wartości; nazwa
    kolumny łamie się w nagłówku w kilka linii (nagłówek ma 3 linie);
  * stuknięcie nagłówka kolumny rozszerza ją do pełnej nazwy, drugie
    stuknięcie zwęża z powrotem.

Użycie (z katalogu repozytorium):
  python3 2026-12-12_instaluj_tabela_kolumny.py            # próba
  python3 2026-12-12_instaluj_tabela_kolumny.py --zapisz   # zapis
"""
import hashlib
import os
import shutil
import sys
import time

REPO = "/DATA/SOFT/GIS/QFIELD_Pro/QField"

EDITS = [
('''  property var maxLengths: []
''', '''  //! longest value per column (first 300 rows, capped) and the header lengths
  property var maxLengths: []
  property var labelLengths: []
  //! columns widened by a tap on the header (index -> true), Piotr 19:09
  property var expandedColumns: ({})
  readonly property int headerHeight: Math.round(metrics.height * 3) + 8
'''),
('''    for (let i = 0; i < maxLengths.length; i++)
      out.push(Math.round(Math.max(44, Math.min(240, maxLengths[i] * charWidth + 12))));
''', '''    for (let i = 0; i < maxLengths.length; i++) {
      if (expandedColumns[i] === true) {
        const n = Math.max(maxLengths[i], labelLengths[i] || 0);
        out.push(Math.round(Math.max(44, Math.min(360, n * charWidth + 14))));
      } else {
        // narrow: as wide as the values need; the name wraps in the header
        out.push(Math.round(Math.max(34, Math.min(160, maxLengths[i] * charWidth + 10))));
      }
    }
'''),
('''    for (let c = 0; c < cols.length; c++)
      lengths.push(Math.min(28, String(cols[c].label).length));
''', '''    const labels = [];
    for (let c = 0; c < cols.length; c++) {
      labels.push(Math.min(40, String(cols[c].label).length));
      // narrow by default: the values decide, the name wraps (at least 4 letters)
      lengths.push(Math.min(4, labels[c]));
    }
'''),
('''    maxLengths = lengths;
''', '''    maxLengths = lengths;
    labelLengths = labels;
    expandedColumns = {};
'''),
('''  onClosed: {
''', '''  // rows are created before open() finishes, so their thumbnails wait in the
  // queue — start it once the window is open (Piotr 19:09)
  onOpened: Qt.callLater(pump)

  onClosed: {
'''),
('''    Layout.preferredHeight: 30
''', '''    Layout.preferredHeight: table.headerHeight
'''),
('''          width: modelData.width
          height: 30
''', '''          width: modelData.width
          height: table.headerHeight
'''),
('''          width: table.columnWidths[index] || 60
          height: 30
''', '''          width: table.columnWidths[index] || 60
          height: table.headerHeight
'''),
('''            anchors.rightMargin: 4
            verticalAlignment: Text.AlignVCenter
            text: modelData.label
            color: "white"
            font.pointSize: tableSettings.fontSize
            font.bold: true
            elide: Text.ElideRight
          }
''', '''            anchors.rightMargin: 4
            verticalAlignment: Text.AlignVCenter
            text: modelData.label
            color: "white"
            font.pointSize: tableSettings.fontSize
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
          }
          // tap: widen the column to its full name, tap again: narrow it back
          TapHandler {
            onTapped: {
              const e = Object.assign({}, table.expandedColumns);
              if (e[index] === true)
                delete e[index];
              else
                e[index] = true;
              table.expandedColumns = e;
            }
          }
'''),
]

FILES = [
    ("src/app/qml/QfLayerTable.qml", "ca9117e5cff6d6fd929cb63c817ddd95", "T", EDITS),
]
MD5_PO = {"T": "6ff12fb7f22cedb3d8758a81dbf18e73"}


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
