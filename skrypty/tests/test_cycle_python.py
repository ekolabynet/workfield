"""Czasowniki obiegu w Pythonie (zwrot.py, wyslij_na_telefon.py, przyjmij.py, wersje.py) na udawanym telefonie.

    python3 -m unittest discover -s skrypty/tests -v          (Linux, macOS, Windows)

Telefon to katalog (tests/fake_adb.py). Każdy przypadek sprawdza wynik na dysku i na „telefonie”, kod wyjścia
i komunikaty. Gdy ORIG_SH wskazuje katalog z oryginałami w bashu (zwrot.sh 1.2.1, wyslij_na_telefon.sh, przyjmij.sh,
wersje.sh 1.2.0) i jest bash — każdy przypadek idzie też przez oryginał i wypis ma być TEN SAM po odjęciu różnic
wymienionych w EXPECTED_DIFFERENCES (porównanie przy przenosinach, 03.12.2026)."""
import hashlib
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.dirname(HERE)
FAKE = os.path.join(HERE, "fake_adb.py")
ORIG = os.environ.get("ORIG_SH", "")
BASH = shutil.which("bash") if os.name != "nt" else None
COMPARE = bool(ORIG and BASH and os.path.isfile(os.path.join(ORIG, "zwrot.sh")))
PY_FILES = ("zwrot.py", "wyslij_na_telefon.py", "przyjmij.py", "wersje.py", "adb_tools.py")
PKG = "com.workfieldgis.app"
STUB_VERSION = {"sprawdz_zalaczniki": "1.1.0"}     # zwrot.py 1.3.1 wymaga 1.1.0 (MIN_CHECK)

STUB = '''import sys, os
WERSJA = "%s"
with open(os.environ["STUB_LOG"], "a", encoding="utf-8") as f:
    f.write(os.path.basename(__file__) + "\\t" + "\\t".join(sys.argv[1:]) + "\\n")
print("   [%s] " + " ".join(os.path.basename(a) for a in sys.argv[1:]))
sys.exit(int(os.environ.get("STUB_CODE_" + os.path.basename(__file__).split(".")[0], "0")))
'''


