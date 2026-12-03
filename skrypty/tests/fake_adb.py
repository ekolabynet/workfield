"""Udawany adb dla testów czasowników obiegu: telefon to katalog na dysku.

FAKE_PHONE        katalog, który udaje /storage/emulated/0
FAKE_PHONE_STATE  plik JSON (opcjonalny): {"devices": [["R58", "device"]], "model": "SM-M356B",
                  "free_kb": 9000000, "unreadable": ["projekt.qgs"], "corrupt_pull": ["dane.gpkg"],
                  "dcim_stop_after": 3}
FAKE_ADB_LOG      plik, do którego dopisywane są wywołania (jedno w linii, argumenty rozdzielone \\t)

Rozumie tylko to, czego używają zwrot / wyslij_na_telefon (oba warianty: bash i Python). Czego nie zna — kod 1
i komunikat na stderr, żeby test nie przeszedł po cichu."""
import fnmatch
import glob
import hashlib
import json
import os
import shlex
import shutil
import sys

PHONE = "/storage/emulated/0"


def state():
    p = os.environ.get("FAKE_PHONE_STATE")
    if p and os.path.isfile(p):
        with open(p, encoding="utf-8") as f:
            return json.load(f)
    return {}


S = state()
ROOT = os.environ.get("FAKE_PHONE", "")


def local(path):
    if not path.startswith(PHONE):
        return None
    rest = path[len(PHONE):].lstrip("/")
    return os.path.join(ROOT, *rest.split("/")) if rest else ROOT


def phone(path_local):
    rel = os.path.relpath(path_local, ROOT).replace(os.sep, "/")
    return PHONE + ("" if rel == "." else "/" + rel)


def out(text):
    sys.stdout.buffer.write(text.encode("utf-8"))


def errw(text):
    sys.stderr.buffer.write(text.encode("utf-8"))


def unreadable(path_local):
    return os.path.basename(path_local) in S.get("unreadable", [])


def ls_line(p):
    st = os.stat(p)
    kind = "d" if os.path.isdir(p) else "-"
    mode = "rw-------" if unreadable(p) else "rw-rw----"
    return "%s%s 1 u0_a123 ext_data_rw %d 2026-12-01 10:00 %s" % (kind, mode + "-" if kind == "-" else "rwxrwx--x",
                                                                st.st_size, os.path.basename(p))


def expand(words):
    """Wzorce * ? jak powłoka telefonu: niedopasowany zostaje dosłownie (ls wtedy go nie znajdzie)."""
    res = []
    for w in words:
        if any(c in w for c in "*?[") and w.startswith(PHONE):
            hits = sorted(glob.glob(local(w)))
            res += [phone(h) for h in hits] if hits else [w]
        else:
            res.append(w)
    return res


def cmd_ls(args, quiet):
    opts = [a for a in args if a.startswith("-")]
    paths = expand([a for a in args if not a.startswith("-")])
    flags = "".join(o.lstrip("-") for o in opts)
    code = 0
    for p in paths:
        lp = local(p.rstrip("/")) if p.rstrip("/") else local(p)
        if lp is None or not os.path.exists(lp):
            code = 1
            if not quiet:
                errw("ls: %s: No such file or directory\n" % p)
            continue
        if "R" in flags:
            for r, dirs, files in os.walk(lp):
                dirs.sort()
                out("%s:\ntotal %d\n" % (phone(r), len(files) + len(dirs)))
                for n in sorted(dirs) + sorted(files):
                    out(ls_line(os.path.join(r, n)) + "\n")
                out("\n")
        elif os.path.isdir(lp) and "l" not in flags or (os.path.isdir(lp) and p.endswith("/")):
            for n in sorted(os.listdir(lp)):
                out(n + ("/" if "p" in flags and os.path.isdir(os.path.join(lp, n)) else "") + "\n")
        elif "l" in flags:
            if os.path.isdir(lp):
                out("total %d\n" % len(os.listdir(lp)))
                for n in sorted(os.listdir(lp)):
                    out(ls_line(os.path.join(lp, n)) + "\n")
            else:
                out(ls_line(lp)[:-len(os.path.basename(lp))] + p + "\n")
        else:
            out(p + "\n")
    return code


def test_expr(args):
    if len(args) == 4 and args[0] == "[" and args[3] == "]":
        lp = local(args[2])
        if lp is None:
            return 1
        op = args[1]
        if op == "-d":
            return 0 if os.path.isdir(lp) else 1
        if op == "-f":
            return 0 if os.path.isfile(lp) else 1
        if op == "-e":
            return 0 if os.path.exists(lp) else 1
        if op == "-r":
            return 0 if os.path.exists(lp) and not unreadable(lp) else 1
    errw("fake_adb: nieznany test %r\n" % args)
    return 2


