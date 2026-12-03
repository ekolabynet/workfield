#!/usr/bin/env python3
"""sprawdz_zalaczniki.py 1.1.0 — przypadki z pierwszego zwrotu przez zwrot.py (03.12.2026).

Baza to zwykły SQLite z tabelami jak w dane.gpkg (skrypt czyta sqlite_master i PRAGMA, nic z GDAL).
Skrypt jest kopiowany do pustego katalogu, bez tozsamosc.py — część F się nie liczy.
CHECK_SCRIPT wskazuje inną wersję (np. tę sprzed łatki), żeby pokazać, że testy ją wywracają.
"""
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.environ.get("CHECK_SCRIPT") or os.path.join(HERE, "..", "sprawdz_zalaczniki.py")

ZAL_COLUMNS = '(fid INTEGER PRIMARY KEY, ID_RODZICA INTEGER, SCIEZKA TEXT, OPIS TEXT)'


def put(path, data=b"x"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


class Attachments(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="wfg_zal_")
        self.bin = os.path.join(self.tmp, "bin")
        os.makedirs(self.bin)
        shutil.copy2(SCRIPT, os.path.join(self.bin, "sprawdz_zalaczniki.py"))
        self.ret = os.path.join(self.tmp, "zwrot")
        self.gpkg = os.path.join(self.ret, "dane.gpkg")
        self.dcim = os.path.join(self.ret, "DCIM")
        os.makedirs(self.dcim)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def db(self, sql):
        con = sqlite3.connect(self.gpkg)
        con.executescript(sql)
        con.commit()
        con.close()

    def run_check(self, *args):
        w = subprocess.run([sys.executable, os.path.join(self.bin, "sprawdz_zalaczniki.py"), self.gpkg] + list(args),
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           env=dict(os.environ, PYTHONIOENCODING="utf-8"))
        return w.returncode, w.stdout.decode("utf-8")

    def test_empty_tables_say_so_instead_of_not_recognised(self):
        """Log 21:24: sześć pustych ZAL_ dawało „ścieżka: NIE ROZPOZNANA / C/D: NIE SPRAWDZONE”."""
        self.db('CREATE TABLE PLATY (fid INTEGER PRIMARY KEY, NAZWA TEXT);'
                'CREATE TABLE ZAL_PLATY %s; CREATE TABLE ZAL_INNE %s;' % (ZAL_COLUMNS, ZAL_COLUMNS))
        code, out = self.run_check("--dcim", self.dcim)
        self.assertEqual(code, 0, out)
        self.assertEqual(out.count("pusta — nic do sprawdzenia"), 2, out)
        self.assertNotIn("NIE ROZPOZNAN", out)
        self.assertNotIn("NIE SPRAWDZONE (nieznana kolumna", out)

    def test_empty_table_without_id_rodzica_is_still_a_finding(self):
        self.db('CREATE TABLE ZAL_PLATY (fid INTEGER PRIMARY KEY, SCIEZKA TEXT);')
        code, out = self.run_check()
        self.assertEqual(code, 1, out)
        self.assertIn("Brak kolumny ID_RODZICA", out)

    def test_sciezka_when_values_do_not_look_like_files(self):
        """Wartości bez rozszerzenia — zgadywanie zawodzi, aplikacja i tak zapisuje w SCIEZKA."""
        self.db('CREATE TABLE PLATY (fid INTEGER PRIMARY KEY);'
                'INSERT INTO PLATY VALUES (1);'
                'CREATE TABLE ZAL_PLATY %s;'
                "INSERT INTO ZAL_PLATY VALUES (1, 1, 'DCIM/PLATY_1/brak_pliku', 'opis');" % ZAL_COLUMNS)
        code, out = self.run_check()
        self.assertEqual(code, 1, out)
        self.assertIn("ścieżka: SCIEZKA  (kolumna aplikacji", out)
        self.assertIn("D. ŚCIEŻKI BEZ PLIKU NA DYSKU: 1", out)

    def test_measured_parents_beat_the_suffix_guess(self):
        """ZAL_GATUNKI -> FITO_SPIS_GATUNKOWY (zmierzone), choć po sufiksie pasuje OBS_GATUNKI."""
        self.db('CREATE TABLE FITO_SPIS_GATUNKOWY (fid INTEGER PRIMARY KEY);'
                'CREATE TABLE OBS_GATUNKI (fid INTEGER PRIMARY KEY);'
                'CREATE TABLE FITO_ZDJECIA (fid INTEGER PRIMARY KEY);'
                'INSERT INTO FITO_SPIS_GATUNKOWY VALUES (1); INSERT INTO OBS_GATUNKI VALUES (1), (7);'
                'INSERT INTO FITO_ZDJECIA VALUES (3);'
                'CREATE TABLE ZAL_GATUNKI %s; CREATE TABLE ZAL_ZDJECIA_FITO %s;'
                "INSERT INTO ZAL_GATUNKI VALUES (1, 7, 'DCIM/g/a.jpg', ''), (2, 1, 'DCIM/g/b.jpg', '');"
                "INSERT INTO ZAL_ZDJECIA_FITO VALUES (1, 3, 'DCIM/f/c.jpg', ''), (2, 4, 'DCIM/f/d.jpg', '');"
                % (ZAL_COLUMNS, ZAL_COLUMNS))
        for n in ("g/a.jpg", "g/b.jpg", "f/c.jpg", "f/d.jpg"):
            put(os.path.join(self.dcim, n))
        code, out = self.run_check("--dcim", self.dcim)
        self.assertEqual(code, 1, out)
        self.assertIn("rodzic:  FITO_SPIS_GATUNKOWY  (zmierzony)", out)
        self.assertIn("rodzic:  FITO_ZDJECIA  (zmierzony)", out)
        self.assertEqual(out.count("A. SIEROTY (rodzic nie istnieje): 1"), 2, out)   # ID_RODZICA 7 i 4
        # --rodzic nadal wygrywa
        code, out = self.run_check("--rodzic", "ZAL_GATUNKI=OBS_GATUNKI")
        self.assertIn("rodzic:  OBS_GATUNKI\n", out)

    def test_working_photos_of_identification_plugins_are_listed_apart(self):
        """grzyb_20261007_201136.JPG z log 21:24 i plantnet_… — wymienione, ale nie są znaleziskiem E."""
        self.db('CREATE TABLE PLATY (fid INTEGER PRIMARY KEY); INSERT INTO PLATY VALUES (1);'
                'CREATE TABLE ZAL_PLATY %s;'
                "INSERT INTO ZAL_PLATY VALUES (1, 1, 'DCIM/PLATY_1/plantnet_20261007_120000.jpg', '');"
                % ZAL_COLUMNS)
        put(os.path.join(self.dcim, "PLATY_1", "plantnet_20261007_120000.jpg"))     # z wierszem: zwykły załącznik
        put(os.path.join(self.dcim, "grzyb_20261007_201136.JPG"))
        put(os.path.join(self.dcim, "plantnet_20261008_090000_123.jpg"))
        code, out = self.run_check("--dcim", self.dcim)
        self.assertEqual(code, 0, out)
        self.assertIn("E. pliki w DCIM: 3, bez wiersza w ZAL_: 0", out)
        self.assertIn("zdjęcia robocze rozpoznawania (plantnet, grzyb) bez wiersza: 2", out)
        self.assertIn("grzyb_20261007_201136.JPG", out)
        self.assertNotIn("PLATY_1/plantnet_20261007_120000.jpg\n", out.split("E. pliki")[1])
        # field photos and look-alike names are still E
        for n in ("PLATY_2/PLATY_20261007_120000_001.jpg", "grzyby_20261007_201136.jpg", "plantnet_lista.jpg",
                  "IMG_20261007_120000.jpg"):
            put(os.path.join(self.dcim, n))
        code, out = self.run_check("--dcim", self.dcim)
        self.assertEqual(code, 1, out)
        self.assertIn("E. pliki w DCIM: 7, bez wiersza w ZAL_: 4", out)
        self.assertIn("zdjęcia robocze rozpoznawania (plantnet, grzyb) bez wiersza: 2", out)


if __name__ == "__main__":
    unittest.main()