def gpkg(path, layers=True):
    """Mały GeoPackage (rejestry gpkg_contents i gpkg_geometry_columns) albo baza bez rejestru (layers=False)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    c = sqlite3.connect(path)
    if layers:
        c.execute("CREATE TABLE gpkg_contents (table_name TEXT)")
        c.execute("CREATE TABLE gpkg_geometry_columns (table_name TEXT)")
    else:
        c.execute("CREATE TABLE tags (x TEXT)")
    c.commit()
    c.close()


def put(path, data=b"x"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data if isinstance(data, bytes) else data.encode("utf-8"))


def md5(path):
    with open(path, "rb") as f:
        return hashlib.md5(f.read()).hexdigest()


class Cycle(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="wfg_cycle_")
        self.phone = os.path.join(self.tmp, "phone")
        self.returns = os.path.join(self.tmp, "zwroty")
        self.bin = os.path.join(self.tmp, "bin")
        os.makedirs(self.phone)
        os.makedirs(self.bin)
        if os.name == "nt":
            put(os.path.join(self.bin, "adb.bat"), '@"%s" "%s" %%*\r\n' % (sys.executable, FAKE))
        else:
            put(os.path.join(self.bin, "adb"), '#!/bin/sh\nexec "%s" "%s" "$@"\n' % (sys.executable, FAKE))
            os.chmod(os.path.join(self.bin, "adb"), 0o755)
        self.py = self._scripts("py", PY_FILES, SCRIPTS)
        self.sh = self._scripts("sh", ("zwrot.sh", "wyslij_na_telefon.sh", "przyjmij.sh", "wersje.sh"), ORIG) \
            if COMPARE else ""
        self.state = {}
        self.log = os.path.join(self.tmp, "adb.log")
        self.stub_log = os.path.join(self.tmp, "stub.log")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def _scripts(self, name, files, source):
        d = os.path.join(self.tmp, name)
        os.makedirs(d)
        for f in files:
            shutil.copy2(os.path.join(source, f), d)
        for c in ("przyrost", "kontrola_zwrotu", "sprawdz_zalaczniki"):
            put(os.path.join(d, c + ".py"), STUB % (STUB_VERSION.get(c, "1.0.0"), c))
        if name == "sh" and shutil.which("python3") is None:
            raise unittest.SkipTest("oryginały wołają python3")
        return d

    # --- the phone
    def project(self, name, package=PKG):
        return os.path.join(self.phone, "Android", "data", package, "files", "Imported Projects", name)

    def env(self, **extra):
        st = os.path.join(self.tmp, "state.json")
        with open(st, "w", encoding="utf-8") as f:
            json.dump(self.state, f)
        e = dict(os.environ, PATH=self.bin + os.pathsep + os.environ.get("PATH", ""), FAKE_PHONE=self.phone,
                 FAKE_PHONE_STATE=st, FAKE_ADB_LOG=self.log, STUB_LOG=self.stub_log, WF_ZWROTY=self.returns,
                 WF_PAKIET=PKG, PYTHONIOENCODING="utf-8", REPO=os.path.join(self.tmp, "brak_repo"))
        e.pop("ANDROID_SERIAL", None)
        e.update(extra)
        return e

    def run_py(self, script, *args, **env):
        w = subprocess.run([sys.executable, os.path.join(self.py, script)] + list(args), env=self.env(**env),
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, cwd=self.tmp)
        return w.returncode, w.stdout.decode("utf-8")

    def run_sh(self, script, *args, **env):
        w = subprocess.run([BASH, os.path.join(self.sh, script)] + list(args), env=self.env(**env),
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, cwd=self.tmp)
        return w.returncode, w.stdout.decode("utf-8")

    def both(self, script, args, reset=None, **env):
        """Python; gdy jest oryginał — także bash, w tym samym stanie świata (reset() go odtwarza), i to samo
        wyjście po odjęciu znanych różnic. -> (kod, wypis) Pythona."""
        if COMPARE:
            if reset:
                reset()
            code_sh, out_sh = self.run_sh(script.replace(".py", ".sh"), *args, **env)
            snap_sh = self.snapshot()
            if reset:
                reset()
        code, out = self.run_py(script, *args, **env)
        if COMPARE:
            self.assertEqual(code, code_sh, "kod wyjścia: Python %s, bash %s\n--- bash:\n%s\n--- py:\n%s" % (
                code, code_sh, out_sh, out))
            self.assertEqual(normalize(out, self.py, "py"), normalize(out_sh, self.sh, "sh"))
            self.assertEqual(self.snapshot(), snap_sh, "pliki po przebiegu różnią się (bash vs Python)")
        return code, out

    def snapshot(self):
        """Pliki zwrotów i telefonu: ścieżka względna -> md5 (spis DCIM porównywany co do treści)."""
        res = {}
        for top in (self.returns, self.phone):
            for r, _d, files in os.walk(top):
                for f in files:
                    p = os.path.join(r, f)
                    rel = os.path.relpath(p, self.tmp).replace(os.sep, "/")
                    res[rel] = "PACZKA" if f == "PACZKA.md5" else md5(p)
        return res

    def wipe_returns(self):
        shutil.rmtree(self.returns, ignore_errors=True)

    def calls(self):
        if not os.path.isfile(self.log):
            return []
        with open(self.log, encoding="utf-8") as f:
            return [l.rstrip("\n").split("\t") for l in f]

    def stubs(self):
        if not os.path.isfile(self.stub_log):
            return []
        with open(self.stub_log, encoding="utf-8") as f:
            return [l.rstrip("\n").split("\t") for l in f]


def normalize(text, scripts_dir, kind):
    """Znane, zamierzone różnice bash ↔ Python (EXPECTED_DIFFERENCES)."""
    t = text.replace(scripts_dir, "<SKRYPTY>")
    t = re.sub(r"^zwrot\.(sh|py) \S+\n", "zwrot <WERSJA>\n", t)
    t = t.replace("wersje.sh", "wersje.X").replace("wersje.py", "wersje.X")
    t = t.replace('bash "<SKRYPTY>/przyjmij.sh"', '"<PRZYJMIJ>"').replace('python3 "<SKRYPTY>/przyjmij.py"',
                                                                       '"<PRZYJMIJ>"')
    # zwrot.sh 1.2.1 próbował uruchomić `foto_tagi.gpkg` (odwrócone apostrofy w echo): błąd basha i pusty napis
    t = re.sub(r"^.*foto_tagi\.gpkg: (command not found|nie znaleziono polecenia)\n", "", t, flags=re.M)
    t = t.replace("     `foto_tagi.gpkg` mial w v7.1", "      mial w v7.1")
    # wyslij: kolumna rozmiaru (du -h liczy bloki dysku i pisze przecinkiem w polskim locale)
    t = re.sub(r"^(   \S.{51}) +\S+$", r"\1 <ROZMIAR>", t, flags=re.M)
    # zwrot.py 1.3.1: bez wskazówki z --rodzic (rodziców zna sprawdz_zalaczniki.py 1.1.0)
    t = re.sub(r"\nSieroty w ZAL_GATUNKI i ZAL_ZDJECIA_FITO zostaly NIESPRAWDZONE —\n(.*\n){7}", "", t)
    return t


EXPECTED_DIFFERENCES = __doc__  # opisane w normalize(): wersja w 1. linii, nazwa wersje.*, wskazówka przyjmij,
#                                 `foto_tagi.gpkg` w kroku 7 (błąd basha), kolumna rozmiaru w wyslij.


# ==================================================================================================== zwrot
class Return(Cycle):
    NAME = "zzw_pgrs 2602_v12"

    def make(self, wal=False, extra=None):
        p = self.project(self.NAME)
        shutil.rmtree(p, ignore_errors=True)
        gpkg(os.path.join(p, "dane.gpkg"))
        gpkg(os.path.join(p, "Foto Add.gpkg"))
        gpkg(os.path.join(p, "foto_tagi.gpkg"), layers=False)
        gpkg(os.path.join(p, "wf_wskazniki.gpkg"))
        gpkg(os.path.join(p, "dane_v3.gpkg"))
        put(os.path.join(p, "dane_v3.gpkg-wal"), b"wal")
        put(os.path.join(p, "dane.gpkg.przed_20261201"), b"old")
        put(os.path.join(p, "projekt.qgs"), "<qgis/>")
        put(os.path.join(p, "workfield_klawisze.json"), '{"klawisze": []}')
        put(os.path.join(p, "DCIM", "b.jpg"), b"jpg-b")
        put(os.path.join(p, "DCIM", "platy_1", "a.jpg"), b"jpg-a")
        put(os.path.join(p, "DCIM", "platy_1", "Łąka ę.jpg"), b"jpg-c")
        if wal:
            put(os.path.join(p, "dane.gpkg-wal"), b"wal")
        for k, v in (extra or {}).items():
            put(os.path.join(p, k), v)
        self.state = {"unreadable": ["projekt.qgs"]}
        return p

    def reset(self, **kw):
        def go():
            self.wipe_returns()
            self.make(**kw)
            for f in (self.log, self.stub_log):
                if os.path.exists(f):
                    os.remove(f)
        return go

    def morning(self):
        m = os.path.join(self.tmp, "rano", "dane.gpkg")
        gpkg(m)
        return m

    def test_full_return(self):
        """Wszystko naraz: nazwa z odstępem, baza z odstępem, podkład pominięty, baza bez rejestru, kopia robocza
        powiedziana, -wal przy bazie pominiętej świadomie, projekt.qgs nieczytelny, DCIM z podkatalogami i polską
        nazwą, przyrost od rana."""
        self.make()
        morning = self.morning()
        code, out = self.both("zwrot.py", ["-p", self.NAME, "-e", "pgrs_v12", "-r", morning,
                                            "--pomin", "dane_v3.gpkg"], reset=self.reset())
        self.assertEqual(code, 0, out)
        d = os.path.join(self.returns, [n for n in os.listdir(self.returns)][0])
        self.assertTrue(os.path.basename(d).endswith("_pgrs_v12"))
        for f in ("dane.gpkg", "Foto Add.gpkg", "foto_tagi.gpkg", "workfield_klawisze.json"):
            self.assertEqual(md5(os.path.join(d, f)), md5(os.path.join(self.project(self.NAME), f)), f)
        self.assertFalse(os.path.exists(os.path.join(d, "wf_wskazniki.gpkg")))      # podkład
        self.assertFalse(os.path.exists(os.path.join(d, "dane_v3.gpkg")))           # --pomin
        self.assertFalse(os.path.exists(os.path.join(d, "projekt.qgs")))            # tryb 600
        self.assertTrue(os.path.isfile(os.path.join(d, "DCIM", "platy_1", "Łąka ę.jpg")))
        with open(os.path.join(d, "DCIM_spis_telefonu.txt"), encoding="utf-8") as f:
            spis = f.read()
        self.assertEqual(sum(1 for l in spis.splitlines() if l.startswith("-")), 3)
        self.assertNotIn("\r", spis)
        self.assertIn("md5 zgodne", out)
        self.assertIn("- wf_wskazniki.gpkg  (podkład", out)
        self.assertIn("- dane_v3.gpkg  (pominięty świadomie przez --pomin)", out)
        self.assertIn("~  dane_v3.gpkg-wal — dziennik przy bazie, której NIE bierzemy (dane_v3.gpkg)", out)
        self.assertIn("kopie robocze w katalogu terenowym: 1", out)
        self.assertIn("~ projekt.qgs  nieczytelny dla adb (tryb 600 — tak jest zawsze)", out)
        self.assertIn("zdjęć na telefonie: 3, w katalogu docelowym: 3", out)
        self.assertIn("~ foto_tagi.gpkg — kontrole pomijam (brak gpkg_contents).", out)
        self.assertIn("   przyrost.py 1.0.0", out)
        self.assertIn("wzięte bazy: 4 — Foto Add.gpkg dane.gpkg foto_tagi.gpkg workfield_klawisze.json", out)
        self.assertIn("Bez uwag. Zwrot jest kompletny i sprawdzony.", out)
        ran = [s[0] for s in self.stubs()]
        self.assertEqual(ran, ["przyrost.py", "kontrola_zwrotu.py", "sprawdz_zalaczniki.py",
                               "kontrola_zwrotu.py", "sprawdz_zalaczniki.py"])          # Foto Add, dane; nie foto_tagi
        self.assertIn("--dcim", self.stubs()[2])
        self.assertIn(["shell", "am", "force-stop", PKG], self.calls())

    def test_wal_next_to_a_base_we_take_stops_before_anything_is_written(self):
        self.make(wal=True)
        code, out = self.both("zwrot.py", ["-p", self.NAME, "--pomin", "dane_v3.gpkg"], reset=self.reset(wal=True))
        self.assertEqual(code, 1)
        self.assertIn("!! dane.gpkg-wal — dziennik przy bazie, którą mamy wziąć", out)
        self.assertIn("ZGUBI CZĘŚĆ PRACY", out)
        self.assertFalse(os.path.exists(self.returns))
        self.assertFalse(any(c[0] == "pull" for c in self.calls()))

    def test_md5_mismatch_and_broken_dcim_are_errors(self):
        self.make()

        def reset():
            self.reset()()
            self.state.update(corrupt_pull=["Foto Add.gpkg"], dcim_stop_after=1)
        reset()
        code, out = self.both("zwrot.py", ["-p", self.NAME, "--pomin", "dane_v3.gpkg"], reset=reset)
        self.assertEqual(code, 1)
        self.assertIn("! Foto Add.gpkg  MD5 SIĘ NIE ZGADZA", out)
        self.assertIn("!! DOJECHAŁO MNIEJ, NIŻ JEST NA TELEFONIE.", out)
        self.assertIn("Kontrole zgłosiły uwagi.", out)

    def test_unreadable_base_is_data_left_on_the_phone(self):
        self.make()

        def reset():
            self.reset()()
            self.state["unreadable"] = ["projekt.qgs", "dane.gpkg"]
        reset()
        code, out = self.both("zwrot.py", ["-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim"], reset=reset)
        self.assertEqual(code, 1)
        self.assertIn("! dane.gpkg  NIECZYTELNY dla adb — to BAZA, czyli dane", out)
        self.assertIn("2 plików adb NIE WYJMIE.", out)
        self.assertIn("przyjmij", out)
        self.assertIn("(plików na telefonie, ze wszystkich poziomów: 3)", out)
        self.assertFalse(os.path.exists(os.path.join(self.returns, os.listdir(self.returns)[0], "DCIM")))

    def test_dcim_kept_apart_and_linked(self):
        self.make()
        to = os.path.join(self.tmp, "zdjecia")

        def reset():
            self.reset()()
            shutil.rmtree(to, ignore_errors=True)
        code, out = self.both("zwrot.py", ["-p", self.NAME, "--pomin", "dane_v3.gpkg", "--dcim-do", to,
                                            "--z-kopiami", "--z-podkladami"], reset=reset)
        self.assertEqual(code, 0, out)
        self.assertTrue(os.path.isfile(os.path.join(to, "DCIM", "platy_1", "a.jpg")))
        d = os.path.join(self.returns, os.listdir(self.returns)[0])
        self.assertTrue(os.path.isfile(os.path.join(d, "wf_wskazniki.gpkg")))       # --z-podkladami
        self.assertTrue(os.path.isfile(os.path.join(d, "dane.gpkg.przed_20261201")))  # --z-kopiami
        self.assertIn("biorę je (--z-kopiami).", out)
        if os.path.islink(os.path.join(d, "DCIM")):
            self.assertEqual(os.path.realpath(os.path.join(d, "DCIM")), os.path.realpath(os.path.join(to, "DCIM")))
        else:
            self.assertIn("dowiazanie", out)                                         # Windows bez uprawnień: said
        dcim_args = [s for s in self.stubs() if s[0] == "sprawdz_zalaczniki.py"]
        self.assertTrue(all(os.path.join(to, "DCIM") in s for s in dcim_args))

    def test_refusals(self):
        # no phone
        self.make()
        self.state = {"devices": []}
        code, out = self.run_py("zwrot.py", "-p", self.NAME)
        self.assertEqual(code, 1)
        self.assertIn("!! żadne urządzenie nie jest w stanie 'device'.", out)
        self.state = {"devices": [["R58", "unauthorized"]]}
        self.assertEqual(self.run_py("zwrot.py", "-p", self.NAME)[0], 1)
        # no such project
        self.state = {}
        code, out = self.both("zwrot.py", ["-p", "nie_ma"])
        self.assertEqual(code, 1)
        self.assertIn("!! na telefonie nie ma katalogu:", out)
        self.assertIn(self.NAME, out)
        # the folder of today's return exists: no overwrite
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim")
        self.assertEqual(code, 0, out)
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim")
        self.assertEqual(code, 1)
        self.assertIn("już istnieje. Nie nadpisuję.", out)
        # arguments
        self.assertEqual(self.run_py("zwrot.py", "--wersja"), (0, "1.3.1\n"))
        code, out = self.run_py("zwrot.py")
        self.assertEqual(code, 2)
        self.assertIn("brakuje -p NAZWA_PROJEKTU", out)
        self.assertEqual(self.run_py("zwrot.py", "--cos")[0], 2)
        # no adb at all
        code, out = self.run_py("zwrot.py", "-p", self.NAME, PATH=os.path.join(self.tmp, "pusto"))
        self.assertEqual((code, "nie ma adb w PATH" in out), (1, True))

    def test_old_checks_make_the_verdict_uncertain(self):
        self.make()
        put(os.path.join(self.py, "kontrola_zwrotu.py"), STUB % ("2026-10-01", "kontrola_zwrotu"))
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim")
        self.assertEqual(code, 1)
        self.assertIn('! kontrola_zwrotu.py — WERSJA="2026-10-01", zapis sprzed konwencji', out)
        self.assertIn("TO NIE JEST", out)
        # a check that reports errors
        self.wipe_returns()
        put(os.path.join(self.py, "kontrola_zwrotu.py"), STUB % ("1.0.0", "kontrola_zwrotu"))
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim",
                                STUB_CODE_kontrola_zwrotu="1")
        self.assertEqual(code, 1)
        self.assertIn("Kontrole zgłosiły uwagi.", out)
        # without wersje.py: data still comes, the verdict is uncertain
        self.wipe_returns()
        os.remove(os.path.join(self.py, "wersje.py"))
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim")
        self.assertEqual(code, 1)
        self.assertIn("nie ma wersje.py", out)
        self.assertIn("Transport bez uwag", out)

    def test_attachment_check_below_1_1_0_is_uncertain_and_no_rodzic_hint(self):
        """1.3.1: rodziców ZAL_GATUNKI / ZAL_ZDJECIA_FITO zna sprawdz_zalaczniki 1.1.0; starszy -> niepewne."""
        self.make()
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim")
        self.assertEqual(code, 0, out)
        self.assertIn("   sprawdz_zalaczniki.py 1.1.0", out)
        self.assertNotIn("--rodzic", out)
        self.assertNotIn("NIESPRAWDZONE", out)
        self.wipe_returns()
        put(os.path.join(self.py, "sprawdz_zalaczniki.py"), STUB % ("1.0.0", "sprawdz_zalaczniki"))
        code, out = self.run_py("zwrot.py", "-p", self.NAME, "--pomin", "dane_v3.gpkg", "--bez-dcim")
        self.assertEqual(code, 1)
        self.assertIn("! sprawdz_zalaczniki.py 1.0.0", out)
        self.assertIn("TO NIE JEST", out)

    def test_old_app_package(self):
        p = self.project("Stary", "ch.opengis.qfield_home")
        gpkg(os.path.join(p, "dane.gpkg"))
        code, out = self.run_py("zwrot.py", "-p", "Stary", "--bez-dcim", WF_PAKIET="ch.opengis.qfield_home")
        self.assertEqual(code, 0, out)
        self.assertIn("telefon:  ch.opengis.qfield_home", out)


# ============================================================================================ wyslij_na_telefon
class Send(Cycle):
    def make(self, name="Nakło park", corrupt=None, wal=False):
        kat = os.path.join(self.tmp, "teren", "Naklo_2026-12-03")
        shutil.rmtree(kat, ignore_errors=True)
        files = {"projekt.qgs": "<qgis/>", "dane.gpkg": "DANE", "teren.gpkg": "TEREN ł", "orto bis.tif": "TIF" * 100}
        for n, v in files.items():
            put(os.path.join(kat, n), v)
        with open(os.path.join(kat, "TEREN.md5"), "w", encoding="utf-8", newline="\n") as f:
            for n in files:
                f.write("%s  %s\n" % (md5(os.path.join(kat, n)), n))
        put(os.path.join(kat, "TEREN.txt"), "zrodlo: /x/Naklo.qgz\ntelefon: %s\n" % name)
        if corrupt:
            put(os.path.join(kat, corrupt), "zmienione")
        if wal:
            put(os.path.join(kat, "dane.gpkg-wal"), "w")
        return kat

    def reset(self, **kw):
        def go():
            shutil.rmtree(os.path.join(self.phone, "Android"), ignore_errors=True)
            self.make(**kw)
        return go

    def test_trial_then_send(self):
        kat = self.make()
        code, out = self.both("wyslij_na_telefon.py", [kat], reset=self.reset())
        self.assertEqual(code, 0, out)
        self.assertIn("PRÓBA — nic nie wysłano", out)
        self.assertIn("cel: Imported Projects/Nakło park  (jeszcze nie istnieje — dobrze)", out)
        self.assertFalse(os.path.exists(self.project("Nakło park")))
        code, out = self.both("wyslij_na_telefon.py", [kat + "/", "--zapisz"], reset=self.reset())
        self.assertEqual(code, 0, out)
        for n in ("projekt.qgs", "dane.gpkg", "teren.gpkg", "orto bis.tif"):
            self.assertEqual(md5(os.path.join(self.project("Nakło park"), n)), md5(os.path.join(kat, n)))
            self.assertIn("   OK    %s" % n, out)
        self.assertIn("GOTOWE. W WorkFieldGIS: Otwórz projekty → „Nakło park”.", out)
        # second time: the folder is there — no overwrite
        code, out = self.run_py("wyslij_na_telefon.py", kat, "--zapisz")
        self.assertEqual(code, 1)
        self.assertIn("STOP: na telefonie już jest katalog:", out)
        self.assertIn('--nazwa "Nakło park ', out)

    def test_refusals(self):
        kat = self.make(corrupt="teren.gpkg")
        code, out = self.both("wyslij_na_telefon.py", [kat, "--zapisz"], reset=self.reset(corrupt="teren.gpkg"))
        self.assertEqual(code, 1)
        self.assertIn("STOP: teren.gpkg zmienił się od przygotowania", out)
        kat = self.make(wal=True)
        code, out = self.both("wyslij_na_telefon.py", [kat], reset=self.reset(wal=True))
        self.assertEqual(code, 1)
        self.assertIn("STOP: obok dane.gpkg leży dane.gpkg-wal", out)
        kat = self.make()
        self.state = {"devices": [["R58", "device"], ["192.168.1.115:5555", "device"]]}
        code, out = self.both("wyslij_na_telefon.py", [kat], reset=self.reset())
        self.assertEqual(code, 1)
        self.assertIn("STOP: podpiętych telefonów: 2 (ma być 1).", out)
        self.state = {"free_kb": 1000}
        code, out = self.both("wyslij_na_telefon.py", [kat], reset=self.reset())
        self.assertEqual(code, 1)
        self.assertIn("STOP: za mało miejsca na telefonie.", out)
        self.state = {}
        code, out = self.both("wyslij_na_telefon.py", [os.path.join(self.tmp, "nie_ma")])
        self.assertEqual(code, 1)
        self.assertIn("nie ma TEREN.md5", out)
        os.remove(os.path.join(kat, "TEREN.txt"))
        code, out = self.run_py("wyslij_na_telefon.py", kat)
        self.assertEqual((code, "podaj --nazwa" in out), (1, True))
        code, out = self.run_py("wyslij_na_telefon.py", kat, "--nazwa", "Inna")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.run_py("wyslij_na_telefon.py")[0], 2)


# ==================================================================================================== przyjmij
class Accept(Cycle):
    def package(self, name="paczka (1).zip", wal=False, extra=None):
        z = os.path.join(self.tmp, "in", name)
        os.makedirs(os.path.dirname(z), exist_ok=True)
        src = os.path.join(self.tmp, "src")
        shutil.rmtree(src, ignore_errors=True)
        gpkg(os.path.join(src, "Naklo", "dane.gpkg"))
        gpkg(os.path.join(src, "Naklo", "foto_tagi.gpkg"))
        put(os.path.join(src, "Naklo", "DCIM", "platy", "Łąka.jpg"), b"jpg")
        if wal:
            put(os.path.join(src, "Naklo", "dane.gpkg-wal"), b"w")
        for k, v in (extra or {}).items():
            put(os.path.join(src, k), v)
        with zipfile.ZipFile(z, "w") as zf:
            for r, _d, files in os.walk(src):
                for f in sorted(files):
                    p = os.path.join(r, f)
                    zf.write(p, os.path.relpath(p, src).replace(os.sep, "/"))
        return z

    def reset(self):
        self.wipe_returns()
        for f in (self.stub_log,):
            if os.path.exists(f):
                os.remove(f)

    def test_package_and_folder(self):
        z = self.package()
        morning = os.path.join(self.tmp, "rano", "dane.gpkg")
        gpkg(morning)
        code, out = self.both("przyjmij.py", [z, "-r", morning], reset=self.reset)
        self.assertEqual(code, 0, out)
        d = os.path.join(self.returns, os.listdir(self.returns)[0])
        self.assertTrue(d.endswith("_paczka_1"), d)                            # „paczka (1)” -> paczka_1
        self.assertTrue(os.path.isfile(os.path.join(d, "Naklo", "DCIM", "platy", "Łąka.jpg")))
        with open(os.path.join(d, "PACZKA.md5"), encoding="utf-8") as f:
            self.assertEqual(f.read().split()[0], md5(z))
        self.assertIn("Sam .gpkg, bez dziennika — baza była domknięta.", out)
        self.assertIn("Paczka nie niesie sumy md5", out)
        ran = [s[0] for s in self.stubs()]
        self.assertEqual(ran, ["przyrost.py", "kontrola_zwrotu.py", "kontrola_zwrotu.py", "sprawdz_zalaczniki.py"])
        self.assertIn("--dcim", self.stubs()[0])
        # the same unpacked folder, another label
        folder = os.path.join(self.tmp, "rozpakowana")
        shutil.copytree(os.path.join(d, "Naklo"), folder)
        code, out = self.both("przyjmij.py", [folder, "-e", "z_katalogu"], reset=self.reset)
        self.assertEqual(code, 0, out)
        self.assertIn("(katalog, nie paczka — sumy nie ma czego sprawdzać)", out)

    def test_sums_and_refusals(self):
        z = self.package(wal=True)
        put(z + ".md5", md5(z) + "  paczka.zip\n")
        code, out = self.both("przyjmij.py", [z, "-e", "dobra"], reset=self.reset)
        self.assertEqual(code, 0, out)
        self.assertIn("md5 zgodne z paczka (1).zip.md5", out)
        self.assertIn("UWAGA: dziennik -wal jest w paczce.", out)
        put(z + ".md5", "0" * 32 + "\n")
        code, out = self.both("przyjmij.py", [z, "-e", "zla"], reset=self.reset)
        self.assertEqual(code, 1)
        self.assertIn("!! MD5 SIĘ NIE ZGADZA", out)
        os.remove(z + ".md5")
        with open(z, "r+b") as f:
            f.seek(40)
            f.write(b"\x00\x00\x00\x00")
        code, out = self.both("przyjmij.py", [z, "-e", "zepsuta"], reset=self.reset)
        self.assertEqual(code, 1)
        self.assertIn("!! archiwum jest uszkodzone", out)
        empty = os.path.join(self.tmp, "in", "pusta.zip")
        with zipfile.ZipFile(empty, "w") as zf:
            zf.writestr("readme.txt", "x")
        code, out = self.both("przyjmij.py", [empty], reset=self.reset)
        self.assertEqual(code, 1)
        self.assertIn("to nie jest zwrot", out)
        z = self.package(name="druga.zip")
        self.assertEqual(self.run_py("przyjmij.py", z)[0], 0)
        code, out = self.run_py("przyjmij.py", z)
        self.assertEqual(code, 1)
        self.assertIn("już istnieje. Nie nadpisuję.", out)
        self.assertEqual(self.run_py("przyjmij.py")[0], 2)
        self.assertEqual(self.run_py("przyjmij.py", os.path.join(self.tmp, "nie_ma.zip"))[0], 1)


# ===================================================================================================== wersje
class Versions(Cycle):
    CASES = {"dobra.py": 'WERSJA = "1.2.0"\n', "stara.py": 'WERSJA = "0.9.9"\n', "data.py": 'WERSJA="2026-10-01"\n',
             "bez.py": "print(1)\n", "spacje.py": 'WERSJA  =  "1.0.0"  # x\n'}

    def test_same_answers_as_wersje_sh(self):
        for n, body in self.CASES.items():
            put(os.path.join(self.tmp, "c", n), body)
        files = [os.path.join(self.tmp, "c", n) for n in sorted(self.CASES)] + [os.path.join(self.tmp, "c", "brak.py")]
        prog = ("import sys; sys.path.insert(0, %r); import wersje\n"
                "for f in sys.argv[1:]:\n"
                "    print('R', wersje.require_version(f, '1.0.0'), flush=True)\n"
                "    print('Z', wersje.report_version(f, '1.0.0'), flush=True)\n") % self.py
        w = subprocess.run([sys.executable, "-c", prog] + files, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        py = w.stdout.decode("utf-8")
        self.assertIn("dobra.py: wersja 1.2.0 (minimum 1.0.0)", py)
        self.assertIn("! stara.py 0.9.9 — starsza niz wymagane 1.0.0", py)
        self.assertIn('ZATRZYMANE: data.py ma w tresci WERSJA="2026-10-01".', py)
        self.assertIn("! bez.py — bez numeru wersji", py)
        self.assertIn("spacje.py: wersja 1.0.0", py)
        self.assertIn("ZATRZYMANE: nie ma pliku", py)
        if COMPARE:
            sh = ". %s\nfor f in \"$@\"; do wymagaj_wersje \"$f\" 1.0.0; echo R $?; zglos_wersje \"$f\" 1.0.0; " \
                 "echo Z $?; done\n" % os.path.join(self.sh, "wersje.sh")
            w = subprocess.run([BASH, "-c", sh, "x"] + files, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            self.assertEqual(py, w.stdout.decode("utf-8"))



class Wrappers(unittest.TestCase):
    def test_wrappers_carry_the_number_of_their_python(self):
        """03.12.2026: zwrot.sh został przy 1.3.0, gdy zwrot.py poszedł na 1.3.1. Nakładka ma numer swojego .py."""
        line = re.compile(r'^\s*WERSJA\s*=\s*"([^"]*)"', re.M)
        for sh in ("zwrot.sh", "wyslij_na_telefon.sh", "przyjmij.sh"):
            with open(os.path.join(SCRIPTS, sh), encoding="utf-8") as f:
                wrapper = line.search(f.read())
            with open(os.path.join(SCRIPTS, sh[:-3] + ".py"), encoding="utf-8") as f:
                python = line.search(f.read())
            self.assertTrue(wrapper and python, sh)
            self.assertEqual(wrapper.group(1), python.group(1), sh)


if __name__ == "__main__":
    unittest.main()