def shell(command):
    if command.strip() == "df -k /storage/emulated/0 | tail -1":
        out("/dev/fuse 114473984 50000000 %d 45%% /storage/emulated\n" % S.get("free_kb", 9000000))
        return 0
    quiet = "2>/dev/null" in command
    words = shlex.split(command.replace("2>/dev/null", ""))
    if not words:
        return 0
    if words[0] == "[":
        return test_expr(words)
    if words[0] == "ls":
        return cmd_ls(words[1:], quiet)
    if words[0] == "md5sum":
        lp = local(words[1])
        if lp is None or not os.path.isfile(lp) or unreadable(lp):
            if not quiet:
                errw("md5sum: %s: No such file or directory\n" % words[1])
            return 1
        with open(lp, "rb") as f:
            out("%s  %s\n" % (hashlib.md5(f.read()).hexdigest(), words[1]))
        return 0
    if words[:2] == ["am", "force-stop"]:
        return 0
    if words[:2] == ["mkdir", "-p"]:
        os.makedirs(local(words[2]), exist_ok=True)
        return 0
    if words[:2] == ["getprop", "ro.product.model"]:
        out(S.get("model", "SM-M356B") + "\n")
        return 0
    errw("fake_adb: nieznane polecenie powłoki %r\n" % command)
    return 127


def pull(src, dst):
    lp = local(src)
    if lp is None or not os.path.exists(lp):
        errw("adb: error: failed to stat remote object '%s': No such file or directory\n" % src)
        return 1
    if os.path.isdir(dst):
        dst = os.path.join(dst, os.path.basename(lp))
    if os.path.isdir(lp):
        n, stop = 0, S.get("dcim_stop_after")
        for r, dirs, files in os.walk(lp):
            dirs.sort()
            for f in sorted(files):
                if stop is not None and n >= stop:
                    errw("adb: error: failed to copy '%s': Permission denied\n" % phone(os.path.join(r, f)))
                    return 1
                t = os.path.join(dst, os.path.relpath(os.path.join(r, f), lp))
                os.makedirs(os.path.dirname(t), exist_ok=True)
                shutil.copyfile(os.path.join(r, f), t)
                n += 1
        os.makedirs(dst, exist_ok=True)
        out("%s/: %d files pulled, 0 skipped. 12.3 MB/s (4096 bytes in 0.001s)\n" % (src, n))
        return 0
    if unreadable(lp):
        errw("adb: error: failed to copy '%s': Permission denied\n" % src)
        return 1
    shutil.copyfile(lp, dst)
    if os.path.basename(lp) in S.get("corrupt_pull", []):
        with open(dst, "ab") as f:
            f.write(b"X")
    out("%s: 1 file pulled, 0 skipped. 12.3 MB/s (%d bytes in 0.001s)\n" % (src, os.path.getsize(lp)))
    return 0


def push(src, dst):
    lp = local(dst.rstrip("/"))
    if lp is None:
        return 1
    if dst.endswith("/") or os.path.isdir(lp):
        os.makedirs(lp, exist_ok=True)
        lp = os.path.join(lp, os.path.basename(src))
    shutil.copyfile(src, lp)
    out("%s: 1 file pushed, 0 skipped. 30.1 MB/s (%d bytes in 0.001s)\n" % (src, os.path.getsize(src)))
    return 0


def main(argv):
    log = os.environ.get("FAKE_ADB_LOG")
    if log:
        with open(log, "a", encoding="utf-8") as f:
            f.write("\t".join(argv) + "\n")
    if argv and argv[0] == "-s":
        argv = argv[2:]
    if not argv:
        return 1
    if argv[0] == "devices":
        out("List of devices attached\n")
        for serial, st in S.get("devices", [["R58M12345ABC", "device"]]):
            out("%s\t%s\n" % (serial, st))
        out("\n")
        return 0
    if argv[0] == "shell":
        return shell(" ".join(argv[1:]) if len(argv) > 2 else argv[1])
    if argv[0] == "pull":
        return pull(argv[1], argv[2])
    if argv[0] == "push":
        return push(argv[1], argv[2])
    if argv[0] == "version":
        out("Android Debug Bridge version 1.0.41\n")
        return 0
    errw("fake_adb: nieznane polecenie %r\n" % argv)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
