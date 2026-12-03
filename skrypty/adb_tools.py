"""adb_tools.py — wspólne dla czasowników obiegu w Pythonie (zwrot.py, wyslij_na_telefon.py): adb, md5, wyjście.

Jedno miejsce zamiast wklejki w każdym skrypcie (wersje.sh: „wklejona dwa razy rozjedzie się przy pierwszej
poprawce”). Działa tak samo na Linuksie, macOS i Windows:
  * adb szukany jak `command -v adb` (shutil.which — na Windows adb.exe),
  * co mówi adb i telefon: UTF-8, bez \\r (na polskim Windowsie strona kodowa cp1250 nie ma „Ł”, „Ę”),
  * ścieżki na telefonie cytowane dla powłoki telefonu (shlex.quote), także z odstępem i apostrofem,
  * wypisywanie z flush — przy wyjściu przekierowanym do wtyczki kolejność stdout/stderr zostaje taka jak w bashu,
  * na Windows bez okienka konsoli przy każdym adb."""
import hashlib
import os
import shlex
import shutil
import subprocess
import sys

WERSJA = "1.0.0"


def utf8_output():
    """stdout/stderr w UTF-8 i z „\\n”, gdy idą do pliku albo do wtyczki (na Windows domyślnie cp1250 i „\\r\\n” —
    zmierzone na Windows GitHuba 03.12.2026); dzieci (kontrole) dostają UTF-8 przez PYTHONIOENCODING."""
    for stream in (sys.stdout, sys.stderr):
        try:
            if not stream.isatty():         # a file or the plugin: UTF-8 and \n (Windows would write \r\n)
                stream.reconfigure(encoding="utf-8", errors="replace", newline="\n")
        except (AttributeError, ValueError, OSError):
            pass
    os.environ.setdefault("PYTHONIOENCODING", "utf-8")


def say(text=""):
    print(text, flush=True)


def err(text=""):
    print(text, file=sys.stderr, flush=True)


def _quiet():
    flag = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    return {"creationflags": flag} if os.name == "nt" and flag else {}


def decode(data):
    return (data or b"").decode("utf-8", "replace").replace("\r", "")


class Adb:
    """adb z PATH. run(args) -> (kod, stdout, stderr) jako tekst."""

    def __init__(self, program=None):
        self.program = program or shutil.which("adb") or ""

    def __bool__(self):
        return bool(self.program)

    def run(self, args, timeout=None):
        try:
            w = subprocess.run([self.program] + list(args), capture_output=True, timeout=timeout, **_quiet())
        except FileNotFoundError:
            return 127, "", "nie ma adb"
        return w.returncode, decode(w.stdout), decode(w.stderr)

    def shell(self, command):
        """`adb shell "<polecenie>"` — polecenie idzie do powłoki TELEFONU jako jeden napis."""
        return self.run(["shell", command])

    def ok(self, command):
        return self.shell(command)[0] == 0

    def devices_lines(self):
        """Linie `adb devices` po pierwszej (sed 1d), bez pustych."""
        _c, out, _e = self.run(["devices"])
        return [l for l in out.split("\n")[1:] if l.strip()]

    def ready_count(self):
        """Ile urządzeń w stanie „device” (grep -c "device$")."""
        return sum(1 for l in self.devices_lines() if l.rstrip().endswith("device"))


def q(path):
    """Ścieżka na telefonie dla jego powłoki: w apostrofach, także z odstępem („Imported Projects”)."""
    return shlex.quote(path)


def md5_file(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def last_line(text):
    """`| tail -1`: ostatnia niepusta linia (pusta, gdy nic nie przyszło)."""
    lines = [l for l in (text or "").split("\n") if l != ""]
    return lines[-1] if lines else ""


def python_cmd(script, *args):
    """Polecenie uruchomienia innego czasownika tym samym Pythonem (na Windows nie ma „python3”)."""
    return [sys.executable, script] + list(args)


def run_child(cmd):
    """Kontrola (przyrost, kontrola_zwrotu, sprawdz_zalaczniki): wypisuje sama, na nasze stdout/stderr. -> kod."""
    sys.stdout.flush()
    sys.stderr.flush()
    try:
        return subprocess.call(cmd, **_quiet())
    except OSError as e:
        err("   ! nie udało się uruchomić %s: %s" % (os.path.basename(cmd[1]) if len(cmd) > 1 else cmd[0], e))
        return 1
